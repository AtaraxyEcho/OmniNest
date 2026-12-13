part of 'desktop_home_page.dart';

/// 首页视窗右上角的毛玻璃天气卡（样例 `Home.tsx:54-66` + `quiet.css:169-180`）。
class _QuietWeatherGlass extends StatelessWidget {
  const _QuietWeatherGlass({
    required this.weather,
    required this.isDay,
    required this.compact,
    required this.backdropActive,
    required this.fahrenheit,
  });

  final WeatherData? weather;
  final bool isDay;
  final bool compact;
  final bool backdropActive;
  final bool fahrenheit;

  int _displayTemp(int celsius) =>
      fahrenheit ? (celsius * 9 / 5 + 32).round() : celsius;

  String _displayWind(String kmhRaw) {
    final cleaned =
        kmhRaw
            .trim()
            .replaceAll(RegExp(r'\s*(km/h|mph)\s*$', caseSensitive: false), '')
            .trim();
    if (!fahrenheit) {
      return '$cleaned km/h';
    }
    final parsed = double.tryParse(cleaned);
    if (parsed == null) {
      return '$cleaned km/h';
    }
    return '${(parsed * 0.621371).round()} mph';
  }

  String _displayHumidity(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'%+$'), '').trim();
    return '$cleaned%';
  }

  IconData _iconForWeather(WeatherData? data) {
    if (data == null) {
      return isDay ? DesktopIcons.sun : DesktopIcons.moon;
    }
    final cond = desktopSkyConditionOf(iconCode: data.icon, text: data.text);
    return switch (cond) {
      DesktopSkyCondition.clear => isDay ? DesktopIcons.sun : DesktopIcons.moon,
      DesktopSkyCondition.partly => DesktopIcons.cloudSun,
      DesktopSkyCondition.cloudy => DesktopIcons.cloud,
      DesktopSkyCondition.fog => DesktopIcons.fog,
      DesktopSkyCondition.drizzle ||
      DesktopSkyCondition.rain => DesktopIcons.rain,
      DesktopSkyCondition.storm => DesktopIcons.bolt,
      DesktopSkyCondition.snow => DesktopIcons.snow,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final data = weather != null && weather!.status == 'OK' ? weather : null;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final lightSolid = solidSurface && !skin.isDark;
    // 玻璃与深色态悬于 Hero 视窗上，保持暖白字与暖金图标；浅色纯色态退为不透明纸面，
    // 必须切换深墨文字与强调色图标，避免白底白字失对比。
    final ink = lightSolid ? skin.text : DesktopPalette.quietWindowInk;
    final iconColor =
        lightSolid ? skin.accent : DesktopPalette.quietWeatherIcon;
    final radius = BorderRadius.circular(14);

    // 样例 quiet.css:169 / 149：默认在 Hero 视窗上直接模糊身后像素；
    // 自定义壁纸开启（.bd-on .qw）时退让为 52% bg 基底 + blur(18) saturate(1.3)。
    return DesktopOutsetShadow(
      borderRadius: radius,
      shadows: [
        BoxShadow(
          color: Colors.black.withValues(alpha: backdropActive ? 0.28 : 0.60),
          blurRadius: 40,
          spreadRadius: -18,
          offset: const Offset(0, 18),
        ),
      ],
      child: ClipRRect(
        borderRadius: radius,
        child: Builder(
          builder: (context) {
            final surfaceBox = DecoratedBox(
              decoration: BoxDecoration(
                color:
                    solidSurface
                        ? skin.panelSolid
                        : backdropActive
                        ? skin.bg.withValues(alpha: 0.52)
                        : null,
                gradient:
                    solidSurface || backdropActive
                        ? null
                        : LinearGradient(
                          begin: const Alignment(-0.7, -0.7),
                          end: const Alignment(0.7, 0.7),
                          colors: [
                            Colors.white.withValues(alpha: 0.20),
                            Colors.white.withValues(alpha: 0.07),
                          ],
                        ),
                borderRadius: radius,
                border: Border.all(
                  color:
                      solidSurface || backdropActive
                          ? skin.line2
                          : Colors.white.withValues(alpha: 0.26),
                ),
              ),
              child: Stack(
                children: [
                  if (!backdropActive && !solidSurface)
                    Positioned(
                      top: 0,
                      left: 12,
                      right: 12,
                      height: 1,
                      child: IgnorePointer(
                        child: ColoredBox(
                          color: Colors.white.withValues(alpha: 0.30),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              _iconForWeather(data),
                              size: 32,
                              color: iconColor,
                            ),
                            const SizedBox(width: 10),
                            if (data != null)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${_displayTemp(data.temp)}',
                                    style: DesktopType.quietFigure(ink),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 2,
                                      top: 4,
                                    ),
                                    child: Text(
                                      fahrenheit ? '°F' : '°C',
                                      style: DesktopType.dense(
                                        ink.withValues(alpha: 0.65),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text('--', style: DesktopType.quietFigure(ink)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    data?.text ?? l10n.desktopHomeQuietMoment,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.micro(
                                      ink,
                                    ).copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    data?.locationName ??
                                        l10n.desktopWeatherUnavailable,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.quietSmall(
                                      ink.withValues(alpha: 0.70),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (data != null && !compact) ...[
                          const SizedBox(height: 11),
                          Container(
                            padding: const EdgeInsets.only(top: 10),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color:
                                      backdropActive
                                          ? skin.line
                                          : Colors.white.withValues(
                                            alpha: 0.20,
                                          ),
                                ),
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _WeatherDatum(
                                        label: l10n.desktopWeatherFeelsLabel,
                                        value:
                                            '${_displayTemp(data.feelsLike)}°',
                                        ink: ink,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _WeatherDatum(
                                        label: l10n.desktopWeatherHighLowLabel,
                                        value:
                                            '${_displayTemp(data.tempMax)}° / ${_displayTemp(data.tempMin)}°',
                                        ink: ink,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _WeatherDatum(
                                        label: l10n.desktopWeatherHumidityLabel,
                                        value: _displayHumidity(data.humidity),
                                        ink: ink,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _WeatherDatum(
                                        label: l10n.desktopWeatherWindLabel,
                                        value: _displayWind(data.windSpeed),
                                        ink: ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
            if (solidSurface) {
              return surfaceBox;
            }
            return BackdropFilter(
              filter:
                  backdropActive
                      ? desktopGlassFilter(blur: 18, saturation: 1.3)
                      : desktopGlassFilter(blur: 22, saturation: 1.5),
              child: surfaceBox,
            );
          },
        ),
      ),
    );
  }
}

class _WeatherDatum extends StatelessWidget {
  const _WeatherDatum({
    required this.label,
    required this.value,
    required this.ink,
  });

  final String label;
  final String value;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.quietMicro(ink.withValues(alpha: 0.60)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DesktopType.micro(ink).copyWith(
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
