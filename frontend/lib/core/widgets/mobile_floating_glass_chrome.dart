import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_glass_filters.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';

/// 移动端底部导航坞与迷你播放器共用的光学液态玻璃承载件。
///
/// 材质对齐最新版样例 `home_optical_liquid_glass (1).html`：
/// 1. 本体只有一层极淡底色 + 单层 `BackdropFilter`（先 10dp 窄边缘 SDF 折射，再叠加
///    真实高斯微模糊 + 饱和度 + 亮度，导航坞与迷你播放器明暗两态统一启用）；
/// 2. 边缘为单层高光/色散内倒角（不再绘制 3dp 内壁细环，杜绝双层边框观感），外投影
///    走独立挖空画笔绘制在 `ClipRRect + BackdropFilter` 之后，不污染折射与模糊采样；
/// 3. 实底模式、系统高对比度或低性能模式自动去模糊、停折射并回落不透明表面。
class MobileFloatingGlassChrome extends StatefulWidget {
  const MobileFloatingGlassChrome({
    required this.borderRadius,
    required this.child,
    this.solid = false,
    this.miniPlayer = false,
    this.lifted = false,
    this.refract = false,
    this.ambientTint,
    super.key,
  });

  final double borderRadius;
  final Widget child;
  final bool solid;
  final bool miniPlayer;

  /// 交互期间的投影档：导航坞为拖拽/长按抬升，迷你播放器为播控按压。
  final bool lifted;

  /// 是否叠加 10dp 窄边缘 SDF 折射（最新版样例导航坞与迷你播放器均启用）。
  final bool refract;

  /// 迷你播放器在暗色实底模式下吸收 14% 封面环境色相（对齐 `chrome.css:44`）。
  final Color? ambientTint;

  @override
  State<MobileFloatingGlassChrome> createState() =>
      _MobileFloatingGlassChromeState();
}

class _MobileFloatingGlassChromeState extends State<MobileFloatingGlassChrome> {
  final GlobalKey _chromeKey = GlobalKey();
  Offset _globalOrigin = Offset.zero;
  Size _lastMeasuredSize = Size.zero;
  bool _originMeasured = false;
  bool _originSyncScheduled = false;

  @override
  void initState() {
    super.initState();
    if (widget.refract) {
      MobileGlassRefraction.readyListenable.addListener(_onRefractionReady);
      unawaited(MobileGlassRefraction.load());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.refract) {
      _scheduleOriginMeasure();
    }
  }

  @override
  void didUpdateWidget(MobileFloatingGlassChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refract != widget.refract) {
      if (widget.refract) {
        MobileGlassRefraction.readyListenable.addListener(_onRefractionReady);
        unawaited(MobileGlassRefraction.load());
      } else {
        MobileGlassRefraction.readyListenable.removeListener(
          _onRefractionReady,
        );
      }
    }
    if (oldWidget.solid != widget.solid ||
        oldWidget.borderRadius != widget.borderRadius) {
      _scheduleOriginMeasure();
    }
  }

  @override
  void dispose() {
    MobileGlassRefraction.readyListenable.removeListener(_onRefractionReady);
    super.dispose();
  }

  void _onRefractionReady() {
    if (!mounted) {
      return;
    }
    _scheduleOriginMeasure();
    setState(() {});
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
    final highContrast = MediaQuery.highContrastOf(context);
    final lowPerf = LowPerfScope.isLowPerf(context);
    final radius = BorderRadius.circular(widget.borderRadius);

    if (widget.solid) {
      return _buildSolidChrome(
        radius: radius,
        surfaceColor: MobileChromeTokens.surface(
          brightness: env.brightness,
          miniPlayer: widget.miniPlayer,
          ambientTint: widget.ambientTint,
        ),
        borderColor: MobileChromeTokens.line(
          env.brightness,
          miniPlayer: widget.miniPlayer,
        ),
        shadows: MobileChromeTokens.shadows(
          brightness: env.brightness,
          miniPlayer: widget.miniPlayer,
        ),
      );
    }

    if (highContrast || lowPerf) {
      final fallback = MobileGlassTokens.of(env.brightness);
      return _buildSolidChrome(
        radius: radius,
        surfaceColor: fallback.solidFill,
        borderColor: fallback.solidBorder,
        // 对齐 FLUTTER-GLASS.md §5：低性能/高对比降级态保留外投影以维持浮层层级感。
        shadows: MobileChromeTokens.shadows(
          brightness: env.brightness,
          miniPlayer: widget.miniPlayer,
        ),
      );
    }

    final tokens = MobileOpticalGlassTokens.of(env.brightness);
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final bodyColor = widget.miniPlayer ? tokens.miniBody : tokens.dockBody;
    final innerShadows =
        widget.miniPlayer
            ? tokens.miniInner
            : (widget.lifted ? tokens.dockLiftedInner : tokens.dockInner);
    final outerShadows =
        widget.miniPlayer
            ? (widget.lifted ? tokens.miniPressOuter : tokens.miniOuter)
            : (widget.lifted ? tokens.dockLiftedOuter : tokens.dockOuter);
    final sigma = widget.miniPlayer ? tokens.miniSigma : tokens.dockSigma;
    final saturation =
        widget.miniPlayer ? tokens.miniSaturation : tokens.dockSaturation;
    final brightness =
        widget.miniPlayer ? tokens.miniBrightness : tokens.dockBrightness;

    return LayoutBuilder(
      key: _chromeKey,
      builder: (context, constraints) {
        final stackFit = constraints.isTight ? StackFit.expand : StackFit.loose;
        final staticInnerLayers = Stack(
          fit: stackFit,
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
                  painter: MobileGlassInnerShadowPainter(
                    radius: widget.borderRadius,
                    shadows: innerShadows,
                    // 外层已由 ClipRRect 裁切，避免同几何二次抗锯齿裁切产生曲边细缝。
                    clipToRadius: false,
                  ),
                ),
              ),
            ),
            RepaintBoundary(child: widget.child),
          ],
        );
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
        if (widget.refract &&
            MobileGlassRefraction.supported &&
            (!_originMeasured || glassSize != _lastMeasuredSize) &&
            !glassSize.isEmpty) {
          _scheduleOriginMeasure();
        }

        return Stack(
          fit: stackFit,
          clipBehavior: Clip.none,
          children: [
            // RepaintBoundary 仅隔离玻璃主体与 BackdropFilter，严禁包住外阴影画笔，
            // 否则 Impeller 会把溢出胶囊边界的 (0, 18) blur 32 外阴影硬裁成四角暗三角。
            RepaintBoundary(
              child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: _resolveFilter(
                    glassSize: glassSize,
                    devicePixelRatio: devicePixelRatio,
                    sigma: sigma,
                    saturation: saturation,
                    brightness: brightness,
                  ),
                  child: staticInnerLayers,
                ),
              ),
            ),
            // 外环境影位于 BackdropFilter 之后且使用 evenOdd 挖空内部，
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

  ui.ImageFilter _resolveFilter({
    required Size glassSize,
    required double devicePixelRatio,
    required double sigma,
    required double saturation,
    required double brightness,
  }) {
    final baseFilter = liquidGlassBaseFilter(
      sigma: sigma,
      saturation: saturation,
      brightness: brightness,
    );
    if (widget.refract && _originMeasured && glassSize.width > 0) {
      // 严格遵循样例 CSS 滤镜顺序：`url(#*-bevel-refract) blur(...) saturate(...) brightness(...)`。
      // 着色器仅负责 10dp 窄边缘 SDF 位移，外层交由引擎原生高斯模糊与色彩矩阵处理，
      // 既保留迷你条 2.0/2.2dp 的丝滑模糊，又避免 5 点盒式模糊产生的边缘锯齿。
      final refraction = MobileGlassRefraction.filter(
        size: glassSize,
        globalOrigin: _globalOrigin,
        devicePixelRatio: devicePixelRatio,
        radius: widget.borderRadius,
        saturation: 1.0,
        brightness: 1.0,
        blurPx: 0.0,
        bezel: MobileOpticalRefraction.bezelFor(glassSize),
        baseScale:
            widget.miniPlayer
                ? MobileOpticalRefraction.miniPlayerMaxDisplacement
                : MobileOpticalRefraction.dockMaxDisplacement,
      );
      if (refraction != null) {
        return ui.ImageFilter.compose(outer: baseFilter, inner: refraction);
      }
    }
    return baseFilter;
  }

  Widget _buildSolidChrome({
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
          child: RepaintBoundary(child: widget.child),
        ),
      ),
    );
  }
}
