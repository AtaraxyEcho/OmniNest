import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/features/reader/domain/reader_stats.dart';

/// overview 按天返回近十四日数据；短序列在左侧补零，长序列只保留末尾十四日。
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

/// 阅读活动十四日柱图：零值保持暗淡基线、高亮今日柱，支持点击查看单日分钟数。
class ReaderActivityChart extends StatefulWidget {
  const ReaderActivityChart({required this.dailyMinutes, super.key});

  final List<ReaderDailyMinutes> dailyMinutes;

  @override
  State<ReaderActivityChart> createState() => _ReaderActivityChartState();
}

class _ReaderActivityChartState extends State<ReaderActivityChart> {
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant ReaderActivityChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dailyMinutes != widget.dailyMinutes) {
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final days = readerActivityDays(widget.dailyMinutes);
    final maxMinutes = days.fold<int>(
      0,
      (max, day) => max > day.minutes ? max : day.minutes,
    );
    final selectedDay =
        _selectedIndex != null &&
                _selectedIndex! >= 0 &&
                _selectedIndex! < days.length &&
                days[_selectedIndex!].date != DateTime(1970)
            ? days[_selectedIndex!]
            : null;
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
                selectedDay == null
                    ? l10n.readerStatsLast14
                    : '${MaterialLocalizations.of(context).formatCompactDate(selectedDay.date)} · ${l10n.readerStatsMinutes(selectedDay.minutes)}',
                style: TextStyle(
                  color:
                      selectedDay == null
                          ? context.env.inkMuted
                          : context.env.accentInk,
                  fontSize: AppTypography.labelMicro,
                  fontWeight:
                      selectedDay == null ? FontWeight.w400 : FontWeight.w600,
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
                for (var index = 0; index < days.length; index++)
                  _buildBar(
                    context: context,
                    l10n: l10n,
                    day: days[index],
                    index: index,
                    isToday:
                        index == days.length - 1 &&
                        days[index].date != DateTime(1970),
                    isSelected: _selectedIndex == index,
                    maxMinutes: maxMinutes,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar({
    required BuildContext context,
    required AppLocalizations l10n,
    required ReaderDailyMinutes day,
    required int index,
    required bool isToday,
    required bool isSelected,
    required int maxMinutes,
  }) {
    final isPlaceholder = day.date == DateTime(1970);
    final isZero = day.minutes <= 0;
    final barColor =
        isZero
            ? context.env.line13
            : isSelected
            ? context.env.accent
            : isToday
            ? context.env.accentInk
            : context.env.accentInk.withValues(alpha: 0.55);
    final heightFactor =
        isZero || maxMinutes == 0
            ? 0.04
            : (day.minutes / maxMinutes).clamp(0.08, 1.0);
    final label =
        isPlaceholder
            ? l10n.readerStatsMinutes(0)
            : '${MaterialLocalizations.of(context).formatCompactDate(day.date)} · ${l10n.readerStatsMinutes(day.minutes)}';
    return Expanded(
      child: Semantics(
        button: !isPlaceholder,
        selected: isSelected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap:
              isPlaceholder
                  ? null
                  : () => setState(() {
                    _selectedIndex = _selectedIndex == index ? null : index;
                  }),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: heightFactor,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(3),
                          border:
                              isSelected
                                  ? Border.all(
                                    color: context.env.accentInk,
                                    width: 1,
                                  )
                                  : null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 14,
                  child:
                      isPlaceholder
                          ? null
                          : Text(
                            day.date.day.toString(),
                            style: TextStyle(
                              color:
                                  isSelected || isToday
                                      ? context.env.accentInk
                                      : context.env.inkMuted,
                              fontSize: AppTypography.labelMicro,
                              fontWeight:
                                  isSelected || isToday
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                            ),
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
