import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_analytics_providers.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 个人阅读目标设置弹窗（三端通用，纯 Theme Token 驱动）。
Future<ReaderReadingGoal?> showReaderReadingGoalDialog(
  BuildContext context,
  WidgetRef ref, {
  required ReaderReadingGoal current,
}) {
  return showDialog<ReaderReadingGoal?>(
    context: context,
    builder: (ctx) => _ReaderReadingGoalDialog(ref: ref, current: current),
  );
}

class _ReaderReadingGoalDialog extends StatefulWidget {
  const _ReaderReadingGoalDialog({required this.ref, required this.current});

  final WidgetRef ref;
  final ReaderReadingGoal current;

  @override
  State<_ReaderReadingGoalDialog> createState() =>
      _ReaderReadingGoalDialogState();
}

class _ReaderReadingGoalDialogState extends State<_ReaderReadingGoalDialog> {
  late final TextEditingController _dailyCtrl = TextEditingController(
    text: '${widget.current.dailyMinutesTarget}',
  );
  late final TextEditingController _weeklyCtrl = TextEditingController(
    text: '${widget.current.weeklyMinutesTarget}',
  );
  late final TextEditingController _yearlyCtrl = TextEditingController(
    text: '${widget.current.yearlyBooksTarget}',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _dailyCtrl.dispose();
    _weeklyCtrl.dispose();
    _yearlyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final daily = int.tryParse(_dailyCtrl.text.trim());
    final weekly = int.tryParse(_weeklyCtrl.text.trim());
    final yearly = int.tryParse(_yearlyCtrl.text.trim());
    if (daily == null || daily < 5 || daily > 720) {
      setState(() => _error = '每日阅读目标需在 5 ~ 720 分钟之间');
      return;
    }
    if (weekly == null || weekly < 15 || weekly > 5040) {
      setState(() => _error = '每周阅读目标需在 15 ~ 5040 分钟之间');
      return;
    }
    if (yearly == null || yearly < 1 || yearly > 1000) {
      setState(() => _error = '年度完本目标需在 1 ~ 1000 本之间');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final updated = await widget.ref
          .read(readerReadingGoalsProvider.notifier)
          .updateGoals(
            dailyMinutesTarget: daily,
            weeklyMinutesTarget: weekly,
            yearlyBooksTarget: yearly,
          );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = userFacingErrorText(e);
      });
    }
  }

  Widget _presetRow({
    required List<int> presets,
    required String suffix,
    required TextEditingController controller,
  }) {
    final currentVal = int.tryParse(controller.text.trim());
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final val in presets)
          ChoiceChip(
            label: Text('$val$suffix'),
            selected: currentVal == val,
            visualDensity: VisualDensity.compact,
            onSelected:
                _saving
                    ? null
                    : (_) => setState(() {
                      controller.text = '$val';
                      if (controller == _dailyCtrl) {
                        _weeklyCtrl.text = '${(val * 7).clamp(15, 5040)}';
                      }
                    }),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return AlertDialog(
      title: Text(isZh ? '调整阅读目标' : 'Reading Goals'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, minWidth: 280),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _dailyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isZh ? '每日目标（分钟）' : 'Daily target (minutes)',
                  hintText: '5 ~ 720',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              _presetRow(
                presets: const [15, 30, 60, 90],
                suffix: isZh ? '分' : 'm',
                controller: _dailyCtrl,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _weeklyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isZh ? '每周目标（分钟）' : 'Weekly target (minutes)',
                  hintText: '15 ~ 5040',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              _presetRow(
                presets: const [120, 210, 420, 600],
                suffix: isZh ? '分' : 'm',
                controller: _weeklyCtrl,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _yearlyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isZh ? '年度完本目标（本）' : 'Yearly books target',
                  hintText: '1 ~ 1000',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              _presetRow(
                presets: const [6, 12, 24, 50],
                suffix: isZh ? '本' : '',
                controller: _yearlyCtrl,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                    color: scheme.error,
                    fontSize: AppTypography.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(l10n.coreSave),
        ),
      ],
    );
  }
}

/// 三端通用的视觉配色适配器（避免任何硬编码颜色）。
class _StatsVisualTokens {
  const _StatsVisualTokens({
    required this.ink,
    required this.inkSecondary,
    required this.muted,
    required this.accent,
    required this.ok,
    required this.track,
    required this.surface,
    required this.border,
  });

  factory _StatsVisualTokens.resolve(
    BuildContext context, {
    required bool isDesktop,
    TabletV2Tokens? tablet,
  }) {
    if (isDesktop) {
      final skin = DesktopSkin.of(context);
      return _StatsVisualTokens(
        ink: skin.text,
        inkSecondary: skin.text2,
        muted: skin.text3,
        accent: skin.accent,
        ok: skin.ok,
        track: skin.line,
        surface: skin.raise,
        border: skin.line,
      );
    }
    if (tablet != null) {
      return _StatsVisualTokens(
        ink: tablet.panelInk,
        inkSecondary: tablet.panelInk2,
        muted: tablet.panelMuted,
        accent: tablet.isLight ? tablet.progAccent : tablet.btnAccent,
        ok: tablet.progAccent,
        track: tablet.line2,
        surface: tablet.line,
        border: tablet.line,
      );
    }
    final hosted = MobileShellScope.isHosted(context);
    if (hosted) {
      final env = context.env;
      return _StatsVisualTokens(
        ink: env.ink,
        inkSecondary: env.ink,
        muted: env.inkMuted,
        accent: env.accentInk,
        ok: env.accentInk,
        track: env.line13,
        surface: env.segmentBg,
        border: env.line13,
      );
    }
    final rc = context.readerColors;
    return _StatsVisualTokens(
      ink: rc.onSurface,
      inkSecondary: rc.onSurface,
      muted: rc.onSurfaceVariant,
      accent: rc.reading,
      ok: rc.reading,
      track: rc.outlineVariant,
      surface: rc.surfaceContainerLow,
      border: rc.outlineVariant,
    );
  }

  final Color ink;
  final Color inkSecondary;
  final Color muted;
  final Color accent;
  final Color ok;
  final Color track;
  final Color surface;
  final Color border;
}

/// 个人阅读目标达成度卡片（今日 / 本周 / 年度完本三轨进度条 + 一键调目标）。
class ReaderReadingGoalsCard extends ConsumerWidget {
  const ReaderReadingGoalsCard({
    this.isDesktop = false,
    this.tabletTokens,
    super.key,
  });

  final bool isDesktop;
  final TabletV2Tokens? tabletTokens;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final goalAsync = ref.watch(readerReadingGoalsProvider);
    final goal = goalAsync.asData?.value ?? const ReaderReadingGoal();
    final tokens = _StatsVisualTokens.resolve(
      context,
      isDesktop: isDesktop,
      tablet: tabletTokens,
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child:
                  isDesktop
                      ? DesktopEyebrow(isZh ? '阅读目标' : 'READING GOALS')
                      : Text(
                        (isZh ? '阅读目标' : 'READING GOALS').toUpperCase(),
                        style: TextStyle(
                          color: tokens.muted,
                          fontSize: AppTypography.labelMicro,
                          letterSpacing: 1.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
            ),
            if (isDesktop)
              DesktopButton(
                label: isZh ? '调整目标' : 'Edit Goals',
                icon: DesktopIcons.edit,
                variant: DesktopButtonVariant.ghost,
                onPressed:
                    () => showReaderReadingGoalDialog(
                      context,
                      ref,
                      current: goal,
                    ),
              )
            else
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: tokens.accent,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed:
                    () => showReaderReadingGoalDialog(
                      context,
                      ref,
                      current: goal,
                    ),
                icon: const Icon(Icons.tune_rounded, size: 15),
                label: Text(
                  isZh ? '调整目标' : 'Edit',
                  style: TextStyle(fontSize: AppTypography.labelSmall),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final metrics = <_GoalTrackData>[
              _GoalTrackData(
                label: isZh ? '今日阅读' : 'Daily',
                currentText: _formatMinutesCompact(goal.todayMinutes, isZh),
                targetText: _formatMinutesCompact(
                  goal.dailyMinutesTarget,
                  isZh,
                ),
                progress: goal.dailyProgress,
              ),
              _GoalTrackData(
                label: isZh ? '本周累计' : 'Weekly',
                currentText: _formatMinutesCompact(goal.weekMinutes, isZh),
                targetText: _formatMinutesCompact(
                  goal.weeklyMinutesTarget,
                  isZh,
                ),
                progress: goal.weeklyProgress,
              ),
              _GoalTrackData(
                label: isZh ? '年度完本' : 'Yearly Books',
                currentText:
                    isZh
                        ? '${goal.yearCompletedBooks} 本'
                        : '${goal.yearCompletedBooks}',
                targetText:
                    isZh
                        ? '${goal.yearlyBooksTarget} 本'
                        : '${goal.yearlyBooksTarget}',
                progress: goal.yearlyProgress,
              ),
            ];
            if (constraints.maxWidth >= 620) {
              return Row(
                children: [
                  for (var i = 0; i < metrics.length; i++) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(
                      child: _GoalTrackTile(
                        data: metrics[i],
                        tokens: tokens,
                        isDesktop: isDesktop,
                      ),
                    ),
                  ],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < metrics.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _GoalTrackTile(
                    data: metrics[i],
                    tokens: tokens,
                    isDesktop: isDesktop,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );

    if (isDesktop) {
      return DesktopCard(padding: const EdgeInsets.all(20), child: content);
    }
    if (tabletTokens != null) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: tabletTokens!.panelDecoration(
          borderRadius: BorderRadius.circular(22),
          dense: true,
        ),
        child: content,
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.border),
      ),
      child: content,
    );
  }
}

class _GoalTrackData {
  const _GoalTrackData({
    required this.label,
    required this.currentText,
    required this.targetText,
    required this.progress,
  });

  final String label;
  final String currentText;
  final String targetText;
  final double progress;
}

class _GoalTrackTile extends StatelessWidget {
  const _GoalTrackTile({
    required this.data,
    required this.tokens,
    required this.isDesktop,
  });

  final _GoalTrackData data;
  final _StatsVisualTokens tokens;
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    final pct = (data.progress * 100).round();
    final achieved = data.progress >= 1.0;
    final fillColor = achieved ? tokens.ok : tokens.accent;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data.label,
                  style:
                      isDesktop
                          ? DesktopType.caption(tokens.muted)
                          : TextStyle(
                            color: tokens.muted,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w500,
                          ),
                ),
              ),
              Text(
                '$pct%',
                style: TextStyle(
                  color: achieved ? tokens.ok : tokens.accent,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                data.currentText,
                style:
                    isDesktop
                        ? DesktopType.panelTitle(tokens.ink).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        )
                        : TextStyle(
                          color: tokens.ink,
                          fontSize: AppTypography.titleMedium,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '/ ${data.targetText}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tokens.muted,
                    fontSize: AppTypography.labelSmall,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: tokens.track),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: data.progress.clamp(0.0, 1.0),
                    child: ColoredBox(color: fillColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 365 天年度阅读热力图卡片（支持年份切换、悬停/点击检视每日分钟数与图例说明）。
class ReaderYearlyHeatmapCard extends ConsumerStatefulWidget {
  const ReaderYearlyHeatmapCard({
    this.isDesktop = false,
    this.tabletTokens,
    super.key,
  });

  final bool isDesktop;
  final TabletV2Tokens? tabletTokens;

  @override
  ConsumerState<ReaderYearlyHeatmapCard> createState() =>
      _ReaderYearlyHeatmapCardState();
}

class _ReaderYearlyHeatmapCardState
    extends ConsumerState<ReaderYearlyHeatmapCard> {
  late int _year = DateTime.now().year;
  ReaderHeatmapDay? _focusedDay;

  void _changeYear(int delta) {
    final nowYear = DateTime.now().year;
    final target = (_year + delta).clamp(nowYear - 5, nowYear);
    if (target == _year) return;
    setState(() {
      _year = target;
      _focusedDay = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final nowYear = DateTime.now().year;
    final heatmapAsync = ref.watch(readerHeatmapProvider(_year));
    final heatmap = heatmapAsync.asData?.value ?? ReaderHeatmap.empty(_year);
    final tokens = _StatsVisualTokens.resolve(
      context,
      isDesktop: widget.isDesktop,
      tablet: widget.tabletTokens,
    );

    final summaryText =
        isZh
            ? '活跃 ${heatmap.activeDays} 天 · 累计 ${_formatMinutesCompact(heatmap.totalMinutes, true)} · 完本 ${heatmap.completedBooksInYear} 本'
            : '${heatmap.activeDays} active days · ${_formatMinutesCompact(heatmap.totalMinutes, false)} · ${heatmap.completedBooksInYear} finished';
    final focusText =
        _focusedDay != null
            ? '${_formatIsoDate(_focusedDay!.date)} · ${_focusedDay!.minutes > 0 ? _formatMinutesCompact(_focusedDay!.minutes, isZh) : (isZh ? '无阅读记录' : 'No reading')}'
            : summaryText;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                widget.isDesktop
                    ? DesktopEyebrow(
                      isZh ? '$_year 年度阅读热力图' : '$_year READING HEATMAP',
                    )
                    : Text(
                      (isZh ? '$_year 年度阅读热力图' : '$_year READING HEATMAP')
                          .toUpperCase(),
                      style: TextStyle(
                        color: tokens.muted,
                        fontSize: AppTypography.labelMicro,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                const SizedBox(height: 4),
                Text(
                  focusText,
                  style: TextStyle(
                    color: _focusedDay != null ? tokens.accent : tokens.muted,
                    fontSize: AppTypography.labelSmall,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: isZh ? '上一年' : 'Previous year',
                  visualDensity: VisualDensity.compact,
                  onPressed: _year > nowYear - 5 ? () => _changeYear(-1) : null,
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: tokens.inkSecondary,
                  ),
                ),
                Text(
                  '$_year',
                  style: TextStyle(
                    color: tokens.ink,
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: isZh ? '下一年' : 'Next year',
                  visualDensity: VisualDensity.compact,
                  onPressed: _year < nowYear ? () => _changeYear(1) : null,
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        _HeatmapCalendarGrid(
          year: _year,
          days: heatmap.days,
          tokens: tokens,
          focusedDate: _focusedDay?.date,
          isZh: isZh,
          onFocusDay: (day) {
            if (_focusedDay?.date != day?.date) {
              setState(() => _focusedDay = day);
            }
          },
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              isZh ? '少' : 'Less',
              style: TextStyle(
                color: tokens.muted,
                fontSize: AppTypography.labelNano,
              ),
            ),
            const SizedBox(width: 6),
            for (var level = 0; level <= 4; level++)
              Container(
                width: 11,
                height: 11,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: _heatmapColorForLevel(tokens, level),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
            const SizedBox(width: 6),
            Text(
              isZh ? '多' : 'More',
              style: TextStyle(
                color: tokens.muted,
                fontSize: AppTypography.labelNano,
              ),
            ),
          ],
        ),
      ],
    );

    if (widget.isDesktop) {
      return DesktopCard(padding: const EdgeInsets.all(20), child: content);
    }
    if (widget.tabletTokens != null) {
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: widget.tabletTokens!.panelDecoration(
          borderRadius: BorderRadius.circular(22),
          dense: true,
        ),
        child: content,
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.border),
      ),
      child: content,
    );
  }
}

class _HeatmapCalendarGrid extends StatelessWidget {
  const _HeatmapCalendarGrid({
    required this.year,
    required this.days,
    required this.tokens,
    required this.focusedDate,
    required this.isZh,
    required this.onFocusDay,
  });

  final int year;
  final List<ReaderHeatmapDay> days;
  final _StatsVisualTokens tokens;
  final DateTime? focusedDate;
  final bool isZh;
  final ValueChanged<ReaderHeatmapDay?> onFocusDay;

  @override
  Widget build(BuildContext context) {
    // 使用纯 UTC 日历日计算序号，避免夏令时（DST）23/25 小时日导致整年格位左移或覆写。
    final firstDay = DateTime.utc(year, 1, 1);
    final lastDay = DateTime.utc(year, 12, 31);
    final totalDays = lastDay.difference(firstDay).inDays + 1;
    final byOrdinal = <int, ReaderHeatmapDay>{
      for (final day in days)
        DateTime.utc(day.date.year, day.date.month, day.date.day)
            .difference(firstDay)
            .inDays: day,
    };
    final leadingBlanks = firstDay.weekday - 1; // Mon = 0 .. Sun = 6
    final weekCount = ((leadingBlanks + totalDays) / 7).ceil();

    const cellSize = 11.5;
    const cellGap = 3.0;
    const colWidth = cellSize + cellGap;

    final monthLabels = <int, String>{};
    for (var week = 0; week < weekCount; week++) {
      final firstOrdinal = week * 7 - leadingBlanks;
      for (var offset = 0; offset < 7; offset++) {
        final ord = firstOrdinal + offset;
        if (ord < 0 || ord >= totalDays) continue;
        final date = DateTime.utc(year, 1, 1 + ord);
        if (date.day == 1) {
          monthLabels[week] = isZh ? '${date.month}月' : _enMonth(date.month);
          break;
        }
      }
    }

    return MouseRegion(
      onExit: (_) => onFocusDay(null),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 18, right: 6),
            child: Column(
              children: [
                for (var row = 0; row < 7; row++)
                  SizedBox(
                    height: colWidth,
                    child: Center(
                      child:
                          row == 0 || row == 2 || row == 4
                              ? Text(
                                _weekdayAxisLabel(row, isZh),
                                style: TextStyle(
                                  color: tokens.muted,
                                  fontSize: AppTypography.labelNano,
                                ),
                              )
                              : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 16,
                    width: math.max(1.0, weekCount * colWidth),
                    child: Stack(
                      children: [
                        for (final entry in monthLabels.entries)
                          Positioned(
                            left: entry.key * colWidth,
                            top: 0,
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                color: tokens.muted,
                                fontSize: AppTypography.labelNano,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var week = 0; week < weekCount; week++)
                        Column(
                          children: [
                            for (var dow = 0; dow < 7; dow++)
                              _buildCell(
                                firstDay: firstDay,
                                ordinal: week * 7 + dow - leadingBlanks,
                                totalDays: totalDays,
                                byOrdinal: byOrdinal,
                                cellSize: cellSize,
                                cellGap: cellGap,
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCell({
    required DateTime firstDay,
    required int ordinal,
    required int totalDays,
    required Map<int, ReaderHeatmapDay> byOrdinal,
    required double cellSize,
    required double cellGap,
  }) {
    if (ordinal < 0 || ordinal >= totalDays) {
      return SizedBox(width: cellSize + cellGap, height: cellSize + cellGap);
    }
    final date = DateTime.utc(year, 1, 1 + ordinal);
    final day =
        byOrdinal[ordinal] ??
        ReaderHeatmapDay(date: date, minutes: 0, level: 0);
    final isFocused =
        focusedDate != null &&
        focusedDate!.year == date.year &&
        focusedDate!.month == date.month &&
        focusedDate!.day == date.day;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onFocusDay(day),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onFocusDay(isFocused ? null : day),
        child: Container(
          width: cellSize,
          height: cellSize,
          margin: EdgeInsets.all(cellGap / 2),
          decoration: BoxDecoration(
            color: _heatmapColorForLevel(tokens, day.level),
            borderRadius: BorderRadius.circular(2.5),
            border:
                isFocused ? Border.all(color: tokens.ink, width: 1.2) : null,
          ),
        ),
      ),
    );
  }
}

Color _heatmapColorForLevel(_StatsVisualTokens tokens, int level) {
  return switch (level) {
    <= 0 => tokens.track,
    1 => tokens.accent.withValues(alpha: 0.28),
    2 => tokens.accent.withValues(alpha: 0.50),
    3 => tokens.accent.withValues(alpha: 0.75),
    _ => tokens.accent,
  };
}

String _formatMinutesCompact(int minutes, bool isZh) {
  if (minutes <= 0) return isZh ? '0 分钟' : '0m';
  if (minutes < 60) return isZh ? '$minutes 分钟' : '${minutes}m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (isZh) return m > 0 ? '$h 小时 $m 分' : '$h 小时';
  return m > 0 ? '${h}h ${m}m' : '${h}h';
}

String _formatIsoDate(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '${date.year}-$m-$d';
}

String _weekdayAxisLabel(int row, bool isZh) {
  if (isZh) {
    return switch (row) {
      0 => '一',
      2 => '三',
      4 => '五',
      _ => '',
    };
  }
  return switch (row) {
    0 => 'M',
    2 => 'W',
    4 => 'F',
    _ => '',
  };
}

String _enMonth(int month) {
  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return months[(month - 1).clamp(0, 11)];
}
