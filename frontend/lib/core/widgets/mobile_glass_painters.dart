import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';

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
    // 严格遵循 CSS `box-shadow` 叠层规范：列表末项在最底层、首项在最顶层。
    for (final shadow in shadows.reversed) {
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
      if (shadow.blurRadius > 0) {
        // 严格对齐 CSS Gaussian blur-radius 换算（sigma = blur / 2）。
        paint.maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          shadow.blurRadius * 0.5,
        );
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
    // 严格遵循 CSS `box-shadow` 叠层规范：先绘底层深影，最后绘顶层亮白高光边，
    // 避免深灰/黑色内影反压在白色高光边之上。
    for (final shadow in shadows.reversed) {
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

/// 椭圆径向渐变画笔：还原 CSS `radial-gradient(<rx> <ry> at 50% <cy>, ...)` 的
/// 显式双半径语义（Flutter 的 `RadialGradient.radius` 只按短边取圆，做不出椭圆）。
class MobileGlassEllipseGradientPainter extends CustomPainter {
  const MobileGlassEllipseGradientPainter({
    required this.colors,
    required this.stops,
    required this.centerY,
    required this.radius,
    this.centerX = 0.5,
    this.radiusX,
  });

  final List<Color> colors;
  final List<double> stops;

  /// 渐变中心在高度上的占比。
  final double centerY;

  /// 渐变中心在宽度上的占比（样例默认 `at 50% <cy>`）。
  final double centerX;

  /// 椭圆双半径相对盒子宽高的倍率。
  final double radius;

  /// 横向半径倍率；为空时与 [radius] 相同。
  final double? radiusX;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || colors.isEmpty) {
      return;
    }
    final rx = size.width * (radiusX ?? radius);
    final ry = size.height * radius;
    if (rx <= 0 || ry <= 0) {
      return;
    }
    canvas.save();
    canvas.translate(size.width * centerX, size.height * centerY);
    canvas.scale(rx, ry);
    canvas.drawCircle(
      Offset.zero,
      1.0,
      Paint()..shader = ui.Gradient.radial(Offset.zero, 1.0, colors, stops),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MobileGlassEllipseGradientPainter oldDelegate) {
    return oldDelegate.centerY != centerY ||
        oldDelegate.centerX != centerX ||
        oldDelegate.radius != radius ||
        oldDelegate.radiusX != radiusX ||
        !listEquals(oldDelegate.colors, colors) ||
        !listEquals(oldDelegate.stops, stops);
  }
}
