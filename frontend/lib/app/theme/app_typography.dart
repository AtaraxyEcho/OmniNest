import 'package:material_ui/material_ui.dart';

/// 全局排版 token。
///
/// 字号常量以 Photos 阶梯为基准定稿（11 值、三族：caption/body/title/
/// display），是业务字号与 Material `textTheme` 的唯一来源；内容语义
/// （时间戳、eyebrow 等）由业务组件表达，不进入字号命名。
abstract final class AppTypography {
  /// 全局西文字体（桌面端默认）。中文字符经 [fontFamilyFallback] 回落至中文字体渲染。
  static const String fontFamily = 'Inter';

  /// 移动端无衬线主字体（对齐移动端原型 DM Sans + Instrument Serif 排版体系）。
  static const String mobileFontFamily = 'DMSans';

  /// 全局字形回落链，承接西文字体缺失的中文与 CJK 标点。
  ///
  /// NotoSansSC 是 GB2312 子集；生僻人名/术语再回落到保留全量的
  /// NotoSerifSC，避免界面出现豆腐块。
  static const List<String> fontFamilyFallback = <String>[
    'NotoSansSC',
    'NotoSerifSC',
  ];

  /// 等宽场景（代码、链接、路径）统一使用系统等宽字体链，不再随包分发原型未引入的 JetBrainsMono。
  static const String monoFamily = 'Consolas';

  /// 等宽字体回落链：先匹配平台等宽，中文回落中文字体，末位回落系统 monospace。
  static const List<String> monoFamilyFallback = <String>[
    'SF Mono',
    'NotoSansSC',
    'NotoSerifSC',
    'monospace',
  ];

  /// 衬线展示字体（模块页头、Hero 标题），中文回落 Noto Serif SC。
  static const String serifFamily = 'InstrumentSerif';

  /// 衬线展示字体的中文回落链。
  static const List<String> serifFamilyFallback = <String>['NotoSerifSC'];

  // ── 字号语义 token（勿在业务代码写裸数字字号）──────────────────────

  /// Portal Hero 等巨字。
  static const double displayLarge = 48;

  /// 预留展示档。
  static const double displayMedium = 45;

  /// 特大页头。
  static const double displaySmall = 36;

  /// 模块页头（衬线伴生档）。
  static const double headlineLarge = 32;

  /// 区块页头 / 指标值。
  static const double headlineMedium = 28;

  /// 卡片区头 / 空态大字。
  static const double headlineSmall = 24;

  /// 托管段头标题档，对齐样例 `.section-title` 的 h2（21）。
  ///
  /// 介于 `titleLarge` 与 `headlineSmall` 之间，只服务托管空间内的小节标题，
  /// 不替换桌面既有标题档。
  static const double headlineSection = 21;

  /// 手机横屏登录卡标题，对齐原型紧凑态的 26px。
  static const double loginCompactTitle = 26;

  /// 平板竖屏登录卡标题，对齐原型宽卡片的 42px。
  static const double loginTabletTitle = 42;

  /// 平板横屏分栏登录标题，对齐原型右侧表单的 44px。
  static const double loginTabletLandscapeTitle = 44;

  /// 登录分栏左侧的环境标题缩放范围。
  static const double loginArtTitleMin = 38;
  static const double loginArtTitleMax = 56;

  /// 验证码格中的衬线数字，对齐原型 22px。
  static const double loginOtpDigit = 22;

  /// 登录次操作链接字号，对齐原型 13px。
  static const double loginSetupLabel = 13;

  /// 平板登录输入框字号，对齐原型 15px。
  static const double loginTabletInput = 15;

  /// 平板登录主按钮字号，对齐原型 15px。
  static const double loginTabletButton = 15;

  /// 平板横屏艺术区说明字号，对齐原型 15px。
  static const double loginArtDescription = 15;

  /// 宽平板迷你播放器曲名，对齐原型 15px。
  static const double miniPlayerTabletWideTitle = 15;

  /// 面板 / 弹窗标题。
  static const double titleLarge = 20;

  /// Photos Places 手机 Hero 城市名（原型 clamp(38px, 12vw, 54px)）。
  static double photosPlaceHeroPhoneTitle(double width) =>
      (width * 0.12).clamp(38.0, 54.0).toDouble();

  /// Photos Places 平板 Hero 城市名（原型 clamp(48px, 7vw, 68px)）。
  static double photosPlaceHeroTabletTitle(double width) =>
      (width * 0.07).clamp(48.0, 68.0).toDouble();

  /// 列表 / 卡片强调标题。
  static const double titleMedium = 16;

  /// 次级标题 / 小节标题。
  static const double titleSmall = 14;

  /// 列表项标题 / 正文。
  static const double bodyLarge = 14;

  /// 密集正文默认。
  static const double bodyMedium = 13;

  /// 副标题 / 描述。
  static const double bodySmall = 12;

  /// 沉浸舞台徽标等最小档辅助文字（对齐原型 `--fs-floor: 11px`）。
  static const double labelMicro = 11;

  /// 全局最小字号下限（对齐原型 `foundation.css --fs-floor: 11px`），禁止小于 11。
  static const double labelFloor = 11;

  /// 原最密档同步收拢至 11px 下限（对齐原型 `.eyebrow`/`.chip`/微标签）。
  static const double labelNano = 11;

  /// 顶栏滚出后显现的紧凑时钟（原型 `.home-compact strong` 34px）。
  static const double compactClock = 34;

  /// 四空间顶栏左上角无框衬线日期大数字（原型 `.top-pill .amb-daynum` 40px）。
  static const double ambientDayNum = 40;

  /// 内容空间页内随滚动滑走的副标题（原型 `.page-scroll-head small` 12.5px）。
  static const double pageScrollHeadSubtitle = 12.5;

  /// 设置与相册大分组标题（原型 `.m-head h2` / `.mph-day-head strong` 24px）。
  static const double sectionHeadingLarge = 24;

  /// eyebrow / 时间戳等辅助文字。
  static const double labelSmall = 11;

  /// 按钮等强调标签。
  static const double labelLarge = 14;

  /// 中等标签。
  static const double labelMedium = 12;

  /// 根据系统文字缩放设置缩放字号，确保可访问性。
  /// [base] 为设计稿字号，[context] 用于读取 MediaQuery.textScaler。
  static double scaled(BuildContext context, double base) {
    return MediaQuery.textScalerOf(context).scale(base);
  }

  /// 返回应用了系统缩放的 TextStyle 副本。
  static TextStyle scaledStyle(BuildContext context, TextStyle base) {
    return base.copyWith(fontSize: scaled(context, base.fontSize ?? 14));
  }
}
