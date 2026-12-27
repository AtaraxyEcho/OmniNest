import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/domain/appearance_accent.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';

/// 向子树声明控件是否位于玻璃/实底面板或吸顶条内部（对齐桌面 `DesktopSurfaceContext`）。
///
/// - `onCardSurface == false`：控件直接浮于开放壁纸或页面画布上，按壁纸明暗自适应水晶/烟熏质感；
/// - `onCardSurface == true`：控件落在卡片、工具栏或已吸顶的磨砂条内，锁定面板自身极性并关闭冗余模糊。
class TabletSurfaceContext extends InheritedWidget {
  const TabletSurfaceContext({
    required this.onCardSurface,
    required super.child,
    super.key,
  });

  final bool onCardSurface;

  static bool isOnCardSurface(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<TabletSurfaceContext>()
            ?.onCardSurface ??
        false;
  }

  @override
  bool updateShouldNotify(TabletSurfaceContext oldWidget) =>
      onCardSurface != oldWidget.onCardSurface;
}

/// 平板五态材质控件色板（对齐桌面 `DesktopSeg` / `DesktopChipButton`）：
/// 按 `Glass / Solid × Dark / Light × 开放壁纸 / 卡片内 / 沉浸暗舞台` 一次性解析，
/// 彻底取代生硬的纯黑白反转药丸，并消除“玻璃卡内再套双层模糊槽”的脏叠感。
@immutable
class TabletControlSurface {
  const TabletControlSurface({
    required this.useBlur,
    required this.trackFill,
    required this.trackBorder,
    required this.indicatorFill,
    required this.indicatorTopHighlight,
    required this.indicatorShadows,
    required this.activeInk,
    required this.idleInk,
    required this.hoverFill,
    required this.textShadows,
    required this.chipActiveFill,
    required this.chipActiveBorder,
    required this.chipActiveInk,
    required this.chipIdleFill,
    required this.chipIdleBorder,
    required this.chipIdleInk,
    required this.badgeActiveFill,
    required this.badgeIdleFill,
    required this.badgeIdleInk,
  });

  final bool useBlur;
  final Color trackFill;
  final Color trackBorder;
  final Color indicatorFill;
  final Color? indicatorTopHighlight;
  final List<BoxShadow> indicatorShadows;
  final Color activeInk;
  final Color idleInk;
  final Color hoverFill;
  final List<Shadow>? textShadows;

  /// 二级轻筛选 Chip 颜色（对齐桌面 `DesktopChipButton(soft: true)`，自动跟随用户强调色）。
  final Color chipActiveFill;
  final Color chipActiveBorder;
  final Color chipActiveInk;
  final Color chipIdleFill;
  final Color chipIdleBorder;
  final Color chipIdleInk;
  final Color badgeActiveFill;
  final Color badgeIdleFill;
  final Color badgeIdleInk;
}

/// 向子树透传当前用户主色的轻量作用域，确保所有 `TabletV2Tokens.of(context)` 调用
/// 自动跟随 Mist / Copper / Iris / Sage，无需每个调用点手传 `accent`。
class TabletV2AccentScope extends InheritedWidget {
  const TabletV2AccentScope({
    required this.accent,
    required super.child,
    super.key,
  });

  final DesktopAccent accent;

  static DesktopAccent? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<TabletV2AccentScope>()
        ?.accent;
  }

  @override
  bool updateShouldNotify(TabletV2AccentScope oldWidget) =>
      accent != oldWidget.accent;
}

/// Tablet Visual System v2 两层视觉令牌（严格对齐原型 `tablet-v2.css` 第 1 节）。
///
/// 核心铁律：
/// 1. 面板/侧轨/控件（`panel*`）在浅色玻璃模式下恒为透亮日光晶体，严禁随暗壁纸翻黑；
/// 2. 开放画布裸排文字（`canvas*`，如顶栏大标题与首页问候）独立按壁纸明暗自适应墨色与微投影；
/// 3. 按钮/播放/侧轨胶囊采用跨明暗统一的柔和粉彩强调色（`btnAccent`/`btnAccentInk`），
///    与浅态进度条及强调文字（`progAccent`/`accText`）分离。
@immutable
class TabletV2Tokens {
  const TabletV2Tokens({
    required this.isLight,
    required this.isSolid,
    required this.pageBg,
    required this.panelInk,
    required this.panelInk2,
    required this.panelMuted,
    required this.line,
    required this.line2,
    required this.panelColor,
    required this.panelGradient,
    required this.panelDenseColor,
    required this.panelDenseGradient,
    required this.panelBorder,
    required this.panelShadows,
    required this.railColor,
    required this.railGradient,
    required this.railBorder,
    required this.blurSigma,
    required this.blurSaturation,
    required this.selFill,
    required this.canvasInk,
    required this.canvasInk2,
    required this.canvasMuted,
    required this.canvasLine,
    required this.canvasShadows,
    required this.usesLightCanvasInk,
    required this.btnAccent,
    required this.btnAccentInk,
    required this.progAccent,
    required this.accText,
    required this.canvasAccent,
  });

  final bool isLight;
  final bool isSolid;
  final Color pageBg;

  /// 第一层：卡片、侧轨、胶囊与弹窗内部恒定主题墨色（浅色模式永不翻黑）。
  final Color panelInk;
  final Color panelInk2;
  final Color panelMuted;
  final Color line;
  final Color line2;
  final Color? panelColor;
  final Gradient? panelGradient;
  final Color? panelDenseColor;
  final Gradient? panelDenseGradient;
  final Color panelBorder;
  final List<BoxShadow> panelShadows;
  final Color? railColor;
  final Gradient? railGradient;
  final Color railBorder;
  final double blurSigma;
  final double blurSaturation;
  final Color selFill;

  /// 第二层：直接浮于开放壁纸上的裸字（`TabletTopbar` 标题/首页问候）自适应墨色与微投影。
  final Color canvasInk;
  final Color canvasInk2;
  final Color canvasMuted;
  final Color canvasLine;
  final List<Shadow>? canvasShadows;

  /// 开放画布（含悬浮顶栏大标题）当前是否使用亮白墨色，供滚动模糊玻璃遮罩匹配极性。
  final bool usesLightCanvasInk;

  /// 跨明暗统一的柔和粉彩按钮填色（播放钮、侧轨胶囊、主 CTA）及其深墨前景。
  final Color btnAccent;
  final Color btnAccentInk;

  /// 进度条与强视觉指示器色（浅色态加深以提高日光晶体对比度）。
  final Color progAccent;

  /// 卡片内强调文字色。
  final Color accText;

  /// 开放画布裸文字强调色。
  final Color canvasAccent;

  /// 统一平板侧轨宽度（原型 `--tb-rail: 72px`）。
  static const double railWidth = 72.0;

  /// 统一平板内容水平留白（原型 `--tb-gutter: clamp(24px, 3vw, 36px)`）。
  static double gutterFor(double width) => (width * 0.03).clamp(24.0, 36.0);

  // ── Tablet v2 环境层与摄影窗常量色（收敛在 app/theme，避免 presentation 散落 Color 字面量）──
  static const Color lightHomeScrimTop = Color(0x000A0E0E);
  static const Color lightHomeScrimMid = Color(0x1A0A0E0E);
  static const Color lightHomeScrimBottom = Color(0x800A0E0E);
  static const Color lightInnerScrimTop = Color(0x240A100F);
  static const Color lightInnerScrimBottom = Color(0x470A100F);
  static const Color darkHomeScrimTop = Color(0x1F09100F);
  static const Color darkHomeScrimMid = Color(0x7A09100F);
  static const Color darkHomeScrimBottom = Color(0xDB09100F);
  static const Color darkInnerScrimTop = Color(0x8A090D0C);
  static const Color darkInnerScrimBottom = Color(0xD1090D0C);

  static const Color solidLightPageBg = Color(0xFFF2F2F7);
  static const Color solidDarkPageBg = Color(0xFF0A0A0C);

  static const Color photoWindowInk = Color(0xFFFFFFFF);
  static const Color photoWindowInk2 = Color(0xE0F6F6F2);
  static const Color photoWindowShadow = Color(0x7A000000);
  static const Color photoWindowScrimTop = Color(0x05000000);
  static const Color photoWindowScrimBottom = Color(0xA3000000);

  static const Color watchStillBg = Color(0xFF141A19);
  static const Color watchStillScrimTop = Color(0x1A000000);
  static const Color watchStillScrimBottom = Color(0xDB000000);
  static const Color watchStillEyebrow = Color(0xCCFFFFFF);
  static const Color watchStillSubtitle = Color(0xD1FFFFFF);
  static const Color watchStillTrack = Color(0x2EFFFFFF);

  static const Color coverDropShadow = Color(0x61000000);
  static const Color playButtonDropShadow = Color(0x47000000);

  /// 独立药丸分页选中态（原型 `tablet-v2.css:1463-1474`：深色粉笔白底黑字 / 浅色黑曜石白字）。
  static const Color tabActiveDarkBg = Color(0xFFF6F6F2);
  static const Color tabActiveDarkInk = Color(0xFF0C1412);
  static const Color tabActiveLightBg = Color(0xFF141816);
  static const Color tabActiveLightInk = Color(0xFFFFFFFF);

  /// 影视详情金色评分胶囊（原型 `tablet-v2.css:3933-3937`）。
  static const Color goldRatingInk = Color(0xFFF3D489);
  static const Color goldRatingFill = Color(0x24F3D489);
  static const Color goldRatingBorder = Color(0x52F3D489);

  /// 详情页顶部舞台暗色底与透明按钮表面（对齐 `tablet-v2.css:2368-2381` 与桌面 `solidGlassFill`）。
  static const Color stageDarkBg = Color(0xFF0D1211);
  static const Color stageGlassBtnBg = Color(0x700C100F);
  static const Color stageGlassBtnBorder = Color(0x33FFFFFF);
  static const Color stageSolidGlassFill = Color(0xBD080A0C);
  static const Color stageSolidGlassBorder = Color(0x29FFFFFF);
  static const Color stageSolidGlassInk = Color(0xFFF6F6F2);
  static const Color stageChipBg = Color(0x24FFFFFF);
  static const Color stageChipBorder = Color(0x33FFFFFF);
  static const Color stageWatchlistOnBg = Color(0x3DB8C4A6);
  static const Color stageWatchlistOnBorder = Color(0x94B8C4A6);
  static const Color albumHeroScrimLeft = Color(0xC20A0E0D);
  static const Color albumHeroScrimMid = Color(0x570A0E0D);
  static const Color albumHeroScrimRight = Color(0x750A0E0D);

  /// 滚动曲目表等大面积 Sliver 面板深色玻璃底（不依赖高开销全表模糊也能保证文字高对比）。
  static const Color darkGlassTableSurface = Color(0xBA0B100F);

  /// 平板内页柔和氛围护眼暗幕（Dark Glass 内页用轻度纵向梯度压住高光视频/插画壁纸，保障全屏文字清晰）。
  static const Color tabletInnerVeilDarkTop = Color(0x52080D0C);
  static const Color tabletInnerVeilDarkMid = Color(0x70080D0C);
  static const Color tabletInnerVeilDarkBottom = Color(0x8A080D0C);

  /// 平板内页柔和氛围护眼轻纱（Light Glass 在极亮壁纸上维持柔和层次）。
  static const Color tabletInnerVeilLightTop = Color(0x1F0A100F);
  static const Color tabletInnerVeilLightBottom = Color(0x380A100F);

  /// 吸顶条滚动浮现底色（深态烟熏 / 浅态日光柔雾）。
  static const Color stickyBarDarkGlass = Color(0x990A0F0E);
  static const Color stickyBarLightGlass = Color(0xD4F4F6F3);

  /// 主流平板全圆胶囊分段控件与筛选芯片常量（收敛于 app/theme，严禁展示层散落 Color 字面量）。
  static const Color _segDarkGlassTrack = Color(0x940B100F);
  static const Color _segDarkGlassBorder = Color(0x2BFFFFFF);
  static const Color _segDarkGlassPrimaryIndicator = Color(0xFFF4F6F2);
  static const Color _segDarkGlassPrimaryInk = Color(0xFF0E1513);
  static const Color _segDarkGlassSecondaryIndicator = Color(0x30FFFFFF);
  static const Color _segDarkGlassTopRim = Color(0x33FFFFFF);
  static const Color _segDarkGlassIdleInk = Color(0xDCF6F6F2);
  static const Color _chipDarkGlassIdle = Color(0x820B100F);

  static const Color _segLightOnDarkTrack = Color(0x38FFFFFF);
  static const Color _segLightOnDarkBorder = Color(0x52FFFFFF);
  static const Color _segLightOnDarkSecondaryIndicator = Color(0x47FFFFFF);
  static const Color _segLightOnDarkIdleInk = Color(0xEBFFFFFF);

  static const Color _segLightOnBrightTrack = Color(0xCCFAFCF8);
  static const Color _segLightOnBrightBorder = Color(0xA8FFFFFF);
  static const Color _segLightOnBrightInk = Color(0xFF141A17);
  static const Color _segLightOnBrightIdleInk = Color(0xFF2D3832);

  static const Color _segSolidDarkTrack = Color(0xFF1A1A1E);
  static const Color _segSolidDarkOnCardTrack = Color(0x14FFFFFF);
  static const Color _segSolidDarkPrimaryIndicator = Color(0xFFF2F2F5);
  static const Color _segSolidDarkPrimaryInk = Color(0xFF111113);
  static const Color _segSolidDarkSecondaryIndicator = Color(0xFF323238);
  static const Color _segGlassDarkOnCardIndicator = Color(0x2BFFFFFF);
  static const Color _segSolidLightTrack = Color(0xFFE5E5EA);
  static const Color _segSolidLightOnCardTrack = Color(0x1218241E);
  static const Color _segSolidLightOverBdTrack = Color(0xF5FFFFFF);
  static const Color _segSolidLightIndicatorShadow = Color(0x24111113);
  static const Color _segDarkIndicatorShadow = Color(0x47000000);
  static const Color _segWallpaperTextShadow = Color(0x85000000);

  /// Files 侧栏类型彩色圆点（对齐原型 `Files.tsx` `tb-fdot`）。
  static const Color kindDotImage = Color(0xFF63C28A);
  static const Color kindDotVideo = Color(0xFFE5A95C);
  static const Color kindDotAudio = Color(0xFF5FC3D4);
  static const Color kindDotDocument = Color(0xFF739CE0);
  static const Color kindDotFolder = Color(0xFFA99BD8);

  /// Light Glass Files 三栏不同透明度阶梯（原型 `tablet-v2.css:1922-1938`）。
  static const Color lightFilesSideBg = Color(0x99FFFFFF);
  static const Color lightFilesCenterBg = Color(0xBDFFFFFF);
  static const Color lightFilesPreviewBg = Color(0xA8FFFFFF);

  /// 演员肖像首字母圆徽三色植物淡彩（原型 `tablet-v2.css:3951-3978`）。
  static ({Color start, Color end, Color border, Color ink}) castMonogramTint(
    int index, {
    required bool isLight,
  }) {
    final slot = index % 3;
    if (isLight) {
      return switch (slot) {
        0 => (
          start: const Color(0x244B633C),
          end: const Color(0x0D4B633C),
          border: const Color(0x2E4B633C),
          ink: const Color(0xFF2F4225),
        ),
        1 => (
          start: const Color(0x24967248),
          end: const Color(0x0D967248),
          border: const Color(0x2E967248),
          ink: const Color(0xFF5B4328),
        ),
        _ => (
          start: const Color(0x244C6C80),
          end: const Color(0x0D4C6C80),
          border: const Color(0x2E4C6C80),
          ink: const Color(0xFF2A4658),
        ),
      };
    }
    return switch (slot) {
      0 => (
        start: const Color(0x3DB8C4A6),
        end: const Color(0x14B8C4A6),
        border: const Color(0x42B8C4A6),
        ink: const Color(0xFFF6F6F2),
      ),
      1 => (
        start: const Color(0x38D6BC98),
        end: const Color(0x12D6BC98),
        border: const Color(0x3DD6BC98),
        ink: const Color(0xFFF6F6F2),
      ),
      _ => (
        start: const Color(0x389AB4C2),
        end: const Color(0x129AB4C2),
        border: const Color(0x3D9AB4C2),
        ink: const Color(0xFFF6F6F2),
      ),
    };
  }

  /// 当前主题下平板独立药丸分页选中态背景色。
  Color get tabActiveBg => isLight ? tabActiveLightBg : tabActiveDarkBg;

  /// 当前主题下平板独立药丸分页选中态前景色。
  Color get tabActiveInk => isLight ? tabActiveLightInk : tabActiveDarkInk;

  /// 解析当前上下文（Glass / Solid × 亮暗 × 开放壁纸 / 卡片内 / 沉浸暗舞台）的主流平板控件表面。
  ///
  /// - `primary == true`：一级主导航分段器，采用明快高对比立体胶囊滑块（iPadOS 悬浮胶囊语义）；
  /// - `primary == false`：二级视图切换，采用克制轻透滑块，与一级导航拉开主次层次。
  TabletControlSurface controlSurface(
    BuildContext context, {
    bool? onCardSurfaceOverride,
    bool onDarkStage = false,
    bool primary = true,
  }) {
    final bv = BackdropVisualScope.of(context);
    final noBlur = isSolid || LowPerfScope.disablesBlur(context);
    final onCard =
        onCardSurfaceOverride ?? TabletSurfaceContext.isOnCardSurface(context);
    final hasOpenBackdrop =
        !onCard && bv.active && (!isSolid || bv.isCustomBackdrop);

    if (onDarkStage) {
      return TabletControlSurface(
        useBlur: !noBlur,
        trackFill: isSolid ? stageSolidGlassFill : const Color(0x29FFFFFF),
        trackBorder: isSolid ? stageSolidGlassBorder : stageGlassBtnBorder,
        indicatorFill:
            primary
                ? _segDarkGlassPrimaryIndicator
                : (isSolid ? const Color(0x33FFFFFF) : const Color(0x3BFFFFFF)),
        indicatorTopHighlight: primary ? null : _segDarkGlassTopRim,
        indicatorShadows: const <BoxShadow>[
          BoxShadow(
            color: _segDarkIndicatorShadow,
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        activeInk: primary ? _segDarkGlassPrimaryInk : photoWindowInk,
        idleInk: const Color(0xD9F6F6F2),
        hoverFill: const Color(0x18FFFFFF),
        textShadows: null,
        chipActiveFill: btnAccent,
        chipActiveBorder: Colors.transparent,
        chipActiveInk: btnAccentInk,
        chipIdleFill: isSolid ? stageSolidGlassFill : const Color(0x24FFFFFF),
        chipIdleBorder: isSolid ? stageSolidGlassBorder : stageChipBorder,
        chipIdleInk: const Color(0xE0F6F6F2),
        badgeActiveFill:
            primary
                ? const Color(0x1C0E1513)
                : btnAccent.withValues(alpha: 0.28),
        badgeIdleFill: const Color(0x21FFFFFF),
        badgeIdleInk: const Color(0xCCF6F6F2),
      );
    }

    // 1. Dark Glass · 浮于开放壁纸
    if (!isSolid && !isLight && hasOpenBackdrop) {
      return TabletControlSurface(
        useBlur: !noBlur,
        trackFill: _segDarkGlassTrack,
        trackBorder: _segDarkGlassBorder,
        indicatorFill:
            primary
                ? _segDarkGlassPrimaryIndicator
                : _segDarkGlassSecondaryIndicator,
        indicatorTopHighlight: primary ? null : _segDarkGlassTopRim,
        indicatorShadows: const <BoxShadow>[
          BoxShadow(
            color: _segDarkIndicatorShadow,
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        activeInk: primary ? _segDarkGlassPrimaryInk : panelInk,
        idleInk: _segDarkGlassIdleInk,
        hoverFill: const Color(0x18FFFFFF),
        textShadows: null,
        chipActiveFill: btnAccent,
        chipActiveBorder: Colors.transparent,
        chipActiveInk: btnAccentInk,
        chipIdleFill: _chipDarkGlassIdle,
        chipIdleBorder: _segDarkGlassBorder,
        chipIdleInk: _segDarkGlassIdleInk,
        badgeActiveFill:
            primary
                ? const Color(0x1C0E1513)
                : btnAccent.withValues(alpha: 0.28),
        badgeIdleFill: const Color(0x1FFFFFFF),
        badgeIdleInk: _segDarkGlassIdleInk,
      );
    }

    // 2. Light Glass · 浮于暗/中暗壁纸（透亮日光胶囊槽 + 纯净雪白立体滑块）
    if (!isSolid && isLight && hasOpenBackdrop && usesLightCanvasInk) {
      return TabletControlSurface(
        useBlur: !noBlur,
        trackFill: _segLightOnDarkTrack,
        trackBorder: _segLightOnDarkBorder,
        indicatorFill:
            primary ? photoWindowInk : _segLightOnDarkSecondaryIndicator,
        indicatorTopHighlight: primary ? null : _segLightOnDarkBorder,
        indicatorShadows: const <BoxShadow>[
          BoxShadow(
            color: _segDarkIndicatorShadow,
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        activeInk: primary ? _segLightOnBrightInk : photoWindowInk,
        idleInk: _segLightOnDarkIdleInk,
        hoverFill: const Color(0x21FFFFFF),
        textShadows: const <Shadow>[
          Shadow(
            color: _segWallpaperTextShadow,
            blurRadius: 6,
            offset: Offset(0, 1),
          ),
        ],
        chipActiveFill: photoWindowInk,
        chipActiveBorder: Colors.transparent,
        chipActiveInk: _segLightOnBrightInk,
        chipIdleFill: _segLightOnDarkTrack,
        chipIdleBorder: _segLightOnDarkBorder,
        chipIdleInk: _segLightOnDarkIdleInk,
        badgeActiveFill:
            primary ? const Color(0x17111113) : const Color(0x33FFFFFF),
        badgeIdleFill: const Color(0x24FFFFFF),
        badgeIdleInk: _segLightOnDarkIdleInk,
      );
    }

    // 3. Light Glass · 浮于浅亮壁纸（温润日光玻璃 + 纯白浮起滑块）
    if (!isSolid && isLight && hasOpenBackdrop && !usesLightCanvasInk) {
      return TabletControlSurface(
        useBlur: !noBlur,
        trackFill: _segLightOnBrightTrack,
        trackBorder: _segLightOnBrightBorder,
        indicatorFill: photoWindowInk,
        indicatorTopHighlight: null,
        indicatorShadows: const <BoxShadow>[
          BoxShadow(
            color: _segSolidLightIndicatorShadow,
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        activeInk: _segLightOnBrightInk,
        idleInk: _segLightOnBrightIdleInk,
        hoverFill: const Color(0x12111113),
        textShadows: null,
        chipActiveFill: progAccent,
        chipActiveBorder: Colors.transparent,
        chipActiveInk: photoWindowInk,
        chipIdleFill: _segLightOnBrightTrack,
        chipIdleBorder: _segLightOnBrightBorder,
        chipIdleInk: _segLightOnBrightIdleInk,
        badgeActiveFill: const Color(0x17111113),
        badgeIdleFill: const Color(0x14111113),
        badgeIdleInk: _segLightOnBrightIdleInk,
      );
    }

    // 4. Dark Solid 或 深色卡片/吸顶条内部
    if (!isLight) {
      final solidOverWallpaper = isSolid && hasOpenBackdrop && !onCard;
      return TabletControlSurface(
        useBlur: false,
        trackFill:
            onCard
                ? _segSolidDarkOnCardTrack
                : (solidOverWallpaper
                    ? (panelColor ?? _segSolidDarkTrack)
                    : _segSolidDarkTrack),
        trackBorder: line2,
        indicatorFill:
            primary
                ? _segSolidDarkPrimaryIndicator
                : (isSolid
                    ? _segSolidDarkSecondaryIndicator
                    : _segGlassDarkOnCardIndicator),
        indicatorTopHighlight: primary ? null : _segDarkGlassTopRim,
        indicatorShadows: const <BoxShadow>[
          BoxShadow(
            color: _segDarkIndicatorShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
        activeInk: primary ? _segSolidDarkPrimaryInk : panelInk,
        idleInk: panelInk2,
        hoverFill: const Color(0x14FFFFFF),
        textShadows: null,
        chipActiveFill: btnAccent,
        chipActiveBorder: Colors.transparent,
        chipActiveInk: btnAccentInk,
        chipIdleFill:
            onCard
                ? _segSolidDarkOnCardTrack
                : (solidOverWallpaper
                    ? (panelColor ?? _segSolidDarkTrack)
                    : _segSolidDarkTrack),
        chipIdleBorder: line2,
        chipIdleInk: panelInk2,
        badgeActiveFill:
            primary
                ? const Color(0x1C111113)
                : btnAccent.withValues(alpha: 0.22),
        badgeIdleFill: line,
        badgeIdleInk: panelMuted,
      );
    }

    // 5. Light Solid 或 浅色卡片/吸顶条内部（经典 iPadOS 浅石凹槽 + 纯白浮起胶囊滑块）
    final solidOverWallpaper = isSolid && hasOpenBackdrop && !onCard;
    return TabletControlSurface(
      useBlur: false,
      trackFill:
          onCard
              ? _segSolidLightOnCardTrack
              : (solidOverWallpaper
                  ? _segSolidLightOverBdTrack
                  : _segSolidLightTrack),
      trackBorder: line,
      indicatorFill: photoWindowInk,
      indicatorTopHighlight: null,
      indicatorShadows: const <BoxShadow>[
        BoxShadow(
          color: _segSolidLightIndicatorShadow,
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ],
      activeInk: panelInk,
      idleInk: panelMuted,
      hoverFill: const Color(0x0D111113),
      textShadows: null,
      chipActiveFill: progAccent,
      chipActiveBorder: Colors.transparent,
      chipActiveInk: photoWindowInk,
      chipIdleFill:
          onCard
              ? _segSolidLightOnCardTrack
              : (solidOverWallpaper
                  ? _segSolidLightOverBdTrack
                  : const Color(0x12111113)),
      chipIdleBorder: line,
      chipIdleInk: panelInk2,
      badgeActiveFill: const Color(0x17111113),
      badgeIdleFill: line,
      badgeIdleInk: panelMuted,
    );
  }

  /// 大面积滚动列表（如平板曲目表）专用卡片装饰：
  /// Dark Glass 提升至高可读烟熏底，避免未套模糊时透明穿帮；Light Glass 与 Solid 保持同源。
  BoxDecoration tableCardDecoration({
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(20)),
  }) {
    if (!isSolid && !isLight) {
      return BoxDecoration(
        color: darkGlassTableSurface,
        borderRadius: borderRadius,
        border: Border.all(color: panelBorder),
        boxShadow: panelShadows,
      );
    }
    return panelDecoration(borderRadius: borderRadius, dense: true);
  }

  /// 吸顶条在滚入吸顶态时的背板装饰（Glass 柔雾 / Solid 实底）。
  BoxDecoration stickyBarDecoration({required double opacity}) {
    final t = opacity.clamp(0.0, 1.0);
    if (isSolid) {
      return BoxDecoration(
        color: pageBg.withValues(alpha: t),
        border: Border(
          bottom: BorderSide(color: line.withValues(alpha: line.a * t)),
        ),
      );
    }
    final base = isLight ? stickyBarLightGlass : stickyBarDarkGlass;
    return BoxDecoration(
      color: base.withValues(alpha: base.a * t),
      border: Border(
        bottom: BorderSide(color: line.withValues(alpha: line.a * t)),
      ),
    );
  }

  /// 面板盒装饰（自动匹配 Dark/Light × Glass/Solid）。
  BoxDecoration panelDecoration({
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(20)),
    bool dense = false,
    bool showShadow = true,
  }) {
    return BoxDecoration(
      color: dense ? panelDenseColor : panelColor,
      gradient: dense ? panelDenseGradient : panelGradient,
      borderRadius: borderRadius,
      border: Border.all(color: panelBorder),
      boxShadow: showShadow ? panelShadows : const <BoxShadow>[],
    );
  }

  /// 左侧 72px 导航轨装饰（无右侧硬阴影，浅色玻璃保有一像素日光边线）。
  BoxDecoration railDecoration() {
    return BoxDecoration(
      color: railColor,
      gradient: railGradient,
      border: Border(right: BorderSide(color: railBorder)),
    );
  }

  static TabletV2Tokens of(
    BuildContext context, {
    DesktopAccent? accent,
    bool? solidOverride,
  }) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final isSolid = solidOverride ?? LowPerfScope.isSolidSurface(context);
    final bv = BackdropVisualScope.of(context);
    final hasBackdrop = bv.active;
    final resolvedAccent =
        accent ?? TabletV2AccentScope.maybeOf(context) ?? DesktopAccent.sage;
    final accentSpec = _accentSpec(resolvedAccent);

    final btnAccent = accentSpec.btnAccent;
    final btnAccentInk = accentSpec.btnAccentInk;
    final progAccent = isLight ? accentSpec.lightProg : accentSpec.btnAccent;
    final accText = isLight ? accentSpec.lightText : accentSpec.darkText;

    // 参照桌面端 `DesktopCanvasTextTone` 统一解析开放画布裸文字墨色与投影：
    // 玻璃模式或「实底 + 自定义壁纸」均处于开放壁纸画布上，必须按壁纸整体亮度自适应
    // 亮白 / 深墨及双层文字投影；仅无壁纸的纯色画布退回当前主题极性，杜绝浅色实底+暗壁纸黑字失读。
    final hasOpenBackdrop = hasBackdrop && (!isSolid || bv.isCustomBackdrop);
    final useLightCanvasInk =
        hasOpenBackdrop ? bv.tone.isOverallDark : !isLight;
    final Color canvasInk;
    final Color canvasInk2;
    final Color canvasMuted;
    final Color canvasLine;
    final List<Shadow>? canvasShadows;
    final Color canvasAccent;

    if (useLightCanvasInk) {
      canvasInk =
          hasOpenBackdrop
              ? (isLight ? const Color(0xFFFFFFFF) : const Color(0xFFF6F6F2))
              : const Color(0xFFF5F5F7);
      canvasInk2 =
          hasOpenBackdrop ? const Color(0xE0FFFFFF) : const Color(0xD1F5F5F7);
      canvasMuted =
          hasOpenBackdrop ? const Color(0xC7FFFFFF) : const Color(0xFF8E8E93);
      canvasLine =
          hasOpenBackdrop ? const Color(0x38FFFFFF) : const Color(0x17FFFFFF);
      canvasShadows =
          hasOpenBackdrop
              ? const <Shadow>[
                Shadow(
                  color: Color(0x8A000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
                Shadow(color: Color(0x78000000), blurRadius: 12),
              ]
              : null;
      canvasAccent = hasOpenBackdrop ? btnAccent : accText;
    } else {
      canvasInk =
          hasOpenBackdrop ? const Color(0xFF0F1412) : const Color(0xFF111113);
      canvasInk2 =
          hasOpenBackdrop ? const Color(0xFF1A241F) : const Color(0xFF2A2A2F);
      canvasMuted =
          hasOpenBackdrop ? const Color(0xFF222E28) : const Color(0xFF6C6C70);
      canvasLine =
          hasOpenBackdrop ? const Color(0x2E111113) : const Color(0x17000000);
      canvasShadows =
          hasOpenBackdrop
              ? const <Shadow>[
                Shadow(
                  color: Color(0xBDFFFFFF),
                  blurRadius: 14,
                  offset: Offset(0, 1),
                ),
                Shadow(color: Color(0x94FFFFFF), blurRadius: 4),
              ]
              : null;
      canvasAccent = accText;
    }

    if (isSolid && !isLight) {
      return TabletV2Tokens(
        isLight: false,
        isSolid: true,
        pageBg: const Color(0xFF0A0A0C),
        panelInk: const Color(0xFFF5F5F7),
        panelInk2: const Color(0xD1F5F5F7),
        panelMuted: const Color(0xFF8E8E93),
        line: const Color(0x13FFFFFF),
        line2: const Color(0x21FFFFFF),
        panelColor: const Color(0xFF1C1C1E),
        panelGradient: null,
        panelDenseColor: const Color(0xFF1C1C1E),
        panelDenseGradient: null,
        panelBorder: const Color(0x0FFFFFFF),
        panelShadows: const <BoxShadow>[],
        railColor: const Color(0xFF121214),
        railGradient: null,
        railBorder: const Color(0x13FFFFFF),
        blurSigma: 0,
        blurSaturation: 1.0,
        selFill: const Color(0xFF262629),
        canvasInk: canvasInk,
        canvasInk2: canvasInk2,
        canvasMuted: canvasMuted,
        canvasLine: canvasLine,
        canvasShadows: canvasShadows,
        usesLightCanvasInk: useLightCanvasInk,
        btnAccent: btnAccent,
        btnAccentInk: btnAccentInk,
        progAccent: progAccent,
        accText: accText,
        canvasAccent: canvasAccent,
      );
    }

    if (isSolid && isLight) {
      return TabletV2Tokens(
        isLight: true,
        isSolid: true,
        pageBg: const Color(0xFFF2F2F7),
        panelInk: const Color(0xFF111113),
        panelInk2: const Color(0xFF2A2A2F),
        panelMuted: const Color(0xFF6C6C70),
        line: const Color(0x14000000),
        line2: const Color(0x21000000),
        panelColor: const Color(0xFFFFFFFF),
        panelGradient: null,
        panelDenseColor: const Color(0xFFFFFFFF),
        panelDenseGradient: null,
        panelBorder: const Color(0x0F000000),
        panelShadows: const <BoxShadow>[
          BoxShadow(
            color: Color(0x14111113),
            blurRadius: 10,
            spreadRadius: -6,
            offset: Offset(0, 2),
          ),
        ],
        railColor: const Color(0xFFFFFFFF),
        railGradient: null,
        railBorder: const Color(0x12000000),
        blurSigma: 0,
        blurSaturation: 1.0,
        selFill: Color.lerp(const Color(0xFFFFFFFF), progAccent, 0.14)!,
        canvasInk: canvasInk,
        canvasInk2: canvasInk2,
        canvasMuted: canvasMuted,
        canvasLine: canvasLine,
        canvasShadows: canvasShadows,
        usesLightCanvasInk: useLightCanvasInk,
        btnAccent: btnAccent,
        btnAccentInk: btnAccentInk,
        progAccent: progAccent,
        accText: accText,
        canvasAccent: canvasAccent,
      );
    }

    if (isLight) {
      final brightBackdrop = hasBackdrop && !bv.tone.isOverallDark;
      return TabletV2Tokens(
        isLight: true,
        isSolid: false,
        pageBg: const Color(0xFFEEF1EC),
        panelInk: const Color(0xFF111113),
        panelInk2: const Color(0xFF2A2B30),
        panelMuted: const Color(0xFF5A5C63),
        line: const Color(0x17111113),
        line2: const Color(0x26111113),
        panelColor: null,
        panelGradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors:
              brightBackdrop
                  ? const <Color>[Color(0xC7FFFFFF), Color(0xA3FAFCFA)]
                  : const <Color>[Color(0xBDFFFFFF), Color(0x94F8FBF9)],
        ),
        panelDenseColor: null,
        panelDenseGradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xC7FFFFFF), Color(0xA3F6FAF7)],
        ),
        panelBorder:
            brightBackdrop ? const Color(0x1C111113) : const Color(0xA8FFFFFF),
        panelShadows: const <BoxShadow>[
          BoxShadow(
            color: Color(0x420C1412),
            blurRadius: 42,
            spreadRadius: -18,
            offset: Offset(0, 18),
          ),
        ],
        railColor: null,
        railGradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xADFFFFFF), Color(0x8AF7FAF8)],
        ),
        railBorder:
            brightBackdrop ? const Color(0x17111113) : const Color(0x94FFFFFF),
        blurSigma: 26,
        blurSaturation: 1.85,
        selFill: progAccent.withValues(alpha: 0.16),
        canvasInk: canvasInk,
        canvasInk2: canvasInk2,
        canvasMuted: canvasMuted,
        canvasLine: canvasLine,
        canvasShadows: canvasShadows,
        usesLightCanvasInk: useLightCanvasInk,
        btnAccent: btnAccent,
        btnAccentInk: btnAccentInk,
        progAccent: progAccent,
        accText: accText,
        canvasAccent: canvasAccent,
      );
    }

    // Dark Glass
    return TabletV2Tokens(
      isLight: false,
      isSolid: false,
      pageBg: const Color(0xFF09100F),
      panelInk: const Color(0xFFF6F6F2),
      panelInk2: const Color(0xD6F6F6F2),
      panelMuted: const Color(0x99F6F6F2),
      line: const Color(0x17FFFFFF),
      line2: const Color(0x29FFFFFF),
      panelColor: const Color(0x0FFFFFFF),
      panelGradient: null,
      panelDenseColor: const Color(0x8A0C1211),
      panelDenseGradient: null,
      panelBorder: const Color(0x21FFFFFF),
      panelShadows: const <BoxShadow>[
        BoxShadow(
          color: Color(0x85000000),
          blurRadius: 42,
          spreadRadius: -18,
          offset: Offset(0, 18),
        ),
      ],
      railColor: const Color(0x75090D0C),
      railGradient: null,
      railBorder: const Color(0x17FFFFFF),
      blurSigma: 28,
      blurSaturation: 1.35,
      selFill: btnAccent.withValues(alpha: 0.15),
      canvasInk: canvasInk,
      canvasInk2: canvasInk2,
      canvasMuted: canvasMuted,
      canvasLine: canvasLine,
      canvasShadows: canvasShadows,
      usesLightCanvasInk: useLightCanvasInk,
      btnAccent: btnAccent,
      btnAccentInk: btnAccentInk,
      progAccent: progAccent,
      accText: accText,
      canvasAccent: canvasAccent,
    );
  }
}

typedef _TabletAccentSpec =
    ({
      Color btnAccent,
      Color btnAccentInk,
      Color darkText,
      Color lightProg,
      Color lightText,
    });

_TabletAccentSpec _accentSpec(DesktopAccent accent) {
  return switch (accent) {
    DesktopAccent.sage => (
      btnAccent: const Color(0xFFB8C4A6),
      btnAccentInk: const Color(0xFF141C12),
      darkText: const Color(0xFFC2CEB2),
      lightProg: const Color(0xFF6F8659),
      lightText: const Color(0xFF465938),
    ),
    DesktopAccent.mist => (
      btnAccent: const Color(0xFF8FB2D6),
      btnAccentInk: const Color(0xFF0E1722),
      darkText: const Color(0xFF9FBFDF),
      lightProg: const Color(0xFF4C78A8),
      lightText: const Color(0xFF2F5580),
    ),
    DesktopAccent.copper => (
      btnAccent: const Color(0xFFD6A67A),
      btnAccentInk: const Color(0xFF1F140A),
      darkText: const Color(0xFFDFB58E),
      lightProg: const Color(0xFFA86F3E),
      lightText: const Color(0xFF7D4D24),
    ),
    DesktopAccent.iris => (
      btnAccent: const Color(0xFFA99BD8),
      btnAccentInk: const Color(0xFF161224),
      darkText: const Color(0xFFB6AAE0),
      lightProg: const Color(0xFF6F5FB0),
      lightText: const Color(0xFF4E3F8C),
    ),
  };
}
