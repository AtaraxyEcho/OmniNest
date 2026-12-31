import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/features/reader/application/reader_analytics_providers.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_import_queue_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_goals_and_heatmap.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_import_queue_cards.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_import_section.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_metadata_section.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_opds_and_duplicates_section.dart';

/// 桌面端阅读统计页（对齐 `/reader/stats`）。
class DesktopReaderStatsPage extends ConsumerStatefulWidget {
  const DesktopReaderStatsPage({super.key});

  @override
  ConsumerState<DesktopReaderStatsPage> createState() =>
      _DesktopReaderStatsPageState();
}

class _DesktopReaderStatsPageState
    extends ConsumerState<DesktopReaderStatsPage> {
  ReaderStatsOverview? _lastOverview;

  int _streakOf(ReaderStatsOverview overview) {
    final authoritative = ref.watch(readerStatsProvider).asData?.value;
    if (authoritative != null) return authoritative.currentStreak;
    final days = overview.dailyMinutes;
    if (days.isEmpty) return 0;
    var streak = 0;
    final startIdx =
        days.last.minutes == 0 && days.length > 1
            ? days.length - 2
            : days.length - 1;
    for (var i = startIdx; i >= 0; i--) {
      if (days[i].minutes > 0) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final overviewAsync = ref.watch(readerStatsOverviewProvider);
    ref.listen(readerStatsOverviewProvider, (_, next) {
      final value = next.asData?.value;
      if (value != null) _lastOverview = value;
    });
    final overview = overviewAsync.asData?.value ?? _lastOverview;

    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: 980,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DesktopLink(
                  label: l10n.desktopNavReader,
                  icon: DesktopIcons.left,
                  trailing: false,
                  onPressed:
                      () => exitDetailRoute(
                        context,
                        fallbackRoute: DesktopRoutes.reader,
                      ),
                ),
              ),
            ),
            DesktopPageHead(
              eyebrow: l10n.desktopNavReader,
              title: l10n.readerStatsTitle,
              subtitle: l10n.readerStatsActivity,
              actions: [
                DesktopButton(
                  label: l10n.readerRefresh,
                  icon: DesktopIcons.retry,
                  variant: DesktopButtonVariant.ghost,
                  onPressed: () {
                    ref.invalidate(readerStatsOverviewProvider);
                    ref.invalidate(readerStatsProvider);
                    ref.invalidate(readerReadingGoalsProvider);
                    ref.invalidate(readerHeatmapProvider);
                  },
                ),
              ],
            ),
            if (overview != null)
              _DesktopReaderStatsBody(
                overview: overview,
                streak: _streakOf(overview),
              )
            else if (overviewAsync.hasError)
              DesktopErrorView(
                message:
                    describeUserFacingError(
                      overviewAsync.error!,
                      l10n: l10n,
                    ).displayMessage,
                onRetry: () => ref.invalidate(readerStatsOverviewProvider),
              )
            else
              DesktopCard(
                child: SizedBox(
                  height: 180,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppLoading(),
                        const SizedBox(height: 12),
                        Text(
                          l10n.readerStatsTitle,
                          style: DesktopType.dense(skin.text3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DesktopReaderStatsBody extends StatelessWidget {
  const _DesktopReaderStatsBody({required this.overview, required this.streak});

  final ReaderStatsOverview overview;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final minutesUnit = l10n.readerStatsMinutes(1).replaceAll('1', '').trim();
    final todayMinutes =
        overview.dailyMinutes.isEmpty ? 0 : overview.dailyMinutes.last.minutes;
    final days = overview.dailyMinutes;
    final weekTake = days.length >= 7 ? 7 : days.length;
    final weekMinutes = days
        .skip(days.length - weekTake)
        .fold(0, (sum, d) => sum + d.minutes);

    (String, String) formatDuration(int minutes) {
      if (minutes >= 60) {
        final h = minutes ~/ 60;
        final m = minutes % 60;
        final val =
            isZh
                ? (m > 0 ? '$h小时$m分' : '$h小时')
                : (m > 0 ? '${h}h ${m}m' : '${h}h');
        return (val, '');
      }
      return ('$minutes', minutesUnit);
    }

    final todayStat = formatDuration(todayMinutes);
    final weekStat = formatDuration(weekMinutes);
    final maxMinutes = days.fold(1, (m, d) => d.minutes > m ? d.minutes : m);

    String formatDay(DateTime date) {
      final mm = date.month.toString().padLeft(2, '0');
      final dd = date.day.toString().padLeft(2, '0');
      return '$mm-$dd';
    }

    final chartItems = <DesktopChartBarItem>[
      for (var i = 0; i < days.length; i++)
        () {
          final day = days[i];
          final isToday = i == days.length - 1;
          final barColor =
              day.minutes <= 0
                  ? skin.line
                  : isToday
                  ? skin.accent
                  : skin.accent.withValues(alpha: 0.65);
          return DesktopChartBarItem(
            fraction:
                day.minutes <= 0
                    ? 0.03
                    : (day.minutes / maxMinutes).clamp(0.05, 1.0),
            color: barColor,
            secondaryColor: barColor,
            tipTitle: formatDay(day.date),
            tipValue:
                day.minutes <= 0
                    ? l10n.readerStatsMinutes(0)
                    : l10n.readerStatsMinutes(day.minutes),
          );
        }(),
    ];

    final breakdownRows = <(String, int, int?)>[
      (l10n.readerStatsCompleted, overview.completedCount, overview.totalItems),
      (
        l10n.readerStatsInProgress,
        overview.inProgressCount,
        overview.totalItems,
      ),
      (l10n.readerStatsInLibrary, overview.totalItems, null),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final tiles = [
              _ReaderStatTile(
                label: l10n.readerStatsToday,
                value: todayStat.$1,
                unit: todayStat.$2,
              ),
              _ReaderStatTile(
                label: l10n.readerStatsWeek,
                value: weekStat.$1,
                unit: weekStat.$2,
              ),
              _ReaderStatTile(
                label: l10n.readerStatsStreak,
                value: '$streak',
                unit: l10n.readerStatsDayUnit,
              ),
              _ReaderStatTile(
                label: l10n.readerStatsBooksRead,
                value: '${overview.completedCount}',
                unit: '',
              ),
            ];
            final cols = constraints.maxWidth >= 680 ? 4 : 2;
            final width = (constraints.maxWidth - (cols - 1) * 12) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final tile in tiles) SizedBox(width: width, child: tile),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        const ReaderReadingGoalsCard(isDesktop: true),
        const SizedBox(height: 18),
        const ReaderYearlyHeatmapCard(isDesktop: true),
        const SizedBox(height: 18),
        DesktopCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: DesktopEyebrow(l10n.readerStatsActivity)),
                  Text(
                    l10n.readerStatsLast14,
                    style: DesktopType.caption(skin.text3),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              DesktopInteractiveBarChart(
                items: chartItems,
                height: 108,
                barSpacing: 6,
                minFraction: 0.03,
                barBorderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
                animateHeight: false,
                axisStartLabel:
                    days.isNotEmpty ? formatDay(days.first.date) : null,
                axisEndLabel:
                    days.isNotEmpty ? formatDay(days.last.date) : null,
                axisLabelStyle: DesktopType.caption(skin.text3),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        DesktopCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DesktopEyebrow(l10n.readerStatsInLibrary),
              const SizedBox(height: 12),
              for (var i = 0; i < breakdownRows.length; i++) ...[
                if (i > 0) Divider(height: 1, color: skin.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          breakdownRows[i].$1,
                          style: DesktopType.body(skin.text2),
                        ),
                      ),
                      Text(
                        '${breakdownRows[i].$2}',
                        style: DesktopType.mono(skin.text),
                      ),
                      if (breakdownRows[i].$3 != null &&
                          breakdownRows[i].$3! > 0) ...[
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 120,
                          height: 4,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(color: skin.line),
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: (breakdownRows[i].$2 /
                                          breakdownRows[i].$3!)
                                      .clamp(0.0, 1.0),
                                  child: ColoredBox(color: skin.accent),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (overview.inProgressItems.isNotEmpty) ...[
          const SizedBox(height: 18),
          DesktopCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DesktopEyebrow(l10n.readerStatsInProgress),
                const SizedBox(height: 10),
                for (var i = 0; i < overview.inProgressItems.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: skin.line),
                  _DesktopInProgressRow(item: overview.inProgressItems[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ReaderStatTile extends StatelessWidget {
  const _ReaderStatTile({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DesktopEyebrow(label),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.pageTitle(skin.text),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 5),
                Text(unit, style: DesktopType.caption(skin.text3)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DesktopInProgressRow extends StatelessWidget {
  const _DesktopInProgressRow({required this.item});

  final ReaderItem item;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    return DesktopHover(
      builder: (context, hovered) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(context.push('/reader/items/${item.id}')),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.medium(
                          hovered ? skin.accent : skin.text,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (item.authorName?.isNotEmpty == true) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.authorName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 96,
                  height: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: skin.line),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (percent / 100).clamp(0.0, 1.0),
                          child: ColoredBox(color: skin.accent),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${percent.round()}%',
                  style: DesktopType.mono(skin.text2),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 桌面端阅读器内容管理页（对齐 `/reader/admin`）。
class DesktopReaderAdminPage extends ConsumerWidget {
  const DesktopReaderAdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final canManage = ref.watch(mediaWriteCapabilityProvider);
    if (!canManage) {
      return DesktopScrollTopFade(
        child: SingleChildScrollView(
          child: DesktopPage(
            maxWidth: 980,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DesktopLink(
                    label: l10n.desktopNavReader,
                    icon: DesktopIcons.left,
                    trailing: false,
                    onPressed:
                        () => exitDetailRoute(
                          context,
                          fallbackRoute: DesktopRoutes.reader,
                        ),
                  ),
                ),
              ),
              DesktopCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 48,
                  horizontal: 24,
                ),
                child: DesktopEmpty(
                  icon: DesktopIcons.lock,
                  message: l10n.readerManageHint,
                  actionLabel: null,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final stateAsync = ref.watch(readerCenterControllerProvider);
    final importJobs = ref.watch(readerImportQueueProvider);
    final items = stateAsync.asData?.value.items ?? const <ReaderItem>[];
    final inProgressItems =
        items.where((item) {
          final percent = normalizeReaderProgressPercent(item.progressPercent);
          return percent > 0 && percent < 100;
        }).toList();

    return DesktopScrollTopFade(
      child: InfiniteScrollTrigger(
        enabled:
            (stateAsync.asData?.value.itemsHasMore ?? false) &&
            !(stateAsync.asData?.value.itemsLoadingMore ?? false),
        onLoadMore:
            () =>
                ref
                    .read(readerCenterControllerProvider.notifier)
                    .loadMoreItems(),
        child: SingleChildScrollView(
          child: DesktopPage(
            maxWidth: 980,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DesktopLink(
                    label: l10n.desktopNavReader,
                    icon: DesktopIcons.left,
                    trailing: false,
                    onPressed:
                        () => exitDetailRoute(
                          context,
                          fallbackRoute: DesktopRoutes.reader,
                        ),
                  ),
                ),
              ),
              DesktopPageHead(
                eyebrow: l10n.desktopNavReader,
                title: l10n.readerAdminModuleTitle,
                subtitle: l10n.readerAdminModuleSubtitle,
                actions: [
                  DesktopButton(
                    label: l10n.readerRefresh,
                    icon: DesktopIcons.retry,
                    variant: DesktopButtonVariant.ghost,
                    onPressed:
                        () =>
                            ref
                                .read(readerCenterControllerProvider.notifier)
                                .refresh(),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DesktopEyebrow(l10n.readerImports),
                        const SizedBox(height: 14),
                        const ImportFromDeviceButton(),
                        if (importJobs.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          for (final job in importJobs)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: ImportJobRow(job: job),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  DesktopCard(
                    padding: const EdgeInsets.all(20),
                    child: ImportSection(
                      onImported:
                          () =>
                              ref
                                  .read(readerCenterControllerProvider.notifier)
                                  .refresh(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DesktopCard(
                    padding: const EdgeInsets.all(20),
                    child: MetadataSection(items: items),
                  ),
                  const SizedBox(height: 16),
                  const DesktopCard(
                    padding: EdgeInsets.all(20),
                    child: ReaderOpdsTokensSection(isDesktop: true),
                  ),
                  const SizedBox(height: 16),
                  const DesktopCard(
                    padding: EdgeInsets.all(20),
                    child: ReaderDuplicatesSection(isDesktop: true),
                  ),
                  const SizedBox(height: 16),
                  DesktopCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            DesktopEyebrow(l10n.readerHistory),
                            const SizedBox(width: 8),
                            DesktopChip('${inProgressItems.length}'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (inProgressItems.isEmpty)
                          Text(
                            l10n.adminHistoryEmpty,
                            style: DesktopType.dense(skin.text3),
                          )
                        else
                          for (var i = 0; i < inProgressItems.length; i++) ...[
                            if (i > 0) Divider(height: 1, color: skin.line),
                            _DesktopInProgressRow(item: inProgressItems[i]),
                          ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
