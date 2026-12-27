import 'dart:ui' show TextAlign;

import 'package:html/dom.dart' as dom;

/// 一本书的样式表在阅读器里能够表达出来的排版意图。
///
/// 只保留白名单属性，且一律折算成**相对量**（字数、倍率），不落像素：字号由用户
/// 决定，书的像素值只有换算成倍率才能在用户的字号下保持比例。字段为 null 表示
/// 这本书对这个属性没有表达，交给阅读器默认档。
class ParagraphStyleSpec {
  const ParagraphStyleSpec({
    this.firstLineIndentChars,
    this.paragraphSpacingScale,
    this.topMarginScale,
    this.paragraphBlankGapLines,
    this.lineHeightScale,
    this.textAlign,
    this.horizontalIndentStartEm,
    this.horizontalIndentEndEm,
    this.fontWeightBold,
    this.fontStyleItalic,
    this.fontSizeScale,
    this.displayNone = false,
    this.pageBreakBefore = false,
  });

  /// 首行缩进的全角空格个数。缩进由注入的定宽盒子实现，因此用字数而非 em：
  /// CJK 下 `2em` 不保证正好两个字，字数天然对齐整字。
  final int? firstLineIndentChars;

  /// 段落尾间距相对正文字号的倍率，来自 `margin-bottom`。
  final double? paragraphSpacingScale;

  /// 段前留白相对正文字号的倍率，来自 `margin-top`。
  ///
  /// 解析期折进前一段的尾间距后即失效，避免段间留白重复叠加。
  final double? topMarginScale;

  /// 源文本在这一段前留下的空白行数（TXT 与裸文本用空行分段时的那一型）。
  final int? paragraphBlankGapLines;

  /// 本书在这一段表达过的行高相对本书正文根行高的倍率，来自 `line-height`。
  ///
  /// 存相对倍率而非绝对值：普通正文行高归一化在 ~1.0，只有诗歌/脚注等
  /// 确实与正文有层次差异处才会放大或收紧，不会把用户行距乘爆。
  final double? lineHeightScale;

  /// 书表达的对齐方式。
  final TextAlign? textAlign;

  /// 段落左侧缩进（`margin-left` + `padding-left` 相对字号倍率，诗歌/书信/引文）。
  final double? horizontalIndentStartEm;

  /// 段落右侧缩进（`margin-right` + `padding-right` 相对字号倍率）。
  final double? horizontalIndentEndEm;

  /// 原书 CSS 声明的加粗状态（`font-weight: bold/600..900` vs `normal`）。
  final bool? fontWeightBold;

  /// 原书 CSS 声明的斜体状态（`font-style: italic/oblique` vs `normal`）。
  final bool? fontStyleItalic;

  /// 原书 CSS 声明的相对字号倍率（非根元素，钳制在 0.80..1.60）。
  final double? fontSizeScale;

  /// 原书 CSS 声明 `display: none`（隐藏非正文辅助节点）。
  final bool displayNone;

  /// 原书 CSS 声明 `page-break-before: always` / `break-before: page`。
  final bool pageBreakBefore;

  bool get isEmpty =>
      firstLineIndentChars == null &&
      paragraphSpacingScale == null &&
      topMarginScale == null &&
      paragraphBlankGapLines == null &&
      lineHeightScale == null &&
      textAlign == null &&
      horizontalIndentStartEm == null &&
      horizontalIndentEndEm == null &&
      fontWeightBold == null &&
      fontStyleItalic == null &&
      fontSizeScale == null &&
      !displayNone &&
      !pageBreakBefore;

  /// 合并段落块时判断两个段落能否共处一块：缩进按行生效可以混，块级样式不同就必须另起一块。
  static bool sameBlockLayout(ParagraphStyleSpec? a, ParagraphStyleSpec? b) =>
      a?.paragraphSpacingScale == b?.paragraphSpacingScale &&
      a?.topMarginScale == b?.topMarginScale &&
      a?.lineHeightScale == b?.lineHeightScale &&
      a?.textAlign == b?.textAlign &&
      a?.horizontalIndentStartEm == b?.horizontalIndentStartEm &&
      a?.horizontalIndentEndEm == b?.horizontalIndentEndEm &&
      a?.fontWeightBold == b?.fontWeightBold &&
      a?.fontStyleItalic == b?.fontStyleItalic &&
      a?.fontSizeScale == b?.fontSizeScale &&
      (a?.pageBreakBefore ?? false) == (b?.pageBreakBefore ?? false);

  /// 本实例（层叠较高的一层）覆盖 [lower]（较低的一层）后合成的样式。
  ParagraphStyleSpec overlay(ParagraphStyleSpec? lower) {
    if (lower == null) return this;
    return ParagraphStyleSpec(
      firstLineIndentChars: firstLineIndentChars ?? lower.firstLineIndentChars,
      paragraphSpacingScale:
          paragraphSpacingScale ?? lower.paragraphSpacingScale,
      topMarginScale: topMarginScale ?? lower.topMarginScale,
      paragraphBlankGapLines:
          paragraphBlankGapLines ?? lower.paragraphBlankGapLines,
      lineHeightScale: lineHeightScale ?? lower.lineHeightScale,
      textAlign: textAlign ?? lower.textAlign,
      horizontalIndentStartEm:
          horizontalIndentStartEm ?? lower.horizontalIndentStartEm,
      horizontalIndentEndEm:
          horizontalIndentEndEm ?? lower.horizontalIndentEndEm,
      fontWeightBold: fontWeightBold ?? lower.fontWeightBold,
      fontStyleItalic: fontStyleItalic ?? lower.fontStyleItalic,
      fontSizeScale: fontSizeScale ?? lower.fontSizeScale,
      displayNone: displayNone || lower.displayNone,
      pageBreakBefore: pageBreakBefore || lower.pageBreakBefore,
    );
  }
}

/// 从书的样式表文本与元素内联 `style` 解析出受限层叠结果。
///
/// 支持复合选择器、后代组合器（空格）、直接子代组合器（`>`）、`:first-child` /
/// `:first-of-type` 伪类以及 `@media screen` / `@media all` 解包；声明按
/// `!important` → (id, class/伪类, 类型) 特异性 → 源序层叠，内联 `style` 压过样式表。
class BookStyleSheet {
  BookStyleSheet._(this._rules, this._referenceFontSize, this.ruleCount);

  /// 书没有提供任何样式表时的空表：所有查询都返回未表达。
  BookStyleSheet.empty()
    : _rules = const [],
      _referenceFontSize = defaultReferenceFontSize,
      ruleCount = 0;

  /// CSS 的初始字号，用于把书里以像素表达的排版量折成倍率。
  static const double defaultReferenceFontSize = 16.0;

  /// 单份样式表的字符上限：超出即截断，畸形或巨型样式表不能拖慢整章解析。
  static const int maxCssCharacters = 512 * 1024;

  /// 规则与单条声明数量上限，防御 `a{}a{}...` 型构造。
  static const int maxRules = 2000;
  static const int maxDeclarationsPerRule = 100;
  static const int maxSelectorCharacters = 256;

  /// 缩进与间距的合理区间：超出视为样式表噪声，按边界收敛。
  static const int maxIndentChars = 4;
  static const double maxSpacingScale = 4.0;
  static const double maxHorizontalIndentEm = 4.0;

  /// `line-height` 的可信区间与默认根行高基准。
  ///
  /// 中文出版物常规正文行高在 1.5–1.7 之间，以 1.6 为默认根基准（并在命中
  /// `html`/`body` 声明时采用书自身根行高），避免常规 EPUB 被过度乘大。
  static const double baseBookLineHeight = 1.6;
  static const double minBookLineHeight = 0.9;
  static const double maxBookLineHeight = 3.0;
  static const double minLineHeightScale = 0.75;
  static const double maxLineHeightScale = 1.50;

  /// 非根元素相对字号倍率钳制区间（保留副标题/脚注层级，防止极端字号撑爆页面）。
  static const double minFontSizeScale = 0.80;
  static const double maxFontSizeScale = 1.60;

  final List<_Rule> _rules;
  final double _referenceFontSize;
  final int ruleCount;

  /// 解析一段（可能多份拼接的）CSS 文本。
  factory BookStyleSheet.parse(String css) {
    final source =
        css.length > maxCssCharacters
            ? css.substring(0, maxCssCharacters)
            : css;
    final stripped = _stripComments(source);
    var reference = defaultReferenceFontSize;
    final rules = <_Rule>[];

    void parseBlock(String text) {
      var cursor = 0;
      while (cursor < text.length && rules.length < maxRules) {
        var brace = text.indexOf('{', cursor);
        if (brace < 0) break;
        var semicolon = text.indexOf(';', cursor);
        while (semicolon >= 0 && semicolon < brace) {
          cursor = semicolon + 1;
          brace = text.indexOf('{', cursor);
          if (brace < 0) break;
          semicolon = text.indexOf(';', cursor);
        }
        if (brace < 0) break;
        final prelude = text.substring(cursor, brace).trim();
        final end = _matchingBrace(text, brace);
        if (end < 0) break;
        cursor = end + 1;
        if (prelude.startsWith('@')) {
          final lowerPrelude = prelude.toLowerCase();
          // 仅解包无条件屏幕媒体查询（`@media screen` / `@media all` / `@media only screen`）；
          // 跳过带视口条件（如 `(min-width: ...)`）及 `@media print`、`@page`、`@font-face`。
          if (lowerPrelude.startsWith('@media') &&
              !lowerPrelude.contains('(') &&
              !lowerPrelude.contains('print') &&
              !lowerPrelude.contains('speech') &&
              (lowerPrelude.contains('screen') ||
                  lowerPrelude.contains('all'))) {
            parseBlock(text.substring(brace + 1, end));
          }
          continue;
        }
        final declarations = _parseDeclarations(text.substring(brace + 1, end));
        if (declarations.isEmpty) continue;
        for (final selector in prelude.split(',')) {
          if (rules.length >= maxRules) break;
          final parsed = _SelectorSequence.tryParse(selector);
          if (parsed == null) continue;
          if (parsed.isRootTypeSelector) {
            final rootSize = _fontSizePixels(
              declarations['font-size']?.value,
              reference,
            );
            if (rootSize != null) reference = rootSize;
          }
          rules.add(
            _Rule(
              selector: parsed,
              declarations: declarations,
              order: rules.length,
            ),
          );
        }
      }
    }

    parseBlock(stripped);
    return BookStyleSheet._(rules, reference, rules.length);
  }

  /// 取某个元素的书样式：内联 `style` 覆盖样式表结果，可继承属性沿祖先继承。
  ParagraphStyleSpec? styleFor(dom.Element element) {
    final own = _ownStyle(element);
    if (own != null && own.displayNone) {
      return own;
    }
    final inherited = _inheritedFromAncestors(element);
    final merged = ParagraphStyleSpec(
      firstLineIndentChars:
          own?.firstLineIndentChars ?? inherited.firstLineIndentChars,
      // 块级外边距与水平缩进不继承，仅取元素自身声明。
      paragraphSpacingScale: own?.paragraphSpacingScale,
      topMarginScale: own?.topMarginScale,
      horizontalIndentStartEm: own?.horizontalIndentStartEm,
      horizontalIndentEndEm: own?.horizontalIndentEndEm,
      // 行高仅取元素自身声明（避免整本 body 的 line-height 劫持读者的行距滑块）；
      // 对齐、字重、斜体与相对字号按 CSS 规范沿祖先继承。
      lineHeightScale: own?.lineHeightScale,
      textAlign: own?.textAlign ?? inherited.textAlign,
      fontWeightBold: own?.fontWeightBold ?? inherited.fontWeightBold,
      fontStyleItalic: own?.fontStyleItalic ?? inherited.fontStyleItalic,
      fontSizeScale: own?.fontSizeScale ?? inherited.fontSizeScale,
      displayNone: own?.displayNone ?? false,
      pageBreakBefore: own?.pageBreakBefore ?? false,
    );
    return merged.isEmpty ? null : merged;
  }

  /// 可继承属性沿祖先链向上查找最近的显式声明。
  ParagraphStyleSpec _inheritedFromAncestors(dom.Element element) {
    TextAlign? align;
    int? indent;
    bool? bold;
    bool? italic;
    double? fontSizeScale;
    dom.Node? parent = element.parent;
    while (parent is dom.Element) {
      final tag = (parent.localName ?? '').toLowerCase();
      final isRoot = tag == 'html' || tag == 'body';
      final style = _ownStyle(parent);
      if (style != null) {
        align ??= style.textAlign;
        indent ??= style.firstLineIndentChars;
        bold ??= style.fontWeightBold;
        italic ??= style.fontStyleItalic;
        // 根元素 `html`/`body` 的字号已作为 referenceFontSize 基准，不重复当成相对缩放继承。
        if (!isRoot) {
          fontSizeScale ??= style.fontSizeScale;
        }
      }
      parent = parent.parent;
    }
    return ParagraphStyleSpec(
      firstLineIndentChars: indent,
      textAlign: align,
      fontWeightBold: bold,
      fontStyleItalic: italic,
      fontSizeScale: fontSizeScale,
    );
  }

  final Map<dom.Element, ParagraphStyleSpec?> _ownMemo = {};

  /// 元素**自己**的表达：内联 `style` 压过样式表，不含任何继承。
  ParagraphStyleSpec? _ownStyle(dom.Element element) {
    if (_ownMemo.containsKey(element)) return _ownMemo[element];
    final tag = (element.localName ?? '').toLowerCase();
    final isRoot = tag == 'html' || tag == 'body';
    final sheet = _resolveSheetStyle(element, isRoot: isRoot);
    final inline = _parseDeclarations(element.attributes['style'] ?? '');
    var result =
        inline.isEmpty
            ? sheet
            : _specFrom(inline, isRoot: isRoot).overlay(sheet);
    if (result != null && result.isEmpty) result = null;
    _ownMemo[element] = result;
    return result;
  }

  ParagraphStyleSpec? _resolveSheetStyle(
    dom.Element element, {
    required bool isRoot,
  }) {
    if (_rules.isEmpty) return null;
    final chain = _ancestorChain(element);
    final winners = <String, _Declaration>{};
    final priorities = <String, _Priority>{};
    for (final rule in _rules) {
      if (!rule.selector.matches(chain)) continue;
      rule.declarations.forEach((key, value) {
        final priority = _Priority(
          important: value.important,
          specificity: rule.selector.specificity,
          order: rule.order,
        );
        final previous = priorities[key];
        if (previous == null || priority.compareTo(previous) > 0) {
          winners[key] = value;
          priorities[key] = priority;
        }
      });
    }
    if (winners.isEmpty) return null;
    return _specFrom(winners, isRoot: isRoot);
  }

  static List<_ElementFace> _ancestorChain(dom.Element element) {
    final chain = <_ElementFace>[];
    dom.Node? node = element;
    while (node is dom.Element) {
      chain.add(_ElementFace.of(node));
      node = node.parent;
    }
    return chain;
  }

  /// 把白名单声明折算成 [ParagraphStyleSpec]。
  ParagraphStyleSpec _specFrom(
    Map<String, _Declaration> declarations, {
    required bool isRoot,
  }) {
    final marginLeft = _horizontalIndentEm(declarations['margin-left']?.value);
    final paddingLeft = _horizontalIndentEm(
      declarations['padding-left']?.value,
    );
    final marginRight = _horizontalIndentEm(
      declarations['margin-right']?.value,
    );
    final paddingRight = _horizontalIndentEm(
      declarations['padding-right']?.value,
    );
    final startEm = _combineIndent(marginLeft, paddingLeft);
    final endEm = _combineIndent(marginRight, paddingRight);

    return ParagraphStyleSpec(
      firstLineIndentChars: _indentChars(declarations['text-indent']?.value),
      paragraphSpacingScale: _spacingScale(
        declarations['margin-bottom']?.value,
      ),
      topMarginScale: _spacingScale(declarations['margin-top']?.value),
      lineHeightScale: _lineHeightScale(declarations['line-height']?.value),
      textAlign: _align(declarations['text-align']?.value),
      horizontalIndentStartEm: startEm,
      horizontalIndentEndEm: endEm,
      fontWeightBold: _fontWeightBold(declarations['font-weight']?.value),
      fontStyleItalic: _fontStyleItalic(declarations['font-style']?.value),
      fontSizeScale:
          isRoot ? null : _fontSizeScale(declarations['font-size']?.value),
      displayNone: _isDisplayNone(declarations['display']?.value),
      pageBreakBefore:
          _isPageBreakBefore(declarations['page-break-before']?.value) ||
          _isPageBreakBefore(declarations['break-before']?.value),
    );
  }

  static double? _combineIndent(double? a, double? b) {
    if (a == null && b == null) return null;
    return ((a ?? 0.0) + (b ?? 0.0)).clamp(0.0, maxHorizontalIndentEm);
  }

  double? _scale(String? value) {
    final text = value?.trim().toLowerCase();
    if (text == null || text.isEmpty || text == 'auto') return null;
    if (text.endsWith('%')) {
      final percent = double.tryParse(text.substring(0, text.length - 1));
      return percent == null ? null : percent / 100.0;
    }
    final number = double.tryParse(text.replaceAll(RegExp(r'[a-z]+$'), ''));
    if (number == null) return null;
    if (text.endsWith('em') || text.endsWith('rem')) return number;
    if (text.endsWith('px')) return number / _referenceFontSize;
    if (text.endsWith('pt')) return number * (96.0 / 72.0) / _referenceFontSize;
    if (text.endsWith('pc')) return number * (16.0 / 12.0) / _referenceFontSize;
    if (RegExp(r'^-?[0-9.]+$').hasMatch(text)) return number;
    return null;
  }

  int? _indentChars(String? value) {
    if (value == null) return null;
    if (value.trim().toLowerCase() == 'none') return 0;
    final scale = _scale(value);
    if (scale == null) return null;
    if (scale <= 0) return 0;
    return scale.round().clamp(0, maxIndentChars);
  }

  double? _horizontalIndentEm(String? value) {
    final scale = _scale(value);
    if (scale == null) return null;
    if (scale <= 0) return 0.0;
    return scale.clamp(0.0, maxHorizontalIndentEm);
  }

  static double? _rawLineHeightValue(String? value, double referenceFontSize) {
    final text = value?.trim().toLowerCase();
    if (text == null || text.isEmpty || text == 'normal') return null;
    double? parsed;
    if (text.endsWith('%')) {
      final percent = double.tryParse(text.substring(0, text.length - 1));
      parsed = percent == null ? null : percent / 100.0;
    } else {
      final number = double.tryParse(text.replaceAll(RegExp(r'[a-z]+$'), ''));
      if (number == null) return null;
      if (text.endsWith('em') || text.endsWith('rem')) {
        parsed = number;
      } else if (text.endsWith('px')) {
        parsed = number / referenceFontSize;
      } else if (text.endsWith('pt')) {
        parsed = number * (96.0 / 72.0) / referenceFontSize;
      } else if (RegExp(r'^-?[0-9.]+$').hasMatch(text)) {
        parsed = number;
      }
    }
    if (parsed == null ||
        parsed < minBookLineHeight ||
        parsed > maxBookLineHeight) {
      return null;
    }
    return parsed;
  }

  /// 把 `line-height` 折成相对默认基准行高（[baseBookLineHeight]）的倍率。
  double? _lineHeightScale(String? value) {
    final raw = _rawLineHeightValue(value, _referenceFontSize);
    if (raw == null) return null;
    return (raw / baseBookLineHeight).clamp(
      minLineHeightScale,
      maxLineHeightScale,
    );
  }

  double? _spacingScale(String? value) {
    final scale = _scale(value);
    if (scale == null) return null;
    if (scale <= 0) return 0;
    return scale.clamp(0, maxSpacingScale);
  }

  double? _fontSizeScale(String? value) {
    final text = value?.trim().toLowerCase();
    if (text == null || text.isEmpty) return null;
    final keyword = switch (text) {
      'xx-small' || 'x-small' => 0.80,
      'small' || 'smaller' => 0.88,
      'medium' => 1.0,
      'large' || 'larger' => 1.16,
      'x-large' => 1.32,
      'xx-large' => 1.50,
      _ => null,
    };
    if (keyword != null) return keyword;
    final px = _fontSizePixels(text, _referenceFontSize);
    if (px == null || _referenceFontSize <= 0) return null;
    final ratio = (px / _referenceFontSize).clamp(
      minFontSizeScale,
      maxFontSizeScale,
    );
    if ((ratio - 1.0).abs() < 0.03) return 1.0;
    return ratio;
  }

  static bool? _fontWeightBold(String? value) {
    final text = value?.trim().toLowerCase();
    if (text == null || text.isEmpty) return null;
    if (text == 'bold' || text == 'bolder') return true;
    if (text == 'normal' || text == 'lighter') return false;
    final numeric = int.tryParse(text);
    if (numeric != null) return numeric >= 600;
    return null;
  }

  static bool? _fontStyleItalic(String? value) {
    final text = value?.trim().toLowerCase();
    if (text == null || text.isEmpty) return null;
    if (text == 'italic' || text == 'oblique') return true;
    if (text == 'normal') return false;
    return null;
  }

  static bool _isDisplayNone(String? value) =>
      value?.trim().toLowerCase() == 'none';

  static bool _isPageBreakBefore(String? value) {
    final text = value?.trim().toLowerCase();
    return text == 'always' ||
        text == 'page' ||
        text == 'left' ||
        text == 'right';
  }

  static TextAlign? _align(String? value) {
    return switch (value?.trim().toLowerCase()) {
      'left' => TextAlign.left,
      'right' => TextAlign.right,
      'center' => TextAlign.center,
      'justify' => TextAlign.justify,
      'start' || 'end' || 'auto' || 'match-parent' => null,
      _ => null,
    };
  }

  static double? _fontSizePixels(String? value, double reference) {
    final text = value?.trim().toLowerCase();
    if (text == null || text.isEmpty) return null;
    final match = _fontSizePattern.firstMatch(text);
    if (match == null) return null;
    final number = double.tryParse(match.group(1)!);
    if (number == null || number <= 0) return null;
    return switch (match.group(2)) {
      'px' => number,
      'pt' => number * (96.0 / 72.0),
      'pc' => number * (16.0 / 12.0),
      '%' => number / 100.0 * reference,
      'em' || 'rem' => number * reference,
      _ => null,
    };
  }

  static Map<String, _Declaration> _parseDeclarations(String body) {
    final result = <String, _Declaration>{};
    var count = 0;
    for (final part in body.split(';')) {
      final colon = part.indexOf(':');
      if (colon <= 0) continue;
      final name = part.substring(0, colon).trim().toLowerCase();
      if (!_whitelistedProperties.contains(name)) continue;
      if (++count > maxDeclarationsPerRule) break;
      var value = part.substring(colon + 1).trim();
      var important = false;
      if (value.endsWith('!important')) {
        important = true;
        value = value.substring(0, value.length - '!important'.length).trim();
      }
      if (value.isEmpty) continue;
      if (name == 'margin') {
        final sides = _fourSidesOf(value);
        if (sides != null) {
          result['margin-top'] = _Declaration(sides.$1, important: important);
          result['margin-right'] = _Declaration(sides.$2, important: important);
          result['margin-bottom'] = _Declaration(
            sides.$3,
            important: important,
          );
          result['margin-left'] = _Declaration(sides.$4, important: important);
        }
        continue;
      }
      if (name == 'padding') {
        final sides = _fourSidesOf(value);
        if (sides != null) {
          result['padding-right'] = _Declaration(
            sides.$2,
            important: important,
          );
          result['padding-left'] = _Declaration(sides.$4, important: important);
        }
        continue;
      }
      result[name] = _Declaration(value, important: important);
    }
    return result;
  }

  /// 将 CSS 1–4 值盒模型简写展开为 `(top, right, bottom, left)`。
  static (String, String, String, String)? _fourSidesOf(String value) {
    final parts =
        value.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    return switch (parts.length) {
      1 => (parts[0], parts[0], parts[0], parts[0]),
      2 => (parts[0], parts[1], parts[0], parts[1]),
      3 => (parts[0], parts[1], parts[2], parts[1]),
      4 => (parts[0], parts[1], parts[2], parts[3]),
      _ => null,
    };
  }

  static const _whitelistedProperties = {
    'text-indent',
    'margin',
    'margin-bottom',
    'margin-top',
    'margin-left',
    'margin-right',
    'padding',
    'padding-left',
    'padding-right',
    'text-align',
    'font-size',
    'font-weight',
    'font-style',
    'line-height',
    'display',
    'page-break-before',
    'break-before',
  };

  static final RegExp _fontSizePattern = RegExp(
    r'^([0-9]*\.?[0-9]+)(px|pt|pc|em|rem|%)$',
  );

  static String _stripComments(String css) {
    final buffer = StringBuffer();
    var index = 0;
    while (index < css.length) {
      final open = css.indexOf('/*', index);
      if (open < 0) {
        buffer.write(css.substring(index));
        break;
      }
      buffer.write(css.substring(index, open));
      final close = css.indexOf('*/', open + 2);
      if (close < 0) break;
      index = close + 2;
    }
    return buffer.toString();
  }

  static int _matchingBrace(String css, int openIndex) {
    var depth = 0;
    for (var index = openIndex; index < css.length; index++) {
      final unit = css.codeUnitAt(index);
      if (unit == 0x7B) {
        depth++;
      } else if (unit == 0x7D) {
        depth--;
        if (depth == 0) return index;
      }
    }
    return -1;
  }
}

class _Rule {
  _Rule({
    required this.selector,
    required this.declarations,
    required this.order,
  });

  final _SelectorSequence selector;
  final Map<String, _Declaration> declarations;
  final int order;
}

class _Declaration {
  const _Declaration(this.value, {this.important = false});

  final String value;
  final bool important;
}

class _Priority {
  const _Priority({
    required this.important,
    required this.specificity,
    required this.order,
  });

  final bool important;
  final _Specificity specificity;
  final int order;

  int compareTo(_Priority other) {
    if (important != other.important) return important ? 1 : -1;
    final bySpecificity = specificity.compareTo(other.specificity);
    if (bySpecificity != 0) return bySpecificity;
    return order.compareTo(other.order);
  }
}

/// 元素用于选择器匹配的五元组（含结构伪类信息）。
class _ElementFace {
  const _ElementFace({
    required this.tag,
    required this.id,
    required this.classes,
    required this.isFirstChild,
    required this.isFirstOfType,
  });

  factory _ElementFace.of(dom.Element element) {
    final classAttribute = element.attributes['class'] ?? '';
    final tag = (element.localName ?? '').toLowerCase();
    var isFirstChild = true;
    var isFirstOfType = true;
    final parent = element.parent;
    if (parent != null) {
      for (final sibling in parent.nodes) {
        if (identical(sibling, element)) break;
        if (sibling is dom.Element) {
          isFirstChild = false;
          if ((sibling.localName ?? '').toLowerCase() == tag) {
            isFirstOfType = false;
            break;
          }
        }
      }
    }
    return _ElementFace(
      tag: tag,
      id: element.id.isEmpty ? null : element.id,
      classes:
          classAttribute
              .split(RegExp(r'\s+'))
              .where((part) => part.isNotEmpty)
              .toSet(),
      isFirstChild: isFirstChild,
      isFirstOfType: isFirstOfType,
    );
  }

  final String tag;
  final String? id;
  final Set<String> classes;
  final bool isFirstChild;
  final bool isFirstOfType;
}

/// 选择器序列：支持后代组合器（空格）与直接子代组合器（`>`）。
class _SelectorSequence {
  const _SelectorSequence({
    required this.compounds,
    required this.directChildBefore,
    required this.specificity,
    required this.isRootTypeSelector,
  });

  /// 从左到右排列的复合选择器，最后一个是要匹配在元素自身上的那一段。
  final List<_Compound> compounds;

  /// `directChildBefore[i]`（对 `i >= 1`）为 true 表示 `compounds[i - 1] > compounds[i]`。
  final List<bool> directChildBefore;
  final _Specificity specificity;

  /// `html`/`body` 单独成一条选择器：只有它能提供像素参考字号与根行高。
  final bool isRootTypeSelector;

  static _SelectorSequence? tryParse(String selector) {
    final text = selector.trim();
    if (text.isEmpty || text.length > BookStyleSheet.maxSelectorCharacters) {
      return null;
    }
    if (text.contains('+') ||
        text.contains('~') ||
        text.contains('[') ||
        text.contains('*')) {
      return null;
    }
    // 将 `>` 两边规整为空格分词，保持 `div>p` 与 `div > p` 同源解析。
    final normalized = text.replaceAll('>', ' > ').trim();
    final tokens = normalized.split(RegExp(r'\s+'));
    final compounds = <_Compound>[];
    final directChildBefore = <bool>[];
    var ids = 0;
    var classes = 0;
    var tags = 0;
    var pendingDirectChild = false;

    for (final token in tokens) {
      if (token == '>') {
        if (compounds.isEmpty || pendingDirectChild) return null;
        pendingDirectChild = true;
        continue;
      }
      final compound = _Compound.tryParse(token);
      if (compound == null) return null;
      ids += compound.idCount;
      classes += compound.classCount;
      tags += compound.tagCount;
      compounds.add(compound);
      directChildBefore.add(pendingDirectChild);
      pendingDirectChild = false;
    }
    if (compounds.isEmpty || pendingDirectChild) return null;

    final isRoot =
        compounds.length == 1 &&
        compounds.single.tag != null &&
        compounds.single.classCount == 0 &&
        compounds.single.idCount == 0 &&
        (compounds.single.tag == 'html' || compounds.single.tag == 'body');
    return _SelectorSequence(
      compounds: compounds,
      directChildBefore: directChildBefore,
      specificity: _Specificity(ids, classes, tags),
      isRootTypeSelector: isRoot,
    );
  }

  /// [chain] 由元素自身开始向根排列；从右往左按后代 / 直接子代语义匹配。
  bool matches(List<_ElementFace> chain) {
    if (chain.isEmpty) return false;
    if (!compounds.last.matches(chain.first)) return false;
    return _matchFrom(chain, compounds.length - 2, 1);
  }

  bool _matchFrom(List<_ElementFace> chain, int step, int chainIndex) {
    if (step < 0) return true;
    if (chainIndex >= chain.length) return false;
    final compound = compounds[step];
    final mustBeDirectParent = directChildBefore[step + 1];
    if (mustBeDirectParent) {
      return compound.matches(chain[chainIndex]) &&
          _matchFrom(chain, step - 1, chainIndex + 1);
    }
    for (var i = chainIndex; i < chain.length; i++) {
      if (compound.matches(chain[i]) && _matchFrom(chain, step - 1, i + 1)) {
        return true;
      }
    }
    return false;
  }
}

/// 复合选择器：`p.chapter#intro:first-child` 这类 tag/class/id/伪类的合取。
class _Compound {
  const _Compound({
    this.tag,
    this.id,
    this.classes = const [],
    this.requireFirstChild = false,
    this.requireFirstOfType = false,
    required this.idCount,
    required this.classCount,
    required this.tagCount,
  });

  final String? tag;
  final String? id;
  final List<String> classes;
  final bool requireFirstChild;
  final bool requireFirstOfType;
  final int idCount;
  final int classCount;
  final int tagCount;

  static _Compound? tryParse(String text) {
    if (text.isEmpty) return null;
    String? tag;
    String? id;
    final classNames = <String>[];
    var requireFirstChild = false;
    var requireFirstOfType = false;
    var index = 0;
    final tagMatch = RegExp(r'^[a-zA-Z][a-zA-Z0-9]*').firstMatch(text);
    if (tagMatch != null) {
      tag = tagMatch.group(0)!.toLowerCase();
      index = tagMatch.end;
    }
    var ids = 0;
    var pseudoCount = 0;
    while (index < text.length) {
      final rest = text.substring(index);
      if (rest.startsWith('#')) {
        final match = RegExp(r'^#[a-zA-Z0-9_-]+').firstMatch(rest);
        if (match == null) return null;
        id = match.group(0)!.substring(1);
        ids++;
        index += match.end;
        continue;
      }
      if (rest.startsWith('.')) {
        final match = RegExp(r'^\.[a-zA-Z0-9_-]+').firstMatch(rest);
        if (match == null) return null;
        classNames.add(match.group(0)!.substring(1));
        index += match.end;
        continue;
      }
      if (rest.startsWith(':')) {
        final match = RegExp(r'^:[a-zA-Z-]+').firstMatch(rest);
        if (match == null) return null;
        final pseudo = match.group(0)!.toLowerCase();
        if (pseudo == ':first-child') {
          requireFirstChild = true;
          pseudoCount++;
          index += match.end;
          continue;
        }
        if (pseudo == ':first-of-type') {
          requireFirstOfType = true;
          pseudoCount++;
          index += match.end;
          continue;
        }
        return null;
      }
      return null;
    }
    return _Compound(
      tag: tag,
      id: id,
      classes: classNames,
      requireFirstChild: requireFirstChild,
      requireFirstOfType: requireFirstOfType,
      idCount: ids,
      classCount: classNames.length + pseudoCount,
      tagCount: tag == null ? 0 : 1,
    );
  }

  bool matches(_ElementFace face) {
    if (tag != null && face.tag != tag) return false;
    if (id != null && face.id != id) return false;
    if (requireFirstChild && !face.isFirstChild) return false;
    if (requireFirstOfType && !face.isFirstOfType) return false;
    for (final className in classes) {
      if (!face.classes.contains(className)) return false;
    }
    return true;
  }
}

/// CSS 2.1 的 (id, class/伪类, 类型) 三元组特异性。
class _Specificity {
  const _Specificity(this.ids, this.classes, this.tags);

  final int ids;
  final int classes;
  final int tags;

  int compareTo(_Specificity other) {
    if (ids != other.ids) return ids.compareTo(other.ids);
    if (classes != other.classes) return classes.compareTo(other.classes);
    return tags.compareTo(other.tags);
  }
}
