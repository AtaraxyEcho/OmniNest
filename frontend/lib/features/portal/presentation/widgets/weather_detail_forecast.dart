import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';

/// 天气详情抽屉底部的未来三日预报区块。
class WeatherForecastSection extends StatelessWidget {
  const WeatherForecastSection({
    required this.weather,
    required this.fahrenheit,
    super.key,
  });

  final WeatherData weather;
  final bool fahrenheit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 样例 days 固定 3 条（NEXT THREE DAYS）。
    final days = weather.daily.take(3).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 42),
            child: Row(
              children: [
                Expanded(
                  child:
                      days.isEmpty
                          ? const SizedBox.shrink()
                          : Text(
                            l10n.weatherForecastTitle.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.env.microLabelInk,
                              fontSize: AppTypography.labelMicro,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                ),
                TextButton(
                  key: const ValueKey<String>('weather-sheet-settings-button'),
                  onPressed: () => _openWeatherSettings(context),
                  style: TextButton.styleFrom(
                    foregroundColor: context.env.microLabelInk,
                    minimumSize: const Size(48, 40),
                    padding: EdgeInsets.zero,
                    textStyle: const TextStyle(
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.weatherSettingsTitle),
                      // 样例标签与箭头之间是行内空格。
                      const SizedBox(width: 2),
                      OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 15,
                        color: context.env.microLabelInk,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < days.length; index++)
            _ForecastRow(
              day: days[index],
              index: index,
              fahrenheit: fahrenheit,
            ),
        ],
      ),
    );
  }
}

class _ForecastRow extends StatelessWidget {
  const _ForecastRow({
    required this.day,
    required this.index,
    required this.fahrenheit,
  });

  final WeatherDaily day;
  final int index;
  final bool fahrenheit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = DateTime.tryParse(day.date);
    final label =
        index == 0
            ? l10n.weatherDayTomorrow
            : date == null
            ? day.date
            : // 不传 locale 时 DateFormat 走 Intl.defaultLocale（未设置即 en_US），
            // 中文界面下就出现「明天 / Saturday / Sunday」混排。
            DateFormat('EEEE', l10n.localeName).format(date);
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.env.line07)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(
            width: 96,
            child: Row(
              children: [
                OmniIcon(
                  icon: OmniIcons.weatherByCode(day.iconDay),
                  size: 18,
                  color: context.env.microLabelInk,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    day.textDay,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.microLabelInk,
                      fontSize: AppTypography.labelSmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 34),
            child: Text(
              '${formatWeatherTempValue(day.tempMax, fahrenheit: fahrenheit)}°',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text(
              '${formatWeatherTempValue(day.tempMin, fahrenheit: fahrenheit)}°',
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: context.env.microLabelInk,
                fontSize: AppTypography.labelSmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 先安全关闭当前天气抽屉，再通过 GoRouter 进入天气设置页。
void _openWeatherSettings(BuildContext sheetContext) {
  final router = GoRouter.maybeOf(sheetContext);
  final rootNavigator = Navigator.of(sheetContext, rootNavigator: true);
  if (rootNavigator.canPop()) {
    rootNavigator.pop();
  }
  if (router != null) {
    unawaited(router.push('/profile?section=weather'));
  }
}

class WeatherMetricsSection extends StatelessWidget {
  const WeatherMetricsSection({
    required this.weather,
    required this.fahrenheit,
    super.key,
  });

  final WeatherData weather;
  final bool fahrenheit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 后端 /weather/realtime 返回的风速与湿度已带单位
    // （WeatherService.java:481 那句 `+ " km/h"` / `+ "%"`），这里再拼一次
    // 就成了截图上的 "5 km/h km/h" 与 "81%%"。
    final cells = <(String, String, String, bool)>[
      (
        l10n.weatherMetricWind,
        formatWeatherWindDisplay(weather.windSpeed, fahrenheit: fahrenheit),
        weather.windDir,
        false,
      ),
      // 样例湿度格有第三行（"Comfortable"），我们之前留空，格子比别的格空一截。
      (
        l10n.weatherMetricHumidity,
        weather.humidity,
        _humidityNote(l10n),
        false,
      ),
      (
        l10n.weatherMetricAirQuality,
        weather.aqiDisplay,
        weather.aqiCategory,
        _isGoodAqiCategory(weather.aqiCategory),
      ),
      (l10n.weatherMetricSunset, weather.sunset, _sunsetDelta(context), false),
    ];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        border: Border.all(color: context.env.line13),
        borderRadius: BorderRadius.circular(18),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: [
            for (var row = 0; row < 2; row++)
              IntrinsicHeight(
                child: Row(
                  children: [
                    for (var col = 0; col < 2; col++)
                      Expanded(
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 88),
                          decoration: BoxDecoration(
                            color: context.env.metricCell,
                            border: Border(
                              right:
                                  col == 0
                                      ? BorderSide(color: context.env.line13)
                                      : BorderSide.none,
                              bottom:
                                  row == 0
                                      ? BorderSide(color: context.env.line13)
                                      : BorderSide.none,
                            ),
                          ),
                          padding: const EdgeInsets.all(14),
                          child: _MetricCell(
                            label: cells[row * 2 + col].$1,
                            value: cells[row * 2 + col].$2,
                            detail: cells[row * 2 + col].$3,
                            highlight: cells[row * 2 + col].$4,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 湿度格的说明行：按百分比给档位，不写死。后端返回的是 "62%" 这种带单位串。
  String _humidityNote(AppLocalizations l10n) {
    final percent = int.tryParse(
      weather.humidity.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (percent == null) {
      return '';
    }
    if (percent >= 70) {
      return l10n.weatherHumidityHumid;
    }
    if (percent <= 30) {
      return l10n.weatherHumidityDry;
    }
    return l10n.weatherHumidityComfortable;
  }

  String _sunsetDelta(BuildContext context) {
    final parsed = DateTime.tryParse(
      '${DateTime.now().toString().substring(0, 10)}T${weather.sunset}',
    );
    if (parsed == null) {
      return '';
    }
    final delta = parsed.difference(DateTime.now());
    if (delta.isNegative || delta.inMinutes < 1) {
      return '';
    }
    return AppLocalizations.of(context).weatherSunsetIn(delta.inMinutes);
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    required this.detail,
    required this.highlight,
  });

  final String label;
  final String value;
  final String detail;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    // 样例 weather-metrics 单元格：标签置顶，数值紧随（margin 5 0 1），
    // 明细沉在数值下，全部顶部打包而非撑满沉底。
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: context.env.microLabelInk,
            fontSize: AppTypography.labelMicro,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: context.env.ink,
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize: AppTypography.headlineSection,
            height: 1,
          ),
        ),
        const SizedBox(height: 1),
        if (detail.isNotEmpty)
          Text(
            detail,
            style: TextStyle(
              color:
                  highlight ? context.env.accentInk : context.env.microLabelInk,
              fontSize: AppTypography.labelMicro,
            ),
          ),
      ],
    );
  }
}

/// 判断空气质量等级是否属于优良档（仅优/良高亮强调色，中度及以上污染不高亮绿）。
bool _isGoodAqiCategory(String category) {
  final normalized = category.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  return normalized == '优' ||
      normalized == '良' ||
      normalized == '好' ||
      normalized == 'good' ||
      normalized == 'excellent' ||
      normalized == 'fair';
}
