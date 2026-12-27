part of 'profile_page.dart';

/// 主题与外观（严格对齐原型 `Settings.tsx:115-167` 五张 `.m-card` 分组卡片：
/// 主题 / 强调色 / 语言与字号（仅 4 档）/ 质感与氛围 / 天气）。
class _PmAppearanceSection extends ConsumerWidget {
  const _PmAppearanceSection();

  /// 移动端仅暴露原型 4 档字号：小（90%）、默认（100%）、大（110%）、特大（120%）。
  static const List<FontScalePreset> _mobileTextSizes = <FontScalePreset>[
    FontScalePreset.compact,
    FontScalePreset.standard,
    FontScalePreset.scale110,
    FontScalePreset.scale120,
  ];

  FontScalePreset _resolveMobileTextSize(FontScalePreset current) {
    if (_mobileTextSizes.contains(current)) {
      return current;
    }
    return switch (current) {
      FontScalePreset.scale85 => FontScalePreset.compact,
      FontScalePreset.followSystem ||
      FontScalePreset.scale95 ||
      FontScalePreset.scale105 => FontScalePreset.standard,
      FontScalePreset.comfortable => FontScalePreset.scale110,
      FontScalePreset.large => FontScalePreset.scale120,
      _ => FontScalePreset.standard,
    };
  }

  String _mobileTextSizeLabel(BuildContext context, FontScalePreset preset) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return switch (preset) {
      FontScalePreset.compact => isZh ? '小' : 'Small',
      FontScalePreset.standard => isZh ? '默认' : 'Default',
      FontScalePreset.scale110 => isZh ? '大' : 'Large',
      FontScalePreset.scale120 => isZh ? '特大' : 'XL',
      _ => isZh ? '默认' : 'Default',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final themeMode = ref.watch(appearanceControllerProvider);
    final languageCode = ref.watch(localeControllerProvider);
    final fontScalePreset = _resolveMobileTextSize(
      ref.watch(fontScaleControllerProvider),
    );
    final appearance = ref.watch(desktopAppearanceProvider);
    final appearanceController = ref.read(desktopAppearanceProvider.notifier);
    const themeOrder = <ThemeMode>[
      ThemeMode.dark,
      ThemeMode.light,
      ThemeMode.system,
    ];
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        MobileSettingsGroupCard(
          title: l10n.profileThemeLabel,
          padding: const EdgeInsets.all(14),
          showDividers: false,
          children: [
            Row(
              children: [
                for (var i = 0; i < themeOrder.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _PmThemePreviewCard(
                      mode: themeOrder[i],
                      selected: themeMode == themeOrder[i],
                      label: switch (themeOrder[i]) {
                        ThemeMode.system => l10n.settingsThemeSystem,
                        ThemeMode.light => l10n.settingsThemeLight,
                        ThemeMode.dark => l10n.settingsThemeDark,
                      },
                      onTap: () {
                        OmniHaptic.tap();
                        ref
                            .read(appearanceControllerProvider.notifier)
                            .setThemeMode(themeOrder[i]);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 22),
        MobileSettingsGroupCard(
          title:
              Localizations.localeOf(context).languageCode == 'zh'
                  ? '主题强调色'
                  : 'Accent',
          padding: const EdgeInsets.all(14),
          showDividers: false,
          children: [
            Row(
              children: [
                for (var i = 0; i < DesktopAccent.values.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _PmAccentSwatchCard(
                      accent: DesktopAccent.values[i],
                      selected: appearance.accent == DesktopAccent.values[i],
                      onTap: () {
                        OmniHaptic.tap();
                        unawaited(
                          appearanceController.setAccent(
                            DesktopAccent.values[i],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 22),
        MobileSettingsGroupCard(
          title: '${l10n.profileLanguageLabel} · ${l10n.profileFontScaleLabel}',
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.profileLanguageLabel,
                    style: TextStyle(
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  MobileAppearanceOptions<String>(
                    columns: 2,
                    values: const ['en', 'zh'],
                    selected: languageCode,
                    semanticLabel: l10n.profileLanguageLabel,
                    labelBuilder: (code) => code == 'zh' ? '简体中文' : 'English',
                    onSelected:
                        (code) => ref
                            .read(localeControllerProvider.notifier)
                            .setLanguage(code),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.profileFontScaleLabel,
                    style: TextStyle(
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  MobileAppearanceOptions<FontScalePreset>(
                    columns: 4,
                    values: _mobileTextSizes,
                    selected: fontScalePreset,
                    semanticLabel: l10n.profileFontScaleLabel,
                    labelBuilder:
                        (preset) => _mobileTextSizeLabel(context, preset),
                    onSelected:
                        (preset) => unawaited(
                          ref
                              .read(fontScaleControllerProvider.notifier)
                              .setPreset(preset),
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        MobileSettingsGroupCard(
          title: l10n.mobileChromeAtmosphereLabel,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.mobileChromeSurfaceLabel,
                    style: TextStyle(
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.mobileChromeSurfaceHint,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.bodySmall,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  MobileAppearanceOptions<bool>(
                    columns: 2,
                    values: const [false, true],
                    selected: appearance.mobileChromeSolid,
                    semanticLabel: l10n.mobileChromeSurfaceLabel,
                    labelBuilder:
                        (solid) =>
                            solid
                                ? l10n.mobileChromeSurfaceSolid
                                : l10n.mobileChromeSurfaceGlass,
                    onSelected:
                        (solid) => unawaited(
                          appearanceController.setMobileChromeSolid(solid),
                        ),
                  ),
                ],
              ),
            ),
            _PmRow(
              icon: Icons.motion_photos_off_outlined,
              label: l10n.desktopReduceMotion,
              subtitle: l10n.desktopReduceMotionHint,
              showChevron: false,
              showDivider: false,
              trailing: _PmSwitch(
                value: appearance.reduceMotion,
                onChanged:
                    (value) =>
                        unawaited(appearanceController.setReduceMotion(value)),
              ),
            ),
            _PmRow(
              icon: Icons.vibration_rounded,
              label: l10n.settingsHapticsLabel,
              subtitle: l10n.settingsHapticsHint,
              showChevron: false,
              showDivider: false,
              trailing: _PmSwitch(
                value: ref.watch(hapticsEnabledProvider),
                onChanged: (value) {
                  unawaited(
                    ref.read(hapticsEnabledProvider.notifier).setEnabled(value),
                  );
                  if (value) {
                    OmniHaptic.tap();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        MobileSettingsGroupCard(
          title: l10n.weatherSettingsTitle,
          padding: const EdgeInsets.all(16),
          showDividers: false,
          children: const [_PmWeatherSection(embedded: true)],
        ),
      ],
    );
  }
}

/// 原型 `.m-theme` 视觉主题预览卡（暗色 / 浅色 / 跟随系统 50-50 双分）。
class _PmThemePreviewCard extends StatelessWidget {
  const _PmThemePreviewCard({
    required this.mode,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final ThemeMode mode;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final darkBg = MobileEnvPalette.dark.stage;
    final lightBg = MobileEnvPalette.light.stage;
    final lineColor =
        mode == ThemeMode.light
            ? MobileEnvPalette.light.line25
            : MobileEnvPalette.dark.line25;
    final preview = Container(
      height: 56,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border:
            mode == ThemeMode.light
                ? Border.all(color: MobileEnvPalette.light.line15)
                : null,
        color:
            mode == ThemeMode.light
                ? lightBg
                : mode == ThemeMode.dark
                ? darkBg
                : null,
        gradient:
            mode == ThemeMode.system
                ? LinearGradient(
                  colors: [darkBg, darkBg, lightBg, lightBg],
                  stops: const [0.0, 0.5, 0.5, 1.0],
                )
                : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FractionallySizedBox(
            widthFactor: 0.55,
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: env.accent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 5,
            decoration: BoxDecoration(
              color: lineColor,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 5),
          FractionallySizedBox(
            widthFactor: 0.78,
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: lineColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.resolve(context, MotionToken.fast),
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
          decoration: BoxDecoration(
            color: env.surfaceTint,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? env.accent : env.line09,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              preview,
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                  color: env.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 原型 `.m-swatches` 4 列具名强调色卡（28×28 色圆 + 名称 + 2px 选中框）。
class _PmAccentSwatchCard extends StatelessWidget {
  const _PmAccentSwatchCard({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final DesktopAccent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final swatchColor = accent.resolve(
      isDark: env.brightness == Brightness.dark,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: accent.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? env.accent.withValues(alpha: 0.12) : env.surfaceTint,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? env.accent : env.line09,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: swatchColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  accent.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
