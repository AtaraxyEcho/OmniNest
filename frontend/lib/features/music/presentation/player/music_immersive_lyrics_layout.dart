part of 'music_immersive_lyrics.dart';

/// 字号下限/上限（px）：px 即最终字号，不再乘设备 scale。
const double _minLyricFontSizePx = 12;
const double _maxLyricFontSizePx = 48;

/// 行内文本行高倍数：三端一致，不随设置变化。
const double _lyricLineHeight = 1.18;

/// 翻译行字号比例、行高倍数与与原文的间距。
const double _translationFontScale = 0.62;
const double _translationLineHeight = 1.2;
const double _translationGap = 4;

/// 歌词排版度量器：实测整块宽度、最大折行数并缓存，行槽高度据此预留。
///
/// 桌面滚动歌词要求"文字居左、整块居中"：各行必须按同一宽度渲染才能共享
/// 同一侧基线，而列表是懒加载的（无法用 IntrinsicWidth 跨行测量），只能实测
/// 最宽一行。折行数用于行槽高度——行槽等高，必须按最坏一行预留。
/// 度量按词表实例 + 字号 + 可用宽度为缓存键，曲目或设置变化才重算。
class _MusicLyricsLayout {
  Object? _metricsKey;
  double? _blockWidthValue;
  int _maxTextLines = 1;
  int _maxTranslationLines = 1;
  List<double> _lineSlotHeights = const <double>[];
  List<double> _lineOffsets = const <double>[];

  /// 统一块宽：滚动形态返回实测值（含 1px 舍入保护），其余返回 null
  /// （各行按内容收窄）。
  double? get blockWidth => _blockWidthValue;

  /// 全部歌词按基准字号渲染时的最大折行数（含测量上限截断）。
  int get maxTextLines => _maxTextLines;

  /// 译文行的最大折行数。
  int get maxTranslationLines => _maxTranslationLines;

  /// 当前是否已为词表计算逐行自适应行高表。
  bool hasVariableHeights(int count) =>
      _lineSlotHeights.length == count && _lineOffsets.length == count;

  /// 第 [index] 行的自适应行槽高度；无逐行表时回落 [fallback]。
  double slotHeightAt(int index, double fallback) {
    if (index < 0 || index >= _lineSlotHeights.length) {
      return fallback;
    }
    return _lineSlotHeights[index];
  }

  /// 第 [index] 行相对首行顶部的累计纵向偏移。
  double offsetAt(int index) {
    if (index < 0 || index >= _lineOffsets.length) {
      return 0.0;
    }
    return _lineOffsets[index];
  }

  /// 在逐行高度表中按焦点偏移 [focusOffset] 二分定位行下标。
  int indexAtOffset(double focusOffset, int count) {
    if (count <= 0 || _lineOffsets.length != count) {
      return 0;
    }
    if (focusOffset <= 0) {
      return 0;
    }
    var low = 0;
    var high = count - 1;
    var result = 0;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (_lineOffsets[mid] <= focusOffset) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }

  /// 测量词表排版：整块宽度、逐行宽度与最大折行数，命中缓存时跳过。
  void syncMetrics({
    required List<MusicLyricLine> lyrics,
    required double availableWidth,
    required bool scrollMode,
    required int fontSizePx,
    required int currentFontSizePx,
    required TextDirection textDirection,
    required TextStyle ambientStyle,
    required TextScaler textScaler,
    String? fontFamily,
    List<String>? fontFamilyFallback,
    MusicLyricSpec? spec,
    int extraLineCount = 0,
  }) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return;
    }
    // 滚动歌词按统一块宽渲染：居中时块居中、居左/居右时贴对应边缘，
    // 三种锚点下各行都共享同一侧基线（居中锚点的文本仍按宿主排列）。
    // 回退族拼串入键：List 的相等按实例，直接进键会让缓存每次构建都失效。
    final key = (
      lyrics: lyrics,
      availableWidth: availableWidth,
      scrollMode: scrollMode,
      fontSizePx: fontSizePx,
      currentFontSizePx: currentFontSizePx,
      ambientStyle: ambientStyle,
      textScaler: textScaler,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback?.join(','),
      spec: spec,
      extraLineCount: extraLineCount,
    );
    if (key == _metricsKey) {
      return;
    }
    final baseFont =
        spec?.fontSize ??
        _fontPx(
          fontSizePx,
          currentFontSizePx,
          active: false,
          scrollMode: scrollMode,
        );
    final activeFont =
        spec?.activeFontSize ??
        _fontPx(
          fontSizePx,
          currentFontSizePx,
          active: true,
          scrollMode: scrollMode,
        );
    final baseHeight = spec?.lineHeight ?? _lyricLineHeight;
    final activeHeight = spec?.activeLineHeight ?? _lyricLineHeight;
    final translationFont =
        spec?.translationFontSize ?? baseFont * _translationFontScale;
    final translationHeight =
        spec?.translationLineHeight ?? _translationLineHeight;
    final computePerLineHeights =
        scrollMode && (spec?.mobilePrototypeStyle ?? false);
    final perLineHeights =
        computePerLineHeights
            ? List<double>.filled(lyrics.length, 0.0)
            : const <double>[];
    final perLineOffsets =
        computePerLineHeights
            ? List<double>.filled(lyrics.length, 0.0)
            : const <double>[];

    // 复用单个 TextPainter 降低切歌/转屏首帧对象分配开销。
    final painter = TextPainter(
      maxLines: 3,
      textDirection: textDirection,
      textScaler: textScaler,
    );
    final baseTextStyle = ambientStyle.merge(
      TextStyle(
        fontSize: baseFont,
        height: baseHeight,
        fontWeight: spec?.fontWeight ?? FontWeight.w800,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
    );
    final mediumTextStyle =
        spec == null
            ? ambientStyle.merge(
              TextStyle(
                fontSize: baseFont,
                height: baseHeight,
                fontWeight: FontWeight.w500,
                fontFamily: fontFamily,
                fontFamilyFallback: fontFamilyFallback,
              ),
            )
            : null;
    final activeTextStyle =
        activeFont != baseFont
            ? ambientStyle.merge(
              TextStyle(
                fontSize: activeFont,
                height: activeHeight,
                fontWeight: spec?.activeFontWeight ?? FontWeight.w800,
                fontFamily: fontFamily,
                fontFamilyFallback: fontFamilyFallback,
              ),
            )
            : null;
    final translationTextStyle = ambientStyle.merge(
      TextStyle(
        fontSize: translationFont,
        height: translationHeight,
        fontWeight: spec?.translationFontWeight ?? FontWeight.w600,
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback,
      ),
    );

    var widest = 0.0;
    var maxLines = 1;
    var maxTranslationLineCount = 1;
    var runningOffset = 0.0;
    try {
      for (var i = 0; i < lyrics.length; i++) {
        final line = lyrics[i];
        var mainWidth = 0.0;
        var lineMainLines = 1;

        painter.maxLines = 3;
        final m1 = _measureWithPainter(
          painter,
          line.text,
          baseTextStyle,
          availableWidth,
        );
        mainWidth = math.max(mainWidth, m1.$1);
        lineMainLines = math.max(lineMainLines, m1.$2);

        if (mediumTextStyle != null) {
          final m2 = _measureWithPainter(
            painter,
            line.text,
            mediumTextStyle,
            availableWidth,
          );
          mainWidth = math.max(mainWidth, m2.$1);
          lineMainLines = math.max(lineMainLines, m2.$2);
        }
        if (activeTextStyle != null) {
          final m3 = _measureWithPainter(
            painter,
            line.text,
            activeTextStyle,
            availableWidth,
          );
          mainWidth = math.max(mainWidth, m3.$1);
          lineMainLines = math.max(lineMainLines, m3.$2);
        }
        maxLines = math.max(maxLines, lineMainLines);

        final translation = line.translation?.trim();
        var translationWidth = 0.0;
        var lineTransLines = 0;
        if (translation != null && translation.isNotEmpty) {
          // 与渲染层 `_MusicImmersiveLyricPaint` 译文 `maxLines: 2` 保持一致。
          painter.maxLines = 2;
          final measured = _measureWithPainter(
            painter,
            translation,
            translationTextStyle,
            availableWidth,
          );
          translationWidth = measured.$1;
          lineTransLines = measured.$2;
          maxTranslationLineCount = math.max(
            maxTranslationLineCount,
            lineTransLines,
          );
        }
        widest = math.max(widest, math.max(mainWidth, translationWidth));

        if (computePerLineHeights && spec != null) {
          final mainBox = math.max(
            spec.activeFontSize * spec.activeLineHeight * lineMainLines,
            spec.fontSize * spec.lineHeight * lineMainLines,
          );
          final hasTransForLine = extraLineCount > 0 && lineTransLines > 0;
          final transBox =
              hasTransForLine
                  ? math.max(
                        spec.activeTranslationFontSize *
                            spec.activeTranslationLineHeight *
                            lineTransLines,
                        spec.translationFontSize *
                            spec.translationLineHeight *
                            lineTransLines,
                      ) +
                      math.max(spec.activeTranslationGap, spec.translationGap)
                  : 0.0;
          final height =
              (mainBox +
                      transBox +
                      spec.activeAuxGap +
                      spec.activeAuxReserve +
                      spec.lineGap +
                      2)
                  .clamp(24.0, 480.0)
                  .toDouble();
          perLineOffsets[i] = runningOffset;
          perLineHeights[i] = height;
          runningOffset += height;
        }
      }
    } finally {
      painter.dispose();
    }
    // +1 为舍入保护：文字宽度与容器宽度相等时，浮点误差会让最后一字折行。
    // 在读行的时间参考行比短句宽，块宽按下限抬升，否则 meta 行溢出行块。
    final auxMinBlockWidth = spec?.activeAuxMinBlockWidth ?? 0;
    _metricsKey = key;
    _maxTextLines = maxLines;
    _maxTranslationLines = maxTranslationLineCount;
    _lineSlotHeights = perLineHeights;
    _lineOffsets = perLineOffsets;
    _blockWidthValue =
        !scrollMode || widest <= 0
            ? null
            : math.min(
              math.max(widest + 1, auxMinBlockWidth),
              math.max(availableWidth, auxMinBlockWidth),
            );
  }

  /// 行高 = 内容高度（在读行与翻译行中较高者）+ 行距空隙，并做上下限保护。
  /// [extraLineCount] 为每行需预留的附加行数（当前只有译文）。
  double contentSlotHeight(
    PortalLyricVisualSettings settings, {
    required bool scrollMode,
    required int extraLineCount,
    MusicLyricSpec? spec,
  }) {
    // 复刻形态：行高与行距完全取自样例，但按实测折行数预留高度，避免
    // 长句折行后溢出行槽。
    if (spec != null) {
      final mainLines = math.max(1, _maxTextLines);
      final mainBox = math.max(
        spec.activeFontSize * spec.activeLineHeight * mainLines,
        spec.fontSize * spec.lineHeight * mainLines,
      );
      final transLines = math.max(1, _maxTranslationLines);
      final translationBox =
          extraLineCount > 0
              ? math.max(
                spec.activeTranslationFontSize *
                    spec.activeTranslationLineHeight *
                    transLines,
                spec.translationFontSize *
                    spec.translationLineHeight *
                    transLines,
              )
              : 0.0;
      // 逐字填充遮罩的墨迹边距由行内容向外溢出（歌词行 Stack 不裁剪），
      // 不占用行槽高度，避免行距被撑大。
      // 在读行的时间标签只有读行才有，但行槽等高，必须整列预留。
      // 末尾 2px 余量吸收小数缩放下文字行盒取整与 strut 推导高度的差，
      // 否则会在读行底部溢出亚像素（RenderFlex overflowed by 0.48px）。
      return (mainBox +
              translationBox +
              spec.activeAuxGap +
              spec.activeAuxReserve +
              spec.lineGap +
              2)
          .clamp(24.0, 480.0)
          .toDouble();
    }
    final baseFont = lineFontSize(
      settings,
      active: false,
      scrollMode: scrollMode,
    );
    final activeFont = lineFontSize(
      settings,
      active: true,
      scrollMode: scrollMode,
    );
    // 附加行按实测折行数预留同样的高度与间距。
    final transLines = math.max(1, _maxTranslationLines);
    double extraReserve(double font) =>
        extraLineCount *
        transLines *
        (font * _translationFontScale * _translationLineHeight +
            _translationGap);
    // 折行数取最坏一行：行槽等高，长句折行后不能压到相邻行。
    final mainLines = math.max(1, _maxTextLines);
    final content = math.max(
      activeFont * _lyricLineHeight * mainLines + extraReserve(activeFont),
      baseFont * _lyricLineHeight * mainLines + extraReserve(baseFont),
    );
    // 逐字填充遮罩的墨迹边距由行内容向外溢出（歌词行 Stack 不裁剪），
    // 不占用行槽高度；另加 2px 余量吸收 strut 与字体真实行高的亚像素差。
    // 行距 1.0 = 行间保留一个字高的空隙；只作用于空隙，不放大整行高度。
    final gap = baseFont * settings.lineSpacing;
    return (content + gap + 2).clamp(24.0, 320.0).toDouble();
  }

  /// 单行字号：px 即最终字号；多行形态的在读行用独立 px。
  /// 传入复刻参数时完全按样例字号取值。
  double lineFontSize(
    PortalLyricVisualSettings settings, {
    required bool active,
    required bool scrollMode,
    MusicLyricSpec? spec,
  }) {
    if (spec != null) {
      return active ? spec.activeFontSize : spec.fontSize;
    }
    return _fontPx(
      settings.fontSizePx,
      settings.currentFontSizePx,
      active: active,
      scrollMode: scrollMode,
    );
  }

  static double _fontPx(
    int fontSizePx,
    int currentFontSizePx, {
    required bool active,
    required bool scrollMode,
  }) {
    // 字号以 px 为准（用户看到的即最终字号）：滚动形态所有行同号，
    // 多行形态在读行用独立 px。
    if (!active || scrollMode) {
      return fontSizePx.toDouble().clamp(
        _minLyricFontSizePx,
        _maxLyricFontSizePx,
      );
    }
    return currentFontSizePx.toDouble().clamp(
      _minLyricFontSizePx,
      _maxLyricFontSizePx,
    );
  }

  /// 复用单个 [TextPainter] 测量文本，返回（真实最宽可视行宽, 折行数）。
  (double, int) _measureWithPainter(
    TextPainter painter,
    String text,
    TextStyle style,
    double maxWidth,
  ) {
    painter
      ..text = TextSpan(text: text, style: style)
      ..layout(maxWidth: maxWidth);
    final metrics = painter.computeLineMetrics();
    var width = 0.0;
    for (final metric in metrics) {
      width = math.max(width, metric.width);
    }
    return (width, math.max(1, metrics.length));
  }
}
