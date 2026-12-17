import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/feature/admin_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/workstation_skin.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// Admin 模块“建筑极简主义工位”皮肤。
///
/// 视觉特征：Zinc 中性冷灰阶、0px 纯直角、
/// 1px 细线边框、零阴影零渐变、语义状态色仅用于状态点/状态线/小徽章。
/// 公共色板与组件主题由 core/theme/workstation_skin.dart 提供，
/// 此处将 WorkstationPalette 映射为 AdminColors 扩展的 Zinc 取值。
abstract final class AdminWorkstationPalette {
  static const AdminColors darkColors = AdminColors(
    surface: WorkstationPalette.canvasDark,
    surfaceContainerLowest: WorkstationPalette.canvasDark,
    surfaceContainerLow: WorkstationPalette.surfaceLowDark,
    surfaceContainer: WorkstationPalette.containerDark,
    surfaceContainerHigh: WorkstationPalette.containerHighDark,
    surfaceContainerHighest: WorkstationPalette.hoverDark,
    onSurface: WorkstationPalette.textPrimaryDark,
    onSurfaceVariant: WorkstationPalette.textSecondaryDark,
    primary: WorkstationPalette.textPrimaryDark,
    primaryContainer: WorkstationPalette.hoverDark,
    secondary: WorkstationPalette.textSecondaryDark,
    tertiary: WorkstationPalette.cyan,
    error: WorkstationPalette.rose,
    outlineVariant: WorkstationPalette.lineDark,
    success: WorkstationPalette.emerald,
    warning: WorkstationPalette.amber,
    info: WorkstationPalette.cyan,
  );

  static const AdminColors lightColors = AdminColors(
    surface: WorkstationPalette.canvasLight,
    surfaceContainerLowest: WorkstationPalette.containerLight,
    surfaceContainerLow: WorkstationPalette.surfaceLowLight,
    surfaceContainer: WorkstationPalette.containerLight,
    surfaceContainerHigh: WorkstationPalette.containerHighLight,
    surfaceContainerHighest: WorkstationPalette.hoverLight,
    onSurface: WorkstationPalette.textPrimaryLight,
    onSurfaceVariant: WorkstationPalette.textSecondaryLight,
    primary: WorkstationPalette.textPrimaryLight,
    primaryContainer: WorkstationPalette.hoverLight,
    secondary: WorkstationPalette.textSecondaryLight,
    tertiary: WorkstationPalette.cyanDeep,
    error: WorkstationPalette.roseDeep,
    outlineVariant: WorkstationPalette.lineLight,
    success: WorkstationPalette.emeraldDeep,
    warning: WorkstationPalette.amberDeep,
    info: WorkstationPalette.cyanDeep,
  );

  static AdminColors colorsOf(Brightness brightness) {
    return brightness == Brightness.dark ? darkColors : lightColors;
  }
}

/// 将全局主题转换为 Admin 工位主题并在子树生效。
///
/// 用法：包裹 AdminShell 根部。ColorScheme、组件形状（全直角）、
/// AdminColors 扩展在此处统一替换；对话框等经由 context 打开的浮层
/// 会继承捕获的主题。
class AdminWorkstationScope extends StatelessWidget {
  const AdminWorkstationScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    if (DesktopShellScope.isHosted(context)) {
      final skin = DesktopSkin.of(context);
      final solidSurface = LowPerfScope.isSolidSurface(context);
      final cardSurface = skin.cardSurfaceFor(solid: solidSurface);
      final admin = AdminColors(
        surface: skin.bg,
        surfaceContainerLowest: skin.bg,
        surfaceContainerLow: cardSurface,
        surfaceContainer: cardSurface,
        surfaceContainerHigh: skin.raise,
        surfaceContainerHighest: skin.raise2,
        onSurface: skin.text,
        onSurfaceVariant: skin.text2,
        primary: skin.accent,
        primaryContainer: skin.accentWash(0.14),
        secondary: skin.text2,
        tertiary: skin.accent,
        error: skin.isDark ? skin.bad : DesktopPalette.tagBadLight,
        outlineVariant: skin.line,
        success: skin.isDark ? skin.ok : DesktopPalette.tagOkLight,
        warning: skin.isDark ? skin.warm : DesktopPalette.tagWarnLight,
        info: skin.accent,
      );
      final extensions = base.extensions.values
        .where((ext) => ext is! AdminColors)
        .toList(growable: true)..add(admin);
      return Theme(
        data: base.copyWith(
          colorScheme: base.colorScheme.copyWith(
            surface: cardSurface,
            surfaceContainerLowest: skin.bg,
            surfaceContainerLow: cardSurface,
            surfaceContainer: cardSurface,
            surfaceContainerHigh: skin.raise,
            surfaceContainerHighest: skin.raise2,
            onSurface: skin.text,
            onSurfaceVariant: skin.text2,
            primary: skin.accent,
            onPrimary: skin.accentInk,
            outlineVariant: skin.line,
            error: skin.isDark ? skin.bad : DesktopPalette.tagBadLight,
          ),
          extensions: extensions,
        ),
        child: child,
      );
    }
    final width = MediaQuery.maybeSizeOf(context)?.width;
    final isMobileOrTablet =
        width != null && width < ResponsiveBreakpoints.workbenchRail;
    if (isMobileOrTablet) {
      return MobileEnvironmentScope(
        child: Builder(
          builder: (envContext) {
            final envBase = Theme.of(envContext);
            final env = envContext.env;
            final admin = AdminColors(
              surface: env.stageSolid,
              surfaceContainerLowest: env.stageSolid,
              surfaceContainerLow: env.sheetSolid,
              surfaceContainer: env.surfaceTint,
              surfaceContainerHigh: env.line09,
              surfaceContainerHighest: env.line13,
              onSurface: env.ink,
              onSurfaceVariant: env.inkMuted,
              primary: env.accentInk,
              primaryContainer: env.surfaceTint,
              secondary: env.inkMuted,
              tertiary: env.accentInk,
              error: env.statusDanger,
              outlineVariant: env.line13,
              success: env.accentInk,
              warning: env.statusWarning,
              info: env.accentInk,
            );
            final scheme = envBase.colorScheme.copyWith(
              brightness: env.brightness,
              surface: env.stageSolid,
              surfaceContainerLowest: env.stageSolid,
              surfaceContainerLow: env.sheetSolid,
              surfaceContainer: env.surfaceTint,
              surfaceContainerHigh: env.line09,
              surfaceContainerHighest: env.line13,
              onSurface: env.ink,
              onSurfaceVariant: env.inkMuted,
              primary: env.actionFill,
              onPrimary: env.actionFillInk,
              primaryContainer: env.surfaceTint,
              onPrimaryContainer: env.ink,
              secondary: env.inkMuted,
              outline: env.line25,
              outlineVariant: env.line13,
              error: env.statusDanger,
            );
            final extensions = envBase.extensions.values
              .where((ext) => ext is! AdminColors)
              .toList(growable: true)..add(admin);
            final cardShape = RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: env.line13),
            );
            final controlShape = RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            );
            final data = envBase.copyWith(
              colorScheme: scheme,
              scaffoldBackgroundColor: env.stageSolid,
              canvasColor: env.stageSolid,
              cardColor: env.sheetSolid,
              dividerColor: env.line13,
              textTheme: envBase.textTheme.apply(
                bodyColor: env.ink,
                displayColor: env.ink,
              ),
              iconTheme: envBase.iconTheme.copyWith(color: env.inkMuted),
              cardTheme: envBase.cardTheme.copyWith(
                color: env.sheetSolid,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                shape: cardShape,
              ),
              dialogTheme: envBase.dialogTheme.copyWith(
                backgroundColor: env.sheetSolid,
                surfaceTintColor: Colors.transparent,
                shape: cardShape,
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: FilledButton.styleFrom(shape: controlShape),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: OutlinedButton.styleFrom(
                  foregroundColor: env.ink,
                  side: BorderSide(color: env.line13),
                  shape: controlShape,
                ),
              ),
              inputDecorationTheme: envBase.inputDecorationTheme.copyWith(
                filled: true,
                fillColor: env.surfaceTint,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: env.line13),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: env.line13),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: env.accentInk),
                ),
              ),
              extensions: extensions,
            );
            return Theme(data: data, child: child);
          },
        ),
      );
    }
    final brightness = base.brightness;
    final scheme = WorkstationPalette.schemeOf(brightness);
    final admin = AdminWorkstationPalette.colorsOf(brightness);
    final data = workstationThemeData(
      base: base,
      scheme: scheme,
      overlayExtensions: <ThemeExtension<dynamic>>[admin],
      progressAccent: WorkstationPalette.emerald,
    );
    return Theme(data: data, child: child);
  }
}
