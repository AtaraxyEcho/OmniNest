import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';

/// 按 CSS Image Values Level 3 规范在真实像素空间投影线性渐变起止点。
ui.Shader liquidGlassCssLinearShader({
  required Rect rect,
  required double degrees,
  required List<Color> colors,
  required List<double> stops,
}) {
  final radians = degrees * math.pi / 180.0;
  final dx = math.sin(radians);
  final dy = -math.cos(radians);
  final halfLength = (rect.width * dx.abs() + rect.height * dy.abs()) * 0.5;
  final center = rect.center;
  final delta = Offset(dx * halfLength, dy * halfLength);
  return ui.Gradient.linear(center - delta, center + delta, colors, stops);
}

/// 液态玻璃表面轻反光画笔（像素空间真实角度，暗态 135° / 浅态 180° 顶缘轻光）。
class MobileGlassSheenPainter extends CustomPainter {
  const MobileGlassSheenPainter({
    required this.degrees,
    required this.colors,
    required this.stops,
  });

  final double degrees;
  final List<Color> colors;
  final List<double> stops;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || colors.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = liquidGlassCssLinearShader(
          rect: rect,
          degrees: degrees,
          colors: colors,
          stops: stops,
        ),
    );
  }

  @override
  bool shouldRepaint(MobileGlassSheenPainter oldDelegate) {
    return oldDelegate.degrees != degrees ||
        !listEquals(oldDelegate.colors, colors) ||
        !listEquals(oldDelegate.stops, stops);
  }
}

/// CSS 语义的外侧投影与外细环画笔：使用单路径 `PathFillType.evenOdd` 镂空内部，
/// 杜绝 `Path.combine` 在 Impeller 圆角上的多边形锯齿，也避免阴影渗入 `BackdropFilter`。
class MobileGlassOuterShadowPainter extends CustomPainter {
  const MobileGlassOuterShadowPainter({
    required this.radius,
    required this.shadows,
  });

  final double radius;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty || size.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;
    final clampedRadius = radius.clamp(0.0, size.shortestSide / 2).toDouble();
    // 挖空洞微扩 0.25px 避开 ClipRRect 抗锯齿半透像素，彻底消除胶囊曲线边缘的 1px 暗缝。
    final hole = RRect.fromRectAndRadius(
      rect.inflate(0.25),
      Radius.circular(clampedRadius + 0.25),
    );
    final clipPath =
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(240))
          ..addRRect(hole);

    canvas.save();
    canvas.clipPath(clipPath);
    for (final shadow in shadows) {
      if (shadow.color.a <= 0) {
        continue;
      }
      final spread = shadow.spreadRadius;
      final shadowRadius = (clampedRadius + spread).clamp(0.0, double.infinity);
      final shifted = RRect.fromRectAndRadius(
        rect.shift(shadow.offset).inflate(spread),
        Radius.circular(shadowRadius),
      );
      final paint = Paint()..color = shadow.color;
      if (shadow.blurSigma > 0) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blurSigma);
      }
      canvas.drawRRect(shifted, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MobileGlassOuterShadowPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        !listEquals(oldDelegate.shadows, shadows);
  }
}

/// CSS `inset` 语义的内倒角阴影画笔：裁剪在圆角胶囊内部，用 `PathFillType.evenOdd` 环绘制。
class MobileGlassInnerShadowPainter extends CustomPainter {
  const MobileGlassInnerShadowPainter({
    required this.radius,
    required this.shadows,
    this.clipToRadius = true,
  });

  final double radius;
  final List<MobileInnerShadow> shadows;
  final bool clipToRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty || size.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;
    final clampedRadius = radius.clamp(0.0, size.shortestSide / 2).toDouble();
    final base = RRect.fromRectAndRadius(rect, Radius.circular(clampedRadius));
    final outerRect = rect.inflate(100);

    canvas.save();
    if (clipToRadius) {
      canvas.clipRRect(base);
    }
    for (final shadow in shadows) {
      if (shadow.color.a <= 0) {
        continue;
      }
      final holeRadius = (clampedRadius - shadow.spread).clamp(
        0.0,
        double.infinity,
      );
      final holeRect = rect.shift(shadow.offset).inflate(-shadow.spread);
      final ring =
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(outerRect)
            ..addRRect(
              RRect.fromRectAndRadius(holeRect, Radius.circular(holeRadius)),
            );
      final paint = Paint()..color = shadow.color;
      if (shadow.blur > 0) {
        // 严格对齐 CSS Gaussian blur-radius 换算（sigma = blur / 2）。
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blur * 0.5);
      }
      canvas.drawPath(ring, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MobileGlassInnerShadowPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.clipToRadius != clipToRadius ||
        !listEquals(oldDelegate.shadows, shadows);
  }
}

/// 液态玻璃椭圆焦散光晕画笔（对齐新版 `liquid.css:296-300, 765-770, 1041`）。
class MobileGlassCausticPainter extends CustomPainter {
  const MobileGlassCausticPainter({
    required this.accent,
    required this.opacity,
    required this.softLight,
    required this.topHighlight,
    required this.accentAlpha,
  });

  final Color accent;
  final double opacity;
  final bool softLight;
  final Color topHighlight;
  final double accentAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0) {
      return;
    }
    // 直接按 opacity 调制着色绘制，省去 saveLayer 离屏分配；
    // 同时避免 Flutter 中 BlendMode.softLight 在 BackdropFilter 透明子层上无法混合底图而发灰失效。
    final clampedOpacity = opacity.clamp(0.0, 1.0);
    final topColor = topHighlight.withValues(
      alpha: (topHighlight.a * clampedOpacity).clamp(0.0, 1.0),
    );
    final accentColor = accent.withValues(
      alpha: (accentAlpha * clampedOpacity).clamp(0.0, 1.0),
    );

    if (softLight) {
      // 浅态：锐利左上晶莹光斑 + 右下极淡强调色透光池（liquid.css:768-769）。
      _drawEllipseGradient(
        canvas: canvas,
        center: Offset(size.width * 0.14, size.height * -0.10),
        rx: size.width * 0.38,
        ry: size.height * 0.62,
        colors: [topColor, Colors.transparent],
        stops: const [0.0, 0.72],
      );
      _drawEllipseGradient(
        canvas: canvas,
        center: Offset(size.width * 0.92, size.height * 1.25),
        rx: size.width * 0.56,
        ry: size.height * 0.95,
        colors: [accentColor, Colors.transparent],
        stops: const [0.0, 0.72],
      );
    } else {
      // 暗态：宽幅左上冷白 + 右下强调色柔光（liquid.css:297-298）。
      _drawEllipseGradient(
        canvas: canvas,
        center: Offset(size.width * 0.12, size.height * -0.20),
        rx: size.width * 0.60,
        ry: size.height * 1.00,
        colors: [topColor, Colors.transparent],
        stops: const [0.0, 0.55],
      );
      _drawEllipseGradient(
        canvas: canvas,
        center: Offset(size.width * 0.92, size.height * 1.30),
        rx: size.width * 0.50,
        ry: size.height * 0.90,
        colors: [accentColor, Colors.transparent],
        stops: const [0.0, 0.70],
      );
    }
  }

  void _drawEllipseGradient({
    required Canvas canvas,
    required Offset center,
    required double rx,
    required double ry,
    required List<Color> colors,
    required List<double> stops,
  }) {
    if (rx <= 0 || ry <= 0) {
      return;
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(rx, ry);
    canvas.drawCircle(
      Offset.zero,
      1.0,
      Paint()..shader = ui.Gradient.radial(Offset.zero, 1.0, colors, stops),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MobileGlassCausticPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.opacity != opacity ||
        oldDelegate.softLight != softLight ||
        oldDelegate.topHighlight != topHighlight ||
        oldDelegate.accentAlpha != accentAlpha;
  }
}

/// 深色迷你播放器文案椭圆暗底池（对齐 `liquid.css:1044` `90% 140% at 35% 60%`）。
class MobileGlassMiniTextPoolPainter extends CustomPainter {
  const MobileGlassMiniTextPoolPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || color.a <= 0) {
      return;
    }
    final rx = size.width * 0.90;
    final ry = size.height * 1.40;
    canvas.save();
    canvas.translate(size.width * 0.35, size.height * 0.60);
    canvas.scale(rx, ry);
    canvas.drawCircle(
      Offset.zero,
      1.0,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1.0,
          [color, Colors.transparent],
          const [0.0, 0.78],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MobileGlassMiniTextPoolPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// 底栏水滴滑块动态镜面月牙高光画笔（对齐 `liquid.css:593-598, 681-686`）。
///
/// [highlightX] 范围 0.18..0.82，随滑块在底栏中的水平位置响应顶部固定光源偏移。
class MobileGlassBeadSpecularPainter extends CustomPainter {
  const MobileGlassBeadSpecularPainter({
    required this.highlightX,
    required this.isLight,
    required this.peakColor,
    required this.midColor,
    required this.bottomArcColor,
  });

  final double highlightX;
  final bool isLight;
  final Color peakColor;
  final Color midColor;
  final Color bottomArcColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final hx = highlightX.clamp(0.18, 0.82);
    if (isLight) {
      // 浅态：顶部 10×3 锐利镜面点 + 对角底缘 14×4 透射回光（liquid.css:682-683）。
      _drawEllipse(
        canvas,
        center: Offset(size.width * hx, size.height * 0.19),
        rx: 10.0,
        ry: 3.0,
        colors: [peakColor, Colors.transparent],
        stops: const [0.0, 1.0],
      );
      _drawEllipse(
        canvas,
        center: Offset(size.width * (1.0 - hx), size.height * 0.86),
        rx: 14.0,
        ry: 4.0,
        colors: [bottomArcColor, Colors.transparent],
        stops: const [0.0, 1.0],
      );
    } else {
      // 暗态：顶部 34%×20% 柔月牙高光（liquid.css:594）。
      _drawEllipse(
        canvas,
        center: Offset(size.width * hx, size.height * 0.19),
        rx: size.width * 0.34,
        ry: size.height * 0.20,
        colors: [peakColor, midColor, Colors.transparent],
        stops: const [0.0, 0.55, 1.0],
      );
    }
  }

  void _drawEllipse(
    Canvas canvas, {
    required Offset center,
    required double rx,
    required double ry,
    required List<Color> colors,
    required List<double> stops,
  }) {
    if (rx <= 0 || ry <= 0) {
      return;
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(rx, ry);
    canvas.drawCircle(
      Offset.zero,
      1.0,
      Paint()..shader = ui.Gradient.radial(Offset.zero, 1.0, colors, stops),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MobileGlassBeadSpecularPainter oldDelegate) {
    return oldDelegate.highlightX != highlightX ||
        oldDelegate.isLight != isLight ||
        oldDelegate.peakColor != peakColor ||
        oldDelegate.midColor != midColor ||
        oldDelegate.bottomArcColor != bottomArcColor;
  }
}

/// 迷你播放器高光实心强调色圆滴播放钮画笔（对齐原型 `liquid.css:547-553` + `polish.css:37`）。
///
/// 采用 94% 实心 `--accent` 液滴底色配顶缘镜面高光与柔和反光倒角，保证在任意海报/壁纸之上具备高对比主 CTA 焦点。
class MobileGlassPlayDropletPainter extends CustomPainter {
  const MobileGlassPlayDropletPainter({
    required this.accent,
    required this.isLight,
    required this.tokens,
  });

  final Color accent;
  final bool isLight;
  final MobileGlassTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;

    // 1. 94% 实心强调色圆滴本体（对齐 liquid.css:547 `color-mix(in srgb, var(--accent) 94%, transparent)`）。
    canvas.drawRect(rect, Paint()..color = accent.withValues(alpha: 0.94));

    // 2. 顶部柔亮镜面光斑 + 右下极轻反射光点，塑造立体液滴质感。
    final topSpot = Rect.fromCenter(
      center: Offset(size.width * 0.42, size.height * 0.24),
      width: size.width * 0.62,
      height: size.height * 0.34,
    );
    canvas.drawOval(
      topSpot,
      Paint()
        ..shader = ui.Gradient.radial(
          topSpot.center,
          topSpot.width * 0.55,
          [
            Colors.white.withValues(alpha: isLight ? 0.42 : 0.34),
            Colors.transparent,
          ],
        ),
    );

    // 3. 细腻内倒角环（顶亮底沉）。
    final rimRect = rect.deflate(0.55);
    canvas.drawOval(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = ui.Gradient.sweep(
          rect.center,
          [
            Colors.white.withValues(alpha: 0.14),
            tokens.playDropletCounterGlint,
            tokens.playDropletBottomShade,
            Colors.white.withValues(alpha: 0.18),
            tokens.playDropletTopHighlight,
            Colors.white.withValues(alpha: 0.14),
          ],
          const [0.0, 0.18, 0.32, 0.54, 0.75, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(MobileGlassPlayDropletPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.isLight != isLight ||
        oldDelegate.tokens != tokens;
  }
}
