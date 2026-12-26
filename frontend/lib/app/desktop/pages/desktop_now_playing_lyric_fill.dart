part of 'desktop_now_playing_lyrics.dart';

/// 折行可视切片的排版度量：文本子串、实测字形像素宽与词级时长权重。
class _DesktopVisualLineMetrics {
  const _DesktopVisualLineMetrics({
    required this.segments,
    required this.widths,
    required this.consumedWidths,
    required this.totalWidth,
    required this.timeWeights,
    required this.consumedTimes,
    required this.totalTime,
  });

  final List<String> segments;
  final List<double> widths;
  final List<double> consumedWidths;
  final double totalWidth;
  final List<double>? timeWeights;
  final List<double>? consumedTimes;
  final double totalTime;
}

class _VisualLineWordFillText extends StatefulWidget {
  const _VisualLineWordFillText({
    required this.text,
    required this.words,
    required this.textStyle,
    required this.progress,
    required this.wordFill,
    required this.fillPaint,
    required this.basePaint,
    required this.baseOpacity,
    required this.glow,
  });

  final String text;
  final List<MusicLyricWord> words;
  final TextStyle textStyle;
  final double progress;
  final bool wordFill;
  final DesktopNpPaint fillPaint;
  final DesktopNpPaint basePaint;
  final double baseOpacity;
  final bool glow;

  @override
  State<_VisualLineWordFillText> createState() =>
      _VisualLineWordFillTextState();
}

class _VisualLineWordFillTextState extends State<_VisualLineWordFillText> {
  _DesktopVisualLineMetrics? _cached;
  String? _cachedText;
  int? _cachedWordsIdentity;
  TextStyle? _cachedStyle;
  double? _cachedMaxWidth;
  TextDirection? _cachedTextDirection;
  TextScaler? _cachedTextScaler;

  _DesktopVisualLineMetrics _resolveMetrics({
    required String text,
    required List<MusicLyricWord> words,
    required TextStyle style,
    required double maxWidth,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    final wordsId = identityHashCode(words);
    final cached = _cached;
    if (cached != null &&
        _cachedText == text &&
        _cachedWordsIdentity == wordsId &&
        _cachedStyle == style &&
        _cachedMaxWidth == maxWidth &&
        _cachedTextDirection == textDirection &&
        _cachedTextScaler == textScaler) {
      return cached;
    }
    final next = _measureVisualLines(
      text: text,
      words: words,
      style: style,
      maxWidth: maxWidth,
      textDirection: textDirection,
      textScaler: textScaler,
    );
    _cached = next;
    _cachedText = text;
    _cachedWordsIdentity = wordsId;
    _cachedStyle = style;
    _cachedMaxWidth = maxWidth;
    _cachedTextDirection = textDirection;
    _cachedTextScaler = textScaler;
    return next;
  }

  bool get _isSolidFill =>
      !widget.fillPaint.split && !widget.fillPaint.top.gradient;

  bool get _isSolidBase =>
      !widget.basePaint.split && !widget.basePaint.top.gradient;

  @override
  Widget build(BuildContext context) {
    final glowShadows =
        widget.glow
            ? <Shadow>[
              Shadow(
                color: widget.fillPaint.primaryColor.withValues(alpha: 0.55),
                blurRadius: 24,
              ),
            ]
            : null;

    if (!widget.wordFill) {
      if (_isSolidFill) {
        return Text(
          widget.text,
          style: widget.textStyle.copyWith(
            color: widget.fillPaint.primaryColor,
            shadows: glowShadows,
          ),
        );
      }
      final masked = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => widget.fillPaint.createShader(rect),
        child: Text(widget.text, style: widget.textStyle),
      );
      if (glowShadows == null) {
        return masked;
      }
      return Stack(
        children: [
          IgnorePointer(
            child: Text(
              widget.text,
              style: widget.textStyle.copyWith(
                color: Colors.transparent,
                shadows: glowShadows,
              ),
            ),
          ),
          masked,
        ],
      );
    }

    final solidPair = _isSolidFill && _isSolidBase;
    final solidFillColor = widget.fillPaint.primaryColor;
    final solidBaseColor = widget.basePaint.primaryColor.withValues(
      alpha: widget.basePaint.primaryColor.a * widget.baseOpacity,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final metrics = _resolveMetrics(
          text: widget.text,
          words: widget.words,
          style: widget.textStyle,
          maxWidth: maxWidth,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );
        final progress = widget.progress.clamp(0.0, 1.0);
        final timeWeights = metrics.timeWeights;
        final consumedTimes = metrics.consumedTimes;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < metrics.segments.length; i++)
              Builder(
                builder: (context) {
                  final segment = metrics.segments[i];
                  final segWidth = metrics.widths[i];
                  final double lineFrac;
                  if (timeWeights != null &&
                      consumedTimes != null &&
                      timeWeights[i] > 0) {
                    final elapsed = (progress * metrics.totalTime -
                            consumedTimes[i])
                        .clamp(0.0, timeWeights[i]);
                    lineFrac = elapsed / timeWeights[i];
                  } else if (segWidth > 0 && metrics.totalWidth > 0) {
                    final consumed = (progress * metrics.totalWidth -
                            metrics.consumedWidths[i])
                        .clamp(0.0, segWidth);
                    lineFrac = consumed / segWidth;
                  } else {
                    lineFrac = progress;
                  }

                  // 默认纯色方案：单次 Text 前景 Paint 着色，零 ShaderMask 离屏 saveLayer。
                  if (solidPair) {
                    if (lineFrac <= 0.001) {
                      return Text(
                        segment,
                        style: widget.textStyle.copyWith(color: solidBaseColor),
                        maxLines: 1,
                      );
                    }
                    if (lineFrac >= 0.999) {
                      return Text(
                        segment,
                        style: widget.textStyle.copyWith(
                          color: solidFillColor,
                          shadows: glowShadows,
                        ),
                        maxLines: 1,
                      );
                    }
                    final softEdge = (lineFrac + 0.025).clamp(0.0, 1.0);
                    final shaderWidth = math.max(segWidth, 1.0);
                    final shaderRect = Rect.fromLTWH(
                      0,
                      0,
                      shaderWidth,
                      (widget.textStyle.fontSize ?? 28) * 1.4,
                    );
                    final sweepPaint =
                        Paint()
                          ..shader = LinearGradient(
                            colors: <Color>[
                              solidFillColor,
                              solidFillColor,
                              solidBaseColor,
                              solidBaseColor,
                            ],
                            stops: <double>[0.0, lineFrac, softEdge, 1.0],
                          ).createShader(shaderRect);
                    final sweepText = Text(
                      segment,
                      style: widget.textStyle.copyWith(foreground: sweepPaint),
                      maxLines: 1,
                    );
                    if (glowShadows == null) {
                      return sweepText;
                    }
                    // 仅对已唱区域用 ClipRect（GPU scissor 裁剪，零 saveLayer）绘制外发光，
                    // 防止未唱暗字在 lineFrac 刚越过 0.001 时瞬间整行爆亮。
                    return Stack(
                      children: [
                        IgnorePointer(
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: lineFrac,
                              child: Text(
                                segment,
                                style: widget.textStyle.copyWith(
                                  color: Colors.transparent,
                                  shadows: glowShadows,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        sweepText,
                      ],
                    );
                  }

                  final Widget baseLayer =
                      _isSolidBase
                          ? Text(
                            segment,
                            style: widget.textStyle.copyWith(
                              color: solidBaseColor,
                            ),
                            maxLines: 1,
                          )
                          : ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback:
                                (rect) => widget.basePaint.createShader(
                                  rect,
                                  opacity: widget.baseOpacity,
                                ),
                            child: Text(
                              segment,
                              style: widget.textStyle,
                              maxLines: 1,
                            ),
                          );

                  if (lineFrac <= 0.001) {
                    return baseLayer;
                  }

                  final Widget sungLayer =
                      _isSolidFill
                          ? Text(
                            segment,
                            style: widget.textStyle.copyWith(
                              color: solidFillColor,
                              shadows: glowShadows,
                            ),
                            maxLines: 1,
                          )
                          : ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback:
                                (rect) => widget.fillPaint.createShader(rect),
                            child: Text(
                              segment,
                              style: widget.textStyle.copyWith(
                                shadows: glowShadows,
                              ),
                              maxLines: 1,
                            ),
                          );

                  if (lineFrac >= 0.999) {
                    return sungLayer;
                  }

                  final softEdge = (lineFrac + 0.025).clamp(0.0, 1.0);
                  return Stack(
                    children: [
                      baseLayer,
                      ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) {
                          return LinearGradient(
                            colors: const <Color>[
                              Colors.white,
                              Colors.white,
                              Colors.transparent,
                              Colors.transparent,
                            ],
                            stops: <double>[0.0, lineFrac, softEdge, 1.0],
                          ).createShader(rect);
                        },
                        child: sungLayer,
                      ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }

  _DesktopVisualLineMetrics _measureVisualLines({
    required String text,
    required List<MusicLyricWord> words,
    required TextStyle style,
    required double maxWidth,
    required TextDirection textDirection,
    required TextScaler textScaler,
  }) {
    if (text.isEmpty || !maxWidth.isFinite || maxWidth <= 0) {
      return _DesktopVisualLineMetrics(
        segments: <String>[text],
        widths: const <double>[1.0],
        consumedWidths: const <double>[0.0],
        totalWidth: 1.0,
        timeWeights: null,
        consumedTimes: null,
        totalTime: 0.0,
      );
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
    );
    try {
      painter.layout(maxWidth: maxWidth);
      final metrics = painter.computeLineMetrics();
      final segments = <String>[];
      final widths = <double>[];
      final rawRanges = <(int, int)>[];
      if (metrics.length <= 1) {
        segments.add(text);
        widths.add(
          metrics.isEmpty ? painter.width : math.max(metrics.first.width, 1.0),
        );
        rawRanges.add((0, text.length));
      } else {
        var start = 0;
        for (var i = 0; i < metrics.length; i++) {
          final metric = metrics[i];
          final y = metric.baseline - metric.ascent * 0.5;
          final endOffset =
              i == metrics.length - 1
                  ? text.length
                  : painter
                      .getPositionForOffset(Offset(maxWidth, y))
                      .offset
                      .clamp(start, text.length);
          if (endOffset > start) {
            final slice = text.substring(start, endOffset).trimRight();
            if (slice.isNotEmpty) {
              segments.add(slice);
              widths.add(math.max(metric.width, 1.0));
              rawRanges.add((start, endOffset));
            }
            start = endOffset;
          }
        }
        if (start < text.length) {
          final tail = text.substring(start).trim();
          if (tail.isNotEmpty) {
            segments.add(tail);
            widths.add(math.max(metrics.last.width, 1.0));
            rawRanges.add((start, text.length));
          }
        }
      }
      if (segments.isEmpty) {
        segments.add(text);
        widths.add(math.max(painter.width, 1.0));
        rawRanges.add((0, text.length));
      }

      final consumedWidths = <double>[];
      var totalWidth = 0.0;
      for (final w in widths) {
        consumedWidths.add(totalWidth);
        totalWidth += w;
      }

      // 有词级时间轴时按词元重叠占比分配各可视行时长权重。
      List<double>? timeWeights;
      List<double>? consumedTimes;
      var totalTime = 0.0;
      if (words.isNotEmpty && segments.length > 1) {
        final weights = List<double>.filled(segments.length, 0.0);
        var matchedTime = 0.0;
        var cursor = 0;
        for (final word in words) {
          if (word.isBlank) continue;
          final ms = word.duration.inMilliseconds.toDouble();
          totalTime += ms;
          final idx = text.indexOf(word.text, cursor);
          if (idx < 0) continue;
          final len = math.max(word.text.length, 1);
          cursor = idx + len;
          matchedTime += ms;
          for (var k = 0; k < rawRanges.length; k++) {
            final (rStart, rEnd) = rawRanges[k];
            final overlap = math.min(idx + len, rEnd) - math.max(idx, rStart);
            if (overlap > 0) {
              weights[k] += ms * overlap / len;
            }
          }
        }
        if (matchedTime > 0 && matchedTime * 2 >= totalTime) {
          if (matchedTime < totalTime) {
            final scale = totalTime / matchedTime;
            for (var k = 0; k < weights.length; k++) {
              weights[k] *= scale;
            }
          }
          timeWeights = weights;
          consumedTimes = <double>[];
          var acc = 0.0;
          for (final w in weights) {
            consumedTimes.add(acc);
            acc += w;
          }
        } else {
          totalTime = 0.0;
        }
      }

      return _DesktopVisualLineMetrics(
        segments: segments,
        widths: widths,
        consumedWidths: consumedWidths,
        totalWidth: totalWidth,
        timeWeights: timeWeights,
        consumedTimes: consumedTimes,
        totalTime: totalTime,
      );
    } finally {
      painter.dispose();
    }
  }
}
