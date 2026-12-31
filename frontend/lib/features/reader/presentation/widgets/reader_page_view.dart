import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show ValueListenable;

import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        HorizontalDragGestureRecognizer,
        PointerScrollEvent,
        PointerSignalEvent,
        VelocityTracker,
        kPrimaryButton;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_interaction_gate.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

part 'reader_page_view_slide.dart';
part 'reader_page_view_custom.dart';
part 'reader_page_view_render.dart';
part 'reader_page_spread.dart';
part 'reader_page_curl.dart';

/// 离屏抓图页首帧绘制就绪通知：漫画等异步解码页面首帧落盘后派发，
/// 供 `ReaderPageView` 背面离屏抓图立即放行，避免截到空白或加载占位。
class ReaderSnapshotFrameReadyNotification extends Notification {
  const ReaderSnapshotFrameReadyNotification();
}

/// 翻页动画模式。
enum PageTurnMode {
  /// 水平滑动：使用原生 PageView。
  slide,

  /// 覆盖：目标页从右侧滑入覆盖当前页。
  cover,

  /// 淡入淡出：交叉渐变。
  fade,
}

/// 翻页状态模型。
class PagedState {
  PagedState({
    required this.chapterId,
    this.pageIndex = 0,
    this.pageCount = 0,
    this.hasMore = true,
    this.isPaginating = false,
    this.charOffset = 0,
    this.hasPreviousChapter = false,
    this.hasNextChapter = false,
  });

  final String chapterId;
  final int pageIndex;
  final int pageCount;
  final bool hasMore;
  final bool isPaginating;
  final int charOffset;
  final bool hasPreviousChapter;
  final bool hasNextChapter;

  bool get isFirstPage => pageIndex == 0;
  bool get isLastPage => !hasMore && pageIndex >= pageCount - 1;
}

/// 翻页回调接口。
abstract class PageTurnCallbacks {
  void onPageChanged(int pageIndex);
  void onPreviousChapter();
  void onNextChapter();
  void onToggleControls();
}

/// 页面外部控制栏和快捷键使用的翻页控制器。
///
/// 纯 UI 翻页命令总线（next/previous），按 AGENTS 允许 ChangeNotifier；
/// 阅读位置与进度同步由 application/ReaderProgress 管理。
class ReaderPageTurnController extends ChangeNotifier {
  int _sequence = 0;
  int _direction = 0;

  int get sequence => _sequence;
  int get direction => _direction;

  void next() => _dispatch(1);

  void previous() => _dispatch(-1);

  void _dispatch(int direction) {
    _direction = direction;
    _sequence++;
    notifyListeners();
  }
}

/// 手势驱动的翻页主控 Widget。
///
/// slide 模式使用原生 [PageView.builder] + 透明交互层。
/// cover/fade 使用自定义动画 + 手势。
class ReaderPageView extends StatefulWidget {
  const ReaderPageView({
    required this.state,
    required this.pageBuilder,
    required this.callbacks,
    required this.surfaceColor,
    this.selectionActive = false,
    this.selectionActiveListenable,
    this.onClearSelection,
    this.controller,
    this.turnMode = PageTurnMode.slide,
    this.pageCountNotifier,
    this.spread = false,
    this.paperEdgeColor,
    this.deskColor,
    this.seamlessSpine = false,
    this.bookmarkOnLeft = false,
    this.fullSurfaceDrag = false,
    this.snapshotPageBuilder,
    this.crossChapterSnapshotBuilder,
    this.prepareSnapshotPage,
    this.showPaperGrain = true,
    this.contentRevision,
    this.bookmarked = false,
    this.reverse = false,
    this.dragEnabled = true,
    this.allowMouseDrag = false,
    this.handlePointerSignal = true,
    super.key,
  });

  final PagedState state;

  /// 构建指定页码的 Widget。返回 null 表示页面不存在（章节结束）。
  final Widget? Function(int pageIndex) pageBuilder;

  /// 离屏抓图专用的轻量纯展示页构造器（无 SelectionArea / FocusNode）；缺省回退 pageBuilder。
  final Widget? Function(int pageIndex)? snapshotPageBuilder;

  /// 跨章卷页时的邻章快照页构造器（+1 下一章首页，-1 上一章末页）。
  final Widget? Function(int chapterDelta)? crossChapterSnapshotBuilder;

  /// 离屏抓图前等待目标页异步资源（如漫画图片字节与解码）就绪。
  /// 返回 false 时放弃本轮抓图，彻底杜绝截到 Loading 菊花。
  final Future<bool> Function(int pageIndex)? prepareSnapshotPage;

  /// 是否在跨页书面上叠加纸纹噪点；漫画深色页可置为 false 避免画面发灰。
  final bool showPaperGrain;

  /// 纸叠边缘色（样例 `--paper-edge`）；缺省由 surfaceColor 压暗派生。
  final Color? paperEdgeColor;

  /// 书桌底色；透传给 `ReaderPageSpread` 动态派生硬壳封底色。
  final Color? deskColor;

  /// 无缝跨页模式：书脊内侧圆角归零且仅描外侧三边纸缘，适配漫画 0px 无缝拼合。
  final bool seamlessSpine;

  /// 书签缎带挂在左叶外缘（RTL 日漫模式使用）。
  final bool bookmarkOnLeft;

  /// 是否解除桌面 22% 边缘拖拽限制，允许在页面中段直接拖拽掀页（漫画模式使用）。
  final bool fullSurfaceDrag;

  final Object? contentRevision;
  final bool bookmarked;
  final PageTurnCallbacks callbacks;
  final Color surfaceColor;
  final bool selectionActive;
  final ValueListenable<bool>? selectionActiveListenable;
  final VoidCallback? onClearSelection;
  final ReaderPageTurnController? controller;
  final PageTurnMode turnMode;

  /// 预取就绪页数通知器：变化只同步本 State 的 [_ReaderPageViewState._localPageCount]，
  /// 不触发父级整页重建。
  final ValueNotifier<int>? pageCountNotifier;

  /// 双页跨页（样例 `.bookview .spread`）：左右并排两页、中缝 70px。
  /// 只改呈现与翻页步进，页码范围、页数与进度口径都不变。
  final bool spread;

  /// RTL 翻页方向（日漫从右向左读）：翻转左右点击热区、拖拽方向与 3D 翻页映射。
  final bool reverse;

  /// 是否允许手势拖拽翻页；漫画放大态（scale > 1.02）置为 false 防止与平移冲突。
  final bool dragEnabled;

  /// Slide 模式下是否允许鼠标拖拽翻页（默认关闭，把正文区鼠标拖动留给选字；漫画可开启）。
  final bool allowMouseDrag;

  /// 是否由组件自身处理桌面滚轮翻页信号；外层已统一接管滚轮时置为 false 避免双节流器冲突。
  final bool handlePointerSignal;

  @override
  State<ReaderPageView> createState() => _ReaderPageViewState();
}

class _ReaderPageViewState extends State<ReaderPageView>
    with TickerProviderStateMixin {
  /// 扩展方法使用的状态更新入口：mounted 检查后调用 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }

  /// 实时选区态：优先读局部 ValueListenable，避免选字首帧触发整页重建导致闪烁。
  bool get _isSelectionActive =>
      widget.selectionActiveListenable?.value ?? widget.selectionActive;

  /// 将视觉卷页方向映射为逻辑前进（true）或后退（false），兼容 RTL。
  bool _isLogicalForward(CurlDirection dir) =>
      widget.reverse ? dir == CurlDirection.prev : dir == CurlDirection.next;

  /// 将逻辑翻页方向映射为视觉卷页方向（next=右向左卷，prev=左向右卷）。
  CurlDirection _curlDirectionFor(bool logicalForward) =>
      widget.reverse
          ? (logicalForward ? CurlDirection.prev : CurlDirection.next)
          : (logicalForward ? CurlDirection.next : CurlDirection.prev);

  // ── PageView (slide 模式) ──
  PageController? _pageController;

  // ── 自定义动画 (cover/fade 模式) ──
  AnimationController? _animController;
  final ValueNotifier<double> _flipProgressNotifier = ValueNotifier<double>(0);
  double get _flipProgress => _flipProgressNotifier.value;
  set _flipProgress(double v) => _flipProgressNotifier.value = v;
  bool _isForward = true;
  bool _isAnimating = false;
  bool _isDragging = false;
  bool _slideScrolling = false;
  bool _transitionInFlight = false;
  bool _boundaryRequestInFlight = false;
  double _totalDeltaX = 0;
  double _dragStartX = 0;
  int _animGeneration = 0;
  CurlDirection? _dragLockedDir;
  Size? _lastCurlLayoutSize;
  int _pendingSlideBoundaryDirection = 0;

  // ── 页面缓存 ──
  Widget? _currentPageWidget;
  Widget? _targetPageWidget;

  // ── 双向卷页状态与双槽快照缓存（同时预热 next 与 prev）──
  final ValueNotifier<CurlFrame> _curlFrameNotifier = ValueNotifier<CurlFrame>(
    CurlFrame.idle,
  );
  CurlGrabConfig _activeCurlConfig = CurlGrabConfig.defaultNext;
  final Map<
    CurlDirection,
    ({ui.Image front, ui.Image back, String chapterId, int pageIndex})
  >
  _curlPairs = {};
  final Set<CurlDirection> _capturingDirs = {};
  bool _awaitingCurlStart = false;
  bool _slideStageHovered = false;
  int _curlToken = 0;
  Timer? _curlWarmupTimer;
  Completer<void>? _backCaptureLock;
  Completer<void>? _backFrameReadyCompleter;
  Timer? _commitResetFallbackTimer;
  Widget? _pendingBackCaptureWidget;
  _SpreadSide _pendingBackCaptureSide = _SpreadSide.left;
  final GlobalKey _liveLeftKey = GlobalKey();
  final GlobalKey _liveRightKey = GlobalKey();
  final GlobalKey _liveSingleKey = GlobalKey();
  final GlobalKey _singleBackCaptureKey = GlobalKey();

  // ── 本地页数跟踪（slide 模式探测扩展） ──
  int _localPageCount = 0;
  bool _probingNext = false;

  /// 页内子交互指针认领表：批注/旁批/链接/图片在 PointerDown 认领点击指针，
  /// 防止点击穿透到顶层 Listener 触发误翻页或控制栏切换。
  final ReaderPointerClaimRegistry _pointerClaims =
      ReaderPointerClaimRegistry();

  // ── 交互层：点击 vs 拖动 vs 长按选字判断 ──
  Offset? _pointerDownPosition;
  DateTime? _pointerDownAt;
  bool _pointerMoved = false;
  bool _primaryPointerDown = false;
  bool _selectionWasActiveOnPointerDown = false;
  PointerDeviceKind? _pointerKind;

  /// 甩动识别：Listener 不经过手势竞技场，速度必须自行采样，
  /// 否则松手时只能拿到硬编码零速度，快速轻扫无法翻页。
  VelocityTracker? _velocityTracker;
  static const _tapMoveThreshold = 10.0;

  /// 超过该按住时长一律视为长按选字/批注手势，抬手绝不触发左右点击翻页或清选区。
  static const _tapMaxDuration = Duration(milliseconds: 350);

  // ── 热区比例 ──
  static const _leftZoneRatio = 0.30;
  static const _rightZoneRatio = 0.30;

  // ── 配置 ──
  static const _commitThreshold = 0.35;

  /// 样例 `.bookview .sw-track`：`transform .36s cubic-bezier(.22,.8,.24,1)`。
  static const _slideTurnDuration = DesktopMotion.readerSlide;
  static const _turnCurve = DesktopMotion.ease;

  /// 样例 leaf：`820ms cubic-bezier(.5,.05,.3,1)`（`DesktopMotion.pageFlip`）。
  static int get _flipDurationMs => DesktopMotion.pageFlip.inMilliseconds;

  static const Duration _wheelThrottle = Duration(milliseconds: 320);

  // ── 待执行翻页意图（方案 §7-8）──
  // 控制器未挂载时保留意图并按帧重试，最多 4 帧；挂载后按最新
  // widget.state 重新解析目标，不缓存历史 index，超限显式放弃并留痕。
  int? _pendingTurnDirection;
  bool _pendingTurnAttachRetry = false;
  int _pendingTurnFrames = 0;
  static const int _maxPendingTurnFrames = 4;

  Timer? _boundaryResetTimer;

  /// 滚轮翻页节流：520ms 内只认一次，避免触控板惯性连翻。
  DateTime? _lastWheelAt;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onExternalPageCommand);
    widget.pageCountNotifier?.addListener(_onPageCountChanged);
    _initForMode();
    if (widget.turnMode == PageTurnMode.cover && widget.showPaperGrain) {
      unawaited(PaperGrainCache.ensureLoaded());
    }
    _scheduleIdleNextCurlWarmup();
  }

  /// 预取就绪页数直连：仅更新本地计数（事件时读点），不重建页面。
  void _onPageCountChanged() {
    final value = widget.pageCountNotifier?.value ?? _localPageCount;
    if (!mounted || value == _localPageCount) {
      return;
    }
    setState(() {
      _localPageCount = value;
    });
    _reconcilePagePositionIfIdle();
  }

  @override
  void didUpdateWidget(ReaderPageView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onExternalPageCommand);
      widget.controller?.addListener(_onExternalPageCommand);
    }
    if (oldWidget.pageCountNotifier != widget.pageCountNotifier) {
      oldWidget.pageCountNotifier?.removeListener(_onPageCountChanged);
      widget.pageCountNotifier?.addListener(_onPageCountChanged);
      if (widget.pageCountNotifier != null) {
        _localPageCount = widget.pageCountNotifier!.value;
      }
    }
    if (widget.pageCountNotifier == null &&
        oldWidget.state.pageCount != widget.state.pageCount) {
      _localPageCount = widget.state.pageCount;
    }

    if (oldWidget.dragEnabled && !widget.dragEnabled && _isDragging) {
      _isDragging = false;
      _cancelFlip();
    }

    if (oldWidget.turnMode != widget.turnMode ||
        oldWidget.spread != widget.spread) {
      _curlFrameNotifier.value = CurlFrame.idle;
      _clearCurlImages();
      _disposeControllers();
      _initForMode();
      if (widget.turnMode == PageTurnMode.cover && widget.showPaperGrain) {
        unawaited(PaperGrainCache.ensureLoaded());
      }
      _scheduleIdleNextCurlWarmup();
    }

    // 跨章页流软切换：chapterId 变化不重挂载控制器，保持翻页手势连续。
    // 仅 turnMode 变化才重建。
    final pageOrThemeChanged =
        oldWidget.state.chapterId != widget.state.chapterId ||
        oldWidget.state.pageIndex != widget.state.pageIndex ||
        oldWidget.surfaceColor != widget.surfaceColor ||
        oldWidget.paperEdgeColor != widget.paperEdgeColor ||
        oldWidget.deskColor != widget.deskColor ||
        oldWidget.seamlessSpine != widget.seamlessSpine ||
        oldWidget.bookmarkOnLeft != widget.bookmarkOnLeft ||
        oldWidget.showPaperGrain != widget.showPaperGrain ||
        oldWidget.contentRevision != widget.contentRevision ||
        oldWidget.reverse != widget.reverse;

    if (pageOrThemeChanged) {
      _commitResetFallbackTimer?.cancel();
      _commitResetFallbackTimer = null;
      if (!_slideScrolling) {
        _transitionInFlight = false;
      }
      _animGeneration++;
      _awaitingCurlStart = false;
      _dragLockedDir = null;
      _isDragging = false;
      _isAnimating = false;
      _flipProgress = 0;
      _targetPageWidget = null;
      _boundaryRequestInFlight = false;
      _curlFrameNotifier.value = CurlFrame.idle;
      _clearCurlImages();
      _scheduleIdleNextCurlWarmup();
      if (_pendingTurnDirection != null && !_pendingTurnAttachRetry) {
        _scheduleTransitionRelease();
      }
    }

    if (widget.turnMode == PageTurnMode.slide &&
        oldWidget.state.pageIndex != widget.state.pageIndex) {
      _syncPageView();
    } else if (widget.turnMode == PageTurnMode.slide) {
      _reconcilePagePositionIfIdle();
    }

    if (widget.turnMode != PageTurnMode.slide) {
      _cacheCurrentPage();
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onExternalPageCommand);
    widget.pageCountNotifier?.removeListener(_onPageCountChanged);
    _boundaryResetTimer?.cancel();
    _commitResetFallbackTimer?.cancel();
    _disposeControllers();
    _disposeCurlImages();
    _curlFrameNotifier.dispose();
    _flipProgressNotifier.dispose();
    super.dispose();
  }

  // ── 渲染 ──

  @override
  Widget build(BuildContext context) {
    final child =
        widget.turnMode == PageTurnMode.slide
            ? _buildSlideMode()
            : _buildCustomMode();
    return ReaderPointerClaimScope(registry: _pointerClaims, child: child);
  }

  /// 一次翻页跨过的页数：跨页模式两张一起走。
  int get pageStep => widget.spread ? 2 : 1;

  /// 取指定页码的呈现单元：跨页模式把左页与右页并排成一个单元，兼容 RTL 日漫右先左后。
  /// 3D 图书模式使用硬壳书本跨页；滑动/淡入双栏使用极简平面双栏（无书桌边框）。
  /// 越界（章节页数为奇数）时留一张空白纸，不借用下一章的内容。
  Widget? pageAt(int index) {
    if (!widget.spread) {
      return widget.pageBuilder(index);
    }
    final first = widget.pageBuilder(index);
    if (first == null) {
      return null;
    }
    final second = widget.pageBuilder(index + 1);
    final left = widget.reverse ? (second ?? const SizedBox.expand()) : first;
    final right = widget.reverse ? first : second;
    if (widget.turnMode != PageTurnMode.cover) {
      return _buildFlatSpread(left: left, right: right);
    }
    final last = widget.state.pageCount <= 1 ? 1 : widget.state.pageCount - 1;
    final rawProgress = (index / last).clamp(0.0, 1.0);
    return ReaderPageSpread(
      left: left,
      right: right,
      surfaceColor: widget.surfaceColor,
      paperEdgeColor: widget.paperEdgeColor,
      deskColor: widget.deskColor,
      showPaperGrain: widget.showPaperGrain,
      seamlessSpine: widget.seamlessSpine,
      bookmarked: widget.bookmarked,
      bookmarkOnLeft: widget.bookmarkOnLeft,
      progress: widget.reverse ? (1.0 - rawProgress) : rawProgress,
    );
  }

  /// 平面双栏并排（滑动/淡入模式）：纸面通铺 + 柔和发丝中线，保留大屏双栏清爽感。
  Widget _buildFlatSpread({required Widget left, required Widget? right}) {
    final isDark =
        ThemeData.estimateBrightnessForColor(widget.surfaceColor) ==
        Brightness.dark;
    final dividerColor = (isDark ? Colors.white : Colors.black).withValues(
      alpha: 0.08,
    );
    return ColoredBox(
      color: widget.surfaceColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: left),
              Expanded(
                child:
                    right ??
                    SizedBox.expand(
                      child: ColoredBox(color: widget.surfaceColor),
                    ),
              ),
            ],
          ),
          Center(
            child: IgnorePointer(
              child: Container(
                width: 1,
                margin: const EdgeInsets.symmetric(vertical: 48),
                color: dividerColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 翻页命令、输入闸门与待执行翻页意图（v12：滚轮拦截 Ctrl/Meta 缩放避免误翻页）。
extension _ReaderPageViewTurn on _ReaderPageViewState {
  /// 桌面滚轮翻页（样例 `onWheel`）：位移超过 24px、距上次 320ms 才认，
  /// 触控板一次轻扫不会连翻好几页；按住 Ctrl/Meta 时放行缩放不触发翻页。
  void _onPointerSignal(PointerSignalEvent event) {
    if (!widget.handlePointerSignal) return;
    if (event is! PointerScrollEvent) {
      return;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return;
    }
    if (!widget.dragEnabled) {
      return;
    }
    final dx = event.scrollDelta.dx;
    final dy = event.scrollDelta.dy;
    final primaryDelta = dy.abs() >= dx.abs() ? dy : dx;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!mounted || !widget.dragEnabled) {
        return;
      }
      if (primaryDelta.abs() < 24) {
        return;
      }
      final now = DateTime.now();
      final last = _lastWheelAt;
      if (last != null &&
          now.difference(last) < _ReaderPageViewState._wheelThrottle) {
        return;
      }
      _lastWheelAt = now;
      if (_isSelectionActive) widget.onClearSelection?.call();
      if (primaryDelta > 0) {
        _goNextPage(tapTurn: true);
      } else {
        _goPreviousPage(tapTurn: true);
      }
    });
  }

  void _onExternalPageCommand() {
    if (_isSelectionActive) widget.onClearSelection?.call();
    final direction = widget.controller?.direction ?? 0;
    if (direction == 0) return;

    // Book 模式连点快翻：取消 0.62 硬切断，改为加速收尾当前动画（120ms）并排队衔接下一页。
    if (widget.turnMode == PageTurnMode.cover && _isAnimating && !_isDragging) {
      _pendingTurnDirection = direction > 0 ? 1 : -1;
      _pendingTurnAttachRetry = false;
      _accelerateActiveFlip();
      return;
    }

    if (ReaderInteractionGate.blocksTapTurn(_blockReason)) return;
    if (direction > 0) {
      _goNextPage(tapTurn: true);
    } else {
      _goPreviousPage(tapTurn: true);
    }
  }

  /// 统一复位翻页状态机（模式切换/初始化/重置时清零所有残留标记含 `_pendingTurnAttachRetry`）。
  void resetTurnState() {
    _isAnimating = false;
    _pendingTurnDirection = null;
    _pendingTurnAttachRetry = false;
    _pendingTurnFrames = 0;
    _probingNext = false;
    _slideScrolling = false;
    _transitionInFlight = false;
    _boundaryRequestInFlight = false;
    _pendingSlideBoundaryDirection = 0;
  }

  void _initForMode() {
    // 控制器重建后旧翻页意图的目标已失效，显式丢弃；在途动画的
    // status listener 随旧控制器销毁不再回调，动画标志必须一并复位，
    // 否则 pageAnimationActive 恒真锁死翻页闸门。
    resetTurnState();
    _localPageCount = widget.state.pageCount;
    if (widget.turnMode == PageTurnMode.slide) {
      _pageController = PageController(
        initialPage: widget.state.pageIndex ~/ pageStep,
      );
    } else {
      _animController = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: _ReaderPageViewState._flipDurationMs),
      );
    }
    _cacheCurrentPage();
  }

  void _disposeControllers() {
    _pageController?.dispose();
    _pageController = null;
    _animController?.removeStatusListener(_onAutoFlipStatus);
    _animController?.dispose();
    _animController = null;
  }

  void _syncPageView() {
    final ctrl = _pageController;
    if (ctrl == null || !ctrl.hasClients) return;
    final targetSlot = widget.state.pageIndex ~/ pageStep;
    if ((ctrl.page ?? targetSlot).round() == targetSlot) {
      return;
    }
    // LayoutBuilder 重建期间 didUpdateWidget 可能发生在 layout 回调内；
    // 同步 jumpToPage 会立刻派发 ScrollNotification / onPageChanged，
    // 上游若在回调里 setState 会触发 build 期标记脏树。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = _pageController;
      if (controller == null || !controller.hasClients) return;
      if ((controller.page ?? targetSlot).round() != targetSlot) {
        controller.jumpToPage(targetSlot);
      }
    });
  }

  /// 空闲期把物理页对齐到状态页。
  void _reconcilePagePositionIfIdle() {
    if (widget.turnMode != PageTurnMode.slide) {
      return;
    }
    if (_slideScrolling || _probingNext) {
      return;
    }
    if (_blockReason != ReaderInteractionBlockReason.none) {
      return;
    }
    _syncPageView();
  }

  void _cacheCurrentPage() {
    _currentPageWidget = pageAt(widget.state.pageIndex);
  }
  // ══════════════════════════════════════════
  // 统一翻页命令
  // ══════════════════════════════════════════

  /// 当前输入闸门原因：加载 > 边界 > 动画 > 过渡 > 放行。
  ReaderInteractionBlockReason get _blockReason =>
      ReaderInteractionGate.resolve(
        isPaginating: widget.state.isPaginating,
        boundaryRequestInFlight: _boundaryRequestInFlight,
        pageAnimationActive: _isAnimating,
        pageTransitionInFlight: _transitionInFlight,
      );

  /// 翻页链路诊断快照（D0 观测）。
  String get _pageTurnDebugState =>
      'chapter=${widget.state.chapterId} '
      'pageIndex=${widget.state.pageIndex} '
      'pageCount=${widget.state.pageCount} localPageCount=$_localPageCount '
      'probingNext=$_probingNext hasMore=${widget.state.hasMore} '
      'isPaginating=${widget.state.isPaginating} '
      'slideScrolling=$_slideScrolling animating=$_isAnimating '
      'transition=$_transitionInFlight boundary=$_boundaryRequestInFlight '
      'gate=${_blockReason.name}';

  void _debugPageTurn(String event, {String? detail}) {
    readerDebugLog(
      'ReaderPageTurn: $event'
      '${detail == null ? '' : ' [$detail]'} | $_pageTurnDebugState',
    );
  }

  /// 统一：下一页。
  void _goNextPage({bool tapTurn = false}) {
    // Book 模式点击连翻：若正在播卷页动画，不吞点击，加速收尾并排队下一页。
    if (tapTurn &&
        widget.turnMode == PageTurnMode.cover &&
        _isAnimating &&
        !_isDragging &&
        !_boundaryRequestInFlight &&
        !widget.state.isPaginating) {
      _pendingTurnDirection = 1;
      _pendingTurnAttachRetry = false;
      _debugPageTurn('nextQueuedDuringCurl');
      _accelerateActiveFlip();
      return;
    }

    final reason = _blockReason;
    if (tapTurn
        ? ReaderInteractionGate.blocksTapTurn(reason)
        : ReaderInteractionGate.blocksInput(reason)) {
      _debugPageTurn(
        'nextBlocked',
        detail: 'source=${tapTurn ? 'tap' : 'command'}',
      );
      return;
    }

    // 动画进行中：不重复算目标，只保留最后一次方向意图（方案 §43-44），
    // 提交释放后执行一次，防重入但不丢用户意图。
    if (_transitionInFlight &&
        !_slideScrolling &&
        !_boundaryRequestInFlight &&
        _pageController != null) {
      _pendingTurnDirection = 1;
      _pendingTurnAttachRetry = false;
      _debugPageTurn('nextDeferredDuringAnimation');
      return;
    }

    // 目标基于控制器实际物理页：state 与物理页脱节时按物理页前进，点击不再空转。
    final ctrl = _pageController;
    final basePage =
        ctrl != null && ctrl.hasClients
            ? ((ctrl.page?.round() ?? (widget.state.pageIndex ~/ pageStep)) *
                pageStep)
            : widget.state.pageIndex;
    final nextIndex = basePage + pageStep;
    final atBoundary = nextIndex >= _localPageCount && !widget.state.hasMore;
    final canCurlCrossChapter =
        atBoundary &&
        widget.turnMode == PageTurnMode.cover &&
        widget.state.hasNextChapter &&
        widget.crossChapterSnapshotBuilder != null;

    if (atBoundary && !canCurlCrossChapter) {
      _debugPageTurn(
        'nextBoundaryRequest',
        detail:
            'nextIndex=$nextIndex hasNextChapter=${widget.state.hasNextChapter}',
      );
      _dispatchBoundaryRequest(
        widget.callbacks.onNextChapter,
        hasNeighbor: widget.state.hasNextChapter,
      );
      return;
    }

    if (widget.turnMode == PageTurnMode.slide) {
      if (ctrl != null && ctrl.hasClients) {
        _debugPageTurn('nextStart', detail: 'target=$nextIndex base=$basePage');
        _transitionInFlight = true;
        unawaited(_animateSlideTo(ctrl, nextIndex ~/ pageStep));
      } else {
        // 控制器尚未挂载：保留意图按帧重试（上限 4 帧），避免点击右侧/底栏无响应。
        _debugPageTurn('nextRetryScheduled', detail: 'controller not attached');
        _enqueuePendingTurn(1);
      }
    } else {
      _debugPageTurn('nextStart', detail: 'target=$nextIndex mode=flip');
      _transitionInFlight = true;
      _isForward = true;
      // 点击翻页固定采用优雅下角斜卷预设 CurlGrabConfig.defaultNext（slant: -0.26）。
      _activeCurlConfig = CurlGrabConfig.defaultNext;
      _flipProgress = widget.turnMode == PageTurnMode.cover ? 0.0 : 0.01;
      unawaited(_startAutoFlip());
    }
  }

  void _enqueuePendingTurn(int direction) {
    if (_pendingTurnDirection != null) {
      return;
    }
    _pendingTurnDirection = direction;
    _pendingTurnAttachRetry = true;
    _pendingTurnFrames = 0;
    _pumpPendingTurn();
  }

  void _pumpPendingTurn() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _pendingTurnDirection = null;
        _pendingTurnAttachRetry = false;
        _pendingTurnFrames = 0;
        return;
      }
      final direction = _pendingTurnDirection;
      if (direction == null) {
        _pendingTurnAttachRetry = false;
        return;
      }
      final ctrl = _pageController;
      if (ctrl != null && ctrl.hasClients) {
        _pendingTurnDirection = null;
        _pendingTurnAttachRetry = false;
        _pendingTurnFrames = 0;
        _debugPageTurn('pendingTurnExecute');
        if (direction > 0) {
          _goNextPage(tapTurn: true);
        } else {
          _goPreviousPage(tapTurn: true);
        }
        return;
      }
      _pendingTurnFrames++;
      if (_pendingTurnFrames > _ReaderPageViewState._maxPendingTurnFrames) {
        _pendingTurnDirection = null;
        _pendingTurnAttachRetry = false;
        _pendingTurnFrames = 0;
        _debugPageTurn(
          'pendingTurnDropped',
          detail: 'controller never attached',
        );
        return;
      }
      _pumpPendingTurn();
    });
  }

  /// 统一：上一页。
  void _goPreviousPage({bool tapTurn = false}) {
    if (tapTurn &&
        widget.turnMode == PageTurnMode.cover &&
        _isAnimating &&
        !_isDragging &&
        !_boundaryRequestInFlight &&
        !widget.state.isPaginating) {
      _pendingTurnDirection = -1;
      _pendingTurnAttachRetry = false;
      _debugPageTurn('previousQueuedDuringCurl');
      _accelerateActiveFlip();
      return;
    }

    final reason = _blockReason;
    if (tapTurn
        ? ReaderInteractionGate.blocksTapTurn(reason)
        : ReaderInteractionGate.blocksInput(reason)) {
      _debugPageTurn(
        'previousBlocked',
        detail: 'source=${tapTurn ? 'tap' : 'command'}',
      );
      return;
    }

    if (_transitionInFlight &&
        !_slideScrolling &&
        !_boundaryRequestInFlight &&
        _pageController != null) {
      _pendingTurnDirection = -1;
      _pendingTurnAttachRetry = false;
      _debugPageTurn('previousDeferredDuringAnimation');
      return;
    }

    final ctrl = _pageController;
    final basePage =
        ctrl != null && ctrl.hasClients
            ? ((ctrl.page?.round() ?? (widget.state.pageIndex ~/ pageStep)) *
                pageStep)
            : widget.state.pageIndex;
    final atBoundary = basePage <= 0;
    final canCurlCrossChapter =
        atBoundary &&
        widget.turnMode == PageTurnMode.cover &&
        widget.state.hasPreviousChapter &&
        widget.crossChapterSnapshotBuilder != null;

    if (atBoundary && !canCurlCrossChapter) {
      _debugPageTurn('previousBoundaryRequest');
      _dispatchBoundaryRequest(
        widget.callbacks.onPreviousChapter,
        hasNeighbor: widget.state.hasPreviousChapter,
      );
      return;
    }

    if (widget.turnMode == PageTurnMode.slide) {
      final prevIndex = math.max(0, basePage - pageStep);
      if (ctrl != null && ctrl.hasClients) {
        _debugPageTurn('previousStart', detail: 'target=$prevIndex');
        _transitionInFlight = true;
        unawaited(_animateSlideTo(ctrl, prevIndex ~/ pageStep));
      } else {
        _debugPageTurn(
          'previousRetryScheduled',
          detail: 'controller not attached',
        );
        _enqueuePendingTurn(-1);
      }
    } else {
      _debugPageTurn('previousStart', detail: 'mode=flip');
      _transitionInFlight = true;
      _isForward = false;
      // 点击翻页固定采用优雅下角斜卷预设 CurlGrabConfig.defaultNext（slant: -0.26）。
      _activeCurlConfig = CurlGrabConfig.defaultNext;
      _flipProgress = widget.turnMode == PageTurnMode.cover ? 0.0 : 0.01;
      unawaited(_startAutoFlip());
    }
  }

  Future<void> _animateSlideTo(PageController controller, int pageIndex) async {
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        controller.jumpToPage(pageIndex);
      } else {
        await controller.animateToPage(
          pageIndex,
          duration: _ReaderPageViewState._slideTurnDuration,
          curve: _ReaderPageViewState._turnCurve,
        );
      }
    } finally {
      // 动画/jump 结束后必须解锁输入：父级 pageIndex 更新有帧延迟，
      // 不能只在目标页未到达时清理，否则 _transitionInFlight 会卡死翻页。
      if (mounted) {
        _scheduleTransitionRelease();
      }
    }
  }

  void _scheduleTransitionRelease() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _slideScrolling ||
          _boundaryRequestInFlight ||
          _probingNext ||
          _isAnimating) {
        return;
      }
      if (_transitionInFlight) {
        _updateState(() => _transitionInFlight = false);
      }
      // 动画期间保留的方向意图在提交释放后执行一次（方案 §44）。
      final direction = _pendingTurnDirection;
      if (direction != null && !_pendingTurnAttachRetry) {
        _pendingTurnDirection = null;
        _debugPageTurn('pendingTurnConsumed', detail: 'direction=$direction');
        if (direction > 0) {
          _goNextPage(tapTurn: true);
        } else {
          _goPreviousPage(tapTurn: true);
        }
      }
    });
  }

  void _dispatchBoundaryRequest(
    VoidCallback callback, {
    required bool hasNeighbor,
  }) {
    _boundaryResetTimer?.cancel();
    _boundaryRequestInFlight = true;
    _transitionInFlight = true;
    callback();
    // 无论是否有邻章，都设置超时复位：切章失败/被吞时防止输入永久锁死。
    final delay =
        hasNeighbor
            ? const Duration(milliseconds: 1200)
            : const Duration(milliseconds: 250);
    _boundaryResetTimer = Timer(delay, () {
      if (!mounted) return;
      if (!_boundaryRequestInFlight && !_transitionInFlight) {
        return;
      }
      // 超时复位是失败恢复主路径：切章失败/被吞时强制释放闸门。
      _debugPageTurn(
        'boundaryTimeoutReset',
        detail: 'hasNeighbor=$hasNeighbor delayMs=${delay.inMilliseconds}',
      );
      _updateState(() {
        _boundaryRequestInFlight = false;
        _transitionInFlight = false;
      });
    });
  }
}

/// 双向卷页双槽空闲预抓图与装配（v13：同步透传 seamlessSpine 并兼容单页精装书壳透明底）。
extension _ReaderPageViewCurl on _ReaderPageViewState {
  void _scheduleIdleNextCurlWarmup() {
    _curlWarmupTimer?.cancel();
    if (widget.turnMode != PageTurnMode.cover) return;
    _curlWarmupTimer = Timer(const Duration(milliseconds: 80), () async {
      if (!mounted || _curlFrameNotifier.value.active || _isDragging) return;
      await _ensureCurlPairReady(_curlDirectionFor(true));
      if (!mounted || _curlFrameNotifier.value.active || _isDragging) return;
      await _ensureCurlPairReady(_curlDirectionFor(false));
    });
  }

  bool _hasReadyCurlPair(CurlDirection dir) {
    final pair = _curlPairs[dir];
    return pair != null &&
        pair.pageIndex == widget.state.pageIndex &&
        pair.chapterId == widget.state.chapterId;
  }

  void _prepareCurlCapture([CurlDirection? explicitDir]) {
    if (widget.turnMode != PageTurnMode.cover) return;
    final dir = explicitDir ?? _curlDirectionFor(_isForward);
    if (_hasReadyCurlPair(dir) || _capturingDirs.contains(dir)) return;
    unawaited(_ensureCurlPairReady(dir));
  }

  Future<bool> _ensureCurlPairReady(CurlDirection dir) async {
    if (widget.turnMode != PageTurnMode.cover || !mounted) return false;
    if (_hasReadyCurlPair(dir)) return true;

    // 串行化访问共享的 _singleBackCaptureKey，杜绝 next/prev 并发覆写抓图槽。
    while (_backCaptureLock != null) {
      await _backCaptureLock!.future;
      if (!mounted) return false;
      if (_hasReadyCurlPair(dir)) return true;
    }

    final lock = Completer<void>();
    _backCaptureLock = lock;
    _capturingDirs.add(dir);
    final token = _curlToken;
    try {
      if (token != _curlToken) return false;
      final idx = widget.state.pageIndex;
      final forward = _isLogicalForward(dir);
      final frontPageIdx = widget.spread ? (forward ? idx + 1 : idx) : idx;
      final backPageIdx =
          forward ? (widget.spread ? idx + 2 : idx + 1) : idx - 1;

      final prepare = widget.prepareSnapshotPage;
      if (prepare != null) {
        if (frontPageIdx >= 0 && frontPageIdx < widget.state.pageCount) {
          final frontReady = await prepare(frontPageIdx);
          if (!mounted || token != _curlToken || !frontReady) return false;
        }
        if (backPageIdx >= 0 && backPageIdx < widget.state.pageCount) {
          final backReady = await prepare(backPageIdx);
          if (!mounted || token != _curlToken || !backReady) return false;
        }
        // 双页模式同步预解码翻页后将露出的底页，消除翻页落地瞬间底页异步解码闪烁。
        if (widget.spread) {
          final underlayPageIdx = forward ? idx + 3 : idx - 2;
          if (underlayPageIdx >= 0 &&
              underlayPageIdx < widget.state.pageCount) {
            await prepare(underlayPageIdx);
            if (!mounted || token != _curlToken) return false;
          }
        }
        // 等待一帧让刚就绪的正面图片完成首帧绘制，避免正面抓到占位或 Loading。
        await SchedulerBinding.instance.endOfFrame;
        if (!mounted || token != _curlToken) return false;
      }

      // 高分屏截图 dpr 上限提升至 2.0，消除点击翻页瞬间文字变糊跳变。
      final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      final liveKey =
          widget.spread
              ? (dir == CurlDirection.next ? _liveRightKey : _liveLeftKey)
              : _liveSingleKey;
      final frontImg = await _captureBoundarySafe(liveKey, dpr);
      if (!mounted || token != _curlToken || frontImg == null) {
        frontImg?.dispose();
        return false;
      }

      final backWidget = _resolveCurlBackWidget(dir);
      if (backWidget == null) {
        frontImg.dispose();
        return false;
      }

      // 背面落位侧：向右翻（右页翻到左侧）背面为左页；向左翻（左页翻到右侧）背面为右页。
      final backSide =
          dir == CurlDirection.next ? _SpreadSide.left : _SpreadSide.right;
      final frameReady = Completer<void>();
      _backFrameReadyCompleter = frameReady;
      _updateState(() {
        _pendingBackCaptureSide = backSide;
        _pendingBackCaptureWidget = backWidget;
      });
      await SchedulerBinding.instance.endOfFrame;
      if (!mounted || token != _curlToken) {
        frontImg.dispose();
        return false;
      }
      if (prepare != null) {
        // 优先等待背面子页首帧绘制就绪（由 ComicPageImage.onFirstFramePainted 派发），
        // 配合统一 ResizeImage 缓存键预热，400ms 超时兜底防止异常图阻塞。
        if (!frameReady.isCompleted) {
          await frameReady.future.timeout(
            const Duration(milliseconds: 400),
            onTimeout: () {},
          );
          if (!mounted || token != _curlToken) {
            frontImg.dispose();
            return false;
          }
        }
        await SchedulerBinding.instance.endOfFrame;
        if (!mounted || token != _curlToken) {
          frontImg.dispose();
          return false;
        }
      }

      final backImg = await _captureBoundarySafe(_singleBackCaptureKey, dpr);
      if (mounted) {
        _updateState(() => _pendingBackCaptureWidget = null);
      } else {
        _pendingBackCaptureWidget = null;
      }

      if (!mounted || token != _curlToken || backImg == null) {
        frontImg.dispose();
        backImg?.dispose();
        return false;
      }

      final old = _curlPairs[dir];
      _curlPairs[dir] = (
        front: frontImg,
        back: backImg,
        chapterId: widget.state.chapterId,
        pageIndex: widget.state.pageIndex,
      );
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          old.front.dispose();
          old.back.dispose();
        });
      }
      // 关键修复：若抓图完成时用户仍在同方向拖拽，立刻补发当前进度首帧，杜绝偶发哑火！
      final dragDir = _curlDirectionFor(_isForward);
      if (mounted && _isDragging && dragDir == dir && _flipProgress > 0.005) {
        final wasActive = _curlFrameNotifier.value.active;
        _curlFrameNotifier.value = CurlFrame(
          progress: _flipProgress,
          direction: dir,
          config: _activeCurlConfig,
        );
        if (!wasActive) _updateState(() {});
      }
      return true;
    } finally {
      _capturingDirs.remove(dir);
      final readyCompleter = _backFrameReadyCompleter;
      _backFrameReadyCompleter = null;
      if (readyCompleter != null && !readyCompleter.isCompleted) {
        readyCompleter.complete();
      }
      if (mounted && _pendingBackCaptureWidget != null) {
        _updateState(() => _pendingBackCaptureWidget = null);
      }
      if (identical(_backCaptureLock, lock)) {
        _backCaptureLock = null;
      }
      if (!lock.isCompleted) lock.complete();
    }
  }

  Widget? _resolveCurlBackWidget(CurlDirection dir) {
    final idx = widget.state.pageIndex;
    final forward = _isLogicalForward(dir);
    final targetIdx = forward ? (widget.spread ? idx + 2 : idx + 1) : idx - 1;
    final builder = widget.snapshotPageBuilder ?? widget.pageBuilder;
    final inChapter = targetIdx >= 0 ? builder(targetIdx) : null;
    if (inChapter != null) return inChapter;
    return widget.crossChapterSnapshotBuilder?.call(forward ? 1 : -1);
  }

  /// 循环等待 RenderRepaintBoundary 完成本帧绘制后再调用 toImage，
  /// 彻底杜绝 '!debugNeedsPaint' 异常导致静默返回 null。
  Future<ui.Image?> _captureBoundarySafe(GlobalKey key, double ratio) async {
    for (var attempt = 0; attempt < 4; attempt++) {
      if (!mounted) return null;
      final ro = key.currentContext?.findRenderObject();
      if (ro is RenderRepaintBoundary &&
          !ro.debugNeedsPaint &&
          ro.hasSize &&
          !ro.size.isEmpty) {
        try {
          return await ro.toImage(pixelRatio: ratio);
        } on Object {
          return null;
        }
      }
      WidgetsBinding.instance.scheduleFrame();
      await SchedulerBinding.instance.endOfFrame;
    }
    return null;
  }

  void _clearCurlImages() {
    _curlWarmupTimer?.cancel();
    _curlToken++;
    _capturingDirs.clear();
    _pendingBackCaptureWidget = null;
    final readyCompleter = _backFrameReadyCompleter;
    _backFrameReadyCompleter = null;
    if (readyCompleter != null && !readyCompleter.isCompleted) {
      readyCompleter.complete();
    }
    if (_curlPairs.isEmpty) return;
    final oldPairs = _curlPairs.values.toList(growable: false);
    _curlPairs.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final p in oldPairs) {
        p.front.dispose();
        p.back.dispose();
      }
    });
  }

  void _disposeCurlImages() {
    _curlWarmupTimer?.cancel();
    _curlToken++;
    _capturingDirs.clear();
    _pendingBackCaptureWidget = null;
    final readyCompleter = _backFrameReadyCompleter;
    _backFrameReadyCompleter = null;
    if (readyCompleter != null && !readyCompleter.isCompleted) {
      readyCompleter.complete();
    }
    for (final p in _curlPairs.values) {
      p.front.dispose();
      p.back.dispose();
    }
    _curlPairs.clear();
  }

  Widget? _buildCurlTurn(double width, double height) {
    final frame = _curlFrameNotifier.value;
    if (!frame.active || !_hasReadyCurlPair(frame.direction)) return null;
    final pair = _curlPairs[frame.direction];
    if (pair == null) return null;

    final curlLayer = ReaderPageCurl(
      frameListenable: _curlFrameNotifier,
      front: pair.front,
      back: pair.back,
      paper: widget.surfaceColor,
      spread: widget.spread,
      seamlessSpine: widget.seamlessSpine,
    );

    final forward = _isLogicalForward(frame.direction);

    if (!widget.spread) {
      final targetIndex =
          forward ? widget.state.pageIndex + 1 : widget.state.pageIndex - 1;
      final revealed =
          targetIndex >= 0 ? widget.pageBuilder(targetIndex) : null;
      // 复用 _buildRestingPage 保持 _liveSingleKey 挂载位置不变，杜绝第 1 帧重建闪烁。
      return _buildRestingPage(
        singleOverride: revealed,
        curlOverlay: curlLayer,
      );
    }

    final idx = widget.state.pageIndex;
    final isVisualNext = frame.direction == CurlDirection.next;
    final Widget underlayLeft;
    final Widget? underlayRight;

    if (widget.reverse) {
      // RTL 日漫双页：当前右页 idx、左页 idx + 1。
      // 左向右掀（!isVisualNext = 逻辑前进）：左页露出 idx + 3，右页保持 idx；
      // 右向左掀（isVisualNext = 逻辑后退）：左页保持 idx + 1，右页露出 idx - 2。
      underlayLeft =
          (isVisualNext
              ? widget.pageBuilder(idx + 1)
              : (widget.pageBuilder(idx + 3) ??
                  (idx + 2 >= widget.state.pageCount
                      ? widget.crossChapterSnapshotBuilder?.call(1)
                      : null))) ??
          const SizedBox.expand();
      underlayRight =
          isVisualNext
              ? (idx - 2 >= 0
                  ? widget.pageBuilder(idx - 2)
                  : widget.crossChapterSnapshotBuilder?.call(-1))
              : widget.pageBuilder(idx);
    } else {
      underlayLeft =
          (isVisualNext
              ? widget.pageBuilder(idx)
              : (idx - 2 >= 0
                  ? widget.pageBuilder(idx - 2)
                  : widget.crossChapterSnapshotBuilder?.call(-1))) ??
          const SizedBox.expand();
      underlayRight =
          isVisualNext
              ? (widget.pageBuilder(idx + 3) ??
                  (idx + 2 >= widget.state.pageCount
                      ? widget.crossChapterSnapshotBuilder?.call(1)
                      : null))
              : widget.pageBuilder(idx + 1);
    }

    // 复用 _buildRestingPage 保持 _liveLeftKey / _liveRightKey 挂载在同一 RepaintBoundary。
    return _buildRestingPage(
      leftOverride: underlayLeft,
      rightOverride: underlayRight,
      curlOverlay: curlLayer,
    );
  }

  /// 置于底层全不透明绘制；双页模式统一采用 `_SpreadPage` 样式与正面截图严格对齐。
  Widget _buildSingleBackCaptureSlot(double leafWidth, double height) {
    final child = _pendingBackCaptureWidget;
    if (child == null) return const SizedBox.shrink();
    final styledChild =
        widget.spread
            ? _SpreadPage(
              color: widget.surfaceColor,
              side: _pendingBackCaptureSide,
              showPaperGrain: widget.showPaperGrain,
              seamlessSpine: widget.seamlessSpine,
              child: child,
            )
            : (widget.seamlessSpine || widget.deskColor != null)
            ? SizedBox.expand(child: child)
            : ColoredBox(color: widget.surfaceColor, child: child);
    return Positioned(
      left: 0,
      top: 0,
      width: leafWidth,
      height: height,
      child: ExcludeFocus(
        child: IgnorePointer(
          child: NotificationListener<ReaderSnapshotFrameReadyNotification>(
            onNotification: (_) {
              final completer = _backFrameReadyCompleter;
              if (completer != null && !completer.isCompleted) {
                completer.complete();
              }
              return true;
            },
            child: RepaintBoundary(
              key: _singleBackCaptureKey,
              child: styledChild,
            ),
          ),
        ),
      ),
    );
  }
}
