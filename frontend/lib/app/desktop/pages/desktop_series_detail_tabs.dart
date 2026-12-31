part of 'desktop_series_detail_page.dart';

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
  bool _userToggledSeason = false;
  int? _appliedResumeSeason;
  String? _busyEpisodeId;
  int? _markingSeasonNumber;
  String? _scrolledAnchorSignature;

  @override
  void didUpdateWidget(covariant _EpisodesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.detail.series.id != widget.detail.series.id) {
      _expandedSeasons.clear();
      _initializedExpanded = false;
      _userToggledSeason = false;
      _appliedResumeSeason = null;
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
      _appliedResumeSeason = resumeSeasonNumber;
      _expandedSeasons.add(initialSeasonNumber);
    } else if (!_userToggledSeason &&
        widget.selectedSeasonNumber == null &&
        resumeSeasonNumber != null &&
        resumeSeasonNumber != _appliedResumeSeason) {
      // 续播意图异步就绪后自动切到对应季，避免首帧锁死在第 1 季。
      _appliedResumeSeason = resumeSeasonNumber;
      _expandedSeasons
        ..clear()
        ..add(initialSeasonNumber);
    }
    final historyByItem = <String, MovieWatchHistory>{
      for (final h in historyList) h.videoItemId: h,
    };

    return Column(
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
              expanded: _expandedSeasons.contains(seasons[index].seasonNumber),
              isDefaultFocus:
                  seasons[index].seasonNumber == initialSeasonNumber,
              focusEpisodeId: widget.focusEpisodeId,
              playIntent: playIntent,
              historyByItem: historyByItem,
              allEpisodes: allEpisodes,
              anchorRowKey: _anchorRowKey,
              busyEpisodeId: _busyEpisodeId,
              anySeasonMarking: _markingSeasonNumber != null,
              onToggle: () {
                final seasonNumber = seasons[index].seasonNumber;
                final willExpand = !_expandedSeasons.contains(seasonNumber);
                _userToggledSeason = true;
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
              onSetSeasonWatched:
                  ref.watch(userCapabilitiesProvider).canManageOwnActivity
                      ? (watched) => unawaited(
                        _setSeasonWatched(
                          seasons[index].seasonNumber,
                          watched: watched,
                        ),
                      )
                      : null,
              onScheduleScroll: _scheduleAnchorScroll,
              onPlay: widget.onPlay,
              onProbe: (ep) => unawaited(_probeEpisode(ep)),
              onExportNfo: (ep) => unawaited(_exportEpisodeNfo(ep)),
            ),
          ),
      ],
    );
  }

  Future<void> _setSeasonWatched(
    int seasonNumber, {
    required bool watched,
  }) async {
    if (_markingSeasonNumber != null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _markingSeasonNumber = seasonNumber);
    try {
      await ref
          .read(movieEngagementActionsProvider)
          .setSeriesWatched(
            seriesId: widget.detail.series.id,
            seasonNumber: seasonNumber,
            watched: watched,
          );
      if (!mounted) return;
      ref.invalidate(movieSeriesHistoryProvider(widget.detail.series.id));
      ref.invalidate(seriesPlayIntentProvider(widget.detail.series.id));
      ref.invalidate(movieDashboardProvider);
      ref.invalidate(movieCenterControllerProvider);
      showDesktopToast(
        context,
        watched
            ? l10n.desktopMoviesMarkSeasonWatched
            : l10n.desktopMoviesMarkSeasonUnwatched,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoWatched, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _markingSeasonNumber = null);
    }
  }

  Future<void> _probeEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref.read(movieDetailBackendActionsProvider).reprobe(episode.id);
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
      final result = await ref
          .read(movieDetailBackendActionsProvider)
          .exportNfo(episode.id);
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
    final runtime =
        (episode.runtimeSeconds != null && episode.runtimeSeconds! > 0)
            ? episode.runtimeText.trim()
            : '';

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
                  color:
                      isResumeTarget
                          ? skin.accentWash(hovered ? 0.16 : 0.10)
                          : hovered
                          ? skin.raise2
                          : skin.raise,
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

/// 单季丝滑手风琴卡片（支持封面、标题、已看计数与进度条，默认自动展开当前进度季）。
///
/// 彻底解决展开/收缩卡顿与瞬隐问题：
/// 1. 显式 `AnimationController` + `easeOutCubic / easeInCubic` 驱动 `Align(heightFactor)`
///    与同步 `FadeTransition`，收缩全程保留真实分集内容滑入头部，绝不在第 0 帧销毁子树；
/// 2. 外层使用轻量半透/实底卡片表面（避免 `BackdropFilter` 随高度变化每帧重算离屏模糊），
///    分集列表由 `RepaintBoundary` 隔离，展开/收缩过程中不触发单集封面重绘；
/// 3. 优先复用 `allEpisodes` 中已缓存的本季分集，点击展开瞬间即刻呈现真实高度，消除骨架闪跳。
class _SeasonAccordionCard extends ConsumerStatefulWidget {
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
    required this.anySeasonMarking,
    required this.onToggle,
    required this.onSetSeasonWatched,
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
  final bool anySeasonMarking;
  final VoidCallback onToggle;
  final ValueChanged<bool>? onSetSeasonWatched;
  final ValueChanged<String> onScheduleScroll;
  final ValueChanged<MovieVideoItem> onPlay;
  final ValueChanged<MovieVideoItem> onProbe;
  final ValueChanged<MovieVideoItem> onExportNfo;

  @override
  ConsumerState<_SeasonAccordionCard> createState() =>
      _SeasonAccordionCardState();
}

class _SeasonAccordionCardState extends ConsumerState<_SeasonAccordionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.expanded ? 1.0 : 0.0,
    duration: DesktopMotion.routeFade,
    reverseDuration: DesktopMotion.presenceOut,
  );
  late final Animation<double> _sizeCurve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<double> _fadeCurve = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.14, 1.0, curve: Curves.easeOut),
    reverseCurve: const Interval(0.0, 0.78, curve: Curves.easeIn),
  );
  late final Animation<double> _chevronTurns = Tween<double>(
    begin: 0.0,
    end: 0.5,
  ).animate(_sizeCurve);

  List<MovieVideoItem>? _retainedEpisodes;
  bool _bodyMounted = false;

  @override
  void initState() {
    super.initState();
    _bodyMounted = widget.expanded;
    _controller.addStatusListener(_handleAnimationStatus);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.expanded && mounted) {
      setState(() => _bodyMounted = false);
    }
  }

  @override
  void didUpdateWidget(covariant _SeasonAccordionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seriesId != widget.seriesId ||
        oldWidget.season.seasonNumber != widget.season.seasonNumber) {
      _retainedEpisodes = null;
      _controller.value = widget.expanded ? 1.0 : 0.0;
      _bodyMounted = widget.expanded;
      return;
    }
    if (oldWidget.expanded != widget.expanded) {
      final forwardDuration = DesktopMotion.of(
        context,
        DesktopMotion.routeFade,
      );
      final reverseDuration = DesktopMotion.of(
        context,
        DesktopMotion.presenceOut,
      );
      _controller.duration = forwardDuration;
      _controller.reverseDuration = reverseDuration;
      if (widget.expanded) {
        if (!_bodyMounted) {
          setState(() => _bodyMounted = true);
        }
        if (forwardDuration == Duration.zero) {
          _controller.value = 1.0;
        } else {
          unawaited(_controller.forward());
        }
      } else {
        if (reverseDuration == Duration.zero) {
          _controller.value = 0.0;
          if (_bodyMounted) setState(() => _bodyMounted = false);
        } else {
          unawaited(_controller.reverse());
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);

    final AsyncValue<MovieSeasonDetail>? seasonAsync =
        _bodyMounted
            ? ref.watch(
              movieSeasonDetailProvider(
                SeasonKey(
                  seriesId: widget.seriesId,
                  seasonNumber: widget.season.seasonNumber,
                ),
              ),
            )
            : null;

    final loadedEpisodes = seasonAsync?.asData?.value.episodes;
    if (loadedEpisodes != null) {
      _retainedEpisodes = loadedEpisodes;
    }
    final cachedSeasonEpisodes = widget.allEpisodes
        .where((ep) => ep.seasonNumber == widget.season.seasonNumber)
        .toList(growable: false);
    final effectiveEpisodes =
        loadedEpisodes ??
        _retainedEpisodes ??
        (cachedSeasonEpisodes.isNotEmpty ? cachedSeasonEpisodes : null);

    final statsEpisodes = effectiveEpisodes ?? const <MovieVideoItem>[];
    final totalCount =
        statsEpisodes.isNotEmpty
            ? statsEpisodes.length
            : (widget.season.episodeCount ?? 0);
    final watchedCount =
        statsEpisodes
            .where((ep) => widget.historyByItem[ep.id]?.completed == true)
            .length;
    final ratio =
        totalCount > 0 ? (watchedCount / totalCount).clamp(0.0, 1.0) : 0.0;

    final borderRadius = BorderRadius.circular(DesktopMetrics.radiusCard);
    final cardDecoration = skin.cardDecorationFor(
      solid: solidSurface,
      backdropActive: backdropActive,
      borderRadius: borderRadius,
    );

    return DesktopSurfaceContext(
      onCardSurface: true,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: DecoratedBox(
          decoration:
              widget.expanded
                  ? cardDecoration.copyWith(
                    border: Border.all(color: skin.line2),
                  )
                  : cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopHover(
                cursor: SystemMouseCursors.click,
                builder:
                    (context, hovered) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onToggle,
                      child: AnimatedContainer(
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        color:
                            hovered
                                ? skin.raise2
                                : widget.expanded
                                ? skin.raise
                                : Colors.transparent,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 44,
                              height: 62,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: DesktopCover(
                                  url: widget.season.posterUrl,
                                  fallbackIcon: DesktopIcons.film,
                                  cacheKey:
                                      'desktop-season-${widget.seriesId}-${widget.season.seasonNumber}',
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
                                          seriesSeasonDisplayLabel(
                                            l10n,
                                            widget.season,
                                          ),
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
                                            style: DesktopType.caption(
                                              skin.text2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      if (widget.season.airDate != null) ...[
                                        Text(
                                          '${widget.season.airDate!.year}',
                                          style: DesktopType.numeric(
                                            skin.text3,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                      ],
                                      if (totalCount > 0) ...[
                                        Text(
                                          l10n.desktopSeriesSeasonWatched(
                                            watchedCount,
                                            totalCount,
                                          ),
                                          style: DesktopType.numeric(
                                            skin.text3,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 108,
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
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
                            if (widget.onSetSeasonWatched != null &&
                                totalCount > 0) ...[
                              DesktopIconButton(
                                icon: DesktopIcons.check,
                                active:
                                    totalCount > 0 &&
                                    watchedCount >= totalCount,
                                tooltip:
                                    watchedCount >= totalCount
                                        ? l10n.desktopMoviesMarkSeasonUnwatched
                                        : l10n.desktopMoviesMarkSeasonWatched,
                                onPressed:
                                    widget.anySeasonMarking
                                        ? null
                                        : () => widget.onSetSeasonWatched!(
                                          watchedCount < totalCount,
                                        ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            RotationTransition(
                              turns: _chevronTurns,
                              child: Icon(
                                DesktopIcons.chevDown,
                                size: 18,
                                color: skin.text2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ),
              if (_bodyMounted)
                AnimatedBuilder(
                  animation: _sizeCurve,
                  child: RepaintBoundary(
                    child: FadeTransition(
                      opacity: _fadeCurve,
                      alwaysIncludeSemantics: true,
                      child: _buildBody(
                        context: context,
                        l10n: l10n,
                        skin: skin,
                        seasonAsync: seasonAsync,
                        effectiveEpisodes: effectiveEpisodes,
                      ),
                    ),
                  ),
                  builder:
                      (context, child) => ClipRect(
                        child: Align(
                          alignment: Alignment.topCenter,
                          heightFactor: _sizeCurve.value.clamp(0.0, 1.0),
                          child: child,
                        ),
                      ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required AppLocalizations l10n,
    required DesktopSkin skin,
    required AsyncValue<MovieSeasonDetail>? seasonAsync,
    required List<MovieVideoItem>? effectiveEpisodes,
  }) {
    Widget content;
    if (effectiveEpisodes != null) {
      if (effectiveEpisodes.isEmpty) {
        content = DesktopEmpty(
          icon: DesktopIcons.film,
          message: l10n.desktopSeriesEpisodesEmpty,
          actionLabel: null,
        );
      } else {
        final scrollAnchorId =
            (widget.focusEpisodeId != null &&
                    effectiveEpisodes.any((e) => e.id == widget.focusEpisodeId))
                ? widget.focusEpisodeId!
                : (widget.playIntent?.kind == SeriesPlayIntentKind.resume &&
                    widget.playIntent?.videoItemId != null &&
                    effectiveEpisodes.any(
                      (e) => e.id == widget.playIntent!.videoItemId,
                    ))
                ? widget.playIntent!.videoItemId!
                : null;
        // 仅路由深链显式指定 focusEpisodeId 时才滚动定位到单集，
        // 常规切换「简介 ↔ 剧集」绝不劫持用户当前滚动条位置。
        if (widget.focusEpisodeId != null &&
            scrollAnchorId == widget.focusEpisodeId &&
            widget.expanded) {
          widget.onScheduleScroll(
            '${widget.seriesId}:${widget.season.seasonNumber}:$scrollAnchorId',
          );
        }
        content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < effectiveEpisodes.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == effectiveEpisodes.length - 1 ? 0 : 8,
                ),
                child: _EpisodeRow(
                  key:
                      effectiveEpisodes[i].id == scrollAnchorId
                          ? widget.anchorRowKey
                          : null,
                  episode: effectiveEpisodes[i],
                  history: widget.historyByItem[effectiveEpisodes[i].id],
                  isResumeTarget:
                      effectiveEpisodes[i].id == widget.focusEpisodeId ||
                      (widget.playIntent?.kind == SeriesPlayIntentKind.resume &&
                          widget.playIntent?.videoItemId ==
                              effectiveEpisodes[i].id),
                  busy: widget.busyEpisodeId == effectiveEpisodes[i].id,
                  anyBusy: widget.busyEpisodeId != null,
                  onPlay: () => widget.onPlay(effectiveEpisodes[i]),
                  onProbe: () => widget.onProbe(effectiveEpisodes[i]),
                  onExportNfo: () => widget.onExportNfo(effectiveEpisodes[i]),
                ),
              ),
          ],
        );
      }
    } else if (seasonAsync != null && seasonAsync.hasError) {
      content = Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          failureToast(l10n, l10n.desktopSeriesEpisodes, seasonAsync.error!),
          style: DesktopType.caption(skin.bad),
        ),
      );
    } else {
      content = const DesktopSkeletonRows(count: 4, avatar: false);
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: skin.line)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: content,
    );
  }
}

class _FilesTab extends ConsumerStatefulWidget {
  const _FilesTab({
    required this.seriesId,
    required this.seasons,
    required this.writable,
    required this.onPlay,
  });

  final String seriesId;
  final List<MovieSeason> seasons;
  final bool writable;
  final ValueChanged<MovieVideoItem> onPlay;

  @override
  ConsumerState<_FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends ConsumerState<_FilesTab> {
  String? _busyEpisodeId;
  int? _seasonFilter;

  @override
  void didUpdateWidget(covariant _FilesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seriesId != widget.seriesId) {
      _seasonFilter = null;
      _busyEpisodeId = null;
    }
  }

  Future<void> _setDefaultEpisodeVersion(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref
          .read(movieMediaPresentationActionsProvider)
          .setDefaultVersion(episode.id);
      if (!mounted) return;
      ref.invalidate(movieSeriesEpisodesProvider(widget.seriesId));
      showDesktopToast(
        context,
        l10n.desktopMoviesDefaultVersionUpdated,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.desktopMoviesSetDefaultVersion, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }

  Future<void> _probeEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref.read(movieDetailBackendActionsProvider).reprobe(episode.id);
      if (!mounted) return;
      ref.invalidate(movieSeriesEpisodesProvider(widget.seriesId));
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
      final result = await ref
          .read(movieDetailBackendActionsProvider)
          .exportNfo(episode.id);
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

  Future<void> _promoteEpisode(MovieVideoItem episode) async {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.read(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final mode = resolveExternalPromoteMode(episode, permissions);
    setState(() => _busyEpisodeId = episode.id);
    try {
      await ref
          .read(movieDetailBackendActionsProvider)
          .promoteExternalVideo(episode.id, mode: mode);
      if (!mounted) return;
      ref.invalidate(activeTaskSummaryProvider);
      showDesktopToast(
        context,
        l10n.videoPromoteQueued,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(
            l10n,
            externalPromoteActionLabel(l10n, episode, permissions),
            error,
          ),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _busyEpisodeId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final state = ref.watch(movieSeriesEpisodesProvider(widget.seriesId));
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    return state.when(
      loading:
          () => const DesktopDetailPanel(
            child: DesktopSkeletonRows(count: 4, avatar: false),
          ),
      error:
          (error, _) => DesktopDetailPanel(
            child: Text(
              failureToast(l10n, l10n.desktopSeriesFiles, error),
              style: DesktopType.caption(skin.bad),
            ),
          ),
      data: (episodes) {
        if (episodes.isEmpty) {
          return DesktopDetailPanel(
            padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
            child: DesktopEmpty(
              icon: DesktopIcons.folder,
              message: l10n.desktopSeriesFilesEmpty,
              actionLabel: null,
            ),
          );
        }
        final ordered = [...episodes]..sort((a, b) {
          final season = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
          return season != 0
              ? season
              : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
        });
        final visible =
            _seasonFilter == null
                ? ordered
                : ordered
                    .where((ep) => ep.seasonNumber == _seasonFilter)
                    .toList(growable: false);
        final availableCount =
            visible.where((episode) => episode.available).length;
        final countsByEpisodeKey = <String, int>{};
        for (final ep in ordered) {
          final key = '${ep.seasonNumber ?? -1}:${ep.episodeNumber ?? -1}';
          countsByEpisodeKey[key] = (countsByEpisodeKey[key] ?? 0) + 1;
        }

        return DesktopDetailPanel(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.desktopSeriesFiles.toUpperCase(),
                        style: DesktopType.eyebrow(skin.text3),
                      ),
                      const SizedBox(width: 10),
                      DesktopChip('${visible.length}'),
                      const SizedBox(width: 8),
                      DesktopChip(
                        '${l10n.videoEpisodeAvailable} $availableCount/${visible.length}',
                        tone:
                            availableCount == visible.length
                                ? skin.ok
                                : skin.warn,
                      ),
                    ],
                  ),
                  if (widget.seasons.length > 1)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        DesktopChipButton(
                          label: l10n.desktopFilterAll,
                          selected: _seasonFilter == null,
                          soft: true,
                          onTap: () => setState(() => _seasonFilter = null),
                        ),
                        for (final season in widget.seasons)
                          DesktopChipButton(
                            label: seriesSeasonDisplayLabel(l10n, season),
                            selected: _seasonFilter == season.seasonNumber,
                            soft: true,
                            onTap:
                                () => setState(
                                  () => _seasonFilter = season.seasonNumber,
                                ),
                          ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < visible.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: i == visible.length - 1 ? 0 : 8,
                  ),
                  child: _SeriesFileRow(
                    episode: visible[i],
                    permissions: permissions,
                    hasMultipleVersions:
                        (countsByEpisodeKey['${visible[i].seasonNumber ?? -1}:${visible[i].episodeNumber ?? -1}'] ??
                            0) >
                        1,
                    canSetDefault:
                        widget.writable && !visible[i].isDefaultVersion,
                    busy: _busyEpisodeId == visible[i].id,
                    anyBusy: _busyEpisodeId != null,
                    onPlay: () => widget.onPlay(visible[i]),
                    onSetDefault:
                        () => unawaited(_setDefaultEpisodeVersion(visible[i])),
                    onProbe: () => unawaited(_probeEpisode(visible[i])),
                    onExportNfo: () => unawaited(_exportEpisodeNfo(visible[i])),
                    onPromote: () => unawaited(_promoteEpisode(visible[i])),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SubtitlesTab extends ConsumerStatefulWidget {
  const _SubtitlesTab({required this.seriesId});

  final String seriesId;

  @override
  ConsumerState<_SubtitlesTab> createState() => _SubtitlesTabState();
}

class _SubtitlesTabState extends ConsumerState<_SubtitlesTab> {
  String? _selectedEpisodeId;
  bool _uploading = false;
  String? _deletingTrackId;

  Future<void> _pickAndUploadSubtitle(String videoItemId) async {
    final l10n = AppLocalizations.of(context);
    try {
      final picked = await FilePick.pickFiles(
        allowedExtensions: const ['srt', 'vtt'],
      );
      final file = picked.singleOrNull;
      if (file == null || !mounted) return;
      final length = await file.length();
      if (!mounted) return;
      if (length != null && length > maxLocalSubtitleBytes) {
        showDesktopToast(
          context,
          l10n.videoSubtitleFileTooLarge,
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
        return;
      }
      final bytes = await file.readBytes();
      if (!mounted || bytes.isEmpty) return;
      if (bytes.length > maxLocalSubtitleBytes) {
        showDesktopToast(
          context,
          l10n.videoSubtitleFileTooLarge,
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
        return;
      }
      setState(() => _uploading = true);
      await ref
          .read(movieCenterControllerProvider.notifier)
          .uploadSubtitle(
            videoItemId: videoItemId,
            fileName: file.name,
            bytes: bytes,
            mimeType: _subtitleMime(file.extension),
            language: inferSubtitleLanguage(file.name),
          );
      if (!mounted) return;
      ref.invalidate(movieSubtitlesProvider(videoItemId));
      showDesktopToast(
        context,
        l10n.videoSubtitleUploaded,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoUploadSubtitle, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _deleteSubtitle(String videoItemId, SubtitleTrack track) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _deletingTrackId = track.id);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .deleteSubtitle(videoItemId: videoItemId, subtitleId: track.id);
      if (!mounted) return;
      ref.invalidate(movieSubtitlesProvider(videoItemId));
      showDesktopToast(
        context,
        l10n.videoSubtitleDeleted,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.videoDeleteSubtitleTooltip, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _deletingTrackId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final episodes = ref.watch(movieSeriesEpisodesProvider(widget.seriesId));
    return episodes.when(
      loading: () => const DesktopSkeletonRows(count: 4, avatar: false),
      error:
          (error, _) => Text(
            failureToast(l10n, l10n.desktopSeriesSubtitles, error),
            style: DesktopType.caption(DesktopSkin.of(context).bad),
          ),
      data: (items) {
        if (items.isEmpty) {
          return DesktopEmpty(
            icon: DesktopIcons.captions,
            message: l10n.desktopSeriesEpisodesEmpty,
            actionLabel: null,
          );
        }
        final ordered = [...items]..sort((a, b) {
          final season = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
          return season != 0
              ? season
              : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
        });
        final selected =
            ordered.any((item) => item.id == _selectedEpisodeId)
                ? _selectedEpisodeId!
                : ordered.first.id;
        final subtitles = ref.watch(movieSubtitlesProvider(selected));
        return subtitles.when(
          loading: () => const DesktopSkeletonRows(count: 2, avatar: false),
          error:
              (error, _) => Text(
                failureToast(l10n, l10n.desktopSeriesSubtitles, error),
                style: DesktopType.caption(DesktopSkin.of(context).bad),
              ),
          data:
              (tracks) => DesktopSubtitlePanel(
                tracks: tracks,
                uploading: _uploading,
                deletingTrackId: _deletingTrackId,
                emptyMessage: l10n.desktopSeriesNoSubtitles,
                leading: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: DesktopSelect<String>(
                    options: [
                      for (final item in ordered)
                        DesktopSelectOption(
                          value: item.id,
                          label:
                              '${l10n.videoEpisodeShortLabel(item.seasonNumber ?? 0, item.episodeNumber ?? 0)} · ${item.title}',
                          hint:
                              item.available
                                  ? null
                                  : l10n.videoEpisodeSourceUnavailable,
                        ),
                    ],
                    value: selected,
                    onChanged: (id) => setState(() => _selectedEpisodeId = id),
                    variant: DesktopSelectVariant.field,
                    icon: DesktopIcons.film,
                  ),
                ),
                onUpload: () => unawaited(_pickAndUploadSubtitle(selected)),
                onDelete: (track) => _deleteSubtitle(selected, track),
              ),
        );
      },
    );
  }
}

String _subtitleMime(String? extension) => switch (extension?.toLowerCase()) {
  'vtt' => 'text/vtt',
  'srt' => 'application/x-subrip',
  _ => 'text/plain',
};

class _SeriesFileRow extends StatelessWidget {
  const _SeriesFileRow({
    required this.episode,
    required this.permissions,
    required this.hasMultipleVersions,
    required this.canSetDefault,
    required this.busy,
    required this.anyBusy,
    required this.onPlay,
    required this.onSetDefault,
    required this.onProbe,
    required this.onExportNfo,
    required this.onPromote,
  });

  final MovieVideoItem episode;
  final Set<String> permissions;
  final bool hasMultipleVersions;
  final bool canSetDefault;
  final bool busy;
  final bool anyBusy;
  final VoidCallback onPlay;
  final VoidCallback onSetDefault;
  final VoidCallback onProbe;
  final VoidCallback onExportNfo;
  final VoidCallback onPromote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final epCode = l10n.videoEpisodeShortLabel(
      episode.seasonNumber ?? 0,
      episode.episodeNumber ?? 0,
    );
    final title =
        episode.cleanEpisodeTitle ??
        (episode.episodeNumber != null
            ? l10n.videoEpisodeLabel(episode.episodeNumber!)
            : episode.title);
    final resolution =
        episode.resolutionWidth != null && episode.resolutionHeight != null
            ? '${episode.resolutionWidth}×${episode.resolutionHeight}'
            : null;
    final specChips = <Widget>[
      if (hasMultipleVersions && episode.isDefaultVersion)
        DesktopChip(l10n.videoDefaultVersion, tone: skin.accent),
      if (episode.versionLabel?.isNotEmpty == true)
        DesktopChip(episode.versionLabel!),
      if (resolution != null) DesktopChip(resolution),
      if (episode.containerFormat?.isNotEmpty == true)
        DesktopChip(episode.containerFormat!.toUpperCase()),
      if (episode.videoCodec?.isNotEmpty == true)
        DesktopChip(episode.videoCodec!.toUpperCase()),
      if (episode.audioCodec?.isNotEmpty == true)
        DesktopChip(episode.audioCodec!.toUpperCase()),
      if (episode.isExternalSource)
        MovieSourceBadge(
          storageSourceKind: episode.storageSourceKind,
          hideWhenManaged: true,
        ),
    ];

    return DesktopHover(
      cursor: SystemMouseCursors.basic,
      builder:
          (context, hovered) => AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: hovered ? skin.raise2 : skin.raise,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    !episode.available
                        ? skin.bad.withValues(alpha: 0.35)
                        : (hovered ? skin.line2 : skin.line),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        episode.available
                            ? skin.raise2
                            : skin.bad.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    epCode,
                    style: DesktopType.mono(
                      episode.available ? skin.text2 : skin.bad,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 6),
                      if (specChips.isNotEmpty)
                        Wrap(spacing: 6, runSpacing: 6, children: specChips)
                      else
                        Text(
                          l10n.desktopSeriesFileDetailsUnavailable,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(skin.text3),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                DesktopChip(
                  episode.available
                      ? l10n.videoEpisodeAvailable
                      : l10n.videoEpisodeSourceUnavailable,
                  tone: episode.available ? skin.ok : skin.bad,
                ),
                const SizedBox(width: 8),
                if (busy)
                  const SizedBox.square(
                    dimension: 24,
                    child: Padding(
                      padding: EdgeInsets.all(4),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else ...[
                  if (episode.available)
                    DesktopIconButton(
                      icon: DesktopIcons.play,
                      tooltip: l10n.videoPlay,
                      onPressed: onPlay,
                    ),
                  if (hasMultipleVersions && canSetDefault)
                    DesktopIconButton(
                      icon: DesktopIcons.check,
                      tooltip: l10n.desktopMoviesSetDefaultVersion,
                      onPressed: anyBusy ? null : onSetDefault,
                    ),
                  if (episode.isExternalSource)
                    DesktopIconButton(
                      icon: DesktopIcons.cloud,
                      tooltip: externalPromoteActionLabel(
                        l10n,
                        episode,
                        permissions,
                      ),
                      onPressed: anyBusy ? null : onPromote,
                    ),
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
          ),
    );
  }
}
