part of 'desktop_reader_page.dart';

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.books,
    required this.comics,
    required this.readingHours,
    required this.streakDays,
    required this.columns,
    this.dailyReading = const [],
  });

  final int books;
  final int comics;
  final String readingHours;
  final int? streakDays;
  final int columns;
  final List<ReaderDailyReading> dailyReading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cards = <(String, String, String)>[
      (l10n.readerStatsBooks, '$books', l10n.readerStatsInLibrary),
      (l10n.readerSegmentComics, '$comics', l10n.readerStatsInLibrary),
      (l10n.readerStatsHoursTitle, readingHours, l10n.readerStatsThisWeek),
      (
        l10n.readerStatsStreak,
        streakDays == null ? '—' : l10n.readerStatsDayCount(streakDays!),
        l10n.readerStatsCurrent,
      ),
    ];
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    // 样例 `.insight`：整块是一个玻璃面板（26/28 内距、26 圆角），四张
    // 卡片是面板内的 raise 小格（12/14、14 圆角、无描边），不是四张
    // 各自独立的 panel 卡；面板下半部是 14 天柱图与日期轴。
    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final panelCard = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 使用纯 Row/Expanded 栅格，避免在 IntrinsicHeight 内嵌套 LayoutBuilder 触发布局断言。
            Builder(
              builder: (context) {
                const spacing = 10.0;
                final cols = columns <= 0 ? 2 : columns;
                final rows = <Widget>[];
                for (var start = 0; start < cards.length; start += cols) {
                  final rowCards = cards.skip(start).take(cols).toList();
                  if (rows.isNotEmpty) {
                    rows.add(const SizedBox(height: spacing));
                  }
                  rows.add(
                    Row(
                      children: [
                        for (var j = 0; j < cols; j++) ...[
                          if (j > 0) const SizedBox(width: spacing),
                          Expanded(
                            child:
                                j < rowCards.length
                                    ? DesktopStagger(
                                      index: start + j,
                                      child: _InsightCard(
                                        label: rowCards[j].$1,
                                        value: rowCards[j].$2,
                                        subtitle: rowCards[j].$3,
                                      ),
                                    )
                                    : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                );
              },
            ),
            const SizedBox(height: 20),
            _ReadingBars(days: dailyReading),
          ],
        ),
      ),
    );
    if (backdropActive && !solidSurface) {
      return DesktopGlassSurface(
        borderRadius: radius,
        blur: 20,
        saturation: 1.25,
        child: panelCard,
      );
    }
    return panelCard;
  }
}

/// 样例 `.bars` / `.bar-axis`：14 根柱从底部长起，逐柱交错入场，
/// 悬停展示深色数据气泡并将非悬停柱压暗至 0.4，下方日期轴只标首尾两天。
class _ReadingBars extends StatelessWidget {
  const _ReadingBars({required this.days});

  final List<ReaderDailyReading> days;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    // 后端按契约返回最近 14 天；截取尾部仍可兼容旧服务端返回更长序列。
    // 旧服务端暂时没有数据时仍保留 14 根基线柱，避免右卡片结构塌缩。
    final visibleDays =
        days.length > 14 ? days.sublist(days.length - 14) : days;
    final chartDays = <ReaderDailyReading?>[
      ...List<ReaderDailyReading?>.filled(
        math.max(0, 14 - visibleDays.length),
        null,
      ),
      ...visibleDays,
    ];
    final peak = visibleDays.fold<int>(
      0,
      (max, day) => math.max(max, day.minutes),
    );
    final scale = peak <= 0 ? 1 : peak;
    final items = <DesktopChartBarItem>[
      for (final day in chartDays)
        DesktopChartBarItem(
          // 原型 `Math.max(4, d * 10)%` 保证无阅读日仍有可见的 4% 基线柱。
          fraction: day == null ? 0.04 : math.max(0.04, day.minutes / scale),
          color: skin.accent,
          secondaryColor: skin.accent.withValues(alpha: 0.35),
          tipTitle: day == null ? null : _shortDate(day.date),
          tipValue:
              day == null
                  ? null
                  : (day.minutes <= 0
                      ? l10n.desktopReaderNoReading
                      : '${day.minutes} min'),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.readerStatsLast14, style: DesktopType.eyebrow(skin.text3)),
        const SizedBox(height: 8),
        DesktopInteractiveBarChart(
          items: items,
          height: 90,
          barSpacing: 6,
          minFraction: 0.04,
          stagger: true,
          axisStartLabel:
              visibleDays.isNotEmpty
                  ? _shortDate(visibleDays.first.date)
                  : null,
          axisEndLabel:
              visibleDays.isNotEmpty ? _shortDate(visibleDays.last.date) : null,
          axisLabelStyle: DesktopType.micro(skin.text3),
        ),
      ],
    );
  }

  static String _shortDate(String iso) {
    final parts = iso.split('-');
    if (parts.length < 3) return iso;
    final month = int.tryParse(parts[1]) ?? 0;
    final day = int.tryParse(parts[2]) ?? 0;
    return '$month/$day';
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.label,
    required this.value,
    required this.subtitle,
  });

  final String label;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPop),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.micro(skin.text3),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.readerStatValue(skin.text),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.micro(skin.text3),
          ),
        ],
      ),
    );
  }
}
