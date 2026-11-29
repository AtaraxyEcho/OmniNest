import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/features/reader/domain/reader_stats.dart';

///  overview 按天返回近十四日数据；短序列在左侧补零，长序列只保留末尾十四日。
List<ReaderDailyMinutes> readerActivityDays(
  Iterable<ReaderDailyMinutes> source, {
  int length = 14,
}) {
  final values = source.toList();
  return <ReaderDailyMinutes>[
    for (var index = 0; index < length - values.length; index++)
      ReaderDailyMinutes(date: DateTime(1970), minutes: 0),
    ...(values.length > length
        ? values.sublist(values.length - length)
        : values),
  ];
}

/// 阅读活动十四日柱图：零值保留细基线，柱高按窗口最大值归一化。
class ReaderActivityChart extends StatelessWidget {
  const ReaderActivityChart({required this.dailyMinutes, super.key});

  final List<ReaderDailyMinutes> dailyMinutes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final days = readerActivityDays(dailyMinutes);
    final maxMinutes = days.fold<int>(
      0,
      (max, day) => max > day.minutes ? max : day.minutes,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.readerStatsActivity.toUpperCase(),
                  style: TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.3,
                  ),
                ),
              ),
              Text(
                l10n.readerStatsLast14,
                style: TextStyle(
                  color: context.env.inkMuted,
                  fontSize: AppTypography.labelMicro,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 116,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in days)
                  Expanded(
                    child: Semantics(
                      label:
                          day.date == DateTime(1970)
                              ? l10n.readerStatsMinutes(0)
                              : '${MaterialLocalizations.of(context).formatCompactDate(day.date)} · ${l10n.readerStatsMinutes(day.minutes)}',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor:
                                      maxMinutes == 0
                                          ? 0.04
                                          : (day.minutes / maxMinutes).clamp(
                                            0.04,
                                            1.0,
                                          ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: context.env.accentInk,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 14,
                              child:
                                  day.date == DateTime(1970)
                                      ? null
                                      : Text(
                                        day.date.day.toString(),
                                        style: TextStyle(
                                          color: context.env.inkMuted,
                                          fontSize: AppTypography.labelMicro,
                                        ),
                                      ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
