import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 阅读详情页「活动」页签：聚合全局阅读统计（今日/本周/连续/书库概览）、
/// 支持 7/14 天切换与悬停检视的每日阅读柱图、本作专属阅读轨迹与同时在读列表。
class DesktopBookDetailActivitySection extends ConsumerStatefulWidget {
  const DesktopBookDetailActivitySection({
    required this.item,
    required this.chapters,
    required this.progress,
    required this.onSwitchTab,
    this.comicManifest,
    this.currentComicPageId,
    super.key,
  });

  final ReaderItem item;
  final List<ReaderChapter> chapters;
  final ReaderProgress? progress;
  final ValueChanged<int> onSwitchTab;
  final ComicManifest? comicManifest;
  final String? currentComicPageId;

  @override
  ConsumerState<DesktopBookDetailActivitySection> createState() =>
      _DesktopBookDetailActivitySectionState();
}

class _DesktopBookDetailActivitySectionState
    extends ConsumerState<DesktopBookDetailActivitySection> {
  int _windowDays = 14;
  bool? _userSelectedBookScope;
  int? _hoveredIndex;
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant DesktopBookDetailActivitySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _userSelectedBookScope = null;
      _hoveredIndex = null;
      _selectedIndex = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final overviewAsync = ref.watch(readerStatsOverviewProvider);
    final readingStats = ref.watch(readerStatsProvider).asData?.value;
    final itemActivity =
        ref
            .watch(
              readerItemActivityProvider((
                itemId: widget.item.id,
                days: _windowDays,
              )),
            )
            .asData
            ?.value;

    final overview = overviewAsync.asData?.value;
    if (overview == null && overviewAsync.isLoading) {
      return const DesktopDetailPanel(
        child: DesktopSkeletonRows(count: 4, avatar: false),
      );
    }
    if (overview == null && overviewAsync.hasError) {
      return DesktopDetailPanel(
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
        child: DesktopEmpty(
          icon: DesktopIcons.info,
          message: failureToast(
            l10n,
            l10n.desktopBookNoActivity,
            overviewAsync.error!,
          ),
          actionLabel: l10n.coreRetry,
          onAction: () {
            ref.invalidate(readerStatsOverviewProvider);
            ref.invalidate(readerStatsProvider);
            ref.invalidate(
              readerItemActivityProvider((
                itemId: widget.item.id,
                days: _windowDays,
              )),
            );
          },
        ),
      );
    }

    final resolvedOverview = overview!;
    final showThisBook =
        _userSelectedBookScope ??
        (itemActivity != null && itemActivity.sessionCount > 0);
    final otherInProgress = resolvedOverview.inProgressItems
        .where((candidate) => candidate.id != widget.item.id)
        .take(6)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ActivitySummaryStrip(
          overview: resolvedOverview,
          readingStats: readingStats,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 840;
            final chartPanel = _ActivityChartPanel(
              overview: resolvedOverview,
              itemActivity: itemActivity,
              showThisBook: showThisBook,
              windowDays: _windowDays,
              hoveredIndex: _hoveredIndex,
              selectedIndex: _selectedIndex,
              fillHeight: wide,
              onScopeChanged:
                  (bookScope) => setState(() {
                    _userSelectedBookScope = bookScope;
                    _hoveredIndex = null;
                    _selectedIndex = null;
                  }),
              onWindowChanged:
                  (days) => setState(() {
                    _windowDays = days;
                    _hoveredIndex = null;
                    _selectedIndex = null;
                  }),
              onHoverChanged: (index) {
                if (_hoveredIndex != index) {
                  setState(() => _hoveredIndex = index);
                }
              },
              onSelectChanged:
                  (index) => setState(() {
                    _selectedIndex = _selectedIndex == index ? null : index;
                  }),
            );
            final titleCard = _CurrentTitleActivityPanel(
              item: widget.item,
              chapters: widget.chapters,
              progress: widget.progress,
              itemActivity: itemActivity,
              comicManifest: widget.comicManifest,
              currentComicPageId: widget.currentComicPageId,
              onSwitchTab: widget.onSwitchTab,
            );
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [chartPanel, const SizedBox(height: 16), titleCard],
              );
            }
            final rightWidth = math.max(
              300.0,
              (constraints.maxWidth - 16) * 0.36,
            );
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: chartPanel),
                  const SizedBox(width: 16),
                  SizedBox(width: rightWidth, child: titleCard),
                ],
              ),
            );
          },
        ),
        if (itemActivity != null && itemActivity.recentSessions.isNotEmpty) ...[
          const SizedBox(height: 16),
          _RecentSessionsPanel(sessions: itemActivity.recentSessions),
        ],
        if (otherInProgress.isNotEmpty) ...[
          const SizedBox(height: 16),
          _AlsoReadingPanel(items: otherInProgress),
        ],
      ],
    );
  }
}

class _ActivitySummaryStrip extends StatelessWidget {
  const _ActivitySummaryStrip({
    required this.overview,
    required this.readingStats,
  });

  final ReaderStatsOverview overview;
  final ReaderReadingStats? readingStats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final todayMinutes =
        readingStats?.totalMinutesToday ??
        (overview.dailyMinutes.isNotEmpty
            ? overview.dailyMinutes.last.minutes
            : 0);
    final weekSlice =
        overview.dailyMinutes.length > 7
            ? overview.dailyMinutes.sublist(overview.dailyMinutes.length - 7)
            : overview.dailyMinutes;
    final weekMinutes =
        readingStats?.totalMinutesThisWeek ??
        weekSlice.fold<int>(0, (sum, day) => sum + day.minutes);
    final activeDays14 =
        overview.dailyMinutes.where((day) => day.minutes > 0).length;
    final streak = readingStats?.currentStreak ?? 0;
    final longest = readingStats?.longestStreak ?? 0;

    return DesktopDetailMetaStrip(
      cells: [
        DesktopDetailMetaCell(
          eyebrow: l10n.readerStatsToday,
          value: _formatMinutes(l10n, todayMinutes),
          subtext:
              todayMinutes > 0
                  ? l10n.readerStatsActivity
                  : l10n.desktopReaderNoReading,
        ),
        DesktopDetailMetaCell(
          eyebrow: l10n.readerStatsWeek,
          value: _formatMinutes(l10n, weekMinutes),
          subtext: l10n.desktopBookActivityActiveDays(
            activeDays14,
            math.max(overview.dailyMinutes.length, 14),
          ),
        ),
        DesktopDetailMetaCell(
          eyebrow: l10n.readerStatsStreak,
          value: l10n.readerStatsDayCount(streak),
          subtext: l10n.desktopBookActivityLongestStreak(longest),
        ),
        DesktopDetailMetaCell(
          eyebrow: l10n.readerStatsInLibrary,
          value: '${overview.completedCount} / ${overview.totalItems}',
          subtext: l10n.desktopBookActivitySummary(
            overview.completedCount,
            overview.inProgressCount,
          ),
        ),
      ],
    );
  }
}

class _ActivityChartPanel extends StatelessWidget {
  const _ActivityChartPanel({
    required this.overview,
    required this.itemActivity,
    required this.showThisBook,
    required this.windowDays,
    required this.hoveredIndex,
    required this.selectedIndex,
    required this.fillHeight,
    required this.onScopeChanged,
    required this.onWindowChanged,
    required this.onHoverChanged,
    required this.onSelectChanged,
  });

  final ReaderStatsOverview overview;
  final ReaderItemActivity? itemActivity;
  final bool showThisBook;
  final int windowDays;
  final int? hoveredIndex;
  final int? selectedIndex;
  final bool fillHeight;
  final ValueChanged<bool> onScopeChanged;
  final ValueChanged<int> onWindowChanged;
  final ValueChanged<int?> onHoverChanged;
  final ValueChanged<int> onSelectChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final sourceDays =
        showThisBook
            ? (itemActivity?.dailyMinutes ?? const <ReaderDailyMinutes>[])
            : overview.dailyMinutes;
    final days = _normalizeDays(sourceDays, windowDays);
    final totalMinutes = days.fold<int>(0, (sum, day) => sum + day.minutes);
    final activeDays = days.where((day) => day.minutes > 0).length;
    final maxMinutes = days.fold<int>(0, (m, day) => math.max(m, day.minutes));
    final avgMinutes = activeDays > 0 ? (totalMinutes / activeDays).round() : 0;

    final focusedIndex = hoveredIndex ?? selectedIndex;
    final focusedDay =
        focusedIndex != null && focusedIndex >= 0 && focusedIndex < days.length
            ? days[focusedIndex]
            : null;
    final subtitleText =
        focusedDay != null
            ? '${_shortMonthDay(focusedDay.date)} · ${focusedDay.minutes > 0 ? _formatMinutes(l10n, focusedDay.minutes) : l10n.desktopReaderNoReading}'
            : '${l10n.desktopBookActivityActiveDays(activeDays, days.length)} · ${_formatMinutes(l10n, totalMinutes)}';

    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.readerStatsActivity,
                    style: DesktopType.panelTitle(skin.text),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitleText,
                    style: DesktopType.caption(
                      focusedDay != null ? skin.accent : skin.text3,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DesktopSeg<bool>(
                    options: const [true, false],
                    value: showThisBook,
                    labelOf:
                        (bookScope) =>
                            bookScope
                                ? (isZh ? '本作' : 'This book')
                                : (isZh ? '全库' : 'Library'),
                    onChanged: onScopeChanged,
                  ),
                  DesktopSeg<int>(
                    options: const [7, 14],
                    value: windowDays,
                    labelOf:
                        (days) =>
                            days == 7
                                ? l10n.desktopBookActivityLast7
                                : l10n.desktopBookActivityLast14,
                    onChanged: onWindowChanged,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (days.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: DesktopEmpty(
                icon: DesktopIcons.clock,
                message: l10n.desktopBookNoActivity,
                actionLabel: null,
              ),
            )
          else
            SizedBox(
              height: 176,
              child: Stack(
                children: [
                  Positioned.fill(
                    bottom: 24,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _ChartGuideLine(
                          label:
                              maxMinutes > 0
                                  ? _formatAxisMinutes(maxMinutes)
                                  : '',
                        ),
                        _ChartGuideLine(
                          label:
                              maxMinutes >= 2
                                  ? _formatAxisMinutes((maxMinutes / 2).round())
                                  : '',
                        ),
                        const _ChartGuideLine(label: ''),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 52),
                    child: _ActivityBarPlot(
                      days: days,
                      maxMinutes: maxMinutes,
                      windowDays: windowDays,
                      hoveredIndex: hoveredIndex,
                      focusedIndex: focusedIndex,
                      onHoverChanged: onHoverChanged,
                      onSelectChanged: onSelectChanged,
                    ),
                  ),
                ],
              ),
            ),
          if (fillHeight) const Spacer(),
          const SizedBox(height: 14),
          Divider(height: 1, color: skin.line),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              if (showThisBook && itemActivity != null) ...[
                _FooterStatPill(
                  icon: DesktopIcons.clock,
                  label:
                      isZh
                          ? '本作累计 ${_formatDurationSeconds(l10n, itemActivity!.totalDurationSeconds)}'
                          : 'Book total ${_formatDurationSeconds(l10n, itemActivity!.totalDurationSeconds)}',
                ),
                _FooterStatPill(
                  icon: DesktopIcons.history,
                  label:
                      isZh
                          ? '${itemActivity!.sessionCount} 次会话 · 均次 ${_formatDurationSeconds(l10n, itemActivity!.avgSessionSeconds)}'
                          : '${itemActivity!.sessionCount} sessions · avg ${_formatDurationSeconds(l10n, itemActivity!.avgSessionSeconds)}',
                ),
              ] else ...[
                _FooterStatPill(
                  icon: DesktopIcons.clock,
                  label: l10n.desktopBookActivityDailyAvg(
                    _formatMinutes(l10n, avgMinutes),
                  ),
                ),
                _FooterStatPill(
                  icon: DesktopIcons.book,
                  label: l10n.desktopBookActivitySummary(
                    overview.completedCount,
                    overview.inProgressCount,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartGuideLine extends StatelessWidget {
  const _ChartGuideLine({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: skin.line)),
        if (label.isNotEmpty) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.visible,
              softWrap: false,
              textAlign: TextAlign.right,
              style: DesktopType.nano(
                skin.text3,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ] else
          const SizedBox(width: 52),
      ],
    );
  }
}

/// 整图统一的指针追踪柱状画布：用单个 `MouseRegion` 连续映射 `localPosition.dx`
/// 到柱索引，避免相邻柱之间独立 `MouseRegion` 的 `onEnter`/`onExit` 竞争造成闪烁。
class _ActivityBarPlot extends StatefulWidget {
  const _ActivityBarPlot({
    required this.days,
    required this.maxMinutes,
    required this.windowDays,
    required this.hoveredIndex,
    required this.focusedIndex,
    required this.onHoverChanged,
    required this.onSelectChanged,
  });

  final List<ReaderDailyMinutes> days;
  final int maxMinutes;
  final int windowDays;
  final int? hoveredIndex;
  final int? focusedIndex;
  final ValueChanged<int?> onHoverChanged;
  final ValueChanged<int> onSelectChanged;

  @override
  State<_ActivityBarPlot> createState() => _ActivityBarPlotState();
}

class _ActivityBarPlotState extends State<_ActivityBarPlot> {
  int? _indexForDx(double dx) {
    final box = context.findRenderObject() as RenderBox?;
    final width = box?.size.width ?? 0;
    if (width <= 0 || widget.days.isEmpty) return null;
    final ratio = (dx / width).clamp(0.0, 0.999999);
    return (ratio * widget.days.length).floor().clamp(
      0,
      widget.days.length - 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.windowDays > 7;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onHover: (event) {
        final next = _indexForDx(event.localPosition.dx);
        if (next != widget.hoveredIndex) {
          widget.onHoverChanged(next);
        }
      },
      onExit: (_) {
        if (widget.hoveredIndex != null) {
          widget.onHoverChanged(null);
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final index = _indexForDx(details.localPosition.dx);
          if (index != null) {
            widget.onSelectChanged(index);
          }
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var index = 0; index < widget.days.length; index++)
              _ActivityDayBar(
                day: widget.days[index],
                maxMinutes: widget.maxMinutes,
                isToday: index == widget.days.length - 1,
                isFocused: widget.focusedIndex == index,
                compact: compact,
                showLabel:
                    widget.windowDays <= 7 ||
                    index == 0 ||
                    index == widget.days.length ~/ 2 ||
                    index == widget.days.length - 1,
                label:
                    widget.windowDays <= 7
                        ? _weekdayShort(context, widget.days[index].date)
                        : _shortMonthDay(widget.days[index].date),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActivityDayBar extends StatelessWidget {
  const _ActivityDayBar({
    required this.day,
    required this.maxMinutes,
    required this.isToday,
    required this.isFocused,
    required this.compact,
    required this.showLabel,
    required this.label,
  });

  final ReaderDailyMinutes day;
  final int maxMinutes;
  final bool isToday;
  final bool isFocused;
  final bool compact;
  final bool showLabel;
  final String label;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final isZero = day.minutes <= 0;
    final heightFactor =
        isZero || maxMinutes <= 0
            ? 0.03
            : (day.minutes / maxMinutes).clamp(0.10, 1.0);
    final barRadius = BorderRadius.vertical(
      top: Radius.circular(compact ? 5 : 8),
      bottom: const Radius.circular(2),
    );

    return Expanded(
      child: AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        curve: DesktopMotion.ease,
        margin: EdgeInsets.symmetric(horizontal: compact ? 1 : 2),
        padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          // 注意：skin.raise2 已按深浅主题校准为 6.5% / 8% 极轻透明层；
          // 严禁对低透明表面令牌再强设高 alpha，否则悬停列会亮成近似数据柱的实心块。
          color: isFocused ? skin.raise2 : Colors.transparent,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  widthFactor: 1.0,
                  heightFactor: heightFactor,
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.ease,
                    decoration: BoxDecoration(
                      borderRadius: barRadius,
                      color:
                          isZero
                              ? (isFocused
                                  ? skin.accent.withValues(alpha: 0.42)
                                  : skin.line2)
                              : null,
                      gradient:
                          isZero
                              ? null
                              : LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors:
                                    isFocused || isToday
                                        ? [
                                          skin.brightAccent,
                                          skin.accent.withValues(alpha: 0.86),
                                        ]
                                        : [
                                          skin.accent.withValues(alpha: 0.84),
                                          skin.accent.withValues(alpha: 0.44),
                                        ],
                              ),
                      border: Border.all(
                        color:
                            !isZero && isFocused
                                ? skin.brightAccent
                                : Colors.transparent,
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 16,
              child: Center(
                child:
                    showLabel
                        ? Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.visible,
                          softWrap: false,
                          style: DesktopType.nano(
                            isFocused || isToday ? skin.accent : skin.text3,
                          ).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        )
                        : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterStatPill extends StatelessWidget {
  const _FooterStatPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: skin.text3),
        const SizedBox(width: 6),
        Text(label, style: DesktopType.caption(skin.text2)),
      ],
    );
  }
}

class _CurrentTitleActivityPanel extends ConsumerWidget {
  const _CurrentTitleActivityPanel({
    required this.item,
    required this.chapters,
    required this.progress,
    required this.itemActivity,
    required this.comicManifest,
    required this.currentComicPageId,
    required this.onSwitchTab,
  });

  final ReaderItem item;
  final List<ReaderChapter> chapters;
  final ReaderProgress? progress;
  final ReaderItemActivity? itemActivity;
  final ComicManifest? comicManifest;
  final String? currentComicPageId;
  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isComic = item.isComic;
    final percent = normalizeReaderProgressPercent(
      progress?.progressPercent ?? item.progressPercent,
    );
    final isCompleted = isReaderProgressCompleted(percent);
    final statusLabel =
        isCompleted
            ? l10n.desktopBookFinished
            : percent > 0
            ? '${l10n.readerStatsInProgress} · ${percent.round()}%'
            : l10n.desktopBookActivityNotStarted;

    final annotationsCount =
        isComic
            ? 0
            : (ref
                    .watch(readerItemAnnotationsProvider(item.id))
                    .asData
                    ?.value
                    .length ??
                0);
    final bookmarksCount =
        isComic
            ? 0
            : (ref
                    .watch(readerItemBookmarksProvider(item.id))
                    .asData
                    ?.value
                    .length ??
                0);

    final positionLabel = _resolvePositionLabel(l10n);
    final lastReadAt = progress?.updatedAt ?? item.updatedAt;
    final readingModeLabel = _resolveReadingModeLabel(l10n);

    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.desktopBookActivityThisTitle,
                  style: DesktopType.panelTitle(skin.text),
                ),
              ),
              DesktopChip(
                statusLabel,
                tone: isCompleted ? skin.ok : skin.accent,
              ),
            ],
          ),
          const SizedBox(height: 14),
          DesktopProgress(
            fraction: (percent / 100.0).clamp(0.0, 1.0),
            large: true,
          ),
          const SizedBox(height: 14),
          _TitleFactRow(
            icon: DesktopIcons.book,
            label: l10n.desktopBookActivityCurrentPosition,
            value: positionLabel,
          ),
          _TitleFactRow(
            icon: DesktopIcons.clock,
            label: l10n.readerDetailLastRead,
            value:
                (itemActivity?.lastReadAt ?? lastReadAt) != null
                    ? _formatDateTime(itemActivity?.lastReadAt ?? lastReadAt!)
                    : '—',
          ),
          if (itemActivity != null && itemActivity!.sessionCount > 0)
            _TitleFactRow(
              icon: DesktopIcons.history,
              label:
                  Localizations.localeOf(context).languageCode == 'zh'
                      ? '本作累计'
                      : 'Book total',
              value:
                  '${_formatDurationSeconds(l10n, itemActivity!.totalDurationSeconds)} · ${itemActivity!.sessionCount}${Localizations.localeOf(context).languageCode == 'zh' ? ' 次' : 'x'}',
            ),
          _TitleFactRow(
            icon: DesktopIcons.history,
            label: l10n.readerDetailAdded,
            value: item.createdAt != null ? _formatDate(item.createdAt!) : '—',
          ),
          if (readingModeLabel != null)
            _TitleFactRow(
              icon: DesktopIcons.list,
              label: l10n.desktopBookActivityReadingMode,
              value: readingModeLabel,
            ),
          if (isComic) ...[
            _TitleFactRow(
              icon: DesktopIcons.image,
              label: l10n.readerDetailPlates,
              value:
                  comicManifest != null
                      ? l10n.bookDetailChapterPages(comicManifest!.pages.length)
                      : '—',
              onTap: comicManifest != null ? () => onSwitchTab(2) : null,
            ),
            _TitleFactRow(
              icon: DesktopIcons.folder,
              label: l10n.readerComicSources,
              value:
                  comicManifest != null
                      ? '${comicManifest!.sources.length}'
                      : '—',
              onTap: comicManifest != null ? () => onSwitchTab(3) : null,
              last: true,
            ),
          ] else
            _TitleFactRow(
              icon: DesktopIcons.edit,
              label: l10n.readerNavNotes,
              value:
                  '${l10n.readerDetailAnnotations} $annotationsCount · ${l10n.readerDetailBookmarks} $bookmarksCount',
              onTap: () => onSwitchTab(2),
              last: true,
            ),
        ],
      ),
    );
  }

  String _resolvePositionLabel(AppLocalizations l10n) {
    if (item.isComic) {
      final pages = comicManifest?.pages ?? const <ComicPage>[];
      if (pages.isNotEmpty) {
        final idx = _resolvePageIndex(pages);
        if (idx >= 0) {
          return l10n.desktopComicPagePosition(idx + 1, pages.length);
        }
      }
      if ((item.currentChapterTitle ?? '').trim().isNotEmpty) {
        return item.currentChapterTitle!.trim();
      }
      return '—';
    }
    final chapterId = progress?.chapterId;
    if (chapterId != null && chapterId.isNotEmpty) {
      for (final chapter in chapters) {
        if (chapter.id == chapterId) {
          return chapter.title;
        }
      }
    }
    if ((item.currentChapterTitle ?? '').trim().isNotEmpty) {
      return item.currentChapterTitle!.trim();
    }
    return '—';
  }

  int _resolvePageIndex(List<ComicPage> pages) {
    if (currentComicPageId != null && currentComicPageId!.isNotEmpty) {
      final byId = pages.indexWhere((page) => page.id == currentComicPageId);
      if (byId >= 0) return byId;
    }
    final pageIndex = progress?.pageIndex;
    if (pageIndex != null && pageIndex >= 0 && pageIndex < pages.length) {
      return pageIndex;
    }
    return -1;
  }

  String? _resolveReadingModeLabel(AppLocalizations l10n) {
    if (item.isComic) {
      final dir = comicManifest?.readingDirection?.toUpperCase();
      if (dir == 'RTL') return l10n.readerDetailDirectionRtl;
      if (dir == 'LTR') return l10n.readerDetailDirectionLtr;
      return null;
    }
    final raw = progress?.readingMode.trim().toUpperCase();
    if (raw == null || raw.isEmpty) return null;
    return switch (raw) {
      'PAGE' || 'PAGED' => l10n.readerModePage,
      'SCROLL' => l10n.readerModeScroll,
      'BOOK' || 'FLIP' => l10n.readerModeBook,
      'SWIPE' => l10n.readerModeSwipe,
      _ => raw,
    };
  }
}

class _TitleFactRow extends StatelessWidget {
  const _TitleFactRow({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: skin.line)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: skin.text3),
          const SizedBox(width: 8),
          Text(label, style: DesktopType.caption(skin.text3)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: DesktopType.numeric(
                onTap != null ? skin.accent : skin.text,
              ),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(DesktopIcons.chevron, size: 13, color: skin.accent),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: row,
      ),
    );
  }
}

class _RecentSessionsPanel extends StatefulWidget {
  const _RecentSessionsPanel({required this.sessions});

  final List<ReaderSessionRecord> sessions;

  @override
  State<_RecentSessionsPanel> createState() => _RecentSessionsPanelState();
}

class _RecentSessionsPanelState extends State<_RecentSessionsPanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final visible =
        _expanded ? widget.sessions : widget.sessions.take(5).toList();
    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                isZh ? '本作最近阅读会话' : 'Recent Sessions',
                style: DesktopType.panelTitle(skin.text),
              ),
              const SizedBox(width: 8),
              DesktopChip('${widget.sessions.length}'),
              const Spacer(),
              if (widget.sessions.length > 5)
                DesktopButton(
                  label:
                      _expanded
                          ? (isZh ? '收起' : 'Show less')
                          : (isZh
                              ? '展开全部 (${widget.sessions.length})'
                              : 'Show all (${widget.sessions.length})'),
                  variant: DesktopButtonVariant.ghost,
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) Divider(height: 1, color: skin.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Icon(DesktopIcons.clock, size: 13, color: skin.text3),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _formatDateTime(visible[i].startedAt),
                      style: DesktopType.numeric(skin.text2),
                    ),
                  ),
                  Text(
                    _formatDurationSeconds(l10n, visible[i].durationSeconds),
                    style: DesktopType.numeric(skin.accent),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AlsoReadingPanel extends StatelessWidget {
  const _AlsoReadingPanel({required this.items});

  final List<ReaderItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopDetailPanel(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                l10n.desktopBookActivityAlsoReading,
                style: DesktopType.panelTitle(skin.text),
              ),
              const SizedBox(width: 8),
              DesktopChip('${items.length}'),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 12.0;
              final columns =
                  constraints.maxWidth >= 820
                      ? 3
                      : (constraints.maxWidth >= 520 ? 2 : 1);
              final cardWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final other in items)
                    SizedBox(
                      width: cardWidth,
                      child: _AlsoReadingCard(item: other),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AlsoReadingCard extends StatelessWidget {
  const _AlsoReadingCard({required this.item});

  final ReaderItem item;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap:
                () => desktopPush(context, DesktopRoutes.bookDetail(item.id)),
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: hovered ? skin.raise2 : skin.raise,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: hovered ? skin.line2 : skin.line),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 38,
                      height: 54,
                      child: DesktopCover(
                        url: item.coverUrl,
                        kind: DesktopCoverKind.reader,
                        readerItemId: item.id,
                        fallbackIcon: DesktopIcons.book,
                        cacheWidth: 96,
                        cacheHeight: 140,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.rowTitle(skin.text),
                        ),
                        if ((item.authorName ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.authorName!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.caption(skin.text3),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DesktopProgress(
                                fraction: (percent / 100.0).clamp(0.0, 1.0),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${percent.round()}%',
                              style: DesktopType.nano(skin.text2),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

List<ReaderDailyMinutes> _normalizeDays(
  List<ReaderDailyMinutes> source,
  int windowDays,
) {
  if (source.isEmpty) return const [];
  if (source.length >= windowDays) {
    return source.sublist(source.length - windowDays);
  }
  final firstDate = source.first.date;
  final missing = windowDays - source.length;
  return <ReaderDailyMinutes>[
    for (var i = missing; i >= 1; i--)
      ReaderDailyMinutes(
        date: firstDate.subtract(Duration(days: i)),
        minutes: 0,
      ),
    ...source,
  ];
}

String _formatDurationSeconds(AppLocalizations l10n, int seconds) {
  if (seconds <= 0) return l10n.desktopBookMinutesOnly(0);
  if (seconds < 60) {
    return '${seconds}s';
  }
  return _formatMinutes(l10n, (seconds / 60).round());
}

String _formatMinutes(AppLocalizations l10n, int minutes) {
  if (minutes <= 0) return l10n.desktopBookMinutesOnly(0);
  if (minutes < 60) return l10n.desktopBookMinutesOnly(minutes);
  final hours = minutes ~/ 60;
  final rem = minutes % 60;
  if (rem == 0) return l10n.desktopBookHoursOnly(hours);
  return l10n.desktopBookHoursMinutes(hours, rem);
}

/// 柱图 Y 轴紧凑刻度（如 `6h`、`3.5h`、`45m`），避免中文全称在窄轴列里被截断成 `6 小时...`。
String _formatAxisMinutes(int minutes) {
  if (minutes <= 0) return '0m';
  if (minutes < 60) return '${minutes}m';
  final hours = minutes / 60.0;
  final rounded = (hours * 10).round() / 10.0;
  if (rounded == rounded.roundToDouble()) {
    return '${rounded.round()}h';
  }
  return '${rounded.toStringAsFixed(1)}h';
}

String _shortMonthDay(DateTime value) {
  final local = value.toLocal();
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$m/$d';
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '${local.year}-$m-$d';
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$m-$d $hh:$mm';
}

String _weekdayShort(BuildContext context, DateTime value) {
  final l10n = AppLocalizations.of(context);
  final names = [
    l10n.weekdayShortMon,
    l10n.weekdayShortTue,
    l10n.weekdayShortWed,
    l10n.weekdayShortThu,
    l10n.weekdayShortFri,
    l10n.weekdayShortSat,
    l10n.weekdayShortSun,
  ];
  return names[(value.weekday - 1).clamp(0, 6)];
}
