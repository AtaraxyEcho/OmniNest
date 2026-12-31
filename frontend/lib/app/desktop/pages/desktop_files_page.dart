import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:omninest/app/desktop/desktop_backdrop_layer.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_import_filter.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_code_l10n.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/download_url_opener.dart';
import 'package:omninest/core/utils/file_saver.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/files/application/file_download_url_provider.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart'
    show ExternalFileItem, ExternalStorageConnector;
import 'package:omninest/features/files/domain/file_repository.dart'
    show FileDuplicateCleanupRepository;
import 'package:omninest/features/files/domain/file_preview_target.dart';
import 'package:omninest/features/files/presentation/pages/external_file_preview_page.dart';
import 'package:omninest/features/files/presentation/widgets/file_thumbnail.dart';
import 'package:omninest/features/files/presentation/widgets/shared_folder_browser.dart';
import 'package:omninest/platform/browser_file_drop_target.dart';
import 'package:omninest/platform/file_pick.dart';
import 'package:omninest/platform/platform_capabilities.dart';

part 'desktop_files_actions.dart';
part 'desktop_files_rail.dart';
part 'desktop_files_grid.dart';
part 'desktop_files_rows.dart';
part 'desktop_files_storage.dart';
part 'desktop_files_table.dart';
part 'desktop_files_external.dart';

/// 桌面文件页（样例 `Files.tsx`）。
class DesktopFilesPage extends ConsumerStatefulWidget {
  const DesktopFilesPage({
    this.initialSection,
    this.initialFolderId,
    this.initialFolderName,
    this.initialOAuthStatus,
    super.key,
  });

  /// `?section=` 深链（工具总入口按分区直达）。
  final FileManagerSection? initialSection;
  final String? initialFolderId;
  final String? initialFolderName;

  /// `?oauth=success|error` 外部存储 OAuth 回调结果标记。
  final String? initialOAuthStatus;

  @override
  ConsumerState<DesktopFilesPage> createState() => _DesktopFilesPageState();
}

class _DesktopFilesPageState extends ConsumerState<DesktopFilesPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _pageFocus = FocusNode(debugLabel: 'desktop-files');

  static const double _defaultRailWidth = 244.0;
  double _railWidth = _defaultRailWidth;
  FileManagerSection? _appliedSection;
  String? _appliedFolderId;
  String? _appliedOAuthStatus;
  String? _selectionAnchorId;
  bool _dragging = false;
  bool _userOverrodeRecentSort = false;
  String? _externalHoverId;
  String? _renamingNodeId;
  Timer? _expandTimer;
  final Map<String, GlobalKey> _folderKeys = <String, GlobalKey>{};

  void _beginRename(
    FileBrowserController controller,
    FileBrowserState? state,
    FileNode node,
  ) {
    if (state != null && state.viewMode != FileBrowserViewMode.grid) {
      setState(() => _renamingNodeId = node.id);
      return;
    }
    unawaited(_showRenameDialog(context, controller, node));
  }

  void _cancelInlineRename() {
    if (_renamingNodeId != null) {
      setState(() => _renamingNodeId = null);
    }
  }

  Future<void> _commitInlineRename(
    FileBrowserController controller,
    FileNode node,
    String rawName,
  ) async {
    final nextName = rawName.trim();
    setState(() => _renamingNodeId = null);
    if (nextName.isEmpty || nextName == node.name) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    try {
      await controller.renameFile(node, nextName);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.filesRename, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  @override
  void dispose() {
    _expandTimer?.cancel();
    _search.dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  void _setDragging(bool value) {
    if (!mounted || _dragging == value) {
      return;
    }
    setState(() => _dragging = value);
  }

  void _setUserOverrodeRecentSort(bool value) {
    if (!mounted || _userOverrodeRecentSort == value) {
      return;
    }
    setState(() => _userOverrodeRecentSort = value);
  }

  GlobalKey _folderKey(String id) {
    if (_folderKeys.length > 120) {
      _folderKeys.removeWhere(
        (keyId, key) => keyId != id && key.currentContext == null,
      );
    }
    return _folderKeys.putIfAbsent(id, GlobalKey.new);
  }

  String? _folderAt(Offset globalPosition) {
    for (final entry in _folderKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) {
        continue;
      }
      final origin = box.localToGlobal(Offset.zero);
      if ((origin & box.size).contains(globalPosition)) {
        return entry.key;
      }
    }
    return null;
  }

  void _trackExternalHover(
    Offset globalPosition,
    FileBrowserController controller,
  ) {
    final id = _folderAt(globalPosition);
    if (id == _externalHoverId) {
      return;
    }
    _expandTimer?.cancel();
    _expandTimer = null;
    if (mounted) {
      setState(() => _externalHoverId = id);
    }
    if (id == null) {
      return;
    }
    _expandTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _externalHoverId != id) {
        return;
      }
      final state = ref.read(fileBrowserControllerProvider).asData?.value;
      final folder = state?.files.where((node) => node.id == id).firstOrNull;
      if (folder != null && folder.isFolder) {
        _clearExternalHover();
        _runNavAction(
          () =>
              state?.spaceType == 'SHARED'
                  ? controller.openSharedSpaceFolder(folder)
                  : controller.openFolder(folder),
        );
      }
    });
  }

  void _clearExternalHover() {
    _expandTimer?.cancel();
    _expandTimer = null;
    if (!mounted || _externalHoverId == null) {
      return;
    }
    setState(() => _externalHoverId = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final controller = ref.read(fileBrowserControllerProvider.notifier);

    // 拆分订阅：将传输进度等高频状态隔离至局部 Consumer，避免无关字段触发整页重建。
    final loadPhase = ref.watch(
      fileBrowserControllerProvider.select((async) {
        return (
          hasValue: async.hasValue,
          isLoading: async.isLoading && !async.hasValue,
          hasError: async.hasError && !async.hasValue,
          error: async.hasError && !async.hasValue ? async.error : null,
        );
      }),
    );
    final section = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.section ?? FileManagerSection.allFiles,
      ),
    );
    final grid = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.viewMode == FileBrowserViewMode.grid,
      ),
    );
    final spaceType = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.spaceType,
      ),
    );
    final selected = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.selectedFileIds ?? const <String>{},
      ),
    );
    final lastActionError = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.lastActionError,
      ),
    );
    final contentSignature = ref.watch(
      fileBrowserControllerProvider.select((async) {
        final value = async.asData?.value;
        if (value == null) return null;
        return (
          isBusy: value.isBusy,
          draftFolderName: value.draftFolderName,
          searchQuery: value.searchQuery,
          fileCategory: value.fileCategory,
          sortBy: value.sortBy,
          sortAscending: value.sortAscending,
          files: value.files,
          favoriteFiles: value.favoriteFiles,
          recentFiles: value.recentFiles,
          recycleBin: value.recycleBin,
          parentId: value.parentId,
          breadcrumbs: value.breadcrumbs,
          sharedSpaceBreadcrumbs: value.sharedSpaceBreadcrumbs,
          sharedSpaceUsage: value.sharedSpaceUsage,
          sharedUploadedByMe: value.sharedUploadedByMe,
          sharedSort: value.sharedSort,
          totalCount: _totalCount(value, value.section),
          currentPage: _currentPage(value, value.section),
          pageSize: _pageSize(value, value.section),
          // 仅在对应子分区活跃时订阅该分区列表，其余分区交由独立悬浮卡订阅传输进度。
          sectionPayload: switch (value.section) {
            FileManagerSection.uploadQueue => (
              value.uploadQueue,
              value.uploadQueueMeta,
              _transfers(value),
            ),
            FileManagerSection.externalStorage => (
              value.externalAccounts,
              value.externalFiles,
              value.externalBrowseAccountId,
              value.externalBrowseError,
              value.externalMeta,
              value.externalSpace,
              value.isExternalBrowseLoading,
              value.externalBrowsePath,
            ),
            FileManagerSection.myShares ||
            FileManagerSection.shareManagement => (
              value.myShares,
              value.shareLinks,
              value.shareScopeAll,
              value.sharesMeta,
            ),
            FileManagerSection.sharedWithMe => value.sharedWithMe,
            FileManagerSection.importTasks => value.importTasks,
            FileManagerSection.storageStats => value.storageStats,
            _ => null,
          },
        );
      }),
    );
    final state =
        loadPhase.hasValue
            ? ref.read(fileBrowserControllerProvider).asData?.value
            : null;
    final stats = ref.watch(
      fileStorageStatsProvider.select((async) => async.asData?.value),
    );
    final backdropActive =
        DesktopShellScope.isHosted(context)
            ? DesktopShellScope.isBackdropActive(context)
            : desktopBackdropVisibleForRoute(ref, DesktopRoutes.files);

    if (state != null) {
      _applyInitialSection(section);
    }

    final items = _itemsForSection(state, section, _search.text);
    final canUpload =
        section == FileManagerSection.allFiles ||
        section == FileManagerSection.sharedSpace;
    final supportsDraftFolder =
        section == FileManagerSection.allFiles ||
        section == FileManagerSection.sharedSpace;
    final isBusy = contentSignature?.isBusy ?? false;
    final draftFolderName = contentSignature?.draftFolderName;

    final solidSurface = LowPerfScope.isSolidSurface(context);
    final cardFadeColor =
        (!solidSurface && skin.isDark) ? skin.card : skin.panelSolid;
    final cardRadius = BorderRadius.circular(18);
    Widget buildMainCardBody({required bool showTree}) => Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        // 对齐原型 surface.css:25-29 & legible.css:112-118：
        // Solid 模式严格不透明 panelSolid；Glass 模式深色半透舱、浅色壁纸水晶面。
        color:
            solidSurface
                ? skin.panelSolid
                : skin.isDark
                ? skin.card
                : (backdropActive
                    ? Colors.white.withValues(alpha: 0.60)
                    : skin.panelSolid),
        borderRadius: cardRadius,
        border: Border.all(
          color:
              solidSurface
                  ? skin.line
                  : (skin.isDark
                      ? skin.line
                      : (backdropActive
                          ? Colors.white.withValues(alpha: 0.46)
                          : skin.line2)),
        ),
        boxShadow:
            skin.isDark
                ? const <BoxShadow>[]
                : [
                  BoxShadow(
                    color: DesktopPalette.shadowLight,
                    blurRadius: 30,
                    spreadRadius: -18,
                    offset: const Offset(0, 10),
                  ),
                ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FilesToolbar(
            controller: controller,
            section: section,
            state: state,
            search: _search,
            onSearch: controller.setSearchQuery,
            grid: grid,
            canUpload: canUpload,
            onOpenRailDrawer:
                showTree
                    ? null
                    : () => unawaited(
                      showDesktopDrawer<void>(
                        context,
                        width: 300,
                        builder:
                            (drawerContext) => Padding(
                              padding: const EdgeInsets.all(14),
                              child: _FilesRail(
                                state: state,
                                section: section,
                                stats: state?.storageStats ?? stats,
                                onSection: (value) {
                                  closeDesktopModal(drawerContext);
                                  _goSection(controller, value);
                                },
                                onSharedRoot: () {
                                  closeDesktopModal(drawerContext);
                                  _search.clear();
                                  controller.setSearchQuery('');
                                  _runNavAction(controller.goToSharedSpaceRoot);
                                },
                                onSharedRecent: () {
                                  closeDesktopModal(drawerContext);
                                  _search.clear();
                                  controller.setSearchQuery('');
                                  _runNavAction(controller.showSharedRecent);
                                },
                                onSharedUploadedByMe: () {
                                  closeDesktopModal(drawerContext);
                                  _search.clear();
                                  controller.setSearchQuery('');
                                  _runNavAction(
                                    controller.showSharedUploadedByMe,
                                  );
                                },
                                onNewFolder: () {
                                  closeDesktopModal(drawerContext);
                                  _beginNewFolder(controller, state);
                                },
                                onSpaceChanged: (spaceType) {
                                  closeDesktopModal(drawerContext);
                                  _switchSpace(controller, spaceType);
                                },
                                onOpenFolder: (folder, path) {
                                  closeDesktopModal(drawerContext);
                                  _openFolder(
                                    controller,
                                    folder,
                                    shared: spaceType == 'SHARED',
                                    breadcrumbs: path,
                                  );
                                },
                                onMoveFiles:
                                    (ids, target) =>
                                        controller.moveFilesTo(ids, target),
                              ),
                            ),
                      ),
                    ),
            onNewFolder: () => _beginNewFolder(controller, state),
            onUpload: () => _pickAndUpload(controller, state),
            onEmptyRecycle:
                () => _showPurgeDialog(
                  context,
                  controller,
                  state?.recycleBin ?? const <FileNode>[],
                ),
          ),
          if (state != null && lastActionError != null) ...[
            const SizedBox(height: 10),
            _ActionErrorBanner(
              message: lastActionError.displayMessage,
              onDismiss: controller.clearActionError,
            ),
          ],
          const SizedBox(height: 12),
          _SectionNotices(section: section, state: state),
          if (state != null && selected.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SelectionBar(
              section: section,
              state: state,
              onClear: () {
                controller.clearSelection();
                ref.read(desktopShellProvider.notifier).clearDetail();
              },
              onDownload: () => _downloadSelected(state, controller),
              onDelete: () => _deleteSelected(controller, state),
              onRestore: () => _restoreSelected(controller),
              onPurge:
                  () => _showPurgeDialog(
                    context,
                    controller,
                    _selectedNodes(state),
                  ),
              onFavorite: () => _favoriteSelected(state, controller),
              onMoveToShared:
                  () => _moveSelectedToSpace(controller, state, toShared: true),
              onMoveToPersonal:
                  () =>
                      _moveSelectedToSpace(controller, state, toShared: false),
              onShare:
                  () => _showShareDialog(
                    context,
                    controller,
                    _selectedNodes(state).first,
                  ),
              onRename:
                  () => _beginRename(
                    controller,
                    state,
                    _selectedNodes(state).first,
                  ),
            ),
          ],
          if (section == FileManagerSection.externalStorage) ...[
            const SizedBox(height: 12),
            Expanded(
              child: DesktopScrollTopFade(
                fadeSpanPx: 20.0,
                fadeColor: cardFadeColor,
                child: _ExternalSection(state: state, controller: controller),
              ),
            ),
          ] else if (section == FileManagerSection.myShares ||
              section == FileManagerSection.shareManagement) ...[
            const SizedBox(height: 12),
            Expanded(
              child: DesktopScrollTopFade(
                fadeSpanPx: 20.0,
                fadeColor: cardFadeColor,
                child: _SharesSection(
                  state: state,
                  controller: controller,
                  onCopy: (link) => _copyShareLink(controller, link),
                ),
              ),
            ),
          ] else if (section == FileManagerSection.sharedWithMe) ...[
            const SizedBox(height: 12),
            Expanded(
              child: DesktopScrollTopFade(
                fadeSpanPx: 20.0,
                fadeColor: cardFadeColor,
                child: _WithMeSection(
                  state: state,
                  controller: controller,
                  onDownload:
                      (node) => unawaited(_openDownload(controller, node)),
                ),
              ),
            ),
          ] else if (section == FileManagerSection.uploadQueue) ...[
            const SizedBox(height: 12),
            Expanded(
              child: DesktopScrollTopFade(
                fadeSpanPx: 20.0,
                fadeColor: cardFadeColor,
                child: _UploadQueueSection(
                  state: state,
                  controller: controller,
                ),
              ),
            ),
          ] else if (section == FileManagerSection.importTasks) ...[
            const SizedBox(height: 12),
            Expanded(
              child: DesktopScrollTopFade(
                fadeSpanPx: 20.0,
                fadeColor: cardFadeColor,
                child: _ImportTasksSection(
                  state: state,
                  controller: controller,
                ),
              ),
            ),
          ] else if (section == FileManagerSection.storageStats) ...[
            const SizedBox(height: 12),
            Expanded(
              child: DesktopScrollTopFade(
                fadeSpanPx: 20.0,
                fadeColor: cardFadeColor,
                child: SingleChildScrollView(
                  child: _StorageSection(
                    stats: state?.storageStats ?? stats,
                    onOpenSection: (next) => _goSection(controller, next),
                    onStatsChanged:
                        () => _runNavAction(controller.showStorageStats),
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Expanded(
              child:
                  state == null && loadPhase.isLoading
                      ? SingleChildScrollView(
                        child:
                            grid
                                ? const _FileGridSkeleton()
                                : const DesktopSkeletonRows(count: 8),
                      )
                      : state == null && loadPhase.hasError
                      ? DesktopErrorView(
                        message: errorReason(loadPhase.error!, l10n),
                        onRetry:
                            () => ref.invalidate(fileBrowserControllerProvider),
                        minHeightFactor: 0.24,
                      )
                      : grid
                      ? (items.isEmpty &&
                              (!supportsDraftFolder || draftFolderName == null)
                          ? SingleChildScrollView(
                            child: _FilesEmpty(
                              section: section,
                              shared: spaceType == 'SHARED',
                              filtered:
                                  (state?.searchQuery.isNotEmpty ?? false) ||
                                  state?.fileCategory !=
                                      FileBrowserFileCategory.all,
                              onClear: () {
                                _search.clear();
                                controller.setSearchQuery('');
                                controller.setFileCategory(
                                  FileBrowserFileCategory.all,
                                );
                              },
                            ),
                          )
                          : DesktopScrollTopFade(
                            fadeSpanPx: 20.0,
                            fadeColor: cardFadeColor,
                            child: _FileGrid(
                              items: items,
                              draftFolderName:
                                  supportsDraftFolder ? draftFolderName : null,
                              onDraftSubmit:
                                  (name) => _runNavAction(
                                    () => controller.commitFolderCreation(name),
                                  ),
                              onDraftCancel: controller.cancelFolderCreation,
                              selected: selected,
                              draggable:
                                  section != FileManagerSection.recycleBin,
                              externalHoverId: _externalHoverId,
                              folderKeyBuilder: _folderKey,
                              onDropFiles:
                                  (ids, targetId) => _runNavAction(
                                    () => controller.moveFilesTo(ids, targetId),
                                  ),
                              onTap:
                                  (node) => _activate(
                                    controller,
                                    node,
                                    shared: spaceType == 'SHARED',
                                  ),
                              onSelect:
                                  (node) => _select(
                                    controller,
                                    node,
                                    orderedItems: items,
                                  ),
                              onToggleSelect:
                                  (node) => _toggleSelect(controller, node),
                              onMenu:
                                  (node, position) => _openRowMenu(
                                    context,
                                    controller,
                                    state,
                                    node,
                                    position,
                                  ),
                              onFavorite:
                                  section == FileManagerSection.recycleBin ||
                                          spaceType == 'SHARED'
                                      ? null
                                      : (node) => _runNavAction(
                                        () =>
                                            node.favorited
                                                ? controller.removeFavorite(
                                                  node,
                                                )
                                                : controller.addFavorite(node),
                                      ),
                              onShare:
                                  section == FileManagerSection.recycleBin ||
                                          spaceType == 'SHARED'
                                      ? null
                                      : (node) => _showShareDialog(
                                        context,
                                        controller,
                                        node,
                                      ),
                            ),
                          ))
                      : CustomScrollView(
                        shrinkWrap: false,
                        slivers: [
                          if (items.isNotEmpty)
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyFileTableHead(
                                sort: _effectiveSortBy(state, section),
                                ascending: _effectiveSortAscending(
                                  state,
                                  section,
                                ),
                                onSort:
                                    (value) =>
                                        _sortBy(controller, state, value),
                                allSelected:
                                    items.isNotEmpty &&
                                    items.every(
                                      (node) => selected.contains(node.id),
                                    ),
                                someSelected: items.any(
                                  (node) => selected.contains(node.id),
                                ),
                                onToggleSelectAll:
                                    () => _toggleSelectAll(
                                      controller,
                                      items,
                                      selected,
                                    ),
                              ),
                            ),
                          if (supportsDraftFolder && draftFolderName != null)
                            SliverToBoxAdapter(
                              child: _DesktopDraftFolderRow(
                                defaultName: draftFolderName,
                                onSubmit:
                                    (name) => _runNavAction(
                                      () =>
                                          controller.commitFolderCreation(name),
                                    ),
                                onCancel: controller.cancelFolderCreation,
                              ),
                            ),
                          () {
                            final entries = _buildFileRowEntries(
                              state,
                              items,
                              selected,
                            );
                            if (state != null && entries.isNotEmpty) {
                              return SliverList.builder(
                                itemCount: entries.length,
                                itemBuilder:
                                    (context, index) => _buildFileRowWidget(
                                      state: state,
                                      controller: controller,
                                      orderedItems: items,
                                      selected: selected,
                                      entry: entries[index],
                                    ),
                              );
                            }
                            if (state != null &&
                                !isBusy &&
                                items.isEmpty &&
                                (!supportsDraftFolder ||
                                    draftFolderName == null)) {
                              return SliverToBoxAdapter(
                                child: _FilesEmpty(
                                  section: section,
                                  shared: spaceType == 'SHARED',
                                  filtered:
                                      (state.searchQuery.isNotEmpty) ||
                                      state.fileCategory !=
                                          FileBrowserFileCategory.all,
                                  onClear: () {
                                    _search.clear();
                                    controller.setSearchQuery('');
                                    controller.setFileCategory(
                                      FileBrowserFileCategory.all,
                                    );
                                  },
                                ),
                              );
                            }
                            return const SliverToBoxAdapter(
                              child: SizedBox.shrink(),
                            );
                          }(),
                        ],
                      ),
            ),
          ],
          if (state != null &&
              _isPagedSection(section) &&
              _totalCount(state, section) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: DesktopPager(
                page: _currentPage(state, section),
                pageSize: _pageSize(state, section),
                totalItems: _totalCount(state, section),
                pageSizeOptions: const [10, 20, 50],
                onPageChanged:
                    (nextPage) => _runNavAction(
                      () => controller.goToPage(section, page: nextPage),
                    ),
                onPageSizeChanged:
                    (nextSize) => _runNavAction(
                      () =>
                          controller.goToPage(section, page: 0, size: nextSize),
                    ),
              ),
            ),
        ],
      ),
    );

    final page = DesktopPage(
      maxWidth: double.infinity,
      topPadding: DesktopMetrics.pageTopPaddingCompact,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // 按当前可用内容宽度（而非整窗宽度）决定是否展开常驻目录栏，
              // 避免打开右侧详情面板或缩小窗口时内容区被挤到横向溢出。
              final showTree = constraints.maxWidth >= 860;
              final maxRail = (constraints.maxWidth - 560).clamp(
                _RailResizeHandle.minWidth,
                _RailResizeHandle.defaultMaxWidth,
              );
              final effectiveRailWidth = math.min(_railWidth, maxRail);
              final mainCardBody = buildMainCardBody(showTree: showTree);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showTree) ...[
                    SizedBox(
                      width: effectiveRailWidth,
                      child: _FilesRail(
                        state: state,
                        section: section,
                        stats: state?.storageStats ?? stats,
                        onSection: (value) => _goSection(controller, value),
                        onSharedRoot: () {
                          _userOverrodeRecentSort = false;
                          _search.clear();
                          controller.setSearchQuery('');
                          _runNavAction(controller.goToSharedSpaceRoot);
                        },
                        onSharedRecent: () {
                          _userOverrodeRecentSort = false;
                          _search.clear();
                          controller.setSearchQuery('');
                          _runNavAction(controller.showSharedRecent);
                        },
                        onSharedUploadedByMe: () {
                          _userOverrodeRecentSort = false;
                          _search.clear();
                          controller.setSearchQuery('');
                          _runNavAction(controller.showSharedUploadedByMe);
                        },
                        onNewFolder: () => _beginNewFolder(controller, state),
                        onSpaceChanged:
                            (spaceType) => _switchSpace(controller, spaceType),
                        onOpenFolder:
                            (folder, path) => _openFolder(
                              controller,
                              folder,
                              shared: spaceType == 'SHARED',
                              breadcrumbs: path,
                            ),
                        onMoveFiles:
                            (ids, target) =>
                                controller.moveFilesTo(ids, target),
                      ),
                    ),
                    _RailResizeHandle(
                      width: effectiveRailWidth,
                      maxWidth: maxRail,
                      onChanged: (next) => setState(() => _railWidth = next),
                      onReset:
                          () => setState(() => _railWidth = _defaultRailWidth),
                    ),
                  ],
                  Expanded(
                    child: DesktopSurfaceContext(
                      onCardSurface: true,
                      child:
                          backdropActive && !solidSurface
                              ? DesktopGlassSurface(
                                borderRadius: cardRadius,
                                blur: 28,
                                saturation: 1.25,
                                child: mainCardBody,
                              )
                              : mainCardBody,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );

    final content = Stack(
      children: [
        _PageFocus(
          focusNode: _pageFocus,
          onKey: (event) => _handleKey(event, controller, state, section),
          child: page,
        ),
        Consumer(
          builder: (context, ref, _) {
            final transferState = ref.watch(
              fileBrowserControllerProvider.select((async) {
                final value = async.asData?.value;
                if (value == null) return null;
                return _transfers(value).isNotEmpty ? value : null;
              }),
            );
            if (transferState == null) {
              return const SizedBox.shrink();
            }
            return Positioned(
              right: 28,
              bottom: DesktopMetrics.playerBarClearanceFor(
                MediaQuery.sizeOf(context).width,
              ),
              child: _TransfersCard(
                state: transferState,
                controller: controller,
              ),
            );
          },
        ),
        if (_dragging)
          Positioned.fill(
            child: _DropVeil(
              target: () {
                final crumbs =
                    spaceType == 'SHARED'
                        ? state?.sharedSpaceBreadcrumbs
                        : state?.breadcrumbs;
                if (crumbs != null && crumbs.isNotEmpty) {
                  return crumbs.last.name;
                }
                return spaceType == 'SHARED'
                    ? AppLocalizations.of(context).filesSharedSpace
                    : _sectionTitle(AppLocalizations.of(context), section);
              }(),
            ),
          ),
      ],
    );

    return _uploadDropTarget(
      content,
      canUpload: canUpload,
      controller: controller,
      state: state,
    );
  }
}

class _PageFocus extends StatelessWidget {
  const _PageFocus({
    required this.focusNode,
    required this.onKey,
    required this.child,
  });

  final FocusNode focusNode;
  final KeyEventResult Function(KeyEvent event) onKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focusNode,
      autofocus: true,
      onKeyEvent: (node, event) => onKey(event),
      child: child,
    );
  }
}

extension _DesktopFilesDrop on _DesktopFilesPageState {
  Future<void> _handleDroppedItems(
    List<DropItem> droppedItems,
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    try {
      final files = await expandDroppedItems(droppedItems);
      await _handleDroppedFiles(files, controller, state);
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _handleDroppedFiles(
    List<XFile> files,
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    if (!mounted || files.isEmpty) {
      return;
    }
    await _upload(files, controller, state);
  }

  Widget _uploadDropTarget(
    Widget content, {
    required bool canUpload,
    required FileBrowserController controller,
    required FileBrowserState? state,
  }) {
    if (kIsWeb) {
      return BrowserFileDropTarget(
        enabled: canUpload,
        onFilesDropped:
            (files) => _handleDroppedFiles(files, controller, state),
        onDragChanged: (value) {
          _setDragging(value);
          if (!value) _clearExternalHover();
        },
        onDragUpdated:
            (globalPosition) => _trackExternalHover(globalPosition, controller),
        child: content,
      );
    }
    if (!PlatformCapabilities.current().supportsDragAndDropUpload) {
      return content;
    }
    return DropTarget(
      enable: canUpload,
      onDragEntered: (_) => _setDragging(true),
      onDragExited: (_) {
        _setDragging(false);
        _clearExternalHover();
      },
      onDragUpdated:
          (details) => _trackExternalHover(details.globalPosition, controller),
      onDragDone: (details) {
        _setDragging(false);
        _clearExternalHover();
        unawaited(_handleDroppedItems(details.files, controller, state));
      },
      child: content,
    );
  }
}

/// 分享链接列表（我的分享 / 链接管理共用一份）。
class _SharesSection extends StatelessWidget {
  const _SharesSection({
    required this.state,
    required this.controller,
    required this.onCopy,
  });

  final FileBrowserState? state;
  final FileBrowserController controller;
  final ValueChanged<FileShareLink> onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final showAllScope = state?.shareScopeAll ?? false;
    final links =
        showAllScope
            ? (state?.shareLinks ?? const <FileShareLink>[])
            : (state?.myShares ?? const <FileShareLink>[]);
    if (links.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.link,
            message: l10n.filesSharesEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final showMetaCols = constraints.maxWidth >= 720;
        final compactActions = constraints.maxWidth < 580;
        return ListView.builder(
          itemCount: links.length,
          itemBuilder: (context, i) {
            final link = links[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: skin.raise,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
                border: Border.all(color: skin.line),
              ),
              child: Row(
                children: [
                  Icon(DesktopIcons.link, size: 15, color: skin.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Text(
                      link.resourceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.rowTitle(skin.text),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      link.shareCode.isEmpty ? '—' : link.shareCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.mono(skin.text3),
                    ),
                  ),
                  if (showMetaCols) ...[
                    SizedBox(
                      width: 96,
                      child: Text(
                        l10n.desktopFilesShareVisits(link.accessCount),
                        style: DesktopType.caption(skin.text3),
                      ),
                    ),
                    SizedBox(
                      width: 104,
                      child: Text(
                        _formatDate(link.expiresAt),
                        style: DesktopType.numeric(skin.text3),
                      ),
                    ),
                  ],
                  if (compactActions) ...[
                    DesktopIconButton(
                      icon: DesktopIcons.copy,
                      size: 28,
                      iconSize: 14,
                      tooltip: l10n.filesCopyLink,
                      onPressed:
                          link.shareCode.isEmpty ? null : () => onCopy(link),
                    ),
                    const SizedBox(width: 4),
                    DesktopIconButton(
                      icon: DesktopIcons.close,
                      size: 28,
                      iconSize: 14,
                      tooltip: l10n.desktopFilesRevoke,
                      onPressed:
                          () => unawaited(
                            controller.revokeShare(link).catchError((
                              Object error,
                            ) {
                              if (!context.mounted) return;
                              showDesktopToast(
                                context,
                                errorReason(error, l10n),
                                kind: DesktopToastKind.error,
                                icon: DesktopIcons.close,
                              );
                            }),
                          ),
                    ),
                  ] else ...[
                    DesktopButton(
                      label: l10n.filesCopyLink,
                      icon: DesktopIcons.copy,
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          link.shareCode.isEmpty ? null : () => onCopy(link),
                    ),
                    const SizedBox(width: 6),
                    DesktopButton(
                      label: l10n.desktopFilesRevoke,
                      icon: DesktopIcons.close,
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          () => unawaited(
                            controller.revokeShare(link).catchError((
                              Object error,
                            ) {
                              if (!context.mounted) return;
                              showDesktopToast(
                                context,
                                errorReason(error, l10n),
                                kind: DesktopToastKind.error,
                                icon: DesktopIcons.close,
                              );
                            }),
                          ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// 别人分享给我的文件（支持选择、单条/批量转存、预览与下载）。
class _WithMeSection extends ConsumerStatefulWidget {
  const _WithMeSection({
    required this.state,
    required this.controller,
    required this.onDownload,
  });

  final FileBrowserState? state;
  final FileBrowserController controller;
  final ValueChanged<FileNode> onDownload;

  @override
  ConsumerState<_WithMeSection> createState() => _WithMeSectionState();
}

class _WithMeSectionState extends ConsumerState<_WithMeSection> {
  final Set<String> _selectedShareIds = <String>{};

  List<SharedFileItem> get _items =>
      widget.state?.sharedWithMe ?? const <SharedFileItem>[];

  void _openSharedItem(BuildContext context, SharedFileItem item) {
    if (item.file.isFolder) {
      final l10n = AppLocalizations.of(context);
      unawaited(
        showDesktopDialog<void>(
          context,
          builder:
              (dialogContext) => DesktopDialog(
                width: 560,
                eyebrow: l10n.filesSharedWithMe,
                title: item.file.name,
                lead: Icon(
                  DesktopIcons.folder,
                  size: 20,
                  color: DesktopSkin.of(context).accent,
                ),
                content: SizedBox(
                  height: 380,
                  child: SharedFolderBrowser(shareId: item.shareId),
                ),
                actions: [
                  DesktopButton(
                    label: l10n.coreClose,
                    onPressed: () => closeDesktopModal(dialogContext),
                  ),
                ],
              ),
        ),
      );
      return;
    }
    desktopPush(context, DesktopRoutes.filePreview(item.file.id));
  }

  void _openMenu(BuildContext context, SharedFileItem item, Offset position) {
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopFilesOpen,
        icon: item.file.isFolder ? DesktopIcons.folder : DesktopIcons.eye,
        onPressed: () => _openSharedItem(context, item),
      ),
      if (!item.file.isFolder)
        DesktopMenuItem(
          label: l10n.filesDownload,
          icon: DesktopIcons.download,
          onPressed: () => widget.onDownload(item.file),
        ),
      if (item.canTransfer)
        DesktopMenuItem(
          label: l10n.filesSaveToMyFiles,
          icon: DesktopIcons.copy,
          onPressed:
              () => unawaited(
                _saveSharedItemToMyFiles(context, widget.controller, item),
              ),
        ),
    ]);
  }

  Future<void> _saveSelectedItems() async {
    final items = _items
        .where(
          (item) =>
              item.canTransfer && _selectedShareIds.contains(item.shareId),
        )
        .toList(growable: false);
    if (items.isEmpty) {
      return;
    }
    await _saveSharedItemsToMyFiles(context, widget.controller, items);
    if (!mounted) {
      return;
    }
    setState(_selectedShareIds.clear);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final items = _items;
    final transferableItems = items
        .where((item) => item.canTransfer)
        .toList(growable: false);
    final selectedItems = transferableItems
        .where((item) => _selectedShareIds.contains(item.shareId))
        .toList(growable: false);
    if (items.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.user,
            message: l10n.filesSharedWithMeEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (transferableItems.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                _DesktopShareCheckbox(
                  checked: transferableItems.every(
                    (item) => _selectedShareIds.contains(item.shareId),
                  ),
                  onChanged:
                      (checked) => setState(() {
                        _selectedShareIds.clear();
                        if (checked) {
                          _selectedShareIds.addAll(
                            transferableItems.map((item) => item.shareId),
                          );
                        }
                      }),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.filesSelectAll,
                  style: DesktopType.caption(skin.text2),
                ),
                const SizedBox(width: 12),
                Text(
                  l10n.filesSelectedCount(selectedItems.length),
                  style: DesktopType.caption(skin.text3),
                ),
                const Spacer(),
                DesktopButton(
                  label: l10n.filesSaveToMyFiles,
                  icon: DesktopIcons.copy,
                  variant: DesktopButtonVariant.soft,
                  busy: widget.state?.isBusy ?? false,
                  onPressed:
                      selectedItems.isEmpty
                          ? null
                          : () => unawaited(_saveSelectedItems()),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) {
              final item = items[i];
              return DesktopHover(
                builder:
                    (context, hovered) => GestureDetector(
                      onTap: () => _openSharedItem(context, item),
                      onSecondaryTapDown:
                          (details) =>
                              _openMenu(context, item, details.globalPosition),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 46,
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: hovered ? skin.raise : Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            DesktopMetrics.radiusSmall,
                          ),
                        ),
                        child: Row(
                          children: [
                            _DesktopShareCheckbox(
                              checked:
                                  item.canTransfer &&
                                  _selectedShareIds.contains(item.shareId),
                              onChanged:
                                  item.canTransfer
                                      ? (checked) => setState(() {
                                        if (checked) {
                                          _selectedShareIds.add(item.shareId);
                                        } else {
                                          _selectedShareIds.remove(
                                            item.shareId,
                                          );
                                        }
                                      })
                                      : null,
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              _fileIcon(item.file),
                              size: 16,
                              color: skin.text3,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 4,
                              child: Text(
                                item.file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.rowTitle(skin.text),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                l10n.desktopFilesOwner(item.ownerUserId),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.caption(skin.text3),
                              ),
                            ),
                            SizedBox(
                              width: 104,
                              child: Text(
                                item.file.isFolder
                                    ? '—'
                                    : formatFileSize(item.file.sizeBytes),
                                textAlign: TextAlign.right,
                                style: DesktopType.numeric(skin.text3),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 32,
                              child:
                                  !item.file.isFolder
                                      ? IgnorePointer(
                                        ignoring: !hovered,
                                        child: AnimatedOpacity(
                                          duration: DesktopMotion.of(
                                            context,
                                            DesktopMotion.fast,
                                          ),
                                          opacity: hovered ? 1 : 0,
                                          alwaysIncludeSemantics: true,
                                          child: DesktopIconButton(
                                            icon: DesktopIcons.download,
                                            size: 26,
                                            iconSize: 14,
                                            tooltip: l10n.filesDownload,
                                            onPressed:
                                                () => widget.onDownload(
                                                  item.file,
                                                ),
                                          ),
                                        ),
                                      )
                                      : null,
                            ),
                          ],
                        ),
                      ),
                    ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 上传队列（服务端会话）：续传入口仍在移动页，这里给进度与清理。
class _UploadQueueSection extends StatelessWidget {
  const _UploadQueueSection({required this.state, required this.controller});

  final FileBrowserState? state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final items = state?.uploadQueue ?? const <FileUploadQueueItem>[];
    if (items.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.upload,
            message: l10n.filesUploadQueueEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  item.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.rowTitle(skin.text),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: DesktopProgress(
                  fraction:
                      item.totalParts <= 0
                          ? 0
                          : item.uploadedParts / item.totalParts,
                ),
              ),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  item.status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.nano(skin.text3),
                ),
              ),
              const SizedBox(width: 8),
              DesktopButton(
                label: l10n.filesDelete,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.ghost,
                onPressed:
                    () => unawaited(
                      controller.deleteServerUploadSession(item).catchError((
                        Object error,
                      ) {
                        if (!context.mounted) return;
                        showDesktopToast(
                          context,
                          errorReason(error, l10n),
                          kind: DesktopToastKind.error,
                          icon: DesktopIcons.close,
                        );
                      }),
                    ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ImportTasksSection extends StatelessWidget {
  const _ImportTasksSection({required this.state, required this.controller});

  final FileBrowserState? state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tasks = state?.importTasks ?? const <ImportTask>[];
    if (tasks.isEmpty) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: DesktopEmpty(
            icon: DesktopIcons.download,
            message: l10n.filesImportEmptyMessage,
            actionLabel: null,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, i) {
        final task = tasks[i];
        final upperStatus = task.status.toUpperCase();
        final isFinished =
            upperStatus == 'COMPLETED' ||
            upperStatus == 'FAILED' ||
            upperStatus == 'CANCELLED';
        final progress =
            upperStatus == 'COMPLETED'
                ? 1.0
                : task.totalBytes > 0
                ? (task.transferredBytes / task.totalBytes).clamp(0.0, 1.0)
                : (task.totalFiles > 0
                    ? (task.completedFiles / task.totalFiles).clamp(0.0, 1.0)
                    : 0.0);
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: skin.raise,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
            border: Border.all(color: skin.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(DesktopIcons.download, size: 15, color: skin.text3),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      task.fileName ?? task.sourcePath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.rowTitle(skin.text),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 110,
                    child: Text(
                      task.status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.nano(
                        upperStatus == 'FAILED'
                            ? DesktopPalette.bad
                            : skin.text3,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 112,
                    child: Text(
                      task.totalBytes > 0
                          ? '${formatFileSize(task.transferredBytes)} / ${formatFileSize(task.totalBytes)}'
                          : formatFileSize(task.transferredBytes),
                      textAlign: TextAlign.right,
                      style: DesktopType.numeric(skin.text3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DesktopButton(
                    label: isFinished ? l10n.filesDelete : l10n.filesCancel,
                    icon: isFinished ? DesktopIcons.trash : DesktopIcons.close,
                    variant: DesktopButtonVariant.ghost,
                    onPressed:
                        () => unawaited(
                          controller.cancelImportTask(task).catchError((
                            Object error,
                          ) {
                            if (!context.mounted) return;
                            showDesktopToast(
                              context,
                              errorReason(error, l10n),
                              kind: DesktopToastKind.error,
                              icon: DesktopIcons.close,
                            );
                          }),
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DesktopProgress(fraction: progress),
              if (task.errorSummary?.isNotEmpty == true) ...[
                const SizedBox(height: 6),
                Text(
                  task.errorSummary!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.nano(DesktopPalette.bad),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 传输浮层（样例 `.xfers`）：贴在右下角，只列在途任务。
class _TransfersCard extends StatelessWidget {
  const _TransfersCard({required this.state, required this.controller});

  final FileBrowserState state;
  final FileBrowserController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tasks = state.inlineUploadTasks;
    return SizedBox(
      width: 320,
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: skin.pop,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusLarge),
            border: Border.all(color: skin.line),
            boxShadow: skin.shadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    l10n.desktopFilesTransfers,
                    style: DesktopType.bodyStrong(skin.text),
                  ),
                  const Spacer(),
                  Text(
                    l10n.desktopFilesActiveTransfers(
                      tasks.where((task) => task.progress < 1).length,
                    ),
                    style: DesktopType.nano(skin.text3),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final task in tasks.take(4))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Icon(DesktopIcons.upload, size: 13, color: skin.text3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              task.fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.caption(skin.text2),
                            ),
                            const SizedBox(height: 4),
                            DesktopProgress(fraction: task.progress),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(task.progress * 100).round()}%',
                        style: DesktopType.nano(skin.text3),
                      ),
                      DesktopIconButton(
                        icon:
                            task.status.toUpperCase() == 'PAUSED'
                                ? DesktopIcons.play
                                : DesktopIcons.pause,
                        size: 24,
                        iconSize: 12,
                        onPressed: () {
                          if (task.status.toUpperCase() == 'PAUSED') {
                            unawaited(
                              controller
                                  .resumeLocalUploadTask(task.id)
                                  .catchError((Object error) {
                                    if (!context.mounted) return;
                                    showDesktopToast(
                                      context,
                                      errorReason(error, l10n),
                                      kind: DesktopToastKind.error,
                                      icon: DesktopIcons.info,
                                    );
                                  }),
                            );
                          } else {
                            controller.pauseLocalUploadTask(task.id);
                          }
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopShareCheckbox extends StatelessWidget {
  const _DesktopShareCheckbox({required this.checked, required this.onChanged});

  final bool checked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final enabled = onChanged != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: enabled ? () => onChanged!(!checked) : null,
        behavior: HitTestBehavior.opaque,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          alwaysIncludeSemantics: true,
          child: AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            width: 17,
            height: 17,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: checked ? skin.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: checked ? skin.accent : skin.line2,
                width: 1.4,
              ),
            ),
            child:
                checked
                    ? Icon(DesktopIcons.check, size: 12, color: skin.accentInk)
                    : null,
          ),
        ),
      ),
    );
  }
}
