import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/theme/backdrop_scrim_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 移动端极光 4-orb 动态氛围背景（对齐原型 Live Aurora 壁纸）。
///
/// 使用 `RepaintBoundary` 隔离重绘区域；在低性能模式或系统开启减少动效时
/// 自动停留在静帧，避免中低端设备 GPU 持续高负载。
class LiveAuroraBackdrop extends StatefulWidget {
  const LiveAuroraBackdrop({this.paused = false, super.key});

  final bool paused;

  @override
  State<LiveAuroraBackdrop> createState() => _LiveAuroraBackdropState();
}

class _LiveAuroraBackdropState extends State<LiveAuroraBackdrop>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// 极光为 14-20s 慢漂移，按 ~20fps（0.0025 步进）量化重绘相位即可丝滑呈现，
  /// 避免办公模式核显在 60/120Hz 刷新率下每帧全屏重画 4 层 screen 光团并反复触发全窗模糊失效。
  static const int _phaseBuckets = 320;

  late final AnimationController _controller;
  final ValueNotifier<double> _quantizedPhase = ValueNotifier<double>(0.0);
  int _lastBucket = -1;
  bool _appVisible = true;
  bool _wheelScrolling = DesktopScrollMotion.isWheelScrolling;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DesktopScrollMotion.wheelScrollingListenable.addListener(
      _onWheelScrollingChanged,
    );
    _controller = AnimationController(
      vsync: this,
      duration: MotionToken.ambientDrift,
    )..addListener(_onAnimationTick);
  }

  void _onWheelScrollingChanged() {
    final next = DesktopScrollMotion.isWheelScrolling;
    if (next == _wheelScrolling) {
      return;
    }
    _wheelScrolling = next;
    if (mounted) {
      _syncPlayback();
    }
  }

  void _onAnimationTick() {
    final bucket = (_controller.value * _phaseBuckets).floor();
    if (bucket == _lastBucket) {
      return;
    }
    _lastBucket = bucket;
    _quantizedPhase.value = (bucket / _phaseBuckets) * math.pi * 2;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible == _appVisible) {
      return;
    }
    _appVisible = visible;
    if (mounted) {
      _syncPlayback();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  @override
  void didUpdateWidget(LiveAuroraBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paused != widget.paused) {
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    final shouldPause =
        !_appVisible ||
        widget.paused ||
        _wheelScrolling ||
        LowPerfScope.isLowPerf(context) ||
        MotionToken.prefersReduced(context);
    if (shouldPause) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    } else {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    DesktopScrollMotion.wheelScrollingListenable.removeListener(
      _onWheelScrollingChanged,
    );
    WidgetsBinding.instance.removeObserver(this);
    _controller
      ..removeListener(_onAnimationTick)
      ..dispose();
    _quantizedPhase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // AppBackdropHost 位于 MobileAppShell 之上，根 Theme 可能未挂载 MobileEnvPalette，
    // 直接按当前 Theme 亮度取对应极性色板，避免浅色模式下误回退为深色极光画布。
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final env = isDark ? MobileEnvPalette.dark : MobileEnvPalette.light;
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _quantizedPhase,
        builder: (context, phase, _) {
          return CustomPaint(
            painter: _AuroraOrbsPainter(
              phase: phase,
              baseColor: env.stage,
              accentColor: env.accent,
              accentInkColor: env.accentInk,
              isDark: env.brightness == Brightness.dark,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _AuroraOrbsPainter extends CustomPainter {
  const _AuroraOrbsPainter({
    required this.phase,
    required this.baseColor,
    required this.accentColor,
    required this.accentInkColor,
    required this.isDark,
  });

  final double phase;
  final Color baseColor;
  final Color accentColor;
  final Color accentInkColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (isDark) {
      // 对齐原型 desktop/extra.css:116-118 极光深海辐射底色 + 四色 screen 光团。
      final bgPaint =
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(0.0, 1.4),
              radius: 1.45,
              colors: [AuroraOrbColors.baseGlow, AuroraOrbColors.baseDeep],
              stops: [0.0, 0.7],
            ).createShader(rect);
      canvas.drawRect(rect, bgPaint);
    } else {
      canvas.drawRect(rect, Paint()..color = baseColor);
    }

    final shortest = size.shortestSide;
    final blend = isDark ? BlendMode.screen : BlendMode.srcOver;
    final orbs = <(Offset, double, Color)>[
      (
        Offset(
          size.width * (0.18 + 0.08 * math.sin(phase)),
          size.height * (0.16 + 0.06 * math.cos(phase)),
        ),
        shortest * 0.66,
        AuroraOrbColors.orbTeal.withValues(alpha: isDark ? 0.56 : 0.24),
      ),
      (
        Offset(
          size.width * (0.82 + 0.07 * math.cos(phase * 0.78 + 1.1)),
          size.height * (0.30 + 0.08 * math.sin(phase * 0.78 + 1.1)),
        ),
        shortest * 0.62,
        AuroraOrbColors.orbCobalt.withValues(alpha: isDark ? 0.54 : 0.20),
      ),
      (
        Offset(
          size.width * (0.36 + 0.09 * math.cos(phase * 0.64 + 2.4)),
          size.height * (0.80 + 0.06 * math.sin(phase * 0.64 + 2.4)),
        ),
        shortest * 0.64,
        AuroraOrbColors.orbViolet.withValues(alpha: isDark ? 0.42 : 0.16),
      ),
      (
        Offset(
          size.width * (0.76 + 0.06 * math.sin(phase * 0.55 + 3.8)),
          size.height * (0.84 + 0.05 * math.cos(phase * 0.55 + 3.8)),
        ),
        shortest * 0.44,
        AuroraOrbColors.orbAmber.withValues(alpha: isDark ? 0.30 : 0.14),
      ),
    ];

    for (final (center, radius, color) in orbs) {
      final paint =
          Paint()
            ..blendMode = blend
            ..shader = RadialGradient(
              colors: [
                color,
                color.withValues(alpha: color.a * 0.45),
                color.withValues(alpha: 0),
              ],
              stops: const [0.0, 0.52, 1.0],
            ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_AuroraOrbsPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.baseColor != baseColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isDark != isDark;
  }
}
