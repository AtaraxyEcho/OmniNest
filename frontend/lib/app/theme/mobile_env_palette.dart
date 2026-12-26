import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/domain/appearance_accent.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_accent.dart';

part 'mobile_env_palette_ops.dart';
part 'mobile_env_solid_palettes.dart';

/// 移动环境配色的两极性表。
///
/// [MobileEnvPalette.dark] 逐值等于 `MobileEnvColors`（环境基准不变，迁移期两处并存）；
/// [MobileEnvPalette.light] 是同一批角色的纸面同位物，一手数值取自
/// `UI Design/Refine Light Mode Design/src/light-theme.css` 的**最终生效层**。
///
/// 该文件按层叠加，后写覆盖前写，读中段会读到已被推翻的值：`--surface` 在
/// 986-1090 的语义段是 `rgba(250,252,246,.82)` 且 `.bottom-nav`/`.mini-player`/
/// `.glass-sheet` 一度归入该组，但 1493-1506 又把这三族整体改写成不透明纸面并
/// 显式 `backdrop-filter: none`。底栏、迷你播放条与各 sheet 的浅态因此是实底，
/// 只有 `.focus-feature`/`.music-hero` 停在 90% 半透。取值一律以
/// `tool/light_mode_sample_values.txt` 为准，不要按中段规则反推。
///
/// 取值规则只有两条，避免再自创换算：
/// ① 样例在最终生效层给了字面量的角色一律照抄（含 α 与色族——样例自己混用两族
///   中性色：语义段 token 是 `rgba(25,32,29,…)`/`#19201d`，机械段字面量是
///   `rgba(26,29,27,…)`/`#1a1d1b`，哪个选择器写的就是哪个，不顺手统一）；
/// ② 样例没点名的角色保留暗档 α，只换墨族到 token 族 `#19201d`。
/// 走②的都是一个角色服务多处调用点的共享档（`line07/09/10`、`white43/70`、
/// `ink40`，兼作分隔线填充与 `outlineVariant`），把某一个选择器的字面量套到
/// 全部调用点上属于新的自作主张。
/// 逐角色机器核对脚本见 docs/2026-10-09/008 §二（58 个可 1:1 定位的角色零差异）。
///
/// 角色约定（浅色分支的硬约束）：
/// - 填充与其上的文字必须成对使用（`buttonInk`/`onButtonInk`、`selectionBar`/`onSelectionBar`），
///   只翻其中一侧会得到"深底深字"；
/// - [accent] 只做填充，永远配 [onAccent] 深字；文字/图标/发丝线/细进度条用 [accentInk]，
///   因为薄荷绿在纸面上只有 1.34:1。
@immutable
class MobileEnvPalette extends ThemeExtension<MobileEnvPalette> {
  const MobileEnvPalette({
    required this.brightness,
    required this.stage,
    required this.stageSolid,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.groupLabelInk,
    required this.eyebrowInk,
    required this.ink40,
    required this.white52,
    required this.white46,
    required this.white43,
    required this.white70,
    required this.white78,
    required this.line13,
    required this.line10,
    required this.line07,
    required this.line09,
    required this.line15,
    required this.line25,
    required this.line12,
    required this.accent,
    required this.accentInk,
    required this.onAccent,
    required this.onAccentDeep,
    required this.statusWarning,
    required this.statusDanger,
    required this.segmentBg,
    required this.actionFill,
    required this.actionFillInk,
    required this.segmentActiveBg,
    required this.appearanceOptionBg,
    required this.appearanceOptionBorder,
    required this.appearanceOptionInk,
    required this.microLabelInk,
    required this.settingIconBg,
    required this.segmentActiveInk,
    required this.segmentBorder,
    required this.switchOn,
    required this.switchOff,
    required this.switchKnobOff,
    required this.switchKnobOn,
    required this.iconButtonGlass,
    required this.posterPlayBg,
    required this.posterPlayFg,
    required this.searchOverlayBg,
    required this.modalScrim,
    required this.surfaceGlass,
    required this.surfaceRaised,
    required this.surfaceTint,
    required this.elevShadow,
    required this.navGlass,
    required this.miniPlayer,
    required this.sheetSolid,
    required this.sheetGlow,
    required this.focusGradientStart,
    required this.focusGradientEnd,
    required this.sceneVeilTop,
    required this.sceneVeilBottom,
    required this.heroGlow,
    required this.featureHeroStart,
    required this.featureHeroEnd,
    required this.featureHeroLine,
    required this.featureHeroIconBg,
    required this.metricCell,
    required this.cardGlow,
    required this.pillGlow,
    required this.artworkGlow,
    required this.avatarBg,
    required this.avatarFg,
    required this.bookMiniBg,
    required this.bookMiniFg,
    required this.bookMiniSpine,
    required this.folderGlyph,
    required this.folderGlyphBg,
    required this.storageProgressFill,
    required this.storageCloud,
    required this.storageCloudBg,
    required this.readerCoverBg,
    required this.readerCoverSpine,
    required this.readerCoverFg,
    required this.selectionBar,
    required this.onSelectionBar,
    required this.buttonInk,
    required this.onButtonInk,
  });

  /// 该极性的明暗档，供第三方编辑器等需要 ThemeData.brightness 的场合使用。
  final Brightness brightness;
  final Color stage;

  /// 无壁纸时的实底舞台：暗态比 stage 提亮一档，避免玻璃卡片叠纯黑整体过暗；
  /// 浅态即纸面画布。必须由极性表给出，取根主题的容器色会在"暗极性 + 浅根主题"
  /// 下把内容底铺成白。
  final Color stageSolid;
  final Color ink;

  /// 次级说明文字。浅态取 `--muted` 的色相，但 α 从样例的 .62 提到 .639：
  /// 样例那一档压在浅纸上只有 4.34-4.47，六张承载面全都不过 AA，而 α 提 2 个
  /// 点在视觉上不可辨。暗态取主文字 75%（实测 ≥9.2）。
  /// 见 `mobile_env_palette_test` 的 α 偏离账目——事实表闸门只判 RGB 通道，
  /// 这类偏离不会被它抓到。
  final Color inkMuted;

  /// 眉标与小号标签文字。浅态按样例 `.eyebrow` 的字面量取 rgba(26,29,27,.72)，
  /// 比 [inkMuted] 更实一档；暗态仍是主文字里更淡的一档。
  final Color inkFaint;

  /// 分组眉标（样例 `.notif-group` / `.notif-group-label`）专用淡墨：
  /// 样例是暗 `rgba(246,246,242,.43)`、浅 `rgba(26,29,27,.58)`，实测两极性都只有
  /// 4.0 左右，压在实底面板上更低。α 各提到暗 .486 / 浅 .623 才过 AA 4.5，
  /// 幅度分别是 5.6 与 4.3 个百分点。同 [inkMuted]，属刻意的 α 偏离。
  final Color groupLabelInk;

  /// 眉标（样例 `.eyebrow`）专用墨：暗态是主墨 58% 的中性淡墨，浅态被第 4 层
  /// 整体翻成深青 `--accent-ink`。首页子树另取照片上的近白 82%。
  final Color eyebrowInk;
  final Color ink40;
  final Color white52;
  final Color white46;
  final Color white43;
  final Color white70;
  final Color white78;
  final Color line13;
  final Color line10;
  final Color line07;
  final Color line09;
  final Color line15;

  /// 强中性叠加：把手、加号舱描边这类需要明显可见的 25% 档。
  final Color line25;
  final Color line12;
  final Color accent;

  /// 强调色的"墨"用法：暗态仍是酸绿，浅态换成深青（`AppThemePalette.light.primary`）。
  final Color accentInk;
  final Color onAccent;
  final Color onAccentDeep;

  /// 状态丸/条件条的警示前景。样例把浅态这两档写成了与暗态**完全相同**的字面量
  /// （`light-theme.css:877-878`，机械反相段，语义段未再覆盖），压在纸面上实测只有
  /// 1.44-1.58:1，等于看不见。这里按 `inkMuted`、`groupLabelInk` 的同一先例做
  /// **有意的偏离**：浅态取 #7a5200（丸自身 12% 琥珀底上 5.73，桌面 token
  /// `warning #9A6700` 只有 4.03 不过线），暗态维持样例值（实测 8.81-10.92）。
  final Color statusWarning;

  /// 状态丸/条件条的危险前景。浅态取 #ba1a1a，与 `AppThemePalette.light.error`
  /// 同一档（丸自身 12% 红底上 5.35），暗态维持样例值（实测 6.71-8.32）。
  final Color statusDanger;
  final Color segmentBg;

  /// 主行动钮的填充与字色。样例的 CTA 族（`.login-enter`、`.accent-square-btn`、
  /// `.empty-action button`）两态都是强调色填充 + 深字，[buttonInk] 那一族
  /// （横幅里的实心钮）才按极性翻转填充与标签。
  final Color actionFill;
  final Color actionFillInk;

  /// 分段控件选中滑块：两态都用强调色填充，浅态即薄荷底深字。
  final Color segmentActiveBg;

  /// 设置页选项组（样例 `.appearance-options`）的容器底与描边。
  ///
  /// 与底部分段导航 [.segmented] 是样例里两个不同组件：分段是贴合内容的胶囊、
  /// 选项组是等分三列的网格，浅态两者底色恰好同值，暗态一个是深色实底、
  /// 一个是白 5% 的浅叠，不能共用一档。
  final Color appearanceOptionBg;
  final Color appearanceOptionBorder;

  /// 选项组未选中项的字色（样例 `.appearance-options button` 取 `--muted`
  /// 与浅态 `--text-secondary`，都比 [inkMuted] 更实一档）。
  final Color appearanceOptionInk;

  /// 微型标签档字色（7-10px 的指标格标签/明细、逐时时刻、预报行天况）。
  ///
  /// 样例这些格子写的是 `--muted`（浅态 rgba(23,35,30,.62)，实测压在指标格上
  /// 只有 4.68），在 7-8px 上整层发灰——设备截图上除了大数字几乎看不清。
  /// 这里改用样例**自己**的标签档 `--text-secondary`（浅态 .72，实测 6.06）：
  /// 浅层第 4 层已经把 `.poster small`/`.file-list small` 那一族小型标签
  /// 整体换成这个 token，天气抽屉只是没被列进那份清单，所以这是把样例的
  /// 既有意图补全，不是另造一档。暗态维持 `--muted`（.749，本来就够）。
  final Color microLabelInk;

  /// 设置行左侧图标舱（样例 `.notif-icon`）：暗态强调色 8% 的淡底，浅态是
  /// 薄荷 34%，不是把暗态的透明度套到浅态字色上。
  final Color settingIconBg;

  /// 分段控件选中段的字色：暗态是压在酸绿上的深墨 `#151c13`，浅态换成
  /// 压在近白胶囊上的深绿 `#17372c`，与 [onAccentDeep] 那一族不是同一档。
  final Color segmentActiveInk;

  /// 分段控件容器描边（样例 `.segmented` 的 `border`）。
  final Color segmentBorder;

  /// 开关轨道的开启色与旋钮色。浅态轨道换成薄荷、旋钮保持白色加一层淡投影，
  /// 与样例 `.env-switch.on` 与语义段的 `#fff` 一致。
  final Color switchOn;

  /// 开关轨道的关闭档（样例 `.env-switch` 底：暗态白 15%、浅态 rgba(26,29,27,.18)）。
  final Color switchOff;
  final Color switchKnobOff;
  final Color switchKnobOn;
  final Color iconButtonGlass;
  final Color posterPlayBg;
  final Color posterPlayFg;
  final Color searchOverlayBg;

  /// 模态遮罩：暗态是 45% 黑，浅态是 32% 的深绿黑——遮罩自身仍带一层模糊，
  /// 面板只压暗背景而不把整屏涂黑。
  final Color modalScrim;
  final Color surfaceGlass;
  final Color surfaceRaised;

  /// 低透明表面着色：列表行底、格内图标片。
  final Color surfaceTint;

  /// 抬升投影色。浅态只留一档淡影：玻璃面自身半透明，暗态那档投影透上来
  /// 会把纸面卡片染成灰板。
  final Color elevShadow;

  /// 首页续接卡的投影（样例 `.focus-feature` 暗态黑 20%、浅态 `rgba(26,29,27,.07)`）。
  final Color cardGlow;

  /// 底栏选中胶囊的投影（样例 `.segmented button.active` 暗态黑 18%、浅态 6%）。
  final Color pillGlow;

  /// 封面/相册类浮起卡的投影（样例 `.album > span` 暗态黑 22%、浅态 `rgba(26,29,27,.08)`）。
  final Color artworkGlow;
  final Color navGlass;

  /// 迷你播放条底：浅态与底栏同为不透明纸面 `#f2f5ee` 且样例显式
  /// `backdrop-filter: none`（见类注释的分层读法），暗态才与底栏同档玻璃。
  final Color miniPlayer;

  /// 贴底抽屉与覆盖层的底：浅态是样例 1504 行的不透明 `#f1f4ed`，暗态是深色实底。
  final Color sheetSolid;

  /// 贴底抽屉往上抛的那团阴影：暗态是 54% 黑，浅态换成极淡的绿相阴影，
  /// 否则纸面上方会挂一道黑灰。
  final Color sheetGlow;
  final Color focusGradientStart;
  final Color focusGradientEnd;

  /// 天气抽屉场景带的一层压色：暗态是 5% 到实底的渐变，浅态两端同值即平涂
  /// rgba(15,33,25,.14)（取样例第 4 层，不再是洗白渐变）。
  final Color sceneVeilTop;
  final Color sceneVeilBottom;

  /// 首页大时钟与眉标的一层光晕：暗态把字从亮照片里拉出来，浅态换成白色光晕，
  /// 否则深墨字压在照片上没有承载面。样例 `.time-block` 的 text-shadow。
  final Color heroGlow;

  /// 次级分区页身份块（样例 `.feature-hero`）：115° 渐变两端、描边与图标舱底。
  final Color featureHeroStart;
  final Color featureHeroEnd;
  final Color featureHeroLine;
  final Color featureHeroIconBg;

  /// 天气指标格单元格的表面（样例 `.weather-metrics>div`，比抽屉底更实一档）。
  final Color metricCell;
  final Color avatarBg;
  final Color avatarFg;
  final Color bookMiniBg;
  final Color bookMiniFg;
  final Color bookMiniSpine;
  final Color folderGlyph;
  final Color folderGlyphBg;
  final Color storageProgressFill;
  final Color storageCloud;
  final Color storageCloudBg;
  final Color readerCoverBg;
  final Color readerCoverSpine;
  final Color readerCoverFg;
  final Color selectionBar;
  final Color onSelectionBar;
  final Color buttonInk;
  final Color onButtonInk;

  /// 与 `MobileEnvColors` 逐值相同的环境基准。
  static const MobileEnvPalette dark = MobileEnvPalette(
    brightness: Brightness.dark,
    stage: Color(0xFF0B1110),
    // 对齐原型 `--bg-solid: #141a19`（冷静的深森林板岩底，供 Solid 模式与默认背景舞台使用）。
    stageSolid: Color(0xFF141A19),
    ink: Color(0xFFF6F6F2),
    inkMuted: Color(0xBFF6F6F2),
    inkFaint: Color(0x94F6F6F2),
    groupLabelInk: Color(0x7CF6F6F2),
    eyebrowInk: Color(0x94F6F6F2),
    ink40: Color(0x66F6F6F2),
    white52: Color(0x85FFFFFF),
    white46: Color(0x75FFFFFF),
    white43: Color(0x6EFFFFFF),
    white70: Color(0xB3FFFFFF),
    white78: Color(0xC7FFFFFF),
    line13: Color(0x21FFFFFF),
    line10: Color(0x1AFFFFFF),
    line07: Color(0x12FFFFFF),
    line09: Color(0x17FFFFFF),
    line15: Color(0x26FFFFFF),
    line25: Color(0x40FFFFFF),
    line12: Color(0x1FFFFFFF),
    accent: Color(0xFFB8C4A6),
    accentInk: Color(0xFFB8C4A6),
    onAccent: Color(0xFF172014),
    onAccentDeep: Color(0xFF151C13),
    statusWarning: Color(0xFFE9BD7C),
    statusDanger: Color(0xFFE69696),
    segmentBg: Color(0xB8141C1A),
    actionFill: Color(0xFFB8C4A6),
    actionFillInk: Color(0xFF172014),
    segmentActiveBg: Color(0xFFB8C4A6),
    appearanceOptionBg: Color(0x0DFFFFFF),
    appearanceOptionBorder: Color(0x21FFFFFF),
    appearanceOptionInk: Color(0x9EF6F6F2),
    microLabelInk: Color(0xBFF6F6F2),
    settingIconBg: Color(0x14B8C4A6),
    segmentActiveInk: Color(0xFF151C13),
    segmentBorder: Color(0x17FFFFFF),
    switchOn: Color(0xFFB8C4A6),
    // 暗值就是改动前那句 line15。
    switchOff: Color(0x26FFFFFF),
    switchKnobOff: Color(0xFFF6F6F2),
    switchKnobOn: Color(0xFFFFFFFF),
    iconButtonGlass: Color(0x52121817),
    posterPlayBg: Color(0xE6F9F9F4),
    posterPlayFg: Color(0xFF101513),
    searchOverlayBg: Color(0xF00A0F0E),
    modalScrim: Color(0x73000000),
    surfaceGlass: Color(0xB8121918),
    surfaceRaised: Color(0x8F111816),
    surfaceTint: Color(0x0BFFFFFF),
    elevShadow: Color(0x59000000),
    // 暗值就是改动前那句 Colors.black.withValues(alpha: 0.2 / 0.18)。
    cardGlow: Color(0x33000000),
    pillGlow: Color(0x2E000000),
    // 暗值就是改动前那句 Color(0x38444444)。
    artworkGlow: Color(0x38444444),
    navGlass: Color(0xC70E1413),
    miniPlayer: Color(0xE8121817),
    sheetSolid: Color(0xFF171E1C),
    sheetGlow: Color(0x8A000000),
    focusGradientStart: Color(0xC2101615),
    focusGradientEnd: Color(0x7D1B2421),
    sceneVeilTop: Color(0x0D080F0E),
    sceneVeilBottom: Color(0xFF17201E),
    // 暗值就是改动前那句字面量：Colors.black54 与 sheetSolid 的 95% 叠加。
    heroGlow: Color(0x87000000),
    featureHeroStart: Color(0x1AB8C4A6),
    featureHeroEnd: Color(0x09FFFFFF),
    featureHeroLine: Color(0x29B8C4A6),
    featureHeroIconBg: Color(0x17B8C4A6),
    metricCell: Color(0xF2171E1C),
    avatarBg: Color(0xFFD6C0A9),
    avatarFg: Color(0xFF2C211A),
    bookMiniBg: Color(0xFFD8CFB5),
    bookMiniFg: Color(0xFF27261F),
    bookMiniSpine: Color(0xFF948F7D),
    folderGlyph: Color(0xFF91BAF2),
    folderGlyphBg: Color(0x2B4C84D2),
    storageProgressFill: Color(0xFF8FB6EC),
    storageCloud: Color(0xFFB9D2FF),
    storageCloudBg: Color(0x295D8EE0),
    readerCoverBg: Color(0xFFD5CCAD),
    readerCoverSpine: Color(0xFF827D6C),
    readerCoverFg: Color(0xFF2C2C26),
    selectionBar: Color(0xFFB8C4A6),
    onSelectionBar: Color(0xFF162014),
    buttonInk: Color(0xFFF6F6F2),
    onButtonInk: Color(0xFF141A18),
  );

  /// 浅实例（对齐原型 `light.css`）：纯净纸白表面 + 深森绿墨色 + 柔和鼠尾草强调。
  static const MobileEnvPalette light = MobileEnvPalette(
    brightness: Brightness.light,
    stage: Color(0xFFF1F3EE),
    stageSolid: Color(0xFFF4F5F1),
    ink: Color(0xFF121814),
    inkMuted: Color(0xFF56625B),
    inkFaint: Color(0x9E121814),
    groupLabelInk: Color(0x9E121814),
    eyebrowInk: Color(0xFF4B633C),
    ink40: Color(0x66121814),
    white52: Color(0xB3121814),
    white46: Color(0xFF5A665F),
    white43: Color(0x6E121814),
    white70: Color(0xB3121814),
    white78: Color(0xC7121814),
    line13: Color(0x21121814),
    line10: Color(0x1A121814),
    line07: Color(0x12121814),
    line09: Color(0x17121814),
    line15: Color(0x26121814),
    line25: Color(0x40121814),
    line12: Color(0x1F121814),
    accent: Color(0xFF4B633C),
    accentInk: Color(0xFF4B633C),
    onAccent: Color(0xFFFFFFFF),
    onAccentDeep: Color(0xFFFFFFFF),
    statusWarning: Color(0xFF7A5200),
    statusDanger: Color(0xFFBA1A1A),
    segmentBg: Color(0x12121814),
    actionFill: Color(0xFF4B633C),
    actionFillInk: Color(0xFFFFFFFF),
    segmentActiveBg: Color(0xEBFFFFFF),
    appearanceOptionBg: Color(0xDBFFFFFF),
    appearanceOptionBorder: Color(0x12121814),
    appearanceOptionInk: Color(0xB8121814),
    microLabelInk: Color(0xFF56625B),
    settingIconBg: Color(0x1F4B633C),
    segmentActiveInk: Color(0xFF121814),
    segmentBorder: Color(0x12121814),
    switchOn: Color(0xFF4B633C),
    switchOff: Color(0xFFCDD3CC),
    switchKnobOff: Color(0xFFFFFFFF),
    switchKnobOn: Color(0xFFFFFFFF),
    iconButtonGlass: Color(0xE0FFFFFF),
    posterPlayBg: Color(0xFFFFFFFF),
    posterPlayFg: Color(0xFF121814),
    searchOverlayBg: Color(0xFFF4F5F1),
    modalScrim: Color(0x47121814),
    surfaceGlass: Color(0xDBFFFFFF),
    surfaceRaised: Color(0xDBFFFFFF),
    surfaceTint: Color(0x0D121814),
    elevShadow: Color(0x1F14201A),
    cardGlow: Color(0x2E121814),
    pillGlow: Color(0x0D121814),
    artworkGlow: Color(0x14121814),
    navGlass: Color(0x85FFFFFF),
    miniPlayer: Color(0x75FFFFFF),
    sheetSolid: Color(0xFFFBFBF8),
    sheetGlow: Color(0x1F121814),
    focusGradientStart: Color(0xDBFFFFFF),
    focusGradientEnd: Color(0xDBFFFFFF),
    sceneVeilTop: Color(0x00F4F5F1),
    sceneVeilBottom: Color(0x99F4F5F1),
    heroGlow: Color(0x2E121814),
    featureHeroStart: Color(0x1A4B633C),
    featureHeroEnd: Color(0x0A121814),
    featureHeroLine: Color(0x294B633C),
    featureHeroIconBg: Color(0x174B633C),
    metricCell: Color(0xFFFCFCF9),
    avatarBg: Color(0xFFD6C0A9),
    avatarFg: Color(0xFF2C211A),
    bookMiniBg: Color(0xFFD8CFB5),
    bookMiniFg: Color(0xFF121814),
    bookMiniSpine: Color(0xFF948F7D),
    folderGlyph: Color(0xFF5B45C4),
    folderGlyphBg: Color(0xFFEBE7FB),
    storageProgressFill: Color(0xFF3B82D6),
    storageCloud: Color(0xFF1F5FB8),
    storageCloudBg: Color(0xFFE1EDFB),
    readerCoverBg: Color(0xFFD5CCAD),
    readerCoverSpine: Color(0xFF827D6C),
    readerCoverFg: Color(0xFF121814),
    selectionBar: Color(0xFF4B633C),
    onSelectionBar: Color(0xFFFFFFFF),
    buttonInk: Color(0xFFFFFFFF),
    onButtonInk: Color(0xFF121814),
  );

  /// 浅态摄影档：新原型 `light.css` 下首页同样使用白纸卡片与深墨文字，
  /// 仅叠加照片本体的影像压暗遮罩（如相册拼贴与封面英雄区）在局部保持白字。
  static const MobileEnvPalette lightPhotographic = light;

  /// 纯中性 Apple/iOS Solid 双极性色板（对齐 `src/mobile/surface.css`）。
  static const MobileEnvPalette darkSolid = _mobileDarkSolidPalette;
  static const MobileEnvPalette lightSolid = _mobileLightSolidPalette;

  /// 按极性、强调色、材质模式与「是否摄影面」取表。
  static MobileEnvPalette resolveFor({
    required Brightness brightness,
    bool photographic = false,
    DesktopAccent accent = DesktopAccent.sage,
    bool solidSurface = false,
  }) {
    final base =
        solidSurface
            ? (brightness != Brightness.light ? darkSolid : lightSolid)
            : (brightness != Brightness.light
                ? dark
                : (photographic ? lightPhotographic : light));
    return applyMobileEnvAccent(base, accent, photographic: photographic);
  }

  static MobileEnvPalette resolve(
    Brightness brightness, {
    DesktopAccent accent = DesktopAccent.sage,
    bool solidSurface = false,
  }) => resolveFor(
    brightness: brightness,
    accent: accent,
    solidSurface: solidSurface,
  );

  /// 只认宿主显式注册的实例；未注册一律取暗基准。
  ///
  /// 不按亮度推断：桌面端与媒体托管页在浅色根主题下同样会读到 light，
  /// 而它们的字面量尚未接入极性表，翻转会留下浅底暗字的混合态。
  static MobileEnvPalette of(BuildContext context) =>
      Theme.of(context).extension<MobileEnvPalette>() ?? dark;

  @override
  MobileEnvPalette copyWith() => this;

  @override
  MobileEnvPalette lerp(covariant MobileEnvPalette? other, double t) =>
      _lerpMobileEnvPalette(this, other, t);
}

extension MobileEnvPaletteContext on BuildContext {
  /// 当前极性的环境配色表。
  MobileEnvPalette get env => MobileEnvPalette.of(this);
}

/// 注册极性表到主题，并把模态遮罩接到同一档。
///
/// `ThemeData.copyWith(extensions:)` 整体替换扩展集，因此必须带上既有扩展，
/// 否则模块调色板（Photos/Files/Reader 等）会被抹掉。
///
/// 遮罩必须在这里一起接：`showModalBottomSheet` 未显式传 `barrierColor` 时读的是
/// `bottomSheetTheme.modalBarrierColor`，再退到 `Colors.black54`（54% 纯黑）。
/// 全仓 32 处调用里有 29 处没传参，浅态因此比样例的 `rgba(19,24,21,.32)` 重一档半，
/// 且丢掉墨绿色相。桌面端不注册极性表，保持 Flutter 默认。
extension MobileEnvPaletteTheme on ThemeData {
  ThemeData withEnvPalette(MobileEnvPalette palette) {
    final isDark = palette.brightness == Brightness.dark;
    final isSolid = palette.surfaceGlass.a >= 0.99;
    final tooltipBg =
        isSolid
            ? palette.sheetSolid
            : palette.sheetSolid.withValues(alpha: isDark ? 0.88 : 0.92);
    return copyWith(
      extensions: [...extensions.values, palette],
      bottomSheetTheme: bottomSheetTheme.copyWith(
        modalBarrierColor: palette.modalScrim,
      ),
      tooltipTheme: TooltipThemeData(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        margin: const EdgeInsets.symmetric(horizontal: 12),
        verticalOffset: 12,
        waitDuration: const Duration(milliseconds: 450),
        decoration: BoxDecoration(
          color: tooltipBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.line10),
          boxShadow: [
            BoxShadow(
              color: palette.elevShadow.withValues(
                alpha:
                    isSolid ? (isDark ? 0.24 : 0.08) : (isDark ? 0.42 : 0.14),
              ),
              blurRadius: isSolid ? 10 : 18,
              spreadRadius: isSolid ? 0 : -4,
              offset: Offset(0, isSolid ? 4 : 6),
            ),
          ],
        ),
        textStyle: TextStyle(
          color: palette.ink,
          fontSize: AppTypography.labelSmall,
          height: 1.2,
        ),
      ),
    );
  }
}
