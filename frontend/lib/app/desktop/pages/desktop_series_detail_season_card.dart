part of 'desktop_series_detail_page.dart';

/// 单季折叠手风琴卡片（支持封面、标题、已看计数与进度条，默认自动展开当前进度季）。
class _SeasonAccordionCard extends ConsumerWidget {
  const _SeasonAccordionCard({
    required this.seriesId,
    required this.season,
    required this.expanded,
    required this.isDefaultFocus,
    required this.focusEpisodeId,
    required this.playIntent,
    required this.historyByItem,
    required this.allEpisodes,
    required this.anchorRowKey,
    required this.busyEpisodeId,
    required this.onToggle,
    required this.onScheduleScroll,
    required this.onPlay,
    required this.onProbe,
    required this.onExportNfo,
  });

  final String seriesId;
  final MovieSeason season;
  final bool expanded;
  final bool isDefaultFocus;
  final String? focusEpisodeId;
  final SeriesPlayIntent? playIntent;
  final Map<String, MovieWatchHistory> historyByItem;
  final List<MovieVideoItem> allEpisodes;
  final GlobalKey anchorRowKey;
  final String? busyEpisodeId;
  final VoidCallback onToggle;
  final ValueChanged<String> onScheduleScroll;
  final ValueChanged<MovieVideoItem> onPlay;
  final ValueChanged<MovieVideoItem> onProbe;
  final ValueChanged<MovieVideoItem> onExportNfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final AsyncValue<MovieSeasonDetail>? seasonAsync =
        expanded
            ? ref.watch(
              movieSeasonDetailProvider(
                SeasonKey(
                  seriesId: seriesId,
                  seasonNumber: season.seasonNumber,
                ),
              ),
            )
            : null;

    final loadedEpisodes = seasonAsync?.asData?.value.episodes;
    final cachedSeasonEpisodes =
        allEpisodes
            .where((ep) => ep.seasonNumber == season.seasonNumber)
            .toList();
    final statsEpisodes =
        loadedEpisodes ??
        (cachedSeasonEpisodes.isNotEmpty
            ? cachedSeasonEpisodes
            : const <MovieVideoItem>[]);
    final totalCount =
        statsEpisodes.isNotEmpty
            ? statsEpisodes.length
            : (season.episodeCount ?? 0);
    final watchedCount =
        statsEpisodes
            .where((ep) => historyByItem[ep.id]?.completed == true)
            .length;
    final ratio =
        totalCount > 0 ? (watchedCount / totalCount).clamp(0.0, 1.0) : 0.0;
    final headerBg = Color.alphaBlend(
      expanded ? skin.raise2 : Colors.transparent,
      skin.panel,
    );

    return DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        decoration: BoxDecoration(
          color: skin.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                expanded && isDefaultFocus
                    ? skin.accent.withValues(alpha: 0.32)
                    : expanded
                    ? skin.line2
                    : skin.line,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopHover(
              builder: (context, hovered) {
                final effectiveHeaderBg = Color.alphaBlend(
                  hovered ? skin.raise2 : Colors.transparent,
                  headerBg,
                );
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggle,
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    color: effectiveHeaderBg,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          height: 62,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: DesktopCover(
                              url: season.posterUrl,
                              fallbackIcon: DesktopIcons.film,
                              cacheKey:
                                  'desktop-season-$seriesId-${season.seasonNumber}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      seriesSeasonDisplayLabel(l10n, season),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: DesktopType.medium(skin.text),
                                    ),
                                  ),
                                  if (totalCount > 0) ...[
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: skin.raise2,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        l10n.desktopSeriesEpisodesCount(
                                          totalCount,
                                        ),
                                        style: DesktopType.caption(skin.text2),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  if (season.airDate != null) ...[
                                    Text(
                                      '${season.airDate!.year}',
                                      style: DesktopType.numeric(skin.text3),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  if (totalCount > 0) ...[
                                    Text(
                                      l10n.desktopSeriesSeasonWatched(
                                        watchedCount,
                                        totalCount,
                                      ),
                                      style: DesktopType.numeric(skin.text3),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 108,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(2),
                                        child: Container(
                                          height: 3,
                                          color: skin.raise3,
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor: ratio,
                                            child: Container(
                                              color: skin.accent,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0.0,
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.fast,
                          ),
                          curve: DesktopMotion.ease,
                          child: Icon(
                            DesktopIcons.chevDown,
                            size: 18,
                            color: skin.text2,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            AnimatedSize(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              alignment: Alignment.topCenter,
              child:
                  expanded && seasonAsync != null
                      ? Container(
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: skin.line)),
                        ),
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        child: seasonAsync.when(
                          loading:
                              () => const DesktopSkeletonRows(
                                count: 4,
                                avatar: false,
                              ),
                          error:
                              (error, _) => Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  failureToast(
                                    l10n,
                                    l10n.desktopSeriesEpisodes,
                                    error,
                                  ),
                                  style: DesktopType.caption(skin.bad),
                                ),
                              ),
                          data: (seasonData) {
                            if (seasonData.episodes.isEmpty) {
                              return DesktopEmpty(
                                icon: DesktopIcons.film,
                                message: l10n.desktopSeriesEpisodesEmpty,
                                actionLabel: null,
                              );
                            }
                            final scrollAnchorId =
                                (focusEpisodeId != null &&
                                        seasonData.episodes.any(
                                          (e) => e.id == focusEpisodeId,
                                        ))
                                    ? focusEpisodeId!
                                    : (playIntent?.kind ==
                                            SeriesPlayIntentKind.resume &&
                                        playIntent?.videoItemId != null &&
                                        seasonData.episodes.any(
                                          (e) =>
                                              e.id == playIntent!.videoItemId,
                                        ))
                                    ? playIntent!.videoItemId!
                                    : null;
                            if (scrollAnchorId != null) {
                              onScheduleScroll(
                                '$seriesId:${season.seasonNumber}:$scrollAnchorId',
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (
                                  var i = 0;
                                  i < seasonData.episodes.length;
                                  i++
                                )
                                  Padding(
                                    padding: EdgeInsets.only(
                                      bottom:
                                          i == seasonData.episodes.length - 1
                                              ? 0
                                              : 8,
                                    ),
                                    child: _EpisodeRow(
                                      key:
                                          seasonData.episodes[i].id ==
                                                  scrollAnchorId
                                              ? anchorRowKey
                                              : null,
                                      episode: seasonData.episodes[i],
                                      history:
                                          historyByItem[seasonData
                                              .episodes[i]
                                              .id],
                                      isResumeTarget:
                                          seasonData.episodes[i].id ==
                                              focusEpisodeId ||
                                          (playIntent?.kind ==
                                                  SeriesPlayIntentKind.resume &&
                                              playIntent?.videoItemId ==
                                                  seasonData.episodes[i].id),
                                      busy:
                                          busyEpisodeId ==
                                          seasonData.episodes[i].id,
                                      anyBusy: busyEpisodeId != null,
                                      onPlay:
                                          () => onPlay(seasonData.episodes[i]),
                                      onProbe:
                                          () => onProbe(seasonData.episodes[i]),
                                      onExportNfo:
                                          () => onExportNfo(
                                            seasonData.episodes[i],
                                          ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      )
                      : const SizedBox(width: double.infinity, height: 0),
            ),
          ],
        ),
      ),
    );
  }
}
