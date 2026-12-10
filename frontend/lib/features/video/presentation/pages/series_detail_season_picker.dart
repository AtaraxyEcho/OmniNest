part of 'series_detail_page.dart';

/// 原型 `SeriesDetail` 的季选择面板：`.mx-seasons` 行（季号舱 + 标题 + 已看进度条
/// + 全看完对勾 / 「接下来」标记），点按即切换并回落到该季的锚点页。
Future<int?> showSeriesSeasonPickerSheet(
  BuildContext context, {
  required String seriesTitle,
  required List<MovieSeason> seasons,
  required int activeSeasonNumber,
  required Map<int, List<MovieVideoItem>> episodesBySeason,
  required Map<String, MovieWatchHistory> historyByItem,
  required int? nextUpSeasonNumber,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<int>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      return ambience.wrap(
        MobileSheetSemantics(
          child: _SeriesSeasonPickerBody(
            seriesTitle: seriesTitle,
            seasons: seasons,
            activeSeasonNumber: activeSeasonNumber,
            episodesBySeason: episodesBySeason,
            historyByItem: historyByItem,
            nextUpSeasonNumber: nextUpSeasonNumber,
          ),
        ),
      );
    },
  );
}

class _SeriesSeasonPickerBody extends StatelessWidget {
  const _SeriesSeasonPickerBody({
    required this.seriesTitle,
    required this.seasons,
    required this.activeSeasonNumber,
    required this.episodesBySeason,
    required this.historyByItem,
    required this.nextUpSeasonNumber,
  });

  final String seriesTitle;
  final List<MovieSeason> seasons;
  final int activeSeasonNumber;
  final Map<int, List<MovieVideoItem>> episodesBySeason;
  final Map<String, MovieWatchHistory> historyByItem;
  final int? nextUpSeasonNumber;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: isTablet ? null : 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 620, maxHeight: maxHeight),
        child: ClipRRect(
          borderRadius: mobileSheetBorderRadius(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: env.sheetSolid,
              borderRadius: mobileSheetBorderRadius(context),
              border:
                  isTablet
                      ? Border.all(color: env.line13)
                      : Border(top: BorderSide(color: env.line13)),
            ),
            child: SafeArea(
              top: false,
              bottom: !isTablet,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                  MobileSheetTitleBar(
                    eyebrow: seriesTitle,
                    title: l10n.seriesSeasonPickerTitle,
                    padding: const EdgeInsets.fromLTRB(20, 4, 14, 12),
                  ),
                  Divider(height: 1, color: env.line09),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 4, 22, 18),
                      children: [
                        for (final season in seasons)
                          _SeriesSeasonPickerRow(
                            season: season,
                            active: season.seasonNumber == activeSeasonNumber,
                            episodes:
                                episodesBySeason[season.seasonNumber] ??
                                const <MovieVideoItem>[],
                            historyByItem: historyByItem,
                            isNextUp: season.seasonNumber == nextUpSeasonNumber,
                            onTap:
                                () => Navigator.of(
                                  context,
                                ).pop(season.seasonNumber),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeriesSeasonPickerRow extends StatelessWidget {
  const _SeriesSeasonPickerRow({
    required this.season,
    required this.active,
    required this.episodes,
    required this.historyByItem,
    required this.isNextUp,
    required this.onTap,
  });

  final MovieSeason season;
  final bool active;
  final List<MovieVideoItem> episodes;
  final Map<String, MovieWatchHistory> historyByItem;
  final bool isNextUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final total =
        episodes.isNotEmpty ? episodes.length : (season.episodeCount ?? 0);
    final done =
        episodes.where((ep) => historyByItem[ep.id]?.completed == true).length;
    final allDone = total > 0 && done >= total;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          // 原型 `.mx-seasons button { padding: 12px 4px; gap: 14px }`。
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: env.line07)),
          ),
          child: Row(
            children: [
              // 原型 `.mx-ss-n`：40×40 r13 衬线季号舱，选中时酸绿实底 + 深字。
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? env.accent : env.ink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  '${season.seasonNumber}',
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.titleLarge,
                    color: active ? env.onAccent : env.ink,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.desktopSeriesSeasonTitle(season.seasonNumber),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodyLarge,
                        color: env.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.seriesSeasonWatchedCount(done, total),
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: env.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    // 原型 `.mx-ss-copy .mx-bar`：静态 3px 进度条。
                    SizedBox(
                      height: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: ColoredBox(
                          color: env.line10,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor:
                                total == 0 ? 0 : (done / total).clamp(0.0, 1.0),
                            child: ColoredBox(color: env.accent),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (allDone)
                OmniIcon(icon: OmniIcons.check, size: 17, color: env.inkMuted)
              else if (isNextUp)
                Text(
                  l10n.seriesUpNextTag,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
