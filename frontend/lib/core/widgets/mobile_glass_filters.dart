import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;
import 'package:flutter/painting.dart';

/// 4×5 颜色矩阵：先按 Rec.709 权重调整饱和度 [saturation]，再缩放亮度 [brightness]。
List<double> liquidGlassSaturationBrightnessMatrix(
  double saturation,
  double brightness,
) {
  const lr = 0.2126;
  const lg = 0.7152;
  const lb = 0.0722;
  final inv = 1.0 - saturation;
  return <double>[
    (lr * inv + saturation) * brightness,
    lg * inv * brightness,
    lb * inv * brightness,
    0,
    0,
    lr * inv * brightness,
    (lg * inv + saturation) * brightness,
    lb * inv * brightness,
    0,
    0,
    lr * inv * brightness,
    lg * inv * brightness,
    (lb * inv + saturation) * brightness,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

/// 基础液态玻璃滤镜（不支持 `ImageFilter.shader` 的平台 / Web / 测试环境回落）。
///
/// 当 `sigma <= 0` 时直接返回零模糊的色彩矩阵滤镜，省去整趟高斯模糊渲染开销。
ui.ImageFilter liquidGlassBaseFilter({
  required double sigma,
  required double saturation,
  required double brightness,
}) {
  final colorFilter = ColorFilter.matrix(
    liquidGlassSaturationBrightnessMatrix(saturation, brightness),
  );
  if (sigma <= 0.01) {
    return colorFilter;
  }
  return ui.ImageFilter.compose(
    outer: colorFilter,
    inner: ui.ImageFilter.blur(
      sigmaX: sigma,
      sigmaY: sigma,
      // 对齐 Chromium `backdrop-filter: blur()` 的 kClamp 边界语义，避免胶囊边缘镜像反折暗边。
      tileMode: ui.TileMode.clamp,
    ),
  );
}

/// Impeller 胶囊边缘折射着色器管理（静态缓存零静止开销，仅交互脉冲时动态重建）。
abstract final class MobileGlassRefraction {
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  /// 着色器就绪信号：每次加载成功递增，供 `MobileFloatingGlassChrome` 监听。
  static final ValueNotifier<int> readyListenable = ValueNotifier<int>(0);

  /// 静止态滤镜小型 LRU 缓存（单屏最多 2 个玻璃承载件，容量 6 足以命中率 ~100%）。
  static final Map<String, ui.ImageFilter> _staticFilterCache =
      <String, ui.ImageFilter>{};
  static const int _maxCacheEntries = 6;

  static bool get supported =>
      !kIsWeb && _program != null && ui.ImageFilter.isShaderFilterSupported;

  /// 异步加载折射着色器；任何不支持或测试环境失败均静默回落基础档。
  static Future<void> load() {
    if (_program != null) {
      return Future<void>.value();
    }
    if (kIsWeb || !ui.ImageFilter.isShaderFilterSupported) {
      return Future<void>.value();
    }
    return _loading ??= _loadProgram();
  }

  static Future<void> _loadProgram() async {
    try {
      final program = await ui.FragmentProgram.fromAsset(
        'assets/shaders/lg_refract.frag',
      );
      _program = program;
      _staticFilterCache.clear();
      readyListenable.value = readyListenable.value + 1;
    } on Object {
      _program = null;
      _loading = null;
    }
  }

  /// 构造单 Pass 胶囊边缘折射 + 色彩矩阵滤镜。
  ///
  /// 当 `pulseMultiplier == 1.0`（静止态）时命中静态缓存，不重复分配 `FragmentShader`。
  static ui.ImageFilter? filter({
    required Size size,
    required Offset globalOrigin,
    required double devicePixelRatio,
    required double radius,
    required double saturation,
    required double brightness,
    double blurPx = 0.0,
    // 样例 `buildCapsuleRefractionMap`：bezel = min(16, r * 0.45) 与尺寸相关，
    // 必须由调用方按玻璃尺寸算好传入；baseScale 是 feDisplacementMap 的最大
    // 逻辑位移（120/255 × scale 14 ≈ 6.6dp）。
    required double bezel,
    required double baseScale,
    double pulseMultiplier = 1.0,
  }) {
    final program = _program;
    if (program == null || !supported || size.isEmpty) {
      return null;
    }
    final dpr = devicePixelRatio <= 0 ? 1.0 : devicePixelRatio;
    final effectiveScale = baseScale * pulseMultiplier;
    final isStatic = (pulseMultiplier - 1.0).abs() < 0.001;
    final cacheKey =
        isStatic
            ? '${size.width.round()}x${size.height.round()}'
                '@${globalOrigin.dx.round()},${globalOrigin.dy.round()}'
                '/${dpr.toStringAsFixed(2)}/${radius.round()}'
                '/${bezel.toStringAsFixed(1)}/${effectiveScale.toStringAsFixed(2)}'
                '/${saturation.toStringAsFixed(2)}/${brightness.toStringAsFixed(2)}'
                '/${blurPx.toStringAsFixed(2)}'
            : null;
    if (cacheKey != null) {
      final cached = _staticFilterCache[cacheKey];
      if (cached != null) {
        return cached;
      }
    }

    final shader =
        program.fragmentShader()
          ..setFloat(0, size.width * dpr)
          ..setFloat(1, size.height * dpr)
          ..setFloat(2, size.width * dpr)
          ..setFloat(3, size.height * dpr)
          ..setFloat(4, globalOrigin.dx * dpr)
          ..setFloat(5, globalOrigin.dy * dpr)
          ..setFloat(6, dpr)
          ..setFloat(7, radius * dpr)
          ..setFloat(8, bezel)
          ..setFloat(9, effectiveScale)
          ..setFloat(10, saturation)
          ..setFloat(11, brightness)
          ..setFloat(12, blurPx);
    final filter = ui.ImageFilter.shader(
      shader,
      filterQuality: ui.FilterQuality.medium,
    );

    if (cacheKey != null) {
      if (_staticFilterCache.length >= _maxCacheEntries) {
        _staticFilterCache.remove(_staticFilterCache.keys.first);
      }
      _staticFilterCache[cacheKey] = filter;
    }
    return filter;
  }
}
