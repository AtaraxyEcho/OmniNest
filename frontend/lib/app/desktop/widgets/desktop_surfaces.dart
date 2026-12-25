import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
part 'desktop_empty.dart';
part 'desktop_image_loading.dart';
part 'desktop_image.dart';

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
    required this.slivers,
    super.key,
  });

  final ScrollController? controller;
  final Key? scrollStorageKey;
  final double maxWidth;
  final double topPadding;
  final double bottomPadding;
  final List<Widget> slivers;

  @override
  State<DesktopSliverPage> createState() => _DesktopSliverPageState();
}

class _DesktopSliverPageState extends State<DesktopSliverPage> {
  ScrollController? _fallbackController;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _fallbackController = ScrollController();
    }
  }

  @override
  void didUpdateWidget(DesktopSliverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == null && widget.controller != null) {
      _fallbackController?.dispose();
      _fallbackController = null;
    } else if (oldWidget.controller != null && widget.controller == null) {
      _fallbackController ??= ScrollController();
    }
  }

  @override
  void dispose() {
    _fallbackController?.dispose();
    _fallbackController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveController = widget.controller ?? _fallbackController!;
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
              // 桌面端由 OmniNestScrollBehavior 统一挂载单一 Scrollbar，
              // 避免嵌套双 Scrollbar 争抢点击与拖拽导致滚动条乱跳。
              return RepaintBoundary(
                child: CustomScrollView(
                  key: widget.scrollStorageKey,
                  controller: effectiveController,
                  primary: false,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(700),
                  slivers: [
                    if (resolvedTopPadding > 0)
                      SliverToBoxAdapter(
                        child: SizedBox(height: resolvedTopPadding),
                      ),
                    for (final sliver in widget.slivers)
                      sliver is DesktopStickySliver
                          ? sliver
                          : SliverPadding(
                            padding: EdgeInsets.symmetric(
                              horizontal: sideInset,
                            ),
                            sliver: sliver,
                          ),
                    if (resolvedBottomPadding > 0)
                      SliverToBoxAdapter(
                        child: SizedBox(height: resolvedBottomPadding),
                      ),
                  ],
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
                            final barBox = DecoratedBox(
                              decoration: BoxDecoration(
                                // 对齐 surface.css:17：Solid 模式吸顶栏使用实底 var(--bg) 且不启用模糊；
                                // 浅色吸顶玻璃采用 68% 柔雾（与顶栏/侧栏同档），避免暗动态壁纸透黑。
                                color: skin.bg.withValues(
                                  alpha:
                                      (solidSurface
                                          ? 1.0
                                          : (skin.isDark ? 0.38 : 0.68)) *
                                      t,
                                ),
                                border: Border(
                                  bottom: BorderSide(
                                    color: skin.line.withValues(
                                      alpha: skin.line.a * t,
                                    ),
                                  ),
                                ),
                                boxShadow:
                                    skin.isDark
                                        ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.60 * t,
                                            ),
                                            blurRadius: 24,
                                            spreadRadius: -18,
                                            offset: const Offset(0, 12),
                                          ),
                                        ]
                                        : null,
                              ),
                            );
                            if (solidSurface) {
                              return barBox;
                            }
                            // 吸顶条横跨滚动视口上方：改用恒定单 Pass blur(22) + Opacity 淡入，
                            // 避免逐帧重建 ImageFilter.compose(blur+colorMatrix) 造成每帧双倍离屏模糊开销。
                            final fullBarBox = DecoratedBox(
                              decoration: BoxDecoration(
                                color: skin.bg.withValues(
                                  alpha: skin.isDark ? 0.42 : 0.72,
                                ),
                                border: Border(
                                  bottom: BorderSide(color: skin.line),
                                ),
                                boxShadow:
                                    skin.isDark
                                        ? [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.55,
                                            ),
                                            blurRadius: 20,
                                            spreadRadius: -16,
                                            offset: const Offset(0, 10),
                                          ),
                                        ]
                                        : null,
                              ),
                            );
                            return Opacity(
                              opacity: t,
                              alwaysIncludeSemantics: true,
                              child: ClipRect(
                                child: BackdropFilter.grouped(
                                  filterConfig: ImageFilterConfig(
                                    desktopGlassFilter(blur: 22),
                                  ),
                                  child: fullBarBox,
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
                      child: DesktopSurfaceContext(
                        // 吸顶条在浅/深主题各自铺设对应明暗磨砂底，内部控件锁定主题自身前景极性。
                        onCardSurface: stuck,
                        child: _DesktopStickyStuckScope(
                          onLightBar: stuck && !skin.isDark,
                          child: content,
                        ),
                      ),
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

/// 样例 `.page-head`：眉标 + 衬线大标题 + 副标题 + 右侧动作区。
class DesktopPageHead extends StatelessWidget {
  const DesktopPageHead({
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.actions = const <Widget>[],
    this.actionsRightAlignedWhenWrapped = false,
    this.sticky = false,
    super.key,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final List<Widget> actions;
  final bool actionsRightAlignedWhenWrapped;
  final bool sticky;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(
      context,
      topZone: true,
      onLightSurface: _DesktopStickyStuckScope.isOnLightBar(context),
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
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            title,
            style: DesktopType.pageTitle(
              tone.text,
            ).copyWith(shadows: tone.textShadows),
          ),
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

    return Padding(
      padding:
          sticky
              ? const EdgeInsets.fromLTRB(0, 10, 0, 16)
              : const EdgeInsets.only(top: 8, bottom: 26),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (actions.isEmpty || !actionsRightAlignedWhenWrapped) {
            return SizedBox(
              width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 20,
                runSpacing: 14,
                children: [
                  heading,
                  if (actions.isNotEmpty)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: actions,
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
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: actions,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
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
                    children: actions,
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

class _DesktopStickyStuckScope extends InheritedWidget {
  const _DesktopStickyStuckScope({
    required this.onLightBar,
    required super.child,
  });

  final bool onLightBar;

  static bool isOnLightBar(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<_DesktopStickyStuckScope>()
            ?.onLightBar ??
        false;
  }

  @override
  bool updateShouldNotify(_DesktopStickyStuckScope oldWidget) =>
      onLightBar != oldWidget.onLightBar;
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
