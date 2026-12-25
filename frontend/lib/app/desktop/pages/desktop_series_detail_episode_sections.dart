part of 'desktop_series_detail_page.dart';

class _SeriesOverviewSeasonJumpBar extends StatelessWidget {
  const _SeriesOverviewSeasonJumpBar({
    required this.seasons,
    required this.onSelectSeason,
  });

  final List<MovieSeason> seasons;
  final ValueChanged<int> onSelectSeason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.desktopSeriesSeasonCountLabel.toUpperCase(),
          style: DesktopType.eyebrow(
            tone.text3,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final season in seasons)
              DesktopChipButton(
                label: seriesSeasonDisplayLabel(l10n, season),
                count: season.episodeCount,
                selected: false,
                soft: true,
                onTap: () => onSelectSeason(season.seasonNumber),
              ),
          ],
        ),
      ],
    );
  }
}

class _EpisodesTab extends ConsumerStatefulWidget {
  const _EpisodesTab({
    required this.detail,
    required this.selectedSeasonNumber,
    required this.onSelectSeason,
    required this.onPlay,
    this.focusEpisodeId,
  });

  final MovieSeriesDetail detail;
  final int? selectedSeasonNumber;
  final String? focusEpisodeId;
  final ValueChanged<int> onSelectSeason;
  final ValueChanged<MovieVideoItem> onPlay;

  @override
  ConsumerState<_EpisodesTab> createState() => _EpisodesTabState();
}

class _EpisodesTabState extends ConsumerState<_EpisodesTab> {
  final GlobalKey _anchorRowKey = GlobalKey(debugLabel: 'series-anchor-ep');
  final Set<int> _expandedSeasons = <int>{};
  bool _initializedExpanded = false;
  String? _busyEpisodeId;
  String? _scrolledAnchorSignature;

  @override
  void didUpdateWidget(covariant _EpisodesTab oldWidget) {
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
            allEpisodes.where((e) => e.id == nextId).firstOrNull?.seasonNumber;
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
          duration: DesktopMotion.of(anchorContext, DesktopMotion.fast),
          curve: DesktopMotion.easeOut,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final seasons = widget.detail.seasons;
    if (seasons.isEmpty) {
      return DesktopEmpty(
        icon: DesktopIcons.film,
        message: l10n.desktopSeriesEpisodesEmpty,
        actionLabel: null,
      );
    }

    final historyList =
        ref
            .watch(movieSeriesHistoryProvider(widget.detail.series.id))
            .asData
            ?.value ??
        const <MovieWatchHistory>[];
    final continueWatching =
        ref.watch(movieDashboardProvider).asData?.value.continueWatching ??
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
    final initialSeasonNumber = resolveInitialSeriesSeasonNumber(
      seasons: seasons,
      preferredSeasonNumber: widget.selectedSeasonNumber,
      resumeSeasonNumber: resumeSeasonNumber,
    );
    if (!_initializedExpanded) {
      _initializedExpanded = true;
      _expandedSeasons.add(initialSeasonNumber);
    }
    final historyByItem = <String, MovieWatchHistory>{
      for (final h in historyList) h.videoItemId: h,
    };

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < seasons.length; index++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: index == seasons.length - 1 ? 0 : 12,
                ),
                child: _SeasonAccordionCard(
                  seriesId: widget.detail.series.id,
                  season: seasons[index],
                  expanded: _expandedSeasons.contains(
                    seasons[index].seasonNumber,
                  ),
                  isDefaultFocus:
                      seasons[index].seasonNumber == initialSeasonNumber,
                  focusEpisodeId: widget.focusEpisodeId,
                  playIntent: playIntent,
                  historyByItem: historyByItem,
                  allEpisodes: allEpisodes,
                  anchorRowKey: _anchorRowKey,
                  busyEpisodeId: _busyEpisodeId,
                  onToggle: () {
                    final seasonNumber = seasons[index].seasonNumber;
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
                  onPlay: widget.onPlay,
                  onProbe: (ep) => unawaited(_probeEpisode(ep)),
                  onExportNfo: (ep) => unawaited(_exportEpisodeNfo(ep)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _probeEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref.read(movieApiProvider).probeItem(episode.id);
      if (!mounted) return;
      ref.invalidate(movieSeriesEpisodesProvider(widget.detail.series.id));
      ref.invalidate(
        movieSeasonDetailProvider(
          SeasonKey(
            seriesId: widget.detail.series.id,
            seasonNumber: episode.seasonNumber ?? 1,
          ),
        ),
      );
      showDesktopToast(
        context,
        l10n.desktopMoviesProbeDone,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesReprobe, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }

  Future<void> _exportEpisodeNfo(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      final result = await ref.read(movieApiProvider).exportNfo(episode.id);
      if (!mounted) return;
      showDesktopToast(
        context,
        result.exportPath.isNotEmpty
            ? '${l10n.desktopMoviesExportNfo}: ${result.exportPath}'
            : l10n.desktopMoviesExportNfo,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesExportNfo, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    super.key,
    required this.episode,
    required this.history,
    required this.isResumeTarget,
    required this.busy,
    required this.anyBusy,
    required this.onPlay,
    required this.onProbe,
    required this.onExportNfo,
  });

  final MovieVideoItem episode;
  final MovieWatchHistory? history;
  final bool isResumeTarget;
  final bool busy;
  final bool anyBusy;
  final VoidCallback onPlay;
  final VoidCallback onProbe;
  final VoidCallback onExportNfo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final watched = history?.completed == true;
    final progress =
        history != null && history!.durationSeconds > 0
            ? (history!.positionSeconds / history!.durationSeconds).clamp(
              0.0,
              1.0,
            )
            : 0.0;
    final runtime = episode.runtimeText.trim();

    return DesktopSurfaceContext(
      onCardSurface: true,
      child: DesktopHover(
        enabled: episode.available,
        builder:
            (context, hovered) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: episode.available ? onPlay : null,
              child: AnimatedContainer(
                duration: DesktopMotion.of(
                  context,
                  const Duration(milliseconds: 140),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  // 与实底混合后再做 Color.lerp，避免透明混色穿过中间亮度段造成闪烁。
                  color:
                      isResumeTarget
                          ? Color.alphaBlend(
                            skin.accent.withValues(
                              alpha: hovered ? 0.14 : 0.09,
                            ),
                            skin.panel,
                          )
                          : Color.alphaBlend(
                            hovered ? skin.raise2 : Colors.transparent,
                            skin.panel,
                          ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        isResumeTarget
                            ? skin.accent.withValues(alpha: 0.45)
                            : hovered
                            ? skin.line2
                            : skin.line,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${episode.episodeNumber ?? 0}'.padLeft(2, '0'),
                        textAlign: TextAlign.center,
                        style: DesktopType.numeric(
                          isResumeTarget ? skin.accent : skin.text3,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 136,
                      height: 76,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            DesktopCover(
                              url:
                                  episode.backdropImageUrl ??
                                  episode.posterImageUrl,
                              fallbackIcon: DesktopIcons.film,
                              cacheKey: 'desktop-episode:${episode.id}',
                            ),
                            IgnorePointer(
                              child: AnimatedOpacity(
                                opacity: hovered && episode.available ? 1 : 0,
                                duration: DesktopMotion.of(
                                  context,
                                  const Duration(milliseconds: 140),
                                ),
                                alwaysIncludeSemantics: true,
                                child: ColoredBox(
                                  color: const Color(0x7A000000),
                                  child: Center(
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: const BoxDecoration(
                                        color: Color(0xE6FFFFFF),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        DesktopIcons.play,
                                        size: 18,
                                        color: Color(0xFF141414),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (progress > 0 && !watched)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  height: 3,
                                  color: const Color(0x66000000),
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: progress,
                                    child: Container(color: skin.accent),
                                  ),
                                ),
                              ),
                          ],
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
                                  episode.cleanEpisodeTitle ??
                                      (episode.episodeNumber != null
                                          ? l10n.videoEpisodeLabel(
                                            episode.episodeNumber!,
                                          )
                                          : episode.title),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.rowTitle(skin.text),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: skin.raise2,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  l10n.videoEpisodeShortLabel(
                                    episode.seasonNumber ?? 0,
                                    episode.episodeNumber ?? 0,
                                  ),
                                  style: DesktopType.mono(
                                    skin.text2,
                                  ).copyWith(fontSize: DesktopType.sizeCaption),
                                ),
                              ),
                              if (runtime.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  runtime,
                                  style: DesktopType.numeric(skin.text3),
                                ),
                              ],
                            ],
                          ),
                          if (episode.overview?.trim().isNotEmpty == true) ...[
                            const SizedBox(height: 5),
                            Text(
                              episode.overview!.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.caption(
                                skin.text3,
                              ).copyWith(height: 1.45),
                            ),
                          ],
                          if (!episode.available) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.videoEpisodeSourceUnavailable,
                              style: DesktopType.caption(skin.bad),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isResumeTarget)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: skin.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: skin.accent.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  DesktopIcons.play,
                                  size: 13,
                                  color: skin.accent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.desktopSeriesContinue,
                                  style: DesktopType.micro(
                                    skin.accent,
                                  ).copyWith(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          )
                        else if (watched)
                          Tooltip(
                            message: l10n.desktopSeriesWatched,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: skin.ok.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                DesktopIcons.check,
                                size: 14,
                                color: skin.ok,
                              ),
                            ),
                          ),
                        const SizedBox(width: 6),
                        if (busy)
                          const SizedBox.square(
                            dimension: 24,
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else ...[
                          DesktopIconButton(
                            icon: DesktopIcons.retry,
                            tooltip: l10n.desktopMoviesReprobe,
                            onPressed: anyBusy ? null : onProbe,
                          ),
                          DesktopIconButton(
                            icon: DesktopIcons.download,
                            tooltip: l10n.desktopSeriesExportEpisodeNfo,
                            onPressed: anyBusy ? null : onExportNfo,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}
