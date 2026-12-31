import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/reader/application/reader_analytics_providers.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_goals_and_heatmap.dart';

/// 平板端全新编辑化 Bento 阅读统计页：
/// - 统一平板悬浮顶栏（`TabletFloatingTopbarViewport` + `TabletTopbar`）与 Glass/Solid 材质适配；
/// - 上半区 7:5 严丝合缝双栏舞台：左卡为无套娃发丝线指标栏 + 宽渐变胶囊 14 天韵律柱图；
///   右列为「连续阅读 + 7 日打卡节律」与「圆环 Donut 书库构成」双卡紧密对齐；
/// - 下半区为带真实纸质书封、无机械重复绿药丸的 2–3 列「正在阅读」精装书卡网格。
class ReaderStatsTabletView extends ConsumerStatefulWidget {
  const ReaderStatsTabletView({super.key});

  @override
  ConsumerState<ReaderStatsTabletView> createState() =>
      _ReaderStatsTabletViewState();
}

class _ReaderStatsTabletViewState extends ConsumerState<ReaderStatsTabletView> {
  ReaderStatsOverview? _lastOverview;
  int? _selectedDayIndex;

  Future<void> _refresh() async {
    ref.invalidate(readerStatsOverviewProvider);
    ref.invalidate(readerStatsProvider);
    ref.invalidate(readerReadingGoalsProvider);
    ref.invalidate(readerHeatmapProvider);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final tb = TabletV2Tokens.of(context, accent: accent);
    final size = MediaQuery.sizeOf(context);
    final gutter = TabletV2Tokens.gutterFor(size.width);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    final overviewAsync = ref.watch(readerStatsOverviewProvider);
    ref.listen(readerStatsOverviewProvider, (_, next) {
      final value = next.asData?.value;
      if (value != null) {
        _lastOverview = value;
      }
    });
    final overview = overviewAsync.asData?.value ?? _lastOverview;
    final stats = ref.watch(readerStatsProvider).asData?.value;

    final activeDays14 =
        overview == null
            ? 0
            : overview.dailyMinutes.where((d) => d.minutes > 0).length;
    final subtitle =
        overview == null
            ? l10n.readerStatsActivity
            : (isZh
                ? '${l10n.readerStatsLast14} · 活跃 $activeDays14 天'
                : '${l10n.readerStatsLast14} · $activeDays14 active days');
    final topbarHeight = TabletTopbar.estimatedHeight(
      context,
      hasSubtitle: subtitle.isNotEmpty,
    );

    Widget body;
    if (overview != null) {
      body = _buildDashboard(
        context,
        tb: tb,
        l10n: l10n,
        isZh: isZh,
        overview: overview,
        stats: stats,
        gutter: gutter,
        topbarHeight: topbarHeight,
        safeBottom: safeBottom,
      );
    } else if (overviewAsync.hasError) {
      body = Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(gutter, topbarHeight, gutter, 32),
          child: AppErrorView(
            message: userFacingErrorText(overviewAsync.error!, l10n: l10n),
            onRetry: _refresh,
          ),
        ),
      );
    } else {
      body = Center(
        child: Padding(
          padding: EdgeInsets.only(top: topbarHeight),
          child: const AppLoading(),
        ),
      );
    }

    final parentScope =
        context.dependOnInheritedWidgetOfExactType<MobileShellScope>();
    return MobileShellScope(
      hosted: true,
      tabletEmbedded: true,
      overlayInsets: parentScope?.overlayInsets ?? EdgeInsets.zero,
      tabletNowCapsuleBuilder: parentScope?.tabletNowCapsuleBuilder,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: MobilePageSurface(
          exposeBackdrop: true,
          child: TabletFloatingTopbarViewport(
            horizontalPadding: gutter,
            hasSubtitle: subtitle.isNotEmpty,
            topbar: TabletTopbar(
              title: l10n.readerStatsTitle,
              subtitle: subtitle,
              onBack: () => exitDetailRoute(context, fallbackRoute: '/reader'),
            ),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _buildDashboard(
    BuildContext context, {
    required TabletV2Tokens tb,
    required AppLocalizations l10n,
    required bool isZh,
    required ReaderStatsOverview overview,
    required ReaderReadingStats? stats,
    required double gutter,
    required double topbarHeight,
    required double safeBottom,
  }) {
    final days = overview.dailyMinutes;
    final todayMinutes =
        days.isNotEmpty ? days.last.minutes : (stats?.totalMinutesToday ?? 0);
    final recent7Sum =
        days.isEmpty
            ? 0
            : days
                .skip(math.max(0, days.length - 7))
                .fold<int>(0, (s, d) => s + d.minutes);
    // 与 14 天每日柱图保持同源口径，避免出现“本周 1小时50分 / 唯一峰值 1小时49分”的 1 分钟违和差。
    final weekMinutes =
        recent7Sum > 0 ? recent7Sum : (stats?.totalMinutesThisWeek ?? 0);
    final currentStreak = stats?.currentStreak ?? _localStreak(days);
    final longestStreak = math.max(
      currentStreak,
      stats?.longestStreak ?? currentStreak,
    );

    return RefreshIndicator(
      color: tb.progAccent,
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              topbarHeight + 14.0,
              gutter,
              math.max(44.0, safeBottom + 28.0),
            ),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1240),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wideBento = constraints.maxWidth >= 860;
                      final rhythmCard = _RhythmHeroCard(
                        tb: tb,
                        l10n: l10n,
                        isZh: isZh,
                        days: days,
                        todayMinutes: todayMinutes,
                        weekMinutes: weekMinutes,
                        selectedIndex: _selectedDayIndex,
                        onSelectDay: (idx) {
                          OmniHaptic.select();
                          setState(() {
                            _selectedDayIndex =
                                _selectedDayIndex == idx ? null : idx;
                          });
                        },
                      );
                      final streakCard = _StreakWeekCard(
                        tb: tb,
                        l10n: l10n,
                        isZh: isZh,
                        days: days,
                        currentStreak: currentStreak,
                        longestStreak: longestStreak,
                      );
                      final compositionCard = _LibraryCompositionCard(
                        tb: tb,
                        l10n: l10n,
                        isZh: isZh,
                        overview: overview,
                      );

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (wideBento)
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(flex: 7, child: rhythmCard),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    flex: 5,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        streakCard,
                                        const SizedBox(height: 16),
                                        Expanded(child: compositionCard),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else ...[
                            rhythmCard,
                            const SizedBox(height: 16),
                            streakCard,
                            const SizedBox(height: 16),
                            compositionCard,
                          ],
                          const SizedBox(height: 20),
                          ReaderReadingGoalsCard(tabletTokens: tb),
                          const SizedBox(height: 20),
                          ReaderYearlyHeatmapCard(tabletTokens: tb),
                          const SizedBox(height: 28),
                          _InProgressBooksGrid(
                            tb: tb,
                            l10n: l10n,
                            isZh: isZh,
                            items: overview.inProgressItems,
                            availableWidth: constraints.maxWidth,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int _localStreak(List<ReaderDailyMinutes> days) {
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

/// 精工艺玻璃/实体 Bento 卡片：在暗色玻璃态叠加极轻的顶缘漫反射光泽，避免死板塑料黑框感。
class _StatsBentoCard extends StatelessWidget {
  const _StatsBentoCard({
    required this.tb,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  final TabletV2Tokens tb;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(22));
    final disableBlur = tb.isSolid || LowPerfScope.disablesBlur(context);
    final baseDecoration = tb.panelDecoration(
      borderRadius: radius,
      dense: true,
    );
    final Widget surfaceBody = Container(
      decoration: baseDecoration,
      foregroundDecoration:
          !tb.isSolid && !tb.isLight
              ? BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    TabletV2Tokens.photoWindowInk.withValues(alpha: 0.05),
                    Colors.transparent,
                    Colors.transparent,
                  ],
                  stops: const <double>[0.0, 0.42, 1.0],
                ),
              )
              : null,
      padding: padding,
      child: TabletSurfaceContext(onCardSurface: true, child: child),
    );
    if (disableBlur) return surfaceBody;
    return ClipRRect(
      borderRadius: radius,
      child: MobileEnvBlur(
        sigma: tb.blurSigma,
        saturation: tb.blurSaturation,
        child: surfaceBody,
      ),
    );
  }
}

/// 左主卡（7/12）：无套娃发丝线指标头 + 饱满宽渐变胶囊 14 天韵律柱图。
class _RhythmHeroCard extends StatelessWidget {
  const _RhythmHeroCard({
    required this.tb,
    required this.l10n,
    required this.isZh,
    required this.days,
    required this.todayMinutes,
    required this.weekMinutes,
    required this.selectedIndex,
    required this.onSelectDay,
  });

  final TabletV2Tokens tb;
  final AppLocalizations l10n;
  final bool isZh;
  final List<ReaderDailyMinutes> days;
  final int todayMinutes;
  final int weekMinutes;
  final int? selectedIndex;
  final ValueChanged<int> onSelectDay;

  String _formatDuration(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      if (isZh) return m > 0 ? '$h小时$m分' : '$h小时';
      return m > 0 ? '${h}h ${m}m' : '${h}h';
    }
    return isZh ? '$minutes 分钟' : '$minutes min';
  }

  String _formatShortDate(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$m/$d';
  }

  @override
  Widget build(BuildContext context) {
    final total14 = days.fold<int>(0, (s, d) => s + d.minutes);
    final avg14 = days.isEmpty ? 0 : (total14 / days.length).round();
    final peakMinutes = days.fold<int>(
      0,
      (peak, d) => d.minutes > peak ? d.minutes : peak,
    );
    final chartMax = math.max(15, peakMinutes);
    final safeSel =
        selectedIndex != null &&
                selectedIndex! >= 0 &&
                selectedIndex! < days.length
            ? selectedIndex
            : null;
    final selectedDay = safeSel != null ? days[safeSel] : null;
    final barAccent = tb.isLight ? tb.progAccent : tb.btnAccent;

    return _StatsBentoCard(
      tb: tb,
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedDay != null
                          ? (isZh
                              ? '${selectedDay.date.month}月${selectedDay.date.day}日 · 阅读时长'
                              : '${_formatShortDate(selectedDay.date)} · Reading')
                          : (isZh ? '本周累计阅读' : l10n.readerStatsWeek),
                      style: TextStyle(
                        color: tb.panelMuted,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: MotionToken.reduced(context, MotionToken.fast),
                      transitionBuilder: semanticsSafeFadeTransition,
                      layoutBuilder:
                          (current, previous) => excludeExitingSemanticsStack(
                            current,
                            previous,
                            alignment: Alignment.centerLeft,
                          ),
                      child: Text(
                        _formatDuration(
                          selectedDay != null
                              ? selectedDay.minutes
                              : weekMinutes,
                        ),
                        key: ValueKey<String>(
                          selectedDay != null
                              ? 'sel-$safeSel'
                              : 'week-$weekMinutes',
                        ),
                        style: TextStyle(
                          color: tb.panelInk,
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          fontSize: AppTypography.displayMedium,
                          height: 1.0,
                          letterSpacing: -0.8,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // 极简发丝线三列数字摘要，告别套娃小黑盒。
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _EditorialMetricColumn(
                    tb: tb,
                    label: l10n.readerStatsToday,
                    value: _formatDuration(todayMinutes),
                    accentValue: todayMinutes > 0,
                  ),
                  _VerticalHairline(tb: tb),
                  _EditorialMetricColumn(
                    tb: tb,
                    label: isZh ? '14天日均' : '14d Avg',
                    value: _formatDuration(avg14),
                  ),
                  _VerticalHairline(tb: tb),
                  _EditorialMetricColumn(
                    tb: tb,
                    label: isZh ? '单日峰值' : 'Peak',
                    value: _formatDuration(peakMinutes),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),
          Container(height: 1, color: tb.line),
          const SizedBox(height: 20),
          SizedBox(
            height: 204,
            child: _Interactive14DayChart(
              tb: tb,
              days: days,
              chartMax: chartMax,
              barAccent: barAccent,
              selectedIndex: safeSel,
              onSelectDay: onSelectDay,
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalHairline extends StatelessWidget {
  const _VerticalHairline({required this.tb});

  final TabletV2Tokens tb;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: tb.line,
    );
  }
}

class _EditorialMetricColumn extends StatelessWidget {
  const _EditorialMetricColumn({
    required this.tb,
    required this.label,
    required this.value,
    this.accentValue = false,
  });

  final TabletV2Tokens tb;
  final String label;
  final String value;
  final bool accentValue;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: tb.panelMuted,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: accentValue ? tb.accText : tb.panelInk,
            fontSize: AppTypography.bodyMedium,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// 14 天宽渐变胶囊柱状图：顶部浮现真实分钟标签、纵深渐变填充、对齐基座与触控点选高亮。
class _Interactive14DayChart extends StatelessWidget {
  const _Interactive14DayChart({
    required this.tb,
    required this.days,
    required this.chartMax,
    required this.barAccent,
    required this.selectedIndex,
    required this.onSelectDay,
  });

  final TabletV2Tokens tb;
  final List<ReaderDailyMinutes> days;
  final int chartMax;
  final Color barAccent;
  final int? selectedIndex;
  final ValueChanged<int> onSelectDay;

  String _axisDate(DateTime date) =>
      '${date.month}/${date.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    final halfMax = (chartMax / 2).round();
    final duration = MotionToken.reduced(context, MotionToken.fast);

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _ChartGridLine(tb: tb, label: '${chartMax}m'),
                        _ChartGridLine(tb: tb, label: '${halfMax}m'),
                        Container(height: 1, color: tb.line),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 36, top: 2, bottom: 1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < days.length; i++)
                      Expanded(
                        child: _ChartBarColumn(
                          tb: tb,
                          day: days[i],
                          fraction:
                              days[i].minutes <= 0
                                  ? 0.0
                                  : (days[i].minutes / chartMax).clamp(
                                    0.08,
                                    1.0,
                                  ),
                          isToday: i == days.length - 1,
                          isSelected: selectedIndex == i,
                          dimmed: selectedIndex != null && selectedIndex != i,
                          barAccent: barAccent,
                          duration: duration,
                          onTap: () => onSelectDay(i),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(right: 36),
          child: Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Center(
                    child:
                        _showTick(i, days.length, selectedIndex)
                            ? Text(
                              _axisDate(days[i].date),
                              maxLines: 1,
                              style: TextStyle(
                                color:
                                    selectedIndex == i || i == days.length - 1
                                        ? tb.panelInk
                                        : tb.panelMuted,
                                fontSize: AppTypography.labelNano,
                                fontWeight:
                                    selectedIndex == i || i == days.length - 1
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            )
                            : const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  bool _showTick(int index, int count, int? selected) {
    if (selected == index) return true;
    if (selected != null && (index - selected).abs() == 1) return false;
    if (index == 0 || index == count - 1) return true;
    return index % 3 == 0 && (count - 1 - index) >= 2;
  }
}

class _ChartGridLine extends StatelessWidget {
  const _ChartGridLine({required this.tb, required this.label});

  final TabletV2Tokens tb;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: tb.line)),
        const SizedBox(width: 8),
        SizedBox(
          width: 28,
          child: Text(
            label,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: tb.panelMuted,
              fontSize: AppTypography.labelNano,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChartBarColumn extends StatelessWidget {
  const _ChartBarColumn({
    required this.tb,
    required this.day,
    required this.fraction,
    required this.isToday,
    required this.isSelected,
    required this.dimmed,
    required this.barAccent,
    required this.duration,
    required this.onTap,
  });

  final TabletV2Tokens tb;
  final ReaderDailyMinutes day;
  final double fraction;
  final bool isToday;
  final bool isSelected;
  final bool dimmed;
  final Color barAccent;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasReading = day.minutes > 0;
    final topColor =
        isSelected || isToday
            ? barAccent
            : barAccent.withValues(alpha: dimmed ? 0.34 : 0.88);
    final bottomColor =
        isSelected || isToday
            ? barAccent.withValues(alpha: 0.42)
            : barAccent.withValues(alpha: dimmed ? 0.14 : 0.28);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final plotH = math.max(24.0, constraints.maxHeight - 18.0);
          final targetH = hasReading ? math.max(14.0, plotH * fraction) : 4.0;
          final barW = (constraints.maxWidth * 0.56).clamp(16.0, 26.0);
          return Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SizedBox(
                height: 16,
                child:
                    hasReading
                        ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${day.minutes}m',
                            style: TextStyle(
                              color:
                                  isSelected || isToday
                                      ? tb.panelInk
                                      : tb.panelInk2,
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        )
                        : const SizedBox.shrink(),
              ),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: duration,
                curve: MotionToken.curve,
                width: isSelected && hasReading ? barW + 2 : barW,
                height: targetH,
                decoration: BoxDecoration(
                  color: hasReading ? null : tb.line2,
                  gradient:
                      hasReading
                          ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[topColor, bottomColor],
                          )
                          : null,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(hasReading ? 8 : 999),
                    bottom: Radius.circular(hasReading ? 3 : 999),
                  ),
                  boxShadow:
                      hasReading && (isSelected || isToday)
                          ? <BoxShadow>[
                            BoxShadow(
                              color: barAccent.withValues(alpha: 0.30),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ]
                          : const <BoxShadow>[],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 右上辅卡：连续阅读天数 + 最长纪录 + 最近 7 天打卡节律圆点。
class _StreakWeekCard extends StatelessWidget {
  const _StreakWeekCard({
    required this.tb,
    required this.l10n,
    required this.isZh,
    required this.days,
    required this.currentStreak,
    required this.longestStreak,
  });

  final TabletV2Tokens tb;
  final AppLocalizations l10n;
  final bool isZh;
  final List<ReaderDailyMinutes> days;
  final int currentStreak;
  final int longestStreak;

  String _weekdayShort(int weekday) {
    if (isZh) {
      return const ['一', '二', '三', '四', '五', '六', '日'][weekday - 1];
    }
    return const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final accent = tb.isLight ? tb.progAccent : tb.btnAccent;
    final last7 =
        days.length <= 7 ? days : days.sublist(days.length - 7, days.length);

    return _StatsBentoCard(
      tb: tb,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.readerStatsStreak,
                      style: TextStyle(
                        color: tb.panelMuted,
                        fontSize: AppTypography.labelSmall,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$currentStreak',
                          style: TextStyle(
                            color: tb.panelInk,
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.displaySmall,
                            height: 1.0,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.readerStatsDayUnit,
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                isZh
                    ? '最长 $longestStreak ${l10n.readerStatsDayUnit}'
                    : 'Best $longestStreak d',
                style: TextStyle(
                  color: tb.panelMuted,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (last7.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < last7.length; i++)
                  () {
                    final d = last7[i];
                    final active = d.minutes > 0;
                    final isToday = i == last7.length - 1;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active ? accent : tb.line,
                            border:
                                isToday && !active
                                    ? Border.all(
                                      color: accent.withValues(alpha: 0.72),
                                      width: 1.5,
                                    )
                                    : null,
                          ),
                          alignment: Alignment.center,
                          child:
                              active
                                  ? Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color:
                                        tb.isLight
                                            ? TabletV2Tokens.photoWindowInk
                                            : tb.btnAccentInk,
                                  )
                                  : Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: tb.line2,
                                    ),
                                  ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _weekdayShort(d.date.weekday),
                          style: TextStyle(
                            color: isToday ? tb.panelInk : tb.panelMuted,
                            fontSize: AppTypography.labelNano,
                            fontWeight:
                                isToday ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    );
                  }(),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 右下辅卡：圆环 Donut 仪表图 + 三项结构化书库构成行，自动填充右列与左主卡严丝合缝底部对齐。
class _LibraryCompositionCard extends StatelessWidget {
  const _LibraryCompositionCard({
    required this.tb,
    required this.l10n,
    required this.isZh,
    required this.overview,
  });

  final TabletV2Tokens tb;
  final AppLocalizations l10n;
  final bool isZh;
  final ReaderStatsOverview overview;

  @override
  Widget build(BuildContext context) {
    final total = math.max(
      overview.totalItems,
      overview.completedCount + overview.inProgressCount,
    );
    final unread = math.max(
      0,
      total - overview.completedCount - overview.inProgressCount,
    );
    final accent = tb.isLight ? tb.progAccent : tb.btnAccent;
    final inProgressColor = accent.withValues(alpha: tb.isLight ? 0.48 : 0.56);
    final unreadColor = tb.line2;

    return _StatsBentoCard(
      tb: tb,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Text(
                l10n.readerStatsInLibrary,
                style: TextStyle(
                  color: tb.panelMuted,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                isZh ? '共 $total 本' : '$total books',
                style: TextStyle(
                  color: tb.panelInk2,
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(82, 82),
                      painter: _CompositionRingPainter(
                        completed: overview.completedCount,
                        inProgress: overview.inProgressCount,
                        unread: unread,
                        completedColor: accent,
                        inProgressColor: inProgressColor,
                        unreadColor: unreadColor,
                        emptyColor: tb.line,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$total',
                          style: TextStyle(
                            color: tb.panelInk,
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.headlineSmall,
                            height: 1.0,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          isZh ? '藏书' : 'Books',
                          style: TextStyle(
                            color: tb.panelMuted,
                            fontSize: AppTypography.labelNano,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CompositionStatRow(
                      tb: tb,
                      dotColor: accent,
                      label: l10n.readerStatsCompleted,
                      count: overview.completedCount,
                      total: total,
                    ),
                    const SizedBox(height: 10),
                    _CompositionStatRow(
                      tb: tb,
                      dotColor: inProgressColor,
                      label: l10n.readerStatsInProgress,
                      count: overview.inProgressCount,
                      total: total,
                    ),
                    const SizedBox(height: 10),
                    _CompositionStatRow(
                      tb: tb,
                      dotColor: unreadColor,
                      label: isZh ? '未开始' : 'Unread',
                      count: unread,
                      total: total,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompositionRingPainter extends CustomPainter {
  const _CompositionRingPainter({
    required this.completed,
    required this.inProgress,
    required this.unread,
    required this.completedColor,
    required this.inProgressColor,
    required this.unreadColor,
    required this.emptyColor,
  });

  final int completed;
  final int inProgress;
  final int unread;
  final Color completedColor;
  final Color inProgressColor;
  final Color unreadColor;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 8.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(strokeWidth / 2);
    final total = completed + inProgress + unread;
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;

    if (total <= 0) {
      paint.color = emptyColor;
      canvas.drawArc(arcRect, 0, math.pi * 2, false, paint);
      return;
    }

    final segments = <(int count, Color color)>[
      if (completed > 0) (completed, completedColor),
      if (inProgress > 0) (inProgress, inProgressColor),
      if (unread > 0) (unread, unreadColor),
    ];
    final gapRad = segments.length > 1 ? 0.16 : 0.0;
    var startAngle = -math.pi / 2;
    for (final seg in segments) {
      final sweep = (seg.$1 / total) * (math.pi * 2) - gapRad;
      if (sweep > 0.02) {
        paint.color = seg.$2;
        canvas.drawArc(arcRect, startAngle, sweep, false, paint);
      }
      startAngle += (seg.$1 / total) * (math.pi * 2);
    }
  }

  @override
  bool shouldRepaint(covariant _CompositionRingPainter oldDelegate) {
    return completed != oldDelegate.completed ||
        inProgress != oldDelegate.inProgress ||
        unread != oldDelegate.unread ||
        completedColor != oldDelegate.completedColor ||
        inProgressColor != oldDelegate.inProgressColor ||
        unreadColor != oldDelegate.unreadColor;
  }
}

class _CompositionStatRow extends StatelessWidget {
  const _CompositionStatRow({
    required this.tb,
    required this.dotColor,
    required this.label,
    required this.count,
    required this.total,
  });

  final TabletV2Tokens tb;
  final Color dotColor;
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? ((count / total) * 100).round() : 0;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: tb.panelInk2,
              fontSize: AppTypography.bodySmall,
            ),
          ),
        ),
        Text(
          '$count',
          style: TextStyle(
            color: tb.panelInk,
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(
            '$pct%',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: tb.panelMuted,
              fontSize: AppTypography.labelMicro,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// 下半区：带真实纸质书封的 2–3 列「正在阅读」精装书卡网格。
class _InProgressBooksGrid extends StatelessWidget {
  const _InProgressBooksGrid({
    required this.tb,
    required this.l10n,
    required this.isZh,
    required this.items,
    required this.availableWidth,
  });

  final TabletV2Tokens tb;
  final AppLocalizations l10n;
  final bool isZh;
  final List<ReaderItem> items;
  final double availableWidth;

  @override
  Widget build(BuildContext context) {
    final cols = availableWidth >= 1020 ? 3 : (availableWidth >= 640 ? 2 : 1);
    const gap = 16.0;
    final tileWidth = (availableWidth - gap * (cols - 1)) / cols;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              l10n.readerStatsInProgress,
              style: TextStyle(
                color: tb.canvasInk,
                fontFamily: AppTypography.serifFamily,
                fontFamilyFallback: AppTypography.serifFamilyFallback,
                fontSize: AppTypography.headlineSmall,
                height: 1.1,
                shadows: tb.canvasShadows,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              isZh ? '${items.length} 本' : '${items.length}',
              style: TextStyle(
                color: tb.canvasMuted,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w600,
                shadows: tb.canvasShadows,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (items.isEmpty)
          _StatsBentoCard(
            tb: tb,
            child: Row(
              children: [
                OmniIcon(icon: OmniIcons.book, size: 22, color: tb.panelMuted),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.readerEmptyHint,
                    style: TextStyle(
                      color: tb.panelMuted,
                      fontSize: AppTypography.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final item in items)
                SizedBox(
                  width: tileWidth,
                  child: _InProgressBookCard(tb: tb, isZh: isZh, item: item),
                ),
            ],
          ),
      ],
    );
  }
}

class _InProgressBookCard extends StatelessWidget {
  const _InProgressBookCard({
    required this.tb,
    required this.isZh,
    required this.item,
  });

  final TabletV2Tokens tb;
  final bool isZh;
  final ReaderItem item;

  @override
  Widget build(BuildContext context) {
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final accent = tb.isLight ? tb.progAccent : tb.btnAccent;
    final progressText =
        percent <= 0
            ? (isZh ? '刚打开' : 'Just opened')
            : (isZh ? '已读 ${percent.round()}%' : '${percent.round()}% read');
    return MobilePressable(
      semanticLabel: item.title,
      onTap: () {
        OmniHaptic.tap();
        context.push('/reader/items/${item.id}');
      },
      child: _StatsBentoCard(
        tb: tb,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 78,
              height: 112,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: TabletV2Tokens.coverDropShadow,
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: ReaderBookCover(item: item, size: ReaderCoverSize.small),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tb.panelInk,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.titleMedium,
                        height: 1.22,
                      ),
                    ),
                    if (item.authorName?.isNotEmpty == true) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.authorName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tb.panelMuted,
                          fontSize: AppTypography.labelSmall,
                        ),
                      ),
                    ],
                    const Spacer(),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 5,
                        child: ColoredBox(
                          color: tb.line2,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor:
                                  percent <= 0
                                      ? 0.0
                                      : (percent / 100.0).clamp(0.04, 1.0),
                              child: ColoredBox(color: accent),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Text(
                          progressText,
                          style: TextStyle(
                            color: percent > 0 ? tb.accText : tb.panelMuted,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isZh ? '继续阅读' : 'Resume',
                              style: TextStyle(
                                color: tb.panelInk2,
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 2),
                            OmniIcon(
                              icon: OmniIcons.chevron,
                              size: 13,
                              color: tb.panelMuted,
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
      ),
    );
  }
}
