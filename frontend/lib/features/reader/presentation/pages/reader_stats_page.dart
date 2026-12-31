import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/widgets/desktop_chart_tooltip.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/reader/application/reader_analytics_providers.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_goals_and_heatmap.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_stats_tablet_view.dart';

/// 统计页：统计卡、14 天活动柱状图、书库构成与在读列表。
class ReaderStatsPage extends ConsumerWidget {
  const ReaderStatsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hosted = MobileShellScope.isHosted(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    if (hosted && isTablet) {
      return const ReaderStatsTabletView();
    }
    final rc = context.readerColors;
    final ink = hosted ? context.env.ink : rc.onSurface;
    final divider =
        hosted ? context.env.line13 : rc.outlineVariant.withValues(alpha: 0.6);
    final l10n = AppLocalizations.of(context);
    return ReaderPageScaffold(
      target: ReaderPageTarget.stats,
      hostedSurface: true,
      enablePopGuard: false,
      onRefresh: () async {
        ref.invalidate(readerStatsOverviewProvider);
        ref.invalidate(readerStatsProvider);
        ref.invalidate(readerReadingGoalsProvider);
        ref.invalidate(readerHeatmapProvider);
      },
      header:
          hosted
              ? MobileModuleHeader(
                title: l10n.readerStatsTitle,
                subtitle: l10n.readerStatsActivity,
                onBack:
                    () => exitDetailRoute(context, fallbackRoute: '/reader'),
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.readerStatsTitle,
                    style: TextStyle(
                      color: ink,
                      fontSize:
                          MediaQuery.sizeOf(context).width >= 1024 ? 36 : 30,
                      height: 1.15,
                      fontFamily: kReaderSerifFamily,
                      fontStyle: FontStyle.italic,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(height: 1, color: divider),
                ],
              ),
      headerPadding: hosted ? EdgeInsets.zero : null,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: hosted ? MediaQuery.paddingOf(context).bottom : 0,
        ),
        child: const _ReaderStatsOverviewSection(),
      ),
    );
  }
}

/// 统计概览区块。
///
/// 下拉刷新会 invalidate provider，使状态回到「无值 loading」：此时若渲染
/// 正文转圈，就会与壳层的下拉弧同屏，同一件事出现两个动画。因此保留上一份
/// 概览继续展示，只有真正的首屏（从未取到过数据）才出动图指示。
class _ReaderStatsOverviewSection extends ConsumerStatefulWidget {
  const _ReaderStatsOverviewSection();

  @override
  ConsumerState<_ReaderStatsOverviewSection> createState() =>
      _ReaderStatsOverviewSectionState();
}

class _ReaderStatsOverviewSectionState
    extends ConsumerState<_ReaderStatsOverviewSection> {
  ReaderStatsOverview? _lastOverview;

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(readerStatsOverviewProvider);
    ref.listen(readerStatsOverviewProvider, (_, next) {
      final value = next.asData?.value;
      if (value != null) {
        _lastOverview = value;
      }
    });
    final overview = overviewAsync.asData?.value ?? _lastOverview;
    if (overview != null) {
      return _StatsOverview(overview: overview, streak: _streakOf(overview));
    }
    if (overviewAsync.hasError) {
      final l10n = AppLocalizations.of(context);
      return AppErrorView(
        message: userFacingErrorText(overviewAsync.error!, l10n: l10n),
        onRetry: () => ref.invalidate(readerStatsOverviewProvider),
      );
    }
    return const SizedBox(height: 120, child: AppLoading());
  }

  /// 连续阅读天数：以后端按 365 天窗口算好的权威值为准。
  ///
  /// 概览只带最近 14 天，本地计数最多也只能到 14 天；权威值取不到时才退回
  /// 本地兜底算法。
  int _streakOf(ReaderStatsOverview overview) {
    final authoritative = ref.watch(readerStatsProvider).asData?.value;
    if (authoritative != null) {
      return authoritative.currentStreak;
    }
    return _localStreak(overview);
  }

  /// 本地兜底：从最近一个有阅读记录的日期往回数。
  ///
  /// 今天还没读不算断档——概览的最后一项就是今天，直接从它开始会在早上把
  /// 连续 30 天显示成 0 天，与后端口径不一致。
  int _localStreak(ReaderStatsOverview overview) {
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
}

class _StatsOverview extends StatelessWidget {
  const _StatsOverview({required this.overview, required this.streak});

  final ReaderStatsOverview overview;

  /// 连续阅读天数：由持 Provider 的上层算好传下来。
  final int streak;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final minutesUnit = l10n.readerStatsMinutes(1).replaceAll('1', '').trim();
    final booksUnit = isZh ? '本' : 'books';
    (String, String) formatDurationStat(int minutes) {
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

    final todayStat = formatDurationStat(_todayMinutes(overview));
    final weekStat = formatDurationStat(_weekMinutes(overview));
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isTablet ? 1120 : 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final cards = [
                  _StatCard(
                    label: l10n.readerStatsToday,
                    value: todayStat.$1,
                    unit: todayStat.$2,
                  ),
                  _StatCard(
                    label: l10n.readerStatsWeek,
                    value: weekStat.$1,
                    unit: weekStat.$2,
                  ),
                  _StatCard(
                    label: l10n.readerStatsStreak,
                    value: '$streak',
                    unit: l10n.readerStatsDayUnit,
                  ),
                  _StatCard(
                    label: l10n.readerStatsBooksRead,
                    value: '${overview.completedCount}',
                    unit: booksUnit,
                  ),
                ];
                // 移动端原型为单行 4 列紧凑指标卡；360dp 叠加大字号回落 2×2 避免严重截断，
                // 并使用 IntrinsicHeight 对齐 4 枚卡片等高（消除「1小时49分」卡片偏矮）。
                final narrowHighScale =
                    constraints.maxWidth < 400 &&
                    MediaQuery.textScalerOf(context).scale(1) > 1.25;
                final tabletPortraitFold =
                    ResponsiveBreakpoints.isTabletViewport(
                      MediaQuery.sizeOf(context),
                    ) &&
                    constraints.maxWidth <= 820;
                final isTablet = ResponsiveBreakpoints.isTabletViewport(
                  MediaQuery.sizeOf(context),
                );
                if ((hosted && !narrowHighScale && !tabletPortraitFold) ||
                    constraints.maxWidth >= 1024) {
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0)
                            SizedBox(width: isTablet ? 14 : (hosted ? 8 : 16)),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    ),
                  );
                }
                // 2×2 行式布局：卡片高度随内容伸缩，每行用 IntrinsicHeight 等高对齐。
                return Column(
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 16),
                          Expanded(child: cards[1]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards[2]),
                          const SizedBox(width: 16),
                          Expanded(child: cards[3]),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            SizedBox(height: hosted ? 22 : 32),
            const ReaderReadingGoalsCard(),
            SizedBox(height: hosted ? 22 : 32),
            const ReaderYearlyHeatmapCard(),
            SizedBox(height: hosted ? 28 : 40),
            _ActivityChart(overview: overview),
            if (!hosted) ...[
              const SizedBox(height: 40),
              _LibraryBreakdown(overview: overview),
            ],
            SizedBox(height: hosted ? 28 : 40),
            _InProgressList(items: overview.inProgressItems),
          ],
        ),
      ),
    );
  }

  int _todayMinutes(ReaderStatsOverview overview) {
    if (overview.dailyMinutes.isEmpty) return 0;
    return overview.dailyMinutes.last.minutes;
  }

  int _weekMinutes(ReaderStatsOverview overview) {
    final days = overview.dailyMinutes;
    if (days.isEmpty) return 0;
    final take = days.length >= 7 ? 7 : days.length;
    return days.skip(days.length - take).fold(0, (sum, d) => sum + d.minutes);
  }
}

/// 统计卡：细边框方块 + 小号大写字标签 + 大号数值。
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final isTablet =
        hosted &&
        ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
    final tb = isTablet ? TabletV2Tokens.of(context) : null;
    final rc = context.readerColors;
    final ink = tb?.panelInk ?? (hosted ? context.env.ink : rc.onSurface);
    final muted =
        tb?.panelMuted ?? (hosted ? context.env.inkMuted : rc.onSurfaceVariant);
    final border = hosted ? context.env.line13 : rc.outlineVariant;
    final isLightHosted = hosted && context.env.brightness == Brightness.light;
    return Container(
      padding: EdgeInsets.all(isTablet ? 18 : (hosted ? 12 : 16)),
      decoration:
          tb != null
              ? tb.panelDecoration(
                borderRadius: BorderRadius.circular(20),
                dense: true,
              )
              : BoxDecoration(
                color:
                    hosted
                        ? (isLightHosted
                            ? context.env.surfaceGlass
                            : context.env.line07)
                        : null,
                borderRadius: hosted ? BorderRadius.circular(18) : null,
                border: Border.all(
                  color: isLightHosted ? context.env.line07 : border,
                ),
                boxShadow:
                    isLightHosted
                        ? [
                          BoxShadow(
                            color: context.env.cardGlow,
                            blurRadius: 16,
                            spreadRadius: -10,
                            offset: const Offset(0, 6),
                          ),
                        ]
                        : null,
              ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: muted,
              fontSize:
                  isTablet
                      ? AppTypography.labelMicro
                      : (hosted
                          ? AppTypography.labelNano
                          : AppTypography.labelMicro),
              height: 1.2,
              letterSpacing: hosted ? 1.2 : 2,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: isTablet ? 10 : (hosted ? 8 : 12)),
          // 360-375dp 窄屏 4 卡单行净宽仅 ~50dp，用 FittedBox 自适应缩放避免大号数字截断成 "1..."。
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    color: ink,
                    // 平板使用 36px 衬线大字（原型 .stats-card strong），手机维持 24px 防止 4 列拥挤。
                    fontSize:
                        isTablet
                            ? AppTypography.displaySmall
                            : (hosted
                                ? AppTypography.headlineSmall
                                : AppTypography.headlineLarge),
                    height: 1,
                    fontFamily: kReaderSerifFamily,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: TextStyle(
                      color: muted,
                      fontSize:
                          hosted
                              ? AppTypography.labelNano
                              : AppTypography.labelSmall,
                      height: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 14 天活动柱状图：今日强调色，其余淡墨，桌面悬停弹出深色数据气泡并压暗非悬停柱。
class _ActivityChart extends StatelessWidget {
  const _ActivityChart({required this.overview});

  final ReaderStatsOverview overview;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final rc = context.readerColors;
    final muted = hosted ? context.env.inkMuted : rc.onSurfaceVariant;
    final track = hosted ? context.env.line13 : rc.outlineVariant;
    final accent = hosted ? context.env.accentInk : rc.reading;
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final days = overview.dailyMinutes;
    final maxMinutes = days.fold(
      1,
      (max, d) => d.minutes > max ? d.minutes : max,
    );
    final items = <DesktopChartBarItem>[
      for (var i = 0; i < days.length; i++) ...[
        () {
          final day = days[i];
          final isToday = i == days.length - 1;
          final barColor =
              day.minutes <= 0
                  ? track
                  : isToday
                  ? accent
                  : accent.withValues(alpha: 0.68);
          return DesktopChartBarItem(
            fraction:
                day.minutes <= 0
                    ? 0.025
                    : (day.minutes / maxMinutes).clamp(0.04, 1.0),
            color: barColor,
            secondaryColor: barColor,
            tipTitle: _formatDay(day.date),
            tipValue:
                day.minutes <= 0
                    ? (isZh ? '无阅读' : 'No reading')
                    : '${day.minutes} min',
          );
        }(),
      ],
    ];
    final axisStyle = TextStyle(
      color: muted,
      fontSize: AppTypography.labelMicro,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final isTablet =
        hosted &&
        ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
    final chartContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: _SectionLabel(label: l10n.readerStatsActivity)),
            Text(
              l10n.readerStatsLast14,
              style: TextStyle(
                color: muted,
                fontSize: AppTypography.labelMicro,
                height: 1.2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        DesktopInteractiveBarChart(
          items: items,
          height: isTablet ? 156 : 96,
          barSpacing: hosted ? 4 : 6,
          minFraction: 0.025,
          barBorderRadius:
              hosted
                  ? const BorderRadius.only(
                    topLeft: Radius.circular(5),
                    topRight: Radius.circular(5),
                    bottomLeft: Radius.circular(2),
                    bottomRight: Radius.circular(2),
                  )
                  : BorderRadius.zero,
          animateHeight: false,
          axisStartLabel: days.isNotEmpty ? _formatDay(days.first.date) : null,
          axisEndLabel: days.isNotEmpty ? _formatDay(days.last.date) : null,
          axisLabelStyle: axisStyle,
        ),
      ],
    );
    if (!isTablet) {
      return chartContent;
    }
    final tb = TabletV2Tokens.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: tb.panelDecoration(
        borderRadius: BorderRadius.circular(20),
        dense: true,
      ),
      child: chartContent,
    );
  }

  String _formatDay(DateTime date) {
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    return '$mm-$dd';
  }
}

/// 区块标签（大写字距风格）。
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(
        color:
            MobileShellScope.isHosted(context)
                ? context.env.inkMuted
                : context.readerColors.onSurfaceVariant,
        // ignore: font_size_whitelist
        fontSize: 10,
        height: 1.2,
        letterSpacing: 2.4,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// 书库构成三行：已完成 / 进行中 / 书库总数。
class _LibraryBreakdown extends StatelessWidget {
  const _LibraryBreakdown({required this.overview});

  final ReaderStatsOverview overview;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final rc = context.readerColors;
    final ink = hosted ? context.env.ink : rc.onSurface;
    final muted = hosted ? context.env.inkMuted : rc.onSurfaceVariant;
    final track = hosted ? context.env.line13 : rc.outlineVariant;
    final accent = hosted ? context.env.accentInk : rc.reading;
    final l10n = AppLocalizations.of(context);
    final rows = [
      (l10n.readerStatsCompleted, overview.completedCount, overview.totalItems),
      (
        l10n.readerStatsInProgress,
        overview.inProgressCount,
        overview.totalItems,
      ),
      (l10n.readerStatsInLibrary, overview.totalItems, null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: l10n.readerStatsInLibrary),
        const SizedBox(height: 14),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: TextStyle(
                      color: muted,
                      fontSize: AppTypography.bodyMedium,
                      height: 1.2,
                    ),
                  ),
                ),
                Text(
                  '${row.$2}',
                  style: TextStyle(
                    color: ink,
                    fontSize: AppTypography.bodyMedium,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (row.$3 != null && row.$3! > 0) ...[
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 96,
                    child: Container(
                      height: 1,
                      color: track,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (row.$2 / row.$3!).clamp(0.0, 1.0),
                        child: Container(height: 1, color: accent),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// 在读列表：标题作者 + 进度细线 + 百分比。
class _InProgressList extends StatelessWidget {
  const _InProgressList({required this.items});

  final List<ReaderItem> items;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final rc = context.readerColors;
    final ink = hosted ? context.env.ink : rc.onSurface;
    final muted = hosted ? context.env.inkMuted : rc.onSurfaceVariant;
    final track = hosted ? context.env.line13 : rc.outlineVariant;
    final accent = hosted ? context.env.accentInk : rc.reading;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionLabel(label: l10n.readerStatsInProgress),
        const SizedBox(height: 14),
        if (items.isEmpty)
          Text(
            l10n.readerEmptyHint,
            style: TextStyle(color: muted, fontSize: AppTypography.bodySmall),
          )
        else
          for (final item in items) ...[
            () {
              final percent = normalizeReaderProgressPercent(
                item.progressPercent,
              );
              return InkWell(
                // 与阅读管理页一致：点正在读的书直接继续阅读。
                onTap: () => context.push('/reader/items/${item.id}'),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 60),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: track)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (ResponsiveBreakpoints.isTabletViewport(
                        MediaQuery.sizeOf(context),
                      ))
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: AppTypography.bodyMedium,
                                  height: 1.3,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              item.authorName?.isNotEmpty == true
                                  ? '${item.authorName!} · ${percent.round()}%'
                                  : '${percent.round()}%',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: muted,
                                fontSize: AppTypography.labelSmall,
                                height: 1.2,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ink,
                            fontSize: AppTypography.bodyMedium,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.authorName?.isNotEmpty == true
                              ? '${item.authorName!} · ${percent.round()}%'
                              : '${percent.round()}%',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: muted,
                            fontSize: AppTypography.labelSmall,
                            height: 1.2,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: SizedBox(
                          height: 3,
                          child: ColoredBox(
                            color: track,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: (percent / 100.0).clamp(0.0, 1.0),
                                child: ColoredBox(color: accent),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }(),
          ],
      ],
    );
  }
}
