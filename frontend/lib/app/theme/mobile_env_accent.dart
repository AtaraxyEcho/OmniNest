import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/domain/appearance_accent.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 为 [MobileEnvPalette] 叠加指定强调色档位（`sage` 直接复用原基准常量）。
///
/// 保持暗底 / 浅纸基底中性色族不变，按明暗与摄影档同步重算全部强调相关角色，
/// 确保所有实底与填充组合的对比度达到 WCAG AA/AAA。
MobileEnvPalette applyMobileEnvAccent(
  MobileEnvPalette base,
  DesktopAccent accent, {
  bool photographic = false,
}) {
  if (accent == DesktopAccent.sage) {
    return base;
  }
  final spec = _specs[accent]!;
  if (base.brightness != Brightness.light) {
    final c = spec.dark;
    return base.withOverrides(
      accent: c.accent,
      accentInk: c.accent,
      onAccent: c.onAccent,
      onAccentDeep: c.onAccent,
      actionFill: c.accent,
      actionFillInk: c.onAccent,
      segmentActiveBg: c.accent,
      segmentActiveInk: c.onAccent,
      settingIconBg: c.accent.withValues(alpha: 0.08),
      switchOn: c.accent,
      switchKnobOn: c.onAccent,
      featureHeroStart: c.accent.withValues(alpha: 0.10),
      featureHeroLine: c.accent.withValues(alpha: 0.16),
      featureHeroIconBg: c.accent.withValues(alpha: 0.09),
      selectionBar: c.selectionBar,
      onSelectionBar: c.onAccent,
    );
  }
  final c = spec.light;
  return base.withOverrides(
    eyebrowInk: photographic ? null : c.ink,
    accent: c.fill,
    accentInk: c.ink,
    onAccent: c.onFill,
    onAccentDeep: c.onFill,
    actionFill: photographic ? c.fill : c.strongFill,
    actionFillInk: photographic ? c.onPastel : c.onStrongFill,
    settingIconBg: c.fill.withValues(alpha: 0.34),
    segmentActiveInk: c.onPastel,
    switchOn: c.switchOn,
    featureHeroStart: spec.dark.accent.withValues(alpha: 0.10),
    featureHeroLine: c.ink.withValues(alpha: 0.16),
    featureHeroIconBg: spec.dark.accent.withValues(alpha: 0.09),
    selectionBar: c.fill,
    onSelectionBar: c.onPastel,
    buttonInk: c.fill,
    onButtonInk: c.onPastel,
  );
}

class _DarkAccentColors {
  const _DarkAccentColors({
    required this.accent,
    required this.onAccent,
    required this.selectionBar,
  });

  final Color accent;
  final Color onAccent;
  final Color selectionBar;
}

class _LightAccentColors {
  const _LightAccentColors({
    required this.fill,
    required this.onFill,
    required this.onPastel,
    required this.ink,
    required this.strongFill,
    required this.onStrongFill,
    required this.switchOn,
  });

  final Color fill;
  final Color onFill;
  final Color onPastel;
  final Color ink;
  final Color strongFill;
  final Color onStrongFill;
  final Color switchOn;
}

typedef _AccentSpec = ({_DarkAccentColors dark, _LightAccentColors light});

const Map<DesktopAccent, _AccentSpec> _specs = {
  DesktopAccent.mist: (
    dark: _DarkAccentColors(
      accent: Color(0xFFA9C6E8),
      onAccent: Color(0xFF101924),
      selectionBar: Color(0xFFB6CFF0),
    ),
    light: _LightAccentColors(
      fill: Color(0xFFC8DCF2),
      onFill: Color(0xFF13202E),
      onPastel: Color(0xFF132B45),
      ink: Color(0xFF265380),
      strongFill: Color(0xFF224E79),
      onStrongFill: Color(0xFFF5F8FC),
      switchOn: Color(0xFF2E6191),
    ),
  ),
  DesktopAccent.copper: (
    dark: _DarkAccentColors(
      accent: Color(0xFFE2B68E),
      onAccent: Color(0xFF24160B),
      selectionBar: Color(0xFFE8C19C),
    ),
    light: _LightAccentColors(
      fill: Color(0xFFEED4BC),
      onFill: Color(0xFF2A190C),
      onPastel: Color(0xFF361C06),
      ink: Color(0xFF7D4514),
      strongFill: Color(0xFF753F10),
      onStrongFill: Color(0xFFFCF8F4),
      switchOn: Color(0xFF874D1B),
    ),
  ),
  DesktopAccent.iris: (
    dark: _DarkAccentColors(
      accent: Color(0xFFC2B6E8),
      onAccent: Color(0xFF18132B),
      selectionBar: Color(0xFFCCC2EE),
    ),
    light: _LightAccentColors(
      fill: Color(0xFFDCD5F4),
      onFill: Color(0xFF1E1833),
      onPastel: Color(0xFF251B4D),
      ink: Color(0xFF523FA0),
      strongFill: Color(0xFF4C3A96),
      onStrongFill: Color(0xFFF8F7FD),
      switchOn: Color(0xFF5C49AC),
    ),
  ),
};
