import 'dart:ui' show TextAlign;

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:omninest/features/reader/presentation/widgets/reader_book_stylesheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';

export 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
export 'package:omninest/features/reader/presentation/widgets/reader_html_text.dart';

// ── 分文件（同一库，私有成员共享）──
// 各块型的处理器在 reader_html_parser_blocks.dart，段内换行折叠与内联提取在 reader_html_parser_text.dart。

/// 清洗文本中的占宽不可见 Unicode 字符。
///
/// -  （不换行空格）→ 普通空格，避免 RichText 换行计算异常
/// - ​（零宽空格）、‌、‍、﻿、­、⁠ → 移除
String _sanitizeText(String text) {
  return text
      .replaceAll(' ', ' ')
      .replaceAll('​', '')
      .replaceAll('‌', '')
      .replaceAll('‍', '')
      .replaceAll('﻿', '')
      .replaceAll('­', '')
      .replaceAll('⁠', '');
}

// ── HTML Parser (DOM-based) ──

/// 解析上下文，携带文本偏移量状态，替代全局可变变量。
class _ParseContext {
  _ParseContext(this.styles);

  /// 这本书声明过的样式表，元素的内联 `style` 在解析时就地与它层叠。
  final BookStyleSheet styles;

  int offset = 0;

  /// 章内锚点（`id` / `name`）在字符域里的位置，与块偏移、页区间同一个域。
  ///
  /// 跳转以前按 `stripHtml(前缀).length` 反推，那是第三个域：实体、`<title>`、
  /// 标签空白都不在块的字符计数里，落到页上会偏十几到几十字符。
  final Map<String, int> anchors = {};

  /// 记录一个元素携带的锚点名。只登记第一次出现的位置，重复 id 按 DOM 顺序取先者。
  void noteAnchor(dom.Element element) {
    for (final key in const ['id', 'name']) {
      final value = element.attributes[key];
      if (value == null || value.isEmpty) continue;
      anchors.putIfAbsent(value, () => offset);
    }
  }
}

/// isolate 侧的章节解析入口：正文与这本书在本章生效的样式表一次传入。
///
/// `compute` 只能带一个位置参数，所以入参是一条 record，返回也带上出参 anchors：
/// 跨 isolate 不整体打包的话，大章走 isolate 时锚点会静默丢失，跳回旧算法的偏移口径。
({List<ContentBlock> blocks, Map<String, int> anchors}) parseChapterPayload(
  ({String html, String css}) chapter,
) {
  final anchors = <String, int>{};
  return (
    blocks: parseBlocks(chapter.html, anchors: anchors, css: chapter.css),
    anchors: anchors,
  );
}

/// 解析 HTML 为内容块列表。
///
/// 使用 DOM 解析器替代正则，正确处理嵌套标签、
/// 畸形 HTML 和 HTML 实体。
///
/// [anchors] 非空时，把章内锚点（`id` / `name`）在字符域里的位置写进去，
/// 供跳转使用同一个偏移口径。
///
/// [css] 是这本书在本章生效的外部样式表全文，由调用方按**本章的次序**拼好传入：
/// EPUB 的样式表不再随正文流动，改为书级池 + 章节次序引用（见 `_authorCssText`）。
List<ContentBlock> parseBlocks(
  String html, {
  Map<String, int>? anchors,
  String css = '',
}) {
  if (html.trim().isEmpty) return [];

  final document = html_parser.parse(html);
  final body = document.body;
  if (body == null) return [];

  final rawBlocks = <ContentBlock>[];
  final ctx = _ParseContext(
    BookStyleSheet.parse(_authorCssText(document, css)),
  );
  _walkNode(body, rawBlocks, _StyleContext(), ctx);
  anchors?.addAll(ctx.anchors);

  // 先把下一段的上边距折成前一段的尾间距，再合并连续段落块。
  // 顺序不能颠倒：合并以后"段与段之间"这一层就不存在了，top-margin 型的书
  // （靠上边距分段）会在合并块内部丢掉全部留白。
  final blocks = _mergeConsecutiveParagraphs(
    _foldParagraphTopMargins(rawBlocks),
  );
  return blocks;
}

/// 把下一段的上外边距折进前一段的尾间距，口径同 CSS 的相邻兄弟外边距折叠。
///
/// 阅读器只花"块尾间距"这一份额度（前间距会让同一处被上下两块各算一遍），所以
/// 折算发生在解析期：段距 = max(自身 margin-bottom, 下一段 margin-top)。
/// 作用范围是扁平化后的相邻块——跨父级的相邻在规范里还受父级边距影响，这里按同
/// 一规则近似，最坏是多给一点这本书自己索要的留白。
List<ContentBlock> _foldParagraphTopMargins(List<ContentBlock> blocks) {
  final hasLeading = blocks.any(
    (block) =>
        block is ParagraphBlock && (block.style?.topMarginScale ?? 0) > 0,
  );
  if (!hasLeading) return blocks;

  final result = <ContentBlock>[];
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    if (block is! ParagraphBlock || block.style == null) {
      result.add(block);
      continue;
    }
    final style = block.style!;
    // XHTML 源码里段落之间的缩进空白也会被切成段落块，它们在合并时被丢掉、
    // 不构成兄弟之间的隔断，查"下一段"时必须跳过，否则上边距永远找不到归属。
    var nextIndex = i + 1;
    while (nextIndex < blocks.length &&
        _isBlankParagraphBlock(blocks[nextIndex])) {
      nextIndex++;
    }
    final next = nextIndex < blocks.length ? blocks[nextIndex] : null;
    final leading = next is ParagraphBlock ? next.style?.topMarginScale : null;
    final trailing = style.paragraphSpacingScale;
    var spacing =
        leading == null
            ? trailing
            : trailing == null
            ? leading
            : (trailing > leading ? trailing : leading);
    // 序列里第一个段落没有前置兄弟来代收它的上边距（紧跟标题、分隔线之后的那一段
    // 同理）：折叠规则在这里退化成自己交给自己，否则这一段之前的留白凭空消失。
    final ownTop = style.topMarginScale;
    if (ownTop != null && !_hasPrecedingParagraph(blocks, i)) {
      spacing = spacing == null || ownTop > spacing ? ownTop : spacing;
    }
    if (spacing == trailing) {
      result.add(block);
      continue;
    }
    final folded = ParagraphStyleSpec(
      firstLineIndentChars: style.firstLineIndentChars,
      paragraphSpacingScale: spacing,
      lineHeightScale: style.lineHeightScale,
      textAlign: style.textAlign,
      horizontalIndentStartEm: style.horizontalIndentStartEm,
      horizontalIndentEndEm: style.horizontalIndentEndEm,
      fontWeightBold: style.fontWeightBold,
      fontStyleItalic: style.fontStyleItalic,
      fontSizeScale: style.fontSizeScale,
      pageBreakBefore: style.pageBreakBefore,
    );
    result.add(
      ParagraphBlock(
        // 行上的样式只更新块级那两份：缩进要保留这一行自己登记过的值（样式表没写、
        // 源文本用全角空格写的那一格），而 `topMarginScale` 必须继续留空——
        // 前间距已经折进这一段自己的尾间距，行上再带一份会被合并块当成本段的表达，
        // 相邻两段就各扣一次。
        lines: [
          for (final line in block.lines)
            line.withStyle(
              ParagraphStyleSpec(
                firstLineIndentChars:
                    style.firstLineIndentChars ??
                    line.style?.firstLineIndentChars,
                paragraphSpacingScale: spacing,
                // 空行留白要原样带过去：合并阶段才把它转记成块尾段距，
                // 这里漏掉的话靠 margin-top 分段的书同时失去两种留白。
                paragraphBlankGapLines: line.style?.paragraphBlankGapLines,
                lineHeightScale:
                    style.lineHeightScale ?? line.style?.lineHeightScale,
                textAlign: style.textAlign,
                horizontalIndentStartEm: style.horizontalIndentStartEm,
                horizontalIndentEndEm: style.horizontalIndentEndEm,
                fontWeightBold: style.fontWeightBold,
                fontStyleItalic: style.fontStyleItalic,
                fontSizeScale: style.fontSizeScale,
                pageBreakBefore: style.pageBreakBefore,
              ),
            ),
        ],
        hasTrailingSpacing: block.hasTrailingSpacing,
        hasBottomSpacing: block.hasBottomSpacing,
        style: folded,
      ),
    );
  }
  return result;
}

/// [blocks] 里第 [index] 个段落之前是否已经有一个段落块。
///
/// 只算段落：标题与分隔线在版面上把上一段隔开了，它们之后的第一段必须自己交出
/// 上边距。空白段落块（只有缩进空格的假段）会在合并时被丢掉，不构成隔断。
bool _hasPrecedingParagraph(List<ContentBlock> blocks, int index) {
  for (var i = index - 1; i >= 0; i--) {
    final block = blocks[i];
    if (_isBlankParagraphBlock(block)) {
      continue;
    }
    if (block is ParagraphBlock) {
      return true;
    }
    if (block is HeadingBlock || block is DividerBlock) {
      return false;
    }
  }
  return false;
}

/// 按「样式表明写 > 源文本字面 > 分段机制推断」的次序补齐缩进。
///
/// 第三档只补一种情况：这本书给段落要了留白（`margin-bottom` 或 `margin-top`），
/// 却在元素自己到根的链上从头到尾没写过 `text-indent` —— 那是"顶格 + 段距"的版式，
/// 浏览器里它的 `text-indent` 计算值就是 0（CSS 2.1 的 initial 值）。果麦那一类书整本
/// 都是这型：开关打开后若仍由阅读器补两个字，就成了"又缩进又留白"的双重分段，两头都不像。
/// 书连样式表都没提供时不推断——那本书对排版什么都没说，交给阅读器默认档。
///
/// 只在跟随档被采纳（`ReaderViewSettings.firstLineIndentChars` 把关），关闭档一寸不动。
ParagraphStyleSpec? _withSpacingInferredIndent(ParagraphStyleSpec? style) {
  if (style == null || style.firstLineIndentChars != null) return style;
  final separatesBySpacing =
      (style.paragraphSpacingScale ?? 0) > 0 || (style.topMarginScale ?? 0) > 0;
  if (!separatesBySpacing) return style;
  return ParagraphStyleSpec(
    firstLineIndentChars: 0,
    paragraphSpacingScale: style.paragraphSpacingScale,
    topMarginScale: style.topMarginScale,
    lineHeightScale: style.lineHeightScale,
    textAlign: style.textAlign,
    horizontalIndentStartEm: style.horizontalIndentStartEm,
    horizontalIndentEndEm: style.horizontalIndentEndEm,
    fontWeightBold: style.fontWeightBold,
    fontStyleItalic: style.fontStyleItalic,
    fontSizeScale: style.fontSizeScale,
    pageBreakBefore: style.pageBreakBefore,
  );
}

/// 把"后一段之前的空白行数"转记成这一块自己的尾留白。
///
/// 始终以传入值为准（包括传 0 表示没有留白）：块样式取自首行的样式，而首行那份
/// `paragraphBlankGapLines` 描述的是**这一段之前**的白，留着它就成了这一段的段后距。
ParagraphStyleSpec? _withTrailingBlankGap(
  ParagraphStyleSpec? style,
  int gapLines,
) {
  final gap = gapLines > 0 ? gapLines : null;
  if (style == null) {
    return gap == null ? null : ParagraphStyleSpec(paragraphBlankGapLines: gap);
  }
  if (style.paragraphBlankGapLines == gap) return style;
  return ParagraphStyleSpec(
    firstLineIndentChars: style.firstLineIndentChars,
    paragraphSpacingScale: style.paragraphSpacingScale,
    topMarginScale: style.topMarginScale,
    paragraphBlankGapLines: gap,
    lineHeightScale: style.lineHeightScale,
    textAlign: style.textAlign,
    horizontalIndentStartEm: style.horizontalIndentStartEm,
    horizontalIndentEndEm: style.horizontalIndentEndEm,
    fontWeightBold: style.fontWeightBold,
    fontStyleItalic: style.fontStyleItalic,
    fontSizeScale: style.fontSizeScale,
    pageBreakBefore: style.pageBreakBefore,
  );
}

/// 收集这份文档的作者样式表：文档内联的 `<style>` 在前，[external] 拼在最后。
///
/// 顺序就是层叠的源序，不能反。书的内联 `<style>` 基本都写在 head，外部表由同一份
/// head 里的 `<link>` 引用、按引用点生效，于是同特异度的冲突规则由外部表胜出；
/// 反过来拼会让外部表输给章节自己的一份内联声明。
/// `<style>` 的文本不会进正文（见 `_isNonContentTag`），在这里只作为层叠的作者段使用。
String _authorCssText(dom.Document document, String external) {
  final buffer = StringBuffer();
  for (final node in document.querySelectorAll('style')) {
    buffer
      ..write(node.text)
      ..write('\n');
  }
  if (external.isNotEmpty) {
    buffer
      ..write(external)
      ..write('\n');
  }
  return buffer.toString();
}

// ── 段落合并 ──

/// 合并连续的 ParagraphBlock 为单个块。
///
/// 中文排版靠首行缩进区分段落，不需要段落间换行或间距。
/// 合并后所有行在同一个 Text.rich 中渲染，消除 Column 布局产生的自然换行。
/// 判断行是否只包含空白字符（空格、换行、制表符等）。
bool _isBlankLine(LineData line) {
  if (line.spans.isEmpty) return true;
  final text = line.spans.map((s) => s.text).join();
  return text.trim().isEmpty;
}

/// 整块都是空白（源码缩进、段间换行）的段落块：合并时会被丢掉，也不构成兄弟块之间的隔断。
bool _isBlankParagraphBlock(ContentBlock block) =>
    block is ParagraphBlock &&
    (block.lines.isEmpty || block.lines.every(_isBlankLine));

/// 合并段落块的分块上限：行数与字符数双阈值，先到先切。
///
/// 段落合并会把连续段落压进单个 TextPainter 才能消除 Column 的行间空隙；
/// 不设上限时整章会退化为一个块，测高与分页的所有分批防线同时失效。
const _maxMergedParagraphLines = 48;
const _maxMergedParagraphChars = 4000;

/// 硬上限：只允许在自然段落边界切块，但一段连排到底也不能无限增长。
///
/// 软换行续行之间切块会产生一次真实的控件边界（表现为短行），
/// 所以优先在段首切；超过硬上限时才不顾段落边界强行切块。
const _hardMergedParagraphLines = 120;
const _hardMergedParagraphChars = 10000;

List<ContentBlock> _mergeConsecutiveParagraphs(List<ContentBlock> blocks) {
  final result = <ContentBlock>[];
  final pendingLines = <LineData>[];
  var pendingTrailingSpacing = false;
  var pendingTrailingGapLines = 0;
  var pendingChars = 0;
  ParagraphStyleSpec? pendingStyle;

  void flushPending() {
    if (pendingLines.isEmpty) {
      // 没有正文块可挂这份留白（章首就是空行的那一型）：丢掉。块与块之间才有段距，
      // 章首留白既没有前一块可记，也不该把第一行推下去。
      pendingTrailingGapLines = 0;
      return;
    }
    result.add(
      ParagraphBlock(
        lines: List<LineData>.of(pendingLines),
        hasTrailingSpacing: pendingTrailingSpacing,
        style: _withTrailingBlankGap(pendingStyle, pendingTrailingGapLines),
      ),
    );
    pendingLines.clear();
    pendingTrailingSpacing = false;
    pendingTrailingGapLines = 0;
    pendingChars = 0;
    pendingStyle = null;
  }

  for (final block in blocks) {
    if (block is! ParagraphBlock) {
      flushPending();
      result.add(block);
      continue;
    }
    // 任一被合并块带段距即保留，避免 <br><br> 产生的段距被吞。
    pendingTrailingSpacing = pendingTrailingSpacing || block.hasTrailingSpacing;
    var carriedCollapsed = 0;
    for (final line in block.lines) {
      if (_isBlankLine(line)) {
        // 空白行不产出，但其源字符必须结转给下一个有效行，
        // 否则块的字符总数小于源文本长度，charOffset 与页裁剪会落到不同空间。
        carriedCollapsed += line.sourceChars;
        continue;
      }
      final lineChars = line.sourceChars;
      final overSoftLimit =
          pendingLines.length >= _maxMergedParagraphLines ||
          pendingChars + lineChars > _maxMergedParagraphChars;
      final overHardLimit =
          pendingLines.length >= _hardMergedParagraphLines ||
          pendingChars + lineChars > _hardMergedParagraphChars;
      // 段距与对齐是块级的：两个段落各自表达不同时不能塞进同一块，否则后一个
      // 段落的前间距与前一个的对齐都会被首段的值抹平。
      final differentBlockLayout =
          !ParagraphStyleSpec.sameBlockLayout(pendingStyle, line.style);
      // 书真的用段距分段或要求段前换页时，段落必须各自成块。
      final spacingKeepsParagraphsApart =
          line.isNewParagraph &&
          ((pendingStyle?.paragraphSpacingScale ?? 0) > 0 ||
              (line.style?.pageBreakBefore ?? false));
      // 作者用空行分段：这一段之前的空白属于**前一段之后**的那一份留白，口径与
      // `margin-top` 的折算一致（额度只花一次）。块内的行距只是排版折行，表达不了
      // 它，所以在这里切块并把行数转记给前一块。
      final blankGapLines = line.style?.paragraphBlankGapLines ?? 0;
      final gapKeepsParagraphsApart =
          blankGapLines > 0 && pendingLines.isNotEmpty;
      if (gapKeepsParagraphsApart) {
        pendingTrailingGapLines = blankGapLines;
      }
      if (pendingLines.isNotEmpty &&
          (overHardLimit ||
              differentBlockLayout ||
              spacingKeepsParagraphsApart ||
              gapKeepsParagraphsApart ||
              (overSoftLimit && !line.softWrap))) {
        flushPending();
      }
      // 新块首行不再标记新段落，由渲染端按首行缩进处理；
      // 软换行续行带着 softWrap 进新块也不会被补出缩进。
      pendingLines.add(
        LineData(
          spans: line.spans,
          isNewParagraph: pendingLines.isNotEmpty,
          collapsedChars: line.collapsedChars + carriedCollapsed,
          trailingCollapsedChars: line.trailingCollapsedChars,
          softWrap: line.softWrap,
          style: line.style,
        ),
      );
      pendingStyle ??= line.style;
      carriedCollapsed = 0;
      pendingChars += lineChars;
    }
  }
  flushPending();
  return result;
}

// ── 块级元素集合 ──

const _blockElements = {
  'p',
  'div',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'blockquote',
  'ul',
  'ol',
  'table',
  'pre',
  'hr',
  'img',
  'figure',
  'figcaption',
  'section',
  'article',
  'main',
  'header',
  'footer',
  'nav',
  'aside',
};

/// 取标题内第一张内联图的 `alt`：纯图片标题没有文字，`alt` 是它唯一的可读语义。
String _headingImageAlt(dom.Element element) {
  for (final image in element.getElementsByTagName('img')) {
    final alt = image.attributes['alt']?.trim() ?? '';
    if (alt.isNotEmpty) {
      return alt;
    }
  }
  return '';
}

/// 把标题内的图片按文档顺序落成 [ImageBlock]。
///
/// 卷首艺术字标题整块只有一张图，连标题块一起丢弃等于把图也丢了。
void _collectHeadingImages(dom.Element element, List<ContentBlock> blocks) {
  for (final image in element.getElementsByTagName('img')) {
    final src = image.attributes['src'];
    if (src != null && src.isNotEmpty) {
      blocks.add(ImageBlock(src: src, alt: image.attributes['alt']));
    }
  }
}

bool _isBlockTag(String? tag) => _blockElements.contains(tag);

/// 非正文元素：它们的文本子节点是样式表、脚本源码或元数据，不是可读内容。
///
/// 正文 XHTML 里带内联 `<style>` 很常见（部分转换工具把每章的样式写进 body），
/// 不跳过会把 CSS 源码当正文渲染出来，还会白占字符偏移，把书签与标注推歪。
const _nonContentElements = {
  'style',
  'script',
  'head',
  'title',
  'noscript',
  'template',
};

bool _isNonContentTag(String? tag) => _nonContentElements.contains(tag);

/// 块级与内联递归的最大深度；畸形 EPUB 的超深嵌套折叠为纯文本，
/// 防止解析期栈溢出。
const _maxHtmlParseDepth = 64;

// ── 节点遍历 ──

/// 递归遍历 DOM 节点的子节点，将块级元素转为 [ContentBlock]。
///
/// 裸露的文本和内联元素被收集为临时段落，
/// 遇到块级元素时先刷新这些临时内容。
void _walkNode(
  dom.Node node,
  List<ContentBlock> blocks,
  _StyleContext style,
  _ParseContext ctx, [
  int depth = 0,
]) {
  if (depth > _maxHtmlParseDepth) {
    // 超深块级嵌套折叠为纯文本段落
    final text = _collectText(node).trim();
    if (text.isNotEmpty) {
      blocks.add(
        ParagraphBlock(
          lines: [
            LineData(
              spans: [ReaderInlineSpan(text: text, startOffset: ctx.offset)],
            ),
          ],
        ),
      );
      ctx.offset += text.length;
    }
    return;
  }
  final buffer = <ReaderInlineSpan>[];

  /// 容器自己（含祖先继承）表达过的排版意图，裸文本就落在这个块盒里。
  ///
  /// `<p>` 走 `_processParagraph` 取样式，这一条通路不取的话，全书正文都写成
  /// `<div>甲\n\n乙</div>` 的书（PG 与 Kindle 导出的裸文本形状）就把书的表达
  /// 整份丢掉，读者看到的内容与关掉开关一模一样。
  final containerStyle = node is dom.Element ? ctx.styles.styleFor(node) : null;

  /// 容器里的文本被段内 `<img>` 断开过：后半截是同一段的续行，不补首行缩进。
  var isSplitContinuation = false;

  void flushBufferAsParagraph() {
    if (buffer.isEmpty) return;
    final spans = List.of(buffer);
    buffer.clear();
    // 与 `<p>` 共用同一条折叠规则：容器直属的裸文本也带着源码里的硬换行
    // （PG 语料的许可页就是 `<div>` 里每约 35 字断行的一段），不折就把
    // HTML 的空格规范化当排版换行用，一行只剩十几个字符。
    final (lines, residue) = _foldIntoLines(
      spans,
      firstLineIsNewParagraph: true,
    );
    if (residue > 0) {
      // 整段只有空白：没有行可挂折叠量，退账并放弃这个块 —— 旧写法会产出一个
      // 零行的 ParagraphBlock，字符一格不收，却照样占一份段距。
      ctx.offset -= residue;
    }
    if (lines.isEmpty) return;
    var styled = <LineData>[
      for (final line in lines)
        line.withStyle(_withSpacingInferredIndent(containerStyle)),
    ];
    if (isSplitContinuation) {
      styled = _markLeadingLineContinuation(styled);
      isSplitContinuation = false;
    }
    blocks.add(ParagraphBlock(lines: styled, style: containerStyle));
  }

  /// 内联上下文里遇到 `<img>`：按文档顺序在此断开，图自己成一个零字符块。
  void splitAtImage(String src, String? alt) {
    flushBufferAsParagraph();
    blocks.add(ImageBlock(src: src, alt: alt));
    isSplitContinuation = true;
  }

  /// 容器里遇到 `<br>`：断开当前段，后半截是同一段的续行，不补首行缩进。
  /// 缓冲区为空时什么都不做，否则前导 `<br>` 会把下一段的缩进也吞掉。
  void splitAtBreak() {
    if (buffer.isEmpty) {
      return;
    }
    flushBufferAsParagraph();
    isSplitContinuation = true;
  }

  for (final child in node.nodes) {
    if (child is dom.Text) {
      _collectInlineSpans(
        child,
        buffer,
        style,
        ctx,
        depth: depth + 1,
        onImage: splitAtImage,
      );
    } else if (child is dom.Element) {
      final tag = child.localName;
      if (_isNonContentTag(tag) || _isHiddenElement(child, ctx)) {
        continue;
      }
      if (_isBlockTag(tag)) {
        flushBufferAsParagraph();
        _processBlock(child, blocks, style, ctx, depth + 1);
        // `<div>甲<img/>乙</div>`：乙仍是同一段的后半截。
        if (tag == 'img') isSplitContinuation = true;
      } else if (tag == 'br') {
        // 容器直属的裸 br 与 `<p>` 内的 br 同权：断行，不能吞掉。
        splitAtBreak();
      } else {
        // 内联包装元素（span/em 等）里嵌套的 `<img>` 由 `onImage` 就地断开，
        // 不再先整批提到段前（旧写法会让句子中间的插图跑到句子前面）。
        _collectInlineSpans(
          child,
          buffer,
          style,
          ctx,
          depth: depth + 1,
          onBr: splitAtBreak,
          onImage: splitAtImage,
        );
      }
    }
  }

  flushBufferAsParagraph();
}

/// 判断元素是否被原书 CSS (`display: none`) 或 HTML `hidden` 属性隐藏。
bool _isHiddenElement(dom.Element element, _ParseContext? ctx) {
  if (element.attributes.containsKey('hidden')) return true;
  if (ctx != null && (ctx.styles.styleFor(element)?.displayNone ?? false)) {
    return true;
  }
  final rawStyle = element.attributes['style'];
  if (rawStyle != null &&
      RegExp(
        r'(?:^|;)\s*display\s*:\s*none\b',
        caseSensitive: false,
      ).hasMatch(rawStyle)) {
    return true;
  }
  return false;
}

// ── 块级元素处理分发 ──

/// 处理单个块级元素，生成对应的 [ContentBlock]。
void _processBlock(
  dom.Element element,
  List<ContentBlock> blocks,
  _StyleContext style,
  _ParseContext ctx, [
  int depth = 0,
]) {
  final tag = element.localName ?? '';
  if (_isNonContentTag(tag) || _isHiddenElement(element, ctx)) {
    return;
  }
  ctx.noteAnchor(element);

  switch (tag) {
    case 'h1':
    case 'h2':
    case 'h3':
    case 'h4':
    case 'h5':
    case 'h6':
      final level = int.tryParse(tag.substring(1)) ?? 2;
      final text = _collectText(element).trim();
      // 只取对齐：白名单里的缩进与段距对标题没有落点（标题条目按固定档位画），
      // 居中却是中文书页码最常见的标题版式，不取就等于开关对标题无效。
      final align = ctx.styles.styleFor(element)?.textAlign;
      if (text.isEmpty) {
        // 卷首艺术字标题（`<h1 class="..."><img/></h1>`）与只做目录跳转的空锚点
        // （`<h1 id="ch1"></h1>`）都没有文字：整块丢掉会让标题层级与锚点一起消失，
        // 图也跟着落不进块列表。这里保留标题块（有 alt 就用 alt 顶位），
        // 并把内联图片按原顺序落块。
        final alt = _headingImageAlt(element);
        blocks.add(
          HeadingBlock(
            text: alt,
            level: level,
            startOffset: ctx.offset,
            align: align,
          ),
        );
        ctx.offset += alt.length;
        _collectHeadingImages(element, blocks);
        break;
      }
      blocks.add(
        HeadingBlock(
          text: text,
          level: level,
          startOffset: ctx.offset,
          align: align,
        ),
      );
      ctx.offset += text.length;

    case 'p':
      _processParagraph(element, blocks, style, ctx);

    case 'div':
      // <div> 可以包含块级子元素，递归遍历而非当段落处理
      _walkNode(element, blocks, style, ctx, depth + 1);

    case 'img':
      final src = element.attributes['src'];
      if (src != null && src.isNotEmpty) {
        blocks.add(ImageBlock(src: src, alt: element.attributes['alt']));
      }

    case 'figure':
      _processFigure(element, blocks);

    case 'figcaption':
      final captionText = _collectText(element).trim();
      if (captionText.isNotEmpty &&
          blocks.isNotEmpty &&
          blocks.last is ImageBlock) {
        final last = blocks.last as ImageBlock;
        blocks[blocks.length - 1] = ImageBlock(
          src: last.src,
          caption: captionText,
          alt: last.alt,
        );
      }

    case 'hr':
      // 分隔线在字符域里不占位（blockCharCount 为 0），游标也不能替它 advance：
      // 多出来的这 1 会让后面每个块的起点与分页前缀表逐块错开一格。
      blocks.add(DividerBlock());

    case 'blockquote':
      _processBlockquote(element, blocks, style, ctx);

    case 'ul':
    case 'ol':
      _processList(element, blocks, style, ctx);

    case 'table':
      _processTable(element, blocks, style, ctx);

    case 'pre':
      _processPre(element, blocks, ctx);

    default:
      // section, article, main 等 —— 递归子节点
      _walkNode(element, blocks, style, ctx, depth + 1);
  }
}

// ── 样式上下文 ──

/// 不可变的内联样式上下文，用于跟踪 DOM 遍历中的祖先样式。
class _StyleContext {
  const _StyleContext({
    this.isBold = false,
    this.isItalic = false,
    this.isHeading = false,
    this.href,
    this.isCode = false,
    this.isSuperscript = false,
    this.isSubscript = false,
    this.isMarked = false,
    this.isDeleted = false,
    this.isUnderlined = false,
    this.bookBold,
    this.bookItalic,
    this.bookFontSizeScale,
  });

  final bool isBold;
  final bool isItalic;
  final bool isHeading;
  final String? href;
  final bool isCode;
  final bool isSuperscript;
  final bool isSubscript;
  final bool isMarked;
  final bool isDeleted;
  final bool isUnderlined;
  final bool? bookBold;
  final bool? bookItalic;
  final double? bookFontSizeScale;

  _StyleContext copyWith({
    bool? isBold,
    bool? isItalic,
    bool? isHeading,
    String? href,
    bool clearHref = false,
    bool? isCode,
    bool? isSuperscript,
    bool? isSubscript,
    bool? isMarked,
    bool? isDeleted,
    bool? isUnderlined,
    bool? bookBold,
    bool? bookItalic,
    double? bookFontSizeScale,
  }) {
    return _StyleContext(
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      isHeading: isHeading ?? this.isHeading,
      href: clearHref ? null : (href ?? this.href),
      isCode: isCode ?? this.isCode,
      isSuperscript: isSuperscript ?? this.isSuperscript,
      isSubscript: isSubscript ?? this.isSubscript,
      isMarked: isMarked ?? this.isMarked,
      isDeleted: isDeleted ?? this.isDeleted,
      isUnderlined: isUnderlined ?? this.isUnderlined,
      bookBold: bookBold ?? this.bookBold,
      bookItalic: bookItalic ?? this.bookItalic,
      bookFontSizeScale: bookFontSizeScale ?? this.bookFontSizeScale,
    );
  }
}

// ── 段落处理 ──

/// 处理 `<p>` / `<div>` 元素，遍历子节点处理 `<br>` 分行。
void _processParagraph(
  dom.Element element,
  List<ContentBlock> blocks,
  _StyleContext style,
  _ParseContext ctx,
) {
  final lines = <LineData>[];
  final currentSpans = <ReaderInlineSpan>[];
  var prevWasBr = false;

  /// 这个 `<p>` 在书自己的样式表里表达过的排版意图；null 表示书没说。
  final bookStyle = ctx.styles.styleFor(element);

  /// 段内是否出现过相邻的两个 `<br>`，即作者真正留出的空行。
  ///
  /// 旧实现累计段内所有 `<br>`（被文本隔开也算），导致 `A<br>B<br>C`
  /// 这种诗节行拿到段前间距，而 `A<br><br>B` 的空行反而在合并阶段被丢弃。
  var sawAdjacentBreaks = false;

  /// 硬换行边界（`<br>`）造成的、要计入下一行折叠量的源字符数。
  var pendingCollapsed = 0;

  /// 段内被 `<img>` 断开过文本：紧随其后的片段是**同一段的续行**，
  /// 不补换行也不补首行缩进（浏览器里图前后本来就是同一行）。
  var isSplitContinuation = false;

  /// 把已累积的 spans 折成逻辑行追加到 lines。
  void pushSpansAsLines() {
    if (currentSpans.isEmpty) {
      return;
    }
    final spans = List<ReaderInlineSpan>.of(currentSpans);
    currentSpans.clear();
    final (folded, residue) = _foldIntoLines(
      spans,
      firstLineIsNewParagraph: lines.isEmpty,
      carriedCollapsed: pendingCollapsed,
    );
    lines.addAll(folded);
    // 一行都没折出来（整段空白）：这些源字符既不在可绘制文本里，也没有行首折叠量
    // 可挂，只能把游标退回去，让块字符记账与 `ctx.offset` 停在同一个域。
    if (residue > 0) ctx.offset -= residue;
    pendingCollapsed = 0;
  }

  /// 将当前累积的 spans 和 lines 刷新为一个 ParagraphBlock。
  void flushParagraph() {
    pushSpansAsLines();
    // 段尾的 `<br>` 后面没有行可挂行首折叠量：记在最后一行的行尾折叠量上，
    // 字符域收下落地的每一个源字符，行首定位又不跟着偏。
    if (pendingCollapsed > 0) {
      if (lines.isNotEmpty) {
        final tail = lines.removeLast();
        lines.add(
          LineData(
            spans: tail.spans,
            isNewParagraph: tail.isNewParagraph,
            collapsedChars: tail.collapsedChars,
            trailingCollapsedChars:
                tail.trailingCollapsedChars + pendingCollapsed,
            softWrap: tail.softWrap,
            style: tail.style,
          ),
        );
      } else {
        // `<p><br></p>` 一个行都没有：同样要退账，否则这一格只存在于游标里。
        ctx.offset -= pendingCollapsed;
      }
      pendingCollapsed = 0;
    }
    if (lines.isNotEmpty) {
      // 缩进按三级取值：样式表的 `text-indent`（含祖先继承）压过源文本的字面缩进，
      // 源文本的字面缩进再补上样式表没说的那一格，两者都没说而这本书用段距分段时，
      // 由 `_withSpacingInferredIndent` 顶格。书两种表达都只可能各写一半
      // （Kindle 书常把 text-indent 挂在 body、把诗节的缩进写在字里）。
      var styled = <LineData>[
        for (final line in lines)
          line.withStyle(
            _withSpacingInferredIndent(bookStyle?.overlay(line.style)),
          ),
      ];
      if (isSplitContinuation) {
        // 图切断的后半截：`softWrap` 正是"行前不补换行也不补缩进"这一条规则，
        // 测量与渲染都经由 `paragraphGap` 取同一个判据。
        // 图后只剩空白时折出来的行没有可见字符，那不是被图切断的后半截，
        // 标成续行就是把下一段的缩进白白抹掉。
        if (styled.first.spans.any((span) => span.text.trim().isNotEmpty)) {
          styled = _markLeadingLineContinuation(styled);
        }
      }
      blocks.add(
        ParagraphBlock(
          lines: styled,
          hasTrailingSpacing: sawAdjacentBreaks,
          style: bookStyle,
        ),
      );
      lines.clear();
      // 相邻 `<br>` 的两格源字符已经由各行的折叠量收过，这里不能再替空行信号 advance。
      sawAdjacentBreaks = false;
    }
    // 续行标志只在**同一个块级元素内**有效：段尾图后面没有正文时它会被留到下一个
    // `<p>`，把本来该缩进的自然段标成续行。
    isSplitContinuation = false;
    prevWasBr = false;
  }

  final paragraphStyle = style.copyWith(
    bookBold: bookStyle?.fontWeightBold,
    bookItalic: bookStyle?.fontStyleItalic,
    bookFontSizeScale: bookStyle?.fontSizeScale,
  );

  _walkInlineChildren(
    element,
    currentSpans,
    paragraphStyle,
    ctx,
    onBr: () {
      if (currentSpans.isNotEmpty) {
        pushSpansAsLines();
        prevWasBr = false;
      }
      if (prevWasBr) {
        // 相邻的第二个 <br>：只登记空行信号，空白行字符计入下一行折叠量。
        sawAdjacentBreaks = true;
        pendingCollapsed += 1;
        ctx.offset += 1;
        return;
      }
      prevWasBr = true;
      pendingCollapsed += 1;
      ctx.offset += 1;
    },
    onText: () {
      prevWasBr = false;
    },
    // 段内图按**文档顺序**断开：旧写法先把图全部提到段落之前再收文本，
    // 句子中间的插图就跑到段首去了（真书库实测 2403 处图前后都有字）。
    // 一个 DOM img 节点仍只被消费一次（方案 §34 防御）：图只在 `onImage` 里落块，
    // `_collectInlineSpans` 不再为它产 span，也不推进字符域（ImageBlock 是零字符块）。
    onImage: (src, alt) {
      flushParagraph();
      blocks.add(ImageBlock(src: src, alt: alt));
      isSplitContinuation = true;
    },
  );

  // 收尾：残余 spans 成为最后一行，并 flush 本段。
  flushParagraph();
}

/// 把这一截的第一行标成"同一段的续行"，其余行原样保留。
List<LineData> _markLeadingLineContinuation(List<LineData> lines) {
  final head = lines.first;
  return [
    LineData(
      spans: head.spans,
      isNewParagraph: head.isNewParagraph,
      collapsedChars: head.collapsedChars,
      trailingCollapsedChars: head.trailingCollapsedChars,
      softWrap: true,
      style: head.style,
    ),
    ...lines.skip(1),
  ];
}

// ── Blockquote 处理 ──

/// 处理 `<blockquote>` 元素，将子内容转为 [LineData] 列表。
///
/// 块级子元素（p, h1-h6）被转为行，
/// 内联元素和文本被收集为行。
void _processBlockquote(
  dom.Element element,
  List<ContentBlock> blocks,
  _StyleContext style,
  _ParseContext ctx,
) {
  final bqLines = <LineData>[];
  final currentSpans = <ReaderInlineSpan>[];

  /// 引用块自身在书的样式表里表达过的意图，作为块内没有单独表达时的回退。
  final quoteStyle = ctx.styles.styleFor(element);

  /// 硬换行留下的、要计入下一行折叠量的源字符数（口径同段落处理）。
  var pendingCollapsed = 0;

  /// 上一次出行是不是 `<br>`：段内硬换行之后的文本仍是同一段的续行，
  /// 不该拿首行缩进（段落侧用同一个标志，见 `_processParagraph.prevWasBr`）。
  var prevWasBr = false;

  /// 把已累积的 spans 折成一行；[lineStyle] 是这一行所属元素表达过的样式。
  ///
  /// [hardBreak] 表示这一行是被 `<br>` 断开的同段续行，不该拿首行缩进。容器里
  /// 的第 2 个及之后的 `<p>` 是新起一段，与段落侧同一口径下 `isNewParagraph`。
  ///
  /// 折叠必须走 `_foldIntoLines`（段落侧同一条路）：`<blockquote>\n  <p>` 之间那段
  /// 格式化空白以前会被当成一整行画出来，引用块首行凭空多一行缩进空白，真正的
  /// 第一段反而退到第二行、连带丢掉自己的首行缩进。
  void pushLine([ParagraphStyleSpec? lineStyle, bool hardBreak = false]) {
    if (currentSpans.isEmpty) return;
    final spans = List<ReaderInlineSpan>.of(currentSpans);
    currentSpans.clear();
    final (folded, residue) = _foldIntoLines(
      spans,
      firstLineIsNewParagraph: !hardBreak && !prevWasBr && bqLines.isNotEmpty,
      carriedCollapsed: pendingCollapsed,
    );
    if (residue > 0) ctx.offset -= residue;
    pendingCollapsed = 0;
    prevWasBr = hardBreak;
    for (final line in folded) {
      bqLines.add(line.withStyle(lineStyle ?? quoteStyle));
    }
  }

  /// 引用里的块级子树：容器元素自己不成一行，进去按其中的段落分行；
  /// 每一段取**它自己**命中的样式，不再一律回落到引用块的那份。
  ///
  /// 书信（`blockquote.z3998-letter > header > p`）的抬头与正文原先被压成一行，
  /// 且 header 上的右对齐与 `p.first-child` 的"不缩进"都丢了。
  void walkContainer(
    dom.Element container,
    ParagraphStyleSpec? owner,
    int depth,
  ) {
    for (final child in container.nodes) {
      if (child is dom.Text) {
        _collectInlineSpans(child, currentSpans, style, ctx);
        continue;
      }
      if (child is! dom.Element) continue;
      final tag = child.localName ?? '';
      if (_isNonContentTag(tag)) continue;
      if (tag == 'br') {
        pushLine(owner, true);
        pendingCollapsed += 1;
        ctx.offset += 1;
        continue;
      }
      final childStyle = ctx.styles.styleFor(child);
      if (_quoteContainerTags.contains(tag) && depth < _maxHtmlParseDepth) {
        final inner = childStyle ?? owner;
        pushLine(owner);
        walkContainer(child, inner, depth + 1);
        pushLine(inner);
        continue;
      }
      if (_isBlockTag(tag) || _isHeadingTag(tag)) {
        final own = childStyle ?? owner;
        pushLine(owner);
        if (tag == 'p' || _isHeadingTag(tag)) {
          // heading 在引用块内降级为加粗，但仍独占一行。
          _walkInlineChildren(
            child,
            currentSpans,
            _isHeadingTag(tag) ? style.copyWith(isBold: true) : style,
            ctx,
            onBr: () {
              pushLine(own, true);
              pendingCollapsed += 1;
              ctx.offset += 1;
            },
          );
        } else {
          // 列表、表格、pre：引用里少见，按原样摊平进当前行。
          _collectInlineSpans(child, currentSpans, style, ctx);
        }
        pushLine(own);
        continue;
      }
      // 内联元素：里面的 `<br>` 与容器直属的裸 `<br>` 同权，必须断行。
      _collectInlineSpans(
        child,
        currentSpans,
        style,
        ctx,
        onBr: () {
          pushLine(owner, true);
          pendingCollapsed += 1;
          ctx.offset += 1;
        },
      );
    }
  }

  walkContainer(element, quoteStyle, 0);

  // 最后的残余
  pushLine(quoteStyle);

  // 引用块以 `<br>` 收尾时没有下一行承接折叠量：记在最后一行的行尾折叠量上，口径同段落侧。
  if (pendingCollapsed > 0) {
    if (bqLines.isNotEmpty) {
      final tail = bqLines.removeLast();
      bqLines.add(
        LineData(
          spans: tail.spans,
          isNewParagraph: tail.isNewParagraph,
          collapsedChars: tail.collapsedChars,
          trailingCollapsedChars:
              tail.trailingCollapsedChars + pendingCollapsed,
          softWrap: tail.softWrap,
          style: tail.style,
        ),
      );
    } else {
      // 整块引用一行都没有（`<blockquote><br></blockquote>`）：这一格只存在于游标里，
      // 必须退回去，否则后面的块起点与章内锚点整体偏移。
      ctx.offset -= pendingCollapsed;
    }
    pendingCollapsed = 0;
  }

  // 按"对齐相同的连续行"切成若干引用块：一个 `Text.rich` 只能带一个 textAlign，
  // 抬头右对齐与正文默认对齐挤在同一块里必须丢一半。缩进与段距仍取引用块自己的
  // 表达，对齐来自这一组行。
  final runs = <List<LineData>>[];
  for (final line in bqLines) {
    final tail = runs.isEmpty ? null : runs.last;
    if (tail != null && tail.last.style?.textAlign == line.style?.textAlign) {
      tail.add(line);
    } else {
      runs.add(<LineData>[line]);
    }
  }
  for (var i = 0; i < runs.length; i++) {
    final isLastRun = i == runs.length - 1;
    final run = runs[i];
    blocks.add(
      BlockquoteBlock(
        lines: run,
        // 块起点 = 这一组行第一行的源起点（可绘制偏移减掉行首折叠量），不是收集完之后的
        // 游标：分页前缀表与页内裁剪都按"块起点 = 前面块字符数之和"取数。
        startOffset:
            run.first.spans.isEmpty
                ? ctx.offset
                : run.first.spans.first.startOffset - run.first.collapsedChars,
        // 盒子的上下留白属于整个引用：首段带上、尾段带下，中间段两头都不带，
        // 相邻两段才是相接的，不会每段各凭空多出 48px。
        hasTopPadding: i == 0,
        hasBottomPadding: isLastRun,
        // 块级只挂真会被消费的两项：对齐来自这一组行，下边距是引用块整段之后的
        // 一次留白，切块也只让它落在最后一块上。缩进按行生效，已经挂在各行 style。
        style: ParagraphStyleSpec(
          paragraphSpacingScale:
              isLastRun ? quoteStyle?.paragraphSpacingScale : null,
          textAlign: runs[i].first.style?.textAlign,
        ),
      ),
    );
  }
}

/// 引用里可以继续装块级子元素的容器：它们本身不是一行。
const _quoteContainerTags = {
  'div',
  'section',
  'article',
  'main',
  'header',
  'footer',
  'aside',
  'nav',
  'blockquote',
};

bool _isHeadingTag(String tag) =>
    tag.length == 2 && tag[0] == 'h' && int.tryParse(tag[1]) != null;

// ── List 处理 ──

/// 处理 `<ul>` / `<ol>` 列表元素。
void _processList(
  dom.Element element,
  List<ContentBlock> blocks,
  _StyleContext style,
  _ParseContext ctx,
) {
  // 块起点要在收集子项之前取：子项会推进游标，事后取到的是块尾。
  final listStart = ctx.offset;
  final isOrdered = element.localName == 'ol';
  final items = <ListItemData>[];

  for (final child in element.nodes) {
    if (child is dom.Element && child.localName == 'li') {
      _processListItem(child, items, style, ctx);
    }
  }

  if (items.isNotEmpty) {
    blocks.add(
      ListBlock(
        items: List.of(items),
        isOrdered: isOrdered,
        startOffset: listStart,
      ),
    );
  }
}

/// 处理 `<li>` 列表项，支持嵌套列表。
///
/// 嵌套列表的子项会追加到当前 items 列表中，
/// 保持与正则解析器一致的扁平化行为。
void _processListItem(
  dom.Element element,
  List<ListItemData> items,
  _StyleContext style,
  _ParseContext ctx,
) {
  final spans = <ReaderInlineSpan>[];

  for (final child in element.nodes) {
    if (child is dom.Element) {
      final tag = child.localName;
      if (tag == 'ul' || tag == 'ol') {
        // 嵌套列表：先保存当前项，再递归处理子列表
        if (spans.isNotEmpty) {
          items.add(ListItemData(spans: List.of(spans)));
          spans.clear();
        }
        // 用临时 blocks 收集嵌套列表的 ListBlock
        final nestedBlocks = <ContentBlock>[];
        _processList(child, nestedBlocks, style, ctx);
        // 将嵌套列表块中的子项追加到当前 items
        for (final block in nestedBlocks) {
          if (block is ListBlock) {
            items.addAll(block.items);
          }
        }
      } else {
        _collectInlineSpans(child, spans, style, ctx);
      }
    } else if (child is dom.Text) {
      _collectInlineSpans(child, spans, style, ctx);
    }
  }

  // 空列表项也保留（序号正确性）
  items.add(ListItemData(spans: List.of(spans)));
}

// ── Table 处理 ──

/// 处理 `<table>` 元素。
void _processTable(
  dom.Element element,
  List<ContentBlock> blocks,
  _StyleContext style,
  _ParseContext ctx,
) {
  // 块起点在收单元格之前取：单元格文本会推进游标。
  final tableStart = ctx.offset;
  final rows = <TableRowData>[];
  _collectTableRows(element, rows, ctx);

  if (rows.isNotEmpty) {
    blocks.add(TableBlock(rows: List.of(rows), startOffset: tableStart));
  }
}

/// 递归收集表格行（处理 thead/tbody/tfoot）。
void _collectTableRows(
  dom.Element element,
  List<TableRowData> rows,
  _ParseContext ctx,
) {
  for (final child in element.nodes) {
    if (child is! dom.Element) continue;
    final tag = child.localName;
    if (tag == 'tr') {
      _processTableRow(child, rows, ctx);
    } else if (tag == 'thead' || tag == 'tbody' || tag == 'tfoot') {
      _collectTableRows(child, rows, ctx);
    }
  }
}

/// 处理 `<tr>` 表格行。
void _processTableRow(
  dom.Element element,
  List<TableRowData> rows,
  _ParseContext ctx,
) {
  final cells = <List<ReaderInlineSpan>>[];
  var isHeader = false;

  for (final child in element.nodes) {
    if (child is! dom.Element) continue;
    final tag = child.localName;
    if (tag == 'th' || tag == 'td') {
      if (tag == 'th') isHeader = true;
      final spans = <ReaderInlineSpan>[];
      _collectInlineSpans(child, spans, _StyleContext(), ctx);
      cells.add(List.of(spans));
    }
  }

  if (cells.isNotEmpty) {
    rows.add(TableRowData(cells: List.of(cells), isHeader: isHeader));
  }
}

// ── Pre 处理 ──

/// 处理 `<pre>` 预格式化文本。
void _processPre(
  dom.Element element,
  List<ContentBlock> blocks,
  _ParseContext ctx,
) {
  final text = _collectText(element);
  if (text.isNotEmpty) {
    final span = ReaderInlineSpan(
      text: text,
      isCode: true,
      startOffset: ctx.offset,
    );
    // 书在 `pre` 上写过的行距属于代码块自己的版式：不带这一份，跟随档里
    // 代码块与正文一律按读者的行距折行，书的代码留白层次整本丢失。
    // 挂在行上而不是块上：块级样式由合并阶段从首行取，写在块上会被抹平。
    final bookStyle = ctx.styles.styleFor(element);
    blocks.add(
      ParagraphBlock(
        lines: [
          LineData(
            spans: [span],
            // 代码块顶格左对齐，避免被正文两端对齐拉伸代码空格，并阻止与相邻普通段落合并。
            style: ParagraphStyleSpec(
              firstLineIndentChars: 0,
              textAlign: TextAlign.left,
              lineHeightScale: bookStyle?.lineHeightScale,
            ),
          ),
        ],
      ),
    );
    ctx.offset += text.length;
  }
}

// ── Figure 处理 ──

/// 处理 `<figure>` 元素，提取图片和 figcaption。
void _processFigure(dom.Element element, List<ContentBlock> blocks) {
  // 图与图注都要按后代找：`<figure><div><img></div><figcaption>` 与
  // `<figure><a><img></a></figure>` 是 EPUB 制作工具的常见产物，只看直接子级
  // 会把整张图连同图注一起丢掉。按文档顺序走一遍，图注仍然贴到它前面那张图上。
  void visit(dom.Node node) {
    if (node is! dom.Element) {
      return;
    }
    if (node.localName == 'img') {
      final src = node.attributes['src'];
      if (src != null && src.isNotEmpty) {
        blocks.add(ImageBlock(src: src, alt: node.attributes['alt']));
      }
    } else if (node.localName == 'figcaption') {
      final captionText = _collectText(node).trim();
      if (captionText.isNotEmpty &&
          blocks.isNotEmpty &&
          blocks.last is ImageBlock) {
        final last = blocks.last as ImageBlock;
        blocks[blocks.length - 1] = ImageBlock(
          src: last.src,
          caption: captionText,
          alt: last.alt,
        );
      }
      return;
    }
    for (final child in node.nodes) {
      visit(child);
    }
  }

  visit(element);
}

// ── 段内换行折叠 ──

/// 含换行的空白串：段内硬换行（如 Project Gutenberg 老书每约 35 字断行）。
final _wrapRunPattern = RegExp(r'[ \t　 ]*\n[ \t\n　 ]*');

/// 行首空白，缩进统一由渲染端注入，源字符数转入 `collapsedChars`。
final _lineLeadingPattern = RegExp(r'^[ \t　 ]+');

/// 空白串里的**空行**（两个换行之间只剩空白）：这是段落边界，不是段内换行。
///
/// 容器里的裸文本常用空行分段（`<div>甲段\n\n乙段</div>`，TXT 转 XHTML 也是这个形状）。
/// 只把它当软换行的话，续行既不补换行也不补缩进，两段被连排成一段：
/// 开关关掉时读者就再也分不出段落，看起来"这个开关什么也没改"。
final _blankLineRunPattern = RegExp(r'\n[ \t　]*\n');

/// 源文本行首空白里表达了几个全角缩进单位。
///
/// 一个全角空格算一个字，两个半角空格算一个字（中文稿用四个半角空格顶两个字的
/// 习惯）。只有含全角空格、或半空格成串到 4 个才算版式缩进：1-3 个半角空格是源码
/// 缩进（为了让 XHTML 可读打的空格），把它当缩进会让整章版面跟着源码抖动。
int _literalIndentChars(String whitespace) {
  var full = 0;
  var half = 0;
  for (final unit in whitespace.codeUnits) {
    if (unit == 0x3000) {
      full++;
    } else if (unit == 0x20 || unit == 0x09) {
      half++;
    }
  }
  if (full == 0 && half < 4) return 0;
  return (full + half ~/ 2).clamp(0, BookStyleSheet.maxIndentChars);
}

/// 段首行从源文本读出的排版表达：字面缩进与空行留白，折算进同一个样式槽。
///
/// 只在**段首行**登记：软换行续行的行首空白是源码折行，既不是缩进也不是留白。
/// 登记后缩进那一格与样式表的 `text-indent` 走同一字段，留白那一格由合并阶段
/// 转记到前一段的尾部；两者都只在「跟随原书」打开时被采纳，关闭档一寸不动。
ParagraphStyleSpec? _sourceParagraphStyle({
  required int indentChars,
  required int blankGapLines,
}) {
  if (indentChars <= 0 && blankGapLines <= 0) return null;
  return ParagraphStyleSpec(
    firstLineIndentChars: indentChars > 0 ? indentChars : null,
    paragraphBlankGapLines: blankGapLines > 0 ? blankGapLines : null,
  );
}

/// 空白串里最后一个换行之后的那一截，也就是续行真正的行首空白。
///
/// 只能取最后一行之后的部分：空白串里可能夹着整行的空白行（`<p>\n    \n甲`），
/// 把那些空格也算进缩进会让一个根本没缩进的文件报出「书要求四个字的缩进」。
String _trailingWhitespace(String gap) {
  final lastBreak = gap.lastIndexOf('\n');
  return lastBreak < 0 ? gap : gap.substring(lastBreak + 1);
}

bool _isAsciiWordUnit(int unit) =>
    (unit >= 0x30 && unit <= 0x39) ||
    (unit >= 0x41 && unit <= 0x5A) ||
    (unit >= 0x61 && unit <= 0x7A);

/// 用新的可绘制文本复制 span，样式不变，起始偏移**重定位到这一片自己的源位置**。
///
/// 一个源文本节点会被折成若干片（行首空白、软换行边界前后的片段），照抄原 span
/// 的 startOffset 会让第二片以后的偏移全部指回段首：标注与高亮按 span.startOffset
/// 命中字符，存下来的区间就会涂到同段的其他行上。
ReaderInlineSpan _respan(
  ReaderInlineSpan source,
  String text,
  int sourceStart,
) => ReaderInlineSpan(
  text: text,
  isBold: source.isBold,
  isItalic: source.isItalic,
  isHeading: source.isHeading,
  href: source.href,
  isCode: source.isCode,
  startOffset: sourceStart,
  isSuperscript: source.isSuperscript,
  isSubscript: source.isSubscript,
  isMarked: source.isMarked,
  isDeleted: source.isDeleted,
  isUnderlined: source.isUnderlined,
  bookBold: source.bookBold,
  bookItalic: source.bookItalic,
  bookFontSizeScale: source.bookFontSizeScale,
);

/// 把一段内联 spans 折成逻辑行。
///
/// 折叠规则：
/// - 行首空白剥除，长度记入本行 `collapsedChars`；段首行剥掉的那一截若构成版式
///   缩进（全角空格，或成串的半角空格），同时折算进本行的
///   `style.firstLineIndentChars`，与样式表里 `text-indent` 同一个字段；
/// - 含换行的空白串视为软换行边界：结束当前行，续行标记 `softWrap`，
///   空白串长度记入续行 `collapsedChars`；两侧都是 ASCII 词字符时保留一个空格
///   作为可绘制文本（对应空白串中的一个源字符），避免英文被粘连；
/// - 全空白行不产出，其字符数并入后续行的折叠量。
///
/// 折叠量一律只落在行首，所以同一行内 `源索引 = 可绘制索引 + collapsedChars`
/// 恒成立，块级字符记账与页内裁剪可以共用这一不变式。
///
/// 返回的 `residue` 是**没有任何行可以承接**的源字符数（整段只有空白时才会出现）：
/// 调用方必须把它从 `ctx.offset` 退回去，否则解析游标比块字符记账多走，
/// 之后记下的章内锚点与块起点就落在另一个域里，高亮与跳转整体偏移。
(List<LineData> lines, int residue) _foldIntoLines(
  List<ReaderInlineSpan> spans, {
  required bool firstLineIsNewParagraph,
  int carriedCollapsed = 0,
}) {
  final out = <LineData>[];
  var buffer = <ReaderInlineSpan>[];
  var painted = 0;
  var collapsed = carriedCollapsed;
  var isNewParagraph = firstLineIsNewParagraph;
  var isSoftWrap = false;
  var literalIndent = 0;
  var blankGapLines = 0;
  var lastPaintedUnit = 0;

  void closeLine() {
    if (painted == 0) {
      buffer = <ReaderInlineSpan>[];
      return;
    }
    out.add(
      LineData(
        spans: List<ReaderInlineSpan>.unmodifiable(buffer),
        isNewParagraph: isNewParagraph,
        collapsedChars: collapsed,
        softWrap: isSoftWrap,
        style: _sourceParagraphStyle(
          indentChars: isNewParagraph ? literalIndent : 0,
          blankGapLines: isNewParagraph ? blankGapLines : 0,
        ),
      ),
    );
    buffer = <ReaderInlineSpan>[];
    painted = 0;
    collapsed = 0;
    isNewParagraph = false;
    isSoftWrap = true;
    literalIndent = 0;
    blankGapLines = 0;
  }

  void append(String text, ReaderInlineSpan source, int sourceStart) {
    if (text.isEmpty) {
      return;
    }
    buffer.add(_respan(source, text, sourceStart));
    painted += text.length;
    lastPaintedUnit = text.codeUnitAt(text.length - 1);
  }

  for (final span in spans) {
    final text = span.text;
    var cursor = 0;
    for (final match in _wrapRunPattern.allMatches(text)) {
      var pieceStart = cursor;
      var piece = text.substring(cursor, match.start);
      if (painted == 0) {
        final leading = _lineLeadingPattern.firstMatch(piece);
        if (leading != null) {
          literalIndent = _literalIndentChars(piece.substring(0, leading.end));
          collapsed += leading.end;
          piece = piece.substring(leading.end);
          pieceStart += leading.end;
        }
      }
      append(piece, span, span.startOffset + pieceStart);

      final gap = match[0]!;
      final nextUnit = match.end < text.length ? text.codeUnitAt(match.end) : 0;
      final joinSpace =
          _isAsciiWordUnit(lastPaintedUnit) && _isAsciiWordUnit(nextUnit)
              ? ' '
              : '';
      closeLine();
      // 空白行为空时 `closeLine` 不产出行也不清零折叠量：这里必须累加，
      // 直接赋值会把 `<br>` 结转来的折叠量连同这一段空白一起丢掉。
      collapsed += gap.length - joinSpace.length;
      // 空白串里最后一个换行之后的行首空白，就是续行的缩进（TXT 转 XHTML、
      // 以及 `<div>` 裸文本空行分段都走这一条，行首空白不会单独成支）。
      final gapIndent = _literalIndentChars(_trailingWhitespace(gap));
      if (gapIndent > 0) literalIndent = gapIndent;
      // 一段前的空白行是作者留的白：两个换行=一行白，三个=两行……行数按原样记下，
      // 折算成像素留给设置层做（那里才知道读者的行高，解析层只存相对量）。
      final gapBreaks = '\n'.allMatches(gap).length;
      if (gapBreaks >= 2) blankGapLines = gapBreaks - 1;
      if (_blankLineRunPattern.hasMatch(gap)) {
        // 空行分段：续行是新段落的首行，要补换行与缩进，不能按软换行连排。
        isSoftWrap = false;
        isNewParagraph = true;
      }
      if (joinSpace.isNotEmpty) {
        // 补回的空格对应空白串里的最后一个源字符，其余都记在本行折叠量里。
        append(joinSpace, span, span.startOffset + match.end - 1);
      }
      cursor = match.end;
      if (cursor >= text.length) {
        break;
      }
      // 续行行首不再含空白：它已被上面的空白串整体吞掉。
    }
    if (cursor < text.length) {
      var restStart = cursor;
      var rest = text.substring(cursor);
      if (painted == 0) {
        final leading = _lineLeadingPattern.firstMatch(rest);
        if (leading != null) {
          literalIndent = _literalIndentChars(rest.substring(0, leading.end));
          collapsed += leading.end;
          rest = rest.substring(leading.end);
          restStart += leading.end;
        }
      }
      append(rest, span, span.startOffset + restStart);
    }
  }

  if (painted == 0) {
    // 段尾只剩空白：这些字符不进可绘制文本，也没有下一行承接行首折叠量。
    // 记在最后一行的 trailingCollapsedChars 上——字符域要收下落地的每一个源字符，
    // 但它们在这一行可绘制文本之后，混进行首折叠量会让裁剪侧的定位整体前移。
    if (collapsed > 0 && out.isNotEmpty) {
      final tail = out.removeLast();
      out.add(
        LineData(
          spans: tail.spans,
          isNewParagraph: tail.isNewParagraph,
          collapsedChars: tail.collapsedChars,
          trailingCollapsedChars: tail.trailingCollapsedChars + collapsed,
          softWrap: tail.softWrap,
          style: tail.style,
        ),
      );
    }
    // 连一行都没有：折叠量无处可挂，交回调用方退账。
    return (out, collapsed);
  }
  closeLine();
  return (out, 0);
}

// ── 内联内容提取 ──

/// 遍历元素的子节点，提取内联 spans 并处理 `<br>` 分行。
///
/// [onBr] 回调在遇到 `<br>` 时调用，由调用者决定如何处理换行。
/// [onImage] 在遇到 `<img>` 时按文档顺序调用，由调用者决定图文怎么落块。
void _walkInlineChildren(
  dom.Element element,
  List<ReaderInlineSpan> currentSpans,
  _StyleContext style,
  _ParseContext ctx, {
  void Function()? onBr,
  void Function()? onText,
  void Function(String src, String? alt)? onImage,
}) {
  for (final child in element.nodes) {
    if (child is dom.Text) {
      onText?.call();
      _collectInlineSpans(
        child,
        currentSpans,
        style,
        ctx,
        onBr: onBr,
        onImage: onImage,
      );
    } else if (child is dom.Element) {
      final tag = child.localName;
      if (tag == 'br') {
        onBr?.call();
      } else if (_isBlockTag(tag)) {
        onText?.call();
        _collectInlineSpans(
          child,
          currentSpans,
          style,
          ctx,
          onBr: onBr,
          onImage: onImage,
        );
      } else {
        onText?.call();
        _collectInlineSpans(
          child,
          currentSpans,
          style,
          ctx,
          onBr: onBr,
          onImage: onImage,
        );
      }
    }
  }
}

/// 递归提取节点的内联文本 spans。
///
/// 根据祖先元素跟踪样式（粗体、斜体、链接等），
/// 为每个文本片段创建 [ReaderInlineSpan]。
///
/// 空白文本节点在两个内联元素之间时保留为一个空格，
/// 避免单词合并（如 `<span>A</span> <span>B</span>` → "A B"）。
///
/// [onImage] 按文档顺序拿到段内 `<img>` 的 src：图在句子中间时，调用方要在那里
/// 断开当前片段（真书库实测 2403 处"图前后都有字"）。不给回调时图不产 span，
/// 与引用块、列表、单元格里一贯的"内联图不落在文本流"相同。
///
/// [onBr] 在遇到 `<br>` 时要求上层断开当前行：`<p><i>第一句<br/>第二句</i></p>` 这类
/// 行内元素内嵌的换行必须与直接子节点的 `<br>` 同权，否则诗句、信件与台词被拼成一行，
/// 折叠字符数也少算一个。
void _collectInlineSpans(
  dom.Node node,
  List<ReaderInlineSpan> spans,
  _StyleContext style,
  _ParseContext ctx, {
  int depth = 0,
  void Function()? onBr,
  void Function(String src, String? alt)? onImage,
}) {
  if (node is dom.Text) {
    final text = _sanitizeText(node.text);
    if (text.trim().isNotEmpty) {
      spans.add(
        ReaderInlineSpan(
          text: text,
          isBold: style.isBold,
          isItalic: style.isItalic,
          isHeading: style.isHeading,
          href: style.href,
          isCode: style.isCode,
          startOffset: ctx.offset,
          isSuperscript: style.isSuperscript,
          isSubscript: style.isSubscript,
          isMarked: style.isMarked,
          isDeleted: style.isDeleted,
          isUnderlined: style.isUnderlined,
          bookBold: style.bookBold,
          bookItalic: style.bookItalic,
          bookFontSizeScale: style.bookFontSizeScale,
        ),
      );
      ctx.offset += text.length;
    } else if (text.contains(' ') ||
        text.contains('\n') ||
        text.contains('\t')) {
      // 空白文本节点：折叠为单个空格，保留单词间距
      spans.add(
        ReaderInlineSpan(
          text: ' ',
          isBold: style.isBold,
          isItalic: style.isItalic,
          isHeading: style.isHeading,
          href: style.href,
          isCode: style.isCode,
          startOffset: ctx.offset,
          bookBold: style.bookBold,
          bookItalic: style.bookItalic,
          bookFontSizeScale: style.bookFontSizeScale,
        ),
      );
      ctx.offset += 1;
    }
    return;
  }

  if (node is! dom.Element) return;
  final tag = node.localName ?? '';
  if (_isNonContentTag(tag) || _isHiddenElement(node, ctx)) return;
  final elemStyle = ctx.styles.styleFor(node);
  final nextStyle =
      elemStyle == null
          ? style
          : style.copyWith(
            bookBold: elemStyle.fontWeightBold,
            bookItalic: elemStyle.fontStyleItalic,
            bookFontSizeScale: elemStyle.fontSizeScale,
          );
  ctx.noteAnchor(node);
  if (depth > _maxHtmlParseDepth) {
    // 超深内联嵌套折叠为纯文本 span
    final text = _sanitizeText(_collectText(node));
    if (text.trim().isNotEmpty) {
      spans.add(
        ReaderInlineSpan(
          text: text,
          isBold: nextStyle.isBold,
          isItalic: nextStyle.isItalic,
          href: nextStyle.href,
          startOffset: ctx.offset,
          bookBold: nextStyle.bookBold,
          bookItalic: nextStyle.bookItalic,
          bookFontSizeScale: nextStyle.bookFontSizeScale,
        ),
      );
      ctx.offset += text.length;
    }
    return;
  }

  switch (tag) {
    case 'br':
      // 行内元素里的 <br> 由上层按换行处理；没有回调时保持旧行为（不产文本）。
      onBr?.call();
      break;

    case 'img':
      // 图不产文本、也不推进字符域（ImageBlock 本就是零字符块）；只在调用方愿意
      // 按原位断开时把 src 与 alt 交出去。
      final src = node.attributes['src'];
      if (src != null && src.isNotEmpty) {
        onImage?.call(src, node.attributes['alt']);
      }
      break;

    case 'b':
    case 'strong':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isBold: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'i':
    case 'em':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isItalic: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'a':
      final href = node.attributes['href'];
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(href: href),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'code':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isCode: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'sup':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isSuperscript: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'sub':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isSubscript: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'mark':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isMarked: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'del':
    case 's':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isDeleted: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    case 'rp':
      // `<ruby>` 内的回退括号不单独渲染，避免与 `<rt>` 括号重复。
      break;

    case 'rt':
      // `<ruby>` 旁注音以紧凑小号括号注音呈现，避免与基准汉字直接粘连。
      final rtText = _sanitizeText(_collectText(node)).trim();
      if (rtText.isNotEmpty) {
        final formatted = '($rtText)';
        spans.add(
          ReaderInlineSpan(
            text: formatted,
            isBold: nextStyle.isBold,
            isItalic: nextStyle.isItalic,
            href: nextStyle.href,
            startOffset: ctx.offset,
            bookBold: nextStyle.bookBold,
            bookItalic: nextStyle.bookItalic,
            bookFontSizeScale: 0.72,
          ),
        );
        ctx.offset += formatted.length;
      }
      break;

    case 'u':
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle.copyWith(isUnderlined: true),
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }

    default:
      // span, abbr, cite, q, small 等 —— 递归处理子节点
      for (final child in node.nodes) {
        _collectInlineSpans(
          child,
          spans,
          nextStyle,
          ctx,
          depth: depth + 1,
          onBr: onBr,
          onImage: onImage,
        );
      }
  }
}

// ── 文本收集 ──

/// 递归收集节点及其后代中的所有文本。
///
/// 非正文子树（内联 `<style>`、`<script>`）整段跳过：这里汇了标题、题注、单元格、
/// `pre` 与超深折叠的取文本路径，漏一处就把 CSS 源码当正文渲染。
String _collectText(dom.Node node) {
  final buffer = StringBuffer();
  _collectTextRecursive(node, buffer);
  return buffer.toString();
}

void _collectTextRecursive(dom.Node node, StringBuffer buffer) {
  if (node is dom.Text) {
    buffer.write(_sanitizeText(node.text));
  } else if (node is dom.Element) {
    if (_isNonContentTag(node.localName) ||
        node.localName == 'rp' ||
        _isHiddenElement(node, null)) {
      return;
    }
    if (node.localName == 'br') {
      buffer.write('\n');
    }
    for (final child in node.nodes) {
      _collectTextRecursive(child, buffer);
    }
  }
}
