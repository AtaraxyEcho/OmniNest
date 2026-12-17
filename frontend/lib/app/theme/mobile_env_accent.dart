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
      switchKnobOn: const Color(0xFFFFFFFF),
      featureHeroStart: c.accent.withValues(alpha: 0.10),
      featureHeroLine: c.accent.withValues(alpha: 0.16),
      featureHeroIconBg: c.accent.withValues(alpha: 0.09),
      selectionBar: c.selectionBar,
      onSelectionBar: c.onAccent,
    );
  }
  final c = spec.light;
  return base.withOverrides(
    eyebrowInk: c.ink,
    accent: c.fill,
    accentInk: c.ink,
    onAccent: c.onFill,
    onAccentDeep: c.onFill,
    actionFill: c.fill,
    actionFillInk: c.onFill,
    segmentActiveBg: c.fill,
    settingIconBg: c.fill.withValues(alpha: 0.34),
    segmentActiveInk: c.onFill,
    switchOn: c.switchOn,
    featureHeroStart: spec.dark.accent.withValues(alpha: 0.10),
    featureHeroLine: c.ink.withValues(alpha: 0.16),
    featureHeroIconBg: spec.dark.accent.withValues(alpha: 0.09),
    selectionBar: c.fill,
    onSelectionBar: c.onFill,
    buttonInk: const Color(0xFFFFFFFF),
    onButtonInk: const Color(0xFF121814),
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
    required this.ink,
    required this.switchOn,
  });

  final Color fill;
  final Color onFill;
  final Color ink;
  final Color switchOn;
}

typedef _AccentSpec = ({_DarkAccentColors dark, _LightAccentColors light});

const Map<DesktopAccent, _AccentSpec> _specs = {
  DesktopAccent.mist: (
    dark: _DarkAccentColors(
      accent: Color(0xFF8FB2D6),
      onAccent: Color(0xFF0E1722),
      selectionBar: Color(0xFF8FB2D6),
    ),
    light: _LightAccentColors(
      fill: Color(0xFF8FB2D6),
      onFill: Color(0xFF0E1722),
      ink: Color(0xFF3A6694),
      switchOn: Color(0xFF8FB2D6),
    ),
  ),
  DesktopAccent.copper: (
    dark: _DarkAccentColors(
      accent: Color(0xFFD6A67A),
      onAccent: Color(0xFF1F140A),
      selectionBar: Color(0xFFD6A67A),
    ),
    light: _LightAccentColors(
      fill: Color(0xFFD6A67A),
      onFill: Color(0xFF1F140A),
      ink: Color(0xFF945724),
      switchOn: Color(0xFFD6A67A),
    ),
  ),
  DesktopAccent.iris: (
    dark: _DarkAccentColors(
      accent: Color(0xFFA99BD8),
      onAccent: Color(0xFF161224),
      selectionBar: Color(0xFFA99BD8),
    ),
    light: _LightAccentColors(
      fill: Color(0xFFA99BD8),
      onFill: Color(0xFF161224),
      ink: Color(0xFF6552A8),
      switchOn: Color(0xFFA99BD8),
    ),
  ),
};
