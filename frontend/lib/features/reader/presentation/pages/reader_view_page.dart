import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, compute, kDebugMode, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/reader/presentation/widgets/scroll_restore.dart';
import 'package:omninest/app/appearance/application/font_scale_scope.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/fullscreen_helper.dart' as fs;
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/features/reader/application/reader_chapter_load_coordinator.dart';
import 'package:omninest/features/reader/application/reader_progress_sync_service.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/application/reader_progress_save_coordinator.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_loader.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_block_text.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_skeleton.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_deferred_restore_overlay.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_image_budget_notice.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_pagination_engine.dart';
import 'package:omninest/features/reader/application/reader_progress_backup_port.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_position_tracker.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_controls.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_bottom_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_progress_indicator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_navigation.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_adaptive_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_find_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_locator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shortcut_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_selection_key_actions.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shortcuts.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_builders.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_controls_mixin.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_library_actions_mixin.dart';
import 'package:omninest/features/reader/application/reader_neural_tts_engine.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';
import 'package:omninest/features/reader/application/reader_session_recorder.dart';
import 'package:omninest/features/reader/application/reader_tts_media_session.dart';
import 'package:omninest/features/reader/application/reader_tts_speed_controller.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_immersive_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_viewport_metrics.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_comfort_filter.dart';
import 'package:omninest/features/reader/presentation/widgets/desktop_reader_popover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_mixin.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_interaction_mixin.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_settings_mixin.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_top_bar.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';
import 'package:omninest/platform/android/reader_volume_key_service.dart';

part 'reader_view_page_commands.dart';
part 'reader_view_page_layout.dart';

class _ReaderViewPageState extends ConsumerState<ReaderViewPage>
    with
        WidgetsBindingObserver,
        _ReaderViewPageSessionClock,
        ReaderViewPageBuilders,
        ReaderViewPageSettingsMixin,
        ReaderViewPageControlsMixin,
        ReaderViewPageLibraryActionsMixin,
        ReaderViewPageMixin,
        ReaderViewPageInteractionMixin {
  void _updateState(VoidCallback update) {
    if (mounted) setState(update);
  }

  // ── 核心组件 ──
  final _positionTracker = ReaderPositionTracker();
  ReaderContentLoader? _contentLoader;
  final _pageTurnController = ReaderPageTurnController();
  final ReaderPanelCoordinator _panelCoordinator = ReaderPanelCoordinator();
  final ReaderCommandGate _readerCommandGate = ReaderCommandGate();

  /// Book 模式翻页使用轻量 60ms 防抖门，对齐漫画阅读器连翻手感。
  final ReaderCommandGate _bookPageCommandGate = ReaderCommandGate(
    interval: const Duration(milliseconds: 60),
  );
  VoidCallback? _volumeKeyEventCancel;
  bool _volumeKeyPagingPushed = false;
  bool _ttsPlaybackActive = false;
  ReaderTtsPlaybackController? _ttsController;
  bool _ttsImmersiveMode = false;
  bool _ttsAutoFollowEnabled = true;
  DateTime _ttsProgrammaticNavUntil = DateTime.fromMillisecondsSinceEpoch(0);
  int _ttsFollowGeneration = 0;
  Object? _lastTtsSyncSignature;
  bool _ttsSyncScheduled = false;
  ReaderItemDetail? _pendingTtsDetail;
  ReaderChapterContent? _pendingTtsContent;
  final ReaderChapterLoadCoordinator _chapterLoadCoordinator =
      ReaderChapterLoadCoordinator();
  final ReaderPageLocator _pageLocator = ReaderPageLocator();
  late final ReaderProgressSaveCoordinator _progressSaveCoordinator;
  late final WindowChromeController _windowChromeController;
  WindowChromeLease? _windowChromeLease;
  double _lastTextScale = 1;

  @override
  WindowChromeController get windowChromeController => _windowChromeController;

  @override
  WindowChromeLease? get windowChromeLease => _windowChromeLease;

  @override
  set windowChromeLease(WindowChromeLease? value) {
    _windowChromeLease = value;
  }

  // ── 渲染状态 ──
  final ScrollController _scrollController = ScrollController();

  /// 页模式就绪页数通知器：PageNavigator 预取进度直连 ReaderPageView，不再触发父级整页重建。
  final ValueNotifier<int> _pageCountNotifier = ValueNotifier<int>(0);
  int _pageModePage = 0;

  // ── 进度 ──
  // 章节内进度通知器：滚动/翻页热路径只更新此值，UI 消费者局部重建。
  final ValueNotifier<double> _scrollProgressNotifier = ValueNotifier<double>(
    0,
  );
  // 全书进度通知器：_bookProgress 计算是 O(章节)，用防抖避免逐帧重算。
  // null 表示清单或本章字符数尚不可用，不得退化成章内比例。
  final ValueNotifier<double?> _bookProgressNotifier = ValueNotifier<double?>(
    null,
  );
  Timer? _bookProgressRecomputeTimer;
  double _lastBookProgressInput = -1;
  DateTime? _lastAppliedProgressAt;

  /// 本机最近推送的进度快照，按上报顺序保留最多 12 条。
  ///
  /// 连续滚动时上一条上报的详情刷新可能在用户已经滚出新位置之后才回来，
  /// 只留最新一条会把上一条本机回声误判成"远端新进度"并重放。
  final List<ReaderProgressSnapshot> _recentOwnSaves = [];
  static const int _recentOwnSavesLimit = 12;
  // 清单版本缓存：dispose 路径不能读 Provider，写入与降级判定都用这份缓存。
  int? _manifestVersionCache;
  double? _pendingChapterProgress; // 恢复时的章节进度比例（0-1）
  int? _pendingRestoreCharOffset; // 模式切换时待恢复的字符偏移（用于精确像素定位）
  bool _isRestoringProgress = false; // 正在恢复阅读位置，显示加载遮罩
  bool _modeSwitchInProgress = false; // 模式切换中，首次翻页/滚动后清除
  int? _modeSwitchAnchor; // 模式切换时冻结的 charOffset，真实翻页或切章后释放
  int _restoreTargetCharOffset = 0; // 当前恢复目标 charOffset，用于防回退
  DateTime _restoreSilenceUntil = DateTime.fromMillisecondsSinceEpoch(
    0,
  ); // 恢复后静默窗口
  DateTime _lastPointerDownTime = DateTime.fromMillisecondsSinceEpoch(
    0,
  ); // 最后一次真实触摸
  final _restore = ScrollRestore(); // 滚动位置恢复器（封装帧回调生命周期）

  // ── 章节导航与返回原进度 ──
  ReaderChapterNavigationIntent _chapterNavigationIntent =
      const ReaderChapterNavigationIntent.resume();
  ReaderProgressSnapshot? _returnToProgressSnapshot;
  bool _showReturnControl = false; // 是否显示"返回原进度"控件
  Timer? _returnControlTimer; // 自动隐藏计时器
  // 被方向性守卫丢弃的同章远端进度，与是否显示其跳转提示。
  ReaderProgressSnapshot? _remoteProgressCandidate;
  bool _showRemoteProgressCue = false;
  Timer? _remoteProgressTimer;
  DateTime? _remoteProgressCueOfferedAt;

  // ── 并发控制 ──
  bool _isSwitchingChapter = false;
  bool _isLoadingChapter = false;
  bool _showChapterLoadingOverlay = false;
  Timer? _chapterLoadingTimer;
  int _loadGeneration = 0;

  // ── UI 状态 ──
  ReaderViewSettings _settings = ReaderViewSettings();
  late String _currentChapterId = widget.chapterId;
  String _activeSearchQuery = '';
  List<ReaderBookSearchMatch> _activeSearchMatches = const [];
  int _activeSearchMatchIndex = -1;
  ReaderChapterContent? _cachedContent;
  // 图片降级提示的关闭状态只属于当前这一章：切章后必须重新出现，
  // 否则一次关闭会把后续章节的缺图数一起静音。
  String? _dismissedImageBudgetChapterId;
  // 原型阅读器进入页面时默认展示顶部和底部 chrome。控制栏初始隐藏会让桌面
  // 用户只能看到正文，返回、目录和阅读模式入口都要靠猜测点按，短章节甚至
  // 会被误判成空白页。显示状态仍由中心点按和自动隐藏逻辑接管。
  bool _showControls = true;
  bool _showTts = false;
  bool _isHoveringControls = false; // Web 端鼠标是否悬停在控件栏上
  bool _isBookmarked = false;
  List<ReaderBookmark> _bookmarks = const [];
  Timer? _autoNightTimer;
  bool _lastNightFlag = ReaderViewSettings.isNightHour();
  // null 表示详情尚未加载且用户未切换过书架状态；顶栏按详情初始值派生。
  bool? _bookshelfOverride;
  bool _bookmarkBusy = false;
  bool _bookshelfBusy = false;
  // 选区活跃状态使用 ValueNotifier 局部通知翻页物理锁与手势门控，
  // 严禁在选字首帧触发整页 setState 重建导致 SelectionArea 闪烁。
  final ValueNotifier<bool> _selectionActiveNotifier = ValueNotifier<bool>(
    false,
  );

  /// 跨页/双栏清除选区广播触发器：每次自增通知所有活跃 ReaderViewContent
  /// 显式调用 `SelectableRegion.clearSelection()`，根除桌面端僵尸选区。
  final ValueNotifier<int> _clearSelectionTrigger = ValueNotifier<int>(0);

  /// 双栏/跨页多 SelectionArea 归属跟踪：避免左右页互踩 selectionActive 布尔状态。
  final Set<Object> _activeSelectionOwners = <Object>{};
  final ValueNotifier<Object?> _activeSelectionOwnerNotifier =
      ValueNotifier<Object?>(null);
  bool get _selectionActive => _selectionActiveNotifier.value;
  // 选区键盘动作槽：正文在有有效选区时写入，_handleReaderKeyEvent 先于
  // ReaderShortcutResolver 分发；普通字段，不参与 build 重建。
  ReaderSelectionKeyActions? _selectionKeyActions;
  bool _exitRequested = false;
  ParsedBook? _parsedBookSnapshot;
  // 章节列表缓存：parsedBook 身份不变时复用，避免每次 build O(章节) 重分配。
  ParsedBook? _chaptersCacheSource;
  List<ReaderChapter> _chaptersCache = const [];
  bool _readerBuildWorkScheduled = false;
  ParsedBook? _pendingParsedBook;
  ReaderChapterContent? _pendingReaderContent;
  List<ReaderChapter>? _pendingReaderChapters;
  bool _pendingReaderProviderError = false;

  ReaderAnnotationHandler? _annotationHandler;
  Timer? _hideTimer;
  Timer? _persistTimer;
  Timer? _repaginateTimer;
  Timer? _dismissReturnTimer;
  int _syncProgressGeneration = 0;
  String? _cachedPlainText;
  String? _cachedContentSource;
  Size? _lastViewportSize;
  Size? _pageViewportSize;
  ReaderViewportMetrics? _lastViewportMetrics;
  EdgeInsets _lastSafePadding = EdgeInsets.zero;
  double _lastViewPaddingTop = 0;
  String? _lastLoadedChapterId;

  bool get _isPageMode => supportsPageMode && _settings.readingMode == 'page';

  // ── 抽象成员实现（ReaderViewPageMixin + ReaderViewPageBuilders 共用） ──
  @override
  ReaderPositionTracker get positionTracker => _positionTracker;
  @override
  ReaderPageTurnController get pageTurnController => _pageTurnController;
  @override
  ReaderContentLoader? get contentLoader => _contentLoader;
  @override
  set contentLoader(ReaderContentLoader? v) => _contentLoader = v;
  @override
  ScrollController get scrollController => _scrollController;
  @override
  ScrollRestore get restore => _restore;
  @override
  ReaderViewSettings get settings => _settings;
  @override
  set settings(ReaderViewSettings v) {
    _settings = v;
    _annotationHandler?.updateSettings(v);
  }

  @override
  String get currentChapterId => _currentChapterId;
  @override
  set currentChapterId(String v) {
    _currentChapterId = v;
    _annotationHandler?.updateChapter(v);
  }

  @override
  ReaderChapterContent? get cachedContent => _cachedContent;
  @override
  set cachedContent(ReaderChapterContent? v) => _cachedContent = v;
  @override
  ReaderAnnotationHandler? get annotationHandler => _annotationHandler;
  @override
  int get pageModePage => _pageModePage;
  @override
  set pageModePage(int v) => _pageModePage = v;
  @override
  ValueNotifier<int> get pageCountNotifier => _pageCountNotifier;
  @override
  double get scrollProgress => _scrollProgressNotifier.value;

  @override
  set scrollProgress(double v) {
    _scrollProgressNotifier.value = v;
    _scheduleBookProgressRecompute();
  }

  @override
  void refreshBookProgressNow() {
    if (!mounted) {
      return;
    }
    _bookProgressRecomputeTimer?.cancel();
    _bookProgressRecomputeTimer = null;
    _lastBookProgressInput = _scrollProgressNotifier.value;
    _bookProgressNotifier.value = _bookProgress;
  }

  @override
  void resetBookProgressInput() {
    _lastBookProgressInput = -1;
  }

  @override
  DateTime? get lastAppliedProgressAt => _lastAppliedProgressAt;
  @override
  set lastAppliedProgressAt(DateTime? v) => _lastAppliedProgressAt = v;

  /// 记录本机推送的进度快照，供回声判定使用。
  @override
  void noteOwnProgressSave(ReaderProgressSnapshot snapshot) {
    _recentOwnSaves.add(snapshot);
    while (_recentOwnSaves.length > _recentOwnSavesLimit) {
      _recentOwnSaves.removeAt(0);
    }
  }

  @override
  ReaderProgressSnapshot? get lastOwnProgressSave =>
      _recentOwnSaves.isEmpty ? null : _recentOwnSaves.last;

  @override
  bool isOwnProgressEcho(ReaderProgressSnapshot snapshot) {
    return _isOwnProgressEcho(snapshot);
  }

  @override
  double? get pendingChapterProgress => _pendingChapterProgress;
  @override
  set pendingChapterProgress(double? v) => _pendingChapterProgress = v;
  @override
  int? get pendingRestoreCharOffset => _pendingRestoreCharOffset;
  @override
  set pendingRestoreCharOffset(int? v) => _pendingRestoreCharOffset = v;
  @override
  ReaderChapterNavigationIntent get chapterNavigationIntent =>
      _chapterNavigationIntent;
  @override
  set chapterNavigationIntent(ReaderChapterNavigationIntent v) =>
      _chapterNavigationIntent = v;
  @override
  bool get isRestoringProgress => _isRestoringProgress;
  @override
  set isRestoringProgress(bool v) => _isRestoringProgress = v;
  @override
  bool get modeSwitchInProgress => _modeSwitchInProgress;
  @override
  set modeSwitchInProgress(bool v) => _modeSwitchInProgress = v;
  @override
  int? get modeSwitchAnchor => _modeSwitchAnchor;
  @override
  set modeSwitchAnchor(int? v) => _modeSwitchAnchor = v;
  @override
  int get restoreTargetCharOffset => _restoreTargetCharOffset;
  @override
  set restoreTargetCharOffset(int v) => _restoreTargetCharOffset = v;
  @override
  DateTime get restoreSilenceUntil => _restoreSilenceUntil;
  @override
  set restoreSilenceUntil(DateTime v) => _restoreSilenceUntil = v;
  @override
  DateTime get lastPointerDownTime => _lastPointerDownTime;
  @override
  set lastPointerDownTime(DateTime v) => _lastPointerDownTime = v;
  @override
  ReaderProgressSnapshot? get returnToProgressSnapshot =>
      _returnToProgressSnapshot;
  @override
  set returnToProgressSnapshot(ReaderProgressSnapshot? v) =>
      _returnToProgressSnapshot = v;
  @override
  bool get showReturnControl => _showReturnControl;
  @override
  set showReturnControl(bool v) => _showReturnControl = v;
  @override
  Timer? get returnControlTimer => _returnControlTimer;
  @override
  set returnControlTimer(Timer? v) => _returnControlTimer = v;
  @override
  Timer? get dismissReturnTimer => _dismissReturnTimer;
  @override
  set dismissReturnTimer(Timer? v) => _dismissReturnTimer = v;
  @override
  ReaderProgressSnapshot? get remoteProgressCandidate =>
      _remoteProgressCandidate;
  @override
  set remoteProgressCandidate(ReaderProgressSnapshot? v) =>
      _remoteProgressCandidate = v;
  @override
  bool get showRemoteProgressCue => _showRemoteProgressCue;
  @override
  set showRemoteProgressCue(bool v) => _showRemoteProgressCue = v;
  @override
  Timer? get remoteProgressTimer => _remoteProgressTimer;
  @override
  set remoteProgressTimer(Timer? v) => _remoteProgressTimer = v;
  @override
  DateTime? get remoteProgressCueOfferedAt => _remoteProgressCueOfferedAt;
  @override
  set remoteProgressCueOfferedAt(DateTime? v) =>
      _remoteProgressCueOfferedAt = v;
  @override
  bool get isSwitchingChapter => _isSwitchingChapter;
  @override
  set isSwitchingChapter(bool v) => _isSwitchingChapter = v;
  @override
  bool get isLoadingChapter => _isLoadingChapter;
  @override
  set isLoadingChapter(bool v) => _isLoadingChapter = v;
  @override
  bool get showChapterLoadingOverlay => _showChapterLoadingOverlay;
  @override
  set showChapterLoadingOverlay(bool v) => _showChapterLoadingOverlay = v;
  @override
  Timer? get chapterLoadingTimer => _chapterLoadingTimer;
  @override
  set chapterLoadingTimer(Timer? v) => _chapterLoadingTimer = v;
  @override
  int get loadGeneration => _loadGeneration;
  @override
  set loadGeneration(int v) => _loadGeneration = v;
  @override
  bool get showControls => _showControls;
  @override
  set showControls(bool v) => _showControls = v;
  @override
  bool get showTts => _showTts;
  @override
  set showTts(bool v) => _showTts = v;
  @override
  bool get isHoveringControls => _isHoveringControls;
  @override
  set isHoveringControls(bool v) => _isHoveringControls = v;
  @override
  bool get isBookmarked => _isBookmarked;
  @override
  List<ReaderBookmark> get bookmarks => _bookmarks;
  @override
  set bookmarks(List<ReaderBookmark> v) => _bookmarks = v;
  @override
  bool get isPanelOpen => _panelCoordinator.isOpen;
  @override
  set isBookmarked(bool v) => _isBookmarked = v;
  @override
  bool get isInBookshelf => _bookshelfOverride ?? false;
  @override
  set isInBookshelf(bool v) => _bookshelfOverride = v;
  @override
  bool get bookmarkBusy => _bookmarkBusy;
  @override
  set bookmarkBusy(bool v) => _bookmarkBusy = v;
  @override
  bool get bookshelfBusy => _bookshelfBusy;
  @override
  set bookshelfBusy(bool v) => _bookshelfBusy = v;
  @override
  Timer? get hideTimer => _hideTimer;
  @override
  set hideTimer(Timer? v) => _hideTimer = v;
  @override
  Timer? get persistTimer => _persistTimer;
  @override
  set persistTimer(Timer? v) => _persistTimer = v;
  @override
  Timer? get repaginateTimer => _repaginateTimer;
  @override
  set repaginateTimer(Timer? v) => _repaginateTimer = v;
  @override
  ReaderProgressSaveCoordinator get progressSaveCoordinator =>
      _progressSaveCoordinator;
  @override
  int get syncProgressGeneration => _syncProgressGeneration;
  @override
  set syncProgressGeneration(int v) => _syncProgressGeneration = v;
  @override
  String? get cachedPlainText => _cachedPlainText;
  @override
  set cachedPlainText(String? v) => _cachedPlainText = v;
  @override
  String? get cachedContentSource => _cachedContentSource;
  @override
  set cachedContentSource(String? v) => _cachedContentSource = v;
  @override
  Size? get lastViewportSize => _lastViewportSize;
  @override
  set lastViewportSize(Size? v) => _lastViewportSize = v;
  @override
  DateTime get sessionStart => _sessionStart;
  @override
  ReaderChapterLoadCoordinator get chapterLoadCoordinator =>
      _chapterLoadCoordinator;
  @override
  ReaderPageLocator get pageLocator => _pageLocator;
  @override
  String? get lastLoadedChapterId => _lastLoadedChapterId;
  @override
  set lastLoadedChapterId(String? v) => _lastLoadedChapterId = v;
  @override
  bool get isPageMode => _isPageMode;
  @override
  String get currentChapterTitle => _currentChapterTitle;
  @override
  double? get bookProgress => _bookProgress;

  /// 通知器保存的是最近一次算出的值，读取不触碰 Provider，
  /// 因此 dispose 之后仍然可用；null 表示全书口径尚不可用。
  @override
  double? get lastKnownBookProgress => _bookProgressNotifier.value;

  @override
  int? get currentManifestVersion {
    if (!mounted) {
      return _manifestVersionCache;
    }
    final version =
        ref
            .read(readerItemDetailProvider(widget.itemId))
            .value
            ?.item
            .manifestVersion;
    if (version != null) {
      _manifestVersionCache = version;
    }
    return _manifestVersionCache;
  }

  @override
  int? get lastKnownManifestVersion => _manifestVersionCache;

  @override
  String get itemId => widget.itemId;
  @override
  String get activeSearchQuery => _activeSearchQuery;
  @override
  bool get exitRequested => _exitRequested;
  @override
  set exitRequested(bool value) => _exitRequested = value;
  @override
  Size? get pageViewportSize => _pageViewportSize;
  @override
  set pageViewportSize(Size? value) => _pageViewportSize = value;
  @override
  ReaderViewportMetrics? get lastViewportMetrics => _lastViewportMetrics;
  @override
  set lastViewportMetrics(ReaderViewportMetrics? value) =>
      _lastViewportMetrics = value;
  @override
  EdgeInsets get lastSafePadding => _lastSafePadding;

  @override
  void onReaderSelectionActive(bool active) {
    if (!active) {
      _activeSelectionOwners.clear();
      _activeSelectionOwnerNotifier.value = null;
      _selectionKeyActions = null;
    }
    if (_selectionActiveNotifier.value == active || !mounted) {
      return;
    }
    _selectionActiveNotifier.value = active;
  }

  @override
  void onReaderSelectionOwnerChanged(Object owner, bool active) {
    if (active) {
      _activeSelectionOwners.add(owner);
      if (!identical(_activeSelectionOwnerNotifier.value, owner)) {
        _activeSelectionOwnerNotifier.value = owner;
      }
    } else {
      _activeSelectionOwners.remove(owner);
      if (identical(_activeSelectionOwnerNotifier.value, owner)) {
        _activeSelectionOwnerNotifier.value =
            _activeSelectionOwners.isEmpty ? null : _activeSelectionOwners.last;
      }
    }
    final nextActive = _activeSelectionOwners.isNotEmpty;
    if (!nextActive) {
      _selectionKeyActions = null;
    }
    if (!mounted || _selectionActiveNotifier.value == nextActive) {
      return;
    }
    _selectionActiveNotifier.value = nextActive;
  }

  @override
  bool get selectionActive => _selectionActiveNotifier.value;

  @override
  ValueListenable<bool> get selectionActiveListenable =>
      _selectionActiveNotifier;

  @override
  ValueListenable<int> get clearSelectionTrigger => _clearSelectionTrigger;

  @override
  ValueListenable<Object?> get activeSelectionOwnerListenable =>
      _activeSelectionOwnerNotifier;

  @override
  void registerReaderSelectionKeyActions(ReaderSelectionKeyActions? actions) {
    _selectionKeyActions = actions;
  }

  @override
  void clearReaderSelection() {
    _activeSelectionOwners.clear();
    _activeSelectionOwnerNotifier.value = null;
    _clearSelectionTrigger.value++;
    FocusManager.instance.primaryFocus?.unfocus();
    _selectionActiveNotifier.value = false;
    _selectionKeyActions = null;
  }

  @override
  void openAnnotationsPanel() {
    if (_panelCoordinator.active == ReaderPanelType.annotations) return;
    _toggleReaderPanel(ReaderPanelType.annotations);
  }

  @override
  void onUserManualNavigationDuringTts() {
    final ctrl = _ttsController;
    if (!_showTts ||
        _ttsImmersiveMode ||
        ctrl == null ||
        !ctrl.isPlaying ||
        !_ttsAutoFollowEnabled) {
      return;
    }
    if (DateTime.now().isBefore(_ttsProgrammaticNavUntil)) {
      return;
    }
    if (_isPageMode) {
      final range = currentPageCharRange();
      final chunk = ctrl.currentChunk;
      if (range != null &&
          chunk != null &&
          chunk.endOffset > range.$1 &&
          chunk.startOffset < range.$2) {
        return;
      }
    }
    _updateState(() => _ttsAutoFollowEnabled = false);
  }

  late ReaderProgressSyncService _progressSync;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_settings.usesBookDesk) {
      unawaited(PaperGrainCache.ensureLoaded());
    }
    _autoNightTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || !_settings.autoNight) return;
      final nowNight = ReaderViewSettings.isNightHour();
      if (nowNight != _lastNightFlag) {
        _lastNightFlag = nowNight;
        setState(() {});
      }
    });
    _startReadingHeartbeat(); // 15s 阅读心跳（原型 Reader.tsx:182）
    _chapterNavigationIntent =
        ReaderChapterNavigationIntent.intentForRouteEntry(
          widget.entry,
          charOffset: widget.initialCharOffset,
        );
    _progressSync = ref.read(readerProgressSyncServiceProvider);
    _windowChromeController = ref.read(windowChromeControllerProvider.notifier);
    _progressSaveCoordinator = ReaderProgressSaveCoordinator(
      writer: (snapshot) async {
        ReaderProgressBackupWeb.save(
          itemId: widget.itemId,
          chapterId: snapshot.chapterId,
          charOffset: snapshot.charOffset,
          chapterProgress: snapshot.chapterProgress,
          manifestVersion: snapshot.manifestVersion,
          savedAt: snapshot.updatedAt,
        );
        await ReaderLocalProgress.save(
          itemId: widget.itemId,
          chapterProgress: snapshot.chapterProgress,
          mode: snapshot.mode,
          chapterId: snapshot.chapterId,
          charOffset: snapshot.charOffset,
          bookProgress: snapshot.bookProgress,
          manifestVersion: snapshot.manifestVersion,
          updatedAt: snapshot.updatedAt,
        );
      },
      onError: (error, stackTrace) {
        if (kDebugMode) {
          readerDebugLog('ReaderView: local progress save failed: $error');
        }
      },
    );
    if (kIsWeb) BrowserContextMenu.disableContextMenu();
    _volumeKeyEventCancel = ReaderVolumeKeyService.instance().addListener(
      _handleVolumeKeyEvent,
    );
    unawaited(
      loadSettings().then((_) {
        if (mounted) syncVolumeKeyPaging();
      }),
    );
    checkBookmarkState();
    scrollController.addListener(onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 分页测量只跟随系统缩放；应用字体档位变化不应触发阅读器重排。
    _lastTextScale = FontScaleScope.systemScalerOf(context).scale(1);
    // 活动期捕获视口与插边缓存：dispose 时元素已 defunct，
    // 禁止任何 MediaQuery 祖先查找（退出备份计算使用这份缓存）。
    _lastViewportSize = MediaQuery.sizeOf(context);
    _lastSafePadding = MediaQuery.viewPaddingOf(context);
    _lastViewPaddingTop = _lastSafePadding.top;
    _annotationHandler ??= ReaderAnnotationHandler(
      itemId: widget.itemId,
      chapterId: widget.chapterId,
      dataManager: ref.read(readerDataManagerProvider),
      settings: _settings,
      onAnnotationsChanged: () {
        if (mounted) setState(() {});
      },
      onSelectAnnotation: onAnnotationSelected,
    )..load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 仅以 paused（窗口隐藏/切后台）作为挂机边界：inactive 在桌面端
    // 弹窗、失焦时也会触发，不计入会造成正常阅读被误伤。
    if (state == AppLifecycleState.paused) {
      if (_lifecycleReading) {
        // 切后台前先结算已读时长并上报，避免这段时间只留在内存里。
        _flushReadingHeartbeat();
        _accumulatedActive += DateTime.now().difference(_lastResumedAt);
        _lifecycleReading = false;
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!_lifecycleReading) {
        _lastResumedAt = DateTime.now();
        _lifecycleReading = true;
        // 恢复前台后重新起跳，避免定时器在后台被系统暂停后失去节拍。
        _startReadingHeartbeat();
      }
    }
  }

  /// 本次会话的前台活跃时长（切后台挂机不计入），退出提示与会话上报共用。
  Duration get _activeReadingDuration =>
      _accumulatedActive +
      (_lifecycleReading
          ? DateTime.now().difference(_lastResumedAt)
          : Duration.zero);

  @override
  void dispose() {
    _autoNightTimer?.cancel();
    // 先冲刷最后一片未上报的阅读时长再停心跳，否则不足 15s 的尾段会丢。
    _heartbeatController?.dispose();
    _heartbeatController = null;
    _contentLoader?.cancelAllFullPaginations();
    clearReaderPaginationCaches();
    _annotationHandler?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    // dispose 时用 localStorage 同步备份（不依赖 ref，不读 scroll controller 位置）。
    // _syncProgressSync 不能在此调用 — ref 已卸载，_bookProgress 会崩溃。
    // 判据用"是否仍在主动搬动落点"而不是"是否抑制写入"：监控期长达 5 秒，
    // 用它挡退出兜底会把这次会话的位置整个丢掉，而此刻的读数本身是可信的。
    if (!_restore.isActive) {
      final charOffset = _exitBackupCharOffset();
      if (charOffset != null) {
        final totalChars =
            _contentLoader?.getByChapterId(_currentChapterId)?.totalChars ?? 0;
        // chapterProgress 从 charOffset 推导
        final chapterProgress =
            totalChars > 0 ? (charOffset / totalChars).clamp(0.0, 1.0) : 0.0;
        // 上报口径必须是全书进度：章节内比例会在读到任意章尾时被
        // 误判为整本完成。取会话期间维护的防抖全书进度通知器；未知时
        // 跳过上报（本地记账已含 charOffset，恢复定位不依赖百分比）。
        final bookProgress = _bookProgressNotifier.value;
        // 退出快照、本地备份与服务端补报共用同一记录时刻：三处各自打戳会让
        // 同源的三份数据比出不同新旧——补报若用发送时刻，本地那条反而更早，
        // 围栏认不出它们同源；本地行若用写盘时刻，旧读数会被打成"刚刚"。
        final exitReportedAt = DateTime.now();
        ReaderProgressBackupWeb.save(
          itemId: widget.itemId,
          chapterId: _currentChapterId,
          charOffset: charOffset,
          chapterProgress: chapterProgress,
          manifestVersion: _manifestVersionCache,
          savedAt: exitReportedAt,
        );
        // 退出位置必须成为协调器里的最后一条待写进度：此前 pending 里
        // 还是最后一次滚动读数，dispose 的 flush 会用那份旧值再写一遍
        // 本地行与 localStorage 备份（savedAt 更晚），把刚写下的退出
        // 位置覆盖掉。
        _progressSaveCoordinator.schedule(
          ReaderProgressSnapshot(
            chapterId: _currentChapterId,
            charOffset: charOffset,
            bookProgress: bookProgress,
            chapterProgress: chapterProgress,
            mode: _isPageMode ? 'page' : 'scroll',
            manifestVersion: _manifestVersionCache,
            updatedAt: exitReportedAt,
          ),
        );
        if (bookProgress != null) {
          // 退出时向服务端强制补报最终位置（节流不适用于离场）
          unawaited(
            _progressSync.sync(
              itemId: widget.itemId,
              charOffset: charOffset,
              progressPercent: bookProgress,
              readingMode: _isPageMode ? 'page' : 'scroll',
              chapterId: _currentChapterId,
              manifestVersion: _manifestVersionCache,
              clientUpdatedAt: exitReportedAt,
            ),
          );
        }
      }
    }
    _windowChromeLease?.release();
    if (kIsWeb) BrowserContextMenu.enableContextMenu();
    _volumeKeyEventCancel?.call();
    if (_volumeKeyPagingPushed) {
      _volumeKeyPagingPushed = false;
      unawaited(
        ReaderVolumeKeyService.instance().setVolumeKeyPagingEnabled(
          enabled: false,
        ),
      );
    }
    _ttsController?.dispose();
    _ttsController = null;
    _scrollProgressNotifier.dispose();
    _bookProgressNotifier.dispose();
    _pageCountNotifier.dispose();
    _selectionActiveNotifier.dispose();
    _clearSelectionTrigger.dispose();
    _activeSelectionOwnerNotifier.dispose();
    _bookProgressRecomputeTimer?.cancel();
    _hideTimer?.cancel();
    _persistTimer?.cancel();
    _repaginateTimer?.cancel();
    _returnControlTimer?.cancel();
    _dismissReturnTimer?.cancel();
    _remoteProgressTimer?.cancel();
    _chapterLoadingTimer?.cancel();
    unawaited(_progressSaveCoordinator.dispose());
    _restore.cancel();
    _chapterLoadCoordinator.cancel();
    _pageLocator.cancel();
    _pageTurnController.dispose();
    _scrollController.dispose();
    // 释放 parsed blocks 缓存（离开阅读页后不再需要）
    _contentLoader?.invalidateAll();
    _contentLoader = null;
    super.dispose();
  }

  /// 将音量键拦截开关同步到原生层（仅 Android 实际生效；TTS 朗读发声期间自动释放音量键）。
  @override
  void syncVolumeKeyPaging() {
    final shouldEnable =
        isAndroidPlatform && _settings.volumeKeyPaging && !_ttsPlaybackActive;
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

  // ── Build ──

  @override
  Widget build(BuildContext context) => buildReaderView(context);
}

/// 阅读会话计时状态（从 State 主文件拆出，按职责独立并守住源码行数棘轮）。
mixin _ReaderViewPageSessionClock on ConsumerState<ReaderViewPage> {
  // 进入阅读页即计时：late final 会在首次读取（dispose）时才求值，
  // 导致会话时长恒为 0，统计永不入队。
  final DateTime _sessionStart = DateTime.now();

  // 前台活跃阅读时长：切后台/窗口隐藏的挂机时间不计入阅读统计。
  DateTime _lastResumedAt = DateTime.now();
  Duration _accumulatedActive = Duration.zero;
  bool _lifecycleReading = true;

  /// 15s 阅读心跳控制器（委托 application 层持有定时器与分片状态）。
  ReaderHeartbeatController? _heartbeatController;
}

/// 阅读心跳：委托 [ReaderHeartbeatController] 把前台活跃时长按固定节拍切片上报。
extension _ReaderViewPageHeartbeat on _ReaderViewPageState {
  /// 启动 15s 心跳；重复调用会先取消旧定时器，避免切前后台后叠加多份。
  void _startReadingHeartbeat() {
    _heartbeatController ??= ReaderHeartbeatController(
      itemId: widget.itemId,
      sessionStart: _sessionStart,
      readActiveDuration: () => _activeReadingDuration,
      isReadingActive: () => mounted && _lifecycleReading,
    );
    _heartbeatController!.start();
  }

  /// 结算一次心跳：只上报自上次结算以来新增的前台活跃秒数。
  void _flushReadingHeartbeat() {
    _heartbeatController?.flush();
  }
}

/// 全书进度重算、回声判定与退出时强制上报。
extension _ReaderViewPageProgress on _ReaderViewPageState {
  /// 防抖重算全书进度（O 章节），滚动期间最多每 200ms 一次。
  void _scheduleBookProgressRecompute() {
    if (_bookProgressRecomputeTimer != null) {
      return;
    }
    final input = _scrollProgressNotifier.value;
    if ((input - _lastBookProgressInput).abs() < 0.0005) {
      return;
    }
    _bookProgressRecomputeTimer = Timer(const Duration(milliseconds: 200), () {
      _bookProgressRecomputeTimer = null;
      if (!mounted) {
        return;
      }
      // 切章/加载期间 tracker 仍是旧章偏移，此时重算会得到错误中间值；
      // 挂起重算，待加载完成后由 refreshBookProgressNow 一次到位。
      if (_isSwitchingChapter || _isLoadingChapter) {
        return;
      }
      _lastBookProgressInput = _scrollProgressNotifier.value;
      _bookProgressNotifier.value = _bookProgress;
    });
  }

  /// 判断服务端回灌的进度快照是否为本机刚保存的自身回声。
  ///
  /// 本机保存→服务端落库→详情 provider 刷新会产生一条与本地快照内容相同、
  /// 时间戳略新的记录；不跳过就会把刚保存的位置重新施加回 UI，表现为每次
  /// 滚动/点击后内容回跳"刷新"。
  ///
  /// 判据只看内容与章节归属，不比时间：连续滚动时上一条上报的刷新回包可能
  /// 晚于新快照数秒，而跨端时钟偏差会让"服务端时间不早于本机保存 + 30 秒"
  /// 恒为假——两种情况下本机回声都会被当成远端新进度重放。
  bool _isOwnProgressEcho(ReaderProgressSnapshot snapshot) {
    if (_recentOwnSaves.isEmpty) {
      return false;
    }
    return _recentOwnSaves.any(
      (own) =>
          own.chapterId == snapshot.chapterId &&
          (own.charOffset - snapshot.charOffset).abs() <=
              progressEchoCharTolerance &&
          ((own.bookProgress ?? 0) - (snapshot.bookProgress ?? 0)).abs() <=
              0.002,
    );
  }

  /// 退出阅读器时把当前记账强制上报服务端。
  ///
  /// 书级续读指针以服务端为准，常规上报按节流窗口执行：跳章后未再
  /// 产生滚动/翻页就退出时，指针仍停在跳章前的章节，下次打开会回退
  /// 到旧章。退出是强一致节点，必须在页面仍在树内（ref 可用）时发出
  /// 强制上报，并交给调用方在上报结束后再失效详情页。
  Future<void> _syncProgressOnExit() {
    final snapshot = buildProgressSnapshot();
    if (snapshot == null) {
      return Future<void>.value();
    }
    final bookProgress = snapshot.bookProgress;
    if (bookProgress == null) {
      // 全书口径未知：上报会写入误导性百分比，本地记账已经落盘。
      return Future<void>.value();
    }
    noteOwnProgressSave(snapshot);
    return _progressSync.sync(
      itemId: widget.itemId,
      charOffset: snapshot.charOffset,
      progressPercent: bookProgress,
      readingMode: snapshot.mode,
      chapterId: snapshot.chapterId,
      manifestVersion: snapshot.manifestVersion,
      clientUpdatedAt: snapshot.updatedAt,
    );
  }

  /// 当前章节标题，用于加载遮罩显示。
  String get _currentChapterTitle {
    // 优先从已加载的章节内容获取
    if (_cachedContent?.title.isNotEmpty == true) return _cachedContent!.title;
    // 从 contentLoader 获取
    final data = _contentLoader?.getByChapterId(_currentChapterId);
    if (data != null) return data.content.title;
    // 从章节列表获取
    final chapters = _contentLoader?.allChapters ?? [];
    final idx = chapters.indexWhere((c) => c.id == _currentChapterId);
    if (idx >= 0 && chapters[idx].title.isNotEmpty) return chapters[idx].title;
    return '';
  }

  /// 全书进度百分比（0.0-1.0）；null 表示从未算出过（清单尚未就绪）。
  double? get _bookProgress {
    final parsedBook = ref.read(parsedBookProvider(widget.itemId)).value;
    final chapterData = _contentLoader?.getByChapterId(_currentChapterId);
    final currentChapterIdx =
        _contentLoader?.allChapters.indexWhere(
          (c) => c.id == _currentChapterId,
        ) ??
        0;
    return resolveBookProgress(
      manifestCharCounts:
          parsedBook?.chapters.map((chapter) => chapter.charCount).toList(),
      currentChapterIndex: currentChapterIdx,
      paintedChapterChars: chapterData?.totalChars ?? 0,
      chapterOffsetChars: _positionTracker.charOffset,
      lastKnown: _bookProgressNotifier.value,
      // 封面章与全屏插图章没有绘出字符，本章内容加载完成后要按章首基准读数，
      // 而不是回退到上一章的全书比例。
      chapterLoaded: chapterData != null,
    );
  }

  /// dispose 兜底备份用的本章字符偏移；无法可信地确定时返回 null。
  ///
  /// 滚动模式用视口缓存换算（元素已 defunct，viewportAnchorY/computePageWidth
  /// 内的 MediaQuery 查找会断言，只能用 didChangeDependencies 捕获的视口）。
  /// 翻页模式按当前页起始字符偏移记入 positionTracker，因此直接取 tracker，
  /// 不能以 `hasClients` 作门——旧实现整块挂在 hasClients 下，页模式下这条
  /// 兜底从未执行过；模式切换后残留的 scroll client 也会拿旧章偏移解释新页。
  int? _exitBackupCharOffset() {
    if (_isPageMode || !_scrollController.hasClients) {
      if (positionTracker.chapterId != _currentChapterId) {
        return null;
      }
      return positionTracker.charOffset;
    }
    final max = _scrollController.position.maxScrollExtent;
    if (max <= 0) {
      return null;
    }
    final size = _lastViewportSize ?? _pageViewportSize;
    if (size == null || size.width <= 0) {
      return null;
    }
    final chromeLayout = ReaderChromeLayout.resolve(
      immersiveMode: _settings.immersiveMode,
      isPageMode: _isPageMode,
    );
    final topInset = _settings.immersiveMode ? 0.0 : _lastViewPaddingTop;
    final anchorY =
        (size.height - topInset - chromeLayout.viewportVerticalReserve) * 0.25;
    final controlLayout = ReaderControlLayout.resolve(
      viewport: size,
      fontSize: _settings.fontSize,
      textScale: _lastTextScale,
    );
    return _contentLoader?.contentYToCharOffset(
      _currentChapterId,
      _scrollController.offset + anchorY,
      pageWidth: controlLayout.textColumnWidth,
      settings: _settings,
      textScale: _lastTextScale,
    );
  }
}

/// 全书进度读数：口径暂时无法确定时沿用最近一次已知值。
///
/// 与「未知不上报」是两件事：切章或尚未精测出本章字符数时，读数仍可用，
/// 常驻进度胶囊就不必掉回 0%；而真的从未算出过时返回 null，调用方跳过上报，
/// 绝不回退成章内比例。
double? resolveBookProgress({
  required List<int>? manifestCharCounts,
  required int currentChapterIndex,
  required int paintedChapterChars,
  required int chapterOffsetChars,
  required double? lastKnown,
  bool chapterLoaded = true,
}) {
  if (manifestCharCounts == null || manifestCharCounts.isEmpty) {
    return lastKnown;
  }
  return computeBookProgress(
        manifestCharCounts: manifestCharCounts,
        currentChapterIndex: currentChapterIndex,
        paintedChapterChars: paintedChapterChars,
        chapterOffsetChars: chapterOffsetChars,
        chapterLoaded: chapterLoaded,
      ) ??
      lastKnown;
}

/// 全书进度：分母恒为清单字符数，当前章按「章内比例 × 清单权重」计入。
///
/// 旧的写法把当前章的 painted 字符数写回权重数组，等于每打开一章就改掉分母：
/// EPUB 的清单 `charCount` 由服务端按 DOM 文本节点统计，与客户端折叠空白后的
/// painted 值本就不同口径，于是读数会随「翻开某章」而不是「读到某处」变化。
/// 章内比例本来就是 painted 空间内的相对量，乘回清单权重即可与分母同口径。
///
/// 本章已加载但没有绘出字符（封面章、全屏插图章）时按章首基准
/// `previousChars / totalChars` 读数：这类章的"读到哪儿"就是章首，沿用
/// 上一章读数会把新章节 ID 配上旧章节的全书比例上报给服务端。
///
/// 返回 null 表示口径无法确定（清单缺失、当前章不在清单、本章尚未加载）。
/// 调用方必须跳过上报而不是回退成章内比例：章节比例作为全书比例上传会在
/// 读到任意长章章尾时被记成接近读完。
double? computeBookProgress({
  required List<int> manifestCharCounts,
  required int currentChapterIndex,
  required int paintedChapterChars,
  required int chapterOffsetChars,
  bool chapterLoaded = true,
}) {
  if (currentChapterIndex < 0 || (!chapterLoaded && paintedChapterChars <= 0)) {
    return null;
  }
  final totalChars = manifestCharCounts.fold<int>(
    0,
    (sum, count) => sum + count,
  );
  if (manifestCharCounts.isEmpty || totalChars <= 0) {
    return null;
  }
  final index = currentChapterIndex.clamp(0, manifestCharCounts.length - 1);
  final chapterRatio =
      paintedChapterChars <= 0
          ? 0.0
          : (chapterOffsetChars / paintedChapterChars).clamp(0.0, 1.0);
  var previousChars = 0;
  for (var i = 0; i < index; i++) {
    previousChars += manifestCharCounts[i];
  }
  final weighted = previousChars + manifestCharCounts[index] * chapterRatio;
  return (weighted / totalChars).clamp(0.0, 1.0);
}

/// 全书比例 → 目标章与章内比例：[computeBookProgress] 的逆运算。
///
/// 拖拽底栏进度条时只有清单字符数可用，而落位偏移归客户端块字符域管：两个口径
/// 不可互换，把清单余量直接当偏移传过去，长章节会落到别处。这里只算到"第几章的
/// 百分之几"，偏移交给持有当章 painted 字符数的一侧换算。
({int chapterIndex, double chapterRatio}) seekTargetFromBookProgress({
  required List<int> manifestCharCounts,
  required double progress,
}) {
  if (manifestCharCounts.isEmpty) {
    return (chapterIndex: 0, chapterRatio: 0.0);
  }
  final counts = manifestCharCounts
      .map((count) => math.max(1, count))
      .toList(growable: false);
  final total = counts.fold<int>(0, (sum, count) => sum + count);
  var remainder = progress.clamp(0.0, 1.0) * total;
  var chapterIndex = 0;
  while (chapterIndex < counts.length - 1 &&
      remainder >= counts[chapterIndex]) {
    remainder -= counts[chapterIndex];
    chapterIndex++;
  }
  return (
    chapterIndex: chapterIndex,
    chapterRatio: (remainder / counts[chapterIndex]).clamp(0.0, 1.0),
  );
}

/// 章节映射缓存、状态更新辅助、音量键翻页与构建工作调度。
extension _ReaderViewPageBuildWork on _ReaderViewPageState {
  /// 按(parsedBook 身份)缓存章节映射，避免每次 build O(章节) 重分配。
  List<ReaderChapter> _cachedChaptersFor(ParsedBook? parsedBook) {
    if (parsedBook == null) {
      return const <ReaderChapter>[];
    }
    if (!identical(_chaptersCacheSource, parsedBook)) {
      _chaptersCacheSource = parsedBook;
      _chaptersCache =
          parsedBook.chapters
              .asMap()
              .entries
              .map((entry) => ReaderChapter.fromParsed(entry.key, entry.value))
              .toList();
    }
    return _chaptersCache;
  }

  /// 音量键事件映射为阅读命令：下键向后翻，上键向前翻。
  void _handleVolumeKeyEvent(ReaderVolumeKeyDirection direction) {
    if (!mounted) {
      return;
    }
    final forward = direction == ReaderVolumeKeyDirection.down;
    if (_isPageMode) {
      final command =
          forward ? ReaderCommand.nextPage : ReaderCommand.previousPage;
      if (_requiresReaderCommandGate(command) && !_readerCommandGate.accept()) {
        return;
      }
      if (forward) {
        _pageTurnController.next();
      } else {
        _pageTurnController.previous();
      }
      return;
    }
    unawaited(_scrollReaderViewport(forward ? 0.88 : -0.88));
  }

  void _scheduleReaderBuildWork({
    required ParsedBook? latestParsedBook,
    required ReaderChapterContent? loadedContent,
    required List<ReaderChapter> chapters,
    required bool providerHasError,
  }) {
    if (latestParsedBook != null) {
      _pendingParsedBook = latestParsedBook;
    }
    _pendingReaderContent = loadedContent;
    _pendingReaderChapters = List<ReaderChapter>.of(chapters);
    _pendingReaderProviderError = providerHasError;
    if (_readerBuildWorkScheduled) {
      return;
    }
    _readerBuildWorkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readerBuildWorkScheduled = false;
      if (!mounted) {
        return;
      }

      final parsedBook = _pendingParsedBook;
      final content = _pendingReaderContent;
      final chapters = _pendingReaderChapters ?? const <ReaderChapter>[];
      final providerHasError = _pendingReaderProviderError;
      _pendingParsedBook = null;
      _pendingReaderContent = null;
      _pendingReaderChapters = null;
      _pendingReaderProviderError = false;

      if (parsedBook != null) {
        _parsedBookSnapshot = parsedBook;
        unawaited(loadChapterContentIfNeeded(parsedBook));
      }

      var stateChanged = false;
      if (_isSwitchingChapter && providerHasError && parsedBook == null) {
        _isSwitchingChapter = false;
        _showChapterLoadingOverlay = false;
        stateChanged = true;
      }

      if (content != null) {
        if (_contentLoader == null) {
          initContentLoader(chapters);
          stateChanged = true;
        }
        final chapterData = _contentLoader?.get(_currentChapterId, _settings);
        if (!_isLoadingChapter &&
            (_isSwitchingChapter || chapterData == null)) {
          unawaited(loadCurrentChapter(content));
        }
      }

      if (stateChanged && mounted) {
        _updateState(() {});
      }
    });
  }
}

/// 章节加载失败提示：能确定可执行动作时不用通用文案。
///
/// 未标注原因的失败（例如本地整本超过解析上限）走通用文案，
/// 不猜测成"需要联网"。
String chapterLoadErrorMessage(
  AppLocalizations l10n,
  ReaderChapterFailure? reason,
) {
  return switch (reason) {
    ReaderChapterFailure.needsNetwork => l10n.readerChapterNeedsNetwork,
    ReaderChapterFailure.needsReparse => l10n.readerChapterNeedsReparse,
    ReaderChapterFailure.unsupportedEncoding =>
      l10n.readerChapterUnsupportedEncoding,
    null => l10n.readerChapterLoadFailed,
  };
}

/// [_ReaderViewPageState] 的根构建树：路由退出、详情/章节错误与骨架态。
extension _ReaderViewPageRootBuild on _ReaderViewPageState {
  /// 退出阅读页的唯一入口：顶栏返回、Esc 与系统返回都必须走这里。
  ///
  /// 只调 `safePop()` 的那两条路径会让 `PopScope` 收到 `didPop == true` 后直接 return，
  /// 本次上报与详情页缓存失效一起被跳过——读者退出后进度条还停在进书前的位置，
  /// 刚改过的批注与书签也要等下一次进详情页才出现。
  void handleReaderExit() {
    if (exitRequested) {
      return;
    }
    if (isDesktopPlatform &&
        ref.read(windowChromeControllerProvider).isFullscreen) {
      unawaited(
        ref.read(windowChromeControllerProvider.notifier).toggleFullscreen(),
      );
    } else if (isWebPlatform && fs.isFullscreen) {
      fs.toggleFullscreen();
    }
    clearReaderSelection();
    syncProgressSync();
    // 详情页必须等本次上报落库之后再失效：同一帧立即失效会让详情页重拉到
    // 还没更新的进度，续读指针显示回跳。导航不等上报结果。
    // 失效走容器而不是 ref——本页即将退出，Element 卸载后 ref 不再可用。
    final container = ProviderScope.containerOf(context, listen: false);
    unawaited(
      _syncProgressOnExit().whenComplete(() {
        container.invalidate(readerItemDetailProvider(widget.itemId));
        container.invalidate(readerItemAnnotationsProvider(widget.itemId));
        container.invalidate(readerItemBookmarksProvider(widget.itemId));
      }),
    );
    // 口径与 ReaderSessionRecorder 一致：只算前台活跃分钟，不足 1 分钟按 1 分钟提示。
    final displayMins = math.max(
      1,
      (_activeReadingDuration.inSeconds / 60).round(),
    );
    // 停留时长不是过渡动画，放变量里避免被“动画时长必须过 MotionToken”的行匹配误报。
    const sessionToastDuration = Duration(seconds: 2);
    // 桌面端经 showOmniFeedback 自动桥接新版底部磨砂 DesktopToast，
    // 彻底消除残留的 Material SnackBar。
    showOmniFeedback(
      context,
      AppLocalizations.of(context).readerSessionSaved(displayMins),
      severity: OmniFeedbackSeverity.info,
      duration: sessionToastDuration,
    );
    safePop();
  }

  Widget buildReaderView(BuildContext context) {
    final detailAsync = ref.watch(readerItemDetailProvider(widget.itemId));
    final bookAsync = ref.watch(parsedBookProvider(widget.itemId));
    if (detailAsync.asData?.value.item.isComic == false) {
      ref.watch(cachedBookHandleProvider(widget.itemId));
      ref.watch(epubParserServiceProvider(widget.itemId));
      // TXT 兜底链的整本解码缓存必须随阅读页保活：该服务只被 ref.read 取用，
      // 没有监听就会在每次读取后被回收，导致离线切章反复解码整本书。
      ref.watch(txtParserServiceProvider);
    }

    // 从已解析的书籍中按需加载当前章节内容
    final latestParsedBook = bookAsync.asData?.value;
    final parsedBook = latestParsedBook ?? _parsedBookSnapshot;
    final loadedContent = _cachedContent;
    // 章节列表按 parsedBook 身份缓存，避免每次 build O(章节) 重分配。
    final chapters = _cachedChaptersFor(parsedBook);
    _scheduleReaderBuildWork(
      latestParsedBook: latestParsedBook,
      loadedContent: loadedContent,
      chapters: chapters,
      providerHasError: bookAsync.hasError && parsedBook == null,
    );

    final canvasColor = _settings.readerCanvasColorFor(
      MediaQuery.sizeOf(context),
    );
    final lightCanvas = canvasColor.computeLuminance() > 0.5;
    final overlayStyle =
        lightCanvas ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          handleReaderExit();
        },
        child: Scaffold(
          backgroundColor: canvasColor,
          body: detailAsync.when(
            data: (detail) {
              if (bookAsync.hasError && parsedBook == null) {
                return AppErrorView(
                  message: AppLocalizations.of(context).readerChapterLoadFailed,
                  onBack: handleReaderExit,
                  onRetry: () {
                    ref.invalidate(parsedBookProvider(widget.itemId));
                  },
                );
              }
              final content = loadedContent ?? _cachedContent;

              // 章节正文取到后，排版/分页仍可能失败。这个状态必须优先于正文
              // 构建，否则用户会得到一整页不可交互的纸面而没有恢复路径。
              if (_chapterLoadCoordinator.hasFailed(_currentChapterId)) {
                return AppErrorView(
                  message: chapterLoadErrorMessage(
                    AppLocalizations.of(context),
                    _chapterLoadCoordinator.failureReason,
                  ),
                  onBack: handleReaderExit,
                  onRetry: () {
                    _chapterLoadCoordinator.clearFailure(_currentChapterId);
                    if (content != null && _contentLoader != null) {
                      _updateState(() {});
                      unawaited(loadCurrentChapter(content));
                      return;
                    }
                    _updateState(() {});
                    if (parsedBook != null) {
                      unawaited(loadChapterContentIfNeeded(parsedBook));
                    }
                  },
                );
              }

              if (kDebugMode) {
                readerDebugLog(
                  'ReaderView build: content=${content != null}, _contentLoader=${_contentLoader != null}, _isLoadingChapter=$_isLoadingChapter, chapters=${chapters.length}',
                );
              }
              Widget wrapWithTtsOverlay(Widget stage) {
                if (!_showTts) {
                  return stage;
                }
                _scheduleTtsChapterSync(detail, content);
                final providerSpeed =
                    ref.watch(readerTtsSpeedControllerProvider).value;
                if (providerSpeed != null &&
                    _ttsController != null &&
                    (_ttsController!.displaySpeed - providerSpeed).abs() >
                        0.001) {
                  // 禁止在 build 期间同步触发 ChangeNotifier.notifyListeners()，推迟到帧末同步外部语速。
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    _ttsController?.syncExternalSpeed(providerSpeed);
                  });
                }
                return Stack(
                  children: [
                    Positioned.fill(child: stage),
                    ..._buildTtsOverlays(detail, content),
                  ],
                );
              }

              if (content == null || _contentLoader == null) {
                if (parsedBook != null &&
                    _chapterLoadCoordinator.hasFailed(_currentChapterId)) {
                  return wrapWithTtsOverlay(
                    AppErrorView(
                      message: chapterLoadErrorMessage(
                        AppLocalizations.of(context),
                        _chapterLoadCoordinator.failureReason,
                      ),
                      onBack: handleReaderExit,
                      onRetry: () {
                        _chapterLoadCoordinator.clearFailure(_currentChapterId);
                        _updateState(() {});
                        unawaited(loadChapterContentIfNeeded(parsedBook));
                      },
                    ),
                  );
                }
                if (kDebugMode) {
                  readerDebugLog(
                    'ReaderView: showing skeleton (content=${content != null}, loader=${_contentLoader != null})',
                  );
                }
                if (_isSwitchingChapter && !_showChapterLoadingOverlay) {
                  return wrapWithTtsOverlay(ColoredBox(color: canvasColor));
                }
                return wrapWithTtsOverlay(_buildReaderSkeleton());
              }

              // Provider 数据更新检测：仅在章节加载完成后检查
              if (!_isLoadingChapter &&
                  _contentLoader!.get(_currentChapterId, _settings) != null) {
                final latestSnapshot = ReaderProgressSnapshot.fromServer(
                  detailAsync.asData?.value.progress,
                );
                final latestTime = latestSnapshot.updatedAt;
                final shouldApply =
                    latestSnapshot.chapterId == _currentChapterId &&
                    latestTime != null &&
                    (_lastAppliedProgressAt == null ||
                        latestTime.isAfter(_lastAppliedProgressAt!)) &&
                    !_isOwnProgressEcho(latestSnapshot);
                if (shouldApply) {
                  scheduleProgressSnapshotApply(latestSnapshot);
                }
              }

              return wrapWithTtsOverlay(_buildReader(detail, content));
            },
            error:
                (e, _) => AppErrorView(
                  message:
                      describeUserFacingError(
                        e,
                        l10n: AppLocalizations.of(context),
                      ).displayMessage,
                  onBack: handleReaderExit,
                  onRetry:
                      () => ref.invalidate(
                        readerItemDetailProvider(widget.itemId),
                      ),
                ),
            loading: _buildReaderSkeleton,
          ),
        ),
      ),
    );
  }
}

/// 阅读页路由 Shell（状态类在 reader_view_page.dart 主体）。
class ReaderViewPage extends ConsumerStatefulWidget {
  const ReaderViewPage({
    required this.itemId,
    required this.chapterId,
    this.entry,
    this.initialCharOffset,
    super.key,
  });

  final String itemId;
  final String chapterId;

  /// 路由进入语义（`chapter`=目录显式选章进章首，`offset`=按
  /// [initialCharOffset] 精确定位，其余=续读恢复）。
  final String? entry;

  /// `entry=offset` 时的章内字符偏移（书签等精确定位入口）。
  final int? initialCharOffset;

  @override
  ConsumerState<ReaderViewPage> createState() => _ReaderViewPageState();
}
