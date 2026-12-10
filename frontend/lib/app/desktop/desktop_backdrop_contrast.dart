import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/theme/backdrop_scrim_colors.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _adaptiveContrastKey = 'desktop.backdrop.adaptiveContrast';

final desktopBackdropAdaptiveContrastProvider =
    NotifierProvider<DesktopBackdropAdaptiveContrastController, bool>(
      DesktopBackdropAdaptiveContrastController.new,
    );

class DesktopBackdropAdaptiveContrastController extends Notifier<bool> {
  bool _disposed = false;
  bool _userSelected = false;

  @override
  bool build() {
    _disposed = false;
    _userSelected = false;
    ref.onDispose(() => _disposed = true);
    unawaited(_restore());
    return true;
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed || _userSelected) {
        return;
      }
      final saved = prefs.getBool(_adaptiveContrastKey);
      if (saved != null) {
        state = saved;
      }
    } on Object {
      // 偏好插件不可用时保持默认开启，壁纸可读性不应被存储故障关闭。
    }
  }

  Future<void> setEnabled(bool enabled) async {
    _userSelected = true;
    if (state == enabled) {
      return;
    }
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adaptiveContrastKey, enabled);
    } on Object {
      // 本次会话立即生效；写失败只影响下次启动的偏好恢复。
    }
  }
}

enum DesktopBackdropForegroundPolarity { light, dark }

class DesktopBackdropLuminanceSample {
  const DesktopBackdropLuminanceSample({
    required this.mean,
    required this.dark,
    required this.bright,
    required this.darkPixel,
    required this.brightPixel,
  });

  final double mean;
  final double dark;
  final double bright;
  final Color darkPixel;
  final Color brightPixel;

  static DesktopBackdropLuminanceSample? fromRgba(
    Uint8List bytes, {
    required int width,
    required int height,
  }) {
    if (width <= 0 || height <= 0 || bytes.length < width * height * 4) {
      return null;
    }
    final pixels = <(double, Color)>[];
    var total = 0.0;
    for (var index = 0; index + 3 < bytes.length; index += 4) {
      if (bytes[index + 3] < 128) {
        continue;
      }
      final color = Color.fromARGB(
        255,
        bytes[index],
        bytes[index + 1],
        bytes[index + 2],
      );
      final luminance = _relativeLuminance(color);
      pixels.add((luminance, color));
      total += luminance;
    }
    if (pixels.isEmpty) {
      return null;
    }
    pixels.sort((a, b) => a.$1.compareTo(b.$1));
    final darkIndex = ((pixels.length - 1) * 0.10).round();
    final brightIndex = ((pixels.length - 1) * 0.90).round();
    return DesktopBackdropLuminanceSample(
      mean: total / pixels.length,
      dark: pixels[darkIndex].$1,
      bright: pixels[brightIndex].$1,
      darkPixel: pixels[darkIndex].$2,
      brightPixel: pixels[brightIndex].$2,
    );
  }
}

class DesktopBackdropContrastStyle {
  const DesktopBackdropContrastStyle({
    required this.polarity,
    required this.veil,
    required this.top,
    required this.mid,
    required this.bottom,
    required this.contrastBoost,
  });

  final DesktopBackdropForegroundPolarity polarity;
  final Color veil;
  final Color top;
  final Color mid;
  final Color bottom;
  final double contrastBoost;

  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, mid, bottom],
    stops: const [0.0, 0.55, 1.0],
  );

  factory DesktopBackdropContrastStyle.resolve({
    required Color foreground,
    required Color secondaryForeground,
    DesktopBackdropLuminanceSample? sample,
  }) {
    final lightForeground = _relativeLuminance(foreground) > 0.179;
    final polarity =
        lightForeground
            ? DesktopBackdropForegroundPolarity.light
            : DesktopBackdropForegroundPolarity.dark;
    final veil =
        lightForeground ? DesktopPalette.veilDark : DesktopPalette.veilLight;
    final baseTop = BackdropScrimColors.contentTop;
    final baseMid = BackdropScrimColors.contentMid;
    final baseBottom = BackdropScrimColors.contentBottom;
    if (sample == null) {
      return DesktopBackdropContrastStyle(
        polarity: polarity,
        veil: veil,
        top: veil.withValues(alpha: baseTop.a),
        mid: veil.withValues(alpha: baseMid.a),
        bottom: veil.withValues(alpha: baseBottom.a),
        contrastBoost: 1,
      );
    }

    // 用均值亮度为主、最极值亮度为辅（35%）代表背景，避免 10% 亮云就把整幅暗色壁纸压黑。
    final extremeLuminance = lightForeground ? sample.bright : sample.dark;
    final representativeLuminance =
        (sample.mean + (extremeLuminance - sample.mean) * 0.35).clamp(0.0, 1.0);
    final veilLuminance = _relativeLuminance(veil);
    final primaryAlpha = _alphaForContrastLuminance(
      backgroundLuminance: representativeLuminance,
      foreground: foreground,
      veilLuminance: veilLuminance,
      target: 4.5,
    );
    final secondaryAlpha = _alphaForContrastLuminance(
      backgroundLuminance: representativeLuminance,
      foreground: secondaryForeground,
      veilLuminance: veilLuminance,
      target: 3.0,
    );
    final requiredAlpha = math.max(primaryAlpha, secondaryAlpha);
    final baseBottomAlpha = math.max(baseBottom.a, 0.0001);
    final contrastBoost = math
        .max(1.0, requiredAlpha / baseBottomAlpha)
        .clamp(1.0, lightForeground ? 2.2 : 3.2);
    // 浅色主题遇深色壁纸（如松林）时，中/下段不能被 0.24 压死，需按 4.5:1 所需
    // alpha 抬升浅色纸面薄纱，确保页面吸顶栏与眉标清晰可读。
    final bottomAlpha =
        lightForeground
            ? (baseBottomAlpha * contrastBoost).clamp(0.0, 0.56)
            : math
                .max(baseBottomAlpha * contrastBoost, requiredAlpha * 0.90)
                .clamp(0.0, 0.78);
    final midAlpha =
        lightForeground
            ? (baseMid.a * contrastBoost).clamp(0.0, 0.24)
            : math
                .max(baseMid.a * contrastBoost, requiredAlpha * 0.82)
                .clamp(0.0, 0.68);
    final topAlpha =
        lightForeground
            ? (baseTop.a * contrastBoost).clamp(0.0, 0.48)
            : math
                .max(baseTop.a * contrastBoost, requiredAlpha * 0.72)
                .clamp(0.0, 0.62);
    return DesktopBackdropContrastStyle(
      polarity: polarity,
      veil: veil,
      top: veil.withValues(alpha: topAlpha),
      mid: veil.withValues(alpha: midAlpha),
      bottom: veil.withValues(alpha: bottomAlpha),
      contrastBoost: contrastBoost,
    );
  }
}

class DesktopBackdropContrastLayer extends StatefulWidget {
  const DesktopBackdropContrastLayer({
    required this.enabled,
    required this.active,
    required this.foreground,
    required this.secondaryForeground,
    required this.child,
    this.sampleKey,
    super.key,
  });

  final bool enabled;
  final bool active;
  final Color foreground;
  final Color secondaryForeground;
  final Object? sampleKey;
  final Widget child;

  @override
  State<DesktopBackdropContrastLayer> createState() =>
      _DesktopBackdropContrastLayerState();
}

class _DesktopBackdropContrastLayerState
    extends State<DesktopBackdropContrastLayer> {
  static const Duration _sampleInterval = Duration(seconds: 4);
  static const double _sampleExtent = 64;

  final GlobalKey _boundaryKey = GlobalKey();
  Timer? _sampleTimer;
  DesktopBackdropLuminanceSample? _sample;
  bool _capturing = false;
  int _captureGeneration = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncSampling();
  }

  @override
  void didUpdateWidget(covariant DesktopBackdropContrastLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sampleKey != widget.sampleKey) {
      _sample = null;
      _captureGeneration++;
    }
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.active != widget.active ||
        oldWidget.sampleKey != widget.sampleKey) {
      _syncSampling();
    }
  }

  void _syncSampling() {
    _sampleTimer?.cancel();
    _sampleTimer = null;
    if (!widget.enabled || !widget.active) {
      _captureGeneration++;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled && widget.active) {
        unawaited(_capture());
      }
    });
    _sampleTimer = Timer.periodic(_sampleInterval, (_) {
      unawaited(_capture());
    });
  }

  Future<void> _capture() async {
    if (_capturing || !mounted || !widget.enabled || !widget.active) {
      return;
    }
    final renderObject = _boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty) {
      return;
    }
    final generation = _captureGeneration;
    _capturing = true;
    ui.Image? image;
    try {
      final longestSide = math.max(
        renderObject.size.width,
        renderObject.size.height,
      );
      final pixelRatio = (_sampleExtent / longestSide).clamp(0.02, 1.0);
      image = await renderObject.toImage(pixelRatio: pixelRatio);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null || !mounted || generation != _captureGeneration) {
        return;
      }
      final sample = DesktopBackdropLuminanceSample.fromRgba(
        Uint8List.view(data.buffer, data.offsetInBytes, data.lengthInBytes),
        width: image.width,
        height: image.height,
      );
      if (sample != null && mounted && generation == _captureGeneration) {
        setState(() => _sample = sample);
      }
    } on Object {
      // 平台纹理无法离屏捕获时保留 polarity 兜底，不把海报亮度冒充视频当前帧。
    } finally {
      image?.dispose();
      _capturing = false;
    }
  }

  @override
  void dispose() {
    _captureGeneration++;
    _sampleTimer?.cancel();
    _sampleTimer = null;
    _sample = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DesktopBackdropContrastStyle.resolve(
      foreground: widget.foreground,
      secondaryForeground: widget.secondaryForeground,
      sample: _sample,
    );
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(key: _boundaryKey, child: widget.child),
          if (widget.enabled)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: style.gradient),
              ),
            ),
        ],
      ),
    );
  }
}

double _relativeLuminance(Color color) {
  final red = _linearChannel(color.r);
  final green = _linearChannel(color.g);
  final blue = _linearChannel(color.b);
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}

double _linearChannel(double value) {
  final channel = value.clamp(0.0, 1.0);
  return channel <= 0.04045
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
}

double _alphaForContrastLuminance({
  required double backgroundLuminance,
  required Color foreground,
  required double veilLuminance,
  required double target,
}) {
  final foregroundLuminance = _relativeLuminance(foreground);
  if (_contrastRatio(backgroundLuminance, foregroundLuminance) >= target) {
    return 0;
  }
  var low = 0.0;
  var high = 1.0;
  for (var iteration = 0; iteration < 24; iteration++) {
    final alpha = (low + high) / 2;
    final composited =
        backgroundLuminance + (veilLuminance - backgroundLuminance) * alpha;
    if (_contrastRatio(composited, foregroundLuminance) >= target) {
      high = alpha;
    } else {
      low = alpha;
    }
  }
  return high;
}

double _contrastRatio(double firstLuminance, double secondLuminance) {
  return (math.max(firstLuminance, secondLuminance) + 0.05) /
      (math.min(firstLuminance, secondLuminance) + 0.05);
}
