part of 'mobile_bottom_dock.dart';

/// 光学水滴本体：椭圆径向渐变 + 内倒角 + 外投影；
/// 滑移期间在顶部叠一道自左向右扫过的焦散高光（样例 `.optical-droplet::after`）。
///
/// 按 W3C Filter Effects Level 2 规范，父级 `.optical-glass` 已创建 Backdrop Root，
/// 浏览器中 `.optical-droplet` 不会对坞后背景二次模糊或叠加饱和度/亮度；Flutter 的
/// 嵌套 `BackdropFilter` 会直接二次采样整帧导致浅态起雾、暗态过饱和爆色，因此水滴
/// 直接复用水滴下方的单层坞体背景滤镜，保持与样例一致的清透质感。
class _OpticalDroplet extends StatelessWidget {
  const _OpticalDroplet({
    required this.look,
    required this.width,
    required this.opaque,
    required this.fill,
    this.causticT,
  });

  final MobileOpticalDropletLook look;
  final double width;
  final bool opaque;
  final Color fill;

  /// 焦散扫光进度（0–1）；为空表示当前没有滑移。
  final double? causticT;

  @override
  Widget build(BuildContext context) {
    final body = Stack(
      fit: StackFit.expand,
      children: [
        if (opaque)
          ColoredBox(color: fill)
        else ...[
          CustomPaint(
            painter: MobileGlassEllipseGradientPainter(
              colors: look.gradientColors,
              stops: look.gradientStops,
              centerY: look.gradientCenterY,
              radius: look.gradientRadius,
            ),
          ),
          CustomPaint(
            painter: MobileGlassInnerShadowPainter(
              radius: 999,
              shadows: look.inner,
              clipToRadius: false,
            ),
          ),
          if (causticT != null) _buildCaustic(causticT!),
        ],
      ],
    );
    return SizedBox(
      width: width,
      height: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: body,
            ),
          ),
          // 外投影置于圆角主体之后并挖空内部，避免阴影渗入水滴内部渐变。
          if (!opaque)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: MobileGlassOuterShadowPainter(
                    radius: 999,
                    shadows: look.outer,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 样例 `.optical-droplet::after`：`inset: 1px 6px auto 6px` + 46% 高的胶囊高光，
  /// 自 -28% 扫到 +28%，35% 处最亮（0.75），首尾全透明。
  Widget _buildCaustic(double t) {
    final raw =
        t <= _causticPeak
            ? (t / _causticPeak).clamp(0.0, 1.0)
            : ((t - _causticPeak) / (1.0 - _causticPeak)).clamp(0.0, 1.0);
    final k = MotionToken.opticalGlideCurve.transform(raw);
    final opacity = t <= _causticPeak ? 0.75 * k : 0.75 * (1.0 - k);
    final dx =
        t <= _causticPeak ? -_causticTravel * (1.0 - k) : _causticTravel * k;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(0.0, constraints.maxWidth - 12);
        return Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SizedBox(
              width: width,
              height: constraints.maxHeight * 0.46,
              child: Transform.translate(
                offset: Offset(dx * width, 0),
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  alwaysIncludeSemantics: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.55),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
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

class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.icon,
    required this.label,
    required this.tokens,
    required this.selected,
    required this.pressed,
    required this.longPressing,
    required this.swept,
    required this.onTap,
    this.enterT,
  });

  final OmniIconsData icon;
  final String label;
  final MobileOpticalGlassTokens tokens;
  final bool selected;
  final bool pressed;
  final bool longPressing;

  /// 跨多格时被水滴扫过的中间舱位（样例 `.is-swept`）。
  final bool swept;

  /// 新选中舱位的进入动效进度（样例 `.is-entering`）；为空表示走常态过渡。
  final double? enterT;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? tokens.ink : tokens.inkVariant;
    final entering = enterT != null;

    var iconScale = 1.0;
    var iconLift = 0.0;
    var labelScale = 1.0;
    var labelLift = 0.0;
    if (entering) {
      final iconFrame = _interpolateIcon(enterT!);
      iconScale = iconFrame.$2;
      iconLift = iconFrame.$1;
      // 标签关键帧只占前 340/380。
      final labelT = (enterT! *
              MotionToken.opticalTabEnterIcon.inMilliseconds /
              MotionToken.opticalTabEnterLabel.inMilliseconds)
          .clamp(0.0, 1.0);
      labelScale = _interpolateLabel(labelT);
    } else {
      if (longPressing && selected) {
        iconScale = 1.15;
        iconLift = -2.5;
        labelScale = 1.05;
        labelLift = 0.5;
      } else if (selected) {
        iconScale = 1.05;
        iconLift = -1.0;
      } else if (swept) {
        iconScale = 1.08;
        iconLift = -1.5;
      }
    }

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedScale(
            scale: pressed ? 0.92 : 1.0,
            duration: MotionToken.reduced(context, MotionToken.opticalTabPress),
            curve: MotionToken.opticalDropletCurve,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: MobileLayoutTokens.bottomDockItemVerticalPadding,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedOpacity(
                    opacity: swept && !entering ? 0.92 : 1.0,
                    duration: MotionToken.reduced(
                      context,
                      MotionToken.opticalTabIconOpacity,
                    ),
                    curve: Curves.ease,
                    alwaysIncludeSemantics: true,
                    child: AnimatedContainer(
                      duration:
                          entering
                              ? Duration.zero
                              : MotionToken.reduced(
                                context,
                                MotionToken.opticalTabIcon,
                              ),
                      curve: MotionToken.opticalIconPopCurve,
                      transformAlignment: Alignment.center,
                      transform:
                          Matrix4.identity()
                            ..translateByDouble(0.0, iconLift, 0.0, 1.0)
                            ..scaleByDouble(iconScale, iconScale, 1.0, 1.0),
                      child: OmniIcon(
                        icon: icon,
                        size: MobileLayoutTokens.bottomDockIconSize,
                        color: ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: MobileLayoutTokens.bottomDockItemGap),
                  AnimatedContainer(
                    duration:
                        entering
                            ? Duration.zero
                            : MotionToken.reduced(
                              context,
                              MotionToken.opticalTabLabel,
                            ),
                    curve: MotionToken.opticalTabLabelCurve,
                    transformAlignment: Alignment.center,
                    transform:
                        Matrix4.identity()
                          ..translateByDouble(0.0, labelLift, 0.0, 1.0)
                          ..scaleByDouble(labelScale, labelScale, 1.0, 1.0),
                    child: AnimatedDefaultTextStyle(
                      duration: MotionToken.reduced(
                        context,
                        MotionToken.opticalTabInk,
                      ),
                      curve: Curves.ease,
                      // AnimatedDefaultTextStyle 的 style 会整体替换继承样式，
                      // 必须先与环境 DefaultTextStyle 合并，否则标签丢掉主题
                      // 字体族与中文回落链，设备上退回系统默认字体。
                      style: DefaultTextStyle.of(context).style.merge(
                        TextStyle(
                          color: ink,
                          fontSize: AppTypography.labelSmall,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          letterSpacing: 0.6,
                          shadows: tokens.inkShadows,
                          height:
                              MobileLayoutTokens.bottomDockLabelExtent /
                              AppTypography.labelSmall,
                        ),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 图标进入关键帧：<纵向位移, 缩放>。
  (double, double) _interpolateIcon(double t) {
    for (var i = 0; i < _tabIconEnterFrames.length - 1; i++) {
      final a = _tabIconEnterFrames[i];
      final b = _tabIconEnterFrames[i + 1];
      if (t <= b.$1) {
        final span = b.$1 - a.$1;
        final raw = span <= 0 ? 1.0 : ((t - a.$1) / span).clamp(0.0, 1.0);
        final k = MotionToken.opticalTabEnterIconCurve.transform(raw);
        return (a.$2 + (b.$2 - a.$2) * k, a.$3 + (b.$3 - a.$3) * k);
      }
    }
    final last = _tabIconEnterFrames.last;
    return (last.$2, last.$3);
  }

  /// 标签进入关键帧：缩放。
  double _interpolateLabel(double t) {
    for (var i = 0; i < _tabLabelEnterFrames.length - 1; i++) {
      final a = _tabLabelEnterFrames[i];
      final b = _tabLabelEnterFrames[i + 1];
      if (t <= b.$1) {
        final span = b.$1 - a.$1;
        final raw = span <= 0 ? 1.0 : ((t - a.$1) / span).clamp(0.0, 1.0);
        final k = MotionToken.opticalTabEnterLabelCurve.transform(raw);
        return a.$2 + (b.$2 - a.$2) * k;
      }
    }
    return _tabLabelEnterFrames.last.$2;
  }
}
