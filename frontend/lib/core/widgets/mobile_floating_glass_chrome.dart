import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_glass_filters.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';

/// 交互触发式液态折射脉冲控制器（静止态零开销，仅触控/切页触发 900ms 阻尼波）。
class MobileGlassPulseController extends ChangeNotifier {
  double _peak = 1.9;
  int _generation = 0;

  double get peak => _peak;
  int get generation => _generation;

  /// 触发一次液态边缘折射脉冲（原型：点击 1.9、切页/拖拽 2.4、迷你条滑切 1.35）。
  void pulse({double peak = 1.9}) {
    _peak = peak;
    _generation++;
    notifyListeners();
  }
}

/// 移动端底部导航栏与迷你播放器共用的清透液态玻璃承载件（对齐 `liquid.css` v5/v6 与 `liquidRefract.ts`）。
///
/// 视觉与性能架构：
/// 1. 静止态零帧动画开销：Impeller 平台缓存静态 `lg_refract.frag` 滤镜（20dp 凸面边缘折射 +
///    微量 RGB 色散 + 单 Pass 色彩矩阵），中心区域平坦清透且仅 1 次纹理采样；
/// 2. 交互脉冲：仅当 [pulseController] 触发时播一次 900ms 阻尼回落波，播完即停；
/// 3. 单一边缘体系：去除叠加描边环，采用 4 层顺滑 `evenOdd` 内倒角（bevel）与 3 层外环境影，
///    外阴影绘制在 `ClipRRect + BackdropFilter` 之后（镂空内部）彻底避免阴影被折射进边缘；
/// 4. 实底模式、系统高对比度或低性能模式自动去模糊、停脉冲、回落清晰不透明表面。
class MobileFloatingGlassChrome extends StatefulWidget {
  const MobileFloatingGlassChrome({
    required this.borderRadius,
    required this.child,
    this.darkFillAlpha = 0.16,
    this.lightFillAlpha = 0.0,
    this.solid = false,
    this.miniPlayer = false,
    this.accentWash = false,
    this.lifted = false,
    this.coverTint,
    this.pulseController,
    super.key,
  });

  final double borderRadius;
  final double darkFillAlpha;
  final double lightFillAlpha;
  final Widget child;
  final bool solid;
  final bool miniPlayer;
  final bool accentWash;

  /// 正在播放的封面主色（`--np-tint`）。
  ///
  /// 样例 `liquid.css:957-959` 把它当环境色而非状态色：仅迷你播放器在非实底模式下
  /// 以 5% 铺满整条，`:active` 时随 `--lg-lift` 一起保留；用户选实底时整体不生效。
  final Color? coverTint;

  /// 按压或拖拽期间追加抬升投影（`liquid.css:948-952`）。
  final bool lifted;

  /// 可选的交互折射脉冲触发器。
  final MobileGlassPulseController? pulseController;

  @override
  State<MobileFloatingGlassChrome> createState() =>
      _MobileFloatingGlassChromeState();
}

class _MobileFloatingGlassChromeState extends State<MobileFloatingGlassChrome>
    with SingleTickerProviderStateMixin {
  final GlobalKey _chromeKey = GlobalKey();
  late final AnimationController _pulseAnim;
  final ValueNotifier<double> _pulseMultiplier = ValueNotifier<double>(1.0);
  double _activePeak = 1.9;
  Offset _globalOrigin = Offset.zero;
  Size _lastMeasuredSize = Size.zero;
  bool _originMeasured = false;
  bool _originSyncScheduled = false;

  /// `--np-tint` 的实际铺色：仅迷你播放器 + 非实底 + 已拿到封面主色时存在。
  ///
  /// 高对比度与低性能回落走实底承载件，但那是降级而非用户选中的实底模式，
  /// 因此这两条路径同样保留环境色。
  Color? get _ambientTint {
    if (!widget.miniPlayer || widget.solid || widget.coverTint == null) {
      return null;
    }
    return widget.coverTint!.withValues(alpha: 0.05);
  }

  @override
  void initState() {
    super.initState();
    _pulseAnim = AnimationController(
      vsync: this,
      duration: MotionToken.liquidPulse,
    )..addListener(_onPulseTick);
    widget.pulseController?.addListener(_onPulseRequested);
    MobileGlassRefraction.readyListenable.addListener(_onRefractionReady);
    unawaited(MobileGlassRefraction.load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleOriginMeasure();
  }

  @override
  void didUpdateWidget(MobileFloatingGlassChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pulseController != widget.pulseController) {
      oldWidget.pulseController?.removeListener(_onPulseRequested);
      widget.pulseController?.addListener(_onPulseRequested);
    }
    if (oldWidget.solid != widget.solid ||
        oldWidget.borderRadius != widget.borderRadius) {
      if (widget.solid && _pulseAnim.isAnimating) {
        _pulseAnim.stop();
        _pulseMultiplier.value = 1.0;
      }
      _scheduleOriginMeasure();
    }
  }

  @override
  void dispose() {
    widget.pulseController?.removeListener(_onPulseRequested);
    MobileGlassRefraction.readyListenable.removeListener(_onRefractionReady);
    _pulseAnim
      ..removeListener(_onPulseTick)
      ..dispose();
    _pulseMultiplier.dispose();
    super.dispose();
  }

  void _onRefractionReady() {
    if (!mounted) {
      return;
    }
    _scheduleOriginMeasure();
    setState(() {});
  }

  void _onPulseRequested() {
    if (!mounted ||
        widget.solid ||
        !MobileGlassRefraction.supported ||
        LowPerfScope.isLowPerf(context) ||
        MediaQuery.highContrastOf(context) ||
        MotionToken.prefersReduced(context)) {
      return;
    }
    _activePeak = widget.pulseController?.peak ?? 1.9;
    unawaited(_pulseAnim.forward(from: 0.0));
  }

  void _onPulseTick() {
    final s = _pulseAnim.value;
    if (s >= 1.0 || !_pulseAnim.isAnimating) {
      if (_pulseMultiplier.value != 1.0) {
        _pulseMultiplier.value = 1.0;
      }
      return;
    }
    // 严格对齐 liquidRefract.ts:115 阻尼水波公式。
    final k =
        1.0 +
        (_activePeak - 1.0) *
            math.exp(-4.2 * s) *
            (0.5 + 0.5 * math.cos(s * math.pi * 3.2));
    _pulseMultiplier.value = k;
  }

  void _scheduleOriginMeasure({int settleFrames = 0}) {
    if (_originSyncScheduled || !MobileGlassRefraction.supported) {
      return;
    }
    _originSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _originSyncScheduled = false;
      if (!mounted) {
        return;
      }
      final box = _chromeKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) {
        return;
      }
      final origin = box.localToGlobal(Offset.zero);
      final size = box.size;
      final moved = (origin - _globalOrigin).distance > 0.5;
      final resized = size != _lastMeasuredSize;
      if (!_originMeasured || moved || resized) {
        setState(() {
          _originMeasured = true;
          _globalOrigin = origin;
          _lastMeasuredSize = size;
        });
        // 入场滑移或键盘/旋屏过渡期间多跟踪最多 10 帧，避免 uOrigin 停在过渡半途。
        if (moved && settleFrames < 10) {
          _scheduleOriginMeasure(settleFrames: settleFrames + 1);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final tokens = MobileGlassTokens.of(env.brightness);
    final highContrast = MediaQuery.highContrastOf(context);
    final lowPerf = LowPerfScope.isLowPerf(context);
    final radius = BorderRadius.circular(widget.borderRadius);

    if (widget.solid) {
      return _buildSolidChrome(
        env: env,
        radius: radius,
        surfaceColor: MobileChromeTokens.surface(
          brightness: env.brightness,
          miniPlayer: widget.miniPlayer,
        ),
        borderColor: MobileChromeTokens.line(env.brightness),
        shadows: MobileChromeTokens.shadows(
          brightness: env.brightness,
          miniPlayer: widget.miniPlayer,
        ),
      );
    }

    if (highContrast || lowPerf) {
      return _buildSolidChrome(
        env: env,
        radius: radius,
        surfaceColor: tokens.solidFill,
        borderColor: tokens.solidBorder,
        shadows: tokens.outer,
      );
    }

    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final bodyColor = tokens.bodyFor(miniPlayer: widget.miniPlayer);
    final outerShadows =
        widget.lifted
            ? <BoxShadow>[...tokens.outer, tokens.liftShadow]
            : tokens.outer;

    final staticInnerLayers = Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              key: const ValueKey('omninest.mobile.glass-fill'),
              decoration: BoxDecoration(color: bodyColor),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: MobileGlassSheenPainter(
                degrees: tokens.sheenDegrees,
                colors: tokens.sheen,
                stops: tokens.sheenStops,
              ),
            ),
          ),
        ),
        if (widget.miniPlayer && tokens.miniTextPool.a > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: MobileGlassMiniTextPoolPainter(
                  color: tokens.miniTextPool,
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: MobileGlassCausticPainter(
                accent: env.accent,
                opacity: tokens.causticOpacity,
                softLight: tokens.causticSoftLight,
                topHighlight: tokens.causticTopHighlight,
                accentAlpha: tokens.causticAccentAlpha,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: MobileGlassInnerShadowPainter(
                radius: widget.borderRadius,
                shadows: tokens.inner,
                // 外层已由 ClipRRect 裁切，避免同几何二次抗锯齿裁切产生曲边细缝。
                clipToRadius: false,
              ),
            ),
          ),
        ),
        if (_ambientTint != null)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('omninest.mobile.glass-cover-tint'),
                decoration: BoxDecoration(color: _ambientTint),
              ),
            ),
          ),
        RepaintBoundary(child: widget.child),
      ],
    );

    return LayoutBuilder(
      key: _chromeKey,
      builder: (context, constraints) {
        final resolvedWidth =
            constraints.hasBoundedWidth
                ? constraints.maxWidth
                : _lastMeasuredSize.width;
        final resolvedHeight =
            constraints.hasBoundedHeight
                ? constraints.maxHeight
                : (_lastMeasuredSize.height > 0
                    ? _lastMeasuredSize.height
                    : (widget.miniPlayer ? 56.0 : 60.0));
        final glassSize = Size(resolvedWidth, resolvedHeight);
        if (MobileGlassRefraction.supported &&
            (!_originMeasured || glassSize != _lastMeasuredSize) &&
            !glassSize.isEmpty) {
          _scheduleOriginMeasure();
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            // RepaintBoundary 仅隔离玻璃主体与 BackdropFilter，严禁包住外阴影画笔，
            // 否则 Impeller 会把溢出胶囊边界的 (0, 18) blur 32 外阴影硬裁成四角暗三角。
            RepaintBoundary(
              child: ClipRRect(
                borderRadius: radius,
                child: ValueListenableBuilder<double>(
                  valueListenable: _pulseMultiplier,
                  child: staticInnerLayers,
                  builder: (context, multiplier, child) {
                    final refractionFilter =
                        (_originMeasured && glassSize.width > 0)
                            ? MobileGlassRefraction.filter(
                              size: glassSize,
                              globalOrigin: _globalOrigin,
                              devicePixelRatio: devicePixelRatio,
                              radius: widget.borderRadius,
                              saturation: tokens.saturation,
                              brightness: tokens.brightness,
                              blurPx: tokens.sigma,
                              pulseMultiplier: multiplier,
                            )
                            : null;
                    final filter =
                        refractionFilter ??
                        liquidGlassBaseFilter(
                          sigma: tokens.sigma,
                          saturation: tokens.saturation,
                          brightness: tokens.brightness,
                        );
                    return BackdropFilter(filter: filter, child: child);
                  },
                ),
              ),
            ),
            // 外环境影（及按压/拖拽抬升影）位于 BackdropFilter 之后且使用 evenOdd 挖空内部，
            // 既不被折射吸进边缘，也不受 RepaintBoundary 边界硬裁切。
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: MobileGlassOuterShadowPainter(
                    radius: widget.borderRadius,
                    shadows: outerShadows,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSolidChrome({
    required MobileEnvPalette env,
    required BorderRadius radius,
    required Color surfaceColor,
    required Color borderColor,
    required List<BoxShadow> shadows,
  }) {
    return CustomPaint(
      painter: MobileGlassOuterShadowPainter(
        radius: widget.borderRadius,
        shadows: shadows,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          key: const ValueKey('omninest.mobile.glass-fill'),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: radius,
            border: Border.all(color: borderColor),
          ),
          child: Stack(
            children: [
              if (widget.accentWash && widget.solid)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: const [0, 0.55],
                          colors: [
                            env.accent.withValues(alpha: 0.16),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (_ambientTint != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      key: const ValueKey('omninest.mobile.glass-cover-tint'),
                      decoration: BoxDecoration(color: _ambientTint),
                    ),
                  ),
                ),
              RepaintBoundary(child: widget.child),
            ],
          ),
        ),
      ),
    );
  }
}
