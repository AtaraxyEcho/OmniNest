part of 'profile_page.dart';

/// 天气：共享位置偏好、防抖城市建议、设备定位、实时刷新与温标。
class _PmWeatherSection extends ConsumerStatefulWidget {
  const _PmWeatherSection({this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<_PmWeatherSection> createState() => _PmWeatherSectionState();
}

class _PmWeatherSectionState extends ConsumerState<_PmWeatherSection> {
  final _city = TextEditingController();
  final _cityFocus = FocusNode();
  bool _dirty = false;
  bool _saving = false;
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    _city.text = ref.read(weatherLocationProvider).asData?.value ?? '';
  }

  @override
  void dispose() {
    _city.dispose();
    _cityFocus.dispose();
    super.dispose();
  }

  void _onCityChanged(String value) {
    final language = Localizations.localeOf(context).languageCode;
    final hasQuery = value.trim().length >= 2;
    setState(() {
      _dirty = true;
      _showSuggestions = hasQuery;
    });
    if (hasQuery) {
      ref.read(mobileWeatherSearchProvider.notifier).search(value, language);
    } else {
      ref.read(mobileWeatherSearchProvider.notifier).clear();
    }
  }

  void _selectSuggestion(WeatherCitySuggestion city) {
    _city.text = city.name;
    _city.selection = TextSelection.collapsed(offset: city.name.length);
    _cityFocus.unfocus();
    ref.read(mobileWeatherSearchProvider.notifier).clear();
    setState(() {
      _dirty = false;
      _showSuggestions = false;
    });
    // 选定候选城市后立即保存，避免用户误以为已生效却漏点保存按钮（对齐 Settings.tsx:177）。
    unawaited(_save(city.name));
  }

  Future<void> _save(String? value) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _showSuggestions = false;
    });
    ref.read(mobileWeatherSearchProvider.notifier).clear();
    try {
      await ref.read(weatherLocationProvider.notifier).save(value);
      if (!mounted) return;
      ref.invalidate(realtimeWeatherProvider);
      ref.invalidate(userLocationProvider);
      setState(() {
        _dirty = false;
        _city.text = value ?? '';
      });
      showOmniFeedback(context, l10n.weatherSettingsSaved);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.weatherSettingsSaveLocation, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final location = ref.watch(weatherLocationProvider);
    final weather = ref.watch(realtimeWeatherProvider);
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final suggestions = ref.watch(mobileWeatherSearchProvider);
    ref.listen(weatherLocationProvider, (previous, next) {
      final value = next.asData?.value;
      if (!_dirty && !_cityFocus.hasFocus && next.hasValue) {
        _city.text = value ?? '';
      }
    });
    final children = <Widget>[
      if (!widget.embedded) _PmGroupLabel(l10n.weatherSettingsTitle),
      _PmTextField(
        label: l10n.weatherSettingsLocation,
        controller: _city,
        focusNode: _cityFocus,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        maxLength: 120,
        onChanged: _onCityChanged,
        validator:
            (value) =>
                value?.trim().isEmpty == true
                    ? l10n.weatherSettingsLocationHint
                    : null,
      ),
      if (_showSuggestions && _city.text.trim().length >= 2) ...[
        const SizedBox(height: 8),
        suggestions.when(
          loading:
              () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  l10n.weatherCitySearching,
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    color: context.env.inkMuted,
                  ),
                ),
              ),
          error:
              (_, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  l10n.weatherCitySearchOffline,
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    color: context.env.statusDanger,
                  ),
                ),
              ),
          data:
              (cities) =>
                  cities.isEmpty
                      ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          l10n.weatherCityNoMatches,
                          style: TextStyle(
                            fontSize: AppTypography.labelMicro,
                            color: context.env.inkMuted,
                          ),
                        ),
                      )
                      : Container(
                        decoration: BoxDecoration(
                          color: context.env.surfaceTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.env.line09),
                        ),
                        child: Column(
                          children: [
                            for (final city in cities)
                              InkWell(
                                onTap: () => _selectSuggestion(city),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 17,
                                        color: context.env.inkMuted,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          city.name,
                                          style: TextStyle(
                                            fontSize: AppTypography.labelSmall,
                                            color: context.env.ink,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
        ),
      ],
      const SizedBox(height: 14),
      LayoutBuilder(
        builder: (context, constraints) {
          final saveBtn = _PmPrimaryButton(
            label: l10n.weatherSettingsSaveLocation,
            onPressed:
                _saving || !_dirty
                    ? null
                    : () => unawaited(_save(_city.text.trim())),
          );
          final deviceBtn = _PmSecondaryButton(
            label: l10n.weatherSettingsUseDevice,
            onPressed: _saving ? null : () => unawaited(_save(null)),
          );
          if (constraints.maxWidth >= 420) {
            return Row(
              children: [
                Expanded(child: saveBtn),
                const SizedBox(width: 10),
                Expanded(child: deviceBtn),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [saveBtn, const SizedBox(height: 8), deviceBtn],
          );
        },
      ),
      const SizedBox(height: 16),
      _PmGroupLabel(l10n.desktopSettingsUnits),
      MobileAppearanceOptions<bool>(
        values: const [false, true],
        selected: fahrenheit,
        semanticLabel: l10n.desktopSettingsUnits,
        labelBuilder: (value) => value ? '°F' : '°C',
        onSelected:
            (value) => unawaited(
              ref
                  .read(desktopAppearanceProvider.notifier)
                  .setWeatherFahrenheit(value),
            ),
      ),
      const SizedBox(height: 16),
      _PmWeatherStatus(
        weather: weather,
        fahrenheit: fahrenheit,
        onRefresh:
            weather.isLoading
                ? null
                : () {
                  OmniHaptic.tap();
                  ref.invalidate(userLocationProvider);
                  ref.invalidate(realtimeWeatherProvider);
                },
      ),
      if (location.hasError)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            l10n.profileWeatherCitySaveFailed(
              errorReason(location.error!, l10n),
            ),
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              color: context.env.statusDanger,
            ),
          ),
        ),
    ];
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }
    final hPad = _pmSectionHPad(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        hPad,
        8,
        hPad,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    );
  }
}

class _PmWeatherStatus extends StatelessWidget {
  const _PmWeatherStatus({
    required this.weather,
    required this.fahrenheit,
    this.onRefresh,
  });

  final AsyncValue<WeatherData> weather;
  final bool fahrenheit;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = weather.asData?.value;
    final status = switch (value?.status) {
      WeatherData.statusDisabled => l10n.weatherStatusDisabled,
      WeatherData.statusLocationNotFound => l10n.weatherStatusLocationMissing,
      WeatherData.statusUpstreamError => l10n.weatherStatusUpstreamFailed,
      _ when weather.hasError => l10n.weatherStatusUpstreamFailed,
      _ when weather.isLoading => l10n.weatherSettingsLoading,
      _ when value?.isDegraded == true => l10n.weatherStatusUpstreamFailed,
      _ => null,
    };
    final temperature =
        value == null
            ? null
            : formatWeatherTempValue(value.temp, fahrenheit: fahrenheit);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.env.line07,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.env.line09),
      ),
      child: Row(
        children: [
          Icon(
            value?.weatherIcon ?? Icons.cloud_outlined,
            size: 28,
            color: context.env.accentInk,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.weatherSettingsCurrentConditions,
                  style: TextStyle(
                    fontSize: AppTypography.labelMedium,
                    fontWeight: FontWeight.w600,
                    color: context.env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  status ??
                      '${value?.locationName ?? ''} · ${value?.text ?? ''}',
                  style: TextStyle(
                    fontSize: AppTypography.labelNano,
                    color: context.env.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (temperature != null && value?.isDegraded == false) ...[
            Text(
              '$temperature°${fahrenheit ? 'F' : 'C'}',
              style: TextStyle(
                fontSize: AppTypography.headlineSection,
                fontWeight: FontWeight.w500,
                color: context.env.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 10),
          ],
          if (onRefresh != null)
            Tooltip(
              message: l10n.desktopWeatherRefresh,
              child: MobilePressable(
                semanticLabel: l10n.desktopWeatherRefresh,
                onTap: onRefresh,
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.env.surfaceTint,
                    shape: BoxShape.circle,
                    border: Border.all(color: context.env.line10),
                  ),
                  child: OmniIcon(
                    icon: OmniIcons.refresh,
                    size: 16,
                    color: context.env.inkMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
