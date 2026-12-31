import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

export 'package:omninest/app/theme/desktop/desktop_control_surface.dart';

/// 桌面壳层与桌面页面消费的材质令牌。
///
/// 字段逐一对应样例 `desktop.css` 的 CSS 变量：`--bg/--panel/--raise*/
/// --line*/--text*/--accent/--warm/--veil`。以 ThemeExtension 承载，
/// 桌面之外的形态不注入本扩展，`of` 取不到时回落暗色基准，
/// 因此单独 pump 桌面组件的测试无需搭壳。
@immutable
class DesktopSkin extends ThemeExtension<DesktopSkin> {
  const DesktopSkin({
    required this.isDark,
    required this.bg,
    required this.bg2,
    required this.panel,
    required this.card,
    required this.panelSolid,
    required this.pop,
    required this.raise,
    required this.raise2,
    required this.raise3,
    required this.line,
    required this.line2,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.accentInk,
    required this.warm,
    required this.veil,
    required this.ambientOpacity,
    required this.shadow,
  });

  /// 桌面端强调色解析：消费 `quiet.css:135-138` 跨端统一四强调色板。
  static Color resolveAccent(DesktopAccent accent, {required bool isDark}) {
    return accent.resolve(isDark: isDark);
  }

  /// 桌面端强调色前景色解析（暗色每档专属深墨，亮色统一纯白）。
  static Color resolveAccentInk(DesktopAccent accent, {required bool isDark}) {
    return accent.resolveInk(isDark: isDark);
  }

  factory DesktopSkin.resolve({
    required bool isDark,
    required DesktopAccent accent,
  }) {
    final tint = resolveAccent(accent, isDark: isDark);
    final raiseBase =
        isDark ? DesktopPalette.raiseBaseDark : DesktopPalette.raiseBaseLight;
    final lineBase =
        isDark ? DesktopPalette.raiseBaseDark : DesktopPalette.lineBaseLight;
    final bg = isDark ? DesktopPalette.bgDark : DesktopPalette.bgLight;
    final panel =
        isDark ? DesktopPalette.panelBaseDark : DesktopPalette.panelBaseLight;
    final panelSolid =
        isDark ? DesktopPalette.panelSolidDark : DesktopPalette.panelSolidLight;
    return DesktopSkin(
      isDark: isDark,
      bg: bg,
      bg2: isDark ? DesktopPalette.bg2Dark : DesktopPalette.bg2Light,
      // quiet.css:3, 183：哑光面板底色（用于阅读卡、树栏、配置行等非 .card 表面）。
      panel: panel,
      // polish.css:660 & motion.css:98：深色主区卡片用 rgba(14,18,22,.58)，
      // 浅色统一为不透明纸白 var(--panel-solid)（#FDFCF9）。
      card:
          isDark
              ? DesktopPalette.cardBaseDark.withValues(alpha: 0.58)
              : panelSolid,
      panelSolid: panelSolid,
      pop: (isDark ? DesktopPalette.popBaseDark : DesktopPalette.popBaseLight)
          .withValues(alpha: isDark ? 0.97 : 0.92),
      raise: raiseBase.withValues(alpha: isDark ? 0.035 : 0.045),
      raise2: raiseBase.withValues(alpha: isDark ? 0.065 : 0.080),
      raise3:
          isDark
              ? Colors.white.withValues(alpha: 0.120)
              : raiseBase.withValues(alpha: 0.130),
      line: lineBase.withValues(alpha: isDark ? 0.085 : 0.180),
      line2: lineBase.withValues(alpha: isDark ? 0.170 : 0.320),
      text: isDark ? DesktopPalette.textDark : DesktopPalette.textLight,
      text2: isDark ? DesktopPalette.text2Dark : DesktopPalette.text2Light,
      text3: isDark ? DesktopPalette.text3Dark : DesktopPalette.text3Light,
      accent: tint,
      accentInk: resolveAccentInk(accent, isDark: isDark),
      warm: isDark ? DesktopPalette.warmDark : DesktopPalette.warmLight,
      veil: (isDark ? DesktopPalette.veilDark : DesktopPalette.veilLight)
          .withValues(alpha: isDark ? 0.72 : 0.80),
      ambientOpacity: isDark ? 1 : 0.55,
      shadow: [
        BoxShadow(
          color:
              isDark ? DesktopPalette.shadowDark : DesktopPalette.shadowLight,
          blurRadius: 60,
          offset: const Offset(0, 24),
          spreadRadius: isDark ? -18 : -20,
        ),
        BoxShadow(
          color:
              isDark
                  ? DesktopPalette.shadowSoftDark
                  : DesktopPalette.shadowSoftLight,
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  final bool isDark;
  final Color bg;
  final Color bg2;
  final Color panel;
  final Color card;
  final Color panelSolid;
  final Color pop;
  final Color raise;
  final Color raise2;
  final Color raise3;
  final Color line;
  final Color line2;
  final Color text;
  final Color text2;
  final Color text3;
  final Color accent;
  final Color accentInk;
  final Color warm;
  final Color veil;
  final double ambientOpacity;
  final List<BoxShadow> shadow;

  /// 标题栏与侧边栏的静谧底色（`motion.css:95` & `surface.css:15`：深浅均归位 `var(--bg)`）。
  Color get chrome => bg;

  /// 深色 → 浅色连续进度（0 = 深色、1 = 浅色），在 AnimatedTheme 插值期平滑变化。
  double get lightProgress =>
      ambientOpacity <= 0.55
          ? 1.0
          : ambientOpacity >= 1.0
          ? 0.0
          : ((1.0 - ambientOpacity) / 0.45).clamp(0.0, 1.0);

  /// 标题栏与侧边栏统一背景色（玻璃模式默认）。
  Color get shellChromeSurface => shellChromeSurfaceFor(solid: false);

  /// 按玻璃 / 实底表面模式与壁纸开关返回标题栏与侧边栏底色。
  ///
  /// 实底时深浅均不透明 `bg`；玻璃模式下深色为 `bg @ 38%`，浅色无壁纸保持不透明 `bg`、
  /// 开壁纸时使用 `bg @ 68%` 柔雾透底——因为桌面端已取消白纱遮罩，纯暗或上亮下暗
  /// 动态壁纸下 38% 浅灰会透黑导致深色导航字消失，68% 既保留壁纸流光又保证全栏可读。
  Color shellChromeSurfaceFor({
    required bool solid,
    bool backdropActive = true,
  }) {
    if (solid) {
      return chrome;
    }
    final darkGlass = bg.withValues(alpha: 0.38);
    final lightSurface = backdropActive ? bg.withValues(alpha: 0.68) : chrome;
    final t = lightProgress;
    if (t == 0.0) {
      return darkGlass;
    }
    if (t == 1.0) {
      return lightSurface;
    }
    return Color.lerp(darkGlass, lightSurface, t)!;
  }

  /// 当前强调色在暗底上的高明度对应色（保留用户所选色相，仅提升在暗动态壁纸上的可读性）。
  Color get brightAccent {
    if (isDark) {
      return accent;
    }
    if (accent == DesktopPalette.mistLight) {
      return DesktopPalette.mistDark;
    }
    if (accent == DesktopPalette.copperLight) {
      return DesktopPalette.copperDark;
    }
    if (accent == DesktopPalette.irisLight) {
      return DesktopPalette.irisDark;
    }
    return DesktopPalette.sageDark;
  }

  /// 当前强调色在亮底上的深饱和对应色（保留用户所选色相，用于深色主题叠亮壁纸时）。
  Color get deepAccent {
    if (!isDark) {
      return accent;
    }
    if (accent == DesktopPalette.mistDark) {
      return DesktopPalette.mistLight;
    }
    if (accent == DesktopPalette.copperDark) {
      return DesktopPalette.copperLight;
    }
    if (accent == DesktopPalette.irisDark) {
      return DesktopPalette.irisLight;
    }
    return DesktopPalette.sageLight;
  }

  /// 主区卡片底色：实底模式（`surface.css:20-21`）或无壁纸浅色模式（`motion.css:98`）均用不透明 `panelSolid`。
  Color cardSurfaceFor({required bool solid}) => solid ? panelSolid : card;

  /// 主区卡片容器装饰：对齐 `legible.css:112-118`，浅色 + 玻璃 + 壁纸启用时
  /// 使用半透水晶白玻璃渐变与 1px 高光边，不再退化成不透明实底白板。
  BoxDecoration cardDecorationFor({
    required bool solid,
    required bool backdropActive,
    required BorderRadius borderRadius,
  }) {
    if (!solid && !isDark && backdropActive) {
      return BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DesktopPalette.lightGlassCardTop,
            DesktopPalette.lightGlassCardBottom,
          ],
        ),
        borderRadius: borderRadius,
        border: Border.all(color: DesktopPalette.lightGlassCardBorder),
        boxShadow: const [
          BoxShadow(
            color: DesktopPalette.lightGlassCardShadow,
            blurRadius: 36,
            spreadRadius: -22,
            offset: Offset(0, 16),
          ),
        ],
      );
    }
    return BoxDecoration(
      color: cardSurfaceFor(solid: solid),
      borderRadius: borderRadius,
      border: Border.all(color: line),
    );
  }

  /// 浮动播放条玻璃表面色：深色 56% / 浅色 62% 透底磨砂（对齐 `glassbar.css` v2）。
  Color get playerBarSurface => playerBarSurfaceFor(solid: false);

  /// 按玻璃 / 实底表面模式与壁纸开关返回浮动播放条底色。
  ///
  /// 对齐 `surface.css:16`（实底不透明）、`motion.css:55`（无壁纸玻璃 88%）与 `glassbar.css:10,22`（开壁纸深 56%/浅 62%）。
  Color playerBarSurfaceFor({required bool solid, bool backdropActive = true}) {
    if (solid) {
      return panelSolid;
    }
    if (!backdropActive) {
      return panelSolid.withValues(alpha: 0.88);
    }
    final darkGlass = panelSolid.withValues(alpha: 0.56);
    final lightGlass = panelSolid.withValues(alpha: 0.62);
    final t = lightProgress;
    if (t == 0.0) {
      return darkGlass;
    }
    if (t == 1.0) {
      return lightGlass;
    }
    return Color.lerp(darkGlass, lightGlass, t)!;
  }

  /// 样例反复出现的 `color-mix(in oklab, var(--accent) N%, transparent)`。
  Color accentWash(double fraction) => accent.withValues(alpha: fraction);

  /// 语义色在深色/浅色下的可读档：浅底需要压深，直接沿用暗色值会发白。
  Color get ok =>
      isDark
          ? DesktopPalette.ok
          : Color.lerp(DesktopPalette.okSeed, DesktopPalette.textLight, 0.35)!;
  Color get warn =>
      isDark
          ? DesktopPalette.warn
          : Color.lerp(DesktopPalette.warn, DesktopPalette.textLight, 0.32)!;
  Color get bad =>
      isDark
          ? DesktopPalette.bad
          : Color.lerp(DesktopPalette.badSeed, DesktopPalette.textLight, 0.22)!;
  Color get info =>
      isDark
          ? DesktopPalette.info
          : Color.lerp(DesktopPalette.info, DesktopPalette.textLight, 0.34)!;
  Color get liked =>
      isDark
          ? DesktopPalette.liked
          : Color.lerp(DesktopPalette.liked, DesktopPalette.badSeed, 0.45)!;

  /// 沉浸舞台（播放器/查看器/阅读器）恒为暗底，文字不跟随主题极性。
  Color get onStage => DesktopPalette.onStage;
  Color onStageWash(double alpha) =>
      DesktopPalette.onStage.withValues(alpha: alpha);

  static DesktopSkin? maybeOf(BuildContext context) {
    return Theme.of(context).extension<DesktopSkin>();
  }

  static DesktopSkin of(BuildContext context) {
    return maybeOf(context) ??
        DesktopSkin.resolve(isDark: true, accent: DesktopAccent.sage);
  }

  @override
  DesktopSkin copyWith({
    bool? isDark,
    Color? bg,
    Color? bg2,
    Color? panel,
    Color? card,
    Color? panelSolid,
    Color? pop,
    Color? raise,
    Color? raise2,
    Color? raise3,
    Color? line,
    Color? line2,
    Color? text,
    Color? text2,
    Color? text3,
    Color? accent,
    Color? accentInk,
    Color? warm,
    Color? veil,
    double? ambientOpacity,
    List<BoxShadow>? shadow,
  }) {
    return DesktopSkin(
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      bg2: bg2 ?? this.bg2,
      panel: panel ?? this.panel,
      card: card ?? this.card,
      panelSolid: panelSolid ?? this.panelSolid,
      pop: pop ?? this.pop,
      raise: raise ?? this.raise,
      raise2: raise2 ?? this.raise2,
      raise3: raise3 ?? this.raise3,
      line: line ?? this.line,
      line2: line2 ?? this.line2,
      text: text ?? this.text,
      text2: text2 ?? this.text2,
      text3: text3 ?? this.text3,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      warm: warm ?? this.warm,
      veil: veil ?? this.veil,
      ambientOpacity: ambientOpacity ?? this.ambientOpacity,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  DesktopSkin lerp(ThemeExtension<DesktopSkin>? other, double t) {
    if (other is! DesktopSkin) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return DesktopSkin(
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: mix(bg, other.bg),
      bg2: mix(bg2, other.bg2),
      panel: mix(panel, other.panel),
      card: mix(card, other.card),
      panelSolid: mix(panelSolid, other.panelSolid),
      pop: mix(pop, other.pop),
      raise: mix(raise, other.raise),
      raise2: mix(raise2, other.raise2),
      raise3: mix(raise3, other.raise3),
      line: mix(line, other.line),
      line2: mix(line2, other.line2),
      text: mix(text, other.text),
      text2: mix(text2, other.text2),
      text3: mix(text3, other.text3),
      accent: mix(accent, other.accent),
      accentInk: mix(accentInk, other.accentInk),
      warm: mix(warm, other.warm),
      veil: mix(veil, other.veil),
      ambientOpacity:
          ambientOpacity + (other.ambientOpacity - ambientOpacity) * t,
      shadow: t < 0.5 ? shadow : other.shadow,
    );
  }
}

/// 桌面几何令牌，逐值取自样例终值（`quiet.css` + `polish.css` + `motion.css`）。
abstract final class DesktopMetrics {
  /// 2K（>=2200px）与 4K（>=2800px）向上缩放断点（`quiet.css:265, 282` / `playerctl.css:671, 681`）。
  static const double tier2kBreakpoint = 2200;
  static const double tier4kBreakpoint = 2800;

  /// `.titlebar` 高度（`quiet.css:18, 266, 284`：常规 62，2K 66，4K 70，窄屏 <=700 为 55）。
  static const double titleBarHeight = 62;
  static const double titleBar2kHeight = 66;
  static const double titleBar4kHeight = 70;
  static const double titleBarNarrowHeight = 55;

  /// 按当前窗口宽度解析标题栏高度。
  static double titleBarHeightFor(double width) {
    if (width <= 700) {
      return titleBarNarrowHeight;
    }
    if (width >= tier4kBreakpoint) {
      return titleBar4kHeight;
    }
    if (width >= tier2kBreakpoint) {
      return titleBar2kHeight;
    }
    return titleBarHeight;
  }

  /// `quiet.css:97`：窗口低于该宽度时标题栏改为 auto / 1fr / auto。
  static const double titleBarCompactBreakpoint = 1180;

  /// `.sidebar` 展开宽度 / 2K / 4K / 中档宽度 / 折叠宽度（`quiet.css:228-229, 247, 268, 286`）。
  static const double sidebarWidth = 204;
  static const double sidebar2kWidth = 228;
  static const double sidebar4kWidth = 248;
  static const double sidebarMediumWidth = 184;
  static const double sidebarSlimWidth = 68;
  static const double sidebarNarrowWidth = 62;

  /// 按当前窗口宽度解析展开态侧栏宽度。
  static double sidebarExpandedWidthFor(double width) {
    if (width >= tier4kBreakpoint) {
      return sidebar4kWidth;
    }
    if (width >= tier2kBreakpoint) {
      return sidebar2kWidth;
    }
    if (width <= titleBarCompactBreakpoint) {
      return sidebarMediumWidth;
    }
    return sidebarWidth;
  }

  /// `.dock.open` 宽度（strictly per prototype: 280 / 304 / 344 / 372）。
  static const double dockNarrowWidth = 280;
  static const double dockWidth = 304;
  static const double dock2kWidth = 344;
  static const double dock4kWidth = 372;

  static double dockWidthFor(double width) {
    if (width >= tier4kBreakpoint) return dock4kWidth;
    if (width >= tier2kBreakpoint) return dock2kWidth;
    if (width <= 1280) return dockNarrowWidth;
    return dockWidth;
  }

  /// 编辑感页面限宽梯级（`motion.css:138-156`：影视详情 1180/1380/1520，书籍 1080/1260/1380，设置 1120/1280/1360）。
  static double filmDetailMaxWidthFor(double width) {
    if (width >= tier4kBreakpoint) return 1520;
    if (width >= tier2kBreakpoint) return 1380;
    return 1180;
  }

  static double bookDetailMaxWidthFor(double width) {
    if (width >= tier4kBreakpoint) return 1380;
    if (width >= tier2kBreakpoint) return 1260;
    return 1080;
  }

  static double settingsMaxWidthFor(double width) {
    if (width >= tier4kBreakpoint) return 1360;
    if (width >= tier2kBreakpoint) return 1280;
    return 1120;
  }

  /// 管理控制台居中限宽梯级（避免 2K/4K 或全屏放大时卡片被拉成铺满全屏的稀疏长条）。
  static double adminMaxWidthFor(double width) {
    if (width >= tier4kBreakpoint) return 1520;
    if (width >= tier2kBreakpoint) return 1420;
    return 1320;
  }

  /// `.playerbar`（`playerctl.css:41-59, 671-711`）雕塑感 900×84 悬浮岛几何令牌。
  static const double playerBarHeight = 84;
  static const double playerBar2kHeight = 88;
  static const double playerBar4kHeight = 92;
  static const double playerBarNarrowHeight = 74;
  static const double playerBarMaxWidth = 900;
  static const double playerBar2kMaxWidth = 1020;
  static const double playerBar4kMaxWidth = 1100;
  static const double playerBarCompactMaxWidth = 860;
  static const double playerBarWideMargin = 20;
  static const double playerBarCompactMargin = 14;
  static const double playerBarCompactBreakpoint = 1020;
  static const double playerBarNarrowBreakpoint = 720;
  static const double playerBarVisualizerBreakpoint = 1360;
  static const double playerBarWideTrackWidth = 270;
  static const double playerBarCompactTrackWidth = 200;
  static const double playerBarNarrowTrackWidth = 150;
  static const double playerBarWideCenterMinWidth = 260;
  static const double playerBarCompactCenterMinWidth = 230;
  static const double playerBarNarrowCenterMinWidth = 180;
  static const double playerBarCenterMaxWidth = 400;
  static const double playerBar2kCenterMaxWidth = 460;
  static const double playerBar4kCenterMaxWidth = 500;
  static const double playerBarWideSectionGap = 16;
  static const double playerBarNarrowSectionGap = 10;
  static const double playerBarControlGap = 6;
  static const double playerBarSeekTimeWidth = 34;
  static const double playerBarSeekGap = 10;
  static const double playerBarSeekHeight = 16;
  static const double playerBarBottom = 16;
  static const double playerBar2kBottom = 20;
  static const double playerBar4kBottom = 24;

  /// `.root --pb-space`：所有页面为浮动播放条预留的底部空间（常规 116 / 2K 122 / 4K 130）。
  static const double playerBarClearance = 116;
  static const double playerBar2kClearance = 122;
  static const double playerBar4kClearance = 130;

  /// 按窗口宽度返回底部播放条留空高度（`quiet.css` / `playerctl.css:673,683`）。
  static double playerBarClearanceFor(double width) {
    if (width >= tier4kBreakpoint) {
      return playerBar4kClearance;
    }
    if (width >= tier2kBreakpoint) {
      return playerBar2kClearance;
    }
    return playerBarClearance;
  }

  /// 按窗口宽度返回底部播放条距窗口底边偏移。
  static double playerBarBottomFor(double width) {
    if (width <= 700) {
      return 12;
    }
    if (width >= tier4kBreakpoint) {
      return playerBar4kBottom;
    }
    if (width >= tier2kBreakpoint) {
      return playerBar2kBottom;
    }
    return playerBarBottom;
  }

  /// `.page` 最大宽度与上下内边距（`quiet.css:38, 141` & `motion.css:136-138`）。
  static const double pageMaxWidth = 1570;
  static const double pageMaxWidthSlim = 1706;
  static const double pageTopPadding = 28;
  static const double pageTopPaddingCompact = 16;
  static const double pageHorizontalMin = 24;
  static const double pageHorizontalMax = 58;
  static const double pageHeadSplitBreakpoint = 980;

  /// `.nav-item` 高度（`quiet.css:30, 32, 144`）。
  static const double navItemHeight = 39;
  static const double navItemHeightCompact = 33;
  static const double navItemSubHeight = 35;
  static const double navItemSubHeightCompact = 30;

  /// `.btn` / `.btn.lg` / `.seg` / `.chip-btn` / `.tb-btn` 统一高度阶梯。
  static const double buttonHeight = 36;
  static const double buttonLargeHeight = 42;
  static const double segHeight = 36;
  static const double segSmallHeight = 32;
  static const double chipHeight = 30;
  static const double iconButtonSize = 32;
  static const double iconButtonBigSize = 40;
  static const double iconButtonSmallSize = 24;

  /// `.field input` 与 `.sbox` 高度。
  static const double fieldHeight = 40;
  static const double searchBoxHeight = 36;

  /// 圆角档位（`polish.css:803` + `quiet.css` + `motion.css:55`）。
  static const double radiusNav = 6;
  static const double radiusSearchPill = 7;
  static const double radiusSmall = 8;
  static const double radiusSm = 10;
  static const double radius = 12;
  static const double radiusMd = 14;
  static const double radiusLarge = 18;
  static const double radiusButton = 10;
  static const double radiusButtonLarge = 12;
  static const double radiusSeg = 10;
  static const double radiusSegThumb = 7;
  static const double radiusIconButton = 9;
  static const double radiusIconButtonBig = 12;

  /// `.vtoggle button` 的内块圆角（`extra.css:454` 的 `7px`）。
  static const double radiusToggle = 7;
  static const double radiusCard = 18;
  static const double radiusHero = 24;
  static const double radiusDialog = 20;
  static const double radiusPop = 14;
  static const double radiusContextMenu = 12;
  static const double radiusPlayerBar = 22;
  static const double radiusPlayerBarNarrow = 20;

  /// 胶囊圆角：样例 `.chip-btn` / `.tag` / `.dotc` 一律 `99px`。
  static const double radiusPill = 99;

  /// 超胶囊：样例只在 `.dd-pill`、`.np-qpill`、`.nps-*`、`.sf-demo`、`.quiet-resume` 写 `999px`。
  static const double radiusCapsule = 999;

  /// 图标边长（样例 `<Icon size>` 的常用三档）。
  static const double iconSmall = 15;
  static const double iconMedium = 18;
  static const double iconLarge = 22;

  /// 描边宽度：样例统一 1px 发丝线，选中态 1.5px。
  static const double hairline = 1;
  static const double hairlineStrong = 1.5;

  /// `.rail` 卡片间距与 `.poster-grid` 网格间距。
  static const double railGap = 18;
  static const double gridGap = 22;

  /// `.sect` 区块下间距（常规 / 紧凑 / 首页静谧）。
  static const double sectionGap = 40;
  static const double sectionGapCompact = 28;
  static const double sectionGapQuiet = 32;
}

/// 桌面壳层（标题栏 / 侧边栏 / 详情坞）在壁纸通透玻璃态的统一视觉规范。
///
/// 逐条对应 `legible.css:276-420`：
/// - 玻璃开壁纸时采用 145° 水晶渐变（blur 12 / Dock 14），取消外侧未模糊 1px 接缝，
///   改用精致 `1px` 内嵌镜面高光边；
/// - 浅色模式自动根据壁纸明暗（`bd-ink="dark" | "light"`）切换深炭墨或纯白墨 + 柔影；
/// - 实底模式或无壁纸模式回退至 [DesktopSkin.chrome] + `skin.line`。
@immutable
class DesktopChromeGlassStyle {
  const DesktopChromeGlassStyle({
    required this.useGlass,
    required this.lightInkOnDarkBackdrop,
    required this.blur,
    required this.saturation,
    required this.gradient,
    required this.solidColor,
    required this.edgeLine,
    required this.text,
    required this.text2,
    required this.text3,
    required this.raise,
    required this.raise2,
    required this.line,
    required this.line2,
    required this.accent,
    required this.activeItemGradient,
    required this.activeItemBorder,
    required this.activeItemForeground,
    required this.searchBg,
    required this.searchBorder,
    required this.searchText,
  });

  final bool useGlass;
  final bool lightInkOnDarkBackdrop;
  final double blur;
  final double saturation;
  final LinearGradient? gradient;
  final Color? solidColor;
  final Color edgeLine;
  final Color text;
  final Color text2;
  final Color text3;
  final Color raise;
  final Color raise2;
  final Color line;
  final Color line2;
  final Color accent;
  final LinearGradient? activeItemGradient;
  final Color? activeItemBorder;
  final Color activeItemForeground;
  final Color searchBg;
  final Color searchBorder;
  final Color searchText;

  factory DesktopChromeGlassStyle.resolve(
    BuildContext context, {
    required bool solidSurface,
    required bool backdropActive,
    bool isDock = false,
  }) {
    final skin = DesktopSkin.of(context);
    if (solidSurface) {
      return DesktopChromeGlassStyle(
        useGlass: false,
        lightInkOnDarkBackdrop: false,
        blur: 0,
        saturation: 1,
        gradient: null,
        solidColor: skin.chrome,
        edgeLine: skin.line,
        text: skin.text,
        text2: skin.text2,
        text3: skin.text3,
        raise: skin.raise,
        raise2: skin.raise2,
        line: skin.line,
        line2: skin.line2,
        accent: skin.accent,
        activeItemGradient: null,
        activeItemBorder: null,
        activeItemForeground: skin.accent,
        searchBg: skin.raise,
        searchBorder: skin.line,
        searchText: skin.text3,
      );
    }

    final blur = isDock ? 14.0 : 12.0;
    if (!backdropActive) {
      // 无壁纸时沿用 `quiet.css:17,24` 与 `motion.css:91-94` 不透明实底 var(--bg)，零多余模糊。
      return DesktopChromeGlassStyle(
        useGlass: false,
        lightInkOnDarkBackdrop: false,
        blur: 0,
        saturation: 1,
        gradient: null,
        solidColor: skin.bg,
        edgeLine: skin.line,
        text: skin.text,
        text2: skin.text2,
        text3: skin.text3,
        raise: skin.raise,
        raise2: skin.raise2,
        line: skin.line,
        line2: skin.line2,
        accent: skin.accent,
        activeItemGradient: null,
        activeItemBorder: null,
        activeItemForeground: skin.accent,
        searchBg: skin.raise,
        searchBorder: skin.line,
        searchText: skin.text3,
      );
    }
    if (skin.isDark) {
      // Dark Glass over ANY wallpaper (`legible.css:376-413`)
      // saturation=1.0 跳过 ImageFilter.compose 第二层离屏 Pass，
      // 让顶栏与侧栏在同组 BackdropGroup 内折叠为单 Pass 模糊。
      return DesktopChromeGlassStyle(
        useGlass: true,
        lightInkOnDarkBackdrop: true,
        blur: blur,
        saturation: 1.0,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors:
              isDock
                  ? const [Color(0x5C10141A), Color(0x70080B10)]
                  : const [Color(0x570E1218), Color(0x6B080B10)],
        ),
        solidColor: null,
        edgeLine: Colors.white.withValues(alpha: isDock ? 0.12 : 0.14),
        text: const Color(0xFFF3F5F2),
        text2: const Color(0xDBF3F5F2),
        text3: const Color(0xA3F3F5F2),
        raise: Colors.white.withValues(alpha: 0.07),
        raise2: Colors.white.withValues(alpha: 0.12),
        line: Colors.white.withValues(alpha: 0.10),
        line2: Colors.white.withValues(alpha: 0.16),
        accent: skin.accent,
        activeItemGradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x26FFFFFF), Color(0x0AFFFFFF), Color(0x17FFFFFF)],
        ),
        activeItemBorder: Colors.white.withValues(alpha: 0.13),
        activeItemForeground: Colors.white,
        searchBg: Colors.white.withValues(alpha: 0.08),
        searchBorder: Colors.white.withValues(alpha: 0.14),
        searchText: const Color(0xDBF3F5F2),
      );
    }

    final darkWallpaper = DesktopShellScope.isLightOnDarkBackdrop(
      context,
      isDarkTheme: false,
      topZone: !isDock,
    );
    if (darkWallpaper) {
      // Light Glass over DARK / MID wallpaper (`legible.css:324-374`)
      return DesktopChromeGlassStyle(
        useGlass: true,
        lightInkOnDarkBackdrop: true,
        blur: blur,
        saturation: 1.0,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.55, 1.0],
          colors:
              isDock
                  ? const [
                    Color(0x26FFFFFF),
                    Color(0x0FFFFFFF),
                    Color(0x1CFFFFFF),
                  ]
                  : const [
                    Color(0x21FFFFFF),
                    Color(0x0AFFFFFF),
                    Color(0x17FFFFFF),
                  ],
        ),
        solidColor: null,
        edgeLine: Colors.white.withValues(alpha: 0.14),
        text: Colors.white,
        text2: Colors.white.withValues(alpha: 0.90),
        text3: Colors.white.withValues(alpha: 0.74),
        raise: Colors.white.withValues(alpha: 0.10),
        raise2: Colors.white.withValues(alpha: 0.16),
        line: Colors.white.withValues(alpha: 0.15),
        line2: Colors.white.withValues(alpha: 0.24),
        accent: skin.brightAccent,
        activeItemGradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x33FFFFFF), Color(0x0DFFFFFF), Color(0x1FFFFFFF)],
        ),
        activeItemBorder: Colors.white.withValues(alpha: 0.20),
        activeItemForeground: Colors.white,
        searchBg: Colors.white.withValues(alpha: 0.10),
        searchBorder: Colors.white.withValues(alpha: 0.20),
        searchText: Colors.white.withValues(alpha: 0.92),
      );
    }

    // Light Glass over BRIGHT wallpaper (`legible.css:278-321, 415-417`)
    return DesktopChromeGlassStyle(
      useGlass: true,
      lightInkOnDarkBackdrop: false,
      blur: blur,
      saturation: 1.0,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.58, 1.0],
        colors:
            isDock
                ? const [
                  Color(0x47FFFFFF),
                  Color(0x29FCFDFC),
                  Color(0x38FFFFFF),
                ]
                : const [
                  Color(0x38FFFFFF),
                  Color(0x1CFCFDFC),
                  Color(0x29FFFFFF),
                ],
      ),
      solidColor: null,
      edgeLine: Colors.white.withValues(alpha: isDock ? 0.26 : 0.28),
      text: const Color(0xFF0D1411),
      text2: const Color(0xFF1C2822),
      text3: const Color(0xFF34423B),
      raise: const Color(0x0F14201A),
      raise2: const Color(0x1C14201A),
      line: const Color(0x1C14201A),
      line2: const Color(0x3014201A),
      accent: skin.accent,
      activeItemGradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x9EFFFFFF), Color(0x61FFFFFF)],
      ),
      activeItemBorder: Colors.white.withValues(alpha: 0.44),
      activeItemForeground: const Color(0xFF111614),
      searchBg: Colors.white.withValues(alpha: 0.34),
      searchBorder: const Color(0x1F14201A),
      searchText: const Color(0xFF222E28),
    );
  }
}

/// 直接浮在桌面壁纸上的裸文字极性解析器。
///
/// 仅在「浅色模式 + 暗色壁纸（已取消白纱遮罩）」且不处于浅色不透明/吸顶玻璃表面内时，
/// 将直接落在壁纸上的裸文字翻为柔白高对比前景；深色模式、无壁纸模式与亮壁纸模式
/// 100% 退回原版 [DesktopSkin]，且绝不触碰任何按钮、选项卡、卡片或主题强调色。
@immutable
class DesktopCanvasTextTone {
  const DesktopCanvasTextTone({
    required this.onDarkBackdrop,
    required this.text,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.hoverFill,
    required this.hairline,
    this.textShadows,
  });

  final bool onDarkBackdrop;
  final Color text;
  final Color text2;
  final Color text3;
  final Color accent;
  final Color hoverFill;
  final Color hairline;
  final List<Shadow>? textShadows;

  static const List<Shadow> _wallpaperShadows = [
    Shadow(
      color: DesktopPalette.wallpaperTextShadowNear,
      offset: Offset(0, 1),
      blurRadius: 2,
    ),
    Shadow(
      color: DesktopPalette.wallpaperTextShadowFar,
      offset: Offset.zero,
      blurRadius: 12,
    ),
  ];

  factory DesktopCanvasTextTone.of(
    BuildContext context, {
    bool topZone = false,
    bool onLightSurface = false,
  }) {
    final skin = DesktopSkin.of(context);
    final onCardSurface =
        onLightSurface || DesktopSurfaceContext.isOnCardSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    if (onCardSurface || !backdropActive) {
      return DesktopCanvasTextTone(
        onDarkBackdrop: false,
        text: skin.text,
        text2: skin.text2,
        text3: skin.text3,
        accent: skin.accent,
        hoverFill: skin.raise2,
        hairline: skin.line,
      );
    }
    final useLightInk = DesktopShellScope.resolvedBackdropInkIsLight(
      context,
      isDarkTheme: skin.isDark,
      topZone: topZone,
    );
    if (useLightInk) {
      if (!skin.isDark) {
        return DesktopCanvasTextTone(
          onDarkBackdrop: true,
          text: DesktopPalette.quietWindowInk,
          text2: DesktopPalette.quietWindowInk.withValues(alpha: 0.88),
          text3: DesktopPalette.quietWindowInk.withValues(alpha: 0.78),
          accent: skin.brightAccent,
          hoverFill: Colors.white.withValues(alpha: 0.12),
          hairline: Colors.white.withValues(alpha: 0.18),
          textShadows: _wallpaperShadows,
        );
      }
      return DesktopCanvasTextTone(
        onDarkBackdrop: true,
        text: DesktopPalette.quietWindowInk,
        text2: DesktopPalette.quietWindowInk.withValues(alpha: 0.86),
        text3: DesktopPalette.quietWindowInk.withValues(alpha: 0.72),
        accent: skin.accent,
        hoverFill: Colors.white.withValues(alpha: 0.12),
        hairline: Colors.white.withValues(alpha: 0.18),
        textShadows: _wallpaperShadows,
      );
    }
    if (skin.isDark) {
      return DesktopCanvasTextTone(
        onDarkBackdrop: false,
        text: DesktopPalette.canvasDarkText,
        text2: DesktopPalette.canvasDarkText2,
        text3: DesktopPalette.canvasDarkText3,
        accent: skin.deepAccent,
        hoverFill: DesktopPalette.raiseBaseLight.withValues(alpha: 0.10),
        hairline: DesktopPalette.raiseBaseLight.withValues(alpha: 0.16),
      );
    }
    return DesktopCanvasTextTone(
      onDarkBackdrop: false,
      text: skin.text,
      text2: skin.text2,
      text3: skin.text3,
      accent: skin.accent,
      hoverFill: skin.raise2,
      hairline: skin.line,
    );
  }
}
