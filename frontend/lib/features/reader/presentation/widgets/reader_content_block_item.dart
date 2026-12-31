import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_stylesheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_image.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_interaction_gate.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_table_block_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 单个正文块的统一渲染（连续滚动与翻页共用）。
///
/// 样式与 [ReaderViewContent.spanStyle] 同源；链接/图片手势由本组件自行持有。
class ReaderContentBlockItem extends StatefulWidget {
  const ReaderContentBlockItem({
    required this.block,
    required this.settings,
    required this.itemId,
    required this.chapterId,
    this.annotations = const [],
    this.allowedInterlinearAnnotationIds,
    this.effectiveInterlinearMode,
    this.effectiveMarginMode,
    this.onTapInlineAnnotation,
    this.onLinkTap,
    this.onImageTap,
    this.isFirstBlockContinuation = false,
    this.clampImageSlotToConstraints = true,
    this.maxImageAvailableHeight,
    super.key,
  });

  final ContentBlock block;
  final ReaderViewSettings settings;
  final String itemId;
  final String chapterId;
  final List<ReaderAnnotation> annotations;

  /// 允许在本块展示段间夹批的批注 ID 集合（由外层基于整章末次出现块去重，null 表示全部允许）。
  final Set<String>? allowedInterlinearAnnotationIds;

  /// 当前视口下是否实际启用段间夹批（支持窄窗/双栏从页边旁批自动回落，缺省跟随 settings）。
  final bool? effectiveInterlinearMode;

  /// 当前视口下是否实际启用页边旁批（缺省跟随 settings）。
  final bool? effectiveMarginMode;
  final void Function(ReaderAnnotation annotation, Offset globalAnchor)?
  onTapInlineAnnotation;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<String>? onImageTap;

  /// 续接页首块不加首行缩进（翻页模式切页时使用）。
  final bool isFirstBlockContinuation;

  /// 图片槽位是否按可用高度钳制（滚动列表用确定高度时必须关掉）。
  final bool clampImageSlotToConstraints;

  /// 翻页模式下由外层直接传入的真实可用页高（突破 SingleChildScrollView 的无界约束）。
  final double? maxImageAvailableHeight;

  /// 标题块之后的额外段间距，与滚动列表条目高度同源。
  ///
  /// 这条间距属于标题块自身的盒（由标题条目的下内边距产生），因此必须
  /// 同时进入滚动高度表与翻页装页：只有一侧计入会让块实际占据的高度与表不符，
  /// 字符偏移↔像素映射按标题数累积漂移，翻页则按短了 24px 的口径塞标题。
  static const double headingBottomSpacing = 24.0;

  /// 标题条目的上、下内边距（`headingBottomSpacing` 叠在下内边距之后）。
  ///
  /// 取稿子 `.article-column h1` 的 `margin: 14px 0 32px`：上边距 14，下边距由
  /// `8 + 24` 合成本来就是 32。`headingHeight` 逐项引用这两个常量，改这里不必动测量。
  static const double headingTopPadding = 14.0;
  static const double headingBottomPadding = 8.0;

  /// 分割线条目的上下留白与中央字形高度。
  ///
  /// 分割线的块高不是那条细线，而是 `Padding` + `Stack` 里最高的子项；
  /// 测高侧必须引用这两个常量，否则改渲染一侧会静默让高度表偏小。
  static const double dividerVerticalPadding = 24.0;
  static const double dividerGlyphSize = 16.0;

  /// 引用块按稿子 `.article-column blockquote`：外边距 30/32、内衬上下各 4、左内缩 22。
  static const double blockquoteOuterTopPadding = 30.0;
  static const double blockquoteOuterBottomPadding = 32.0;
  static const double blockquoteInnerVerticalPadding = 4.0;
  static const double blockquoteInnerLeftPadding = 22.0;

  /// 强调条：3px 宽、圆角 3、上下各内缩 3px（稿子 `::before` 的 `top/bottom: 3px`），
  /// 纯强调色且**没有底色**（稿子的引用块只有条，没有面板底）。
  static const double blockquoteBarWidth = 3.0;
  static const double blockquoteBarInset = 3.0;
  static const double blockquoteBarRadius = 3.0;

  /// 列表条目外层留白与单项底间距。
  static const double listVerticalPadding = 8.0;
  static const double listItemBottomSpacing = 4.0;

  /// 列表符号列宽度，同时是正文可用宽度的扣减量。
  static const double listMarkerColumnWidth = 24.0;

  /// 表格外层留白、单元格纵向留白与行底边框宽度。
  ///
  /// 表格高度是"逐行相加"的，这三项每行都出现一次；渲染与测量各写一份字面量时，
  /// 改一侧会让整表高度静默偏差，行数越多偏差越大。
  static const double tableVerticalPadding = 12.0;
  static const double tableCellVerticalPadding = 6.0;
  static const double tableRowBorderWidth = 1.0;

  /// 块的文字行之外、由渲染条目自身加上的固定高度。
  ///
  /// 翻页装页按视觉行逐行累加，这一份必须单独加上：漏算的一页在页底报
  /// RenderFlex 溢出，多算的白丢一行。原子块（标题、图片、分隔线、表格）
  /// 的同类间距已经折进 `measureBlockHeight`，这里返回 0，避免两处各算一遍。
  ///
  /// 段落间距取 `ReaderViewSettings.paragraphSpacingScale`：渲染条目里那段
  /// SizedBox 用的是同一个表达式，书表达过段距时两侧才不会再次分叉。
  static double blockChromeHeight(
    ContentBlock block,
    ReaderViewSettings settings,
  ) =>
      blockLeadingChrome(block, settings) +
      blockTrailingChrome(block, settings);

  /// 块内自然段之间的垂直留白（像素）：合并段落块内部在每个新段落之后插入，
  /// 渲染侧与分页测量侧共用同一公式。
  static double intraParagraphGapPx(
    ParagraphBlock block,
    ReaderViewSettings settings,
  ) {
    final scale = settings.intraParagraphSpacingScaleFor(block.style);
    return scale > 0 ? settings.fontSize * scale : 0.0;
  }

  /// 跟随原书排版时的段落左右水平缩进（`margin-left/right` + `padding-left/right`）。
  static ({double start, double end}) paragraphHorizontalIndentPx(
    ParagraphStyleSpec? style,
    ReaderViewSettings settings,
    double availableWidth,
  ) {
    if (!settings.followBookTypesetting || style == null) {
      return (start: 0.0, end: 0.0);
    }
    final rawStart = (style.horizontalIndentStartEm ?? 0.0) * settings.fontSize;
    final rawEnd = (style.horizontalIndentEndEm ?? 0.0) * settings.fontSize;
    if (rawStart <= 0 && rawEnd <= 0) {
      return (start: 0.0, end: 0.0);
    }
    // 窄屏安全兜底：左右总缩进不超过可用宽度 45%，保证正文区始终可读。
    final maxTotal = availableWidth * 0.45;
    final sum = rawStart + rawEnd;
    if (sum > maxTotal && sum > 0) {
      final factor = maxTotal / sum;
      return (start: rawStart * factor, end: rawEnd * factor);
    }
    return (start: rawStart, end: rawEnd);
  }

  /// 页头收取的那一份：块在这一页起头时先扣掉，再逐行判预算。
  ///
  /// 段落尾距属于块末尾（[blockTrailingChrome]），不再放在块头，
  /// 彻底避免首段/跨页续段顶部凭空多出一截留白。
  static double blockLeadingChrome(
    ContentBlock block,
    ReaderViewSettings settings,
  ) {
    return switch (block) {
      BlockquoteBlock(:final hasTopPadding) =>
        hasTopPadding
            ? blockquoteOuterTopPadding + blockquoteInnerVerticalPadding
            : 0.0,
      ListBlock() => listVerticalPadding * 2,
      _ => 0.0,
    };
  }

  /// 页尾收取的那一份：只有把块的最后一行放在本页的那一页才扣。
  static double blockTrailingChrome(
    ContentBlock block,
    ReaderViewSettings settings,
  ) {
    return switch (block) {
      ParagraphBlock(
        :final hasTrailingSpacing,
        :final hasBottomSpacing,
        :final style,
      ) =>
        hasBottomSpacing
            ? settings.fontSize *
                settings.paragraphSpacingScaleFor(
                  bookStyle: style,
                  hasTrailingSpacing: hasTrailingSpacing,
                )
            : 0.0,
      BlockquoteBlock(:final style, :final hasBottomPadding) =>
        hasBottomPadding
            ? blockquoteOuterBottomPadding +
                blockquoteInnerVerticalPadding +
                settings.fontSize * settings.blockquoteSpacingScaleFor(style)
            : 0.0,
      _ => 0.0,
    };
  }

  /// 标题相对正文的字号倍率：大字号下平滑封顶，避免 28px 正文配出 46px 巨型标题。
  static const double headingLevel1Scale = 1.48;
  static const double headingLevel2Scale = 1.22;

  static const double headingLevel1LineHeight = 1.3;
  static const double headingLineHeight = 1.4;
  static const FontWeight headingLevel1FontWeight = FontWeight.w600;
  static const FontWeight headingDeeperFontWeight = FontWeight.w700;
  // 取消负字距（原 -0.04em 会导致大号汉字笔画相互挤压）。
  static const double headingLevel1LetterSpacingScale = 0.0;

  static double headingFontSize({
    required int level,
    required double fontSize,
  }) =>
      level == 1
          ? (fontSize * headingLevel1Scale).clamp(22.0, 40.0)
          : (fontSize * headingLevel2Scale).clamp(18.0, 32.0);

  /// 标题样式的唯一出处：绘制与分页测量都只能经由这里取数。
  ///
  /// 字距按未缩放的字号折算，与框架 `TextScaler` 只放大 `fontSize`、原样透传
  /// `letterSpacing` 的行为一致；测量侧要放大时同样只 `copyWith(fontSize:)`，
  /// 另写一份 TextStyle 就会在系统字号缩放 ≠ 1 时折出不同的行数。
  static TextStyle headingStyle(ReaderViewSettings settings, int level) {
    final fontSize = headingFontSize(level: level, fontSize: settings.fontSize);
    return TextStyle(
      fontFamily: settings.resolvedFontFamily,
      color: settings.onSurfaceColor.withValues(alpha: 0.90),
      fontSize: fontSize,
      height: level == 1 ? headingLevel1LineHeight : headingLineHeight,
      letterSpacing:
          fontSize * (level == 1 ? headingLevel1LetterSpacingScale : 0.0),
      fontWeight:
          level == 1 ? headingLevel1FontWeight : headingDeeperFontWeight,
    );
  }

  /// 行内样式入口，与分页测量共用同一份实现。
  static TextStyle spanStyle(
    ReaderInlineSpan span,
    ReaderViewSettings settings,
  ) => ReaderViewContent.spanStyle(span, settings);

  @override
  State<ReaderContentBlockItem> createState() => _ReaderContentBlockItemState();
}

class _ReaderContentBlockItemState extends State<ReaderContentBlockItem> {
  int _imageRetry = 0;
  final Map<int, TapGestureRecognizer> _recognizers = {};

  bool get _useInterlinearMode =>
      widget.effectiveInterlinearMode ??
      widget.settings.isInterlinearAnnotationMode;

  bool get _useMarginMode =>
      widget.effectiveMarginMode ?? widget.settings.isMarginAnnotationMode;

  @override
  void dispose() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return switch (widget.block) {
      HeadingBlock block => _heading(block),
      ParagraphBlock block => _paragraphBlock(block),
      ImageBlock block => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          if (event.buttons == kPrimaryButton && widget.onImageTap != null) {
            ReaderPointerClaimScope.claimTap(context, event.pointer);
          }
        },
        child: ReaderContentImage(
          block: block,
          itemId: widget.itemId,
          settings: widget.settings,
          retryCount: _imageRetry,
          onTap: (_) => widget.onImageTap?.call(block.src),
          onRetry: () => setState(() => _imageRetry++),
          clampSlotToConstraints: widget.clampImageSlotToConstraints,
          maxAvailableHeight: widget.maxImageAvailableHeight,
        ),
      ),
      DividerBlock() => _divider(),
      BlockquoteBlock block => _blockquote(block),
      ListBlock block => _list(block),
      TableBlock block => _table(block),
    };
  }

  Widget _heading(HeadingBlock block) {
    final text = block.text;
    final level = block.level;
    final bookAlign = block.align;
    final style = ReaderContentBlockItem.headingStyle(widget.settings, level);
    final textWidget = Text(
      text,
      style: style,
      // 对齐由开关决定是否接管；高度只看文本行数，居中不会改变行数，
      // 所以测量侧不需要跟着改。
      textAlign: widget.settings.headingAlign(bookAlign),
      strutStyle: StrutStyle(
        fontSize: style.fontSize,
        height: style.height,
        leadingDistribution: TextLeadingDistribution.even,
        forceStrutHeight: true,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(
        top: ReaderContentBlockItem.headingTopPadding,
        bottom:
            ReaderContentBlockItem.headingBottomPadding +
            ReaderContentBlockItem.headingBottomSpacing,
      ),
      child: ReaderInlineHighlightLayer(
        fontSize: style.fontSize ?? widget.settings.fontSize,
        isDark: widget.settings.isDark,
        chapterId: widget.chapterId,
        sourceSpans:
            text.isEmpty
                ? const []
                : [
                  ReaderTextSourceSpan(
                    utf16Start: 0,
                    utf16End: text.length,
                    sourceStart: block.startOffset,
                    sourceEnd: block.startOffset + text.length,
                  ),
                ],
        selectionColor: widget.settings.selectionColor,
        highlightRanges: const [],
        child: textWidget,
      ),
    );
  }

  /// 段落正文与段尾留白的装配。
  ///
  /// 留白严格画在每个自然段**下方**（不再前置到顶部导致首段/续页凭空下沉）；
  /// 合并段落块在段间距 > 0 时按自然段边界拆组并插入一致段距，与测量侧完全同源。
  Widget _paragraphBlock(ParagraphBlock block) {
    final trailingSpacing = ReaderContentBlockItem.blockTrailingChrome(
      block,
      widget.settings,
    );
    final intraGap = ReaderContentBlockItem.intraParagraphGapPx(
      block,
      widget.settings,
    );
    final groups =
        intraGap > 0
            ? splitParagraphLineGroups(block.lines)
            : <List<LineData>>[block.lines];

    // 按标注终结所在的自然段分组归属，确保跨段标注只挂载一次且紧贴其结尾段落下方；
    // 为每组按阅读顺序分配 1-based 古籍圈码（① ② ③…），使正文句尾微印与下方夹批一一呼应。
    final interlinearNotesByGroup = <int, List<ReaderAnnotation>>{};
    final interlinearIndexByGroup = <int, Map<String, int>>{};
    final lastGroupById = <String, int>{};
    final annotationById = <String, ReaderAnnotation>{};
    final allowedIds = widget.allowedInterlinearAnnotationIds;
    for (var g = 0; g < groups.length; g++) {
      for (final line in groups[g]) {
        for (final span in line.spans) {
          final annotation = span.annotation;
          if (annotation != null &&
              annotation.hasNote &&
              (allowedIds == null || allowedIds.contains(annotation.id))) {
            lastGroupById[annotation.id] = g;
            annotationById[annotation.id] = annotation;
          }
        }
      }
    }
    for (final entry in lastGroupById.entries) {
      interlinearNotesByGroup
          .putIfAbsent(entry.value, () => <ReaderAnnotation>[])
          .add(annotationById[entry.key]!);
    }
    for (final entry in interlinearNotesByGroup.entries) {
      final indexMap = <String, int>{};
      for (var i = 0; i < entry.value.length; i++) {
        indexMap[entry.value[i].id] = i + 1;
      }
      interlinearIndexByGroup[entry.key] = indexMap;
    }

    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var g = 0; g < groups.length; g++) ...[
          _paragraph(
            groups[g],
            block.style,
            isContinuation: g == 0 && widget.isFirstBlockContinuation,
            interlinearIndexById: interlinearIndexByGroup[g],
          ),
          if (interlinearNotesByGroup[g] case final groupNotes?
              when groupNotes.isNotEmpty)
            ReaderAnimatedInterlinearSlot(
              visible: _useInterlinearMode,
              annotations: groupNotes,
              palette: widget.settings.palette,
              onTapAnnotation: widget.onTapInlineAnnotation,
            ),
          if (g < groups.length - 1 && intraGap > 0) SizedBox(height: intraGap),
        ],
        if (trailingSpacing > 0) SizedBox(height: trailingSpacing),
      ],
    );

    if (widget.settings.followBookTypesetting &&
        block.style != null &&
        ((block.style!.horizontalIndentStartEm ?? 0) > 0 ||
            (block.style!.horizontalIndentEndEm ?? 0) > 0)) {
      content = LayoutBuilder(
        builder: (context, constraints) {
          final width =
              constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : MediaQuery.sizeOf(context).width;
          final indent = ReaderContentBlockItem.paragraphHorizontalIndentPx(
            block.style,
            widget.settings,
            width,
          );
          if (indent.start <= 0 && indent.end <= 0) return content;
          return Padding(
            padding: EdgeInsets.only(left: indent.start, right: indent.end),
            child: content,
          );
        },
      );
    }

    return content;
  }

  Widget _paragraph(
    List<LineData> lines,
    ParagraphStyleSpec? style, {
    required bool isContinuation,
    Map<String, int>? interlinearIndexById,
  }) {
    final lineHeightScale = widget.settings.lineHeightScaleFor(style);
    final fontSizeScale = widget.settings.fontSizeScaleFor(style);
    final built = _buildRichSpansWithHighlights(
      lines,
      textScale: MediaQuery.textScalerOf(context).scale(1.0),
      isBlockContinuation: isContinuation,
      interlinearIndexById: interlinearIndexById,
    );
    final rootSpan = TextSpan(
      style: widget.settings.bodyStyleWith(
        lineHeightScale: lineHeightScale,
        fontSizeScale: fontSizeScale,
      ),
      children: built.spans,
    );
    final textAlign = widget.settings.paragraphAlign(style);
    final strutStyle = widget.settings.bodyStrutStyle(
      lineHeightScale: lineHeightScale,
      fontSizeScale: fontSizeScale,
    );
    final textWidget = Text.rich(
      rootSpan,
      textAlign: textAlign,
      strutStyle: strutStyle,
    );
    return ReaderInlineHighlightLayer(
      fontSize: widget.settings.fontSize * fontSizeScale,
      isDark: widget.settings.isDark,
      chapterId: widget.chapterId,
      sourceSpans: built.sourceSpans,
      selectionColor: widget.settings.selectionColor,
      highlightRanges: built.highlights,
      showNoteCues: _useMarginMode,
      showInterlinearMarkers: _useInterlinearMode,
      onTapInlineAnnotation: widget.onTapInlineAnnotation,
      child: textWidget,
    );
  }

  ({
    List<InlineSpan> spans,
    List<ReaderHighlightSpanRange> highlights,
    List<ReaderTextSourceSpan> sourceSpans,
  })
  _buildRichSpansWithHighlights(
    List<LineData> lines, {
    double textScale = 1,
    bool? isBlockContinuation,
    Map<String, int>? interlinearIndexById,
  }) {
    final continuation = isBlockContinuation ?? widget.isFirstBlockContinuation;
    final allSpans = <InlineSpan>[];
    final highlights = <ReaderHighlightSpanRange>[];
    final sourceSpans = <ReaderTextSourceSpan>[];

    var utf16Cursor = 0;

    int spanUtf16Length(InlineSpan span) {
      if (span is TextSpan) return span.text?.length ?? 0;
      if (span is WidgetSpan) return 1;
      return 0;
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final gap = paragraphGap(
        isFirstLine: i == 0,
        isNewParagraph: line.isNewParagraph,
        previousLineIsEmpty: i > 0 && lines[i - 1].spans.isEmpty,
        isBlockContinuation: continuation,
        startsWithFullWidthIndent: lineStartsWithFullWidthIndent(line.spans),
        indentChars: widget.settings.firstLineIndentChars(line.style),
        isSoftWrap: line.softWrap,
      );
      final gapSpans = paragraphGapSpans(
        gap,
        indentWidth: widget.settings.indentBoxWidth(
          indentChars: gap.indentChars,
          blockquote: _isQuote,
          textScale: textScale,
        ),
      );
      for (final gSpan in gapSpans) {
        allSpans.add(gSpan);
        utf16Cursor += spanUtf16Length(gSpan);
      }
      utf16Cursor = _collectSpans(
        allSpans,
        line.spans,
        utf16Cursor: utf16Cursor,
        highlights: highlights,
        sourceSpans: sourceSpans,
        interlinearIndexById: interlinearIndexById,
      );
      if (line.spans.isNotEmpty) {
        final beforeTrim =
            allSpans.isNotEmpty ? spanUtf16Length(allSpans.last) : 0;
        trimTrailingSpacesInSpans(allSpans);
        final afterTrim =
            allSpans.isNotEmpty ? spanUtf16Length(allSpans.last) : 0;
        final trimmedDelta = beforeTrim - afterTrim;
        if (trimmedDelta > 0) {
          utf16Cursor -= trimmedDelta;
          if (sourceSpans.isNotEmpty) {
            final lastSrc = sourceSpans.last;
            final nextEnd = (lastSrc.utf16End - trimmedDelta).clamp(
              lastSrc.utf16Start,
              lastSrc.utf16End,
            );
            final nextSrcEnd = (lastSrc.sourceEnd - trimmedDelta).clamp(
              lastSrc.sourceStart,
              lastSrc.sourceEnd,
            );
            if (nextEnd > lastSrc.utf16Start &&
                nextSrcEnd > lastSrc.sourceStart) {
              sourceSpans[sourceSpans.length - 1] = ReaderTextSourceSpan(
                utf16Start: lastSrc.utf16Start,
                utf16End: nextEnd,
                sourceStart: lastSrc.sourceStart,
                sourceEnd: nextSrcEnd,
              );
            } else {
              sourceSpans.removeLast();
            }
          }
        }
      }
    }

    return (spans: allSpans, highlights: highlights, sourceSpans: sourceSpans);
  }

  /// 本条目正在绘制的块是否为引用块：引用块的字号比正文大 1px。
  bool get _isQuote => widget.block is BlockquoteBlock;

  int _collectSpans(
    List<InlineSpan> out,
    List<ReaderInlineSpan> spans, {
    required int utf16Cursor,
    required List<ReaderHighlightSpanRange> highlights,
    required List<ReaderTextSourceSpan> sourceSpans,
    Map<String, int>? interlinearIndexById,
  }) {
    var cursor = utf16Cursor;
    for (final span in spans) {
      // 字号、字族已在 spanStyle 内表达（含行内代码），此处只补不影响字宽的绘制属性。
      // 批注与搜索高亮改由底层 ReaderInlineHighlightLayer 统一行盒绘制，
      // 不再向 TextSpan 写入 backgroundColor，彻底消灭字符高低锯齿与两端对齐叠缝。
      var style = ReaderContentBlockItem.spanStyle(span, widget.settings);
      final spanLen = span.text.length;
      if (spanLen > 0) {
        sourceSpans.add(
          ReaderTextSourceSpan(
            utf16Start: cursor,
            utf16End: cursor + spanLen,
            sourceStart: span.startOffset,
            sourceEnd: span.startOffset + spanLen,
          ),
        );
      }
      final highlightColor = span.backgroundColor ?? style.backgroundColor;
      if (highlightColor != null && spanLen > 0) {
        final ann = span.annotation;
        highlights.add(
          ReaderHighlightSpanRange(
            start: cursor,
            end: cursor + spanLen,
            color: highlightColor,
            style: span.annotationStyle ?? ReaderAnnotationStyle.highlight,
            annotation: ann,
            interlinearIndex:
                ann == null ? null : interlinearIndexById?[ann.id],
          ),
        );
        // 移除 spanStyle 里 <mark> 自带的 backgroundColor，由统一行盒层一并绘制。
        style = style.copyWith(backgroundColor: Colors.transparent);
      } else if (span.isCode) {
        style = style.copyWith(
          backgroundColor: widget.settings.onSurfaceVariantColor.withValues(
            alpha: 0.08,
          ),
        );
      }

      if (span.href != null) {
        out.add(
          TextSpan(
            text: span.text,
            style: style.copyWith(
              color: widget.settings.accentColor,
              decoration: TextDecoration.underline,
            ),
            mouseCursor: SystemMouseCursors.click,
            recognizer: _recognizerFor(span.startOffset, span.href!),
          ),
        );
        cursor += spanLen;
        continue;
      }
      out.add(TextSpan(text: span.text, style: style));
      cursor += spanLen;
    }
    return cursor;
  }

  TapGestureRecognizer _recognizerFor(int startOffset, String href) {
    final key = Object.hash(widget.chapterId, startOffset, href);
    final existing = _recognizers[key];
    final _LinkTapGestureRecognizer recognizer;
    if (existing is _LinkTapGestureRecognizer) {
      recognizer = existing;
    } else {
      existing?.dispose();
      recognizer = _LinkTapGestureRecognizer(
        onPointerClaimed: (pointer) {
          if (mounted) {
            ReaderPointerClaimScope.claimTap(context, pointer);
          }
        },
      );
      _recognizers[key] = recognizer;
    }
    // 父组件重建会替换 onLinkTap 闭包，缓存命中时也必须刷新回调。
    recognizer.onTap = () => widget.onLinkTap?.call(href);
    return recognizer;
  }

  Widget _divider() {
    final lineColor = widget.settings.onSurfaceVariantColor.withValues(
      alpha: 0.20,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: ReaderContentBlockItem.dividerVerticalPadding,
      ),
      child: Center(
        child: SizedBox(
          width: 96,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(height: 0.5, color: lineColor),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                color: widget.settings.surfaceColor,
                child: Icon(
                  Icons.auto_stories_rounded,
                  color: widget.settings.onSurfaceVariantColor.withValues(
                    alpha: 0.36,
                  ),
                  size: ReaderContentBlockItem.dividerGlyphSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _blockquote(BlockquoteBlock block) {
    final bookSpacing =
        widget.settings.fontSize *
        widget.settings.blockquoteSpacingScaleFor(block.style);
    // 盒子的上下留白属于整个引用而不是每一段：拆段后只有带标记的那一侧画，
    // 相邻两段因此是相接的（竖条与底色连成一条），不会各凭空多出 48px。
    final spacing = block.hasBottomPadding ? bookSpacing : 0.0;
    final outerTop =
        block.hasTopPadding
            ? ReaderContentBlockItem.blockquoteOuterTopPadding
            : 0.0;
    final outerBottom =
        block.hasBottomPadding
            ? ReaderContentBlockItem.blockquoteOuterBottomPadding + spacing
            : 0.0;
    final innerTop =
        block.hasTopPadding
            ? ReaderContentBlockItem.blockquoteInnerVerticalPadding
            : 0.0;
    final innerBottom =
        block.hasBottomPadding
            ? ReaderContentBlockItem.blockquoteInnerVerticalPadding
            : 0.0;
    final quoteInterlinearNotes = <ReaderAnnotation>[];
    final quoteInterlinearIndex = <String, int>{};
    final seenQuoteNotes = <String>{};
    final allowedQuoteIds = widget.allowedInterlinearAnnotationIds;
    for (final line in block.lines) {
      for (final span in line.spans) {
        final annotation = span.annotation;
        if (annotation != null &&
            annotation.hasNote &&
            (allowedQuoteIds == null ||
                allowedQuoteIds.contains(annotation.id)) &&
            seenQuoteNotes.add(annotation.id)) {
          quoteInterlinearNotes.add(annotation);
          quoteInterlinearIndex[annotation.id] = quoteInterlinearNotes.length;
        }
      }
    }
    final quoteBox = Padding(
      padding: EdgeInsets.only(top: innerTop, bottom: innerBottom),
      child: Stack(
        children: [
          // 稿子的强调条是 3px 圆角胶囊、上下各内缩 3px，且引用块没有底色。
          Positioned(
            left: 0,
            top: ReaderContentBlockItem.blockquoteBarInset,
            bottom: ReaderContentBlockItem.blockquoteBarInset,
            child: Container(
              width: ReaderContentBlockItem.blockquoteBarWidth,
              decoration: BoxDecoration(
                color: widget.settings.accentColor,
                borderRadius: BorderRadius.circular(
                  ReaderContentBlockItem.blockquoteBarRadius,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(
              left: ReaderContentBlockItem.blockquoteInnerLeftPadding,
            ),
            child: () {
              final built = _buildRichSpansWithHighlights(
                block.lines,
                textScale: MediaQuery.textScalerOf(context).scale(1.0),
                interlinearIndexById: quoteInterlinearIndex,
              );
              final lineHeightScale = widget.settings.lineHeightScaleFor(
                block.style,
              );
              final rootSpan = TextSpan(
                // 稿子：引用文字比正文大 1px、行高固定 1.75、色偏强调色。
                style: widget.settings
                    .blockquoteStyle(lineHeightScale: lineHeightScale)
                    .copyWith(color: widget.settings.quoteTextColor),
                children: built.spans,
              );
              final textAlign = widget.settings.blockquoteAlign(block.style);
              final strutStyle = widget.settings.blockquoteStrutStyle(
                lineHeightScale: lineHeightScale,
              );
              final textWidget = Text.rich(
                rootSpan,
                textAlign: textAlign,
                strutStyle: strutStyle,
              );
              return ReaderInlineHighlightLayer(
                fontSize: widget.settings.baseFontSize(blockquote: true),
                isDark: widget.settings.isDark,
                chapterId: widget.chapterId,
                sourceSpans: built.sourceSpans,
                selectionColor: widget.settings.selectionColor,
                highlightRanges: built.highlights,
                showNoteCues: _useMarginMode,
                showInterlinearMarkers: _useInterlinearMode,
                onTapInlineAnnotation: widget.onTapInlineAnnotation,
                child: textWidget,
              );
            }(),
          ),
        ],
      ),
    );

    return Padding(
      // 书在 blockquote 上写过的下外边距加在引用盒之外，与 `blockChromeHeight`
      // 收取的是同一个表达式；强调条只跟着文字盒，不跟着外边距拉长。
      padding: EdgeInsets.only(top: outerTop, bottom: outerBottom),
      child:
          quoteInterlinearNotes.isEmpty
              ? quoteBox
              : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  quoteBox,
                  ReaderAnimatedInterlinearSlot(
                    visible: _useInterlinearMode,
                    annotations: quoteInterlinearNotes,
                    palette: widget.settings.palette,
                    onTapAnnotation: widget.onTapInlineAnnotation,
                    topSpacing: 6.0,
                  ),
                ],
              ),
    );
  }

  Widget _list(ListBlock block) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: ReaderContentBlockItem.listVerticalPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < block.items.length; i++)
            Padding(
              padding: const EdgeInsets.only(
                bottom: ReaderContentBlockItem.listItemBottomSpacing,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: ReaderContentBlockItem.listMarkerColumnWidth,
                    child: Text(
                      block.isOrdered ? '${i + 1}.' : '•',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                        color: widget.settings.onSurfaceColor.withValues(
                          alpha: 0.70,
                        ),
                        fontSize: widget.settings.fontSize,
                        height: widget.settings.lineHeight,
                        leadingDistribution: TextLeadingDistribution.even,
                      ),
                    ),
                  ),
                  Expanded(
                    child: () {
                      final seen = <String>{};
                      final itemNotes = <ReaderAnnotation>[];
                      final itemIndexById = <String, int>{};
                      final allowedListIds =
                          widget.allowedInterlinearAnnotationIds;
                      for (final span in block.items[i].spans) {
                        final annotation = span.annotation;
                        if (annotation != null &&
                            annotation.hasNote &&
                            (allowedListIds == null ||
                                allowedListIds.contains(annotation.id)) &&
                            seen.add(annotation.id)) {
                          itemNotes.add(annotation);
                          itemIndexById[annotation.id] = itemNotes.length;
                        }
                      }
                      final out = <InlineSpan>[];
                      final itemHighlights = <ReaderHighlightSpanRange>[];
                      final itemSourceSpans = <ReaderTextSourceSpan>[];
                      _collectSpans(
                        out,
                        block.items[i].spans,
                        utf16Cursor: 0,
                        highlights: itemHighlights,
                        sourceSpans: itemSourceSpans,
                        interlinearIndexById: itemIndexById,
                      );
                      final textWidget = Text.rich(
                        TextSpan(
                          style: widget.settings.bodyStyle,
                          children: out,
                        ),
                        strutStyle: widget.settings.bodyStrutStyle(),
                      );
                      final layeredText = ReaderInlineHighlightLayer(
                        fontSize: widget.settings.fontSize,
                        isDark: widget.settings.isDark,
                        chapterId: widget.chapterId,
                        sourceSpans: itemSourceSpans,
                        selectionColor: widget.settings.selectionColor,
                        highlightRanges: itemHighlights,
                        showNoteCues: _useMarginMode,
                        showInterlinearMarkers: _useInterlinearMode,
                        onTapInlineAnnotation: widget.onTapInlineAnnotation,
                        child: textWidget,
                      );
                      if (itemNotes.isEmpty) return layeredText;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          layeredText,
                          ReaderAnimatedInterlinearSlot(
                            visible: _useInterlinearMode,
                            annotations: itemNotes,
                            palette: widget.settings.palette,
                            onTapAnnotation: widget.onTapInlineAnnotation,
                          ),
                        ],
                      );
                    }(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  InlineSpan _listOrTableSpan(ReaderInlineSpan span, {FontWeight? weight}) {
    var style = ReaderContentBlockItem.spanStyle(span, widget.settings);
    if (span.backgroundColor != null) {
      style = style.copyWith(backgroundColor: span.backgroundColor);
    }
    if (weight != null) {
      style = style.copyWith(fontWeight: weight);
    }
    if (span.href != null) {
      return TextSpan(
        text: span.text,
        style: style.copyWith(
          color: widget.settings.accentColor,
          decoration: TextDecoration.underline,
        ),
        recognizer: _recognizerFor(span.startOffset, span.href!),
      );
    }
    return TextSpan(text: span.text, style: style);
  }

  Widget _table(TableBlock block) {
    return ReaderTableBlockView(
      rows: block.rows,
      settings: widget.settings,
      spanBuilder: _listOrTableSpan,
    );
  }
}

/// 仅在命中超链接文本片段时向 [ReaderPointerClaimScope] 登记指针，
/// 防止翻页模式点击脚注/文内链接时穿透触发左右热区翻页。
class _LinkTapGestureRecognizer extends TapGestureRecognizer {
  _LinkTapGestureRecognizer({required this.onPointerClaimed});

  final void Function(int pointer) onPointerClaimed;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    onPointerClaimed(event.pointer);
    super.addAllowedPointer(event);
  }
}
