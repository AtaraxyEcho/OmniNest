import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_top_fade.dart';
export 'package:omninest/app/desktop/widgets/desktop_top_fade.dart'
    show DesktopContentTopFade, DesktopScrollTopFade;
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 样例 `.eyebrow`：大写小字眉标。
class DesktopEyebrow extends StatelessWidget {
  const DesktopEyebrow(
    this.text, {
    this.color,
    this.shadows,
    this.padding,
    super.key,
  });

  final String text;
  final Color? color;
  final List<Shadow>? shadows;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final tone = onCard ? null : DesktopCanvasTextTone.of(context);
    final defaultColor =
        onCard ? (skin.isDark ? skin.text3 : skin.text2) : tone!.text3;
    final effectiveShadows =
        shadows ?? (color == null ? tone?.textShadows : null);
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Text(
        text.toUpperCase(),
        style: DesktopType.eyebrow(
          color ?? defaultColor,
        ).copyWith(shadows: effectiveShadows),
      ),
    );
  }
}

/// 将侧栏收起态与紧凑密度下发给 `.page` 布局容器，驱动 `motion.css:136-138` 的
/// `max-width: 1570px ↔ 1706px` 同步平滑过渡与 `quiet.css:139-143` 全局紧凑密度；
/// 脱离桌面壳层时默认展开态与常规密度。
class DesktopPageWidthScope extends InheritedWidget {
  const DesktopPageWidthScope({
    required this.sidebarSlim,
    this.compactDensity = false,
    required super.child,
    super.key,
  });

  final bool sidebarSlim;
  final bool compactDensity;

  static bool isSidebarSlim(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopPageWidthScope>()
            ?.sidebarSlim ??
        false;
  }

  static bool isCompactDensity(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopPageWidthScope>()
            ?.compactDensity ??
        false;
  }

  @override
  bool updateShouldNotify(DesktopPageWidthScope oldWidget) =>
      oldWidget.sidebarSlim != sidebarSlim ||
      oldWidget.compactDensity != compactDensity;
}

double _desktopResolvedPageMaxWidth(BuildContext context, double baseMaxWidth) {
  if (baseMaxWidth != DesktopMetrics.pageMaxWidth) {
    return baseMaxWidth;
  }
  final slim = DesktopPageWidthScope.isSidebarSlim(context);
  final windowWidth = MediaQuery.sizeOf(context).width;
  // 对齐原型 motion.css:142-156：2K/4K 视口放宽 .page 最大宽度梯级。
  if (windowWidth >= 2800) {
    return slim ? 2340.0 : 2160.0;
  }
  if (windowWidth >= 2200) {
    return slim ? 2040.0 : 1880.0;
  }
  return slim ? DesktopMetrics.pageMaxWidthSlim : DesktopMetrics.pageMaxWidth;
}

double _desktopHorizontalPadding(double windowWidth) {
  if (windowWidth <= 700) {
    return 20;
  }
  return (windowWidth * 0.035).clamp(
    DesktopMetrics.pageHorizontalMin,
    DesktopMetrics.pageHorizontalMax,
  );
}

/// 计算桌面页面内容区左右留白，使 [DesktopSliverPage] 与 [DesktopPage] 对齐。
double _desktopContentSideInset(
  double containerWidth, {
  double? windowWidth,
  double maxWidth = DesktopMetrics.pageMaxWidth,
}) {
  final horizontal = _desktopHorizontalPadding(windowWidth ?? containerWidth);
  if (!maxWidth.isFinite || containerWidth <= maxWidth) {
    return horizontal;
  }
  return (containerWidth - maxWidth) / 2 + horizontal;
}

/// 样例 `.page`（`quiet.css:38` + `motion.css:7-13, 136-138`）：
/// 限宽 1570↔1706（随侧栏折叠平滑过渡）、左右 24–58 自适应、顶层区块按 40/110/180/250/320ms 级联入场。
class DesktopPage extends StatelessWidget {
  const DesktopPage({
    required this.children,
    this.maxWidth = DesktopMetrics.pageMaxWidth,
    this.topPadding,
    this.staggerChildren = true,
    super.key,
  });

  final List<Widget> children;
  final double maxWidth;
  final double? topPadding;
  final bool staggerChildren;

  @override
  Widget build(BuildContext context) {
    final windowWidth = MediaQuery.sizeOf(context).width;
    final horizontal = _desktopHorizontalPadding(windowWidth);
    final compactDensity = DesktopPageWidthScope.isCompactDensity(context);
    final resolvedTop =
        topPadding ??
        (compactDensity
            ? DesktopMetrics.pageTopPaddingCompact
            : windowWidth <= 700
            ? 22.0
            : DesktopMetrics.pageTopPadding);
    final resolvedBottom = DesktopMetrics.playerBarClearanceFor(windowWidth);
    final targetMaxWidth = _desktopResolvedPageMaxWidth(context, maxWidth);
    // 跳过纯间距 SizedBox，避免占位间距消耗 40/110/180/250/320ms 级联槽位并分配多余动画控制器。
    var stageIndex = 0;
    final builtChildren = <Widget>[
      for (final child in children)
        if (!staggerChildren || _isLayoutSpacer(child))
          child
        else
          _wrapStageChild(stageIndex++, child),
    ];
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: builtChildren,
    );
    // 页面壳层在非滚动宿主页（如文件管理）下也需吸收外边距点击，防止穿透到 ModalBarrier。
    return MetaData(
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.topCenter,
        child:
            targetMaxWidth.isFinite
                ? TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: targetMaxWidth),
                  duration: DesktopMotion.of(context, DesktopMotion.sidebar),
                  curve: DesktopMotion.ease,
                  builder:
                      (context, animatedMaxWidth, content) => ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: animatedMaxWidth),
                        child: content,
                      ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontal,
                      resolvedTop,
                      horizontal,
                      resolvedBottom,
                    ),
                    child: body,
                  ),
                )
                : Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    resolvedTop,
                    horizontal,
                    resolvedBottom,
                  ),
                  child: body,
                ),
      ),
    );
  }

  static bool _isLayoutSpacer(Widget child) =>
      child is SizedBox && child.child == null;

  Widget _wrapStageChild(int index, Widget child) {
    if (child is Flexible) {
      return Flexible(
        key: child.key,
        flex: child.flex,
        fit: child.fit,
        child: DesktopStage(index: index, child: child.child),
      );
    }
    return DesktopStage(index: index, child: child);
  }
}

/// 通用吸顶页面骨架：基于 [CustomScrollView]，保持与 [DesktopPage] 一致的最大
/// 内容宽度与水平内边距，同时让 [DesktopStickySliver] 在吸顶态实现全出血磨砂背板。
class DesktopSliverPage extends StatefulWidget {
  const DesktopSliverPage({
    this.controller,
    this.scrollStorageKey,
    this.maxWidth = DesktopMetrics.pageMaxWidth,
    this.topPadding = DesktopMetrics.pageTopPadding,
    this.bottomPadding = DesktopMetrics.playerBarClearance,
    this.scrollCacheExtent = const ScrollCacheExtent.pixels(700),
    required this.slivers,
    super.key,
  });

  final ScrollController? controller;
  final Key? scrollStorageKey;
  final double maxWidth;
  final double topPadding;
  final double bottomPadding;
  final ScrollCacheExtent scrollCacheExtent;
  final List<Widget> slivers;

  @override
  State<DesktopSliverPage> createState() => _DesktopSliverPageState();
}

class _DesktopSliverPageState extends State<DesktopSliverPage> {
  ScrollController? _fallbackController;
  ScrollController? _listenedController;
  final ValueNotifier<double> _fadeStrength = ValueNotifier<double>(0.0);
  double? _topHeaderHeight;

  ScrollController get _effectiveController =>
      widget.controller ?? (_fallbackController ??= ScrollController());

  void _attachScrollListener() {
    final next = _effectiveController;
    if (_listenedController == next) return;
    _listenedController?.removeListener(_handleScroll);
    _listenedController = next;
    _listenedController!.addListener(_handleScroll);
    _syncScrollOffset();
  }

  void _updateStrengthForOffset(double rawOffset) {
    final offset = math.max(0.0, rawOffset);
    // 仅在 0..16px 过渡区间更新羽化强度；滚过 16px 后保持 1.0 不再触发监听重建，
    // 并在 8px（50% 行程）前完成顶栏遮蔽带消融，杜绝慢速滚动穿帮叠在标题字后。
    final nextStrength = (offset / 16.0).clamp(0.0, 1.0);
    if ((_fadeStrength.value - nextStrength).abs() > 0.004 ||
        (nextStrength == 0.0 && _fadeStrength.value != 0.0) ||
        (nextStrength == 1.0 && _fadeStrength.value != 1.0)) {
      _fadeStrength.value = nextStrength;
    }
  }

  void _syncScrollOffset() {
    final controller = _listenedController;
    final offset =
        controller != null && controller.hasClients ? controller.offset : 0.0;
    _updateStrengthForOffset(offset);
  }

  void _scheduleInitialSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncScrollOffset();
    });
  }

  void _handleScroll() => _syncScrollOffset();

  bool _handleMetricsNotification(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _updateStrengthForOffset(notification.metrics.pixels);
    return false;
  }

  @override
  void initState() {
    super.initState();
    _attachScrollListener();
    _scheduleInitialSync();
  }

  @override
  void didUpdateWidget(DesktopSliverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldHasTopSticky =
        oldWidget.slivers.isNotEmpty &&
        oldWidget.slivers.first is DesktopStickySliver;
    final nextHasTopSticky =
        widget.slivers.isNotEmpty &&
        widget.slivers.first is DesktopStickySliver;
    if (oldHasTopSticky && !nextHasTopSticky) {
      _topHeaderHeight = null;
    }
    if (oldWidget.controller == null && widget.controller != null) {
      _listenedController?.removeListener(_handleScroll);
      _listenedController = null;
      _fallbackController?.dispose();
      _fallbackController = null;
    } else if (oldWidget.controller != null && widget.controller == null) {
      _listenedController?.removeListener(_handleScroll);
      _listenedController = null;
      _fallbackController ??= ScrollController();
    }
    _attachScrollListener();
    _scheduleInitialSync();
  }

  @override
  void dispose() {
    _listenedController?.removeListener(_handleScroll);
    _listenedController = null;
    _fallbackController?.dispose();
    _fallbackController = null;
    _fadeStrength.dispose();
    super.dispose();
  }

  void _onFloatingHeaderMeasured(Size size) {
    final next = size.height;
    if (next <= 0 || !next.isFinite) {
      return;
    }
    if (_topHeaderHeight != null && (_topHeaderHeight! - next).abs() <= 1.0) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _topHeaderHeight = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveController = _effectiveController;
    final windowWidth = MediaQuery.sizeOf(context).width;
    final targetMaxWidth = _desktopResolvedPageMaxWidth(
      context,
      widget.maxWidth,
    );
    final compactDensity = DesktopPageWidthScope.isCompactDensity(context);
    final resolvedTopPadding =
        widget.topPadding == DesktopMetrics.pageTopPadding
            ? (compactDensity
                ? DesktopMetrics.pageTopPaddingCompact
                : windowWidth <= 700
                ? 22.0
                : DesktopMetrics.pageTopPadding)
            : widget.topPadding;
    final resolvedBottomPadding =
        widget.bottomPadding == DesktopMetrics.playerBarClearance
            ? DesktopMetrics.playerBarClearanceFor(windowWidth)
            : widget.bottomPadding;
    final DesktopStickySliver? topSticky =
        widget.slivers.isNotEmpty && widget.slivers.first is DesktopStickySliver
            ? widget.slivers.first as DesktopStickySliver
            : null;
    final bodySlivers =
        topSticky != null ? widget.slivers.sublist(1) : widget.slivers;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: targetMaxWidth),
      duration: DesktopMotion.of(context, DesktopMotion.sidebar),
      curve: DesktopMotion.ease,
      builder:
          (context, animatedMaxWidth, _) => LayoutBuilder(
            builder: (context, constraints) {
              final containerWidth =
                  constraints.hasBoundedWidth
                      ? constraints.maxWidth
                      : windowWidth;
              final sideInset = _desktopContentSideInset(
                containerWidth,
                windowWidth: windowWidth,
                maxWidth: animatedMaxWidth,
              );
              final headerExtent =
                  topSticky != null
                      ? (_topHeaderHeight ?? topSticky.minHeight ?? 68.0)
                      : 0.0;
              final scrollView = CustomScrollView(
                key: widget.scrollStorageKey,
                controller: effectiveController,
                primary: false,
                physics: const DesktopDeferringScrollPhysics(),
                scrollCacheExtent: widget.scrollCacheExtent,
                slivers: [
                  if (resolvedTopPadding + headerExtent > 0)
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: resolvedTopPadding + headerExtent,
                      ),
                    ),
                  for (final sliver in bodySlivers)
                    sliver is DesktopStickySliver
                        ? sliver
                        : SliverPadding(
                          padding: EdgeInsets.symmetric(horizontal: sideInset),
                          sliver: sliver,
                        ),
                  if (resolvedBottomPadding > 0)
                    SliverToBoxAdapter(
                      child: SizedBox(height: resolvedBottomPadding),
                    ),
                ],
              );

              // 无论是否存在吸顶页头，始终维持同一棵 Stack 拓扑（索引 0 恒为滚动内容槽），
              // 杜绝音乐进出专辑/歌单详情导致 topSticky 切换时销毁重建 CustomScrollView；
              // 同时监听 ScrollMetricsNotification，确保 PageStorage 位置恢复与短列表收缩时
              // 羽化强度即时同步。
              final fadeStart =
                  topSticky != null
                      ? math.max(0.0, resolvedTopPadding + headerExtent - 8.0)
                      : 0.0;
              final fadeSpan = topSticky != null ? 28.0 : 26.0;
              return RepaintBoundary(
                child: NotificationListener<ScrollMetricsNotification>(
                  onNotification: _handleMetricsNotification,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ValueListenableBuilder<double>(
                        key: const ValueKey<String>(
                          'desktop-sliver-scroll-slot',
                        ),
                        valueListenable: _fadeStrength,
                        child: BackdropGroup(child: scrollView),
                        builder: (context, fadeStrength, staticScrollView) {
                          return DesktopContentTopFade(
                            fadeStartPx: fadeStart,
                            fadeSpanPx: fadeSpan,
                            strength: fadeStrength,
                            child: staticScrollView!,
                          );
                        },
                      ),
                      if (topSticky != null)
                        Positioned(
                          key: const ValueKey<String>(
                            'desktop-sliver-sticky-header',
                          ),
                          top: resolvedTopPadding,
                          left: sideInset,
                          right: sideInset,
                          child: BackdropGroup(
                            child: _StickyMeasureSize(
                              onChange: _onFloatingHeaderMeasured,
                              child: topSticky.child,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}

/// 通用 Sticky 分类栏 Sliver（样例 `.page-head.sticky` / `.cat-sticky`）。
///
/// 吸顶时铺满全宽（忽略内容区左右 padding，实现 `inset: 0 -100vw` 全出血磨砂），
/// 外层严格包裹 [ClipRect] 再套独立 [BackdropFilter]（blur: 26, sat: 1.4），
/// 并自测量真实高度驱动 [SliverPersistentHeader]，防止窄窗口换行时触发 RenderFlex 溢出。
class DesktopStickySliver extends StatefulWidget {
  const DesktopStickySliver({
    required this.child,
    this.minHeight,
    this.maxHeight,
    super.key,
  });

  final Widget child;
  final double? minHeight;
  final double? maxHeight;

  @override
  State<DesktopStickySliver> createState() => _DesktopStickySliverState();
}

class _DesktopStickySliverState extends State<DesktopStickySliver> {
  static const int _maxOscillationPasses = 6;

  double? _measuredHeight;
  double? _previousHeight;
  int _oscillationPasses = 0;

  @override
  void didUpdateWidget(DesktopStickySliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minHeight != widget.minHeight ||
        oldWidget.maxHeight != widget.maxHeight) {
      _oscillationPasses = 0;
    }
  }

  void _onChildSizeChanged(Size size) {
    final next = size.height;
    if (next <= 0 || !next.isFinite) {
      return;
    }
    if (_measuredHeight != null && (_measuredHeight! - next).abs() <= 1.0) {
      return;
    }
    // 仅拦截同一轮相邻值来回抖动，不再把生命周期总测量次数封死在 8 次，
    // 避免用户多次切换筛选条件后吸顶栏高度永久冻结。
    final oscillating =
        _previousHeight != null && (_previousHeight! - next).abs() <= 1.0;
    if (oscillating) {
      if (_oscillationPasses >= _maxOscillationPasses) {
        return;
      }
      _oscillationPasses += 1;
    } else {
      _oscillationPasses = 0;
    }
    _previousHeight = _measuredHeight;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _measuredHeight = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final resolvedMin = widget.minHeight ?? _measuredHeight ?? 68.0;
    final resolvedMax = math.max(
      resolvedMin,
      widget.maxHeight ?? _measuredHeight ?? resolvedMin,
    );
    return SliverPersistentHeader(
      pinned: true,
      delegate: _DesktopStickySliverDelegate(
        minExtent: resolvedMin,
        maxExtent: resolvedMax,
        child: widget.child,
        onMeasured:
            widget.minHeight != null && widget.maxHeight != null
                ? null
                : _onChildSizeChanged,
      ),
    );
  }
}

class _DesktopStickySliverDelegate extends SliverPersistentHeaderDelegate {
  _DesktopStickySliverDelegate({
    required this.minExtent,
    required this.maxExtent,
    required this.child,
    this.onMeasured,
  });

  @override
  final double minExtent;

  @override
  final double maxExtent;

  final Widget child;
  final ValueChanged<Size>? onMeasured;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final stuck = shrinkOffset > 0.5 || overlapsContent;
    final windowWidth = MediaQuery.sizeOf(context).width;
    final targetMaxWidth = _desktopResolvedPageMaxWidth(
      context,
      DesktopMetrics.pageMaxWidth,
    );
    final duration = MotionToken.reduced(
      context,
      const Duration(milliseconds: 250),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: targetMaxWidth),
      duration: DesktopMotion.of(context, DesktopMotion.sidebar),
      curve: DesktopMotion.ease,
      builder:
          (context, animatedMaxWidth, _) => LayoutBuilder(
            builder: (context, constraints) {
              final containerWidth =
                  constraints.hasBoundedWidth
                      ? constraints.maxWidth
                      : windowWidth;
              final sideInset = _desktopContentSideInset(
                containerWidth,
                windowWidth: windowWidth,
                maxWidth: animatedMaxWidth,
              );
              Widget content = Padding(
                padding: EdgeInsets.symmetric(horizontal: sideInset),
                child: child,
              );
              if (onMeasured != null) {
                content = _StickyMeasureSize(
                  onChange: onMeasured!,
                  child: content,
                );
              }
              return Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: IgnorePointer(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: stuck ? 1.0 : 0.0),
                          duration: duration,
                          curve: DesktopMotion.ease,
                          builder: (context, opacity, _) {
                            if (opacity <= 0.01) {
                              return const SizedBox.shrink();
                            }
                            final t = opacity.clamp(0.0, 1.0);
                            final backdropActive =
                                DesktopShellScope.isBackdropActive(context);
                            final useLightInk =
                                DesktopShellScope.resolvedBackdropInkIsLight(
                                  context,
                                  isDarkTheme: skin.isDark,
                                  topZone: true,
                                );
                            if (solidSurface || !backdropActive) {
                              return DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: const [0.0, 0.82, 1.0],
                                    colors: [
                                      skin.bg.withValues(alpha: t),
                                      skin.bg.withValues(alpha: 0.94 * t),
                                      skin.bg.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              );
                            }
                            // 吸顶过渡采用与壁纸明暗同源的无边界羽化渐变，
                            // 彻底移除浅色模式暗壁纸下的硬边灰白贴条与整宽模糊开销。
                            final veilColor =
                                useLightInk
                                    ? DesktopPalette.backdropDimDark
                                    : DesktopPalette.backdropDimLight;
                            final topAlpha = (useLightInk ? 0.44 : 0.62) * t;
                            return DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [0.0, 0.72, 1.0],
                                  colors: [
                                    veilColor.withValues(alpha: topAlpha),
                                    veilColor.withValues(
                                      alpha: topAlpha * 0.55,
                                    ),
                                    veilColor.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  // 顶对齐确保内容行增减高度时上排控件基准线零跳动；
                  // 外包不可滚容器保证首帧测量未完成或窄窗换行时绝不触发 RenderFlex overflow。
                  Align(
                    alignment: Alignment.topLeft,
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: content,
                    ),
                  ),
                ],
              );
            },
          ),
    );
  }

  @override
  bool shouldRebuild(covariant _DesktopStickySliverDelegate oldDelegate) {
    return oldDelegate.minExtent != minExtent ||
        oldDelegate.maxExtent != maxExtent ||
        oldDelegate.child != child;
  }
}

class _StickyMeasureSize extends SingleChildRenderObjectWidget {
  const _StickyMeasureSize({required this.onChange, required super.child});

  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderStickyMeasureSize(onChange);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderStickyMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class _RenderStickyMeasureSize extends RenderProxyBox {
  _RenderStickyMeasureSize(this.onChange);

  ValueChanged<Size> onChange;
  Size? _lastSize;

  @override
  void performLayout() {
    super.performLayout();
    final current = child?.size;
    if (current != null && current != _lastSize) {
      _lastSize = current;
      onChange(current);
    }
  }
}

/// 样例 `.page-head`：衬线主标题（可选内联计数 / 前导返回）+ 右侧分段与工具动作区。
class DesktopPageHead extends StatelessWidget {
  const DesktopPageHead({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.countLabel,
    this.leading,
    this.actions = const <Widget>[],
    this.secondaryActions = const <Widget>[],
    this.actionsRightAlignedWhenWrapped = false,
    this.sticky = false,
    super.key,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;

  /// 主标题右侧同行弱化计数（如 `24`、`6 本`），取代标题上方杂乱眉标。
  final String? countLabel;

  /// 二级视图前导控件（如紧凑返回钮）。
  final Widget? leading;

  /// 主导航/核心右侧控件（如 `DesktopSeg`）。
  final List<Widget> actions;

  /// 工具类次级动作（如「导入」「选择」），与 [actions] 自动拉开视觉分组间距。
  final List<Widget> secondaryActions;
  final bool actionsRightAlignedWhenWrapped;
  final bool sticky;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context, topZone: true);
    final titleRow = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (leading != null) ...[
          Baseline(
            baseline: 26,
            baselineType: TextBaseline.alphabetic,
            child: leading!,
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.pageTitle(
              tone.text,
            ).copyWith(shadows: tone.textShadows),
          ),
        ),
        if (countLabel != null && countLabel!.trim().isNotEmpty) ...[
          const SizedBox(width: 10),
          Text(
            countLabel!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.dense(tone.text3).copyWith(
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
              shadows: tone.textShadows,
            ),
          ),
        ],
      ],
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (eyebrow != null)
          Text(
            eyebrow!.toUpperCase(),
            style: DesktopType.eyebrow(
              tone.text3,
            ).copyWith(shadows: tone.textShadows),
          ),
        Padding(
          padding: EdgeInsets.only(top: eyebrow != null ? 4 : 0),
          child: titleRow,
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              subtitle!,
              style: DesktopType.body(
                tone.text2,
              ).copyWith(shadows: tone.textShadows),
            ),
          ),
      ],
    );

    final hasRight = actions.isNotEmpty || secondaryActions.isNotEmpty;
    final rightItems = <Widget>[
      ...actions,
      if (actions.isNotEmpty && secondaryActions.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Container(width: 1, height: 18, color: tone.hairline),
        ),
      ...secondaryActions,
    ];

    return Padding(
      padding:
          sticky
              ? const EdgeInsets.fromLTRB(0, 6, 0, 14)
              : const EdgeInsets.only(top: 6, bottom: 22),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!hasRight || !actionsRightAlignedWhenWrapped) {
            return SizedBox(
              width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 20,
                runSpacing: 12,
                children: [
                  heading,
                  if (hasRight)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: rightItems,
                    ),
                ],
              ),
            );
          }

          if (constraints.maxWidth < DesktopMetrics.pageHeadSplitBreakpoint) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading,
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: rightItems,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: heading),
              const SizedBox(width: 20),
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: (constraints.maxWidth - 180).clamp(
                      160.0,
                      constraints.maxWidth,
                    ),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: rightItems,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 样例 `.sect` + `.sect-head`：区块标题与「查看全部」链接。
class DesktopSection extends StatelessWidget {
  const DesktopSection({
    required this.title,
    required this.child,
    this.eyebrow,
    this.actionLabel,
    this.onAction,
    this.compact = false,
    this.quiet = false,
    super.key,
  });

  final String title;
  final Widget child;
  final String? eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    final effectiveCompact =
        compact || DesktopPageWidthScope.isCompactDensity(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom:
            quiet
                ? (effectiveCompact
                    ? DesktopMetrics.sectionGapCompact
                    : DesktopMetrics.sectionGapQuiet)
                : effectiveCompact
                ? DesktopMetrics.sectionGapCompact
                : DesktopMetrics.sectionGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: quiet ? 17 : 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (eyebrow != null)
                        quiet
                            ? Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: Text(
                                eyebrow!.toUpperCase(),
                                style: DesktopType.quietEyebrow(
                                  tone.text3,
                                ).copyWith(shadows: tone.textShadows),
                              ),
                            )
                            : Text(
                              eyebrow!.toUpperCase(),
                              style: DesktopType.eyebrow(
                                tone.text3,
                              ).copyWith(shadows: tone.textShadows),
                            ),
                      Padding(
                        padding: EdgeInsets.only(top: quiet ? 0 : 2),
                        child: Text(
                          title,
                          style: (quiet
                                  ? DesktopType.quietSectionTitle(tone.text)
                                  : DesktopType.sectionTitle(tone.text))
                              .copyWith(shadows: tone.textShadows),
                        ),
                      ),
                    ],
                  ),
                ),
                if (actionLabel != null)
                  DesktopLink(
                    label: actionLabel!,
                    onPressed: onAction,
                    quiet: quiet,
                    color: quiet ? tone.text2 : tone.accent,
                    shadows: tone.textShadows,
                  ),
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// 样例 `.link`：强调色文字 + 右尖括号（`quiet` 档用于首页弱化次级链接）。
class DesktopLink extends StatelessWidget {
  const DesktopLink({
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing = true,
    this.quiet = false,
    this.color,
    this.shadows,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool trailing;
  final bool quiet;
  final Color? color;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    final fg = color ?? (quiet ? tone.text2 : tone.accent);
    final effectiveShadows =
        shadows ?? (color == null ? tone.textShadows : null);
    return DesktopHover(
      enabled: onPressed != null,
      builder:
          (context, hovered) => GestureDetector(
            onTap: onPressed,
            behavior: HitTestBehavior.opaque,
            child: Opacity(
              opacity: hovered ? 0.75 : 1,
              alwaysIncludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: quiet ? 12 : 13, color: fg),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: (quiet
                                ? DesktopType.quietLink(fg)
                                : DesktopType.link(fg))
                            .copyWith(shadows: effectiveShadows),
                      ),
                    ),
                    if (trailing)
                      Icon(
                        DesktopIcons.chevron,
                        size: quiet ? 13 : 14,
                        color: fg,
                      ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// 样例 `.card`（`quiet.css:88`）：默认采用哑光面板底色，仅在壁纸在场时启用玻璃模糊。
class DesktopCard extends StatelessWidget {
  const DesktopCard({
    required this.child,
    this.title,
    this.action,
    this.padding = const EdgeInsets.fromLTRB(24, 22, 24, 22),
    super.key,
  });

  final Widget child;
  final String? title;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);
    Widget inner = Container(
      decoration: skin.cardDecorationFor(
        solid: solidSurface,
        backdropActive: backdropActive,
        borderRadius: radius,
      ),
      child: DesktopSurfaceContext(
        onCardSurface: true,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title!,
                            style: DesktopType.cardTitle(skin.text),
                          ),
                        ),
                        if (action != null) action!,
                      ],
                    ),
                  ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
    if (backdropActive && !solidSurface) {
      inner = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          filterConfig: ImageFilterConfig(
            desktopGlassFilter(blur: 22, saturation: skin.isDark ? 1.3 : 1.36),
          ),
          child: RepaintBoundary(child: inner),
        ),
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: inner);
  }
}

/// 样例 `.mini-prog`：4px 进度条，右侧百分比小字。
class DesktopProgress extends StatelessWidget {
  const DesktopProgress({
    required this.fraction,
    this.label,
    this.large = false,
    this.color,
    this.darkStage = false,
    super.key,
  });

  final double fraction;
  final String? label;
  final bool large;
  final Color? color;

  /// 置于恒暗舞台（如影视详情 Hero）上时强制高对比亮轨与亮字。
  final bool darkStage;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = darkStage ? null : DesktopCanvasTextTone.of(context);
    final trackColor =
        darkStage ? Colors.white.withValues(alpha: 0.22) : tone!.hairline;
    final fillColor = color ?? (darkStage ? skin.brightAccent : tone!.accent);
    final labelColor =
        darkStage ? Colors.white.withValues(alpha: 0.82) : tone!.text3;
    final clamped = fraction.clamp(0.0, 1.0);
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: large ? 6 : 4,
        child: Stack(
          children: [
            ColoredBox(color: trackColor),
            FractionallySizedBox(
              widthFactor: clamped,
              child: ColoredBox(color: fillColor),
            ),
          ],
        ),
      ),
    );
    if (label == null) {
      return bar;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        bar,
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            label!,
            style: DesktopType.micro(
              labelColor,
            ).copyWith(shadows: tone?.textShadows),
          ),
        ),
      ],
    );
  }
}

/// 样例 `.kv`：左标签右值的两列定义表。
class DesktopKeyValues extends StatelessWidget {
  const DesktopKeyValues({
    required this.entries,
    this.alignValuesRight = true,
    super.key,
  });

  final List<MapEntry<String, String>> entries;
  final bool alignValuesRight;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 132),
                    child: Text(
                      entry.key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.dense(skin.text3),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      entry.value,
                      textAlign:
                          alignValuesRight ? TextAlign.right : TextAlign.left,
                      style: DesktopType.dense(skin.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 样例 `.empty`（`polish.css:235-240`）：圆形光晕章 + 标题/说明分层 + soft 按钮动作 + 450ms 入场。
class DesktopEmpty extends StatelessWidget {
  const DesktopEmpty({
    required this.message,
    this.icon = DesktopIcons.info,
    this.description,
    this.actionLabel,
    this.onAction,
    this.large = false,
    this.small = false,
    this.darkStage = false,
    super.key,
  });

  final String message;
  final IconData icon;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 整页级空态（样例 `.empty.big`：`padding 90px 20px`）。
  final bool large;

  /// 面板内嵌空态（样例 `.empty-sm`：`padding 24px 16px`，图标 18 + 11）。
  final bool small;

  /// 沉浸暗舞台（如 Now Playing 歌词/队列空态）保持亮字高对比。
  final bool darkStage;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = darkStage ? null : DesktopCanvasTextTone.of(context);
    final accent = darkStage ? skin.brightAccent : tone!.accent;
    final compact = small && !large;
    final titleColor = darkStage ? skin.onStage : tone!.text;
    final bodyColor = darkStage ? skin.onStageWash(0.62) : tone!.text3;
    final shadows = tone?.textShadows;
    final padding =
        large
            ? const EdgeInsets.symmetric(vertical: 90, horizontal: 20)
            : compact
            ? const EdgeInsets.symmetric(vertical: 24, horizontal: 16)
            : const EdgeInsets.symmetric(vertical: 44, horizontal: 24);
    final iconSize = compact ? 18.0 : 24.0;
    final iconPadding = compact ? 11.0 : 16.0;
    return DesktopRise(
      duration: DesktopMotion.modal,
      child: Semantics(
        container: true,
        liveRegion: true,
        label: message,
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.only(bottom: compact ? 6 : 10),
                child: Container(
                  padding: EdgeInsets.all(iconPadding),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.4, -0.5),
                      radius: 1.03,
                      colors: [
                        accent.withValues(alpha: 0.22),
                        accent.withValues(alpha: 0.08),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.06),
                        blurRadius: 0,
                        spreadRadius: 7,
                      ),
                    ],
                  ),
                  foregroundDecoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withValues(alpha: 0.22)),
                  ),
                  child: Icon(icon, size: iconSize, color: accent),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: DesktopType.medium(
                    titleColor,
                  ).copyWith(fontWeight: FontWeight.w600, shadows: shadows),
                ),
              ),
              if (description != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      description!,
                      textAlign: TextAlign.center,
                      style: DesktopType.dense(
                        bodyColor,
                      ).copyWith(height: 1.55, shadows: shadows),
                    ),
                  ),
                ),
              if (actionLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: DesktopButton(
                    label: actionLabel!,
                    variant:
                        darkStage
                            ? DesktopButtonVariant.glass
                            : DesktopButtonVariant.soft,
                    onPressed: onAction,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageShimmer extends StatefulWidget {
  const _ImageShimmer({required this.borderRadius});

  final BorderRadius? borderRadius;

  @override
  State<_ImageShimmer> createState() => _ImageShimmerState();
}

class _ImageShimmerState extends State<_ImageShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.imageShimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final base = skin.raise2;
    // 样例 `polish.css:204`：100deg 扫光，中段提亮 12%。
    final highlight = Color.lerp(base, skin.text, 0.12)!;
    final radius = widget.borderRadius ?? BorderRadius.zero;
    return AnimatedBuilder(
      animation: _controller,
      builder:
          (context, _) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment(-1.6 + _controller.value * 3.2, -0.2),
                end: Alignment(-0.6 + _controller.value * 3.2, 0.2),
                colors: [base, highlight, base],
              ),
            ),
          ),
    );
  }
}

/// 解码完成后的柔滑淡入（纯图层合成 FadeTransition，避免 Windows 上 20+ 封面并发
/// 跑 900ms 逐帧 ImageFilter.blur 导致切页掉帧与卡顿）。
class _ImageFadeIn extends StatefulWidget {
  const _ImageFadeIn({required this.child});

  final Widget child;

  @override
  State<_ImageFadeIn> createState() => _ImageFadeInState();
}

class _ImageFadeInState extends State<_ImageFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.routeFade,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: DesktopMotion.ease,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
      return;
    }
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.value >= 1) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      alwaysIncludeSemantics: true,
      child: widget.child,
    );
  }
}

/// 图片与悬停抬升：从 `desktop_surfaces.dart` 拆出，保持单文件行数预算。
/// 样例 `.img`：加载期为微光底，解码后 600ms 淡入；失败保留底面不露破图。
class DesktopImage extends StatelessWidget {
  const DesktopImage({
    required this.url,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.cacheWidth,
    this.fallbackIcon,
    super.key,
  });

  final String? url;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  /// 缩略图场景按显示尺寸限制解码宽度；null 保持原图解码（全屏查看器用）。
  final int? cacheWidth;
  final IconData? fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final placeholder = _ImageShimmer(borderRadius: borderRadius);
    final skin = DesktopSkin.of(context);
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [skin.raise3, skin.raise],
        ),
      ),
      child:
          fallbackIcon == null
              ? null
              : Center(child: Icon(fallbackIcon, size: 28, color: skin.text3)),
    );
    Widget content = fallback;
    final source = url;
    if (source != null && source.isNotEmpty) {
      content = Image.network(
        source,
        fit: fit,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        cacheWidth: cacheWidth,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) {
            return child;
          }
          if (frame != null) {
            return _ImageFadeIn(child: child);
          }
          return placeholder;
        },
        loadingBuilder:
            (context, child, progress) =>
                progress == null ? child : placeholder,
        errorBuilder: (context, error, stack) => fallback,
      );
    }
    if (borderRadius != null) {
      content = ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}

/// 图片加载期的微光底（样例 `.img:not(.ok){animation:shimmer 1.8s}`）。
class DesktopHoverLift extends StatelessWidget {
  const DesktopHoverLift({
    required this.child,
    this.onTap,
    this.onSecondaryTap,
    this.lift = 4,
    this.tooltip,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final double lift;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    Widget content = DesktopHover(
      enabled: onTap != null,
      builder:
          (context, hovered) => TweenAnimationBuilder<double>(
            tween: Tween<double>(end: hovered ? -lift : 0),
            duration: MotionToken.reduced(context, DesktopMotion.lift),
            curve: DesktopMotion.spring,
            builder:
                (context, dy, child) =>
                    Transform.translate(offset: Offset(0, dy), child: child),
            child: child,
          ),
    );
    content = GestureDetector(
      onTap: onTap,
      onSecondaryTap: onSecondaryTap,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
    if (tooltip != null) {
      content = Tooltip(message: tooltip!, child: content);
    }
    return content;
  }
}
