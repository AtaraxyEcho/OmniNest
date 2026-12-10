import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show LongPressGestureRecognizer;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

/// 移动端底部悬浮清透液态玻璃胶囊导航（对齐新版 `liquid.css` v5/v6 与 `liquidRefract.ts`）。
///
/// - 胶囊外廓：全圆角胶囊（`borderRadius: 999`）、内边距 `7×6`，单一 4 层内倒角边缘 +
///   3 层外环境影 + 静态零循环凸面边缘折射（仅触控/切页/拖拽触发 900ms 阻尼水波脉冲）；
/// - 水滴滑块：单颗清透水珠以 620ms 弹簧滑移 + 760ms 体积守恒果冻拉伸，顶部高光随位置跟踪固定顶光；
/// - 长按拖拽：长按 280ms 抬升水滴跟随手指滑动预览各舱位，松手平滑落位切页；
/// - 实底 / 高对比度 / 低性能模式自动去模糊、停脉冲并回落不透明表面。
class MobileBottomDock extends StatefulWidget {
  const MobileBottomDock({
    required this.selectedIndex,
    required this.onSelected,
    this.solidChrome = false,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool solidChrome;

  @override
  State<MobileBottomDock> createState() => _MobileBottomDockState();
}

class _MobileBottomDockState extends State<MobileBottomDock>
    with SingleTickerProviderStateMixin {
  final MobileGlassPulseController _pulseController =
      MobileGlassPulseController();
  late final AnimationController _jellyController;

  double _jellyScaleX = 1.0;
  double _jellyScaleY = 1.0;

  // 长按拖拽交互状态（对齐 liquidRefract.ts:147-198）。
  bool _dragging = false;
  double _dragDx = 0.0;
  double _dragVelocity = 0.0;
  double _lastDragLocalX = 0.0;
  double _lastBandWidth = 0.0;
  int _lastSlotCount = 4;
  int? _hotIndex;
  Timer? _dragVelocityDecay;

  @override
  void initState() {
    super.initState();
    _jellyController = AnimationController(
      vsync: this,
      duration: MotionToken.navBeadJelly,
    );
  }

  @override
  void didUpdateWidget(MobileBottomDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex &&
        !widget.solidChrome) {
      _triggerTabSwitchOptics(oldWidget.selectedIndex, widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _dragVelocityDecay?.cancel();
    _jellyController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerTabSwitchOptics(int from, int to) {
    _pulseController.pulse(peak: 2.4);
    if (MotionToken.prefersReduced(context)) {
      return;
    }
    final dist = (to - from).abs().clamp(1, 3);
    final peakX = 1.10 + dist * 0.07;
    final peakY = 1.0 - (peakX - 1.0) * 0.55;
    _jellyScaleX = peakX;
    _jellyScaleY = peakY;
    unawaited(_jellyController.forward(from: 0.0));
  }

  (double, double) _evaluateJellyScale() {
    final t = _jellyController.value;
    if (!_jellyController.isAnimating || t <= 0.0 || t >= 1.0) {
      return (1.0, 1.0);
    }
    // 复刻 liquidRefract.ts:127-133 体积守恒果冻关键帧。
    final dx = _jellyScaleX - 1.0;
    final dy = _jellyScaleY - 1.0;
    if (t < 0.28) {
      final k = Curves.easeInOut.transform(t / 0.28);
      return (1.0 + dx * k, 1.0 + dy * k);
    }
    if (t < 0.58) {
      final k = Curves.easeInOut.transform((t - 0.28) / 0.30);
      final targetX = 1.0 - dx * 0.35;
      final targetY = 1.0 + dx * 0.40;
      return (_lerp(_jellyScaleX, targetX, k), _lerp(_jellyScaleY, targetY, k));
    }
    if (t < 0.80) {
      final k = Curves.easeInOut.transform((t - 0.58) / 0.22);
      final startX = 1.0 - dx * 0.35;
      final startY = 1.0 + dx * 0.40;
      final targetX = 1.0 + dx * 0.12;
      final targetY = 1.0 - dx * 0.10;
      return (_lerp(startX, targetX, k), _lerp(startY, targetY, k));
    }
    final k = Curves.easeInOut.transform((t - 0.80) / 0.20);
    final startX = 1.0 + dx * 0.12;
    final startY = 1.0 - dx * 0.10;
    return (_lerp(startX, 1.0, k), _lerp(startY, 1.0, k));
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  void _startDrag({
    required double localX,
    required double bandWidth,
    required int slotCount,
  }) {
    if (widget.solidChrome || MotionToken.prefersReduced(context)) {
      return;
    }
    final slotWidth = bandWidth / slotCount;
    final baseCenter = slotWidth * (widget.selectedIndex + 0.5);
    final minDx = -widget.selectedIndex * slotWidth;
    final maxDx = (slotCount - 1 - widget.selectedIndex) * slotWidth;
    final dx = (localX - _glassNavHorizontalPadding - baseCenter).clamp(
      minDx,
      maxDx,
    );
    final hot = ((widget.selectedIndex * slotWidth + dx) / slotWidth)
        .round()
        .clamp(0, slotCount - 1);
    OmniHaptic.tap();
    _pulseController.pulse(peak: 2.4);
    _lastDragLocalX = localX;
    setState(() {
      _dragging = true;
      _dragDx = dx;
      _dragVelocity = 0.0;
      _hotIndex = hot;
    });
  }

  void _updateDrag({
    required double localX,
    required double bandWidth,
    required int slotCount,
  }) {
    if (!_dragging) {
      return;
    }
    final deltaX = localX - _lastDragLocalX;
    _lastDragLocalX = localX;
    final slotWidth = bandWidth / slotCount;
    final baseCenter = slotWidth * (widget.selectedIndex + 0.5);
    final minDx = -widget.selectedIndex * slotWidth;
    final maxDx = (slotCount - 1 - widget.selectedIndex) * slotWidth;
    final dx = (localX - _glassNavHorizontalPadding - baseCenter).clamp(
      minDx,
      maxDx,
    );
    final hot = ((widget.selectedIndex * slotWidth + dx) / slotWidth)
        .round()
        .clamp(0, slotCount - 1);
    final nextVel = _dragVelocity * 0.65 + deltaX * 0.35;
    _dragVelocityDecay?.cancel();
    _dragVelocityDecay = Timer(const Duration(milliseconds: 110), () {
      if (mounted && _dragging) {
        setState(() => _dragVelocity = 0.0);
      }
    });
    if (hot != _hotIndex) {
      OmniHaptic.tap();
    }
    setState(() {
      _dragDx = dx;
      _dragVelocity = nextVel;
      _hotIndex = hot;
    });
  }

  void _endDrag({required bool cancelled}) {
    if (!_dragging) {
      return;
    }
    _dragVelocityDecay?.cancel();
    final target = _hotIndex;
    _pulseController.pulse(peak: 2.4);
    setState(() {
      _dragging = false;
      _dragDx = 0.0;
      _dragVelocity = 0.0;
      _hotIndex = null;
    });
    if (!cancelled && target != null && target != widget.selectedIndex) {
      widget.onSelected(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final destinations = [
      (icon: OmniIcons.home, label: l10n.mobileNavHome),
      (icon: OmniIcons.library, label: l10n.mobileNavLibrary),
      (icon: OmniIcons.book, label: l10n.mobileNavReader),
      (icon: OmniIcons.folder, label: l10n.mobileNavFiles),
    ];
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomPadding = bottomInset > 12 ? bottomInset : 12.0;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final iconSize = (viewportWidth * 0.061).clamp(22.0, 24.0).toDouble();
    final horizontalPadding =
        widget.solidChrome
            ? _solidNavHorizontalPadding
            : _glassNavHorizontalPadding;
    final verticalPadding =
        widget.solidChrome
            ? _solidNavVerticalPadding
            : _glassNavVerticalPadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // 竖屏小平板（600–699）收拢到 460dp 居中，手机铺满内容带。
        final tabGroupMaxWidth =
            width >= 600 ? 460.0 : MobileLayoutTokens.chromeMaxWidth;
        final navBarHeight = (width * 0.155).clamp(58.0, 64.0).toDouble();
        final pillWidth =
            widget.solidChrome
                ? (width * 0.125).clamp(44.0, 54.0).toDouble()
                : (width * 0.135).clamp(48.0, 58.0).toDouble();
        final pillHeight = (width * 0.082).clamp(30.0, 32.0).toDouble();
        final navBandHeight = navBarHeight - verticalPadding * 2;
        return Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, bottomPadding),
          child: Center(
            child: ConstrainedBox(
              key: const ValueKey('omninest.mobile.bottom-nav'),
              constraints: BoxConstraints(maxWidth: tabGroupMaxWidth),
              child: LayoutBuilder(
                builder: (context, innerConstraints) {
                  final bandWidth =
                      innerConstraints.maxWidth - horizontalPadding * 2;
                  _lastBandWidth = bandWidth;
                  _lastSlotCount = destinations.length;
                  final baseLeft = _navPillLeft(
                    bandWidth: bandWidth,
                    selectedIndex: widget.selectedIndex,
                    slotCount: destinations.length,
                    pillWidth: pillWidth,
                  );
                  final pillLeft = baseLeft + (_dragging ? _dragDx : 0.0);
                  final normalizedPos =
                      bandWidth <= 0
                          ? 0.5
                          : ((pillLeft + pillWidth / 2) / bandWidth).clamp(
                            0.0,
                            1.0,
                          );
                  // 顶部固定光源（liquidRefract.ts:140-143）：高光随水滴水平位移反方向偏移。
                  final tiltBias =
                      _dragging
                          ? (-_dragVelocity * 1.2).clamp(-14.0, 14.0)
                          : 0.0;
                  final highlightX =
                      ((50.0 + (0.5 - normalizedPos) * 40.0 + tiltBias).clamp(
                        18.0,
                        82.0,
                      )) /
                      100.0;
                  final dragStretch =
                      _dragging
                          ? (_dragVelocity.abs() * 0.03).clamp(0.0, 0.30)
                          : 0.0;
                  final dragTiltRad =
                      _dragging
                          ? (_dragVelocity * 0.6).clamp(-7.0, 7.0) *
                              math.pi /
                              180.0
                          : 0.0;

                  return RawGestureDetector(
                    behavior: HitTestBehavior.translucent,
                    gestures: <Type, GestureRecognizerFactory>{
                      LongPressGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                            LongPressGestureRecognizer
                          >(
                            () => LongPressGestureRecognizer(
                              duration: MotionToken.navDragHold,
                              debugOwner: this,
                            ),
                            (instance) {
                              instance
                                ..onLongPressStart = (details) {
                                  _startDrag(
                                    localX: details.localPosition.dx,
                                    bandWidth: _lastBandWidth,
                                    slotCount: _lastSlotCount,
                                  );
                                }
                                ..onLongPressMoveUpdate = (details) {
                                  _updateDrag(
                                    localX: details.localPosition.dx,
                                    bandWidth: _lastBandWidth,
                                    slotCount: _lastSlotCount,
                                  );
                                }
                                ..onLongPressEnd = (_) {
                                  _endDrag(cancelled: false);
                                }
                                ..onLongPressCancel = () {
                                  _endDrag(cancelled: true);
                                };
                            },
                          ),
                    },
                    child: MobileFloatingGlassChrome(
                      borderRadius: widget.solidChrome ? 24 : 999,
                      solid: widget.solidChrome,
                      lifted: _dragging,
                      pulseController: _pulseController,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: navBarHeight),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                            vertical: verticalPadding,
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              AnimatedPositioned(
                                key: const ValueKey(
                                  'omninest.mobile.bottom-nav-pill',
                                ),
                                duration:
                                    _dragging
                                        ? Duration.zero
                                        : MotionToken.reduced(
                                          context,
                                          widget.solidChrome
                                              ? MotionToken.spaceSwitch
                                              : MotionToken.navBeadSpring,
                                        ),
                                curve:
                                    widget.solidChrome
                                        ? MotionToken.easeSmooth
                                        : MotionToken.navBeadCurve,
                                left: pillLeft,
                                top: _navPillTop(
                                  context,
                                  bandHeight: navBandHeight,
                                  pillHeight: pillHeight,
                                ),
                                width: pillWidth,
                                height: pillHeight,
                                child: IgnorePointer(
                                  child: AnimatedBuilder(
                                    animation: _jellyController,
                                    builder: (context, child) {
                                      final (jx, jy) = _evaluateJellyScale();
                                      final sx =
                                          _dragging
                                              ? (1.12 + dragStretch * 1.1)
                                              : jx;
                                      final sy =
                                          _dragging
                                              ? (1.10 - dragStretch * 0.75)
                                              : jy;
                                      final liftY = _dragging ? -3.0 : 0.0;
                                      return AnimatedContainer(
                                        duration:
                                            _jellyController.isAnimating
                                                ? Duration.zero
                                                : MotionToken.reduced(
                                                  context,
                                                  MotionToken.navDragLift,
                                                ),
                                        curve: MotionToken.navDragCurve,
                                        transformAlignment: Alignment.center,
                                        transform:
                                            Matrix4.identity()
                                              ..translateByDouble(
                                                0.0,
                                                liftY,
                                                0.0,
                                                1.0,
                                              )
                                              ..rotateZ(dragTiltRad)
                                              ..scaleByDouble(sx, sy, 1.0, 1.0),
                                        child: child,
                                      );
                                    },
                                    child: _MobileNavActivePill(
                                      width: pillWidth,
                                      height: pillHeight,
                                      solidChrome: widget.solidChrome,
                                      dragging: _dragging,
                                      highlightX: highlightX,
                                      dragVelocity:
                                          _dragging ? _dragVelocity : 0.0,
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (
                                    var index = 0;
                                    index < destinations.length;
                                    index++
                                  )
                                    Expanded(
                                      child: _MobileNavDestination(
                                        icon: destinations[index].icon,
                                        label: destinations[index].label,
                                        selected:
                                            _dragging
                                                ? _hotIndex == index
                                                : widget.selectedIndex == index,
                                        draggingBar: _dragging,
                                        hot: _dragging && _hotIndex == index,
                                        solidChrome: widget.solidChrome,
                                        pillWidth: pillWidth,
                                        pillHeight: pillHeight,
                                        iconSize: iconSize,
                                        onTap: () {
                                          if (!widget.solidChrome) {
                                            _pulseController.pulse(peak: 1.9);
                                          }
                                          widget.onSelected(index);
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MobileNavDestination extends StatelessWidget {
  const _MobileNavDestination({
    required this.icon,
    required this.label,
    required this.selected,
    required this.draggingBar,
    required this.hot,
    required this.solidChrome,
    required this.pillWidth,
    required this.pillHeight,
    required this.iconSize,
    required this.onTap,
  });

  final OmniIconsData icon;
  final String label;
  final bool selected;
  final bool draggingBar;
  final bool hot;
  final bool solidChrome;
  final double pillWidth;
  final double pillHeight;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final tokens = MobileGlassTokens.of(env.brightness);

    final Color idleInk;
    final Color activeIconInk;
    final Color labelColor;
    final List<Shadow> textShadows;

    if (solidChrome) {
      idleInk = isLight ? const Color(0xFF5D6962) : const Color(0x99FFFFFF);
      activeIconInk =
          isLight ? const Color(0xFF1F3A14) : const Color(0xFF182013);
      labelColor = selected ? env.ink : idleInk;
      textShadows = const [];
    } else {
      idleInk = tokens.ink;
      activeIconInk = tokens.resolveActiveIconInk(
        brightness: env.brightness,
        accent: env.accent,
        accentInk: env.accentInk,
      );
      labelColor = selected ? tokens.inkActive : idleInk;
      textShadows = tokens.textShadows;
    }

    final iconColor = selected ? activeIconInk : idleInk;
    final iconScale =
        solidChrome ? 1.0 : (hot ? 1.20 : (selected ? 1.10 : 1.0));
    final iconLiftY =
        solidChrome ? 0.0 : (hot ? -2.0 : (selected ? -1.0 : 0.0));
    final itemOpacity = draggingBar && !hot ? 0.72 : 1.0;

    final itemColumn = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: pillWidth,
          height: pillHeight,
          child: Center(
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.navIconBounce),
              curve: MotionToken.navIconBounceCurve,
              transformAlignment: Alignment.center,
              transform:
                  (iconScale != 1.0 || iconLiftY != 0.0)
                      ? (Matrix4.identity()
                        ..translateByDouble(0.0, iconLiftY, 0.0, 1.0)
                        ..scaleByDouble(iconScale, iconScale, 1.0, 1.0))
                      : Matrix4.identity(),
              child: OmniIcon(
                icon: icon,
                size: iconSize,
                strokeWidth: selected ? 2.1 : 1.8,
                color: iconColor,
                shadows: solidChrome ? null : tokens.iconShadows,
              ),
            ),
          ),
        ),
        const SizedBox(height: _navItemGap),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _navLabelStyle(
            ink: labelColor,
            bold: !solidChrome || selected,
            shadows: textShadows,
          ),
        ),
      ],
    );

    return Tooltip(
      message: label,
      child: MobilePressable(
        semanticLabel: label,
        pressedScale: solidChrome ? 0.92 : 0.90,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: MotionToken.reduced(context, MotionToken.fast),
          opacity: itemOpacity,
          alwaysIncludeSemantics: true,
          child:
              !solidChrome && tokens.buttonPoolColor.a > 0
                  ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: FractionallySizedBox(
                            widthFactor: 0.78,
                            heightFactor: 0.86,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  colors: [
                                    tokens.buttonPoolColor,
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      itemColumn,
                    ],
                  )
                  : itemColumn,
        ),
      ),
    );
  }
}

class _MobileNavActivePill extends StatelessWidget {
  const _MobileNavActivePill({
    required this.width,
    required this.height,
    required this.solidChrome,
    required this.dragging,
    required this.highlightX,
    this.dragVelocity = 0.0,
  });

  final double width;
  final double height;
  final bool solidChrome;
  final bool dragging;
  final double highlightX;
  final double dragVelocity;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    if (solidChrome) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: MobileChromeTokens.activeFill(
            brightness: env.brightness,
            accent: env.accent,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SizedBox(width: width, height: height),
      );
    }

    final tokens = MobileGlassTokens.of(env.brightness);
    const beadRadius = 999.0;
    final radius = BorderRadius.circular(beadRadius);
    // 对齐 liquid.css:579-598, 647-686, 875-890：常态轻接触影，拖拽时抬升水滴并显青/粉色散边与强调色投影。
    final beadShadows = <BoxShadow>[
      BoxShadow(color: tokens.beadRimColor, spreadRadius: 0.5),
      BoxShadow(
        color: tokens.beadDropShadow,
        offset: Offset(0, dragging ? 3 : 1),
        blurRadius: dragging ? 8 : 2,
      ),
      if (dragging)
        BoxShadow(
          color: env.accent.withValues(alpha: isLight ? 0.28 : 0.36),
          offset: const Offset(0, 10),
          blurRadius: 14,
          spreadRadius: -8,
        ),
    ];

    final beadInnerShadows = <MobileInnerShadow>[
      MobileInnerShadow(tokens.beadTopInner, const Offset(0, 1.0), 1.5),
      MobileInnerShadow(
        tokens.beadBottomInner,
        const Offset(0, -1.5),
        tokens.beadBottomInnerBlur,
        tokens.beadBottomInnerSpread,
      ),
      if (dragging) ...[
        // 对齐 liquidRefract.ts：拖拽速度越快，透镜两侧青/粉色散偏移与柔和度越明显。
        MobileInnerShadow(
          tokens.beadCyanEdge,
          Offset((1.5 + dragVelocity.abs() * 0.22).clamp(1.5, 3.6), 0),
          (2.5 + dragVelocity.abs() * 0.12).clamp(2.5, 4.0),
        ),
        MobileInnerShadow(
          tokens.beadPinkEdge,
          Offset(-(1.5 + dragVelocity.abs() * 0.22).clamp(1.5, 3.6), 0),
          (2.5 + dragVelocity.abs() * 0.12).clamp(2.5, 4.0),
        ),
      ],
    ];

    final beadStack = Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: env.accent.withValues(
              alpha: dragging ? 0.08 : tokens.beadAccentAlpha,
            ),
            borderRadius: radius,
          ),
        ),
        if (tokens.playDropletTopGloss.a > 0)
          DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.playDropletTopGloss,
              borderRadius: radius,
            ),
          ),
        CustomPaint(
          painter: MobileGlassBeadSpecularPainter(
            highlightX: highlightX,
            isLight: isLight,
            peakColor: tokens.beadSpecularPeak,
            midColor: tokens.beadSpecularMid,
            bottomArcColor: tokens.beadBottomArc,
          ),
        ),
        CustomPaint(
          painter: MobileGlassInnerShadowPainter(
            radius: beadRadius,
            clipToRadius: false,
            shadows: beadInnerShadows,
          ),
        ),
      ],
    );

    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: MobileGlassOuterShadowPainter(
          radius: beadRadius,
          shadows: beadShadows,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child:
              dragging
                  ? BackdropFilter(
                    filter: ui.ImageFilter.compose(
                      outer: ColorFilter.matrix(
                        _beadLensColorMatrix(
                          saturation:
                              (1.7 + dragVelocity.abs() * 0.035).clamp(
                                1.7,
                                2.05,
                              ),
                          brightness:
                              (1.18 + dragVelocity.abs() * 0.008).clamp(
                                1.18,
                                1.26,
                              ),
                        ),
                      ),
                      inner: ui.ImageFilter.blur(
                        sigmaX: 0.4,
                        sigmaY: 0.4,
                        tileMode: TileMode.clamp,
                      ),
                    ),
                    child: beadStack,
                  )
                  : beadStack,
        ),
      ),
    );
  }
}

/// 生成水珠拖拽放大镜饱和度 + 亮度 5×4 矩阵（对齐 liquid.css:583 `saturate(1.7) brightness(1.18)`）。
List<double> _beadLensColorMatrix({
  required double saturation,
  required double brightness,
}) {
  const lumR = 0.2126;
  const lumG = 0.7152;
  const lumB = 0.0722;
  final invS = 1.0 - saturation;
  final r = invS * lumR;
  final g = invS * lumG;
  final b = invS * lumB;
  return <double>[
    (r + saturation) * brightness,
    g * brightness,
    b * brightness,
    0,
    0,
    r * brightness,
    (g + saturation) * brightness,
    b * brightness,
    0,
    0,
    r * brightness,
    g * brightness,
    (b + saturation) * brightness,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

const double _glassNavHorizontalPadding = 7;
const double _glassNavVerticalPadding = 6;
const double _solidNavHorizontalPadding = 6;
const double _solidNavVerticalPadding = 5;
const double _navItemGap = 2;
const double _navLabelHeightFactor = 1.1;

double _navPillLeft({
  required double bandWidth,
  required int selectedIndex,
  required int slotCount,
  required double pillWidth,
}) {
  final slotWidth = bandWidth / slotCount;
  return slotWidth * (selectedIndex + 0.5) - pillWidth / 2;
}

double _navPillTop(
  BuildContext context, {
  required double bandHeight,
  required double pillHeight,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: '甲',
      style: _navLabelStyle(ink: Colors.transparent, bold: false),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final labelExtent = painter.height;
  painter.dispose();
  final groupHeight = pillHeight + _navItemGap + labelExtent;
  return ((bandHeight - groupHeight) / 2).clamp(0.0, bandHeight).toDouble();
}

TextStyle _navLabelStyle({
  required Color ink,
  required bool bold,
  List<Shadow> shadows = const [],
}) {
  return TextStyle(
    color: ink,
    // 原型 `.bottom-nav small` 是 11px，不是标签档的 10px。
    fontSize: AppTypography.labelSmall,
    fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
    height: _navLabelHeightFactor,
    shadows: shadows.isEmpty ? null : shadows,
  );
}
