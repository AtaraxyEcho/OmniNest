import 'package:material_ui/material_ui.dart';

/// 桌面/Web 端排版令牌。
///
/// 对应样例 `desktop.css` 的 `--ui`（Inter）与 `--serif`（Newsreader），
/// 基准 14px / 行高 1.45 / 字距 -.003em。字号一律走本文件的常量，
/// 业务侧不写裸数字（font_size_lint 闸门）。
abstract final class DesktopType {
  static const String uiFamily = 'Inter';
  static const String serifFamily = 'Newsreader';
  static const String monoFamily = 'Consolas';

  /// 西文缺字时的中文回落，顺序对应样例 `desktop.css:5` 的 `--ui` 链。
  ///
  /// - `NotoSansSC` 是 pubspec 里登记的随包族名（不带空格），位置等同链中的
  ///   `Noto Sans SC`；写成带空格的名字会找不到随包字体。
  /// - CSS 末尾的 `system-ui` / `sans-serif` 是泛型关键字而不是家族名，Flutter
  ///   里登记它们不会命中任何字体；未命中时本就落到平台默认族，等价收尾。
  static const List<String> uiFallback = <String>[
    'Segoe UI Variable',
    'PingFang SC',
    'Microsoft YaHei UI',
    'NotoSansSC',
  ];

  /// 衬线回落，顺序对应样例 `desktop.css:6` 的 `--serif` 链（`serif` 泛型同上略去）。
  static const List<String> serifFallback = <String>[
    'Songti SC',
    'Source Han Serif SC',
    'NotoSerifSC',
    'Georgia',
  ];

  /// 等宽回落：对齐原型 `desktop.css:481` 的 `ui-monospace, Consolas, monospace`。
  static const List<String> monoFallback = <String>[
    'SF Mono',
    'NotoSansSC',
    'NotoSerifSC',
    'monospace',
  ];

  // ── 字号阶梯（样例实测值 + quiet.css 静谧排版档）───────────────────
  static const double sizeQuietMicro = 7.5;
  static const double sizeQuietLabel = 8.5;
  static const double sizeNano = 9;
  static const double sizeQuietSmall = 9.5;
  static const double sizeMicro = 10;
  static const double sizeEyebrow = 10.5;
  static const double sizeCaption = 11;
  static const double sizeCaptionPlus = 11.5;
  static const double sizeSmall = 12;
  static const double sizeSmallPlus = 12.5;
  static const double sizeBody = 13;
  static const double sizeBodyPlus = 13.5;
  static const double sizeBase = 14;
  static const double sizeMedium = 15;
  static const double sizeLarge = 16;
  static const double sizePanelTitle = 17;
  static const double sizeSubDisplay = 18;
  static const double sizeTitle = 20;
  static const double sizePosterTitle = 21;
  static const double sizeBrand = 21;
  static const double sizeDisplaySm = 22;
  static const double sizeQuietCardTitle = 23;
  static const double sizeSection = 24;
  static const double sizeQuietSection = 25;

  /// `.fx-crumb b`：文件页面包屑标题 26 衬线（`desktop.css:453`）。
  static const double sizeCrumb = 26;
  static const double sizeOtpDigit = 28;
  static const double sizeStat = 34;
  // `desktop.css:417` 的阅读 insight 与 `extra.css:220` 的管理台统计各有
  // 自己的字号，不能一律沿用首页 statValue。
  static const double sizeStatReader = 28;
  static const double sizeStatAdmin = 30;
  static const double sizeAboutHero = 30;
  static const double sizeDisplay = 34;
  static const double sizeAuthTitle = 40;
  static const double sizeSplash = 44;
  static const double sizeBigNum = 56;
  static const double sizeDisplayXlMin = 38;
  static const double sizeDisplayXlMax = 64;
  static const double sizeNpTrackTitleMin = 24;
  static const double sizeNpTrackTitleMax = 34;
  static const double sizeQuietHeroMin = 38;
  static const double sizeQuietHeroMax = 68;
  static const double sizeQuietWindowMin = 25;
  static const double sizeQuietWindowMax = 38;
  static const double sizePlacesHeroMin = 40;
  static const double sizePlacesHeroMax = 72;

  /// `.display.xl` 的 `clamp(38px, 4.2vw, 64px)`。
  static double displayXlSize(double viewportWidth) {
    return (viewportWidth * 0.042).clamp(sizeDisplayXlMin, sizeDisplayXlMax);
  }

  /// 桌面播放详情页右侧曲名标题字号：`clamp(24px, 2.2vw, 34px)`，克制留白让位给歌词舞台。
  static double npTrackTitleSize(double viewportWidth) {
    return (viewportWidth * 0.022).clamp(
      sizeNpTrackTitleMin,
      sizeNpTrackTitleMax,
    );
  }

  /// `.quiet-intro h1` 的 `clamp(38px, 4.6vw, 68px)`（`quiet.css:49`）。
  static double quietHeroSize(double viewportWidth) {
    return (viewportWidth * 0.046).clamp(sizeQuietHeroMin, sizeQuietHeroMax);
  }

  /// `.quiet-window-caption strong` 的 `clamp(25px, 2.6vw, 38px)`（`quiet.css:60`）。
  static double quietWindowTitleSize(double viewportWidth) {
    return (viewportWidth * 0.026).clamp(
      sizeQuietWindowMin,
      sizeQuietWindowMax,
    );
  }

  /// `.pl-copy h1` 的 `clamp(40px, 5vw, 72px)`（`polish.css:768`）。
  static double placesHeroSize(double viewportWidth) {
    return (viewportWidth * 0.05).clamp(sizePlacesHeroMin, sizePlacesHeroMax);
  }

  static double _em(double size, double em) => size * em;

  static TextStyle _ui(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w400,
    double? height,
    double tracking = -0.003,
    List<String>? fallback,
  }) {
    return TextStyle(
      fontFamily: uiFamily,
      fontFamilyFallback: fallback ?? uiFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height ?? 1.45,
      letterSpacing: _em(size, tracking),
    );
  }

  static TextStyle _serif(
    double size,
    Color color, {
    FontWeight weight = FontWeight.w400,
    double height = 1.05,
    double tracking = -0.02,
    FontStyle style = FontStyle.normal,
    bool opticalDisplay = false,
  }) {
    return TextStyle(
      fontFamily: serifFamily,
      fontFamilyFallback: serifFallback,
      fontSize: size,
      fontWeight: weight,
      fontStyle: style,
      color: color,
      height: height,
      letterSpacing: _em(size, tracking),
      fontVariations:
          opticalDisplay
              ? const <FontVariation>[FontVariation('opsz', 48)]
              : null,
    );
  }

  // ── 无衬线语义档 ────────────────────────────────────────────────────
  static TextStyle body(Color color) => _ui(sizeBase, color);
  static TextStyle bodyStrong(Color color) =>
      _ui(sizeBase, color, weight: FontWeight.w500);
  static TextStyle dense(Color color) => _ui(sizeBody, color);
  static TextStyle denseStrong(Color color) =>
      _ui(sizeBody, color, weight: FontWeight.w500);
  static TextStyle rowTitle(Color color) =>
      _ui(sizeBodyPlus, color, weight: FontWeight.w500);
  static TextStyle secondary(Color color) => _ui(sizeSmallPlus, color);
  static TextStyle caption(Color color) => _ui(sizeSmall, color);
  static TextStyle micro(Color color) => _ui(sizeCaption, color);
  static TextStyle nano(Color color) => _ui(sizeNano, color);
  static TextStyle medium(Color color) => _ui(sizeMedium, color);
  static TextStyle panelTitle(Color color) =>
      _ui(sizePanelTitle, color, weight: FontWeight.w600);
  static TextStyle cardTitle(Color color) =>
      _ui(sizeMedium, color, weight: FontWeight.w600, height: 1.35);

  /// Reader 封面标题：对应样例 `.book-cover b` 的衬线标题层级。
  static TextStyle coverTitle(Color color, {bool large = false}) =>
      _serif(large ? sizeDisplaySm : sizeLarge, color, height: 1.12);

  /// 文件页面包屑标题：衬线 26 / 字距 -.015em。
  static TextStyle crumbTitle(Color color) =>
      _serif(sizeCrumb, color, height: 1.2, tracking: -0.015);
  static TextStyle button(Color color) =>
      _ui(sizeBody, color, weight: FontWeight.w500, height: 1.2);
  static TextStyle buttonLarge(Color color) =>
      _ui(sizeBase, color, weight: FontWeight.w500, height: 1.2);

  /// `.tag` / `.chip`：11.5 / 500 胶囊（`desktop.css:62`）。
  static TextStyle chip(Color color) =>
      _ui(sizeCaptionPlus, color, weight: FontWeight.w500, height: 1.2);

  /// `.chip-btn`：12.5 / 400 的可点筛选胶囊（选中时由控件加粗至 w600）。
  static TextStyle chipButton(Color color) =>
      _ui(sizeSmallPlus, color, weight: FontWeight.w400, height: 1.2);

  /// `.sidebar .nav-item`：`quiet.css:30` 为 12px w500。
  static TextStyle navItem(Color color) =>
      _ui(sizeSmall, color, weight: FontWeight.w500, height: 1.2);

  /// `.sidebar .nav-item.sub`：`quiet.css:32` + `desktop.css:193` 为 11px w450。
  static TextStyle navSub(Color color) => _ui(
    sizeCaption,
    color,
    weight: FontWeight.w400,
    height: 1.2,
  ).copyWith(fontVariations: const [FontVariation('wght', 450)]);

  /// `.sidebar .nav-item kbd`：`desktop.css:192` 9.5px 键帽。
  static TextStyle kbdSmall(Color color) =>
      _ui(9.5, color, weight: FontWeight.w500, height: 1.2);

  /// `.sidebar .eyebrow` / `.nav-group::before`：`quiet.css:27, 34` 9px 宽字距。
  static TextStyle sidebarEyebrow(Color color) => _ui(
    sizeNano,
    color,
    weight: FontWeight.w400,
    height: 1.3,
    tracking: 0.16,
  );

  /// `.search-pill`：`quiet.css:21` 11px。
  static TextStyle searchPill(Color color) =>
      _ui(sizeCaption, color, weight: FontWeight.w400, height: 1.2);

  /// Quiet Home 眉标 / 链接 / 标签字号档（`quiet.css:48, 56-69, 162-177`）。
  static TextStyle quietEyebrow(Color color) => _ui(
    sizeQuietLabel,
    color,
    weight: FontWeight.w400,
    height: 1.3,
    tracking: 0.16,
  );

  static TextStyle quietLink(Color color) =>
      _ui(sizeMicro, color, weight: FontWeight.w500, height: 1.2);

  static TextStyle quietMicro(Color color) =>
      _ui(sizeMicro, color, weight: FontWeight.w400, height: 1.35);

  static TextStyle quietSmall(Color color) =>
      _ui(sizeQuietSmall, color, weight: FontWeight.w400, height: 1.35);

  static TextStyle quietCaption(Color color) =>
      _ui(sizeCaption, color, weight: FontWeight.w500, height: 1.3);

  static TextStyle link(Color color) =>
      _ui(sizeSmallPlus, color, weight: FontWeight.w500, height: 1.2);
  static TextStyle field(Color color) => _ui(sizeBase, color);
  static TextStyle fieldLabel(Color color) =>
      _ui(sizeSmall, color, weight: FontWeight.w500);

  /// `.sf-hint` / `.sf-err` / `.field .hint`：字段辅助行 11.5。
  static TextStyle fieldHint(Color color) => _ui(sizeCaptionPlus, color);

  /// `.eyebrow`：10.5 / 600 / +.14em / 大写由调用方处理。
  ///
  /// 样例没有给 `.eyebrow` 单独写行高，它继承根上的 1.45（`desktop.css:11`）。
  static TextStyle eyebrow(Color color) => _ui(
    sizeEyebrow,
    color,
    weight: FontWeight.w600,
    height: 1.45,
    tracking: 0.14,
  );

  /// 表头 `.t-head` / `.col`：11 / 600 / +.1em。
  static TextStyle tableHead(Color color) =>
      _ui(sizeCaption, color, weight: FontWeight.w600, tracking: 0.1);

  static TextStyle kbd(Color color) =>
      _ui(sizeEyebrow, color, weight: FontWeight.w500, height: 1.2);

  static TextStyle mono(Color color) => TextStyle(
    fontFamily: monoFamily,
    fontFamilyFallback: monoFallback,
    fontSize: sizeSmall,
    color: color,
    height: 1.6,
  );

  /// 时间/进度等等宽数字位。
  static TextStyle numeric(Color color) => _ui(
    sizeCaptionPlus,
    color,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  // ── 衬线展示档 ──────────────────────────────────────────────────────
  static TextStyle display(Color color) =>
      _serif(sizeDisplay, color, opticalDisplay: true);

  /// `.page-head h1`：`quiet.css:90` 字距收紧至 -.035em。
  static TextStyle pageTitle(Color color) =>
      _serif(sizeDisplay, color, tracking: -0.035, opticalDisplay: true);

  static TextStyle displaySm(Color color) =>
      _serif(sizeDisplaySm, color, tracking: -0.012, opticalDisplay: true);
  static TextStyle displayXl(Color color, double viewportWidth) => _serif(
    displayXlSize(viewportWidth),
    color,
    tracking: -0.028,
    opticalDisplay: true,
  );

  /// 桌面播放详情页右侧曲名标题：克制衬线标题，避免双行长歌名挤占歌词舞台。
  static TextStyle npTrackTitle(Color color, double viewportWidth) => _serif(
    npTrackTitleSize(viewportWidth),
    color,
    height: 1.16,
    tracking: -0.022,
    opticalDisplay: true,
  );

  /// `.quiet-intro h1`：`quiet.css:49-50` 细衬线大问候（支持斜体强调名）。
  static TextStyle quietHeroTitle(
    Color color,
    double viewportWidth, {
    FontStyle style = FontStyle.normal,
  }) => _serif(
    quietHeroSize(viewportWidth),
    color,
    weight: FontWeight.w300,
    height: 1.04,
    tracking: -0.045,
    style: style,
    opticalDisplay: true,
  );

  /// `.quiet-window-caption strong`：`quiet.css:60`。
  static TextStyle quietWindowTitle(Color color, double viewportWidth) =>
      _serif(
        quietWindowTitleSize(viewportWidth),
        color,
        height: 1.08,
        tracking: -0.03,
        opticalDisplay: true,
      );

  /// `.pl-copy h1`：`polish.css:768` 地点大标题。
  static TextStyle placesHeroTitle(Color color, double viewportWidth) => _serif(
    placesHeroSize(viewportWidth),
    color,
    height: 1.02,
    tracking: -0.03,
    opticalDisplay: true,
  );

  /// `.p-copy strong` / `.wc-copy strong`：21px 衬线海报标题（`desktop.css:261`）。
  static TextStyle posterTitle(Color color) =>
      _serif(sizePosterTitle, color, height: 1.15, tracking: -0.01);

  /// `.home .sect-head h2`：25px 衬线（`quiet.css:67`）。
  static TextStyle quietSectionTitle(Color color) =>
      _serif(sizeQuietSection, color, height: 1.35, tracking: -0.018);

  /// `.home .rc-copy h3`：23px 衬线（`quiet.css:83`）。
  static TextStyle quietCardTitle(Color color) =>
      _serif(sizeQuietCardTitle, color, height: 1.15, tracking: -0.015);

  /// `.qs-num` / `.qw-main b`：34px 轻衬线等宽数字（`quiet.css:172, 253`）。
  static TextStyle quietFigure(Color color, {bool compact = false}) => _serif(
    compact ? sizeStatAdmin : sizeStat,
    color,
    weight: FontWeight.w300,
    height: 1.0,
    tracking: -0.04,
    opticalDisplay: true,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  /// `.np-top strong`：17px 衬线专辑标题（`desktop.css:376`）。
  static TextStyle npTopTitle(Color color) =>
      _serif(sizePanelTitle, color, height: 1.2, tracking: -0.01);

  /// `.bp-chapters` 章节标题：18px 衬线。
  static TextStyle chapterRowTitle(Color color) =>
      _serif(sizeSubDisplay, color, height: 1.25, tracking: -0.01);

  /// `.otp input`：28px 衬线验证码格（`desktop.css:488`）。
  static TextStyle otpDigit(Color color) =>
      _serif(sizeOtpDigit, color, height: 1.1, tracking: 0);

  /// `.about-card h2`：30px 衬线品牌大标题（`Settings.tsx`）。
  static TextStyle aboutHeroTitle(Color color) =>
      _serif(sizeAboutHero, color, height: 1.1, tracking: -0.02);

  /// `.sect-head h2`：24 衬线 /-.015em。
  ///
  /// 它不带 `.display` 类，行高沿用根上的 1.45；把 1.05 的展示档行高套过来
  /// 会让区块标题与副标题挤在一起。
  static TextStyle sectionTitle(Color color) =>
      _serif(sizeSection, color, height: 1.45, tracking: -0.015);
  static TextStyle statValue(Color color) => _serif(
    sizeStat,
    color,
    height: 1.15,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static TextStyle readerStatValue(Color color) => _serif(
    sizeStatReader,
    color,
    height: 1.15,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static TextStyle adminStatValue(Color color) => _serif(
    sizeStatAdmin,
    color,
    height: 1.15,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  static TextStyle bigNum(Color color) => _serif(
    sizeBigNum,
    color,
    height: 1,
    tracking: -0.03,
    opticalDisplay: true,
  );

  /// `.brand b`：`quiet.css:20` 提升至 21px 衬线。
  static TextStyle brand(Color color) => _serif(
    sizeBrand,
    color,
    weight: FontWeight.w500,
    height: 1.1,
    tracking: -0.015,
  );

  /// 窄屏（<=700px）`.titlebar .brand b` 18px。
  static TextStyle brandCompact(Color color) => _serif(
    sizeSubDisplay,
    color,
    weight: FontWeight.w500,
    height: 1.1,
    tracking: -0.015,
  );

  /// `.auth-card h2` / `.sp-mark h1` 都带 `.display` 类：衬线 + `line-height:1.05`。
  static TextStyle authTitle(Color color) =>
      _serif(sizeAuthTitle, color, opticalDisplay: true);
  static TextStyle splashTitle(Color color) =>
      _serif(sizeSplash, color, opticalDisplay: true);
  static TextStyle quote(Color color) =>
      _serif(sizeLarge, color, height: 1.55, style: FontStyle.italic);
  static TextStyle chapter(Color color) =>
      _serif(sizeTitle, color, height: 1.2);

  /// `.bp-about` 正文说明：15px / 行高 1.65（`extra.css:200`）。
  static TextStyle detailProse(Color color) =>
      _ui(sizeMedium, color, height: 1.65);
}
