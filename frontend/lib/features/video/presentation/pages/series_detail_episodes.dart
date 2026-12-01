part of 'series_detail_page.dart';

/// 季集手风琴列表：季级已看统计/进度条、自动展开当前进度季、锚点自动滚动、单集进度与探测/NFO。
class _SeriesEpisodesTab extends ConsumerStatefulWidget {
  const _SeriesEpisodesTab({
    required this.detail,
    required this.selectedSeasonNumber,
    required this.focusEpisodeId,
    required this.onSelectSeason,
    super.key,
  });

  final MovieSeriesDetail detail;
  final int? selectedSeasonNumber;
  final String? focusEpisodeId;
  final ValueChanged<int> onSelectSeason;

  @override
  ConsumerState<_SeriesEpisodesTab> createState() => _SeriesEpisodesTabState();
}

class _SeriesEpisodesTabState extends ConsumerState<_SeriesEpisodesTab> {
  final GlobalKey _anchorRowKey = GlobalKey(
    debugLabel: 'mobile-series-anchor-ep',
  );
  final Set<int> _expandedSeasons = <int>{};
  bool _initializedExpanded = false;
  String? _scrolledAnchorSignature;

  @override
  void didUpdateWidget(covariant _SeriesEpisodesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.detail.series.id != widget.detail.series.id) {
      _expandedSeasons.clear();
      _initializedExpanded = false;
      _scrolledAnchorSignature = null;
      return;
    }
    if (widget.selectedSeasonNumber != null &&
        widget.selectedSeasonNumber != oldWidget.selectedSeasonNumber) {
      _expandedSeasons.add(widget.selectedSeasonNumber!);
    }
  }

  int? _resolveResumeSeasonNumber({
    required SeriesPlayIntent? playIntent,
    required List<MovieWatchHistory> historyList,
    required List<MovieContinueWatching> continueWatching,
    required List<MovieVideoItem> allEpisodes,
  }) {
    if (playIntent == null) {
      return null;
    }
    if (playIntent.kind == SeriesPlayIntentKind.nextEpisode &&
        playIntent.afterVideoItemId != null &&
        allEpisodes.isNotEmpty) {
      final nextId = pickSeriesPlayEpisodeId(
        orderedEpisodes: sortEpisodesForPlay(allEpisodes),
        afterVideoItemId: playIntent.afterVideoItemId,
      );
      if (nextId != null) {
        final nextSeason =
            allEpisodes
                .where((ep) => ep.id == nextId)
                .firstOrNull
                ?.seasonNumber;
        if (nextSeason != null) {
          return nextSeason;
        }
      }
    }
    if (playIntent.seasonNumber != null) {
      return playIntent.seasonNumber;
    }
    final targetId = playIntent.videoItemId ?? playIntent.afterVideoItemId;
    if (targetId == null) {
      return null;
    }
    return continueWatching
            .where((entry) => entry.id == targetId)
            .firstOrNull
            ?.seasonNumber ??
        historyList
            .where((entry) => entry.videoItemId == targetId)
            .firstOrNull
            ?.seasonNumber ??
        allEpisodes
            .where((entry) => entry.id == targetId)
            .firstOrNull
            ?.seasonNumber;
  }

  void _scheduleAnchorScroll(String anchorSignature) {
    if (_scrolledAnchorSignature == anchorSignature) {
      return;
    }
    _scrolledAnchorSignature = anchorSignature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final anchorContext = _anchorRowKey.currentContext;
      if (anchorContext == null || Scrollable.maybeOf(anchorContext) == null) {
        return;
      }
      unawaited(
        Scrollable.ensureVisible(
          anchorContext,
          alignment: 0.25,
          duration: MotionToken.resolve(anchorContext, MotionToken.fast),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final seasons = widget.detail.seasons;
    if (seasons.isEmpty) {
      return Text(
        l10n.desktopSeriesEpisodesEmpty,
        style: TextStyle(
          fontSize: AppTypography.bodyMedium,
          color: env.inkMuted,
        ),
      );
    }

    final historyList =
        ref
            .watch(movieSeriesHistoryProvider(widget.detail.series.id))
            .asData
            ?.value ??
        const <MovieWatchHistory>[];
    final continueWatching =
        ref
            .watch(movieCenterControllerProvider)
            .asData
            ?.value
            .dashboard
            .continueWatching ??
        const <MovieContinueWatching>[];
    final allEpisodes =
        ref
            .watch(movieSeriesEpisodesProvider(widget.detail.series.id))
            .asData
            ?.value ??
        const <MovieVideoItem>[];
    final playIntent =
        ref
            .watch(seriesPlayIntentProvider(widget.detail.series.id))
            .asData
            ?.value;

    final resumeSeasonNumber = _resolveResumeSeasonNumber(
      playIntent: playIntent,
      historyList: historyList,
      continueWatching: continueWatching,
      allEpisodes: allEpisodes,
    );
    final focusSeasonNumber =
        allEpisodes
            .where((episode) => episode.id == widget.focusEpisodeId)
            .firstOrNull
            ?.seasonNumber;
    final initialSeasonNumber = resolveInitialSeriesSeasonNumber(
      seasons: seasons,
      preferredSeasonNumber: focusSeasonNumber ?? widget.selectedSeasonNumber,
      resumeSeasonNumber: resumeSeasonNumber,
    );
    if (!_initializedExpanded) {
      _initializedExpanded = true;
      _expandedSeasons.add(initialSeasonNumber);
    } else if (focusSeasonNumber != null) {
      _expandedSeasons.add(focusSeasonNumber);
    }
    final historyByItem = <String, MovieWatchHistory>{
      for (final h in historyList) h.videoItemId: h,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < seasons.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == seasons.length - 1 ? 0 : 10),
            child: _SeasonAccordionCard(
              seriesId: widget.detail.series.id,
              season: seasons[i],
              expanded: _expandedSeasons.contains(seasons[i].seasonNumber),
              isDefaultFocus: seasons[i].seasonNumber == initialSeasonNumber,
              focusEpisodeId: widget.focusEpisodeId,
              playIntent: playIntent,
              historyByItem: historyByItem,
              allEpisodes: allEpisodes,
              anchorRowKey: _anchorRowKey,
              onToggle: () {
                final seasonNumber = seasons[i].seasonNumber;
                final willExpand = !_expandedSeasons.contains(seasonNumber);
                setState(() {
                  if (willExpand) {
                    _expandedSeasons.add(seasonNumber);
                  } else {
                    _expandedSeasons.remove(seasonNumber);
                  }
                });
                if (willExpand) {
                  widget.onSelectSeason(seasonNumber);
                }
              },
              onScheduleScroll: _scheduleAnchorScroll,
            ),
          ),
      ],
    );
  }
}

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
    required this.onToggle,
    required this.onScheduleScroll,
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
  final VoidCallback onToggle;
  final ValueChanged<String> onScheduleScroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final canManageLibrary =
        ref.watch(userCapabilitiesProvider).canManageMediaLibrary &&
        ref.watch(canAccessAdminConsoleProvider);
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

    return Container(
      decoration: BoxDecoration(
        color: env.surfaceGlass,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color:
              expanded && isDefaultFocus
                  ? env.accentInk.withValues(alpha: 0.42)
                  : env.line10,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: expanded ? env.surfaceTint : Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 60,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: env.surfaceRaised,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: env.line10),
                      ),
                      child: MoviePosterImage(
                        imageUrl: season.posterUrl,
                        cacheKey: 'season-$seriesId-${season.seasonNumber}',
                        fallback: Icon(
                          Icons.tv_outlined,
                          size: 18,
                          color: env.inkMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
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
                                  style: TextStyle(
                                    fontSize: AppTypography.bodyLarge,
                                    fontWeight: FontWeight.w600,
                                    color: env.ink,
                                  ),
                                ),
                              ),
                              if (totalCount > 0) ...[
                                const SizedBox(width: 8),
                                _SeriesBadge(
                                  label: l10n.desktopSeriesEpisodesCount(
                                    totalCount,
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
                                  style: TextStyle(
                                    fontFamily: AppTypography.monoFamily,
                                    fontFamilyFallback:
                                        AppTypography.monoFamilyFallback,
                                    fontSize: AppTypography.labelSmall,
                                    color: env.inkMuted,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              if (totalCount > 0) ...[
                                Text(
                                  l10n.desktopSeriesSeasonWatched(
                                    watchedCount,
                                    totalCount,
                                  ),
                                  style: TextStyle(
                                    fontSize: AppTypography.labelSmall,
                                    color: env.inkMuted,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 3,
                                      backgroundColor: env.line10,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        env.accentInk,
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
                    const SizedBox(width: 8),
                    Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 20,
                      color: env.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded && seasonAsync != null)
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: env.line09)),
              ),
              child: seasonAsync.when(
                loading:
                    () => const Padding(
                      padding: EdgeInsets.all(20),
                      child: AppLoading(),
                    ),
                error:
                    (error, _) => Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        movieErrorMessage(error, l10n),
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: env.statusDanger,
                        ),
                      ),
                    ),
                data: (seasonData) {
                  if (seasonData.episodes.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        l10n.desktopSeriesEpisodesEmpty,
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: env.inkMuted,
                        ),
                      ),
                    );
                  }
                  final scrollAnchorId =
                      (focusEpisodeId != null &&
                              seasonData.episodes.any(
                                (e) => e.id == focusEpisodeId,
                              ))
                          ? focusEpisodeId!
                          : (playIntent?.kind == SeriesPlayIntentKind.resume &&
                              playIntent?.videoItemId != null &&
                              seasonData.episodes.any(
                                (e) => e.id == playIntent!.videoItemId,
                              ))
                          ? playIntent!.videoItemId!
                          : null;
                  if (scrollAnchorId != null) {
                    onScheduleScroll(
                      '$seriesId:${season.seasonNumber}:$scrollAnchorId',
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < seasonData.episodes.length; i++) ...[
                        if (i > 0) Divider(height: 1, color: env.line07),
                        _EpisodeRow(
                          key:
                              seasonData.episodes[i].id == scrollAnchorId
                                  ? anchorRowKey
                                  : null,
                          episode: seasonData.episodes[i],
                          history: historyByItem[seasonData.episodes[i].id],
                          isResumeTarget:
                              seasonData.episodes[i].id == focusEpisodeId ||
                              (playIntent?.kind ==
                                      SeriesPlayIntentKind.resume &&
                                  playIntent?.videoItemId ==
                                      seasonData.episodes[i].id),
                          canManageLibrary: canManageLibrary,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    super.key,
    required this.episode,
    required this.history,
    required this.isResumeTarget,
    required this.canManageLibrary,
  });

  final MovieVideoItem episode;
  final MovieWatchHistory? history;
  final bool isResumeTarget;
  final bool canManageLibrary;

  String? _unavailableLabel(AppLocalizations l10n) {
    return switch (episodeUnavailableReason(episode.availabilityStatus)) {
      EpisodeUnavailableReason.none => null,
      EpisodeUnavailableReason.fileMissing => l10n.videoEpisodeFileMissing,
      EpisodeUnavailableReason.fileChanged => l10n.videoEpisodeFileChanged,
      EpisodeUnavailableReason.sourceUnavailable =>
        l10n.videoEpisodeSourceUnavailable,
    };
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final available = episode.available;
    final watched = history?.completed == true;
    final progress =
        history != null && history!.durationSeconds > 0
            ? (history!.positionSeconds / history!.durationSeconds).clamp(
              0.0,
              1.0,
            )
            : 0.0;
    final unavailableLabel = _unavailableLabel(l10n);

    return Material(
      color:
          isResumeTarget
              ? env.accentInk.withValues(alpha: 0.10)
              : Colors.transparent,
      child: InkWell(
        onTap:
            available ? () => context.push(moviePlayRoute(episode.id)) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 54,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: available ? 1.0 : 0.65,
                        alwaysIncludeSemantics: true,
                        child: MoviePosterImage(
                          imageUrl:
                              episode.backdropImageUrl ??
                              episode.posterImageUrl,
                          cacheKey: 'movie-episode-poster:${episode.id}',
                          fallback: ColoredBox(
                            color: env.surfaceRaised,
                            child: Icon(
                              Icons.movie_outlined,
                              size: 20,
                              color: env.inkMuted,
                            ),
                          ),
                        ),
                      ),
                      if (progress > 0.02 && !watched)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor: env.line15,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              env.accentInk,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'E${(episode.episodeNumber ?? 0).toString().padLeft(2, '0')}',
                          style: TextStyle(
                            fontFamily: AppTypography.monoFamily,
                            fontFamilyFallback:
                                AppTypography.monoFamilyFallback,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w700,
                            color:
                                isResumeTarget ? env.accentInk : env.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            episode.cleanEpisodeTitle ?? episode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodyLarge,
                              fontWeight: FontWeight.w600,
                              color: available ? env.ink : env.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (unavailableLabel != null) ...[
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 8,
                        children: [
                          Text(
                            unavailableLabel,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              color: env.statusDanger,
                            ),
                          ),
                          if (canManageLibrary)
                            InkWell(
                              onTap: () => context.go('/admin/storage'),
                              child: Text(
                                l10n.videoEpisodeCheckLibrarySource,
                                style: TextStyle(
                                  fontSize: AppTypography.bodySmall,
                                  color: env.accentInk,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ] else if (episode.overview != null &&
                        episode.overview!.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        episode.overview!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: env.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isResumeTarget)
                _SeriesBadge(
                  label: l10n.desktopSeriesContinue,
                  foreground: env.accentInk,
                  background: env.accentInk.withValues(alpha: 0.14),
                )
              else if (watched)
                Icon(Icons.check_circle_rounded, size: 18, color: env.accentInk)
              else
                Icon(
                  Icons.play_arrow_rounded,
                  size: 20,
                  color: available ? env.ink : env.inkMuted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
