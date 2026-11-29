import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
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
          SizedBox(
            height: 42,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.weatherForecastTitle.toUpperCase(),
                    // ignore: font_size_whitelist
                    style: TextStyle(
                      color: context.env.microLabelInk,
                      // ignore: font_size_whitelist
                      fontSize: 8,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(_openEnvironmentSettings(context)),
                  style: TextButton.styleFrom(
                    foregroundColor: context.env.microLabelInk,
                    minimumSize: const Size(48, 40),
                    padding: EdgeInsets.zero,
                    // ignore: font_size_whitelist
                    textStyle: const TextStyle(fontSize: 8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.weatherSettingsAction),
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
                // ignore: font_size_whitelist
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(
            width: 90,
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
                    // ignore: font_size_whitelist
                    style: TextStyle(
                      color: context.env.microLabelInk,
                      // ignore: font_size_whitelist
                      fontSize: 9,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 30,
            child: Text(
              '${formatWeatherTempValue(day.tempMax, fahrenheit: fahrenheit)}°',
              style: TextStyle(
                color: context.env.ink,
                // ignore: font_size_whitelist
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SizedBox(
            width: 25,
            child: Text(
              '${formatWeatherTempValue(day.tempMin, fahrenheit: fahrenheit)}°',
              style: TextStyle(
                color: context.env.microLabelInk,
                // ignore: font_size_whitelist
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 关闭天气面板后打开视觉环境面板（跨 async gap 用根导航上下文）。
Future<void> _openEnvironmentSettings(BuildContext sheetContext) async {
  final rootElement =
      sheetContext.findRootAncestorStateOfType<NavigatorState>();
  showAppBackdropSettings(sheetContext);
  rootElement?.pop();
}
