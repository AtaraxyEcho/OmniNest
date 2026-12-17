import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 桌面图表悬停气泡的水平对齐方式（用于边缘自动避让防裁切）。
enum DesktopChartTipAlign { left, center, right }

/// 根据柱索引与总数自动计算气泡边缘对齐：左右各 3 项自动贴边，中间居中。
DesktopChartTipAlign resolveDesktopChartTipAlign(int index, int count) {
  if (count <= 1) return DesktopChartTipAlign.center;
  if (count <= 6) {
    if (index == 0) return DesktopChartTipAlign.left;
    if (index == count - 1) return DesktopChartTipAlign.right;
    return DesktopChartTipAlign.center;
  }
  if (index < 3) return DesktopChartTipAlign.left;
  if (index >= count - 3) return DesktopChartTipAlign.right;
  return DesktopChartTipAlign.center;
}

/// 统一桌面图表悬停数据气泡：
/// 基于 `OverlayPortal` + `CompositedTransformFollower`，深色胶囊底 `#12161A` +
/// 8×8 菱形尖角 + 左右 3 项自动边缘对齐，不会被父级 `ClipRRect` 或滚动容器裁切。
class DesktopBarTipOverlay extends StatefulWidget {
  const DesktopBarTipOverlay({
    required this.visible,
    required this.child,
    this.title,
    this.value,
    this.subtitle,
    this.dotColor,
    this.align = DesktopChartTipAlign.center,
    super.key,
  });

  final bool visible;
  final Widget child;
  final String? title;
  final String? value;
  final String? subtitle;
  final Color? dotColor;
  final DesktopChartTipAlign align;

  @override
  State<DesktopBarTipOverlay> createState() => _DesktopBarTipOverlayState();
}

class _DesktopBarTipOverlayState extends State<DesktopBarTipOverlay> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _portalController = OverlayPortalController();

  bool get _hasContent =>
      (widget.title?.isNotEmpty ?? false) ||
      (widget.value?.isNotEmpty ?? false);

  void _syncPortalVisibility() {
    final shouldShow = widget.visible && _hasContent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nowShow = widget.visible && _hasContent;
      if (nowShow) {
        if (!_portalController.isShowing) {
          _portalController.show();
        }
      } else {
        if (_portalController.isShowing) {
          _portalController.hide();
        }
      }
    });
    if (!shouldShow && _portalController.isShowing) {
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.visible && _hasContent) {
      _syncPortalVisibility();
    }
  }

  @override
  void didUpdateWidget(DesktopBarTipOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible ||
        oldWidget.title != widget.title ||
        oldWidget.value != widget.value) {
      _syncPortalVisibility();
    }
  }

  @override
  Widget build(BuildContext context) {
    final targetAnchor = switch (widget.align) {
      DesktopChartTipAlign.left => Alignment.topLeft,
      DesktopChartTipAlign.center => Alignment.topCenter,
      DesktopChartTipAlign.right => Alignment.topRight,
    };
    final followerAnchor = switch (widget.align) {
      DesktopChartTipAlign.left => Alignment.bottomLeft,
      DesktopChartTipAlign.center => Alignment.bottomCenter,
      DesktopChartTipAlign.right => Alignment.bottomRight,
    };
    return OverlayPortal(
      controller: _portalController,
      overlayChildBuilder: (context) {
        final show = widget.visible && _hasContent;
        return Align(
          alignment: Alignment.topLeft,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child:
                  show
                      ? CompositedTransformFollower(
                        link: _layerLink,
                        showWhenUnlinked: false,
                        targetAnchor: targetAnchor,
                        followerAnchor: followerAnchor,
                        offset: const Offset(0, -8),
                        child: Material(
                          type: MaterialType.transparency,
                          child: _DesktopTipCapsule(
                            title: widget.title,
                            value: widget.value,
                            subtitle: widget.subtitle,
                            dotColor: widget.dotColor,
                            align: widget.align,
                          ),
                        ),
                      )
                      : const SizedBox.shrink(),
            ),
          ),
        );
      },
      child: CompositedTransformTarget(link: _layerLink, child: widget.child),
    );
  }
}

@immutable
class _ChartTipSpec {
  const _ChartTipSpec({
    required this.anchorX,
    required this.align,
    this.title,
    this.value,
    this.subtitle,
    this.dotColor,
  });

  final double anchorX;
  final DesktopChartTipAlign align;
  final String? title;
  final String? value;
  final String? subtitle;
  final Color? dotColor;

  bool get hasContent =>
      (title?.isNotEmpty ?? false) || (value?.isNotEmpty ?? false);
}

/// 整张图表共享的单一持久化悬停浮层：
/// 在相邻柱子/分段间移动时仅平滑滑动横坐标与更新文案，绝不销毁重建 `OverlayPortal`，
/// 彻底消除旧方案逐柱 show/hide 引发的一帧空白闪动；离开图表后按统一快曲线淡出收起。
class _ChartSingleTipHost extends StatefulWidget {
  const _ChartSingleTipHost({required this.spec, required this.child});

  final _ChartTipSpec? spec;
  final Widget child;

  @override
  State<_ChartSingleTipHost> createState() => _ChartSingleTipHostState();
}

class _ChartSingleTipHostState extends State<_ChartSingleTipHost>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _portalController = OverlayPortalController();
  late final AnimationController _fadeController = AnimationController(
    vsync: this,
    duration: MotionToken.resolveForPlatform(MotionToken.fast),
    reverseDuration: MotionToken.resolveForPlatform(MotionToken.fast),
  )..addStatusListener(_handleFadeStatus);

  _ChartTipSpec? _lastSpec;

  bool get _shouldShow => widget.spec != null && widget.spec!.hasContent;

  void _handleFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        !_shouldShow &&
        _portalController.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _shouldShow) return;
        if (_portalController.isShowing) {
          _portalController.hide();
        }
      });
    }
  }

  void _syncVisibility({required bool instant}) {
    if (_shouldShow) {
      _lastSpec = widget.spec;
      if (!_portalController.isShowing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_shouldShow) return;
          if (!_portalController.isShowing) {
            _portalController.show();
          }
        });
      }
      if (instant) {
        _fadeController.value = 1.0;
      } else {
        _fadeController.forward();
      }
    } else {
      if (instant) {
        _fadeController.value = 0.0;
        if (_portalController.isShowing) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _shouldShow) return;
            if (_portalController.isShowing) {
              _portalController.hide();
            }
          });
        }
      } else if (_fadeController.value > 0) {
        _fadeController.reverse();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (_shouldShow) {
      _lastSpec = widget.spec;
      _syncVisibility(instant: true);
    }
  }

  @override
  void didUpdateWidget(_ChartSingleTipHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    final instant = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_shouldShow) {
      _lastSpec = widget.spec;
    }
    if ((oldWidget.spec != null && oldWidget.spec!.hasContent) != _shouldShow) {
      _syncVisibility(instant: instant);
    }
  }

  @override
  void dispose() {
    _fadeController
      ..removeStatusListener(_handleFadeStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = _shouldShow ? widget.spec : _lastSpec;
    final glideDuration = MotionToken.reduced(context, MotionToken.fast);
    return OverlayPortal(
      controller: _portalController,
      overlayChildBuilder: (context) {
        if (spec == null || !spec.hasContent) {
          return const SizedBox.shrink();
        }
        final targetShift = switch (spec.align) {
          DesktopChartTipAlign.left => 0.0,
          DesktopChartTipAlign.center => -0.5,
          DesktopChartTipAlign.right => -1.0,
        };
        return Align(
          alignment: Alignment.topLeft,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topLeft,
                followerAnchor: Alignment.bottomLeft,
                offset: const Offset(0, -8),
                child: Material(
                  type: MaterialType.transparency,
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _fadeController,
                      curve: DesktopMotion.ease,
                    ),
                    alwaysIncludeSemantics: true,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: spec.anchorX),
                      duration: glideDuration,
                      curve: DesktopMotion.ease,
                      builder: (context, animatedX, child) {
                        return Transform.translate(
                          offset: Offset(animatedX, 0),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: targetShift),
                            duration: glideDuration,
                            curve: DesktopMotion.ease,
                            builder:
                                (context, shift, inner) =>
                                    FractionalTranslation(
                                      translation: Offset(shift, 0),
                                      child: inner,
                                    ),
                            child: child,
                          ),
                        );
                      },
                      child: _DesktopTipCapsule(
                        title: spec.title,
                        value: spec.value,
                        subtitle: spec.subtitle,
                        dotColor: spec.dotColor,
                        align: spec.align,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: CompositedTransformTarget(link: _layerLink, child: widget.child),
    );
  }
}

class _DesktopTipCapsule extends StatelessWidget {
  const _DesktopTipCapsule({
    required this.align,
    this.title,
    this.value,
    this.subtitle,
    this.dotColor,
  });

  final String? title;
  final String? value;
  final String? subtitle;
  final Color? dotColor;
  final DesktopChartTipAlign align;

  static const _capsuleBg = Color(0xFF12161A);

  @override
  Widget build(BuildContext context) {
    final arrowAlignment = switch (align) {
      DesktopChartTipAlign.left => Alignment.bottomLeft,
      DesktopChartTipAlign.center => Alignment.bottomCenter,
      DesktopChartTipAlign.right => Alignment.bottomRight,
    };
    final arrowMargin = switch (align) {
      DesktopChartTipAlign.left => const EdgeInsets.only(left: 12),
      DesktopChartTipAlign.center => EdgeInsets.zero,
      DesktopChartTipAlign.right => const EdgeInsets.only(right: 12),
    };
    return Stack(
      clipBehavior: Clip.none,
      alignment: arrowAlignment,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _capsuleBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.36),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null && title!.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (dotColor != null) ...[
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: dotColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        title!,
                        style: const TextStyle(
                          color: Color(0xFFAAB4BE),
                          fontSize: DesktopType.sizeCaption,
                          height: 1.25,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                if (value != null && value!.isNotEmpty) ...[
                  if (title != null && title!.isNotEmpty)
                    const SizedBox(height: 2),
                  Text(
                    value!,
                    style: const TextStyle(
                      color: Color(0xFFF3F6F9),
                      fontSize: DesktopType.sizeSmall,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: Color(0xFF8C97A3),
                      fontSize: DesktopType.sizeMicro,
                      height: 1.2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          left: align == DesktopChartTipAlign.left ? 0 : null,
          right: align == DesktopChartTipAlign.right ? 0 : null,
          child: Padding(
            padding: arrowMargin,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _capsuleBg,
                  border: Border(
                    right: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 交互式柱状图的单柱数据项。
@immutable
class DesktopChartBarItem {
  const DesktopChartBarItem({
    required this.fraction,
    required this.color,
    this.secondaryColor,
    this.tipTitle,
    this.tipValue,
    this.tipSubtitle,
  });

  final double fraction;
  final Color color;

  /// 渐变底部色；缺省为 `color.withValues(alpha: 0.35)`。
  final Color? secondaryColor;
  final String? tipTitle;
  final String? tipValue;
  final String? tipSubtitle;
}

/// 交互式柱状图：支持整图连续指针跟踪（柱间缝隙零断层）、单一平滑滑动气泡与非悬停柱压暗。
class DesktopInteractiveBarChart extends StatefulWidget {
  const DesktopInteractiveBarChart({
    required this.items,
    this.height = 90,
    this.barSpacing = 6,
    this.minFraction = 0.04,
    this.barBorderRadius = const BorderRadius.vertical(
      top: Radius.circular(6),
      bottom: Radius.circular(3),
    ),
    this.stagger = false,
    this.animateHeight = true,
    this.axisStartLabel,
    this.axisEndLabel,
    this.axisLabelStyle,
    super.key,
  });

  final List<DesktopChartBarItem> items;
  final double height;
  final double barSpacing;
  final double minFraction;
  final BorderRadius barBorderRadius;
  final bool stagger;
  final bool animateHeight;
  final String? axisStartLabel;
  final String? axisEndLabel;
  final TextStyle? axisLabelStyle;

  @override
  State<DesktopInteractiveBarChart> createState() =>
      _DesktopInteractiveBarChartState();
}

class _DesktopInteractiveBarChartState
    extends State<DesktopInteractiveBarChart> {
  int? _hoveredIndex;

  void _updateHoverFromDx(double dx, double width) {
    final count = widget.items.length;
    if (count <= 0 || width <= 0) return;
    final slotWidth = width / count;
    final next = (dx / slotWidth).floor().clamp(0, count - 1);
    if (_hoveredIndex != next) {
      setState(() => _hoveredIndex = next);
    }
  }

  void _clearHover() {
    if (_hoveredIndex != null) {
      setState(() => _hoveredIndex = null);
    }
  }

  _ChartTipSpec? _buildTipSpec(double width) {
    final index = _hoveredIndex;
    final items = widget.items;
    if (index == null || index < 0 || index >= items.length || width <= 0) {
      return null;
    }
    final item = items[index];
    final align = resolveDesktopChartTipAlign(index, items.length);
    final slotWidth = width / items.length;
    final barWidth =
        index == items.length - 1
            ? slotWidth
            : math.max(0.0, slotWidth - widget.barSpacing);
    final slotLeft = index * slotWidth;
    final anchorX = switch (align) {
      DesktopChartTipAlign.left => slotLeft,
      DesktopChartTipAlign.center => slotLeft + barWidth / 2,
      DesktopChartTipAlign.right => slotLeft + barWidth,
    };
    return _ChartTipSpec(
      anchorX: anchorX,
      align: align,
      title: item.tipTitle,
      value: item.tipValue,
      subtitle: item.tipSubtitle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final hasAxis =
        (widget.axisStartLabel?.isNotEmpty ?? false) ||
        (widget.axisEndLabel?.isNotEmpty ?? false);
    final dimDuration = MotionToken.reduced(context, MotionToken.fast);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return _ChartSingleTipHost(
                spec: _buildTipSpec(width),
                child: MouseRegion(
                  cursor: SystemMouseCursors.basic,
                  opaque: true,
                  onEnter:
                      (event) =>
                          _updateHoverFromDx(event.localPosition.dx, width),
                  onHover:
                      (event) =>
                          _updateHoverFromDx(event.localPosition.dx, width),
                  onExit: (_) => _clearHover(),
                  // 透明占位命中层：让矮柱上方空白与柱间 barSpacing 缝隙全部参与命中，
                  // 确保鼠标在相邻柱间横向滑动时绝不因落入空隙触发虚假 onExit 闪烁。
                  child: ColoredBox(
                    color: Colors.transparent,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right:
                                    i == items.length - 1
                                        ? 0
                                        : widget.barSpacing,
                              ),
                              child: _buildBarSlot(
                                context,
                                index: i,
                                item: items[i],
                                dimDuration: dimDuration,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (hasAxis) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.axisStartLabel ?? '', style: widget.axisLabelStyle),
              Text(widget.axisEndLabel ?? '', style: widget.axisLabelStyle),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBarSlot(
    BuildContext context, {
    required int index,
    required DesktopChartBarItem item,
    required Duration dimDuration,
  }) {
    final isHovered = _hoveredIndex == index;
    final dimmed = _hoveredIndex != null && !isHovered;
    final clampedFraction = item.fraction.clamp(widget.minFraction, 1.0);
    final bottomColor =
        item.secondaryColor ?? item.color.withValues(alpha: 0.35);

    Widget buildBarBody(double heightFactor) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          widthFactor: 1.0,
          heightFactor: heightFactor,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: widget.barBorderRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [item.color, bottomColor],
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
    }

    Widget bar =
        widget.animateHeight
            ? TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: clampedFraction),
              duration: MotionToken.resolve(context, MotionToken.chart),
              curve: DesktopMotion.spring,
              builder: (context, value, _) => buildBarBody(value),
            )
            : buildBarBody(clampedFraction);

    if (widget.stagger) {
      bar = DesktopStagger(index: index, child: bar);
    }

    return AnimatedOpacity(
      opacity: dimmed ? 0.4 : 1.0,
      duration: dimDuration,
      curve: DesktopMotion.ease,
      alwaysIncludeSemantics: true,
      child: bar,
    );
  }
}

/// 分段存储条的单段数据项。
@immutable
class DesktopChartSegment {
  const DesktopChartSegment({
    required this.flex,
    required this.color,
    required this.label,
    required this.valueLabel,
    this.percentLabel,
  });

  final int flex;
  final Color color;
  final String label;
  final String valueLabel;
  final String? percentLabel;
}

/// 交互式分段占比条：支持整条连续指针跟踪、单一滑动悬停气泡与外部图例双向悬停联动。
class DesktopInteractiveSegmentedBar extends StatefulWidget {
  const DesktopInteractiveSegmentedBar({
    required this.segments,
    required this.trackColor,
    this.remainingFlex = 0,
    this.height = 14,
    this.borderRadius = 8,
    this.hoveredIndex,
    this.onHoverChanged,
    super.key,
  });

  final List<DesktopChartSegment> segments;
  final Color trackColor;
  final int remainingFlex;
  final double height;
  final double borderRadius;

  /// 外部受控悬停段索引（与图例双向联动时传入）；缺省走内部状态。
  final int? hoveredIndex;
  final ValueChanged<int?>? onHoverChanged;

  @override
  State<DesktopInteractiveSegmentedBar> createState() =>
      _DesktopInteractiveSegmentedBarState();
}

class _DesktopInteractiveSegmentedBarState
    extends State<DesktopInteractiveSegmentedBar> {
  int? _internalHoveredIndex;

  int? get _effectiveHoveredIndex =>
      widget.onHoverChanged != null
          ? widget.hoveredIndex
          : _internalHoveredIndex;

  void _setHovered(int? index) {
    if (widget.onHoverChanged != null) {
      if (widget.hoveredIndex != index) {
        widget.onHoverChanged!(index);
      }
    } else if (_internalHoveredIndex != index) {
      setState(() => _internalHoveredIndex = index);
    }
  }

  int? _resolveSegmentIndexAt({
    required double dx,
    required double width,
    required List<int> activeIndices,
    required int totalFlex,
  }) {
    if (activeIndices.isEmpty || width <= 0 || totalFlex <= 0) {
      return null;
    }
    final clampedDx = dx.clamp(0.0, width);
    var cursor = 0.0;
    for (final segIndex in activeIndices) {
      final segWidth = width * (widget.segments[segIndex].flex / totalFlex);
      if (clampedDx <= cursor + segWidth) {
        return segIndex;
      }
      cursor += segWidth;
    }
    return null;
  }

  _ChartTipSpec? _buildTipSpec({
    required double width,
    required List<int> activeIndices,
    required int totalFlex,
    required int? hovered,
  }) {
    if (hovered == null ||
        hovered < 0 ||
        hovered >= widget.segments.length ||
        width <= 0 ||
        totalFlex <= 0) {
      return null;
    }
    final pos = activeIndices.indexOf(hovered);
    if (pos < 0) {
      return null;
    }
    var segLeft = 0.0;
    for (var i = 0; i < pos; i++) {
      segLeft += width * (widget.segments[activeIndices[i]].flex / totalFlex);
    }
    final segment = widget.segments[hovered];
    final segWidth = width * (segment.flex / totalFlex);
    final activeCount = activeIndices.length;
    final align =
        activeCount <= 1
            ? DesktopChartTipAlign.center
            : pos == 0
            ? DesktopChartTipAlign.left
            : pos == activeCount - 1
            ? DesktopChartTipAlign.right
            : DesktopChartTipAlign.center;
    final anchorX = switch (align) {
      DesktopChartTipAlign.left => segLeft,
      DesktopChartTipAlign.center => segLeft + segWidth / 2,
      DesktopChartTipAlign.right => segLeft + segWidth,
    };
    final valueText =
        segment.percentLabel != null && segment.percentLabel!.isNotEmpty
            ? '${segment.valueLabel} · ${segment.percentLabel}'
            : segment.valueLabel;
    return _ChartTipSpec(
      anchorX: anchorX,
      align: align,
      title: segment.label,
      value: valueText,
      dotColor: segment.color,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeIndices = <int>[
      for (var i = 0; i < widget.segments.length; i++)
        if (widget.segments[i].flex > 0) i,
    ];
    final usedFlex = activeIndices.fold<int>(
      0,
      (sum, i) => sum + widget.segments[i].flex,
    );
    final remaining =
        activeIndices.isEmpty ? 10000 : math.max(0, widget.remainingFlex);
    final totalFlex = usedFlex + remaining;
    final hovered = _effectiveHoveredIndex;
    final dimDuration = MotionToken.reduced(context, MotionToken.fast);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return _ChartSingleTipHost(
          spec: _buildTipSpec(
            width: width,
            activeIndices: activeIndices,
            totalFlex: totalFlex,
            hovered: hovered,
          ),
          child: MouseRegion(
            cursor: SystemMouseCursors.basic,
            opaque: true,
            onEnter:
                (event) => _setHovered(
                  _resolveSegmentIndexAt(
                    dx: event.localPosition.dx,
                    width: width,
                    activeIndices: activeIndices,
                    totalFlex: totalFlex,
                  ),
                ),
            onHover:
                (event) => _setHovered(
                  _resolveSegmentIndexAt(
                    dx: event.localPosition.dx,
                    width: width,
                    activeIndices: activeIndices,
                    totalFlex: totalFlex,
                  ),
                ),
            onExit: (_) => _setHovered(null),
            child: ColoredBox(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                child: SizedBox(
                  height: widget.height,
                  child: Row(
                    children: [
                      for (final segIndex in activeIndices)
                        Expanded(
                          flex: widget.segments[segIndex].flex,
                          child: AnimatedOpacity(
                            opacity:
                                hovered != null && hovered != segIndex
                                    ? 0.4
                                    : 1.0,
                            duration: dimDuration,
                            curve: DesktopMotion.ease,
                            alwaysIncludeSemantics: true,
                            child: ColoredBox(
                              color: widget.segments[segIndex].color,
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      if (remaining > 0)
                        Expanded(
                          flex: remaining,
                          child: ColoredBox(color: widget.trackColor),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
