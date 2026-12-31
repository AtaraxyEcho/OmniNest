import 'dart:ui';

import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_find_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';

/// 将阅读批注投影到内容块并按批注边界切分行内文本。
abstract final class ReaderContentAnnotationProjector {
  static List<ContentBlock> apply(
    List<ContentBlock> blocks,
    List<ReaderAnnotation> annotations, {
    String? searchQuery,
    Color searchHighlightColor = ReaderReadingPalette.searchHit,
  }) {
    final trimmedQuery = searchQuery?.trim() ?? '';
    final hasSearch = isValidBookSearchQuery(trimmedQuery);
    if (annotations.isEmpty && !hasSearch) return blocks;
    final orderedAnnotations = [...annotations]
      ..sort((left, right) => left.startOffset.compareTo(right.startOffset));
    final lowerNeedle = hasSearch ? trimmedQuery.toLowerCase() : null;
    final projected =
        orderedAnnotations.isEmpty
            ? blocks
            : blocks.map((block) {
              if (block is ParagraphBlock) {
                return ParagraphBlock(
                  lines: _applyToLines(block.lines, orderedAnnotations),
                  hasTrailingSpacing: block.hasTrailingSpacing,
                  hasBottomSpacing: block.hasBottomSpacing,
                  style: block.style,
                );
              }
              if (block is BlockquoteBlock) {
                return BlockquoteBlock(
                  lines: _applyToLines(block.lines, orderedAnnotations),
                  startOffset: block.startOffset,
                  style: block.style,
                  hasTopPadding: block.hasTopPadding,
                  hasBottomPadding: block.hasBottomPadding,
                );
              }
              if (block is ListBlock) {
                return ListBlock(
                  items:
                      block.items.map((item) {
                        return ListItemData(
                          spans: _applyToSpans(item.spans, orderedAnnotations),
                        );
                      }).toList(),
                  isOrdered: block.isOrdered,
                  startOffset: block.startOffset,
                );
              }
              if (block is TableBlock) {
                return TableBlock(
                  rows:
                      block.rows.map((row) {
                        return TableRowData(
                          cells:
                              row.cells.map((cell) {
                                return _applyToSpans(cell, orderedAnnotations);
                              }).toList(),
                          isHeader: row.isHeader,
                        );
                      }).toList(),
                  startOffset: block.startOffset,
                );
              }
              return block;
            }).toList();
    if (lowerNeedle == null) return projected;
    return projected
        .map(
          (block) =>
              _applySearchToBlock(block, lowerNeedle, searchHighlightColor),
        )
        .toList();
  }

  static ContentBlock _applySearchToBlock(
    ContentBlock block,
    String lowerNeedle,
    Color hitColor,
  ) {
    if (block is ParagraphBlock) {
      return ParagraphBlock(
        lines: _applySearchToLines(block.lines, lowerNeedle, hitColor),
        hasTrailingSpacing: block.hasTrailingSpacing,
        hasBottomSpacing: block.hasBottomSpacing,
        style: block.style,
      );
    }
    if (block is BlockquoteBlock) {
      return BlockquoteBlock(
        lines: _applySearchToLines(block.lines, lowerNeedle, hitColor),
        startOffset: block.startOffset,
        style: block.style,
        hasTopPadding: block.hasTopPadding,
        hasBottomPadding: block.hasBottomPadding,
      );
    }
    return block;
  }

  static List<LineData> _applySearchToLines(
    List<LineData> lines,
    String lowerNeedle,
    Color hitColor,
  ) {
    return lines
        .map(
          (line) => LineData(
            spans: [
              for (final span in line.spans)
                ..._splitSpanBySearch(span, lowerNeedle, hitColor),
            ],
            isNewParagraph: line.isNewParagraph,
            collapsedChars: line.collapsedChars,
            trailingCollapsedChars: line.trailingCollapsedChars,
            softWrap: line.softWrap,
            style: line.style,
          ),
        )
        .toList();
  }

  static List<ReaderInlineSpan> _splitSpanBySearch(
    ReaderInlineSpan span,
    String lowerNeedle,
    Color hitColor,
  ) {
    final lowerText = span.text.toLowerCase();
    var pos = lowerText.indexOf(lowerNeedle);
    if (pos < 0) return [span];
    final out = <ReaderInlineSpan>[];
    var cursor = 0;
    final needleLen = lowerNeedle.length;
    while (pos >= 0) {
      if (pos > cursor) {
        out.add(_copySpan(span, span.startOffset + cursor, pos - cursor));
      }
      out.add(
        _copySpan(
          span,
          span.startOffset + pos,
          needleLen,
          backgroundColor: hitColor,
        ),
      );
      cursor = pos + needleLen;
      pos = lowerText.indexOf(lowerNeedle, cursor);
    }
    if (cursor < span.text.length) {
      out.add(
        _copySpan(span, span.startOffset + cursor, span.text.length - cursor),
      );
    }
    return out;
  }

  static List<LineData> _applyToLines(
    List<LineData> lines,
    List<ReaderAnnotation> annotations,
  ) {
    return lines.map((line) {
      // 重建行必须带上全部字段：
      // - isNewParagraph 是首行缩进标记，丢了会让加过批注的段落失去首行缩进；
      // - style 是书给该源段落的排版，绘制侧 `firstLineIndentChars(line.style)`
      //   取它，丢了「跟随原书」下书表达的缩进会整章消失，而测量侧仍用带样式的
      //   ChapterData.blocks ⇒ 测量/渲染分叉（固定 itemExtent 下裁行、页预算偏一行）；
      // - trailingCollapsedChars 参与 LineData.sourceChars 记账，丢了会让批注偏移
      //   与页裁剪落到不同字符位置。
      return LineData(
        spans: _applyToSpans(line.spans, annotations),
        isNewParagraph: line.isNewParagraph,
        collapsedChars: line.collapsedChars,
        trailingCollapsedChars: line.trailingCollapsedChars,
        softWrap: line.softWrap,
        style: line.style,
      );
    }).toList();
  }

  static List<ReaderInlineSpan> _applyToSpans(
    List<ReaderInlineSpan> spans,
    List<ReaderAnnotation> annotations,
  ) {
    final result = <ReaderInlineSpan>[];
    for (final span in spans) {
      result.addAll(_splitSpan(span, annotations));
    }
    return result;
  }

  static List<ReaderInlineSpan> _splitSpan(
    ReaderInlineSpan span,
    List<ReaderAnnotation> annotations,
  ) {
    final spanStart = span.startOffset;
    final spanEnd = spanStart + span.text.length;
    final overlapping =
        annotations
            .where(
              (annotation) =>
                  annotation.startOffset < spanEnd &&
                  annotation.endOffset > spanStart,
            )
            .toList();
    if (overlapping.isEmpty) return [span];

    // 按所有重叠批注的起止边界切分基本区间，避免外层批注推进 cursor 后吞掉内层嵌套批注。
    final boundaries = <int>{spanStart, spanEnd};
    for (final annotation in overlapping) {
      boundaries.add(annotation.startOffset.clamp(spanStart, spanEnd));
      boundaries.add(annotation.endOffset.clamp(spanStart, spanEnd));
    }
    final sortedPoints = boundaries.toList()..sort();

    final result = <ReaderInlineSpan>[];
    for (var i = 0; i < sortedPoints.length - 1; i++) {
      final segStart = sortedPoints[i];
      final segEnd = sortedPoints[i + 1];
      if (segStart >= segEnd) continue;

      ReaderAnnotation? winner;
      for (final annotation in overlapping) {
        if (annotation.startOffset <= segStart &&
            annotation.endOffset >= segEnd) {
          if (winner == null) {
            winner = annotation;
          } else {
            // 嵌套/重叠区间优先渲染范围更紧凑的内层批注；同范围时带想法或更新者优先。
            final curLen = annotation.endOffset - annotation.startOffset;
            final winLen = winner.endOffset - winner.startOffset;
            if (curLen < winLen ||
                (curLen == winLen &&
                    annotation.hasNote &&
                    !winner.hasNote)) {
              winner = annotation;
            }
          }
        }
      }

      final segText = span.text.substring(
        segStart - spanStart,
        segEnd - spanStart,
      );
      if (winner == null) {
        result.add(
          _copySpan(
            span,
            segStart,
            segEnd - segStart,
            textOverride: segText,
          ),
        );
      } else {
        final color = ReaderAnnotationHandler.parseAnnotationColor(
          winner.color,
        );
        result.add(
          _copySpan(
            span,
            segStart,
            segEnd - segStart,
            backgroundColor: color.withValues(alpha: 0.25),
            annotationStyle: winner.annotationStyle,
            annotation: winner,
            textOverride: segText,
          ),
        );
      }
    }
    return result;
  }

  static ReaderInlineSpan _copySpan(
    ReaderInlineSpan source,
    int startOffset,
    int length, {
    Color? backgroundColor,
    ReaderAnnotationStyle? annotationStyle,
    ReaderAnnotation? annotation,
    String? textOverride,
  }) {
    return ReaderInlineSpan(
      text:
          textOverride ??
          source.text.substring(
            startOffset - source.startOffset,
            startOffset - source.startOffset + length,
          ),
      isBold: source.isBold,
      isItalic: source.isItalic,
      isHeading: source.isHeading,
      href: source.href,
      isCode: source.isCode,
      startOffset: startOffset,
      backgroundColor: backgroundColor ?? source.backgroundColor,
      annotationStyle: annotationStyle ?? source.annotationStyle,
      annotation: annotation ?? source.annotation,
      isSuperscript: source.isSuperscript,
      isSubscript: source.isSubscript,
      isMarked: source.isMarked,
      isDeleted: source.isDeleted,
      isUnderlined: source.isUnderlined,
      bookBold: source.bookBold,
      bookItalic: source.bookItalic,
      bookFontSizeScale: source.bookFontSizeScale,
    );
  }
}
