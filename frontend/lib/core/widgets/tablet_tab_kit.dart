import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

/// 平板统一分段/筛选单项数据（支持可选计数徽标与危险态语义）。
@immutable
class TabletTabItem {
  const TabletTabItem({required this.label, this.count, this.danger = false});

  final String label;
  final int? count;
  final bool danger;
}

/// 平板统一分段导航栏（对标桌面 `DesktopSeg`，支持 Glass / Solid × 亮暗 × 壁纸 / 卡片内 / 沉浸暗舞台五态材质）。
///
/// 几何对齐平板触控比例（外槽 r=13、内衬 3.5px、滑块 r=9.5、高 38/34px），
/// 彻底告别刺眼纯黑白反色药丸，并提供平滑弹簧滑块、悬停提亮、按压微缩与横向溢出发光羽化。
class TabletSegmentedTabs extends StatefulWidget {
  const TabletSegmentedTabs({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.compact = false,
    this.onDarkStage = false,
    this.onCardSurfaceOverride,
    super.key,
  });

  final List<TabletTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool compact;
  final bool onDarkStage;
  final bool? onCardSurfaceOverride;

  @override
  State<TabletSegmentedTabs> createState() => _TabletSegmentedTabsState();
}

class _TabletSegmentedTabsState extends State<TabletSegmentedTabs> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollSelectedIntoCenter(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant TabletSegmentedTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.items.length != widget.items.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollSelectedIntoCenter(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  double _measure(
    BuildContext context,
    String text,
    double fontSize,
    FontWeight weight,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(
          context,
        ).style.copyWith(fontSize: fontSize, fontWeight: weight),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  ({List<double> lefts, List<double> widths, double totalWidth}) _layoutMetrics(
    BuildContext context,
  ) {
    final fontSize =
        widget.compact ? AppTypography.labelSmall : AppTypography.bodySmall;
    final horizontalPad = widget.compact ? 24.0 : 30.0;
    final minWidth = widget.compact ? 54.0 : 64.0;
    const gap = 2.0;

    final widths = <double>[];
    for (final item in widget.items) {
      var w =
          _measure(context, item.label, fontSize, FontWeight.w600) +
          horizontalPad;
      if (item.count != null) {
        w +=
            6 +
            14 +
            _measure(
              context,
              '${item.count}',
              AppTypography.labelNano,
              FontWeight.w700,
            );
      }
      widths.add(math.max(minWidth, w + 4));
    }
    final lefts = <double>[];
    var cursor = 0.0;
    for (var i = 0; i < widths.length; i++) {
      lefts.add(cursor);
      cursor += widths[i] + (i == widths.length - 1 ? 0.0 : gap);
    }
    return (lefts: lefts, widths: widths, totalWidth: cursor);
  }

  void _scrollSelectedIntoCenter({required bool animate}) {
    if (!mounted || !_scrollController.hasClients || widget.items.isEmpty) {
      return;
    }
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 1.0) return;
    final metrics = _layoutMetrics(context);
    final safeIdx = widget.selectedIndex.clamp(0, widget.items.length - 1);
    final centerX = 3.5 + metrics.lefts[safeIdx] + metrics.widths[safeIdx] / 2;
    final target = (centerX - position.viewportDimension / 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 1.0) return;
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (!animate || duration == Duration.zero) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: duration,
        curve: MobileLayoutTokens.motionCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final surface = tb.controlSurface(
      context,
      onCardSurfaceOverride: widget.onCardSurfaceOverride,
      onDarkStage: widget.onDarkStage,
    );
    final outerRadius = BorderRadius.circular(widget.compact ? 11.0 : 13.0);
    final innerRadius = BorderRadius.circular(widget.compact ? 8.0 : 9.5);
    final trackPad = widget.compact ? 3.0 : 3.5;
    final innerHeight = widget.compact ? 32.0 : 38.0;
    final labelSize =
        widget.compact ? AppTypography.labelSmall : AppTypography.bodySmall;
    const gap = 2.0;

    final metrics = _layoutMetrics(context);
    final safeIdx = widget.selectedIndex.clamp(0, widget.items.length - 1);
    final activeItem = widget.items[safeIdx];
    final useDanger = activeItem.danger && (activeItem.count ?? 0) > 0;
    final slideDuration = MotionToken.reduced(
      context,
      widget.compact ? MotionToken.pageSwitch : MotionToken.tabletRailGlider,
    );
    final slideCurve = MotionToken.tabletRailCurve;

    final trackBody = Container(
      padding: EdgeInsets.all(trackPad),
      decoration: BoxDecoration(
        color: surface.trackFill,
        borderRadius: outerRadius,
        border: Border.all(color: surface.trackBorder),
      ),
      child: SizedBox(
        width: metrics.totalWidth,
        height: innerHeight,
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: slideDuration,
              curve: slideCurve,
              left: metrics.lefts[safeIdx],
              top: 0,
              width: metrics.widths[safeIdx],
              height: innerHeight,
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: slideDuration,
                  curve: slideCurve,
                  decoration: BoxDecoration(
                    color: useDanger ? env.statusDanger : surface.indicatorFill,
                    borderRadius: innerRadius,
                    border:
                        surface.indicatorTopHighlight != null && !useDanger
                            ? Border(
                              top: BorderSide(
                                color: surface.indicatorTopHighlight!,
                              ),
                            )
                            : null,
                    boxShadow: surface.indicatorShadows,
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.items.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  _TabletSegButton(
                    item: widget.items[i],
                    width: metrics.widths[i],
                    height: innerHeight,
                    radius: innerRadius,
                    labelSize: labelSize,
                    active: i == safeIdx,
                    surface: surface,
                    dangerColor: env.statusDanger,
                    duration: slideDuration,
                    curve: slideCurve,
                    onTap: () {
                      if (i == safeIdx) return;
                      OmniHaptic.select();
                      widget.onSelected(i);
                    },
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );

    final scrollable = SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: ClipRRect(
        borderRadius: outerRadius,
        child:
            surface.useBlur
                ? MobileEnvBlur(
                  sigma: tb.blurSigma,
                  saturation: tb.blurSaturation,
                  child: trackBody,
                )
                : trackBody,
      ),
    );

    return Semantics(
      container: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: _HorizontalOverflowFade(
          controller: _scrollController,
          child: scrollable,
        ),
      ),
    );
  }
}

class _TabletSegButton extends StatefulWidget {
  const _TabletSegButton({
    required this.item,
    required this.width,
    required this.height,
    required this.radius,
    required this.labelSize,
    required this.active,
    required this.surface,
    required this.dangerColor,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final TabletTabItem item;
  final double width;
  final double height;
  final BorderRadius radius;
  final double labelSize;
  final bool active;
  final TabletControlSurface surface;
  final Color dangerColor;
  final Duration duration;
  final Curve curve;
  final VoidCallback onTap;

  @override
  State<_TabletSegButton> createState() => _TabletSegButtonState();
}

class _TabletSegButtonState extends State<_TabletSegButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDanger = widget.item.danger && (widget.item.count ?? 0) > 0;
    final fg =
        widget.active
            ? (isDanger
                ? TabletV2Tokens.photoWindowInk
                : widget.surface.activeInk)
            : (isDanger
                ? widget.dangerColor
                : (_hovered
                    ? widget.surface.activeInk
                    : widget.surface.idleInk));
    final pressDuration = MotionToken.reduced(context, MotionToken.fast);
    return Semantics(
      button: true,
      selected: widget.active,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1.0,
            duration: pressDuration,
            curve: MotionToken.curve,
            child: AnimatedContainer(
              duration: pressDuration,
              width: widget.width,
              height: widget.height,
              decoration: BoxDecoration(
                color:
                    !widget.active && _hovered
                        ? widget.surface.hoverFill
                        : Colors.transparent,
                borderRadius: widget.radius,
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: widget.duration,
                    curve: widget.curve,
                    style: TextStyle(
                      color: fg,
                      fontSize: widget.labelSize,
                      fontWeight:
                          widget.active ? FontWeight.w600 : FontWeight.w500,
                      shadows: widget.surface.textShadows,
                    ),
                    child: Text(widget.item.label, maxLines: 1),
                  ),
                  if (widget.item.count != null) ...[
                    const SizedBox(width: 6),
                    AnimatedContainer(
                      duration: widget.duration,
                      curve: widget.curve,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color:
                            widget.active
                                ? (isDanger
                                    ? TabletV2Tokens.photoWindowInk.withValues(
                                      alpha: 0.22,
                                    )
                                    : widget.surface.badgeActiveFill)
                                : (isDanger
                                    ? widget.dangerColor.withValues(alpha: 0.14)
                                    : widget.surface.badgeIdleFill),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: AnimatedDefaultTextStyle(
                        duration: widget.duration,
                        curve: widget.curve,
                        style: TextStyle(
                          color:
                              widget.active
                                  ? fg
                                  : (isDanger
                                      ? widget.dangerColor
                                      : widget.surface.badgeIdleInk),
                          fontSize: AppTypography.labelNano,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        child: Text('${widget.item.count}', maxLines: 1),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 平板统一二级轻筛选胶囊行（对标桌面 `DesktopChipButton(soft: true)`）。
///
/// 无笨重外槽、自动消费当前主题强调色（Sage / Mist / Copper / Iris）与五态材质，
/// 彻底避免“工具栏卡片里再套一层圆角滑块槽”的双层视觉噪声。
class TabletFilterChipRow extends StatelessWidget {
  const TabletFilterChipRow({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.onDarkStage = false,
    this.onCardSurfaceOverride,
    this.spacing = 8,
    super.key,
  });

  final List<TabletTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool onDarkStage;
  final bool? onCardSurfaceOverride;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final safeIdx = selectedIndex.clamp(0, items.length - 1);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            TabletFilterChip(
              label: items[i].label,
              count: items[i].count,
              danger: items[i].danger,
              selected: i == safeIdx,
              onDarkStage: onDarkStage,
              onCardSurfaceOverride: onCardSurfaceOverride,
              onTap: () {
                if (i == safeIdx) return;
                OmniHaptic.select();
                onSelected(i);
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// 单枚平板轻筛选/开关胶囊（对标桌面 `DesktopChipButton(soft: true)`）。
class TabletFilterChip extends StatefulWidget {
  const TabletFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.danger = false,
    this.icon,
    this.onDarkStage = false,
    this.onCardSurfaceOverride,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool danger;
  final Widget? icon;
  final bool onDarkStage;
  final bool? onCardSurfaceOverride;

  @override
  State<TabletFilterChip> createState() => _TabletFilterChipState();
}

class _TabletFilterChipState extends State<TabletFilterChip> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tb = TabletV2Tokens.of(context);
    final env = context.env;
    final surface = tb.controlSurface(
      context,
      onCardSurfaceOverride: widget.onCardSurfaceOverride,
      onDarkStage: widget.onDarkStage,
    );
    final isDanger = widget.danger && (widget.count ?? 1) > 0;
    final duration = MotionToken.reduced(context, MotionToken.fast);
    final bg =
        widget.selected
            ? (isDanger
                ? env.statusDanger.withValues(alpha: 0.18)
                : surface.chipActiveFill)
            : (_hovered ? surface.hoverFill : surface.chipIdleFill);
    final border =
        widget.selected
            ? (isDanger
                ? env.statusDanger.withValues(alpha: 0.52)
                : surface.chipActiveBorder)
            : surface.chipIdleBorder;
    final fg =
        widget.selected
            ? (isDanger ? env.statusDanger : surface.chipActiveInk)
            : (isDanger
                ? env.statusDanger
                : (_hovered ? surface.activeInk : surface.chipIdleInk));
    final radius = BorderRadius.circular(999);

    final chipBody = AnimatedContainer(
      duration: duration,
      curve: MotionToken.curve,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: border),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[
            IconTheme(
              data: IconThemeData(size: 14, color: fg),
              child: widget.icon!,
            ),
            const SizedBox(width: 6),
          ],
          AnimatedDefaultTextStyle(
            duration: duration,
            curve: MotionToken.curve,
            style: TextStyle(
              color: fg,
              fontSize: AppTypography.labelSmall,
              fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              shadows: widget.selected ? null : surface.textShadows,
            ),
            child: Text(widget.label, maxLines: 1),
          ),
          if (widget.count != null) ...[
            const SizedBox(width: 6),
            Text(
              '${widget.count}',
              style: TextStyle(
                color: fg.withValues(alpha: widget.selected ? 0.85 : 0.72),
                fontSize: AppTypography.labelNano,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );

    final clipped = ClipRRect(
      borderRadius: radius,
      child:
          surface.useBlur && !widget.selected
              ? MobileEnvBlur(
                sigma: tb.blurSigma,
                saturation: tb.blurSaturation,
                child: chipBody,
              )
              : chipBody,
    );

    return Semantics(
      button: true,
      selected: widget.selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.965 : 1.0,
            duration: duration,
            curve: MotionToken.curve,
            child: clipped,
          ),
        ),
      ),
    );
  }
}

/// 平板吸顶/浮动 Tab 栏 Sliver（参考桌面 `DesktopStickySliver`）：
/// 静止态全透明融入壁纸，滚出顶部后平滑切入 Glass 柔雾或 Solid 实底，并向内部注入 `onCardSurface: true`。
class TabletFloatingTabBarSliver extends StatelessWidget {
  const TabletFloatingTabBarSliver({
    required this.child,
    this.height = 56,
    this.floating = true,
    this.pinned = false,
    super.key,
  });

  final Widget child;
  final double height;
  final bool floating;
  final bool pinned;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      floating: floating,
      pinned: pinned,
      delegate: _TabletStickyTabBarDelegate(extent: height, child: child),
    );
  }
}

class _TabletStickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _TabletStickyTabBarDelegate({
    required this.extent,
    required this.child,
  });

  final double extent;
  final Widget child;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final tb = TabletV2Tokens.of(context);
    final stuck = shrinkOffset > 1.0 || overlapsContent;
    final disableBlur = tb.isSolid || LowPerfScope.disablesBlur(context);
    final duration = MotionToken.reduced(context, MotionToken.fast);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: stuck ? 1.0 : 0.0),
              duration: duration,
              curve: MotionToken.curve,
              builder: (context, t, _) {
                if (t <= 0.01) return const SizedBox.shrink();
                final bar = DecoratedBox(
                  decoration: tb.stickyBarDecoration(opacity: t),
                );
                if (disableBlur) return bar;
                return Opacity(
                  opacity: t,
                  alwaysIncludeSemantics: true,
                  child: ClipRect(
                    child: MobileEnvBlur(
                      sigma: 20,
                      saturation: tb.blurSaturation,
                      child: DecoratedBox(
                        decoration: tb.stickyBarDecoration(opacity: 1.0),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TabletSurfaceContext(onCardSurface: stuck, child: child),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant _TabletStickyTabBarDelegate oldDelegate) {
    return oldDelegate.extent != extent || oldDelegate.child != child;
  }
}

/// 横向滚动溢出时的左右柔和羽化边缘提示，避免 Tab 栏看起来被硬裁断。
class _HorizontalOverflowFade extends StatefulWidget {
  const _HorizontalOverflowFade({
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  State<_HorizontalOverflowFade> createState() =>
      _HorizontalOverflowFadeState();
}

class _HorizontalOverflowFadeState extends State<_HorizontalOverflowFade> {
  bool _fadeLeft = false;
  bool _fadeRight = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didUpdateWidget(covariant _HorizontalOverflowFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (!mounted || !widget.controller.hasClients) return;
    final pos = widget.controller.position;
    final nextLeft = pos.pixels > 2.0;
    final nextRight = pos.maxScrollExtent - pos.pixels > 2.0;
    if (nextLeft != _fadeLeft || nextRight != _fadeRight) {
      setState(() {
        _fadeLeft = nextLeft;
        _fadeRight = nextRight;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_fadeLeft && !_fadeRight) {
      return widget.child;
    }
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final w = bounds.width;
        if (w <= 0) {
          return const LinearGradient(
            colors: <Color>[Colors.black, Colors.black],
          ).createShader(bounds);
        }
        final fadeFrac = (22.0 / w).clamp(0.02, 0.16);
        return LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: <double>[
            0.0,
            _fadeLeft ? fadeFrac : 0.0,
            _fadeRight ? 1.0 - fadeFrac : 1.0,
            1.0,
          ],
          colors: <Color>[
            _fadeLeft ? Colors.transparent : Colors.black,
            Colors.black,
            Colors.black,
            _fadeRight ? Colors.transparent : Colors.black,
          ],
        ).createShader(bounds);
      },
      child: widget.child,
    );
  }
}
