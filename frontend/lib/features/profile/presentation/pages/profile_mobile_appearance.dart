part of 'profile_page.dart';

/// 主题与外观：共享跨端强调色、密度、动效及语言字号偏好。
class _PmAppearanceSection extends ConsumerWidget {
  const _PmAppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final themeMode = ref.watch(appearanceControllerProvider);
    final languageCode = ref.watch(localeControllerProvider);
    final fontScalePreset = ref.watch(fontScaleControllerProvider);
    final appearance = ref.watch(desktopAppearanceProvider);
    final appearanceController = ref.read(desktopAppearanceProvider.notifier);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        _PmGroupLabel(l10n.profileThemeLabel),
        MobileAppearanceOptions<ThemeMode>(
          values: ThemeMode.values,
          selected: themeMode,
          semanticLabel: l10n.profileThemeLabel,
          labelBuilder:
              (mode) => switch (mode) {
                ThemeMode.system => l10n.settingsThemeSystem,
                ThemeMode.light => l10n.settingsThemeLight,
                ThemeMode.dark => l10n.settingsThemeDark,
              },
          onSelected:
              (mode) => ref
                  .read(appearanceControllerProvider.notifier)
                  .setThemeMode(mode),
        ),
        const SizedBox(height: 20),
        _PmGroupLabel(l10n.profileLanguageLabel),
        MobileAppearanceOptions<String>(
          values: const ['zh', 'en'],
          selected: languageCode,
          semanticLabel: l10n.profileLanguageLabel,
          labelBuilder: (code) => code == 'zh' ? '中文' : 'English',
          onSelected:
              (code) =>
                  ref.read(localeControllerProvider.notifier).setLanguage(code),
        ),
        const SizedBox(height: 20),
        _PmGroupLabel(l10n.profileFontScaleLabel),
        MobileAppearanceOptions<FontScalePreset>(
          values: FontScalePreset.values,
          selected: fontScalePreset,
          semanticLabel: l10n.profileFontScaleLabel,
          labelBuilder: (preset) => fontScalePresetLabel(l10n, preset),
          onSelected:
              (preset) => unawaited(
                ref
                    .read(fontScaleControllerProvider.notifier)
                    .setPreset(preset),
              ),
        ),
        const SizedBox(height: 20),
        _PmGroupLabel(l10n.desktopAppearance),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Wrap(
            spacing: 14,
            runSpacing: 10,
            children: [
              for (final accent in DesktopAccent.values)
                Semantics(
                  button: true,
                  selected: appearance.accent == accent,
                  label: accent.label,
                  child: InkWell(
                    onTap:
                        () => unawaited(appearanceController.setAccent(accent)),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              appearance.accent == accent
                                  ? context.env.accentInk
                                  : context.env.line12,
                          width: appearance.accent == accent ? 2 : 1,
                        ),
                      ),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.resolve(
                            isDark:
                                Theme.of(context).brightness == Brightness.dark,
                          ),
                        ),
                        child:
                            appearance.accent == accent
                                ? Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: context.env.onAccent,
                                )
                                : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _PmRow(
          icon: Icons.density_medium_rounded,
          label: l10n.desktopCompactDensity,
          subtitle: l10n.desktopCompactHint,
          trailing: _PmSwitch(
            value: appearance.compact,
            onChanged:
                (value) => unawaited(appearanceController.setCompact(value)),
          ),
        ),
        _PmRow(
          icon: Icons.motion_photos_off_outlined,
          label: l10n.desktopReduceMotion,
          subtitle: l10n.desktopReduceMotionHint,
          trailing: _PmSwitch(
            value: appearance.reduceMotion,
            onChanged:
                (value) =>
                    unawaited(appearanceController.setReduceMotion(value)),
          ),
        ),
      ],
    );
  }
}
