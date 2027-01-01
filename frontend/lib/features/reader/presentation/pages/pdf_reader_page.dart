import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/application/reader_preferences_controller.dart';
import 'package:omninest/features/reader/application/reader_progress_backup_port.dart';
import 'package:omninest/features/reader/application/reader_progress_sync_service.dart';
import 'package:omninest/features/reader/application/reader_session_recorder.dart';
import 'package:omninest/features/reader/domain/reader_bookmark.dart';
import 'package:omninest/features/reader/domain/reader_progress.dart';
import 'package:omninest/features/reader/presentation/widgets/pdf_reader_desktop_chrome.dart';
import 'package:omninest/features/reader/presentation/widgets/pdf_reader_mobile_chrome.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shortcuts.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/platform/android/reader_volume_key_service.dart';
import 'package:pdfrx/pdfrx.dart';

/// PDF 阅读页：原生端按页映射解密后的会话文件，Web 端用缓存字节渲染。
///
/// 进度契约：charOffset=当前页（1 起），chapterId 固定 `pdf`，
/// progressPercent = 当前页 / 总页数。
class PdfReaderPage extends ConsumerStatefulWidget {
  const PdfReaderPage({
    required this.itemId,
    this.fromStart = false,
    super.key,
  });

  final String itemId;

  /// 为 true 时忽略历史续读进度，从第 1 页开始阅读。
  final bool fromStart;

  @override
  ConsumerState<PdfReaderPage> createState() => _PdfReaderPageState();
}

/// 恢复位置：精确页码与只能按百分比反推的兜底比例。
typedef _PdfRestoreTarget = ({int page, double? percentFallback});

class _PdfReaderPageState extends ConsumerState<PdfReaderPage>
    with WidgetsBindingObserver {
  String? _error;
  bool _loading = true;

  /// 原生端解密后的会话文件路径，按页映射读取，不把整本 PDF 读进 Dart 堆。
  String? _sessionFilePath;

  /// Web 端没有文件路径，只能持有整本字节。
  Uint8List? _bytes;
  int _currentPage = 1;
  int _totalPages = 0;
  DateTime _lastSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  final PdfViewerController _viewerController = PdfViewerController();

  /// pdfrx 2.6.5 在构造 PdfTextSearcher 时立即订阅 controller!.document.events，
  /// 必须在查看器就绪后延迟初始化，避免加载中退出或未挂载时触发空检查崩溃。
  PdfTextSearcher? _textSearcher;
  final ReaderPanelCoordinator _panelCoordinator = ReaderPanelCoordinator();
  List<PdfOutlineNode> _outline = const <PdfOutlineNode>[];
  final ReaderCommandGate _volumeKeyGate = ReaderCommandGate();
  VoidCallback? _volumeKeyEventCancel;
  bool _volumeKeyPagingPushed = false;
  bool _volumeKeyPagingPreference = true;
  bool _viewerReady = false;
  bool _chromeVisible = true;
  int _quarterTurns = 0;
  Timer? _heartbeatTimer;
  final FocusNode _desktopFocusNode = FocusNode();

  /// 会话记账：只累计前台活跃时长，切后台挂机不计入阅读统计。
  final DateTime _sessionStart = DateTime.now();
  Duration _accumulatedActive = Duration.zero;
  DateTime? _lastResumedAt;
  bool _sessionRecorded = false;

  /// 退出只走一条通道，且只走一次：连点返回不得重复刷写进度。
  bool _exitStarted = false;

  /// 进度上报服务在 initState 取好：dispose 里不能再用 ref，异常退出兜底
  /// 仍要把最后一个节流窗口内的页码刷出去（该 Provider 与容器同生命周期）。
  late final ReaderProgressSyncService _progressSyncService;

  /// 只有全书百分比时无法在总页数就绪前定页，记录下来等查看器就绪后补定位。
  double? _pendingPercentFallback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _progressSyncService = ref.read(readerProgressSyncServiceProvider);
    _lastResumedAt = DateTime.now();
    _volumeKeyEventCancel = ReaderVolumeKeyService.instance().addListener(
      _handleVolumeKeyEvent,
    );
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && _viewerReady && _totalPages > 0) {
        unawaited(_syncProgress());
      }
    });
    unawaited(_loadVolumeKeyPagingPreference());
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordSession();
    if (!_exitStarted && _viewerReady && _totalPages > 0) {
      // 非正常路由退出（深链顶掉、外层直接销毁）不会走 _handleExit：
      // 仅在文档已就绪且总页数有效时落盘补报，避免加载中退出把已存进度覆写回第 1 页。
      _exitStarted = true;
      // 页面已卸载：上报失败不能变成未捕获异步异常，本地落盘机会已经用掉。
      unawaited(_syncProgress(force: true).onError<Object>((_, _) {}));
    }
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _volumeKeyEventCancel?.call();
    _textSearcher?.dispose();
    _desktopFocusNode.dispose();
    if (_volumeKeyPagingPushed) {
      _volumeKeyPagingPushed = false;
      unawaited(
        ReaderVolumeKeyService.instance().setVolumeKeyPagingEnabled(
          enabled: false,
        ),
      );
    }
    // 句柄由 pdfBookHandleProvider 持有并释放（ref.onDispose 删除明文会话文件），
    // 本页只在 build 中保持订阅，避免 autoDispose 在查看器仍映射文件时删掉它。
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 仅以 paused（切后台、窗口隐藏）作为挂机边界：inactive 在桌面端弹窗或失焦时也会
    // 触发，跟着结算会把正常阅读的时间算没。判据与文本阅读页保持一致。
    if (state == AppLifecycleState.resumed) {
      _lastResumedAt ??= DateTime.now();
      return;
    }
    if (state != AppLifecycleState.paused) {
      return;
    }
    final resumedAt = _lastResumedAt;
    if (resumedAt != null) {
      _accumulatedActive += DateTime.now().difference(resumedAt);
      _lastResumedAt = null;
    }
  }

  /// 从阅读偏好加载音量键翻页开关并同步到原生层。
  Future<void> _loadVolumeKeyPagingPreference() async {
    try {
      final values = await ref.read(readerPreferencesProvider.future);
      if (!mounted) {
        return;
      }
      _volumeKeyPagingPreference =
          ReaderViewSettings.fromJson(values).volumeKeyPaging;
      _syncVolumeKeyPaging();
    } on Object {
      // 偏好读取失败时维持默认关闭态，避免后台未捕获异步异常。
    }
  }

  /// 将音量键拦截开关同步到原生层（仅 Android 实际生效）。
  void _syncVolumeKeyPaging() {
    final shouldEnable = isAndroidPlatform && _volumeKeyPagingPreference;
    if (_volumeKeyPagingPushed == shouldEnable) {
      return;
    }
    _volumeKeyPagingPushed = shouldEnable;
    unawaited(
      ReaderVolumeKeyService.instance().setVolumeKeyPagingEnabled(
        enabled: shouldEnable,
      ),
    );
  }

  /// 音量键事件映射为翻页：下键下一页，上键上一页。
  void _handleVolumeKeyEvent(ReaderVolumeKeyDirection direction) {
    if (!mounted || !_viewerReady || _totalPages <= 0) {
      return;
    }
    final target =
        direction == ReaderVolumeKeyDirection.down
            ? _currentPage + 1
            : _currentPage - 1;
    if (target < 1 || target > _totalPages) {
      return;
    }
    if (!_volumeKeyGate.accept()) {
      return;
    }
    unawaited(_viewerController.goToPage(pageNumber: target));
  }

  Future<void> _load({bool forceRefresh = false}) async {
    _viewerReady = false;
    _textSearcher?.dispose();
    _textSearcher = null;
    setState(() {
      _outline = const <PdfOutlineNode>[];
      _loading = true;
      _error = null;
    });
    try {
      final restore =
          widget.fromStart
              ? (page: 1, percentFallback: null)
              : await _resolveRestoreTarget();
      if (!mounted) {
        return;
      }
      // 走缓存句柄而不是整本字节：原生端解密到会话文件后按页映射，
      // 把 100MB 级扫描版 PDF 全量读进 Dart 堆会叠加 PDFium 的 native 拷贝，移动端极易 OOM。
      // 重试时必须先 refresh，否则被 build() 持续 watch 的 autoDispose Provider 会永久重放旧错误。
      final handle =
          forceRefresh
              ? await ref.refresh(pdfBookHandleProvider(widget.itemId).future)
              : await ref.read(pdfBookHandleProvider(widget.itemId).future);
      if (!mounted) {
        return;
      }
      final filePath = kIsWeb ? null : await handle.openFilePath();
      final memoryBytes = filePath != null ? null : handle.memoryBytes;
      if (!mounted) {
        return;
      }
      final hasContent = filePath != null || (memoryBytes?.isNotEmpty ?? false);
      if (!hasContent) {
        setState(() {
          _error = AppLocalizations.of(context).readerPdfLoadFailed;
          _loading = false;
        });
        return;
      }
      setState(() {
        _sessionFilePath = filePath;
        _bytes = memoryBytes;
        _currentPage = restore.page;
        _pendingPercentFallback = restore.percentFallback;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = errorReason(error, AppLocalizations.of(context));
        _loading = false;
      });
    }
  }

  /// 恢复位置：服务端与本地进度按记录时刻取较新的一方，再取其精确页码。
  ///
  /// 两侧都只带百分比时把换算推迟到总页数已知之后，不在这里猜。
  Future<_PdfRestoreTarget> _resolveRestoreTarget() async {
    ReaderProgress? serverProgress;
    try {
      final detail = await ref.read(
        readerItemDetailProvider(widget.itemId).future,
      );
      serverProgress = detail.progress;
    } on Exception {
      serverProgress = null;
    }
    final local = await ReaderLocalProgress.loadLatest(widget.itemId);
    final localAt = DateTime.tryParse(local?['updatedAt']?.toString() ?? '');
    final serverAt = serverProgress?.updatedAt;
    final preferLocal =
        local != null &&
        localAt != null &&
        (serverAt == null || localAt.isAfter(serverAt));
    if (preferLocal) {
      final charOffset = _asInt(local['charOffset']);
      final pageIndex = _asInt(local['pageIndex']);
      final percent =
          _asDouble(local['bookProgress']) ??
          _asDouble(local['chapterProgress']);
      final hasExactPage =
          (charOffset != null && charOffset > 0) ||
          (pageIndex != null && pageIndex >= 0);
      if (!hasExactPage) {
        return (page: 1, percentFallback: percent);
      }
      return (
        page: resolvePdfStartPage(
          charOffset: charOffset,
          pageIndex: pageIndex,
          progressPercent: percent,
          totalPages: 0,
        ),
        percentFallback: null,
      );
    }
    if (serverProgress == null) {
      return (page: 1, percentFallback: null);
    }
    final hasExactPage =
        serverProgress.charOffset > 0 || (serverProgress.pageIndex ?? -1) >= 0;
    return (
      page: resolvePdfStartPage(
        charOffset: serverProgress.charOffset,
        pageIndex: serverProgress.pageIndex,
        progressPercent: serverProgress.progressPercent,
        totalPages: 0,
      ),
      percentFallback: hasExactPage ? null : serverProgress.progressPercent,
    );
  }

  /// 查看器就绪：总页数只在这里确定，百分比换算与首次上报都在此后进行。
  ///
  /// 先解析一次文档再交给 PdfViewer 二次解析会把同一份字节读两遍，
  /// 大 PDF 直接双倍占用内存。
  Future<void> _handleViewerReady(
    PdfDocument document,
    PdfViewerController controller,
  ) async {
    if (!mounted) {
      return;
    }
    final totalPages = document.pages.length;
    var currentPage = _currentPage;
    final fallback = _pendingPercentFallback;
    if (fallback != null && fallback > 0 && totalPages > 0) {
      currentPage = (fallback * totalPages).ceil().clamp(1, totalPages);
    }
    if (totalPages > 0) {
      currentPage = currentPage.clamp(1, totalPages);
    }
    if (controller.isReady) {
      _textSearcher ??= PdfTextSearcher(controller);
    }
    setState(() {
      _totalPages = totalPages;
      _currentPage = currentPage;
      _pendingPercentFallback = null;
      // PdfViewerController 在查看器挂载前调用 goToPage 会空断言崩溃，
      // 首帧渲染完成（控制器已 attach）后才放行音量键翻页。
      _viewerReady = true;
    });
    if (currentPage > 1) {
      await controller.goToPage(pageNumber: currentPage);
      if (!mounted) {
        return;
      }
    }
    try {
      final outline = await document.loadOutline();
      if (mounted && outline.isNotEmpty) {
        setState(() => _outline = outline);
      }
    } on Object {
      // 无目录或目录损坏不影响阅读正文。
    }
    if (!mounted) {
      return;
    }
    await _syncProgress(force: true);
  }

  /// 上报当前页码，并按节流窗口去重。
  ///
  /// 本地进度即时落盘：它是离线与崩溃后的唯一副本，也是下次打开的优先恢复源。
  Future<void> _syncProgress({bool force = false}) async {
    if (!_viewerReady || _totalPages <= 0) {
      return;
    }
    final now = DateTime.now();
    if (!force && now.difference(_lastSyncAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastSyncAt = now;
    final total = _totalPages;
    final bookProgress = total > 0 ? _currentPage / total : 0.0;
    // 退出路径先 unawaited 上报再 pop，本地落盘的 await 结束时本页可能已卸载，
    // 服务在 initState 已取好，这里不再触碰 ref（dispose 兜底同样走本方法）。
    final syncService = _progressSyncService;
    try {
      ReaderProgressBackupWeb.save(
        itemId: widget.itemId,
        chapterId: 'pdf',
        charOffset: _currentPage,
        chapterProgress: bookProgress,
        savedAt: now,
      );
      await ReaderLocalProgress.save(
        itemId: widget.itemId,
        chapterProgress: bookProgress,
        bookProgress: total > 0 ? bookProgress : null,
        mode: 'page',
        chapterId: 'pdf',
        charOffset: _currentPage,
        pageIndex: total > 0 ? _currentPage - 1 : null,
        updatedAt: now,
      );
      if (total <= 0) {
        // 总页数未知：上报会写成误导性百分比，只留本地页码。
        return;
      }
      await syncService.sync(
        itemId: widget.itemId,
        charOffset: _currentPage,
        progressPercent: bookProgress,
        readingMode: 'page',
        chapterId: 'pdf',
        pageIndex: _currentPage - 1,
        clientUpdatedAt: now,
      );
    } on Object catch (error) {
      devLog('PDF 阅读进度上报失败: ${error.runtimeType}');
    }
  }

  /// 退出是强一致节点：节流窗口内的最后一次翻页必须刷出去。
  Future<void> _finishReading() async {
    _recordSession();
    await _syncProgress(force: true);
  }

  /// 退出阅读器：顶栏返回钮与系统返回共用这一条通道。
  ///
  /// 顶栏钮以前直接 `context.pop()`，PopScope 收到的 `didPop` 为 true 而早退，
  /// 末次翻页进度既不落盘也不上报，详情页还停在进入前的旧读数；深链直入没有
  /// 可弹的层时 `context.pop()` 会抛 GoError，只能回落详情页路由。
  Future<void> _handleExit() async {
    if (_exitStarted || !mounted) {
      return;
    }
    _exitStarted = true;
    // 详情页必须等本次上报落库之后再失效：同一帧立即失效会让详情页重拉到还没
    // 更新的进度，续读指针显示回跳。导航不等上报结果。
    // 失效走容器而不是 ref——本页即将退出，Element 卸载后 ref 不再可用。
    final container = ProviderScope.containerOf(context, listen: false);
    unawaited(
      _finishReading().catchError((Object _) {}).whenComplete(() {
        container.invalidate(readerItemDetailProvider(widget.itemId));
        container.invalidate(readerStatsProvider);
        container.invalidate(readerCenterControllerProvider);
      }),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      // 阅读页由详情 push 进来，pop 才保得住来路；深链直入无栈可退时
      // exitDetailRoute 自己兜底，本页不直接写 go（模块页入口用 go 会把
      // 整条栈换掉，之后的系统返回直接退出应用）。
      exitDetailRoute(context, fallbackRoute: '/reader/items/${widget.itemId}');
    });
  }

  void _recordSession() {
    if (_sessionRecorded) {
      return;
    }
    _sessionRecorded = true;
    final resumedAt = _lastResumedAt;
    ReaderSessionRecorder.recordSession(
      itemId: widget.itemId,
      sessionStart: _sessionStart,
      activeReading:
          resumedAt == null
              ? _accumulatedActive
              : _accumulatedActive + DateTime.now().difference(resumedAt),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 保持句柄订阅：autoDispose provider 在无人监听时会释放句柄并删除明文会话文件，
    // 而查看器可能仍在按页映射该文件。
    ref.watch(pdfBookHandleProvider(widget.itemId));
    final hostedMobile = MobileShellScope.isHosted(context);
    if (_loading) {
      // 加载态保留返回入口：慢网或卡住时用户不能被困在纯色页面里。
      if (hostedMobile) {
        return Scaffold(
          backgroundColor: context.env.stage,
          body: SafeArea(
            child: Column(
              children: [
                MobileModuleHeader(
                  title: l10n.readerPdfTitle,
                  subtitle: '',
                  onBack: () => unawaited(_handleExit()),
                ),
                const Expanded(child: Center(child: AppLoading())),
              ],
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          flexibleSpace: const DesktopWindowDragRegion(
            child: SizedBox.expand(),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => unawaited(_handleExit()),
          ),
        ),
        body: const Center(child: AppLoading()),
      );
    }
    if (_error != null || (_sessionFilePath == null && _bytes == null)) {
      if (hostedMobile) {
        return Scaffold(
          backgroundColor: context.env.stage,
          body: SafeArea(
            child: Column(
              children: [
                MobileModuleHeader(
                  title: l10n.readerPdfTitle,
                  subtitle: '',
                  onBack: () => unawaited(_handleExit()),
                ),
                Expanded(
                  child: AppErrorView(
                    message: _error ?? l10n.readerPdfLoadFailed,
                    onRetry: () => unawaited(_load(forceRefresh: true)),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          flexibleSpace: const DesktopWindowDragRegion(
            child: SizedBox.expand(),
          ),
          title: Text(l10n.readerPdfTitle),
        ),
        body: AppErrorView(
          message: _error ?? l10n.readerPdfLoadFailed,
          onRetry: _load,
        ),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        await _handleExit();
      },
      child: Builder(
        builder: (context) {
          final readerSettings = ReaderViewSettings.fromJson(
            ref.watch(readerPreferencesProvider).value ??
                const <String, dynamic>{},
          );
          final useDesktopChrome =
              DesktopShellScope.isHosted(context) ||
              (!MobileShellScope.isHosted(context) && !isMobilePlatform);
          if (useDesktopChrome) {
            return _buildDesktopReader(context, l10n, readerSettings);
          }
          return _buildMobileReader(context, l10n, readerSettings);
        },
      ),
    );
  }

  void _jumpToPage(int target) {
    if (!_viewerReady || _totalPages <= 0) return;
    final clamped = target.clamp(1, _totalPages);
    if (clamped == _currentPage) return;
    setState(() => _currentPage = clamped);
    unawaited(_viewerController.goToPage(pageNumber: clamped));
    unawaited(_syncProgress());
  }

  void _zoomBy(bool zoomIn) {
    if (!_viewerReady) return;
    if (zoomIn) {
      unawaited(_viewerController.zoomUp());
    } else {
      unawaited(_viewerController.zoomDown());
    }
  }

  void _resetZoom() {
    if (!_viewerReady) return;
    unawaited(_viewerController.setZoom(_viewerController.centerPosition, 1.0));
  }

  void _rotatePages() {
    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
  }

  void _togglePanel(ReaderPanelType panel) {
    final closingSearch =
        _panelCoordinator.active == ReaderPanelType.search &&
        panel == ReaderPanelType.search;
    setState(() {
      _panelCoordinator.toggle(panel);
      if (_panelCoordinator.isOpen) _chromeVisible = true;
    });
    if (closingSearch) {
      _textSearcher?.resetTextSearch();
    }
  }

  void _closePanel() {
    final wasSearch = _panelCoordinator.active == ReaderPanelType.search;
    if (_panelCoordinator.close()) {
      if (wasSearch) {
        _textSearcher?.resetTextSearch();
      }
      setState(() {});
      _desktopFocusNode.requestFocus();
    }
  }

  void _jumpToOutlineNode(PdfOutlineNode node) {
    final dest = node.dest;
    if (dest == null || !_viewerReady) return;
    setState(() => _currentPage = dest.pageNumber.clamp(1, _totalPages));
    unawaited(_viewerController.goToDest(dest));
    unawaited(_syncProgress());
    _closePanel();
  }

  Future<void> _toggleCurrentPageBookmark(
    List<ReaderBookmark> bookmarks,
  ) async {
    if (!_viewerReady || _totalPages <= 0) return;
    final dataManager = ref.read(readerDataManagerProvider);
    final existing =
        bookmarks.where((b) => b.charOffset == _currentPage).firstOrNull;
    try {
      if (existing != null) {
        await dataManager.deleteBookmark(existing.id);
      } else {
        await dataManager.createBookmark(
          itemId: widget.itemId,
          chapterId: 'pdf',
          charOffset: _currentPage,
          progressPercent: (_currentPage / _totalPages).clamp(0.0, 1.0),
        );
      }
      if (mounted) ref.invalidate(readerItemBookmarksProvider(widget.itemId));
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('切换 PDF 书签失败: ${error.runtimeType}');
      }
    }
  }

  Future<void> _deleteBookmark(ReaderBookmark bookmark) async {
    try {
      await ref.read(readerDataManagerProvider).deleteBookmark(bookmark.id);
      if (mounted) ref.invalidate(readerItemBookmarksProvider(widget.itemId));
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('删除 PDF 书签失败: ${error.runtimeType}');
      }
    }
  }

  Widget _buildDesktopReader(
    BuildContext context,
    AppLocalizations l10n,
    ReaderViewSettings readerSettings,
  ) {
    final detail =
        ref.watch(readerItemDetailProvider(widget.itemId)).asData?.value;
    final bookmarks =
        ref.watch(readerItemBookmarksProvider(widget.itemId)).asData?.value ??
        const <ReaderBookmark>[];
    final isBookmarked = bookmarks.any((b) => b.charOffset == _currentPage);
    final bookTitle =
        (detail?.item.title.trim().isNotEmpty ?? false)
            ? detail!.item.title.trim()
            : l10n.readerPdfTitle;
    return PdfDesktopReaderScaffold(
      focusNode: _desktopFocusNode,
      settings: readerSettings,
      title: bookTitle,
      currentPage: _currentPage,
      totalPages: _totalPages,
      chromeVisible: _chromeVisible,
      viewerReady: _viewerReady,
      viewer: _buildViewerBody(readerSettings),
      activePanel: _panelCoordinator.active,
      outline: _outline,
      textSearcher: _textSearcher,
      bookmarks: bookmarks,
      isCurrentPageBookmarked: isBookmarked,
      onBack: () => unawaited(_handleExit()),
      onJumpToPage: _jumpToPage,
      onZoomOut: () => _zoomBy(false),
      onZoomReset: _resetZoom,
      onZoomIn: () => _zoomBy(true),
      onRotate: _rotatePages,
      onTogglePanel: _togglePanel,
      onClosePanel: _closePanel,
      onToggleBookmark: () => unawaited(_toggleCurrentPageBookmark(bookmarks)),
      onDeleteBookmark: (bm) => unawaited(_deleteBookmark(bm)),
      onSelectOutlineNode: _jumpToOutlineNode,
      onSettingsChanged:
          (next) => unawaited(
            ref.read(readerPreferencesProvider.notifier).save(next.toJson()),
          ),
      onToggleChrome: () => setState(() => _chromeVisible = !_chromeVisible),
    );
  }

  Widget _buildMobileReader(
    BuildContext context,
    AppLocalizations l10n,
    ReaderViewSettings readerSettings,
  ) {
    final detail =
        ref.watch(readerItemDetailProvider(widget.itemId)).asData?.value;
    final bookmarks =
        ref.watch(readerItemBookmarksProvider(widget.itemId)).asData?.value ??
        const <ReaderBookmark>[];
    final isBookmarked = bookmarks.any((b) => b.charOffset == _currentPage);
    final bookTitle =
        (detail?.item.title.trim().isNotEmpty ?? false)
            ? detail!.item.title.trim()
            : l10n.readerPdfTitle;
    return PdfMobileReaderScaffold(
      settings: readerSettings,
      title: bookTitle,
      currentPage: _currentPage,
      totalPages: _totalPages,
      chromeVisible: _chromeVisible,
      viewerReady: _viewerReady,
      viewer: _buildViewerBody(readerSettings),
      outline: _outline,
      textSearcher: _textSearcher,
      bookmarks: bookmarks,
      isCurrentPageBookmarked: isBookmarked,
      onBack: () => unawaited(_handleExit()),
      onToggleChrome: () => setState(() => _chromeVisible = !_chromeVisible),
      onJumpToPage: _jumpToPage,
      onZoomReset: _resetZoom,
      onRotate: _rotatePages,
      onToggleBookmark: () => unawaited(_toggleCurrentPageBookmark(bookmarks)),
      onDeleteBookmark: (bm) => unawaited(_deleteBookmark(bm)),
      onSelectOutlineNode: _jumpToOutlineNode,
      onSettingsChanged:
          (next) => unawaited(
            ref.read(readerPreferencesProvider.notifier).save(next.toJson()),
          ),
    );
  }

  /// 暗色阅读滤镜：将白底黑字 PDF 柔和反色至深炭纸面 (#1D1C1A) 与暖灰白字 (#DFDDD8)，
  /// 避免纯黑纯白高反差刺眼。
  static const ColorFilter _pdfDarkModeFilter = ColorFilter.matrix(<double>[
    -0.761,
    0,
    0,
    0,
    223,
    0,
    -0.757,
    0,
    0,
    221,
    0,
    0,
    -0.745,
    0,
    216,
    0,
    0,
    0,
    1,
    0,
  ]);

  /// 护眼羊皮纸调制滤镜：保持黑色墨迹锐利，仅将白纸背景柔和暖化。
  static const ColorFilter _pdfSepiaFilter = ColorFilter.mode(
    ReaderReadingPalette.pdfSepiaPaperTint,
    BlendMode.modulate,
  );

  /// 渲染主体：原生端按页映射会话文件，Web 端回退到内存字节；
  /// 并根据当前主题施加夜间柔和反色或护眼暖纸滤镜。
  Widget _buildViewerBody(ReaderViewSettings readerSettings) {
    final isDark = readerSettings.isDark;
    final isEyeCare =
        !isDark && readerSettings.paletteId == ReaderReadingPalette.eyeCare.id;
    // 在应用反色或暖纸调制滤镜时，PdfViewer 自身背景使用白色基准，经滤镜后自然落到目标纸面色，
    // 防止画布底色被二次反色发灰。
    final viewerBgColor =
        (isDark || isEyeCare) ? Colors.white : readerSettings.surfaceColor;
    final params = PdfViewerParams(
      backgroundColor: viewerBgColor,
      pagePaintCallbacks: [
        (canvas, pageRect, page) =>
            _textSearcher?.pageTextMatchPaintCallback(canvas, pageRect, page),
      ],
      onViewerReady: (document, controller) {
        unawaited(_handleViewerReady(document, controller));
      },
      onPageChanged: (pageNumber) {
        if (pageNumber == null) {
          return;
        }
        setState(() => _currentPage = pageNumber);
        unawaited(_syncProgress());
      },
    );
    final Widget viewer;
    final filePath = _sessionFilePath;
    if (filePath != null) {
      viewer = PdfViewer.file(
        filePath,
        controller: _viewerController,
        initialPageNumber: _currentPage,
        params: params,
      );
    } else {
      final bytes = _bytes;
      if (bytes == null) {
        return AppErrorView(
          message: AppLocalizations.of(context).readerPdfDataNotReady,
        );
      }
      viewer = PdfViewer.data(
        bytes,
        sourceName: 'reader-${widget.itemId}',
        controller: _viewerController,
        initialPageNumber: _currentPage,
        params: params,
      );
    }
    Widget result = viewer;
    if (_quarterTurns != 0) {
      result = RotatedBox(quarterTurns: _quarterTurns, child: result);
    }
    if (isDark) {
      return ColorFiltered(colorFilter: _pdfDarkModeFilter, child: result);
    }
    if (isEyeCare) {
      return ColorFiltered(colorFilter: _pdfSepiaFilter, child: result);
    }
    return result;
  }
}

/// 恢复页码：精确页码优先，其次页索引，最后才按全书比例反推。
///
/// 百分比是浮点舍入后的派生量，页数越多偏差越大；只有两者都缺失时才用它兜底。
/// [totalPages] 为 0 表示总页数未知，此时不做钳制（精确页码本身不依赖它）。
int resolvePdfStartPage({
  required int? charOffset,
  required int? pageIndex,
  required double? progressPercent,
  required int totalPages,
}) {
  if (charOffset != null && charOffset > 0) {
    return totalPages > 0 ? charOffset.clamp(1, totalPages) : charOffset;
  }
  if (pageIndex != null && pageIndex >= 0) {
    final page = pageIndex + 1;
    return totalPages > 0 ? page.clamp(1, totalPages) : page;
  }
  if (totalPages <= 0 || progressPercent == null || progressPercent <= 0) {
    return 1;
  }
  return (progressPercent * totalPages).ceil().clamp(1, totalPages);
}

int? _asInt(dynamic value) => switch (value) {
  int() => value,
  num() => value.toInt(),
  _ => null,
};

double? _asDouble(dynamic value) => switch (value) {
  double() => value,
  num() => value.toDouble(),
  _ => null,
};
