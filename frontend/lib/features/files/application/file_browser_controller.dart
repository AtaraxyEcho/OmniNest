import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:omninest/app/session/session_epoch.dart';

import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/features/files/application/file_browser_models.dart';
import 'package:omninest/features/files/application/upload_part_md5.dart';
import 'package:omninest/features/files/data/file_providers.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_media_import_task.dart';
import 'package:omninest/features/files/domain/file_operation.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_repository.dart';
import 'package:omninest/features/files/domain/file_upload_session.dart';
import 'package:omninest/features/files/domain/upload_part_size.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';

export 'package:omninest/features/files/data/file_providers.dart';
export 'package:omninest/features/files/application/file_browser_models.dart';

part 'file_browser_selection_actions.dart';
part 'file_browser_upload_runtime.dart';
part 'file_browser_section_actions.dart';

final fileBrowserControllerProvider =
    AsyncNotifierProvider<FileBrowserController, FileBrowserState>(
      FileBrowserController.new,
    );

class FileBrowserController extends AsyncNotifier<FileBrowserState>
    with _UploadQueueGuards {
  FileRepository get _repository => ref.read(fileRepositoryProvider);

  /// 上传动作扩展访问任务轮询接口的出口；扩展不是 Notifier 子类，不能直接用 ref。
  Ref get uploadRef => ref;

  bool _refreshingUploadQueueForBadge = false;

  Future<FileBrowserState> _awaitReady() => future;

  /// 文件仓储（展示层版本历史对话框直接读取）。
  FileBrowserState? get _currentState =>
      ref.mounted ? state.asData?.value : null;

  void _emitState(FileBrowserState nextState) {
    if (!ref.mounted) return;
    state = AsyncData(nextState);
  }

  /// 取数或远端动作完成后的回写基准。
  ///
  /// 完成回调不得拿 `await` 之前抓的快照整份发布：那段窗口里发生的写入（移动端子页态、
  /// 多选、视图模式、分页窗口）会被旧快照无声覆盖，真机表现为点分区卡后闪一下又弹回
  /// 模块首页。优先取发布时刻的实况；仅在状态尚未就绪（首帧取数、错误态）时退回快照。
  /// 新增同类回写点由 `test/architecture/async_state_publish_ratchet_test.dart` 拦住。
  FileBrowserState _liveOr(FileBrowserState? captured) =>
      state.asData?.value ??
      captured ??
      const FileBrowserState(files: [], recycleBin: []);

  /// 导航世代号：分区切换、进入/回退目录与空间切换共用一条序号。发起方在取数前领取
  /// 自己的世代号，回包时若已被后来的导航超过就直接丢弃，否则晚到的旧回包会把用户
  /// 已经离开的层级重新压回页面（连点两张分区卡时表现为停在先点的那一页）。
  int _beginNavigation() => ++_navigationGeneration;

  bool _isStaleNavigation(int navigation) =>
      navigation != _navigationGeneration;

  /// 分区乐观写：切换分区时先落 `section` 并清搜索词，取数回包不再碰这两项，
  /// 于是「子页 chrome 已收起、正文仍是上一分区」的中间帧与旧回包拖回上一页的
  /// 竞态都只由这一处发起。同分区重复取数（实时刷新、下拉刷新）不产出新状态。
  void _applySectionOptimistically(FileManagerSection section) {
    final live = state.asData?.value;
    if (live == null || live.section == section) {
      return;
    }
    _beginNavigation();
    // 分区切换等于换上下文：搜索词与分类筛选一起归零，否则会带着上个分区的
    // 分类条件进入新分区，列表莫名只剩一类文件。
    _emitState(
      live.copyWith(
        section: section,
        searchQuery: '',
        fileCategory: FileBrowserFileCategory.all,
      ),
    );
  }

  /// 导航世代计数，见 `_beginNavigation`。
  int _navigationGeneration = 0;
  final Map<String, _UploadRuntime> _uploadRuntimes = {};
  final Map<String, _PendingConflict> _pendingConflicts = {};
  final Map<String, Future<Object?>> _inFlightMutations = {};
  bool _importPollInFlight = false;
  Timer? _uploadQueuePollTimer;
  Timer? _importTaskPollTimer;
  int _externalBrowseRequestGeneration = 0;

  /// 同键文件写操作去重，防止双击或连点并发提交同一建夹/重命名/移动/删除/导入请求。
  Future<T> _runLockedMutation<T>(String key, Future<T> Function() action) {
    final existing = _inFlightMutations[key];
    if (existing != null) {
      return existing.then((value) => value as T);
    }
    late final Future<T> future;
    future =
        (() async {
          try {
            return await action();
          } finally {
            if (identical(_inFlightMutations[key], future)) {
              _inFlightMutations.remove(key);
            }
          }
        })();
    _inFlightMutations[key] = future;
    return future;
  }

  @override
  Future<FileBrowserState> build() async {
    // 换号时以依赖变化语义重建，避免渲染上一账号的旧值。
    ref.watch(sessionEpochProvider);
    ref.onDispose(() {
      _uploadQueuePollTimer?.cancel();
      _uploadQueuePollTimer = null;
      _importTaskPollTimer?.cancel();
      _importTaskPollTimer = null;
      _cancelAllUploadRuntimes();
    });
    // 四个初始化请求互不依赖：串行 await 会把首屏等待累加成四倍请求 RTT。
    final results = await Future.wait<Object?>([
      _repository.listFilesPage(),
      _repository.storageStats(),
      // 上传队列与收藏列表失败不影响主初始化。
      _optionalOr(_repository.listUploadQueue, const <FileUploadQueueItem>[]),
      _optionalOr(_repository.listFavoriteFiles, const <FileNode>[]),
    ]);
    final filesPage = results[0]! as FileNodePage;
    final stats = results[1]! as FileStorageStats;
    final uploadQueue = results[2]! as List<FileUploadQueueItem>;
    final favoriteFiles = results[3]! as List<FileNode>;
    return FileBrowserState(
      files: filesPage.items,
      recycleBin: const [],
      storageStats: stats,
      uploadQueue: uploadQueue,
      favoriteFiles: favoriteFiles,
      filePage: filesPage.page,
      filePageSize: filesPage.size,
      fileTotalElements: filesPage.totalElements,
      fileTotalPages: filesPage.totalPages,
    );
  }

  void clearActionError() {
    final current = _currentState;
    if (current == null) {
      return;
    }
    _emitState(current.copyWith(clearLastActionError: true));
  }

  /// 切换移动端子页态：由壳层读取，决定收起还是露出顶栏与底部 tab。
  void setMobileSubpage(bool subpage) {
    final current = _currentState;
    if (current == null || current.mobileSubpage == subpage) {
      return;
    }
    _emitState(current.copyWith(mobileSubpage: subpage));
  }

  /// 异步任务提交成功后刷新全局任务摘要徽标。
  void notifyTaskSubmitted() {
    ref.invalidate(activeTaskSummaryProvider);
  }

  Future<T> _runAction<T>(
    FileOperation operation,
    Future<T> Function() action,
  ) async {
    _setBusy(operation, background: _backgroundLoad);
    try {
      final result = await action();
      _clearBusy();
      return result;
    } catch (error) {
      _recordActionError(operation, error);
      _clearBusy();
      rethrow;
    }
  }

  /// 最近本地文件变更的自回声记录：fileId -> 过期时刻。
  /// 后端为每次节点变更（建夹/重命名/删除/恢复/移动/复制/收藏…）记录
  /// FILES 作用域同步事件，事件经实时通道回到本机会触发 FileSyncHandler
  /// 全量刷新；本地动作自身已完成状态收敛，这份“自回落”只会造成列表
  /// 闪烁刷新，须按窗口抑制。其他设备的变更没有本地记录，仍走全量刷新。
  final Map<String, DateTime> _recentFileEchoes = {};

  static const Duration _fileEchoWindow = Duration(seconds: 15);

  /// 静默快操作：不进入 busy 门控（避免 0→1→0 双次全量状态发射造成
  /// 工具栏禁用态闪烁与全列表重建），仅记录失败；成功后的状态更新由
  /// 动作体自身发出（如收藏缓存刷新）。适用于毫秒级本地感知操作。
  Future<void> _runQuietAction(
    FileOperation operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      _recordActionError(operation, error);
    }
  }

  void _setBusy(FileOperation operation, {bool background = false}) {
    final current = _currentState;
    if (current == null) return;
    _emitState(
      current.copyWith(
        activeActionCount: current.activeActionCount + 1,
        activeOperation: operation,
        clearLastActionError: true,
        backgroundRefresh: background,
      ),
    );
  }

  void _clearBusy() {
    final current = _currentState;
    if (current == null) return;
    final nextCount =
        current.activeActionCount > 0 ? current.activeActionCount - 1 : 0;
    _emitState(
      current.copyWith(
        activeActionCount: nextCount,
        clearActiveOperationLabel: nextCount == 0,
        backgroundRefresh: nextCount > 0 && current.backgroundRefresh,
      ),
    );
  }

  void _recordActionError(FileOperation operation, Object error) {
    final current = _currentState;
    if (current == null) return;
    final described = localizedUserFacingError(error);
    _emitState(
      current.copyWith(
        lastActionError: FileBrowserActionError(
          operation: operation,
          message: described.message,
          code: described.code,
        ),
      ),
    );
  }

  /// 刷新文件列表数据，保留当前分区、目录、筛选条件与页窗。
  ///
  /// 未续载过时只拉当前页（跳页与分页条范围一一对应，目标页越界回退到新的
  /// 末页）；托管态滚动续载后列表已跨多页，再按单页重取会把手上的前几页
  /// 挤掉，因此按已载入条数整窗重取一次。跳页与改每页条数都会先把
  /// `filePage` 归位，不会误判成续载态。
  Future<void> refreshFiles() async {
    await _runAction(FileOperation.refresh, () async {
      final current = state.asData?.value;
      final parentId = current?.parentId;
      final category = current?.fileCategory ?? FileBrowserFileCategory.all;
      final isShared = current?.spaceType == 'SHARED';
      final spaceType = isShared ? 'SHARED' : 'PERSONAL';
      final accumulated =
          current != null &&
          current.filePage > 0 &&
          current.files.length > current.filePageSize;
      final pageSize =
          accumulated ? current.files.length : (current?.filePageSize ?? 10);
      final targetPage = accumulated ? 0 : (current?.filePage ?? 0);

      final result = await _fetchSectionPage(
        (page, size) => _listFilePageForSpace(
          spaceType: spaceType,
          parentId: parentId,
          category: category,
          page: page,
          size: size,
        ),
        page: targetPage,
        size: pageSize,
      );

      if (!ref.mounted) {
        return;
      }
      final latest = _currentState;
      if (latest != null &&
          (latest.parentId != parentId ||
              latest.spaceType != current?.spaceType ||
              latest.fileCategory != category)) {
        return;
      }

      _emitState(
        _liveOr(current).copyWith(
          files: result.items,
          fileCategory: category,
          filePage: result.page,
          filePageSize: result.size,
          fileTotalElements: result.totalElements,
          fileTotalPages: result.totalPages,
        ),
      );
    });
  }

  /// 按当前分区刷新文件节点列表，不改变导航分区。最近/收藏/回收站
  /// 与主列表一样走分页接口并同步 meta，避免列表与分页条元数据发散；
  /// 滚动续载过的分区整窗重取，不把已经看到的前几页挤掉。
  Future<void> refreshFileNodesForCurrentSection() async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    switch (current.section) {
      case FileManagerSection.recent:
        final window = _reloadWindow(
          loadedCount: current.recentFiles.length,
          meta: current.recentMeta,
        );
        final result = await _fetchSectionPage(
          (page, size) =>
              _repository.listRecentFilesPage(page: page, size: size),
          page: window.page,
          size: window.size,
        );
        final latest = _currentState;
        if (latest != null) {
          _emitState(
            latest.copyWith(
              recentFiles: result.items,
              recentMeta: _metaOfNodePage(result),
            ),
          );
        }
      case FileManagerSection.favorites:
        final window = _reloadWindow(
          loadedCount: current.favoriteFiles.length,
          meta: current.favoritesMeta,
        );
        final result = await _fetchSectionPage(
          (page, size) =>
              _repository.listFavoriteFilesPage(page: page, size: size),
          page: window.page,
          size: window.size,
        );
        final latest = _currentState;
        if (latest != null) {
          _emitState(
            latest.copyWith(
              favoriteFiles: result.items,
              favoritesMeta: _metaOfNodePage(result),
            ),
          );
        }
      case FileManagerSection.recycleBin:
        final window = _reloadWindow(
          loadedCount: current.recycleBin.length,
          meta: current.recycleMeta,
        );
        final spaceType = current.spaceType;
        final result = await _fetchSectionPage(
          (page, size) => _repository.listRecycleBinPage(
            spaceType: spaceType,
            page: page,
            size: size,
          ),
          page: window.page,
          size: window.size,
        );
        final latest = _currentState;
        if (latest != null) {
          _emitState(
            latest.copyWith(
              recycleBin: result.items,
              recycleMeta: _metaOfNodePage(result),
            ),
          );
        }
      default:
        await refreshFiles();
    }
  }

  /// 按当前分区刷新远端数据，不改变目录、视图模式和筛选条件。
  Future<void> refreshForRealtime() async {
    final current = state.asData?.value;
    if (current == null) return;
    await loadSection(current.section, background: true);
  }

  /// 切换个人空间/共享空间。
  Future<void> switchSpace(String newSpaceType) async {
    _clearSelection();
    _clearInspection();
    final navigation = _beginNavigation();
    await _runAction(FileOperation.switchSpace, () async {
      final current = state.asData?.value;
      if (current == null) return;

      final FileNodePage filesPage;
      SharedSpaceUsage? usage;
      // 空间切换回第 0 页，但保留用户已选的每页条数。
      if (newSpaceType == 'SHARED') {
        filesPage = await _repository.listSharedSpaceFilesPage(
          size: current.filePageSize,
        );
        usage = await _repository.getSharedSpaceUsage();
      } else {
        filesPage = await _repository.listFilesPage(size: current.filePageSize);
      }

      if (_isStaleNavigation(navigation) || !ref.mounted) {
        return;
      }
      _emitState(
        _liveOr(current).copyWith(
          files: filesPage.items,
          parentId: null,
          breadcrumbs: const [],
          sharedSpaceBreadcrumbs: const [],
          spaceType: newSpaceType,
          section: FileManagerSection.allFiles,
          sharedSpaceUsage: usage,
          sharedUploadedByMe: false,
          sharedSort: null,
          fileCategory: FileBrowserFileCategory.all,
          searchQuery: '',
          filePage: filesPage.page,
          filePageSize: filesPage.size,
          fileTotalElements: filesPage.totalElements,
          fileTotalPages: filesPage.totalPages,
        ),
      );
    });
  }

  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {
    _backgroundLoad = background;
    try {
      await _loadSectionInner(section);
    } finally {
      _backgroundLoad = false;
    }
  }

  /// 当前分区加载是否处于后台（实时触发）模式，供各 show* 动作读取。
  bool _backgroundLoad = false;

  Future<void> showRecentFiles({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.recent);
    _clearSelection();
    _clearInspection();
    await _runAction(FileOperation.loadRecent, () async {
      final current = _currentState;
      final meta = current?.recentMeta ?? const FilesSubPageMeta();
      final result = await _repository.listRecentFilesPage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      if (!ref.mounted) {
        return;
      }
      _emitState(
        _liveOr(current).copyWith(
          recentFiles: result.items,
          recentMeta: _metaOfNodePage(result),
        ),
      );
    });
  }

  /// 最近使用滚动续载。
  Future<void> loadMoreRecentFiles() => _loadMoreNodePage(
    operation: FileOperation.loadRecent,
    section: FileManagerSection.recent,
    metaOf: (state) => state.recentMeta,
    listOf: (state) => state.recentFiles,
    fetch:
        (page, size) => _repository.listRecentFilesPage(page: page, size: size),
    emit:
        (state, items, meta) =>
            state.copyWith(recentFiles: items, recentMeta: meta),
  );

  /// 与我共享滚动续载：下一页按 shareId 去重后追加。
  Future<void> loadMoreSharedWithMe() async {
    final current = _currentState;
    final meta = current?.sharedWithMeMeta;
    if (current == null ||
        meta == null ||
        current.isBusy ||
        current.sharedWithMe.length >= meta.totalElements ||
        meta.page + 1 >= meta.totalPages) {
      return;
    }
    await _runAction(FileOperation.loadShared, () async {
      final result = await _repository.listSharedWithMePage(
        page: meta.page + 1,
        size: meta.size,
      );
      final latest = _currentState;
      if (latest == null || latest.sharedWithMeMeta.page != meta.page) {
        return;
      }
      final loaded = latest.sharedWithMe;
      final seen = loaded.map((item) => item.shareId).toSet();
      final merged = <SharedFileItem>[
        ...loaded,
        ...result.items.where((item) => seen.add(item.shareId)),
      ];
      // 空页同样说明没有更多可见分享：钳住总数，避免按虚高的 totalElements 无限续载。
      final effectiveMeta =
          result.items.isEmpty
              ? FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: merged.length,
                totalPages: result.page + 1,
              )
              : FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: result.totalElements,
                totalPages: result.totalPages,
              );
      _emitState(
        latest.copyWith(sharedWithMe: merged, sharedWithMeMeta: effectiveMeta),
      );
    });
  }

  Future<void> showSharedWithMe({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.sharedWithMe);
    await _runAction(FileOperation.loadShared, () async {
      final current = _currentState;
      final meta = current?.sharedWithMeMeta ?? const FilesSubPageMeta();
      final result = await _repository.listSharedWithMePage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      if (!ref.mounted) {
        return;
      }
      _emitState(
        _liveOr(current).copyWith(
          sharedWithMe: result.items,
          sharedWithMeMeta: FilesSubPageMeta(
            page: result.page,
            size: result.size,
            totalElements: result.totalElements,
            totalPages: result.totalPages,
          ),
        ),
      );
    });
  }

  Future<void> showUploadQueue({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.uploadQueue);
    await _runAction(FileOperation.loadUploadQueue, () async {
      final current = _currentState;
      final meta = current?.uploadQueueMeta ?? const FilesSubPageMeta();
      final result = await _repository.listUploadQueuePage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      if (!ref.mounted) {
        return;
      }
      _emitState(
        _liveOr(current).copyWith(
          uploadQueue: result.items,
          uploadQueueMeta: FilesSubPageMeta(
            page: result.page,
            size: result.size,
            totalElements: result.totalElements,
            totalPages: result.totalPages,
          ),
        ),
      );
    });
  }

  Future<void> openFolder(
    FileNode folder, {
    List<FileNode>? breadcrumbs,
  }) async {
    if (!folder.isFolder) {
      return;
    }
    _clearSelection();
    _clearInspection();
    final navigation = _beginNavigation();
    await _runAction(FileOperation.openFolder, () async {
      final current = state.asData?.value;
      final category = current?.fileCategory ?? FileBrowserFileCategory.all;
      final filesPage = await _listFilePageForSpace(
        spaceType: current?.spaceType ?? 'PERSONAL',
        parentId: folder.id,
        category: category,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navigation) || !ref.mounted) {
        return;
      }
      final preservedSection =
          current?.section == FileManagerSection.sharedSpace
              ? FileManagerSection.sharedSpace
              : FileManagerSection.allFiles;
      _emitState(
        _liveOr(current).copyWith(
          files: filesPage.items,
          parentId: folder.id,
          breadcrumbs: breadcrumbs ?? [...?current?.breadcrumbs, folder],
          section: preservedSection,
          searchQuery: '',
          fileCategory: category,
          filePage: filesPage.page,
          filePageSize: filesPage.size,
          fileTotalElements: filesPage.totalElements,
          fileTotalPages: filesPage.totalPages,
        ),
      );
    });
  }

  Future<void> goToRoot() async {
    _clearSelection();
    _clearInspection();
    final navigation = _beginNavigation();
    await _runAction(FileOperation.navigateToRoot, () async {
      final current = state.asData?.value;
      final category = current?.fileCategory ?? FileBrowserFileCategory.all;
      final filesPage = await _listFilePageForSpace(
        spaceType: current?.spaceType ?? 'PERSONAL',
        category: category,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navigation) || !ref.mounted) {
        return;
      }
      final preservedSection =
          current?.section == FileManagerSection.sharedSpace
              ? FileManagerSection.sharedSpace
              : FileManagerSection.allFiles;
      _emitState(
        _liveOr(current).copyWith(
          files: filesPage.items,
          parentId: null,
          breadcrumbs: const [],
          section: preservedSection,
          searchQuery: '',
          fileCategory: category,
          filePage: filesPage.page,
          filePageSize: filesPage.size,
          fileTotalElements: filesPage.totalElements,
          fileTotalPages: filesPage.totalPages,
        ),
      );
    });
  }

  Future<void> goToParent() async {
    final breadcrumbs = state.asData?.value.breadcrumbs;
    if (breadcrumbs == null || breadcrumbs.isEmpty) {
      return;
    }
    if (breadcrumbs.length == 1) {
      await goToRoot();
      return;
    }
    await goToBreadcrumb(breadcrumbs.length - 2);
  }

  Future<void> goToBreadcrumb(int index) async {
    final current = state.asData?.value;
    if (current == null || index < 0 || index >= current.breadcrumbs.length) {
      return;
    }
    _clearSelection();
    _clearInspection();
    final navigation = _beginNavigation();
    await _runAction(FileOperation.changeDirectory, () async {
      final currentState = state.asData?.value;
      if (currentState == null ||
          index < 0 ||
          index >= currentState.breadcrumbs.length) {
        return;
      }
      final target = currentState.breadcrumbs[index];
      final filesPage = await _listFilePageForSpace(
        spaceType: currentState.spaceType,
        parentId: target.id,
        category: currentState.fileCategory,
        size: currentState.filePageSize,
      );
      if (_isStaleNavigation(navigation) || !ref.mounted) {
        return;
      }
      final preservedSection =
          currentState.section == FileManagerSection.sharedSpace
              ? FileManagerSection.sharedSpace
              : FileManagerSection.allFiles;
      _emitState(
        _liveOr(currentState).copyWith(
          files: filesPage.items,
          parentId: target.id,
          breadcrumbs: currentState.breadcrumbs.take(index + 1).toList(),
          section: preservedSection,
          searchQuery: '',
          filePage: filesPage.page,
          filePageSize: filesPage.size,
          fileTotalElements: filesPage.totalElements,
          fileTotalPages: filesPage.totalPages,
        ),
      );
    });
  }

  Future<void> setFileCategory(FileBrowserFileCategory category) async {
    _clearSelection();
    _clearInspection();
    final current = state.asData?.value;
    if (current != null &&
        (current.section != FileManagerSection.allFiles ||
            current.spaceType == 'SHARED')) {
      // 最近/收藏/回收站与共享空间的分类条件没有服务端参数，列表又已在内存里：
      // 只改过滤条件，既不发请求，也不把用户踢回全部文件。
      _emitState(current.copyWith(fileCategory: category));
      return;
    }
    if (current != null && current.fileCategory.apiValue == category.apiValue) {
      // 只在前端生效的分类之间切换（全部 ↔ 文件夹）时服务端参数没变，
      // 手上的整页数据仍然有效，再发一次请求只会白闪一下加载态。
      _emitState(current.copyWith(fileCategory: category));
      return;
    }
    final navigation = _beginNavigation();
    await _runAction(FileOperation.filterFileType, () async {
      final filesPage = await _listFilePageForSpace(
        spaceType: current?.spaceType ?? 'PERSONAL',
        parentId: current?.parentId,
        category: category,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navigation) || !ref.mounted) {
        return;
      }
      _emitState(
        _liveOr(current).copyWith(
          files: filesPage.items,
          fileCategory: category,
          filePage: filesPage.page,
          filePageSize: filesPage.size,
          fileTotalElements: filesPage.totalElements,
          fileTotalPages: filesPage.totalPages,
        ),
      );
    });
  }

  /// 无感续载：滚动近底时追加主列表下一页（保留当前目录/空间/分类
  /// 上下文）；上下文在请求期间变化则丢弃结果。
  Future<void> loadMoreFiles() async {
    final current = state.asData?.value;
    if (current == null ||
        current.isBusy ||
        current.filePage + 1 >= current.fileTotalPages) {
      return;
    }
    await _runAction(FileOperation.refresh, () async {
      final result = await _listFilePageForSpace(
        spaceType: current.spaceType,
        parentId: current.parentId,
        category: current.fileCategory,
        page: current.filePage + 1,
        size: current.filePageSize,
      );
      final latest = _currentState;
      if (latest == null ||
          latest.parentId != current.parentId ||
          latest.spaceType != current.spaceType ||
          latest.filePage != current.filePage) {
        return;
      }
      _emitState(
        latest.copyWith(
          files: [...latest.files, ...result.items],
          filePage: result.page,
          fileTotalElements: result.totalElements,
          fileTotalPages: result.totalPages,
        ),
      );
    });
  }

  /// 跳转到主列表指定页：refreshFiles 按目标页重放窗口（向前收缩、
  /// 向后扩页），页式导航语义；正在加载或分区不符时忽略。
  Future<void> goToFilePage(int page) async {
    final current = state.asData?.value;
    if (current == null ||
        current.isBusy ||
        page < 0 ||
        page >= current.fileTotalPages ||
        page == current.filePage) {
      return;
    }
    state = AsyncData(current.copyWith(filePage: page));
    await refreshFiles();
  }

  /// 调整主列表每页条数：回到第 0 页重放。
  Future<void> setFilePageSize(int size) async {
    final current = state.asData?.value;
    if (current == null || current.isBusy || size == current.filePageSize) {
      return;
    }
    state = AsyncData(current.copyWith(filePageSize: size, filePage: 0));
    await refreshFiles();
  }
}

/// 提供文件模块的存储摘要只读视图。
final fileStorageStatsProvider = FutureProvider<FileStorageStats>((ref) {
  ref.watch(sessionEpochProvider);
  return ref.watch(fileApiProvider).storageStats();
});

/// 批量复制结果；逐项提交后失败时，已完成副本不会回滚。
class FileBatchCopyResult {
  const FileBatchCopyResult({required this.completed, required this.failed});

  final int completed;
  final int failed;

  bool get hasFailures => failed > 0;
}

/// 定向分享批量转存结果；失败的已提交副本不会回滚。
class FileBatchTransferResult {
  const FileBatchTransferResult({
    required this.completed,
    required this.failed,
  });

  final int completed;
  final int failed;

  bool get hasFailures => failed > 0;
}

extension FileBrowserCopyActions on FileBrowserController {
  FileShareTransferRepository get _shareTransferRepository {
    final repository = _repository;
    if (repository is! FileShareTransferRepository) {
      throw const AppException(
        code: AppErrorCodes.operationFailed,
        message: AppErrorCodes.operationFailed,
      );
    }
    return repository as FileShareTransferRepository;
  }

  void _requireTransferableShare(SharedFileItem item) {
    if (!item.canTransfer) {
      throw const AppException(
        code: AppErrorCodes.forbidden,
        message: AppErrorCodes.forbidden,
      );
    }
  }

  Future<ShareTransferResult> transferShare(
    SharedFileItem item, {
    String? targetParentId,
  }) async {
    return _runAction(FileOperation.copy, () async {
      _requireTransferableShare(item);
      final result = await _shareTransferRepository.transferShare(
        shareId: item.shareId,
        targetParentId: targetParentId,
      );
      registerFileEcho([result.targetNodeId]);
      return result;
    });
  }

  /// 批量转存按选择顺序逐项提交，避免并发复制放大后端负载。
  Future<FileBatchTransferResult> transferShares(
    Iterable<SharedFileItem> items, {
    String? targetParentId,
  }) async {
    final shares = items.toList(growable: false);
    if (shares.isEmpty) {
      return const FileBatchTransferResult(completed: 0, failed: 0);
    }
    return _runAction(FileOperation.copy, () async {
      final repository = _shareTransferRepository;
      var completed = 0;
      var failed = 0;
      Object? lastError;
      final transferredIds = <String>[];
      for (final item in shares) {
        try {
          _requireTransferableShare(item);
          final result = await repository.transferShare(
            shareId: item.shareId,
            targetParentId: targetParentId,
          );
          transferredIds.add(result.targetNodeId);
          completed++;
        } on Object catch (error) {
          failed++;
          lastError = error;
        }
      }
      registerFileEcho(transferredIds);
      if (lastError != null) {
        _recordActionError(FileOperation.copy, lastError);
      }
      return FileBatchTransferResult(completed: completed, failed: failed);
    });
  }

  /// 复制文件到目标目录；spaceType 为空时沿用后端旧契约。
  Future<void> copyFile(
    FileNode file,
    String? targetParentId, {
    String? spaceType,
  }) async {
    registerFileEcho([file.id]);
    await _runAction(FileOperation.copy, () async {
      await _repository.copyFile(
        fileId: file.id,
        targetParentId: targetParentId,
        spaceType: spaceType,
      );
      _clearSelection();
      await refreshFileNodesForCurrentSection();
    });
  }

  /// 将选中文件逐个复制到个人空间根目录，并显式传递目标空间。
  Future<FileBatchCopyResult> copyFilesToPersonal(
    Iterable<FileNode> files,
  ) async {
    final nodes = files.toList(growable: false);
    if (nodes.isEmpty) {
      return const FileBatchCopyResult(completed: 0, failed: 0);
    }
    return _runAction(FileOperation.copy, () async {
      var completed = 0;
      var failed = 0;
      Object? lastError;
      for (final node in nodes) {
        try {
          await _repository.copyFile(fileId: node.id, spaceType: 'PERSONAL');
          completed++;
        } on Object catch (error) {
          failed++;
          lastError = error;
        }
      }
      if (lastError != null) {
        _recordActionError(FileOperation.copy, lastError);
      }
      _clearSelection();
      try {
        await refreshFileNodesForCurrentSection();
      } on Object catch (error) {
        // 副本已经逐项提交成功，列表刷新失败不能把已完成结果改报为全部失败。
        _recordActionError(FileOperation.copy, error);
      }
      return FileBatchCopyResult(completed: completed, failed: failed);
    });
  }

  /// 将现有媒体文件重新提交识别，不创建第二份文件节点。
  Future<void> reprocessFile(FileNode file) async {
    await _runAction(FileOperation.importMedia, () async {
      final repository = _repository;
      if (repository is! FileReprocessRepository) {
        throw UnsupportedError('reprocessFile');
      }
      await (repository as FileReprocessRepository).reprocessFile(file.id);
      notifyTaskSubmitted();
      await refreshFileNodesForCurrentSection();
    });
  }
}

/// 同级目录内去重命名：重名时以数字递增补充（新建文件夹 / 新建文件夹 2 ...）。
String dedupeFolderName(String base, Iterable<FileNode> siblings) {
  final names = siblings.where((n) => n.isFolder).map((n) => n.name).toSet();
  if (!names.contains(base)) {
    return base;
  }
  var index = 2;
  while (names.contains('$base $index')) {
    index++;
  }
  return '$base $index';
}

/// 就地新建文件夹草稿态。
extension FileBrowserFolderDraftActions on FileBrowserController {
  /// 进入新建态：[baseName] 为本地化默认名（调用侧先经 dedupeFolderName 去重）。
  void beginFolderCreation(String baseName) {
    final current = _currentState;
    if (current == null || current.draftFolderName != null) {
      return;
    }
    _emitState(current.copyWith(draftFolderName: baseName));
  }

  void cancelFolderCreation() {
    final current = _currentState;
    if (current == null || current.draftFolderName == null) {
      return;
    }
    _emitState(current.copyWith(draftFolderName: null));
  }

  /// 提交新建：空名回落默认名，提交前按当前同级再次去重。
  Future<void> commitFolderCreation(String name) async {
    final current = _currentState;
    if (current == null || current.draftFolderName == null) {
      return;
    }
    final base = current.draftFolderName!;
    final trimmed = name.trim();
    final finalName = dedupeFolderName(
      trimmed.isEmpty ? base : trimmed,
      current.files,
    );
    _emitState(current.copyWith(draftFolderName: null));
    await createFolder(finalName);
  }

  /// 登记一次本地文件变更（供实时回声抑制查询）。
  void registerFileEcho(Iterable<String> fileIds) {
    final expiry = DateTime.now().add(FileBrowserController._fileEchoWindow);
    for (final fileId in fileIds) {
      _recentFileEchoes[fileId] = expiry;
    }
  }

  /// 判断一批资源是否全部命中本地回声窗口；
  /// 顺带清理过期条目。空集返回 false（保守走刷新）。
  bool matchesRecentFileEchoes(Set<String> fileIds) {
    final now = DateTime.now();
    _recentFileEchoes.removeWhere((_, expiry) => expiry.isBefore(now));
    if (fileIds.isEmpty) {
      return false;
    }
    return fileIds.every(_recentFileEchoes.containsKey);
  }
}

/// 把已加载节点里的收藏标记翻到目标值，供星标乐观更新与失败回滚共用。
List<FileNode> _flagFavorite(
  List<FileNode> nodes,
  String fileId,
  bool favorited,
) {
  return [
    for (final node in nodes)
      node.id == fileId ? node.copyWith(favorited: favorited) : node,
  ];
}

/// 分页窗口与元数据的纯映射助手。
///
/// 这两个方法不碰 `state`，放在独立 part 里是为了给主类腾出行预算：主类已贴近 1200 行
/// 架构上限（`test/architecture/dart_source_size_test.dart`），而子页态覆盖缺陷的修复
/// 必须在主类里新增两个要写 `state` 的回写助手（`state` 是受保护成员，只能在类内写）。
extension FileBrowserPageMappers on FileBrowserController {
  /// 续载过的分区按已载入条数整窗重取；未续载时维持当前页窗。
  ///
  /// 跳页与改每页条数都会先把 `meta.page` 归 0，不会误判成续载态。
  ({int page, int size}) _reloadWindow({
    required int loadedCount,
    required FilesSubPageMeta meta,
  }) {
    final accumulated = meta.page > 0 && loadedCount > meta.size;
    return (
      page: accumulated ? 0 : meta.page,
      size: accumulated ? loadedCount : meta.size,
    );
  }

  FilesSubPageMeta _metaOfNodePage(FileNodePage page) {
    return FilesSubPageMeta(
      page: page.page,
      size: page.size,
      totalElements: page.totalElements,
      totalPages: page.totalPages,
    );
  }

  /// 可选初始化请求：失败（含测试假体的 UnimplementedError）时回落默认值。
  Future<T> _optionalOr<T>(Future<T> Function() call, T fallback) async {
    try {
      return await call();
    } on Object {
      return fallback;
    }
  }
}

const _externalBrowseTimeout = Duration(seconds: 30);

extension FileBrowserIntegrationActions on FileBrowserController {
  Future<ExternalStorageAccount> createExternalStorage({
    required String provider,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    return _runAction(FileOperation.addExternalStorage, () async {
      final account = await _repository.createExternalStorage(
        provider: provider,
        displayName: displayName,
        encryptedCredentials: encryptedCredentials,
      );
      await showExternalStorage();
      return account;
    });
  }

  Future<void> disableExternalStorage(ExternalStorageAccount account) async {
    await _runAction(FileOperation.disableExternalStorage, () async {
      await _repository.disableExternalStorage(account.id);
      await showExternalStorage();
    });
  }

  Future<void> deleteExternalStorage(ExternalStorageAccount account) async {
    await _runAction(FileOperation.deleteMount, () async {
      await _repository.deleteExternalStorage(account.id);
      await showExternalStorage();
    });
  }

  Future<void> updateExternalStorage({
    required String accountId,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    await _runAction(FileOperation.updateExternalStorage, () async {
      await _repository.updateExternalStorage(
        accountId: accountId,
        displayName: displayName,
        encryptedCredentials: encryptedCredentials,
      );
      await showExternalStorage();
    });
  }

  Future<void> browseExternalStorage(
    String accountId, {
    String path = '/',
    int? page,
    int? size,
  }) async {
    await _loadExternalDirectory(
      accountId,
      path,
      operationLabel: FileOperation.browseRemoteDirectory,
      loadSpace: true,
      page: page,
      size: size,
    );
  }

  Future<void> browseExternalSubdirectory(String accountId, String path) async {
    await _loadExternalDirectory(
      accountId,
      path,
      operationLabel: FileOperation.openRemoteSubdirectory,
    );
  }

  void closeExternalBrowse() {
    _externalBrowseRequestGeneration++;
    final current = _currentState;
    if (current == null) {
      return;
    }
    _emitState(
      current.copyWith(
        externalFiles: const [],
        externalBrowsePath: null,
        externalBrowseAccountId: null,
        clearExternalSpace: true,
        isExternalBrowseLoading: false,
        clearExternalBrowseError: true,
      ),
    );
  }

  Future<void> _loadExternalDirectory(
    String accountId,
    String path, {
    required FileOperation operationLabel,
    bool loadSpace = false,
    int? page,
    int? size,
  }) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final requestGeneration = ++_externalBrowseRequestGeneration;
    _emitState(
      current.copyWith(
        externalFiles: const [],
        externalBrowsePath: path,
        externalBrowseAccountId: accountId,
        clearExternalSpace: loadSpace,
        isExternalBrowseLoading: true,
        clearExternalBrowseError: true,
      ),
    );

    try {
      await _runAction(operationLabel, () async {
        final spaceFuture =
            loadSpace
                ? _loadExternalSpaceSafely(accountId)
                : Future<ExternalSpaceUsage?>.value(
                  _currentState?.externalSpace,
                );
        final externalMeta =
            _currentState?.externalMeta ?? const FilesSubPageMeta();
        final browseResult = await _repository
            .browseExternalStoragePage(
              accountId,
              path,
              page: page ?? 0,
              size: size ?? externalMeta.size,
            )
            .timeout(_externalBrowseTimeout);
        final files = browseResult.items;
        final space = await spaceFuture;
        if (requestGeneration != _externalBrowseRequestGeneration) {
          return;
        }
        final latest = _currentState;
        if (latest == null) {
          return;
        }
        if (latest.section != FileManagerSection.externalStorage ||
            latest.externalBrowseAccountId != accountId ||
            latest.externalBrowsePath != path) {
          _emitState(latest.copyWith(isExternalBrowseLoading: false));
          return;
        }
        _emitState(
          latest.copyWith(
            externalFiles: files,
            externalMeta: browseResult.meta,
            externalBrowsePath: path,
            externalBrowseAccountId: accountId,
            externalSpace: space,
            isExternalBrowseLoading: false,
            clearExternalBrowseError: true,
          ),
        );
      });
    } catch (error) {
      if (requestGeneration == _externalBrowseRequestGeneration) {
        final latest = _currentState;
        if (latest != null) {
          _emitState(
            latest.copyWith(
              isExternalBrowseLoading: false,
              externalBrowseError: userFacingErrorText(error),
            ),
          );
        }
      }
      rethrow;
    }
  }

  /// 外部存储浏览滚动续载：同目录下一页按路径去重后追加。与
  /// `_loadExternalDirectory` 不同，续载不清空已列条目、不进 loading 态，
  /// 只借用同一代际号丢弃被目录切换作废的回包。
  Future<void> loadMoreExternalBrowse() async {
    final current = _currentState;
    if (current == null ||
        current.isBusy ||
        current.externalFiles.length >= current.externalMeta.totalElements ||
        current.externalBrowseAccountId == null) {
      return;
    }
    final accountId = current.externalBrowseAccountId!;
    final path = current.externalBrowsePath ?? '/';
    final meta = current.externalMeta;
    final requestGeneration = ++_externalBrowseRequestGeneration;
    await _runAction(FileOperation.browseRemoteDirectory, () async {
      final result = await _repository
          .browseExternalStoragePage(
            accountId,
            path,
            page: meta.page + 1,
            size: meta.size,
          )
          .timeout(_externalBrowseTimeout);
      if (requestGeneration != _externalBrowseRequestGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest == null ||
          latest.externalBrowseAccountId != accountId ||
          latest.externalBrowsePath != path ||
          latest.externalMeta.page != meta.page) {
        return;
      }
      final loaded = latest.externalFiles;
      final seen = loaded.map((item) => item.path).toSet();
      _emitState(
        latest.copyWith(
          externalFiles: <ExternalFileItem>[
            ...loaded,
            ...result.items.where((item) => seen.add(item.path)),
          ],
          externalMeta: result.meta,
        ),
      );
    });
  }

  Future<ExternalSpaceUsage?> _loadExternalSpaceSafely(String accountId) async {
    try {
      return await _repository
          .getExternalStorageSpace(accountId)
          .timeout(_externalBrowseTimeout);
    } on Exception {
      return null;
    }
  }

  /// 测试外部存储连接。
  Future<void> testExternalStorageConnection(String accountId) async {
    await _repository
        .testExternalStorageConnection(accountId)
        .timeout(_externalBrowseTimeout);
    await showExternalStorage();
  }

  /// 开始 OAuth 授权并返回授权 URL。
  Future<String> startExternalOAuth({
    required String connectorCode,
    required String accountId,
  }) {
    return _repository
        .startExternalOAuth(connectorCode: connectorCode, accountId: accountId)
        .timeout(const Duration(seconds: 20));
  }

  Future<void> createImportTask(
    String accountId,
    String sourcePath, {
    required String sourceKind,
    String? spaceType,
  }) {
    final targetSpace = spaceType ?? 'PERSONAL';
    return _runLockedMutation(
      'createImport:$accountId:$sourcePath:$sourceKind:$targetSpace',
      () async {
        await _runAction(FileOperation.createImportTask, () async {
          final current = _currentState;
          // 目标父目录只在“导入到当前空间”时有效：跨空间导入必须落到目标空间根目录，
          // 否则会把另一空间的文件夹 ID 传给后端。
          final sameSpace = targetSpace == (current?.spaceType ?? 'PERSONAL');
          final task = await _repository.createImportTask(
            accountId,
            sourcePath: sourcePath,
            sourceKind: sourceKind,
            targetParentId: sameSpace ? current?.parentId : null,
            spaceType: targetSpace,
          );
          final live = _liveOr(current);
          _emitState(
            live.copyWith(
              importTasks: [
                task,
                ...live.importTasks.where((item) => item.id != task.id),
              ],
            ),
          );
        });
        await showImportTasks();
      },
    );
  }

  Future<void> showImportTasks({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.importTasks);
    await _runAction(FileOperation.loadImportTasks, () async {
      final current = _currentState;
      final meta = current?.importMeta ?? const FilesSubPageMeta();
      final result = await _repository.listImportTasksPage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      if (!uploadRef.mounted) {
        return;
      }
      _emitState(
        _liveOr(current).copyWith(
          importTasks: result.items,
          importMeta: FilesSubPageMeta(
            page: result.page,
            size: result.size,
            totalElements: result.totalElements,
            totalPages: result.totalPages,
          ),
        ),
      );
    });
    _startImportTaskPolling();
  }

  /// 导入任务滚动续载：下一页按任务 id 去重后追加，续载后继续轮询进度。
  Future<void> loadMoreImportTasks() async {
    final current = _currentState;
    if (current == null ||
        current.isBusy ||
        current.importTasks.length >= current.importMeta.totalElements) {
      return;
    }
    final meta = current.importMeta;
    await _runAction(FileOperation.loadImportTasks, () async {
      final result = await _repository.listImportTasksPage(
        page: meta.page + 1,
        size: meta.size,
      );
      final latest = _currentState;
      if (latest == null || latest.importMeta.page != meta.page) {
        return;
      }
      final loaded = latest.importTasks;
      final seen = loaded.map((task) => task.id).toSet();
      _emitState(
        latest.copyWith(
          importTasks: <ImportTask>[
            ...loaded,
            ...result.items.where((task) => seen.add(task.id)),
          ],
          importMeta: FilesSubPageMeta(
            page: result.page,
            size: result.size,
            totalElements: result.totalElements,
            totalPages: result.totalPages,
          ),
        ),
      );
    });
    _startImportTaskPolling();
  }

  Future<bool> refreshImportTasksForRealtime() async {
    final current = _currentState;
    if (current == null || current.section != FileManagerSection.importTasks) {
      return false;
    }
    final updated = await _mergeFirstPageImportTasks();
    _startImportTaskPolling();
    return updated;
  }

  void _startImportTaskPolling() {
    final current = _currentState;
    final shouldPoll =
        current != null &&
        current.section == FileManagerSection.importTasks &&
        current.importTasks.any((task) => task.isActive);
    if (!shouldPoll) {
      _stopImportTaskPolling();
      return;
    }
    _importTaskPollTimer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_refreshImportTasksForPolling()),
    );
  }

  void _stopImportTaskPolling() {
    _importTaskPollTimer?.cancel();
    _importTaskPollTimer = null;
  }

  Future<void> _refreshImportTasksForPolling() async {
    if (_importPollInFlight) {
      return;
    }
    final current = _currentState;
    if (current == null || current.section != FileManagerSection.importTasks) {
      _stopImportTaskPolling();
      return;
    }
    _importPollInFlight = true;
    try {
      await _mergeFirstPageImportTasks();
    } on Exception {
      // 实时通道仍可继续推送状态，轮询失败不覆盖当前任务数据。
    } finally {
      _importPollInFlight = false;
    }
    _startImportTaskPolling();
  }

  /// 拉取首页最新导入任务并按 id 合并到当前已翻页列表，防止轮询或实时刷新擦除已加载的后续页。
  Future<bool> _mergeFirstPageImportTasks() async {
    final current = _currentState;
    if (current == null || current.section != FileManagerSection.importTasks) {
      return false;
    }
    final pageSize = current.importMeta.size > 0 ? current.importMeta.size : 20;
    final result = await _repository.listImportTasksPage(
      page: 0,
      size: pageSize,
    );
    final latest = _currentState;
    if (!uploadRef.mounted ||
        latest == null ||
        latest.section != FileManagerSection.importTasks) {
      return false;
    }
    final freshById = <String, ImportTask>{
      for (final task in result.items) task.id: task,
    };
    final seen = <String>{};
    final merged = <ImportTask>[
      for (final task in result.items)
        if (seen.add(task.id)) task,
      for (final existing in latest.importTasks)
        if (seen.add(existing.id)) freshById[existing.id] ?? existing,
    ];
    final nextMeta = FilesSubPageMeta(
      page: latest.importMeta.page,
      size: result.size,
      totalElements: result.totalElements,
      totalPages: result.totalPages,
    );
    _emitState(latest.copyWith(importTasks: merged, importMeta: nextMeta));
    return true;
  }

  void _startUploadQueuePolling() {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final hasActive = current.localUploadTasks.any(
      (task) => !FileBrowserState.isTerminalUploadStatus(task.status),
    );
    if (hasActive) {
      if (_uploadQueuePollTimer != null) {
        return;
      }
      _uploadQueuePollTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refreshUploadQueueForBadge(),
      );
    } else {
      _stopUploadQueuePolling();
    }
  }

  void _stopUploadQueuePolling() {
    _uploadQueuePollTimer?.cancel();
    _uploadQueuePollTimer = null;
  }

  Future<void> _refreshUploadQueueForBadge() async {
    if (_refreshingUploadQueueForBadge) {
      return;
    }
    final current = _currentState;
    if (current == null) {
      return;
    }
    _refreshingUploadQueueForBadge = true;
    try {
      final uploadQueue = await _repository.listUploadQueue();
      if (!uploadRef.mounted) {
        return;
      }
      final live = _liveOr(current);
      // 仅更新角标依赖的活跃队列，若当前正停留在上传队列分页视图则保留已有翻页元信息。
      _emitState(live.copyWith(uploadQueue: uploadQueue));
    } on Exception {
      // 轮询失败不中断流程
    } finally {
      _refreshingUploadQueueForBadge = false;
    }
    if (uploadRef.mounted) {
      _startUploadQueuePolling();
    }
  }

  Future<void> cancelImportTask(ImportTask task) async {
    if (!task.canCancel) {
      return;
    }
    await _runAction(FileOperation.cancelImportTask, () async {
      final current = _currentState;
      if (current != null) {
        _emitState(
          current.copyWith(
            importTasks:
                current.importTasks
                    .map(
                      (item) =>
                          item.id == task.id
                              ? item.copyWith(status: 'CANCELLING')
                              : item,
                    )
                    .toList(),
          ),
        );
      }
      await _repository.cancelImportTask(task.id);
      await showImportTasks();
    });
  }

  Future<void> deleteImportTask(ImportTask task) async {
    await _runAction(FileOperation.deleteImportTask, () async {
      await _repository.cancelImportTask(task.id);
      await showImportTasks();
    });
  }
}
