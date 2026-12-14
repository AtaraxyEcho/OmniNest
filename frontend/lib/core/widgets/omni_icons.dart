import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// 圆形图元（对应原型 SVG 的 circle 元素）。
class OmniIconCircle {
  const OmniIconCircle(this.cx, this.cy, this.r);
  final double cx;
  final double cy;
  final double r;
}

/// 圆角矩形图元（对应原型 SVG 的 rect 元素）。
class OmniIconRect {
  const OmniIconRect(this.x, this.y, this.width, this.height, this.radius);
  final double x;
  final double y;
  final double width;
  final double height;
  final double radius;
}

/// 描边图标数据：24×24 视口内的 SVG 路径与图元集合。
class OmniIconsData {
  const OmniIconsData({
    this.paths = const <String>[],
    this.circles = const <OmniIconCircle>[],
    this.rects = const <OmniIconRect>[],
  });
  final List<String> paths;
  final List<OmniIconCircle> circles;
  final List<OmniIconRect> rects;
}

/// 与设计原型完全一致的 1.8px 圆头描边图标集。
///
/// 路径数据逐一移植自原型 Icon 组件的 SVG path/circle/rect；渲染时按
/// [size]/24 缩放，描边宽同步缩放，保证任意尺寸下笔画比例不变。
abstract final class OmniIcons {
  static const OmniIconsData home = OmniIconsData(
    paths: ['M3 10.5 12 3l9 7.5', 'M5.5 9v11h13V9M9 20v-6h6v6'],
  );
  static const OmniIconsData library = OmniIconsData(
    paths: ['M4 5h5v14H4zM10.5 5h5v14h-5zM17 6l3-1 3.4 13-3 1z'],
  );
  static const OmniIconsData book = OmniIconsData(
    paths: [
      'M4 5.5A3.5 3.5 0 0 1 7.5 2H12v18H7.5A3.5 3.5 0 0 0 4 23z',
      'M20 5.5A3.5 3.5 0 0 0 16.5 2H12v18h4.5a3.5 3.5 0 0 1 3.5 3z',
    ],
  );
  static const OmniIconsData folder = OmniIconsData(
    paths: ['M3 6h7l2 2h9v11H3z'],
  );
  static const OmniIconsData search = OmniIconsData(
    paths: ['m16.5 16.5 4.5 4.5'],
    circles: [OmniIconCircle(11, 11, 7)],
  );
  static const OmniIconsData bell = OmniIconsData(
    // 等效重画：顶弧 + 两侧下行 + 底缘，避免小半径连续 arc 的描边畸变。
    paths: [
      'M12 3a6 6 0 0 0-6 6v3l-1.8 3.2c-.4.7.1 1.8 1 1.8h13.6c.9 0 1.4-1.1 1-1.8L18 12V9a6 6 0 0 0-6-6z',
      'M10 20a2 2 0 0 0 4 0',
    ],
  );
  static const OmniIconsData clock = OmniIconsData(
    paths: ['M12 7v5l3 2'],
    circles: [OmniIconCircle(12, 12, 9)],
  );
  static const OmniIconsData sun = OmniIconsData(
    paths: [
      'M12 2v2m0 16v2M4.9 4.9l1.4 1.4m11.4 11.4 1.4 1.4M2 12h2m16 0h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4',
    ],
    circles: [OmniIconCircle(12, 12, 4)],
  );
  static const OmniIconsData moon = OmniIconsData(
    paths: ['M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z'],
  );
  static const OmniIconsData cloud = OmniIconsData(
    paths: ['M7 18h11a4 4 0 0 0 .5-8 7 7 0 0 0-13.4 2A3 3 0 0 0 7 18z'],
  );
  static const OmniIconsData rain = OmniIconsData(
    paths: [
      'M7 15h11a4 4 0 0 0 .5-8 7 7 0 0 0-13.4 2A3 3 0 0 0 7 15z',
      'M9 18l-1 3M13 18l-1 3M17 18l-1 3',
    ],
  );
  static const OmniIconsData snow = OmniIconsData(
    paths: [
      'M7 15h11a4 4 0 0 0 .5-8 7 7 0 0 0-13.4 2A3 3 0 0 0 7 15z',
      'M8 19.5h.01M12 19.5h.01M16 19.5h.01M10 21.5h.01M14 21.5h.01',
    ],
  );
  static const OmniIconsData storm = OmniIconsData(
    paths: [
      'M7 15h11a4 4 0 0 0 .5-8 7 7 0 0 0-13.4 2A3 3 0 0 0 7 15z',
      'm13 15-2 4h3l-2 4',
    ],
  );
  static const OmniIconsData haze = OmniIconsData(
    paths: [
      'M7 15h11a4 4 0 0 0 .5-8 7 7 0 0 0-13.4 2A3 3 0 0 0 7 15z',
      'M5 19h14M7 22h10',
    ],
  );
  static const OmniIconsData play = OmniIconsData(paths: ['m8 5 11 7-11 7z']);
  static const OmniIconsData pause = OmniIconsData(paths: ['M8 5v14M16 5v14']);
  static const OmniIconsData next = OmniIconsData(
    paths: ['M6 5l9 7-9 7zM18 5v14'],
  );
  static const OmniIconsData previous = OmniIconsData(
    paths: ['M18 5l-9 7 9 7zM6 5v14'],
  );
  static const OmniIconsData chevron = OmniIconsData(paths: ['m9 5 7 7-7 7']);

  /// 样例返回钮用的是左尖括号（原形 `m15 18-6-6 6-6`），不是带杆的箭头；
  /// 这里按本仓 24 格与 [chevron] 镜像同尺寸。
  static const OmniIconsData chevronLeft = OmniIconsData(
    paths: ['m15 5-7 7 7 7'],
  );
  static const OmniIconsData down = OmniIconsData(paths: ['m6 9 6 6 6-6']);
  static const OmniIconsData more = OmniIconsData(
    paths: ['M5 12h.01M12 12h.01M19 12h.01'],
  );
  static const OmniIconsData bookmark = OmniIconsData(
    paths: [
      'M6.5 4.5A1.5 1.5 0 0 1 8 3h8a1.5 1.5 0 0 1 1.5 1.5V21L12 17.7 6.5 21z',
    ],
  );

  static const OmniIconsData heart = OmniIconsData(
    paths: [
      'M20.8 5.7a5.5 5.5 0 0 0-7.8 0L12 6.8l-1.1-1.1a5.5 5.5 0 0 0-7.8 7.8L12 22l8.8-8.5a5.5 5.5 0 0 0 0-7.8z',
    ],
  );
  static const OmniIconsData grid = OmniIconsData(
    paths: ['M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z'],
  );
  static const OmniIconsData list = OmniIconsData(
    paths: ['M9 6h12M9 12h12M9 18h12'],
    circles: [
      OmniIconCircle(4, 6, 1),
      OmniIconCircle(4, 12, 1),
      OmniIconCircle(4, 18, 1),
    ],
  );
  static const OmniIconsData plus = OmniIconsData(paths: ['M12 5v14M5 12h14']);
  static const OmniIconsData device = OmniIconsData(
    paths: ['M8 21h8M12 15v6'],
    rects: [OmniIconRect(4, 3, 16, 12, 2)],
  );
  static const OmniIconsData settings = OmniIconsData(
    // 与原型账户抽屉/播放设置/通知设置一致的齿轮轮廓（src/desktop/icons.tsx）。
    paths: [
      'M19 12a7 7 0 0 0-.1-1l2-1.6-2-3.5-2.5 1A7 7 0 0 0 14.7 6L14.3 3h-4.1L9.8 6a7 7 0 0 0-1.7 1L5.5 6 3.5 9.5l2.2 1.6a7 7 0 0 0 0 2L3.5 14.6l2 3.5 2.6-1a7 7 0 0 0 1.7 1l.4 3h4.1l.4-3a7 7 0 0 0 1.7-1l2.5 1 2-3.5-2-1.6a7 7 0 0 0 .1-1z',
    ],
    circles: [OmniIconCircle(12, 12, 3)],
  );
  static const OmniIconsData image = OmniIconsData(
    paths: ['m3 17 5-5 4 4 3-3 6 6'],
    circles: [OmniIconCircle(8, 9, 2)],
    rects: [OmniIconRect(3, 4, 18, 16, 2)],
  );
  static const OmniIconsData film = OmniIconsData(
    paths: ['M7 4v16M17 4v16M3 9h4m10 0h4M3 15h4m10 0h4'],
    rects: [OmniIconRect(3, 4, 18, 16, 2)],
  );
  static const OmniIconsData music = OmniIconsData(
    paths: ['M9 18V5l10-2v13'],
    circles: [OmniIconCircle(6, 18, 3), OmniIconCircle(16, 16, 3)],
  );
  static const OmniIconsData arrow = OmniIconsData(paths: ['m15 18-6-6 6-6']);
  static const OmniIconsData share = OmniIconsData(
    paths: ['m8.6 10.5 6.8-4M8.6 13.5l6.8 4'],
    circles: [
      OmniIconCircle(18, 5, 3),
      OmniIconCircle(6, 12, 3),
      OmniIconCircle(18, 19, 3),
    ],
  );
  static const OmniIconsData download = OmniIconsData(
    paths: ['M12 3v12m-5-5 5 5 5-5M4 21h16'],
  );
  static const OmniIconsData close = OmniIconsData(
    paths: ['M5 5l14 14M19 5 5 19'],
  );
  static const OmniIconsData trash = OmniIconsData(
    paths: [
      'M4 7h16',
      'M9 7V4.5h6V7',
      'M6.5 7 7.6 20h8.8L17.5 7',
      'M10 11v6M14 11v6',
    ],
  );
  static const OmniIconsData queue = OmniIconsData(
    paths: ['M3 6h12M3 12h12M3 18h7', 'M17 14v6l5-3z'],
  );
  static const OmniIconsData orderPlay = OmniIconsData(
    paths: ['M3 12h13', 'm12 6 6 6-6 6', 'M21 5v14'],
  );
  static const OmniIconsData shuffle = OmniIconsData(
    paths: [
      'M3 7h3c5 0 7 10 12 10h3',
      'M18 14l3 3-3 3',
      'M3 17h3c2.4 0 4.2-2.2 6-5 1.8-2.8 3.6-5 6-5h3',
      'M18 4l3 3-3 3',
    ],
  );
  static const OmniIconsData repeat = OmniIconsData(
    paths: [
      'm17 2 3 3-3 3M20 5H7a4 4 0 0 0-4 4v1M7 22l-3-3 3-3M4 19h13a4 4 0 0 0 4-4v-1',
    ],
  );
  static const OmniIconsData repeatOne = OmniIconsData(
    paths: [
      'm17 2 3 3-3 3M20 5H7a4 4 0 0 0-4 4v1M7 22l-3-3 3-3M4 19h13a4 4 0 0 0 4-4v-1',
      'M11 10.5l1.5-1v6',
    ],
  );
  static const OmniIconsData sparkle = OmniIconsData(
    paths: [
      'M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z',
    ],
  );
  static const OmniIconsData check = OmniIconsData(paths: ['m5 12 4 4L19 6']);
  static const OmniIconsData pin = OmniIconsData(
    paths: ['M12 21s-6-5.2-6-10a6 6 0 1 1 12 0c0 4.8-6 10-6 10z'],
    circles: [OmniIconCircle(12, 11, 2)],
  );
  static const OmniIconsData eye = OmniIconsData(
    paths: ['M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6-10-6-10-6z'],
    circles: [OmniIconCircle(12, 12, 2.5)],
  );
  static const OmniIconsData type = OmniIconsData(
    paths: ['M4 7V5h16v2M12 5v14M9 19h6'],
  );
  static const OmniIconsData highlight = OmniIconsData(
    paths: ['m9 11 6 6M4 20l4-1 11-11-3-3L5 16zM14 6l4 4'],
  );
  static const OmniIconsData rotate = OmniIconsData(
    paths: ['M20 11a8 8 0 1 0-2.3 6.3M20 4v7h-7'],
  );
  static const OmniIconsData info = OmniIconsData(
    paths: ['M12 11v6M12 7.5v.01'],
    circles: [OmniIconCircle(12, 12, 9)],
  );
  static const OmniIconsData undo = OmniIconsData(
    paths: ['M9 14 4 9l5-5M4 9h10a6 6 0 0 1 0 12h-3'],
  );
  static const OmniIconsData select = OmniIconsData(
    paths: ['m8 12 3 3 5-6'],
    circles: [OmniIconCircle(12, 12, 9)],
  );
  static const OmniIconsData link = OmniIconsData(
    paths: [
      'M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1',
    ],
  );
  static const OmniIconsData front = OmniIconsData(paths: ['m6 15 6-6 6 6']);
  static const OmniIconsData user = OmniIconsData(
    paths: ['M4 21c1-4 4-6 8-6s7 2 8 6'],
    circles: [OmniIconCircle(12, 8, 4)],
  );
  static const OmniIconsData users = OmniIconsData(
    paths: [
      'M2.5 20c.6-3.6 3.2-5.5 6.5-5.5s5.9 1.9 6.5 5.5M16 4.8a3.5 3.5 0 0 1 0 6.4M18 14.8c2 .6 3.2 2.4 3.5 5.2',
    ],
    circles: [OmniIconCircle(9, 8, 3.5)],
  );
  static const OmniIconsData shield = OmniIconsData(
    paths: ['M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z'],
  );
  static const OmniIconsData key = OmniIconsData(
    paths: ['m11 12 9-9M16 7l3 3'],
    circles: [OmniIconCircle(8, 15, 4)],
  );
  static const OmniIconsData refresh = OmniIconsData(
    paths: ['M20 11a8 8 0 1 0-2.3 6.3M20 4v7h-7'],
  );
  static const OmniIconsData logout = OmniIconsData(
    paths: ['M10 4H5v16h5M15 8l4 4-4 4M19 12H9'],
  );
  static const OmniIconsData edit = OmniIconsData(
    paths: ['M4 20h4L19 9l-4-4L4 16zM13 7l4 4'],
  );
  static const OmniIconsData move = OmniIconsData(
    paths: ['M4 12h14m-5-5 5 5-5 5M4 5v14'],
  );
  static const OmniIconsData upload = OmniIconsData(
    paths: ['M12 16V4m-5 5 5-5 5 5M4 21h16'],
  );
  static const OmniIconsData rewind = OmniIconsData(
    paths: [
      'M3 12a9 9 0 1 0 3-6.7M3 4v5h5',
      'M9.5 9.5v5M13.5 9.5h2a1 1 0 0 1 1 1v3a1 1 0 0 1-1 1h-2z',
    ],
  );
  static const OmniIconsData forward = OmniIconsData(
    paths: [
      'M21 12a9 9 0 1 1-3-6.7M21 4v5h-5',
      'M9.5 9.5v5M13.5 9.5h2a1 1 0 0 1 1 1v3a1 1 0 0 1-1 1h-2z',
    ],
  );
  static const OmniIconsData captions = OmniIconsData(
    paths: ['M10 10.5a2 2 0 1 0 0 3M17 10.5a2 2 0 1 0 0 3'],
    rects: [OmniIconRect(3, 5, 18, 14, 3)],
  );
  static const OmniIconsData audio = OmniIconsData(
    paths: ['M4 10v4M8 7v10M12 4v16M16 8v8M20 11v2'],
  );
  static const OmniIconsData expand = OmniIconsData(
    paths: ['M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5'],
  );
  static const OmniIconsData star = OmniIconsData(
    paths: [
      'm12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z',
    ],
  );
  static const OmniIconsData globe = OmniIconsData(
    paths: ['M3 12h18M12 3c3 3.2 3 14.8 0 18M12 3c-3 3.2-3 14.8 0 18'],
    circles: [OmniIconCircle(12, 12, 9)],
  );
  static const OmniIconsData sliders = OmniIconsData(
    paths: ['M4 7h9M17 7h3M4 17h3M11 17h9'],
    circles: [OmniIconCircle(15, 7, 2), OmniIconCircle(9, 17, 2)],
  );

  /// 按 QWeather 图标编码映射描边天气图标（与 portal 天气图标同区间语义）。
  /// 字符串编码便捷入口（后端字段多为字符串；解析失败回退云）。
  static OmniIconsData weatherByCode(String? code) {
    return weatherFor(int.tryParse(code ?? '') ?? -1);
  }

  static OmniIconsData weatherFor(int iconCode) {
    if (iconCode == 100) return sun;
    if (iconCode == 101 || iconCode == 102) return cloud;
    if (iconCode == 103 || iconCode == 104) return OmniIcons.haze;
    if (iconCode >= 150 && iconCode <= 153) return moon;
    if (iconCode >= 300 && iconCode < 400) return rain;
    if (iconCode >= 400 && iconCode < 500) return snow;
    if (iconCode >= 500 && iconCode < 600) return haze;
    if (iconCode >= 600 && iconCode < 700) return snow;
    return cloud;
  }
}

/// 渲染一枚描边图标；尺寸语义与 Icon 对齐（默认 22）。
class OmniIcon extends StatelessWidget {
  const OmniIcon({
    required this.icon,
    super.key,
    this.size = 22,
    this.color,
    this.strokeWidth = 1.8,
    this.filled = false,
    this.shadows,
  });

  final OmniIconsData icon;
  final double size;
  final Color? color;

  /// 24×24 视口下的描边宽；渲染时随尺寸等比缩放。
  final double strokeWidth;

  /// 是否填充闭合轮廓（用于收藏心形等实心点亮态）。
  final bool filled;

  /// 可选描边阴影列表（对应 CSS `filter: drop-shadow(...)`，用于液态玻璃暗态浮起图标）。
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    // 用 Center(widthFactor: 1, heightFactor: 1) 解开父级 tight 约束（例如未设
    // alignment 的固定尺寸 Container 图标舱），保证图标始终严格按 `size` 渲染不被拉满。
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _OmniIconPainter(
            icon: icon,
            color: color ?? IconTheme.of(context).color ?? Colors.white,
            strokeWidth: strokeWidth,
            filled: filled,
            shadows: shadows,
          ),
        ),
      ),
    );
  }
}

class _OmniIconPainter extends CustomPainter {
  _OmniIconPainter({
    required this.icon,
    required this.color,
    required this.strokeWidth,
    required this.filled,
    this.shadows,
  });

  final OmniIconsData icon;
  final Color color;
  final double strokeWidth;
  final bool filled;
  final List<Shadow>? shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    final activeShadows = shadows;
    if (activeShadows != null && activeShadows.isNotEmpty) {
      for (final shadow in activeShadows) {
        if (shadow.color.a <= 0) {
          continue;
        }
        final maskFilter =
            shadow.blurSigma > 0
                ? MaskFilter.blur(BlurStyle.normal, shadow.blurSigma)
                : null;
        final shadowStroke =
            Paint()
              ..color = shadow.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..maskFilter = maskFilter;
        final shadowFill =
            filled
                ? (Paint()
                  ..color = shadow.color
                  ..style = PaintingStyle.fill
                  ..maskFilter = maskFilter)
                : null;
        canvas.save();
        canvas.translate(shadow.offset.dx, shadow.offset.dy);
        canvas.scale(scale, scale);
        _drawPrimitives(canvas, shadowStroke, shadowFill);
        canvas.restore();
      }
    }

    final fillPaint =
        filled
            ? (Paint()
              ..color = color
              ..style = PaintingStyle.fill)
            : null;
    // 画布已按 `scale = size / 24` 缩放，线宽直接取 viewBox 坐标系下的 `strokeWidth`，
    // 与 HTML `<svg viewBox="0 0 24 24" stroke-width="1.8">` 的渲染粗细严格一致。
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.scale(scale, scale);
    _drawPrimitives(canvas, paint, fillPaint);
    canvas.restore();
  }

  void _drawPrimitives(Canvas canvas, Paint strokePaint, Paint? fillPaint) {
    for (final rect in icon.rects) {
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(rect.x, rect.y, rect.width, rect.height),
        Radius.circular(rect.radius),
      );
      if (fillPaint != null) {
        canvas.drawRRect(rrect, fillPaint);
      }
      canvas.drawRRect(rrect, strokePaint);
    }
    for (final circle in icon.circles) {
      if (fillPaint != null) {
        canvas.drawCircle(Offset(circle.cx, circle.cy), circle.r, fillPaint);
      }
      canvas.drawCircle(Offset(circle.cx, circle.cy), circle.r, strokePaint);
    }
    for (final data in icon.paths) {
      final path = _parsePath(data);
      if (fillPaint != null) {
        canvas.drawPath(path, fillPaint);
      }
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(_OmniIconPainter oldDelegate) {
    return oldDelegate.icon != icon ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.filled != filled ||
        !listEquals(oldDelegate.shadows, shadows);
  }

  static final RegExp _commandPattern = RegExp(r'[MmLlHhVvCcSsAaZz]');
  static final RegExp _numberPattern = RegExp(r'-?\d*\.?\d+');

  /// 路径解析结果按 path data 复用：图标每帧重绘都重新解析字符串会
  /// 反复创建 Path 与临时 List；Path 只被 drawPath 读取，可安全共享。
  static final Map<String, Path> _pathCache = <String, Path>{};
  static const int _pathCacheLimit = 64;

  static Path _parsePath(String data) {
    final cached = _pathCache.remove(data);
    if (cached != null) {
      _pathCache[data] = cached;
      return cached;
    }
    final parsed = _buildPath(data);
    _pathCache[data] = parsed;
    while (_pathCache.length > _pathCacheLimit) {
      _pathCache.remove(_pathCache.keys.first);
    }
    return parsed;
  }

  /// 解析原型使用的 SVG path 命令子集（M/L/H/V/C/A/Z 及相对形式）。
  ///
  /// 隐式重复坐标按 SVG 语义处理：M 后续坐标对为隐式 LineTo；首个相对
  /// m 出现在空路径上时按绝对坐标处理（SVG 规范）。当前点与子路径起点由
  /// 解析器自行跟踪（Path 无稳定 API 读取当前点）。
  static Path _buildPath(String data) {
    final path = Path();
    var current = Offset.zero;
    var subpathStart = Offset.zero;
    var lastControl2 = Offset.zero;
    var lastCommand = '';
    var started = false;
    final matches = _commandPattern.allMatches(data).toList();
    for (var index = 0; index < matches.length; index++) {
      final command = matches[index].group(0)!;
      final argStart = matches[index].end;
      final argEnd =
          index + 1 < matches.length ? matches[index + 1].start : data.length;
      final numbers =
          _numberPattern
              .allMatches(data.substring(argStart, argEnd))
              .map((match) => double.parse(match.group(0)!))
              .toList();
      switch (command) {
        case 'M':
        case 'm':
          for (var i = 0; i + 1 < numbers.length; i += 2) {
            final delta = Offset(numbers[i], numbers[i + 1]);
            final next = command == 'M' || !started ? delta : current + delta;
            if (i == 0) {
              path.moveTo(next.dx, next.dy);
              subpathStart = next;
              started = true;
            } else {
              path.lineTo(next.dx, next.dy);
            }
            current = next;
          }
          lastControl2 = current;
        case 'L':
        case 'l':
          for (var i = 0; i + 1 < numbers.length; i += 2) {
            final next =
                command == 'L'
                    ? Offset(numbers[i], numbers[i + 1])
                    : current + Offset(numbers[i], numbers[i + 1]);
            path.lineTo(next.dx, next.dy);
            current = next;
          }
          lastControl2 = current;
        case 'H':
        case 'h':
          for (final value in numbers) {
            current = Offset(
              command == 'H' ? value : current.dx + value,
              current.dy,
            );
            path.lineTo(current.dx, current.dy);
          }
          lastControl2 = current;
        case 'V':
        case 'v':
          for (final value in numbers) {
            current = Offset(
              current.dx,
              command == 'V' ? value : current.dy + value,
            );
            path.lineTo(current.dx, current.dy);
          }
          lastControl2 = current;
        case 'C':
        case 'c':
          for (var i = 0; i + 5 < numbers.length; i += 6) {
            final base = command == 'C' ? Offset.zero : current;
            final c1 = base + Offset(numbers[i], numbers[i + 1]);
            final c2 = base + Offset(numbers[i + 2], numbers[i + 3]);
            final end = base + Offset(numbers[i + 4], numbers[i + 5]);
            path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
            lastControl2 = c2;
            current = end;
          }
        case 'S':
        case 's':
          // 平滑三次贝塞尔曲线：首控制点为前一段 C/S 第二控制点关于当前点的对称点。
          for (var i = 0; i + 3 < numbers.length; i += 4) {
            final base = command == 'S' ? Offset.zero : current;
            final hasPrevCubic =
                lastCommand == 'C' ||
                lastCommand == 'c' ||
                lastCommand == 'S' ||
                lastCommand == 's';
            final c1 = hasPrevCubic ? current * 2 - lastControl2 : current;
            final c2 = base + Offset(numbers[i], numbers[i + 1]);
            final end = base + Offset(numbers[i + 2], numbers[i + 3]);
            path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
            lastControl2 = c2;
            lastCommand = command;
            current = end;
          }
        case 'A':
        case 'a':
          for (var i = 0; i + 6 < numbers.length; i += 7) {
            final end = Offset(
              command == 'A' ? numbers[i + 5] : current.dx + numbers[i + 5],
              command == 'A' ? numbers[i + 6] : current.dy + numbers[i + 6],
            );
            path.arcToPoint(
              end,
              radius: Radius.elliptical(numbers[i], numbers[i + 1]),
              rotation: numbers[i + 2] * math.pi / 180,
              largeArc: numbers[i + 3] == 1,
              clockwise: numbers[i + 4] == 1,
            );
            current = end;
          }
          lastControl2 = current;
        case 'Z':
        case 'z':
          path.close();
          current = subpathStart;
          lastControl2 = current;
      }
      lastCommand = command;
    }
    return path;
  }
}
