import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/domain/appearance_accent.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_accent.dart';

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

/// [MobileEnvPalette] 的派生与插值运算。
extension MobileEnvPaletteOps on MobileEnvPalette {
  /// 浅态摄影档与强调色覆写用：只换需要偏离基准档的几项，其余沿用本实例。
  MobileEnvPalette withOverrides({
    Brightness? brightness,
    Color? stage,
    Color? stageSolid,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? groupLabelInk,
    Color? eyebrowInk,
    Color? ink40,
    Color? white52,
    Color? white46,
    Color? white43,
    Color? white70,
    Color? white78,
    Color? line13,
    Color? line10,
    Color? line07,
    Color? line09,
    Color? line15,
    Color? line25,
    Color? line12,
    Color? accent,
    Color? accentInk,
    Color? onAccent,
    Color? onAccentDeep,
    Color? statusWarning,
    Color? statusDanger,
    Color? segmentBg,
    Color? actionFill,
    Color? actionFillInk,
    Color? segmentActiveBg,
    Color? appearanceOptionBg,
    Color? appearanceOptionBorder,
    Color? appearanceOptionInk,
    Color? microLabelInk,
    Color? settingIconBg,
    Color? segmentActiveInk,
    Color? segmentBorder,
    Color? switchOn,
    Color? switchOff,
    Color? switchKnobOff,
    Color? switchKnobOn,
    Color? iconButtonGlass,
    Color? posterPlayBg,
    Color? posterPlayFg,
    Color? searchOverlayBg,
    Color? modalScrim,
    Color? surfaceGlass,
    Color? surfaceRaised,
    Color? surfaceTint,
    Color? elevShadow,
    Color? cardGlow,
    Color? pillGlow,
    Color? artworkGlow,
    Color? navGlass,
    Color? miniPlayer,
    Color? sheetSolid,
    Color? sheetGlow,
    Color? focusGradientStart,
    Color? focusGradientEnd,
    Color? sceneVeilTop,
    Color? sceneVeilBottom,
    Color? heroGlow,
    Color? featureHeroStart,
    Color? featureHeroEnd,
    Color? featureHeroLine,
    Color? featureHeroIconBg,
    Color? metricCell,
    Color? avatarBg,
    Color? avatarFg,
    Color? bookMiniBg,
    Color? bookMiniFg,
    Color? bookMiniSpine,
    Color? folderGlyph,
    Color? folderGlyphBg,
    Color? storageProgressFill,
    Color? storageCloud,
    Color? storageCloudBg,
    Color? readerCoverBg,
    Color? readerCoverSpine,
    Color? readerCoverFg,
    Color? selectionBar,
    Color? onSelectionBar,
    Color? buttonInk,
    Color? onButtonInk,
  }) {
    return MobileEnvPalette(
      brightness: brightness ?? this.brightness,
      stage: stage ?? this.stage,
      stageSolid: stageSolid ?? this.stageSolid,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkFaint: inkFaint ?? this.inkFaint,
      groupLabelInk: groupLabelInk ?? this.groupLabelInk,
      eyebrowInk: eyebrowInk ?? this.eyebrowInk,
      ink40: ink40 ?? this.ink40,
      white52: white52 ?? this.white52,
      white46: white46 ?? this.white46,
      white43: white43 ?? this.white43,
      white70: white70 ?? this.white70,
      white78: white78 ?? this.white78,
      line13: line13 ?? this.line13,
      line10: line10 ?? this.line10,
      line07: line07 ?? this.line07,
      line09: line09 ?? this.line09,
      line15: line15 ?? this.line15,
      line25: line25 ?? this.line25,
      line12: line12 ?? this.line12,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      onAccent: onAccent ?? this.onAccent,
      onAccentDeep: onAccentDeep ?? this.onAccentDeep,
      statusWarning: statusWarning ?? this.statusWarning,
      statusDanger: statusDanger ?? this.statusDanger,
      segmentBg: segmentBg ?? this.segmentBg,
      actionFill: actionFill ?? this.actionFill,
      actionFillInk: actionFillInk ?? this.actionFillInk,
      segmentActiveBg: segmentActiveBg ?? this.segmentActiveBg,
      appearanceOptionBg: appearanceOptionBg ?? this.appearanceOptionBg,
      appearanceOptionBorder:
          appearanceOptionBorder ?? this.appearanceOptionBorder,
      appearanceOptionInk: appearanceOptionInk ?? this.appearanceOptionInk,
      microLabelInk: microLabelInk ?? this.microLabelInk,
      settingIconBg: settingIconBg ?? this.settingIconBg,
      segmentActiveInk: segmentActiveInk ?? this.segmentActiveInk,
      segmentBorder: segmentBorder ?? this.segmentBorder,
      switchOn: switchOn ?? this.switchOn,
      switchOff: switchOff ?? this.switchOff,
      switchKnobOff: switchKnobOff ?? this.switchKnobOff,
      switchKnobOn: switchKnobOn ?? this.switchKnobOn,
      iconButtonGlass: iconButtonGlass ?? this.iconButtonGlass,
      posterPlayBg: posterPlayBg ?? this.posterPlayBg,
      posterPlayFg: posterPlayFg ?? this.posterPlayFg,
      searchOverlayBg: searchOverlayBg ?? this.searchOverlayBg,
      modalScrim: modalScrim ?? this.modalScrim,
      surfaceGlass: surfaceGlass ?? this.surfaceGlass,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceTint: surfaceTint ?? this.surfaceTint,
      elevShadow: elevShadow ?? this.elevShadow,
      cardGlow: cardGlow ?? this.cardGlow,
      pillGlow: pillGlow ?? this.pillGlow,
      artworkGlow: artworkGlow ?? this.artworkGlow,
      navGlass: navGlass ?? this.navGlass,
      miniPlayer: miniPlayer ?? this.miniPlayer,
      sheetSolid: sheetSolid ?? this.sheetSolid,
      sheetGlow: sheetGlow ?? this.sheetGlow,
      focusGradientStart: focusGradientStart ?? this.focusGradientStart,
      focusGradientEnd: focusGradientEnd ?? this.focusGradientEnd,
      sceneVeilTop: sceneVeilTop ?? this.sceneVeilTop,
      sceneVeilBottom: sceneVeilBottom ?? this.sceneVeilBottom,
      heroGlow: heroGlow ?? this.heroGlow,
      featureHeroStart: featureHeroStart ?? this.featureHeroStart,
      featureHeroEnd: featureHeroEnd ?? this.featureHeroEnd,
      featureHeroLine: featureHeroLine ?? this.featureHeroLine,
      featureHeroIconBg: featureHeroIconBg ?? this.featureHeroIconBg,
      metricCell: metricCell ?? this.metricCell,
      avatarBg: avatarBg ?? this.avatarBg,
      avatarFg: avatarFg ?? this.avatarFg,
      bookMiniBg: bookMiniBg ?? this.bookMiniBg,
      bookMiniFg: bookMiniFg ?? this.bookMiniFg,
      bookMiniSpine: bookMiniSpine ?? this.bookMiniSpine,
      folderGlyph: folderGlyph ?? this.folderGlyph,
      folderGlyphBg: folderGlyphBg ?? this.folderGlyphBg,
      storageProgressFill: storageProgressFill ?? this.storageProgressFill,
      storageCloud: storageCloud ?? this.storageCloud,
      storageCloudBg: storageCloudBg ?? this.storageCloudBg,
      readerCoverBg: readerCoverBg ?? this.readerCoverBg,
      readerCoverSpine: readerCoverSpine ?? this.readerCoverSpine,
      readerCoverFg: readerCoverFg ?? this.readerCoverFg,
      selectionBar: selectionBar ?? this.selectionBar,
      onSelectionBar: onSelectionBar ?? this.onSelectionBar,
      buttonInk: buttonInk ?? this.buttonInk,
      onButtonInk: onButtonInk ?? this.onButtonInk,
    );
  }
}

Color _lerpEnvColor(Color a, Color b, double t) => Color.lerp(a, b, t) ?? b;

/// 全量 84 色逐字段插值，配合 [AnimatedTheme] 实现明暗与强调色平滑过渡。
MobileEnvPalette _lerpMobileEnvPalette(
  MobileEnvPalette a,
  MobileEnvPalette? b,
  double t,
) {
  if (b == null || t <= 0.0) {
    return a;
  }
  if (t >= 1.0) {
    return b;
  }
  return MobileEnvPalette(
    brightness: t < 0.5 ? a.brightness : b.brightness,
    stage: _lerpEnvColor(a.stage, b.stage, t),
    stageSolid: _lerpEnvColor(a.stageSolid, b.stageSolid, t),
    ink: _lerpEnvColor(a.ink, b.ink, t),
    inkMuted: _lerpEnvColor(a.inkMuted, b.inkMuted, t),
    inkFaint: _lerpEnvColor(a.inkFaint, b.inkFaint, t),
    groupLabelInk: _lerpEnvColor(a.groupLabelInk, b.groupLabelInk, t),
    eyebrowInk: _lerpEnvColor(a.eyebrowInk, b.eyebrowInk, t),
    ink40: _lerpEnvColor(a.ink40, b.ink40, t),
    white52: _lerpEnvColor(a.white52, b.white52, t),
    white46: _lerpEnvColor(a.white46, b.white46, t),
    white43: _lerpEnvColor(a.white43, b.white43, t),
    white70: _lerpEnvColor(a.white70, b.white70, t),
    white78: _lerpEnvColor(a.white78, b.white78, t),
    line13: _lerpEnvColor(a.line13, b.line13, t),
    line10: _lerpEnvColor(a.line10, b.line10, t),
    line07: _lerpEnvColor(a.line07, b.line07, t),
    line09: _lerpEnvColor(a.line09, b.line09, t),
    line15: _lerpEnvColor(a.line15, b.line15, t),
    line25: _lerpEnvColor(a.line25, b.line25, t),
    line12: _lerpEnvColor(a.line12, b.line12, t),
    accent: _lerpEnvColor(a.accent, b.accent, t),
    accentInk: _lerpEnvColor(a.accentInk, b.accentInk, t),
    onAccent: _lerpEnvColor(a.onAccent, b.onAccent, t),
    onAccentDeep: _lerpEnvColor(a.onAccentDeep, b.onAccentDeep, t),
    statusWarning: _lerpEnvColor(a.statusWarning, b.statusWarning, t),
    statusDanger: _lerpEnvColor(a.statusDanger, b.statusDanger, t),
    segmentBg: _lerpEnvColor(a.segmentBg, b.segmentBg, t),
    actionFill: _lerpEnvColor(a.actionFill, b.actionFill, t),
    actionFillInk: _lerpEnvColor(a.actionFillInk, b.actionFillInk, t),
    segmentActiveBg: _lerpEnvColor(a.segmentActiveBg, b.segmentActiveBg, t),
    appearanceOptionBg: _lerpEnvColor(
      a.appearanceOptionBg,
      b.appearanceOptionBg,
      t,
    ),
    appearanceOptionBorder: _lerpEnvColor(
      a.appearanceOptionBorder,
      b.appearanceOptionBorder,
      t,
    ),
    appearanceOptionInk: _lerpEnvColor(
      a.appearanceOptionInk,
      b.appearanceOptionInk,
      t,
    ),
    microLabelInk: _lerpEnvColor(a.microLabelInk, b.microLabelInk, t),
    settingIconBg: _lerpEnvColor(a.settingIconBg, b.settingIconBg, t),
    segmentActiveInk: _lerpEnvColor(a.segmentActiveInk, b.segmentActiveInk, t),
    segmentBorder: _lerpEnvColor(a.segmentBorder, b.segmentBorder, t),
    switchOn: _lerpEnvColor(a.switchOn, b.switchOn, t),
    switchOff: _lerpEnvColor(a.switchOff, b.switchOff, t),
    switchKnobOff: _lerpEnvColor(a.switchKnobOff, b.switchKnobOff, t),
    switchKnobOn: _lerpEnvColor(a.switchKnobOn, b.switchKnobOn, t),
    iconButtonGlass: _lerpEnvColor(a.iconButtonGlass, b.iconButtonGlass, t),
    posterPlayBg: _lerpEnvColor(a.posterPlayBg, b.posterPlayBg, t),
    posterPlayFg: _lerpEnvColor(a.posterPlayFg, b.posterPlayFg, t),
    searchOverlayBg: _lerpEnvColor(a.searchOverlayBg, b.searchOverlayBg, t),
    modalScrim: _lerpEnvColor(a.modalScrim, b.modalScrim, t),
    surfaceGlass: _lerpEnvColor(a.surfaceGlass, b.surfaceGlass, t),
    surfaceRaised: _lerpEnvColor(a.surfaceRaised, b.surfaceRaised, t),
    surfaceTint: _lerpEnvColor(a.surfaceTint, b.surfaceTint, t),
    elevShadow: _lerpEnvColor(a.elevShadow, b.elevShadow, t),
    navGlass: _lerpEnvColor(a.navGlass, b.navGlass, t),
    miniPlayer: _lerpEnvColor(a.miniPlayer, b.miniPlayer, t),
    sheetSolid: _lerpEnvColor(a.sheetSolid, b.sheetSolid, t),
    sheetGlow: _lerpEnvColor(a.sheetGlow, b.sheetGlow, t),
    focusGradientStart: _lerpEnvColor(
      a.focusGradientStart,
      b.focusGradientStart,
      t,
    ),
    focusGradientEnd: _lerpEnvColor(a.focusGradientEnd, b.focusGradientEnd, t),
    sceneVeilTop: _lerpEnvColor(a.sceneVeilTop, b.sceneVeilTop, t),
    sceneVeilBottom: _lerpEnvColor(a.sceneVeilBottom, b.sceneVeilBottom, t),
    heroGlow: _lerpEnvColor(a.heroGlow, b.heroGlow, t),
    featureHeroStart: _lerpEnvColor(a.featureHeroStart, b.featureHeroStart, t),
    featureHeroEnd: _lerpEnvColor(a.featureHeroEnd, b.featureHeroEnd, t),
    featureHeroLine: _lerpEnvColor(a.featureHeroLine, b.featureHeroLine, t),
    featureHeroIconBg: _lerpEnvColor(
      a.featureHeroIconBg,
      b.featureHeroIconBg,
      t,
    ),
    metricCell: _lerpEnvColor(a.metricCell, b.metricCell, t),
    cardGlow: _lerpEnvColor(a.cardGlow, b.cardGlow, t),
    pillGlow: _lerpEnvColor(a.pillGlow, b.pillGlow, t),
    artworkGlow: _lerpEnvColor(a.artworkGlow, b.artworkGlow, t),
    avatarBg: _lerpEnvColor(a.avatarBg, b.avatarBg, t),
    avatarFg: _lerpEnvColor(a.avatarFg, b.avatarFg, t),
    bookMiniBg: _lerpEnvColor(a.bookMiniBg, b.bookMiniBg, t),
    bookMiniFg: _lerpEnvColor(a.bookMiniFg, b.bookMiniFg, t),
    bookMiniSpine: _lerpEnvColor(a.bookMiniSpine, b.bookMiniSpine, t),
    folderGlyph: _lerpEnvColor(a.folderGlyph, b.folderGlyph, t),
    folderGlyphBg: _lerpEnvColor(a.folderGlyphBg, b.folderGlyphBg, t),
    storageProgressFill: _lerpEnvColor(
      a.storageProgressFill,
      b.storageProgressFill,
      t,
    ),
    storageCloud: _lerpEnvColor(a.storageCloud, b.storageCloud, t),
    storageCloudBg: _lerpEnvColor(a.storageCloudBg, b.storageCloudBg, t),
    readerCoverBg: _lerpEnvColor(a.readerCoverBg, b.readerCoverBg, t),
    readerCoverSpine: _lerpEnvColor(a.readerCoverSpine, b.readerCoverSpine, t),
    readerCoverFg: _lerpEnvColor(a.readerCoverFg, b.readerCoverFg, t),
    selectionBar: _lerpEnvColor(a.selectionBar, b.selectionBar, t),
    onSelectionBar: _lerpEnvColor(a.onSelectionBar, b.onSelectionBar, t),
    buttonInk: _lerpEnvColor(a.buttonInk, b.buttonInk, t),
    onButtonInk: _lerpEnvColor(a.onButtonInk, b.onButtonInk, t),
  );
}

/// 原型 `src/mobile/surface.css` Pure-Neutral Apple/iOS Solid 双极性色板，
/// 以及 `src/mobile/glass.css:91-122` 浅色玻璃 + 暗壁纸透明水晶卡常量。
abstract final class MobileSurfaceTokens {
  static const Color crystalGlassTop = Color(0x2EFFFFFF);
  static const Color crystalGlassMid = Color(0x0FFFFFFF);
  static const Color crystalGlassBottom = Color(0x1CFFFFFF);
  static const Color crystalGlassBorder = Color(0x4DFFFFFF);
  static const Color crystalGlassFill = Color(0x24FFFFFF);
  static const Color crystalGlassInk = Color(0xFFFFFFFF);
  static const Color crystalGlassMuted = Color(0xD1FFFFFF);

  /// 常规分段控件选中滑块中性色（`glass.css:38-41` / `surface.css:24, 56`）。
  static const Color segSelectedDarkGlass = Color(0x33FFFFFF);
  static const Color segSelectedLightGlass = Color(0xEBFFFFFF);
  static const Color segSelectedDarkSolid = Color(0xFF323236);
  static const Color segSelectedLightSolid = Color(0xFFFFFFFF);

  /// 滚动顶栏与全屏浮层/抽屉的 G1 玻璃与 Solid 实底语义常量（`glass.css:26-32, 66-72` / `surface.css:18, 50`）。
  static const Color solidBarDark = Color(0xFF121214);
  static const Color solidBarLight = Color(0xFFF2F2F7);
  static const Color g3SheetDark = Color(0xBD141418);
  static const Color g3SheetLight = Color(0xDBF8F9FC);
  static const Color gOverlayDark = Color(0xD60E0F13);
  static const Color gOverlayLight = Color(0xE6F4F5F9);
  static const Color gHeaderDark = Color(0x8A101014);
  static const Color gHeaderLight = Color(0xA3F5F6FA);

  /// 浅色玻璃无壁纸中性空气感画布（`glass.css:154-158`）。
  static const Color lightAirTop = Color(0xFFFFFFFF);
  static const Color lightAirMid = Color(0xFFF1F3F7);
  static const Color lightAirBottom = Color(0xFFE5E9F0);
  static const Color lightAirGlow = Color(0x4DBAD0E8);
  static const Color lightAirGlowTransparent = Color(0x00BAD0E8);

  /// 实景照片上方文字可读性投影（`light.css:58-62`）。
  static const Color photoHeroTextShadow = Color(0x73000000);
}

const MobileEnvPalette _mobileDarkSolidPalette = MobileEnvPalette(
  brightness: Brightness.dark,
  stage: Color(0xFF0A0A0C),
  stageSolid: Color(0xFF0A0A0C),
  ink: Color(0xFFF5F5F7),
  inkMuted: Color(0xFF8E8E93),
  inkFaint: Color(0x9EF5F5F7),
  groupLabelInk: Color(0x8CF5F5F7),
  eyebrowInk: Color(0xFF8E8E93),
  ink40: Color(0x66F5F5F7),
  white52: Color(0x85FFFFFF),
  white46: Color(0x75FFFFFF),
  white43: Color(0x6EFFFFFF),
  white70: Color(0xB3FFFFFF),
  white78: Color(0xC7FFFFFF),
  line13: Color(0x1FFFFFFF),
  line10: Color(0x17FFFFFF),
  line07: Color(0x13FFFFFF),
  line09: Color(0x14FFFFFF),
  line15: Color(0x24FFFFFF),
  line25: Color(0x3DFFFFFF),
  line12: Color(0x1FFFFFFF),
  accent: Color(0xFFB8C4A6),
  accentInk: Color(0xFFB8C4A6),
  onAccent: Color(0xFF172014),
  onAccentDeep: Color(0xFF151C13),
  statusWarning: Color(0xFFE9BD7C),
  statusDanger: Color(0xFFE69696),
  segmentBg: Color(0xFF121214),
  actionFill: Color(0xFFB8C4A6),
  actionFillInk: Color(0xFF172014),
  segmentActiveBg: Color(0xFF323236),
  appearanceOptionBg: Color(0xFF242426),
  appearanceOptionBorder: Color(0x1FFFFFFF),
  appearanceOptionInk: Color(0xB3F5F5F7),
  microLabelInk: Color(0xFF8E8E93),
  settingIconBg: Color(0x1AB8C4A6),
  segmentActiveInk: Color(0xFFF5F5F7),
  segmentBorder: Color(0x14FFFFFF),
  switchOn: Color(0xFFB8C4A6),
  switchOff: Color(0xFF2C2C2E),
  switchKnobOff: Color(0xFFF5F5F7),
  switchKnobOn: Color(0xFFFFFFFF),
  iconButtonGlass: Color(0xFF2C2C2E),
  posterPlayBg: Color(0xFFF5F5F7),
  posterPlayFg: Color(0xFF111113),
  searchOverlayBg: Color(0xFF0A0A0C),
  modalScrim: Color(0x990A0A0C),
  surfaceGlass: Color(0xFF1C1C1E),
  surfaceRaised: Color(0xFF242426),
  surfaceTint: Color(0xFF2C2C2E),
  elevShadow: Color(0x59000000),
  cardGlow: Color(0x00000000),
  pillGlow: Color(0x00000000),
  artworkGlow: Color(0x33000000),
  navGlass: Color(0xFF161618),
  miniPlayer: Color(0xFF1C1C1F),
  sheetSolid: Color(0xFF1C1C1E),
  sheetGlow: Color(0x8C000000),
  focusGradientStart: Color(0xFF1C1C1E),
  focusGradientEnd: Color(0xFF1C1C1E),
  sceneVeilTop: Color(0x0D0A0A0C),
  sceneVeilBottom: Color(0xFF1C1C1E),
  heroGlow: Color(0x8A000000),
  featureHeroStart: Color(0xFF242426),
  featureHeroEnd: Color(0xFF1C1C1E),
  featureHeroLine: Color(0x1FFFFFFF),
  featureHeroIconBg: Color(0xFF2C2C2E),
  metricCell: Color(0xFF1C1C1E),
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
  buttonInk: Color(0xFFF5F5F7),
  onButtonInk: Color(0xFF111113),
);

const MobileEnvPalette _mobileLightSolidPalette = MobileEnvPalette(
  brightness: Brightness.light,
  stage: Color(0xFFF2F2F7),
  stageSolid: Color(0xFFF2F2F7),
  ink: Color(0xFF111113),
  inkMuted: Color(0xFF6C6C70),
  inkFaint: Color(0x9E111113),
  groupLabelInk: Color(0x9E111113),
  eyebrowInk: Color(0xFF4B633C),
  ink40: Color(0x66111113),
  white52: Color(0xB3111113),
  white46: Color(0xFF6C6C70),
  white43: Color(0x6E111113),
  white70: Color(0xB3111113),
  white78: Color(0xC7111113),
  line13: Color(0x17000000),
  line10: Color(0x14000000),
  line07: Color(0x0E000000),
  line09: Color(0x11000000),
  line15: Color(0x1C000000),
  line25: Color(0x33000000),
  line12: Color(0x16000000),
  accent: Color(0xFF4B633C),
  accentInk: Color(0xFF4B633C),
  onAccent: Color(0xFFFFFFFF),
  onAccentDeep: Color(0xFFFFFFFF),
  statusWarning: Color(0xFF7A5200),
  statusDanger: Color(0xFFBA1A1A),
  segmentBg: Color(0xFFE5E5EA),
  actionFill: Color(0xFF4B633C),
  actionFillInk: Color(0xFFFFFFFF),
  segmentActiveBg: Color(0xFFFFFFFF),
  appearanceOptionBg: Color(0xFFFFFFFF),
  appearanceOptionBorder: Color(0x11000000),
  appearanceOptionInk: Color(0xB8111113),
  microLabelInk: Color(0xFF6C6C70),
  settingIconBg: Color(0xFFE5E5EA),
  segmentActiveInk: Color(0xFF111113),
  segmentBorder: Color(0x0E000000),
  switchOn: Color(0xFF4B633C),
  switchOff: Color(0xFFD1D1D6),
  switchKnobOff: Color(0xFFFFFFFF),
  switchKnobOn: Color(0xFFFFFFFF),
  iconButtonGlass: Color(0xFFE5E5EA),
  posterPlayBg: Color(0xFFFFFFFF),
  posterPlayFg: Color(0xFF111113),
  searchOverlayBg: Color(0xFFF2F2F7),
  modalScrim: Color(0x47111113),
  surfaceGlass: Color(0xFFFFFFFF),
  surfaceRaised: Color(0xFFFFFFFF),
  surfaceTint: Color(0xFFE5E5EA),
  elevShadow: Color(0x14000000),
  cardGlow: Color(0x0A000000),
  pillGlow: Color(0x0A000000),
  artworkGlow: Color(0x14000000),
  navGlass: Color(0xFFFFFFFF),
  miniPlayer: Color(0xFFFFFFFF),
  sheetSolid: Color(0xFFF2F2F7),
  sheetGlow: Color(0x1F000000),
  focusGradientStart: Color(0xFFFFFFFF),
  focusGradientEnd: Color(0xFFFFFFFF),
  sceneVeilTop: Color(0x00F2F2F7),
  sceneVeilBottom: Color(0x99F2F2F7),
  heroGlow: Color(0x26000000),
  featureHeroStart: Color(0xFFFFFFFF),
  featureHeroEnd: Color(0xFFFFFFFF),
  featureHeroLine: Color(0x11000000),
  featureHeroIconBg: Color(0xFFE5E5EA),
  metricCell: Color(0xFFFFFFFF),
  avatarBg: Color(0xFFD6C0A9),
  avatarFg: Color(0xFF2C211A),
  bookMiniBg: Color(0xFFD8CFB5),
  bookMiniFg: Color(0xFF111113),
  bookMiniSpine: Color(0xFF948F7D),
  folderGlyph: Color(0xFF5B45C4),
  folderGlyphBg: Color(0xFFEBE7FB),
  storageProgressFill: Color(0xFF3B82D6),
  storageCloud: Color(0xFF1F5FB8),
  storageCloudBg: Color(0xFFE1EDFB),
  readerCoverBg: Color(0xFFD5CCAD),
  readerCoverSpine: Color(0xFF827D6C),
  readerCoverFg: Color(0xFF111113),
  selectionBar: Color(0xFF4B633C),
  onSelectionBar: Color(0xFFFFFFFF),
  buttonInk: Color(0xFFFFFFFF),
  onButtonInk: Color(0xFF111113),
);
