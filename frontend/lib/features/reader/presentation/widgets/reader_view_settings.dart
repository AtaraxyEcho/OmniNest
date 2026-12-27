import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/app_slider.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_colors.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_stylesheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/platform/platform_capabilities.dart';

class ReaderViewSettings {
  ReaderViewSettings({
    this.fontFamily = 'serif',
    this.fontSize = 18.0,
    this.lineHeight = 1.8,
    String? paletteId,
    int? themeIndex,
    this.readingMode = 'scroll',
    this.immersiveMode = false,
    this.pageTurnMode = 'slide',
    this.volumeKeyPaging = true,
    this.followBookTypesetting = false,
    this.mobileDefaults = false,
    this.justify = true,
    this.marginPreset = 'standard',
    this.brightness = 100,
    this.warmth = 0,
    this.autoNight = false,
  }) : paletteId =
           paletteId ??
           (themeIndex != null
               ? ReaderReadingPalette.idFromLegacyIndex(themeIndex)
               : ReaderReadingPalette.dark.id);

  final String fontFamily;
  final double fontSize;
  final double lineHeight;
  final String paletteId;

  int get themeIndex => ReaderReadingPalette.legacyIndexFromId(paletteId);

  /// 阅读模式：'scroll' | 'page'。
  final String readingMode;
  final bool immersiveMode;

  /// 翻页动画样式：'slide' | 'cover' | 'fade'。
  final String pageTurnMode;

  /// 音量键翻页：移动端将音量键映射为翻页命令，默认开启。
  final bool volumeKeyPaging;

  /// 跟随原书排版：书自己的样式表与内联 `style` 参与层叠，优先级低于用户在
  /// 本面板上拧过的项，高于阅读器默认档。默认关闭——刚定稿的样例排版是所有人的
  /// 起点，一本样式表写乱的书不该把已经读顺的版面顶掉。
  final bool followBookTypesetting;

  /// 移动壳层默认值：暗档正文改用样例的衬线 19/1.85。
  /// 桌面端与已保存偏好看不见此分支。落盘后不再重复套用，避免每次进书盖掉读者拧过的档位。
  final bool mobileDefaults;

  /// 两端对齐开关（对齐样例 `ReaderView.tsx` 的 `justify`）。
  ///
  /// 默认开启以保持既有正文版式：旧版本正文恒为两端对齐，改成默认关闭会让
  /// 所有未设置过的读者看到版式突变。
  final bool justify;

  /// 页边距档位：'narrow' | 'standard' | 'wide'。
  final String marginPreset;

  /// 阅读亮度（30..100，对齐样例 `prefs.bright`）。
  final int brightness;

  /// 护眼暖色强度（0..60，对齐样例 `prefs.warm`）。
  final int warmth;

  /// 夜间自动切换（20:00–06:00 自动切夜间主题，对齐样例 `prefs.autoNight`）。
  final bool autoNight;

  static bool isNightHour([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    return h >= 20 || h < 6;
  }

  ReaderViewSettings withMobileDefaults() {
    if (mobileDefaults || paletteId != ReaderReadingPalette.dark.id) {
      return this;
    }
    return copyWith(
      // ignore: font_size_whitelist
      fontSize: 19,
      lineHeight: 1.85,
      readingMode: 'page',
      pageTurnMode: 'slide',
      mobileDefaults: true,
    );
  }

  ReaderReadingPalette get palette =>
      autoNight && isNightHour()
          ? ReaderReadingPalette.dark
          : ReaderReadingPalette.fromId(paletteId);
  Color get paperEdgeColor => palette.paperEdge;
  Color get surfaceColor => palette.surface;
  Color get elevatedColor => palette.elevated;
  Color get onSurfaceColor => palette.onSurface;
  Color get onSurfaceVariantColor => palette.onSurfaceVariant;
  Color get faintColor => palette.faint;
  Color get lineColor => palette.line;
  Color get accentColor => palette.accent;
  Color get accentSoftColor => palette.accentSoft;
  Color get controlSurfaceColor => palette.controlSurface;
  Color get bookDeskColor => palette.bookDesk;
  Color get bookDeskTextColor => palette.bookDeskText;
  // 仅当翻页动画为仿真翻页（cover）时启用深色书桌与双页摊开；fade / slide 为整幅纸页模式。
  bool get usesBookDesk => readingMode == 'page' && pageTurnMode == 'cover';

  /// 结合实际视口判定是否启用深色书桌底：手机端（短边 < 600dp）翻页固定铺满纸面，
  /// 不绘制深色书桌底，避免顶部状态栏区域出现黑边。
  bool usesBookDeskFor(Size viewport) =>
      usesBookDesk && viewport.shortestSide >= 600;

  Color get readerCanvasColor => usesBookDesk ? bookDeskColor : surfaceColor;

  /// 结合实际视口的画布底色（手机端恒取当前纸张底色）。
  Color readerCanvasColorFor(Size viewport) =>
      usesBookDeskFor(viewport) ? bookDeskColor : surfaceColor;
  Color get glassColor => palette.glass;
  Color get glassSolidColor => palette.glassSolid;
  Color get shadowColor => palette.shadow;
  Color get selectionColor => palette.selection;
  bool get isDark => palette.id == ReaderReadingPalette.dark.id;

  /// 解析当前阅读字族（支持 5 档：宋体 / 黑体 / 书刊 / 楷体 / 等宽）。
  ///
  /// `'sans'` 返回 `null` 以复用壳层无衬线字族（移动端 DMSans / 桌面端 Inter）
  /// 并经 [resolvedFontFamilyFallback] 兜底中文；其余四档返回明确字族名，
  /// 保证分页测量与文本渲染 100% 同源无折行漂移。
  static String? fontFamilyForKey(String key) {
    return switch (key) {
      'serif' => 'NotoSerifSC',
      'book' => 'Newsreader',
      'kai' => 'KaiTi',
      'mono' => AppTypography.monoFamily,
      _ => null,
    };
  }

  /// 与 [fontFamilyForKey] 配套的字形回落链。
  static List<String> fontFamilyFallbackForKey(String key) {
    return switch (key) {
      'serif' => const <String>['Newsreader', 'NotoSerifSC', 'NotoSansSC'],
      'book' => const <String>['NotoSerifSC', 'NotoSansSC'],
      'kai' => const <String>[
        'STKaiti',
        'Kaiti SC',
        'LXGW WenKai',
        'NotoSerifSC',
        'NotoSansSC',
      ],
      'mono' => AppTypography.monoFamilyFallback,
      _ => AppTypography.fontFamilyFallback,
    };
  }

  String? get resolvedFontFamily => fontFamilyForKey(fontFamily);

  List<String> get resolvedFontFamilyFallback =>
      fontFamilyFallbackForKey(fontFamily);

  /// 正文字距相对字号的倍率，稿子 `.article-column > p` 的 `letter-spacing: .025em`。
  ///
  /// 正文样式、行内样式与分页测量的基准样式共用这一份：字距不同则同一串文字的
  /// 行宽不同，断页与字符偏移都会漂。
  static const double bodyLetterSpacingScale = 0.025;

  /// 正文样式：字距按稿子 `.article-column > p` 的 `letter-spacing: .025em`，
  /// 分页引擎的 `ReaderViewContent.spanStyle` 必须跟着同一份，否则测量与渲染
  /// 的行长不一致，断页会漂。
  TextStyle get bodyStyle => bodyStyleWith();

  /// 正文字体样式，按本书在这一段表达过的行高倍率放大行距。
  ///
  /// 绘制与测量都只能经由这里取行高：两侧各乘一份，同一块就会折出不同行数。
  TextStyle bodyStyleWith({double lineHeightScale = 1}) => TextStyle(
    fontFamily: resolvedFontFamily,
    // 无衬线正文可能遇到 GB2312 之外的生僻字：回落到保留全量的衬线字体，
    // 而不是依赖平台字体（Web 端没有稳定的系统中文字体）。
    fontFamilyFallback: resolvedFontFamilyFallback,
    fontSize: fontSize,
    height: lineHeight * lineHeightScale,
    letterSpacing: fontSize * bodyLetterSpacingScale,
    color: onSurfaceColor,
  );

  /// 分页测量用的正文基准样式。
  ///
  /// 直接由 [bodyStyle] 派生，只放大 fontSize：框架的 `TextStyle.getTextStyle`
  /// 对 textScaler 也只放大 fontSize（letterSpacing/wordSpacing 原样透传），
  /// 另写一份样式就会在系统字号缩放 ≠ 1 时与渲染折不同的行——而字距差每字不到
  /// 0.3px，行高容差测不出来，只能靠"两侧同一个表达式"封住。
  TextStyle measurementBaseStyle({
    double textScale = 1,
    double lineHeightScale = 1,
  }) => bodyStyleWith(
    lineHeightScale: lineHeightScale,
  ).copyWith(fontSize: fontSize * textScale);

  /// 返回与正文渲染及分页测量一致的行高约束。
  StrutStyle bodyStrutStyle({
    double textScale = 1,
    double lineHeightScale = 1,
  }) => StrutStyle(
    fontFamily: resolvedFontFamily,
    fontSize: fontSize * textScale,
    height: lineHeight * lineHeightScale,
    forceStrutHeight: true,
  );

  /// 引用块的文字样式：稿子是 `calc(+1px)` 字号与 `line-height: 1.75`。
  ///
  /// 与 [measurementBaseStyle]、[bodyStrutStyle] 一样必须**两侧同源**：绘制用 1.75 行高
  /// 而测量仍按正文行高折行时，引用块每页的行数会与装页算出的不一致，页底直接裁字。
  TextStyle blockquoteStyle({
    double textScale = 1,
    double lineHeightScale = 1,
  }) => bodyStyleWith(lineHeightScale: lineHeightScale).copyWith(
    fontSize: (fontSize + blockquoteFontDeltaPx) * textScale,
    height: blockquoteLineHeight * lineHeightScale,
  );

  /// 引用块行高约束，与 [blockquoteStyle] 同一份字号与行高。
  StrutStyle blockquoteStrutStyle({
    double textScale = 1,
    double lineHeightScale = 1,
  }) => StrutStyle(
    fontFamily: resolvedFontFamily,
    fontSize: (fontSize + blockquoteFontDeltaPx) * textScale,
    height: blockquoteLineHeight * lineHeightScale,
    forceStrutHeight: true,
  );

  /// 稿子 `.article-column blockquote` 的字色：`color-mix(in srgb, ink 84%, accent)`。
  Color get quoteTextColor =>
      Color.lerp(onSurfaceColor, accentColor, 0.16) ?? onSurfaceColor;

  /// 章序标签（稿子 `.chapter-kicker`）：11px、700 字重、`.24em` 字距、强调色。
  ///
  /// 它是翻页页头那行章名，不是正文块：章序只进 chrome，不往正文里注入合成文本，
  /// 所以不进字符域、不参与装页预算。
  static const double chapterKickerFontSize = 11.0;
  static const double chapterKickerLetterSpacingScale = 0.24;

  /// 标签字色：稿子的 `--accent` 压在米黄（`eyeCare`）与葱绿（`green`）纸底上只有
  /// 4.1–4.2:1，不到正文 AA 的 4.5。按稿子自己对引用块的写法把强调色往墨色折，
  /// 折比从 20% 起按 5% 递增到实际达标，色板换值后仍由对比度不变量兜底
  /// （reader_reading_palette_test 把关）。
  Color get chapterKintColor {
    var mix = 0.2;
    while (mix < 0.95 &&
        _contrastRatio(
              Color.lerp(accentColor, onSurfaceColor, mix) ?? onSurfaceColor,
              surfaceColor,
            ) <
            4.5) {
      mix += 0.05;
    }
    return Color.lerp(accentColor, onSurfaceColor, mix.clamp(0.0, 1.0)) ??
        accentColor;
  }

  static double _contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }

  TextStyle chapterKickerStyle() => TextStyle(
    fontSize: chapterKickerFontSize,
    color: chapterKintColor,
    fontWeight: FontWeight.w700,
    letterSpacing: chapterKickerFontSize * chapterKickerLetterSpacingScale,
    height: 1.4,
  );

  ReaderViewSettings copyWith({
    String? fontFamily,
    double? fontSize,
    double? lineHeight,
    String? paletteId,
    int? themeIndex,
    String? readingMode,
    bool? immersiveMode,
    String? pageTurnMode,
    bool? volumeKeyPaging,
    bool? followBookTypesetting,
    bool? mobileDefaults,
    bool? justify,
    String? marginPreset,
    int? brightness,
    int? warmth,
    bool? autoNight,
  }) {
    return ReaderViewSettings(
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      paletteId:
          paletteId ??
          (themeIndex == null
              ? this.paletteId
              : ReaderReadingPalette.idFromLegacyIndex(themeIndex)),
      readingMode: readingMode ?? this.readingMode,
      immersiveMode: immersiveMode ?? this.immersiveMode,
      pageTurnMode: pageTurnMode ?? this.pageTurnMode,
      volumeKeyPaging: volumeKeyPaging ?? this.volumeKeyPaging,
      followBookTypesetting:
          followBookTypesetting ?? this.followBookTypesetting,
      mobileDefaults: mobileDefaults ?? this.mobileDefaults,
      justify: justify ?? this.justify,
      marginPreset: marginPreset ?? this.marginPreset,
      brightness: (brightness ?? this.brightness).clamp(30, 100),
      warmth: (warmth ?? this.warmth).clamp(0, 60),
      autoNight: autoNight ?? this.autoNight,
    );
  }

  /// 在翻页与滚动之间切换阅读模式。
  ///
  /// 正文阅读器与漫画阅读器共用这一条判据，避免快捷键在某一侧退化成静默空实现。
  ReaderViewSettings withReadingModeToggled() {
    return copyWith(readingMode: readingMode == 'page' ? 'scroll' : 'page');
  }

  /// 按字段值比较，而不是对象身份。
  ///
  /// 排版测量缓存以本对象为键：父组件每次 `build` 都可能 `copyWith` 出内容完全
  /// 相同的新实例，身份比较会让 64 条视觉行缓存整批失效、每帧重跑 TextPainter。
  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ReaderViewSettings &&
        other.fontFamily == fontFamily &&
        other.fontSize == fontSize &&
        other.lineHeight == lineHeight &&
        other.paletteId == paletteId &&
        other.readingMode == readingMode &&
        other.immersiveMode == immersiveMode &&
        other.pageTurnMode == pageTurnMode &&
        other.volumeKeyPaging == volumeKeyPaging &&
        other.followBookTypesetting == followBookTypesetting &&
        other.mobileDefaults == mobileDefaults &&
        other.justify == justify &&
        other.marginPreset == marginPreset &&
        other.brightness == brightness &&
        other.warmth == warmth &&
        other.autoNight == autoNight;
  }

  @override
  int get hashCode => Object.hash(
    fontFamily,
    fontSize,
    lineHeight,
    paletteId,
    readingMode,
    immersiveMode,
    pageTurnMode,
    volumeKeyPaging,
    followBookTypesetting,
    mobileDefaults,
    justify,
    marginPreset,
    brightness,
    warmth,
    autoNight,
  );

  Map<String, dynamic> toJson() => {
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'paletteId': paletteId,
    'themeIndex': themeIndex,
    'readingMode': readingMode,
    'immersiveMode': immersiveMode,
    'pageTurnMode': pageTurnMode,
    'volumeKeyPaging': volumeKeyPaging,
    'followBookTypesetting': followBookTypesetting,
    'mobileDefaults': mobileDefaults,
    'justify': justify,
    'marginPreset': marginPreset,
    'brightness': brightness,
    'warmth': warmth,
    'autoNight': autoNight,
    'version': _settingsVersion,
  };

  factory ReaderViewSettings.fromJson(Map<String, dynamic> json) {
    final version = json['version'] as int? ?? 0;
    // 版本迁移：逐步升级旧版本数据到最新结构
    var migrated = Map<String, dynamic>.from(json);
    if (version < 1) {
      // v0 → v1：新增 immersiveMode 字段，使用默认值
      migrated['immersiveMode'] ??= false;
    }
    if (version < 3) {
      // v1/v2 → v3：pageTransition 重命名为 pageTurnMode，移除 scroll 值
      final oldTransition = migrated.remove('pageTransition') as String?;
      if (oldTransition != null && oldTransition != 'scroll') {
        migrated['pageTurnMode'] = oldTransition;
      }
      migrated.remove('pageTransition');
    }
    if (version < 4) {
      final legacyThemeIndex = migrated['themeIndex'] as int? ?? 2;
      migrated['paletteId'] = ReaderReadingPalette.idFromLegacyIndex(
        legacyThemeIndex,
      );
    }
    if (version < 5) {
      // v4 → v5：新增 volumeKeyPaging 字段，默认开启
      migrated['volumeKeyPaging'] ??= true;
    }
    if (version < 6) {
      // v5 → v6：新增 followBookTypesetting，默认不跟随原书
      migrated['followBookTypesetting'] ??= false;
    }
    if (version < 7) {
      // v6 → v7：新增 mobileDefaults 标记，旧偏好视为未套用移动壳层默认
      migrated['mobileDefaults'] ??= false;
    }
    if (version < 8) {
      // v7 → v8：新增对齐、页边距、亮度、护眼暖色与自动夜间字段
      migrated['justify'] ??= true;
      migrated['marginPreset'] ??= 'standard';
      migrated['brightness'] ??= 100;
      migrated['warmth'] ??= 0;
      migrated['autoNight'] ??= false;
    }

    final rawFontSize = (migrated['fontSize'] as num?)?.toDouble() ?? 18.0;
    final rawLineHeight = (migrated['lineHeight'] as num?)?.toDouble() ?? 1.8;
    final rawPaletteId = migrated['paletteId'] as String? ?? 'dark';
    final rawFontFamily = migrated['fontFamily'] as String? ?? 'serif';
    // 历史 `'system'` 与 `'sans'` 实际渲染同源，反序列化时保留合法 5 档并把 `'system'` 平滑映射到 `'sans'`。
    final normalizedFont = rawFontFamily == 'system' ? 'sans' : rawFontFamily;
    const allowedFonts = ['serif', 'sans', 'book', 'kai', 'mono'];
    const allowedTurnModes = ['slide', 'cover', 'fade'];
    const allowedMargins = ['narrow', 'standard', 'wide'];
    final rawTurnMode = migrated['pageTurnMode'] as String? ?? 'slide';
    final rawMargin = migrated['marginPreset'] as String? ?? 'standard';
    return ReaderViewSettings(
      fontFamily:
          allowedFonts.contains(normalizedFont) ? normalizedFont : 'serif',
      fontSize: rawFontSize.clamp(12.0, 32.0),
      lineHeight: rawLineHeight.clamp(1.0, 3.0),
      paletteId: ReaderReadingPalette.fromId(rawPaletteId).id,
      readingMode:
          supportsPageMode
              ? (migrated['readingMode'] as String? ?? 'scroll')
              : 'scroll',
      immersiveMode: migrated['immersiveMode'] as bool? ?? false,
      pageTurnMode:
          allowedTurnModes.contains(rawTurnMode) ? rawTurnMode : 'slide',
      volumeKeyPaging: migrated['volumeKeyPaging'] as bool? ?? true,
      followBookTypesetting:
          migrated['followBookTypesetting'] as bool? ?? false,
      mobileDefaults: migrated['mobileDefaults'] as bool? ?? false,
      justify: migrated['justify'] as bool? ?? false,
      marginPreset: allowedMargins.contains(rawMargin) ? rawMargin : 'standard',
      brightness: ((migrated['brightness'] as num?)?.round() ?? 100).clamp(
        30,
        100,
      ),
      warmth: ((migrated['warmth'] as num?)?.round() ?? 0).clamp(0, 60),
      autoNight: migrated['autoNight'] as bool? ?? false,
    );
  }

  static const _settingsVersion = 8;

  /// 段落首行缩进的字数：跟随原书且书表达过时按书的，否则用阅读器默认档。
  ///
  /// 测量与绘制都只能经由这里取缩进，两侧各算一份会让同一块按两种宽度折行。
  int firstLineIndentChars(ParagraphStyleSpec? bookStyle) {
    final expressed = bookStyle?.firstLineIndentChars;
    if (followBookTypesetting && expressed != null) return expressed;
    return defaultFirstLineIndentChars;
  }

  /// 首行缩进盒子的宽度（逻辑像素）。
  ///
  /// 缩进由定宽 WidgetSpan 表达，不再由全角空格的字宽决定：CJK 下两个字宽必须
  /// 量出来，而两端对齐会把行首空白折成零宽。测量侧的 textScale 与绘制侧继承的
  /// 环境缩放同源，两侧只能经由这里换算，各算一份会让同一块折出不同行数。
  double indentBoxWidth({
    required int indentChars,
    bool blockquote = false,
    double textScale = 1,
  }) {
    if (indentChars <= 0) {
      return 0;
    }
    return baseFontSize(blockquote: blockquote) * textScale * indentChars;
  }

  /// 「跟随书籍样式」打开时，本书在这一段表达过的行高倍率。
  ///
  /// 读者的行距设置不能被书顶掉，只能在读者的行距之上再乘这一份；开关关闭时
  /// 恒为 1，块级的 `lineHeightScale` 一寸都不参与。
  double lineHeightScaleFor(ParagraphStyleSpec? bookStyle) =>
      followBookTypesetting ? (bookStyle?.lineHeightScale ?? 1.0) : 1.0;

  /// 正文与引用块的有效基准字号（未叠加环境缩放）。
  double baseFontSize({bool blockquote = false}) =>
      blockquote ? fontSize + blockquoteFontDeltaPx : fontSize;

  /// 段落尾间距相对字号的倍率，0 表示这一块不加间距。
  ///
  /// 跟随原书时按两档书的表达取：`margin-bottom` 倍率、源文本空白行折出的留白，
  /// 同一处只花一份（取较大者，口径同解析期的 margin 折叠）；书的段距优先，因为这类书
  /// 就是靠段距分段，读者侧的 `<br><br>` 信号本来不该参与。两者都没有才回到阅读器档：
  /// 有 `<br><br>` 信号用默认倍率，否则 0，段落只靠首行缩进区分。
  ///
  /// 测量、装页与渲染三处都只能经由这里取值：各写一份时同一块会在两侧加上不同的间距，
  /// 页底与条目确定高度都按短了的那份算。
  double paragraphSpacingScaleFor({
    required ParagraphStyleSpec? bookStyle,
    required bool hasTrailingSpacing,
  }) {
    final expressed = bookStyle?.paragraphSpacingScale;
    final blankGap = _blankLineSpacingScale(bookStyle);
    if (followBookTypesetting) {
      if (expressed != null) {
        return blankGap > expressed ? blankGap : expressed;
      }
      if (blankGap > 0) return blankGap;
    }
    return hasTrailingSpacing ? defaultParagraphSpacingScale : 0.0;
  }

  /// 源文本空行折出的段距倍率：一行白算读者的一个行高，最多 [maxBlankLineGapLines] 行。
  ///
  /// 关掉开关恒为 0——默认档不因为一本书用不用空行分段而改变它看到的留白。
  double _blankLineSpacingScale(ParagraphStyleSpec? bookStyle) {
    if (!followBookTypesetting) return 0.0;
    final gapLines = bookStyle?.paragraphBlankGapLines ?? 0;
    if (gapLines <= 0) return 0.0;
    final capped =
        gapLines > maxBlankLineGapLines ? maxBlankLineGapLines : gapLines;
    return capped * lineHeight;
  }

  /// 段落对齐方式：受 justify 开关控制；跟随原书排版且书表达过时优先按原书。
  TextAlign paragraphAlign(ParagraphStyleSpec? bookStyle) {
    final expressed = bookStyle?.textAlign;
    if (followBookTypesetting && expressed != null) return expressed;
    return justify ? TextAlign.justify : TextAlign.start;
  }

  /// 引用块的对齐：只在跟随原书且书表达过时采纳，否则维持现状的起始对齐。
  ///
  /// 不能复用 [paragraphAlign]——正文默认两端对齐，引用块一直是起始对齐，
  /// 借用会把关掉开关的读者也改掉。null 交给 RenderParagraph 按文字方向取值。
  TextAlign? blockquoteAlign(ParagraphStyleSpec? bookStyle) {
    return followBookTypesetting ? bookStyle?.textAlign : null;
  }

  /// 标题的对齐：这本书在这个 `h*` 上写过（或从祖先继承到）才接管。
  ///
  /// 与 [blockquoteAlign] 同一口径：关掉开关时返回 null，条目仍按文字方向取起始侧，
  /// 版面一寸不动。居中是中文书页码标题最常见的版式，丢掉它等于开关对标题无效。
  TextAlign? headingAlign(TextAlign? bookAlign) {
    return followBookTypesetting ? bookAlign : null;
  }
}

class _SettingSection extends StatelessWidget {
  const _SettingSection({
    required this.settings,
    required this.child,
    this.label,
    this.value,
    this.hint,
    this.first = false,
    this.compact = false,
  });

  final ReaderViewSettings settings;
  final Widget child;
  final String? label;
  final String? value;

  /// 段名之下的一行作用域说明：只给"名字比实际作用域宽"的项用。
  final String? hint;

  /// 稿子 `.setting-section:first-of-type { border-top: 0 }`。
  final bool first;

  /// 紧凑内距模式：减少设置抽屉纵向留白，保持单屏高信息密度。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    return Container(
      decoration:
          first
              ? null
              : BoxDecoration(
                border: Border(top: BorderSide(color: colors.line)),
              ),
      padding:
          compact
              ? EdgeInsets.fromLTRB(0, first ? 4 : 10, 0, 12)
              : const EdgeInsets.fromLTRB(0, 14, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null)
            Padding(
              padding: EdgeInsets.only(
                bottom: hint == null ? (compact ? 8 : 11) : 3,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label!,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize:
                            colors.isDarkGlass
                                ? 13.5
                                : AppTypography.labelSmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (value != null)
                    Text(
                      value!,
                      style: TextStyle(
                        color: colors.accent,
                        fontSize:
                            colors.isDarkGlass
                                ? 12.5
                                : AppTypography.labelMicro,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
          if (hint != null)
            Padding(
              padding: EdgeInsets.only(bottom: compact ? 8 : 11),
              child: Text(
                hint!,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: colors.isDarkGlass ? 12 : AppTypography.labelMicro,
                  height: 1.35,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// 稿子 `.segmented`：3 内边距、3 间隙、r13 槽底（墨色 6%）；
/// 选项 38 高、r10、10px，选中面换成纸面并加 0 3 10 投影。
/// `.setting-grid .segmented button` 再收一档：padding 0 5、9px。
class _SampleSegmented extends StatelessWidget {
  const _SampleSegmented({
    required this.settings,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final ReaderViewSettings settings;
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.controlFill,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              child: _SegmentOption(
                label: labels[i],
                selected: i == selectedIndex,
                settings: settings,
                onTap: () => onChanged(i),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SegmentOption extends StatelessWidget {
  const _SegmentOption({
    required this.label,
    required this.selected,
    required this.settings,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ReaderViewSettings settings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: MotionToken.reduced(
            context,
            const Duration(milliseconds: 180),
          ),
          constraints: BoxConstraints(minHeight: colors.isDarkGlass ? 32 : 36),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? colors.controlActiveFill : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: selected ? Border.all(color: colors.line) : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? colors.onSurface : colors.onSurfaceVariant,
              fontSize: colors.isDarkGlass ? 12.5 : AppTypography.labelMicro,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// 稿子 `.range-control`：`32px 1fr 32px` 三列，两端是 13px 与 21px 衬线的大 A，
/// 中间滑杆取强调色；字号档位 16..26，默认 19。
class _FontSizeRange extends StatelessWidget {
  const _FontSizeRange({
    required this.settings,
    required this.value,
    required this.onChanged,
  });

  final ReaderViewSettings settings;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    // 原型字号范围 13..24px（历史存档允许更宽，拖动即落入标准范围）。
    final clamped = value.clamp(13.0, 24.0);
    return Row(
      children: [
        SizedBox(
          width: 32,
          child: Text(
            'A',
            textAlign: TextAlign.center,
            style: TextStyle(
              // 稿子 `.range-control > span` 两端都是衬线，只是 13 与 21 两档。
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              color: colors.onSurfaceVariant,
              fontSize: AppTypography.bodyMedium,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              activeTrackColor: colors.accent,
              inactiveTrackColor: colors.onSurface.withValues(alpha: 0.14),
              thumbColor: colors.accent,
              overlayColor: colors.accent.withValues(alpha: 0.18),
              activeTickMarkColor: Colors.transparent,
              inactiveTickMarkColor: Colors.transparent,
            ),
            child: AppSlider(
              key: const Key('readerFontSizeSlider'),
              value: clamped,
              min: 13,
              max: 24,
              divisions: 11,
              onChanged: onChanged,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 32,
          child: Text(
            'A',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              color: colors.onSurface,
              // 稿子 `.range-control strong` 就是 21px 衬线大 A。
              fontSize: 21, // ignore: font_size_whitelist
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// 字号 + 行距紧凑双行滑杆块（对齐原型 `.mr-slide` 紧凑密度）。
class _TypographySlidersBlock extends StatelessWidget {
  const _TypographySlidersBlock({
    required this.settings,
    required this.onSettingsChanged,
  });

  final ReaderViewSettings settings;
  final ValueChanged<ReaderViewSettings> onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final lineHeight = settings.lineHeight.clamp(1.3, 2.1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.readerFontSize,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '${settings.fontSize.round()}px',
              style: TextStyle(
                color: colors.accent,
                fontSize: AppTypography.labelMicro,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _FontSizeRange(
          settings: settings,
          value: settings.fontSize,
          onChanged: (v) => onSettingsChanged(settings.copyWith(fontSize: v)),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.readerLineHeight,
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              lineHeight.toStringAsFixed(2),
              style: TextStyle(
                color: colors.accent,
                fontSize: AppTypography.labelMicro,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            SizedBox(
              width: 28,
              child: Icon(
                Icons.format_line_spacing_rounded,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 15,
                  ),
                  activeTrackColor: colors.accent,
                  inactiveTrackColor: colors.onSurface.withValues(alpha: 0.14),
                  thumbColor: colors.accent,
                  overlayColor: colors.accent.withValues(alpha: 0.18),
                  activeTickMarkColor: Colors.transparent,
                  inactiveTickMarkColor: Colors.transparent,
                ),
                child: AppSlider(
                  value: lineHeight,
                  min: 1.3,
                  max: 2.1,
                  divisions: 16,
                  onChanged:
                      (v) => onSettingsChanged(
                        settings.copyWith(
                          lineHeight: double.parse(v.toStringAsFixed(2)),
                        ),
                      ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 28,
              child: Icon(
                Icons.format_line_spacing_rounded,
                size: 20,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 稿子 `.theme-dot`：色板占满等分格、48 高、r13、1px --line；选中换成 2px
/// 强调色描边并外加 3px 强调软底光环，格内一枚 16 的勾，标签 9px。
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.theme,
    required this.localizedName,
    required this.selected,
    required this.labelColor,
    required this.onTap,
  });

  final ReaderReadingPalette theme;
  final String localizedName;
  final bool selected;
  final Color labelColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: localizedName,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: MotionToken.reduced(
                context,
                const Duration(milliseconds: 180),
              ),
              height: 44,
              decoration: BoxDecoration(
                color: theme.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  // 稿子 `.theme-dot > span` 未选中用该档自己的 --line 描边，
                  // 色板是预览另一档纸面，不能借当前档的线色。
                  color: selected ? theme.accent : theme.line,
                  width: selected ? 2 : 1,
                ),
                boxShadow:
                    selected
                        ? [BoxShadow(color: theme.accentSoft, spreadRadius: 3)]
                        : null,
              ),
              child: Center(
                child: Text(
                  'Aa',
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.titleSmall,
                    fontWeight: FontWeight.w600,
                    color: selected ? theme.accent : theme.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              localizedName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: labelColor,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopSettingRow extends StatelessWidget {
  const _DesktopSettingRow({
    required this.colors,
    required this.label,
    required this.control,
  });

  final ReaderPanelColors colors;
  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 13.5, // ignore: font_size_whitelist
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          control,
        ],
      ),
    );
  }
}

class _DesktopSliderControl extends StatelessWidget {
  const _DesktopSliderControl({
    required this.colors,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
  });

  final ReaderPanelColors colors;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 205,
      child: Row(
        children: [
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: colors.accent,
                inactiveTrackColor: colors.onSurface.withValues(alpha: 0.16),
                thumbColor: colors.accent,
                overlayColor: colors.accent.withValues(alpha: 0.20),
                activeTickMarkColor: Colors.transparent,
                inactiveTickMarkColor: Colors.transparent,
              ),
              child: AppSlider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                divisions: divisions,
                onChanged: onChanged,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 38,
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 12.5, // ignore: font_size_whitelist
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 顶部实时排版预览卡片：固定高度防跳动，直接反映当前纸面色、字族、字号、行距与对齐。
class _TypographyPreviewCard extends StatelessWidget {
  const _TypographyPreviewCard({
    required this.settings,
    required this.fontLabel,
    required this.canReset,
    required this.onReset,
    this.previewText,
  });

  final ReaderViewSettings settings;
  final String fontLabel;
  final bool canReset;
  final VoidCallback onReset;
  final String? previewText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final sample =
        (previewText != null && previewText!.trim().isNotEmpty)
            ? previewText!.trim()
            : l10n.readerTypographyPreviewSample;
    final horizontalPad = switch (settings.marginPreset) {
      'narrow' => 12.0,
      'wide' => 24.0,
      _ => 18.0,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n.readerTypographyPreview,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$fontLabel · ${settings.fontSize.round()}px · ${settings.lineHeight.toStringAsFixed(2)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: AppTypography.labelMicro,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (canReset)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onReset,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.refresh_rounded,
                        size: 13,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        l10n.readerTypographyReset,
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.curve,
          height: 88,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: settings.surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: settings.lineColor),
          ),
          child: ClipRect(
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                sample,
                maxLines: 3,
                overflow: TextOverflow.fade,
                textAlign:
                    settings.justify ? TextAlign.justify : TextAlign.start,
                style: settings.bodyStyle,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 参照原型 `.mr-fonts.five` 的 5 档矩形样字卡片网格：宋体 / 黑体 / 书刊 / 楷体 / 等宽。
class _FontCardPicker extends StatelessWidget {
  const _FontCardPicker({required this.settings, required this.onSelected});

  final ReaderViewSettings settings;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final items = <(String, String, String)>[
      ('serif', isZh ? '永' : 'Aa', l10n.readerFontSerif),
      ('sans', isZh ? '永' : 'Aa', l10n.readerFontSans),
      ('book', isZh ? '书' : 'Aa', l10n.readerFontBook),
      ('kai', isZh ? '永' : 'Aa', l10n.readerFontKai),
      ('mono', 'Aa', l10n.readerFontMono),
    ];
    final activeKey =
        items.any((e) => e.$1 == settings.fontFamily)
            ? settings.fontFamily
            : 'sans';

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _FontCardOption(
              fontKey: items[i].$1,
              sample: items[i].$2,
              label: items[i].$3,
              selected: activeKey == items[i].$1,
              colors: colors,
              onTap: () => onSelected(items[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _FontCardOption extends StatelessWidget {
  const _FontCardOption({
    required this.fontKey,
    required this.sample,
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String fontKey;
  final String sample;
  final String label;
  final bool selected;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: MotionToken.reduced(
            context,
            const Duration(milliseconds: 180),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? colors.controlActiveFill : colors.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.accent : colors.line,
              width: selected ? 1.8 : 1,
            ),
            boxShadow:
                selected
                    ? [BoxShadow(color: colors.accentSoft, spreadRadius: 2)]
                    : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sample,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: ReaderViewSettings.fontFamilyForKey(fontKey),
                  fontFamilyFallback:
                      ReaderViewSettings.fontFamilyFallbackForKey(fontKey),
                  fontSize: 18, // ignore: font_size_whitelist
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                  color: selected ? colors.accent : colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? colors.accent : colors.onSurfaceVariant,
                  fontSize: AppTypography.labelNano,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 阅读设置面板与开关控件（从 ReaderViewSettings 模型文件拆出）。
class ReaderViewSettingsPanel extends StatelessWidget {
  const ReaderViewSettingsPanel({
    required this.settings,
    required this.onSettingsChanged,
    this.pageModeEnabled,
    this.mobile = false,
    this.isFullscreen = false,
    this.onToggleFullscreen,
    this.previewText,
    super.key,
  });

  final ReaderViewSettings settings;
  final ValueChanged<ReaderViewSettings> onSettingsChanged;
  final bool isFullscreen;
  final VoidCallback? onToggleFullscreen;

  /// 是否提供翻页模式；null 时跟随 [supportsPageMode]（Web 恒 false）。
  final bool? pageModeEnabled;

  /// 移动壳层：开关换成样例 .env-switch 胶囊，整行作为点按目标。
  /// 工位皮肤保持直角开关，两种形态不共用一套几何。
  final bool mobile;

  /// 当前阅读页面的纯文本摘录，用于顶部实时排版预览卡片；为空时回落至多语言示例句。
  final String? previewText;

  @override
  Widget build(BuildContext context) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final showPageMode = pageModeEnabled ?? supportsPageMode;
    final isWideViewport = MediaQuery.sizeOf(context).shortestSide >= 700;
    final showPageTurn =
        !colors.isDarkGlass &&
        (!mobile || isWideViewport) &&
        showPageMode &&
        settings.readingMode == 'page';
    final l10n = AppLocalizations.of(context);
    if (colors.isDarkGlass) {
      return _buildDesktopSettingsBody(context, l10n, colors, showPageMode);
    }
    final defaultFontSize = mobile ? 19.0 : 18.0;
    final defaultLineHeight = mobile ? 1.85 : 1.8;
    final isTypographyModified =
        settings.fontFamily != 'serif' ||
        (settings.fontSize - defaultFontSize).abs() > 0.1 ||
        (settings.lineHeight - defaultLineHeight).abs() > 0.02 ||
        settings.marginPreset != 'standard' ||
        !settings.justify;

    // 紧致分区顺序：实时排版预览 → 纸面主题（3 档）→ 字体（5 张矩形样字卡）→
    // 字号与行距 → 阅读模式与页边距 → 排版开关（两端对齐 / 音量键翻页），
    // 控制总高紧致不空洞，避免调字号或行距时抽屉跳动。
    final sections = <Widget>[
      _SettingSection(
        settings: settings,
        first: true,
        compact: true,
        child: _TypographyPreviewCard(
          settings: settings,
          previewText: previewText,
          fontLabel: _fontLabel(l10n, settings.fontFamily),
          canReset: isTypographyModified,
          onReset:
              () => onSettingsChanged(
                settings.copyWith(
                  fontFamily: 'serif',
                  fontSize: defaultFontSize,
                  lineHeight: defaultLineHeight,
                  marginPreset: 'standard',
                  justify: true,
                ),
              ),
        ),
      ),
      _buildThemeSection(context, l10n),
      _SettingSection(
        settings: settings,
        compact: true,
        label: l10n.readerFontFamily,
        value: _fontLabel(l10n, settings.fontFamily),
        child: _FontCardPicker(
          settings: settings,
          onSelected:
              (fontKey) =>
                  onSettingsChanged(settings.copyWith(fontFamily: fontKey)),
        ),
      ),
      _SettingSection(
        settings: settings,
        compact: true,
        child: _TypographySlidersBlock(
          settings: settings,
          onSettingsChanged: onSettingsChanged,
        ),
      ),
      if (showPageMode)
        _SettingSection(
          settings: settings,
          compact: true,
          label: l10n.readerReadingMode,
          value:
              settings.readingMode == 'scroll'
                  ? l10n.readerModeScroll
                  : l10n.readerModePage,
          child: _SampleSegmented(
            settings: settings,
            labels: [l10n.readerModePage, l10n.readerModeScroll],
            selectedIndex: settings.readingMode == 'scroll' ? 1 : 0,
            onChanged:
                (index) => onSettingsChanged(
                  settings.copyWith(
                    readingMode: index == 1 ? 'scroll' : 'page',
                  ),
                ),
          ),
        ),
      if (showPageTurn)
        _SettingSection(
          settings: settings,
          compact: true,
          label: l10n.readerPageTransition,
          child: _SampleSegmented(
            settings: settings,
            labels: [
              l10n.readerTransitionSlide,
              l10n.readerTransitionCover,
              l10n.readerTransitionFade,
            ],
            selectedIndex: const [
              'slide',
              'cover',
              'fade',
            ].indexOf(settings.pageTurnMode).clamp(0, 2),
            onChanged:
                (index) => onSettingsChanged(
                  settings.copyWith(
                    pageTurnMode: const ['slide', 'cover', 'fade'][index],
                  ),
                ),
          ),
        ),
      _SettingSection(
        settings: settings,
        compact: true,
        label: l10n.readerMarginLabel,
        child: _SampleSegmented(
          settings: settings,
          labels: [
            l10n.readerMarginNarrow,
            l10n.readerMarginStandard,
            l10n.readerMarginWide,
          ],
          selectedIndex: const [
            'narrow',
            'standard',
            'wide',
          ].indexOf(settings.marginPreset).clamp(0, 2),
          onChanged:
              (index) => onSettingsChanged(
                settings.copyWith(
                  marginPreset: const ['narrow', 'standard', 'wide'][index],
                ),
              ),
        ),
      ),
      if (!mobile) ...[
        _SettingSection(
          settings: settings,
          compact: true,
          label: l10n.readerBrightness,
          value: '${settings.brightness}%',
          child: AppSlider(
            value: settings.brightness.toDouble(),
            min: 30,
            max: 100,
            divisions: 70,
            onChanged:
                (v) =>
                    onSettingsChanged(settings.copyWith(brightness: v.round())),
          ),
        ),
        _SettingSection(
          settings: settings,
          compact: true,
          label: l10n.readerWarmth,
          value: '${settings.warmth}%',
          child: AppSlider(
            value: settings.warmth.toDouble(),
            min: 0,
            max: 60,
            divisions: 60,
            onChanged:
                (v) => onSettingsChanged(settings.copyWith(warmth: v.round())),
          ),
        ),
        _SettingSection(
          settings: settings,
          compact: true,
          label: l10n.readerAutoNight,
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              l10n.readerAutoNightHint,
              style: TextStyle(
                color: settings.onSurfaceVariantColor,
                fontSize: AppTypography.labelSmall,
              ),
            ),
            value: settings.autoNight,
            onChanged:
                (v) => onSettingsChanged(settings.copyWith(autoNight: v)),
          ),
        ),
      ],
      _SettingSection(
        settings: settings,
        compact: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildToggleRow(
              context,
              icon: Icons.format_align_justify_rounded,
              label: l10n.readerJustifyLabel,
              value: settings.justify,
              onChanged:
                  (v) => onSettingsChanged(settings.copyWith(justify: v)),
            ),
            if (PlatformCapabilities.current().supportsVolumeKeyPageTurn) ...[
              Divider(height: 1, color: colors.line),
              _buildVolumeKeyPagingRow(context, l10n),
            ],
          ],
        ),
      ),
      if (!mobile)
        _SettingSection(
          settings: settings,
          compact: true,
          label: l10n.readerFollowBookTypesetting,
          hint: l10n.readerFollowBookTypesettingHint,
          child: _buildFollowBookTypesettingRow(context, l10n),
        ),
    ];
    // 抽屉外壳由 ReaderAdaptivePanelFrame 画，这里只交滚动本体。
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        14 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: sections,
      ),
    );
  }

  /// 桌面端紧凑水平行 `.bt-row`（对齐样例 ReaderView.tsx:346-364）。
  Widget _buildDesktopSettingsBody(
    BuildContext context,
    AppLocalizations l10n,
    ReaderPanelColors colors,
    bool showPageMode,
  ) {
    final currentModeIndex =
        settings.readingMode == 'scroll'
            ? 2
            : settings.pageTurnMode == 'slide'
            ? 1
            : 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingSection(
            settings: settings,
            first: true,
            label: l10n.readerTheme,
            child: Row(
              children: List.generate(ReaderReadingPalette.values.length, (i) {
                final theme = ReaderReadingPalette.values[i];
                final selected = settings.themeIndex == i;
                final isLast = i == ReaderReadingPalette.values.length - 1;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: isLast ? 0 : 10),
                    child: _ThemeOption(
                      theme: theme,
                      localizedName: _themeName(l10n, i),
                      selected: selected,
                      labelColor:
                          selected ? colors.accent : colors.onSurfaceVariant,
                      onTap:
                          () => onSettingsChanged(
                            settings.copyWith(themeIndex: i),
                          ),
                    ),
                  ),
                );
              }),
            ),
          ),
          if (showPageMode)
            _DesktopSettingRow(
              colors: colors,
              label: l10n.readerReadingMode,
              control: SizedBox(
                width: 210,
                child: _SampleSegmented(
                  settings: settings,
                  labels: [
                    l10n.readerModeBook,
                    l10n.readerModeSwipe,
                    l10n.readerModeScroll,
                  ],
                  selectedIndex: currentModeIndex,
                  onChanged: (i) {
                    if (i == 2) {
                      onSettingsChanged(
                        settings.copyWith(readingMode: 'scroll'),
                      );
                    } else {
                      onSettingsChanged(
                        settings.copyWith(
                          readingMode: 'page',
                          pageTurnMode: i == 0 ? 'cover' : 'slide',
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerBrightness,
            control: _DesktopSliderControl(
              colors: colors,
              value: settings.brightness.toDouble(),
              min: 30,
              max: 100,
              divisions: 70,
              label: '${settings.brightness}%',
              onChanged:
                  (v) => onSettingsChanged(
                    settings.copyWith(brightness: v.round()),
                  ),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerWarmth,
            control: _DesktopSliderControl(
              colors: colors,
              value: settings.warmth.toDouble(),
              min: 0,
              max: 60,
              divisions: 60,
              label: '${settings.warmth}%',
              onChanged:
                  (v) =>
                      onSettingsChanged(settings.copyWith(warmth: v.round())),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerAutoNight,
            control: Switch.adaptive(
              value: settings.autoNight,
              activeTrackColor: colors.accent,
              onChanged:
                  (v) => onSettingsChanged(settings.copyWith(autoNight: v)),
            ),
          ),
          _SettingSection(
            settings: settings,
            compact: true,
            label: l10n.readerFontFamily,
            value: _fontLabel(l10n, settings.fontFamily),
            child: _FontCardPicker(
              settings: settings,
              onSelected:
                  (fontKey) =>
                      onSettingsChanged(settings.copyWith(fontFamily: fontKey)),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerFontSize,
            control: _DesktopSliderControl(
              colors: colors,
              value: settings.fontSize.clamp(14.0, 28.0),
              min: 14,
              max: 28,
              divisions: 14,
              label: '${settings.fontSize.round()}',
              onChanged:
                  (v) => onSettingsChanged(settings.copyWith(fontSize: v)),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerLineHeight,
            control: _DesktopSliderControl(
              colors: colors,
              value: settings.lineHeight.clamp(1.3, 2.2),
              min: 1.3,
              max: 2.2,
              divisions: 9,
              label: settings.lineHeight.toStringAsFixed(1),
              onChanged:
                  (v) => onSettingsChanged(
                    settings.copyWith(
                      lineHeight: double.parse(v.toStringAsFixed(1)),
                    ),
                  ),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerJustifyLabel,
            control: Switch.adaptive(
              value: settings.justify,
              activeTrackColor: colors.accent,
              onChanged:
                  (v) => onSettingsChanged(settings.copyWith(justify: v)),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerMarginLabel,
            control: SizedBox(
              width: 190,
              child: _SampleSegmented(
                settings: settings,
                labels: [
                  l10n.readerMarginNarrow,
                  l10n.readerMarginStandard,
                  l10n.readerMarginWide,
                ],
                selectedIndex: const [
                  'narrow',
                  'standard',
                  'wide',
                ].indexOf(settings.marginPreset).clamp(0, 2),
                onChanged:
                    (i) => onSettingsChanged(
                      settings.copyWith(
                        marginPreset: const ['narrow', 'standard', 'wide'][i],
                      ),
                    ),
              ),
            ),
          ),
          _DesktopSettingRow(
            colors: colors,
            label: l10n.readerFollowBookTypesetting,
            control: Switch.adaptive(
              value: settings.followBookTypesetting,
              activeTrackColor: colors.accent,
              onChanged:
                  (v) => onSettingsChanged(
                    settings.copyWith(followBookTypesetting: v),
                  ),
            ),
          ),
          if (onToggleFullscreen != null)
            _DesktopSettingRow(
              colors: colors,
              label: '${l10n.portalImmersiveModeEnter} (F11)',
              control: Switch.adaptive(
                value: isFullscreen,
                activeTrackColor: colors.accent,
                onChanged: (_) => onToggleFullscreen?.call(),
              ),
            ),
        ],
      ),
    );
  }

  static String _themeName(AppLocalizations l10n, int index) {
    // 严格对应 ReaderReadingPalette.values = [light, eyeCare, dark]。
    return switch (index) {
      0 => l10n.readerThemeLight,
      1 => l10n.readerThemeEyeCare,
      _ => l10n.readerThemeDark,
    };
  }

  static String _fontLabel(AppLocalizations l10n, String key) {
    return switch (key) {
      'serif' => l10n.readerFontSerif,
      'book' => l10n.readerFontBook,
      'kai' => l10n.readerFontKai,
      'mono' => l10n.readerFontMono,
      _ => l10n.readerFontSans,
    };
  }

  Widget _buildThemeSection(BuildContext context, AppLocalizations l10n) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    return _SettingSection(
      settings: settings,
      compact: true,
      label: l10n.readerTheme,
      child: Row(
        children: List.generate(ReaderReadingPalette.values.length, (i) {
          final theme = ReaderReadingPalette.values[i];
          final isLast = i == ReaderReadingPalette.values.length - 1;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: isLast ? 0 : 10),
              child: _ThemeOption(
                theme: theme,
                localizedName: _themeName(l10n, i),
                selected: settings.themeIndex == i,
                labelColor:
                    settings.themeIndex == i
                        ? colors.accent
                        : colors.onSurfaceVariant,
                onTap:
                    () => onSettingsChanged(settings.copyWith(themeIndex: i)),
              ),
            ),
          );
        }),
      ),
    );
  }

  /// 跟随原书排版开关：书的样式表与内联 `style` 参与层叠。
  Widget _buildFollowBookTypesettingRow(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    return _buildToggleRow(
      context,
      icon: Icons.format_size_rounded,
      label: l10n.readerFollowBookTypesetting,
      value: settings.followBookTypesetting,
      onChanged:
          (v) => onSettingsChanged(settings.copyWith(followBookTypesetting: v)),
    );
  }

  Widget _buildVolumeKeyPagingRow(BuildContext context, AppLocalizations l10n) {
    return _buildToggleRow(
      context,
      icon: Icons.volume_up_rounded,
      label: l10n.readerVolumeKeyPaging,
      value: settings.volumeKeyPaging,
      onChanged:
          (v) => onSettingsChanged(settings.copyWith(volumeKeyPaging: v)),
    );
  }

  /// 开关行：工位保持直角开关；移动壳层换成样例胶囊，并把整行做成点按目标
  /// （胶囊本体 34×20，低于次级控件触控下限）。
  Widget _buildToggleRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final children = <Widget>[
      Icon(icon, color: colors.onSurfaceVariant, size: 20),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: AppTypography.bodyMedium,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      _buildToggleSwitch(value, onChanged),
    ];
    if (!mobile) {
      return Row(children: children);
    }
    // excludeSemantics：行内胶囊自带 button+toggled 节点，不屏蔽会念两遍。
    return Semantics(
      button: true,
      toggled: value,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(children: children),
        ),
      ),
    );
  }

  Widget _buildToggleSwitch(bool value, ValueChanged<bool> onChanged) {
    return ReaderToggleSwitch(
      settings: settings,
      mobile: mobile,
      value: value,
      onChanged: onChanged,
    );
  }
}

/// 阅读设置里的开关：工位保持直角开关，移动壳层换成样例 .env-switch 胶囊。
///
/// 颜色全部来自阅读调色板（面板底与正文色由用户选的调色板决定），
/// 不跟全局极性表，否则浅色纸面 + 深色环境会配出看不见的旋钮。
class ReaderToggleSwitch extends StatelessWidget {
  const ReaderToggleSwitch({
    required this.settings,
    required this.mobile,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final ReaderViewSettings settings;
  final bool mobile;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    if (!mobile) {
      return WorkstationSwitch(value: value, onChanged: onChanged);
    }
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final lightPanel =
        !colors.isDarkGlass && settings.surfaceColor.computeLuminance() > 0.35;
    return MobilePillSwitch(
      value: value,
      onChanged: onChanged,
      trackOn: colors.accent,
      trackOff: colors.onSurface.withValues(alpha: 0.18),
      knobOn: Colors.white,
      knobOff: Colors.white,
      knobShadow: lightPanel ? _lightPanelKnobShadow : null,
    );
  }
}

/// 样例浅态 `.env-switch::after` 的旋钮投影：`0 1px 3px rgba(26,29,27,.25)`。
const List<BoxShadow> _lightPanelKnobShadow = [
  BoxShadow(
    color: ReaderSpaceColors.knobShadow,
    offset: Offset(0, 1),
    blurRadius: 3,
  ),
];

/// 稿子 `.setting-section`：上下 14/16 内边距，段间一条 --line 发丝线，首段不画。
/// 标签行 `.setting-label`：11/600 段名在左，强调色 10px 当前值在右，下沿 11 间隙。
