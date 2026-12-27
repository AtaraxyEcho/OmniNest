import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// 桌面端 Tab 分段、工具按钮、搜索栏、下拉框与筛选胶囊的 8 态统一材质令牌。
///
/// 严格区分 Dark/Light × Glass/Solid × 无壁纸/暗壁纸/亮壁纸 + 卡片内上下文：
/// - Glass + 壁纸：启用共享 `BackdropGroup` 14px 光学磨砂，深/浅主题各自保持极性协调；
/// - Solid 或无壁纸/卡片内：零模糊，以「浅凹底轨 + 抬升实体滑块」打造清晰触感。
@immutable
class DesktopControlSurfaceStyle {
  const DesktopControlSurfaceStyle({
    required this.useGlassBlur,
    required this.blur,
    required this.saturation,
    required this.onWallpaper,
    required this.onDarkBackdrop,
    required this.solidOverBackdrop,
    required this.fill,
    required this.hoverFill,
    required this.focusFill,
    required this.border,
    required this.hoverBorder,
    required this.segTrackFill,
    required this.segThumbFill,
    required this.segThumbBorder,
    required this.segThumbShadow,
    required this.text,
    required this.textMuted,
    required this.accent,
    this.textShadows,
    this.surfaceShadows,
  });

  final bool useGlassBlur;
  final double blur;
  final double saturation;
  final bool onWallpaper;
  final bool onDarkBackdrop;
  final bool solidOverBackdrop;
  final Color fill;
  final Color hoverFill;
  final Color focusFill;
  final Color border;
  final Color hoverBorder;
  final Color segTrackFill;
  final Color segThumbFill;
  final Color? segThumbBorder;
  final Color segThumbShadow;
  final Color text;
  final Color textMuted;
  final Color accent;
  final List<Shadow>? textShadows;
  final List<BoxShadow>? surfaceShadows;

  static const List<Shadow> _glassTextShadows = <Shadow>[
    Shadow(
      color: DesktopPalette.wallpaperTextShadowNear,
      offset: Offset(0, 1),
      blurRadius: 6,
    ),
  ];

  static const List<BoxShadow> _solidDarkShadows = <BoxShadow>[
    BoxShadow(
      color: DesktopPalette.solidWallpaperShadowDark,
      blurRadius: 14,
      spreadRadius: -4,
      offset: Offset(0, 5),
    ),
  ];

  static const List<BoxShadow> _solidLightShadows = <BoxShadow>[
    BoxShadow(
      color: DesktopPalette.solidWallpaperShadowLight,
      blurRadius: 12,
      spreadRadius: -4,
      offset: Offset(0, 4),
    ),
  ];

  factory DesktopControlSurfaceStyle.resolve(
    BuildContext context, {
    bool topZone = false,
    bool subtle = false,
    bool onCardOverride = false,
  }) {
    final skin = DesktopSkin.of(context);
    final solid = LowPerfScope.isSolidSurface(context);
    final onCard =
        onCardOverride || DesktopSurfaceContext.isOnCardSurface(context);
    final backdropActive =
        !onCard && DesktopShellScope.isBackdropActive(context);

    if (!backdropActive) {
      return DesktopControlSurfaceStyle(
        useGlassBlur: false,
        blur: 0,
        saturation: 1,
        onWallpaper: false,
        onDarkBackdrop: false,
        solidOverBackdrop: false,
        fill:
            !skin.isDark && onCard
                ? DesktopPalette.lightCardControlFill
                : (subtle ? skin.raise : skin.raise2),
        hoverFill:
            !skin.isDark && onCard
                ? DesktopPalette.lightCardControlHover
                : (subtle ? skin.raise2 : skin.raise3),
        focusFill:
            !skin.isDark && onCard
                ? DesktopPalette.lightCardFieldFocus
                : skin.raise2,
        border:
            !skin.isDark && onCard
                ? DesktopPalette.lightMatteSegTrackBorder
                : skin.line,
        hoverBorder: skin.line2,
        segTrackFill:
            skin.isDark
                ? (onCard
                    ? (subtle
                        ? DesktopPalette.darkCardSegTrackSubtle
                        : DesktopPalette.darkCardSegTrack)
                    : DesktopPalette.darkMatteSegTrack)
                : (subtle
                    ? DesktopPalette.lightMatteSegTrackSubtle
                    : DesktopPalette.lightMatteSegTrack),
        segThumbFill:
            skin.isDark
                ? DesktopPalette.darkMatteSegThumb
                : (subtle
                    ? DesktopPalette.lightMatteSegThumbSubtle
                    : DesktopPalette.lightMatteSegThumb),
        segThumbBorder:
            skin.isDark
                ? DesktopPalette.darkMatteSegThumbBorder
                : DesktopPalette.lightMatteSegThumbBorder,
        segThumbShadow:
            skin.isDark
                ? Colors.black.withValues(alpha: 0.24)
                : DesktopPalette.lightMatteSegThumbShadow,
        text: skin.text,
        textMuted: skin.text2,
        accent: skin.accent,
      );
    }

    if (solid) {
      return DesktopControlSurfaceStyle(
        useGlassBlur: false,
        blur: 0,
        saturation: 1,
        onWallpaper: true,
        onDarkBackdrop: false,
        solidOverBackdrop: true,
        fill: skin.panelSolid,
        hoverFill:
            skin.isDark
                ? DesktopPalette.darkSolidSegThumb
                : DesktopPalette.bgLight,
        focusFill: skin.panelSolid,
        border: skin.line2,
        hoverBorder: skin.line2,
        segTrackFill: skin.isDark ? skin.panelSolid : DesktopPalette.bgLight,
        segThumbFill:
            skin.isDark
                ? DesktopPalette.darkSolidSegThumb
                : DesktopPalette.lightMatteSegThumb,
        segThumbBorder:
            skin.isDark
                ? DesktopPalette.darkMatteSegThumbBorder
                : DesktopPalette.lightMatteSegThumbBorder,
        segThumbShadow:
            skin.isDark
                ? Colors.black.withValues(alpha: 0.30)
                : DesktopPalette.lightMatteSegThumbShadow,
        text: skin.text,
        textMuted: skin.text2,
        accent: skin.accent,
        surfaceShadows: skin.isDark ? _solidDarkShadows : _solidLightShadows,
      );
    }

    final useLightInk = DesktopShellScope.resolvedBackdropInkIsLight(
      context,
      isDarkTheme: skin.isDark,
      topZone: topZone,
    );

    if (useLightInk) {
      if (!skin.isDark) {
        return DesktopControlSurfaceStyle(
          useGlassBlur: true,
          blur: 14,
          saturation: 1.24,
          onWallpaper: true,
          onDarkBackdrop: true,
          solidOverBackdrop: false,
          fill:
              subtle
                  ? DesktopPalette.lightOnDarkGlassControlSubtle
                  : DesktopPalette.lightOnDarkGlassControlFill,
          hoverFill: DesktopPalette.lightOnDarkGlassControlHover,
          focusFill: DesktopPalette.lightOnDarkGlassControlHover,
          border: DesktopPalette.lightOnDarkGlassControlBorder,
          hoverBorder: Colors.white.withValues(alpha: 0.42),
          segTrackFill:
              subtle
                  ? DesktopPalette.lightOnDarkGlassControlSubtle
                  : DesktopPalette.lightOnDarkGlassControlFill,
          segThumbFill: DesktopPalette.lightOnDarkGlassSegThumb,
          segThumbBorder: DesktopPalette.lightOnDarkGlassControlBorder,
          segThumbShadow: Colors.black.withValues(alpha: 0.22),
          text: DesktopPalette.wallpaperControlInk,
          textMuted: DesktopPalette.wallpaperControlInk.withValues(alpha: 0.80),
          accent: skin.brightAccent,
          textShadows: _glassTextShadows,
        );
      }

      return DesktopControlSurfaceStyle(
        useGlassBlur: true,
        blur: 14,
        saturation: 1.22,
        onWallpaper: true,
        onDarkBackdrop: true,
        solidOverBackdrop: false,
        fill:
            subtle
                ? DesktopPalette.darkGlassControlSubtle
                : DesktopPalette.darkGlassControlFill,
        hoverFill: DesktopPalette.darkGlassControlHover,
        focusFill: DesktopPalette.darkGlassControlHover,
        border: DesktopPalette.darkGlassControlBorder,
        hoverBorder: DesktopPalette.darkGlassControlBorderHover,
        segTrackFill:
            subtle
                ? DesktopPalette.darkGlassControlSubtle
                : DesktopPalette.darkGlassControlFill,
        segThumbFill: DesktopPalette.darkGlassSegThumb,
        segThumbBorder: DesktopPalette.darkGlassSegThumbBorder,
        segThumbShadow: Colors.black.withValues(alpha: 0.28),
        text: DesktopPalette.wallpaperControlInk,
        textMuted: DesktopPalette.quietWindowInk.withValues(alpha: 0.74),
        accent: skin.accent,
        textShadows: _glassTextShadows,
      );
    }

    return DesktopControlSurfaceStyle(
      useGlassBlur: true,
      blur: 14,
      saturation: 1.18,
      onWallpaper: true,
      onDarkBackdrop: false,
      solidOverBackdrop: false,
      fill:
          subtle
              ? DesktopPalette.brightGlassControlSubtle
              : DesktopPalette.brightGlassControlFill,
      hoverFill: DesktopPalette.brightGlassControlHover,
      focusFill: DesktopPalette.brightGlassControlHover,
      border: DesktopPalette.brightGlassControlBorder,
      hoverBorder: DesktopPalette.raiseBaseLight.withValues(alpha: 0.24),
      segTrackFill:
          subtle
              ? DesktopPalette.brightGlassControlSubtle
              : DesktopPalette.brightGlassControlFill,
      segThumbFill: DesktopPalette.brightGlassSegThumb,
      segThumbBorder: Colors.white.withValues(alpha: 0.85),
      segThumbShadow: DesktopPalette.brightGlassSegThumbShadow,
      text: DesktopPalette.canvasDarkText,
      textMuted: DesktopPalette.canvasDarkText2,
      accent: skin.deepAccent,
    );
  }
}
