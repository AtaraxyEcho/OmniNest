import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 播放器控制条使用的统一极简线性描边图标类型（对齐 UI Design `icons.tsx`）。
enum MoviePlayerGlyphKind {
  back,
  info,
  play,
  pause,
  skipPrev,
  skipNext,
  seekBack10,
  seekForward10,
  volumeHigh,
  volumeLow,
  volumeMute,
  audioTrack,
  subtitles,
  subtitlesOff,
  settings,
  fullscreenEnter,
  fullscreenExit,
  rotate,
}

/// 以 24×24 为基准坐标系的极简矢量描边图标，替换偏厚重的圆角填充系统图标。
class MoviePlayerGlyph extends StatelessWidget {
  const MoviePlayerGlyph({
    required this.kind,
    this.size = 20,
    this.color,
    this.strokeWidth = 1.75,
    super.key,
  });

  final MoviePlayerGlyphKind kind;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.white;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MoviePlayerGlyphPainter(
          kind: kind,
          color: resolved,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _MoviePlayerGlyphPainter extends CustomPainter {
  const _MoviePlayerGlyphPainter({
    required this.kind,
    required this.color,
    required this.strokeWidth,
  });

  final MoviePlayerGlyphKind kind;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final stroke =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true;

    final fill =
        Paint()
          ..color = color
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;

    switch (kind) {
      case MoviePlayerGlyphKind.back:
        final p =
            Path()
              ..moveTo(15, 5.5)
              ..lineTo(8.5, 12)
              ..lineTo(15, 18.5);
        canvas.drawPath(p, stroke);

      case MoviePlayerGlyphKind.info:
        canvas.drawCircle(const Offset(12, 12), 9, stroke);
        canvas.drawLine(const Offset(12, 11.2), const Offset(12, 16), stroke);
        canvas.drawCircle(const Offset(12, 8.2), 0.9, fill);

      case MoviePlayerGlyphKind.play:
        final p =
            Path()
              ..moveTo(7.5, 5.2)
              ..lineTo(18.8, 12)
              ..lineTo(7.5, 18.8)
              ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, stroke);

      case MoviePlayerGlyphKind.pause:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6.5, 5.2, 3.6, 13.6),
            const Radius.circular(1.2),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13.9, 5.2, 3.6, 13.6),
            const Radius.circular(1.2),
          ),
          fill,
        );

      case MoviePlayerGlyphKind.skipPrev:
        final tri =
            Path()
              ..moveTo(17.8, 5.8)
              ..lineTo(9.4, 12)
              ..lineTo(17.8, 18.2)
              ..close();
        canvas.drawPath(tri, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5.6, 5.8, 2.4, 12.4),
            const Radius.circular(1.2),
          ),
          fill,
        );

      case MoviePlayerGlyphKind.skipNext:
        final tri =
            Path()
              ..moveTo(6.2, 5.8)
              ..lineTo(14.6, 12)
              ..lineTo(6.2, 18.2)
              ..close();
        canvas.drawPath(tri, fill);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16.0, 5.8, 2.4, 12.4),
            const Radius.circular(1.2),
          ),
          fill,
        );

      case MoviePlayerGlyphKind.seekBack10:
      case MoviePlayerGlyphKind.seekForward10:
        final forward = kind == MoviePlayerGlyphKind.seekForward10;
        final rect = Rect.fromCircle(center: const Offset(12, 12.5), radius: 7.4);
        canvas.drawArc(
          rect,
          forward ? -math.pi * 0.65 : -math.pi * 0.35,
          forward ? math.pi * 1.55 : -math.pi * 1.55,
          false,
          stroke,
        );
        final head = Path();
        if (forward) {
          head
            ..moveTo(15.6, 4.4)
            ..lineTo(18.6, 6.2)
            ..lineTo(15.6, 8.6);
        } else {
          head
            ..moveTo(8.4, 4.4)
            ..lineTo(5.4, 6.2)
            ..lineTo(8.4, 8.6);
        }
        canvas.drawPath(head, stroke);
        final tp = TextPainter(
          text: TextSpan(
            text: '10',
            style: TextStyle(
              color: color,
              // ignore: font_size_whitelist
              fontSize: 7.6,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(12 - tp.width / 2, 13.0 - tp.height / 2),
        );

      case MoviePlayerGlyphKind.volumeHigh:
      case MoviePlayerGlyphKind.volumeLow:
      case MoviePlayerGlyphKind.volumeMute:
        final speaker =
            Path()
              ..moveTo(4, 9.5)
              ..lineTo(7.8, 9.5)
              ..lineTo(12.5, 5.8)
              ..lineTo(12.5, 18.2)
              ..lineTo(7.8, 14.5)
              ..lineTo(4, 14.5)
              ..close();
        canvas.drawPath(speaker, stroke);
        if (kind == MoviePlayerGlyphKind.volumeMute) {
          // 对角静音斜杠（样例 .mxp-slash）。
          canvas.drawLine(
            const Offset(3.5, 20.5),
            const Offset(20.5, 3.5),
            stroke,
          );
        } else {
          canvas.drawArc(
            Rect.fromCircle(center: const Offset(13.2, 12), radius: 3.4),
            -math.pi / 4,
            math.pi / 2,
            false,
            stroke,
          );
          if (kind == MoviePlayerGlyphKind.volumeHigh) {
            canvas.drawArc(
              Rect.fromCircle(center: const Offset(13.2, 12), radius: 6.4),
              -math.pi / 3.4,
              2 * math.pi / 3.4,
              false,
              stroke,
            );
          }
        }

      case MoviePlayerGlyphKind.audioTrack:
        // 三条音频声波均衡线 + 声道圆环，清晰传达音轨切换语义。
        canvas.drawLine(const Offset(5, 9), const Offset(5, 15), stroke);
        canvas.drawLine(
          const Offset(9.5, 5.8),
          const Offset(9.5, 18.2),
          stroke,
        );
        canvas.drawLine(const Offset(14, 8), const Offset(14, 16), stroke);
        canvas.drawLine(const Offset(18.5, 10), const Offset(18.5, 14), stroke);

      case MoviePlayerGlyphKind.subtitles:
      case MoviePlayerGlyphKind.subtitlesOff:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.2, 5.2, 17.6, 13.6),
            const Radius.circular(3.2),
          ),
          stroke,
        );
        canvas.drawLine(
          const Offset(6.8, 13.2),
          const Offset(12.2, 13.2),
          stroke,
        );
        canvas.drawLine(
          const Offset(14.5, 13.2),
          const Offset(17.2, 13.2),
          stroke,
        );
        canvas.drawLine(
          const Offset(6.8, 16.0),
          const Offset(10.0, 16.0),
          stroke,
        );
        canvas.drawLine(
          const Offset(12.2, 16.0),
          const Offset(17.2, 16.0),
          stroke,
        );
        if (kind == MoviePlayerGlyphKind.subtitlesOff) {
          canvas.drawLine(
            const Offset(4.2, 19.6),
            const Offset(19.8, 4.4),
            stroke,
          );
        }

      case MoviePlayerGlyphKind.settings:
        canvas.drawCircle(const Offset(12, 12), 3.1, stroke);
        const rInner = 6.2;
        const rOuter = 8.8;
        final gear = Path();
        const teeth = 8;
        for (var i = 0; i < teeth; i++) {
          final base = (i * 2 * math.pi) / teeth;
          final a0 = base - 0.17;
          final a1 = base - 0.09;
          final a2 = base + 0.09;
          final a3 = base + 0.17;
          final p0 = Offset(
            12 + rInner * math.cos(a0),
            12 + rInner * math.sin(a0),
          );
          final p1 = Offset(
            12 + rOuter * math.cos(a1),
            12 + rOuter * math.sin(a1),
          );
          final p2 = Offset(
            12 + rOuter * math.cos(a2),
            12 + rOuter * math.sin(a2),
          );
          final p3 = Offset(
            12 + rInner * math.cos(a3),
            12 + rInner * math.sin(a3),
          );
          if (i == 0) {
            gear.moveTo(p0.dx, p0.dy);
          } else {
            gear.lineTo(p0.dx, p0.dy);
          }
          gear.lineTo(p1.dx, p1.dy);
          gear.lineTo(p2.dx, p2.dy);
          gear.lineTo(p3.dx, p3.dy);
        }
        gear.close();
        canvas.drawPath(gear, stroke);

      case MoviePlayerGlyphKind.fullscreenEnter:
        canvas.drawPath(
          Path()
            ..moveTo(4.5, 9.2)
            ..lineTo(4.5, 4.5)
            ..lineTo(9.2, 4.5)
            ..moveTo(14.8, 4.5)
            ..lineTo(19.5, 4.5)
            ..lineTo(19.5, 9.2)
            ..moveTo(19.5, 14.8)
            ..lineTo(19.5, 19.5)
            ..lineTo(14.8, 19.5)
            ..moveTo(9.2, 19.5)
            ..lineTo(4.5, 19.5)
            ..lineTo(4.5, 14.8),
          stroke,
        );

      case MoviePlayerGlyphKind.fullscreenExit:
        canvas.drawPath(
          Path()
            ..moveTo(9.2, 4.5)
            ..lineTo(9.2, 9.2)
            ..lineTo(4.5, 9.2)
            ..moveTo(14.8, 4.5)
            ..lineTo(14.8, 9.2)
            ..lineTo(19.5, 9.2)
            ..moveTo(19.5, 14.8)
            ..lineTo(14.8, 14.8)
            ..lineTo(14.8, 19.5)
            ..moveTo(4.5, 14.8)
            ..lineTo(9.2, 14.8)
            ..lineTo(9.2, 19.5),
          stroke,
        );

      case MoviePlayerGlyphKind.rotate:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(5, 7, 11.5, 11.5),
            const Radius.circular(2.2),
          ),
          stroke,
        );
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(13.5, 10.5), radius: 6.2),
          -math.pi * 0.72,
          math.pi * 0.65,
          false,
          stroke,
        );
        final tip =
            Path()
              ..moveTo(19.6, 7.6)
              ..lineTo(19.5, 10.6)
              ..lineTo(16.6, 9.9);
        canvas.drawPath(tip, stroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MoviePlayerGlyphPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth;
}
