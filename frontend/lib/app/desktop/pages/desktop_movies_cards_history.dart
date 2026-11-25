part of 'desktop_movies_page.dart';

/// For you 的合集入口复用视频模块的创建、查看与增删影片流程。
class _DesktopCollectionsSection extends ConsumerStatefulWidget {
  const _DesktopCollectionsSection();

  @override
  ConsumerState<_DesktopCollectionsSection> createState() =>
      _DesktopCollectionsSectionState();
}

class _DesktopCollectionsSectionState
    extends ConsumerState<_DesktopCollectionsSection> {
  bool _autoRequested = false;

  void _scheduleAutoLoadIfNeeded(MovieCenterState center) {
    if (_autoRequested ||
        center.loadedSections.contains(MovieSection.collections) ||
        center.loadingSections.contains(MovieSection.collections)) {
      return;
    }
    _autoRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(movieCenterControllerProvider.notifier).loadCollections(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final center = ref.watch(movieCenterControllerProvider).asData?.value;
    final l10n = AppLocalizations.of(context);
    if (center == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: DesktopSection(
          title: l10n.videoSectionCollections,
          child: const DesktopSkeletonBox(height: 180, radius: 14),
        ),
      );
    }
    _scheduleAutoLoadIfNeeded(center);
    if (center.loadingSections.contains(MovieSection.collections) ||
        (!center.loadedSections.contains(MovieSection.collections) &&
            center.errorMessage == null)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: DesktopSection(
          title: l10n.videoSectionCollections,
          child: const DesktopSkeletonBox(height: 180, radius: 14),
        ),
      );
    }
    if (!center.loadedSections.contains(MovieSection.collections)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: DesktopSection(
          title: l10n.videoSectionCollections,
          child: DesktopButton(
            label: l10n.videoSectionCollections,
            icon: DesktopIcons.chevron,
            variant: DesktopButtonVariant.soft,
            onPressed:
                () => unawaited(
                  ref
                      .read(movieCenterControllerProvider.notifier)
                      .loadCollections(),
                ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: CollectionsSection(collections: center.collections),
    );
  }
}

class _WideGrid extends StatelessWidget {
  const _WideGrid({required this.items});

  final List<MovieContinueWatching> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 22,
      runSpacing: 22,
      children: [
        for (var i = 0; i < items.length; i++)
          SizedBox(
            width: 380,
            child: DesktopStagger(index: i, child: _WideCard(item: items[i])),
          ),
      ],
    );
  }
}

/// History 沿用影片浏览的海报网格，观看进度压在海报底缘。
class _HistoryGrid extends StatelessWidget {
  const _HistoryGrid({required this.entries});

  final List<MovieWatchHistory> entries;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 0) {
          return const SizedBox.shrink();
        }
        final columns = _posterGridColumns(context, constraints.maxWidth);
        const gap = 22.0;
        final width = math.max(
          0.0,
          (constraints.maxWidth - gap * (columns - 1)) / columns,
        );
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var index = 0; index < entries.length; index++)
              SizedBox(
                width: width,
                child: DesktopStagger(
                  index: index,
                  child: _HistoryPoster(entry: entries[index]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HistoryPoster extends ConsumerStatefulWidget {
  const _HistoryPoster({required this.entry});

  final MovieWatchHistory entry;

  @override
  ConsumerState<_HistoryPoster> createState() => _HistoryPosterState();
}

class _HistoryPosterState extends ConsumerState<_HistoryPoster> {
  bool _hovered = false;

  void _openContextMenu(BuildContext context, Offset position) {
    final entry = widget.entry;
    if (entry.videoItemId.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final detailRoute = movieDetailRouteFromIds(
      videoItemId: entry.videoItemId,
      seriesId: entry.seriesId,
      seasonNumber: entry.seasonNumber,
      focusEpisode: true,
    );
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopMoviesEditDetails,
        icon: DesktopIcons.edit,
        onPressed: () => unawaited(_editHistoryMetadata(context, ref, entry)),
      ),
      DesktopMenuItem(
        label:
            entry.completed
                ? l10n.desktopMoviesMarkUnwatched
                : l10n.desktopMoviesMarkWatched,
        icon: DesktopIcons.check,
        onPressed:
            () => unawaited(
              _setMovieWatched(
                context,
                ref,
                entry.videoItemId,
                entry.title,
                durationSeconds: entry.durationSeconds,
                completed: entry.completed,
              ),
            ),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed:
            () => desktopPush(
              context,
              DesktopRoutes.moviePlay(entry.videoItemId),
            ),
      ),
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed: () => desktopPush(context, detailRoute),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final progress = _historyProgress(entry);
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final detailRoute = movieDetailRouteFromIds(
      videoItemId: entry.videoItemId,
      seriesId: entry.seriesId,
      seasonNumber: entry.seasonNumber,
      focusEpisode: true,
    );
    final episodeTag =
        entry.seasonNumber != null && entry.episodeNumber != null
            ? 'S${entry.seasonNumber}E${entry.episodeNumber}'
            : null;
    final subtitleParts = <String>[
      if (episodeTag != null) episodeTag,
      if (entry.playedAt != null)
        l10n.videoLastPlayed(_shortDateTime(entry.playedAt!)),
    ];
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DesktopTilt(
        onTap:
            entry.videoItemId.isEmpty
                ? null
                : () => desktopPush(context, detailRoute),
        onSecondaryTapDown:
            entry.videoItemId.isEmpty
                ? null
                : (details) =>
                    _openContextMenu(context, details.globalPosition),
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusCard),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DesktopCover(
                  url: entry.posterUrl,
                  kind: DesktopCoverKind.network,
                  fallbackIcon: DesktopIcons.film,
                  cacheKey: 'desktop-history-${entry.id}',
                ),
                DesktopHoverPreview(
                  active: _hovered,
                  imageUrl: entry.posterUrl,
                  videoItemId:
                      entry.videoItemId.isEmpty ? null : entry.videoItemId,
                  durationSeconds: entry.durationSeconds,
                  positionSeconds: entry.positionSeconds,
                ),
                const _PosterShade(),
                Positioned(
                  left: 14,
                  right: 66,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.posterTitle(Colors.white),
                      ),
                      if (subtitleParts.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.secondary(
                            Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (entry.videoItemId.isNotEmpty)
                  Positioned(
                    right: 14,
                    bottom: 16,
                    child: _HoverCardPlay(
                      visible: _hovered,
                      label: l10n.desktopPlayTitle(entry.title),
                      onTap:
                          () => desktopPush(
                            context,
                            DesktopRoutes.moviePlay(entry.videoItemId),
                          ),
                    ),
                  ),
                if (progress > 0.01)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: Colors.black.withValues(alpha: 0.42),
                      color: skin.accent,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

double _historyProgress(MovieWatchHistory entry) {
  if (entry.durationSeconds <= 0) {
    return 0;
  }
  return (entry.positionSeconds / entry.durationSeconds).clamp(0.0, 1.0);
}

class _SortRow extends StatelessWidget {
  const _SortRow({required this.sort, required this.onSort});

  final _MoviesSort sort;
  final ValueChanged<_MoviesSort> onSort;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final labels = <_MoviesSort, String>{
      _MoviesSort.recent: l10n.desktopSortRecent,
      _MoviesSort.rating: l10n.desktopSortRating,
      _MoviesSort.year: l10n.desktopSortYear,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Icon(DesktopIcons.sort, size: 15, color: skin.text3),
          const SizedBox(width: 6),
          for (final value in _MoviesSort.values) ...[
            DesktopChipButton(
              label: labels[value] ?? '',
              selected: sort == value,
              onTap: () => onSort(value),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

String _shortDateTime(DateTime value) {
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$month-$day $hour:$minute';
}

class _HoverCardPlay extends StatelessWidget {
  const _HoverCardPlay({
    required this.visible,
    required this.label,
    required this.onTap,
  });

  final bool visible;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        duration: MotionToken.reduced(
          context,
          const Duration(milliseconds: 280),
        ),
        opacity: visible ? 1 : 0,
        alwaysIncludeSemantics: true,
        child: AnimatedScale(
          duration: MotionToken.reduced(context, DesktopMotion.cardSlide),
          curve: DesktopMotion.spring,
          scale: visible ? 1.0 : 0.8,
          child: AnimatedSlide(
            duration: MotionToken.reduced(context, DesktopMotion.cardSlide),
            curve: DesktopMotion.spring,
            offset: visible ? Offset.zero : const Offset(0, 0.18),
            child: _CardPlay(label: label, onTap: onTap),
          ),
        ),
      ),
    );
  }
}

class _DarkFrostedRatingChip extends StatelessWidget {
  const _DarkFrostedRatingChip({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(DesktopMetrics.radiusPill);
    return DesktopGlassSurface(
      borderRadius: radius,
      blur: 10,
      saturation: 1.2,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.42),
          borderRadius: radius,
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Text(
          '★ ${rating.toStringAsFixed(1)}',
          style: DesktopType.chip(Colors.white),
        ),
      ),
    );
  }
}

class _CardPlay extends StatelessWidget {
  const _CardPlay({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => Tooltip(
            message: label,
            child: GestureDetector(
              onTap: onTap,
              child: AnimatedScale(
                scale: hovered ? 1.1 : 1.0,
                duration: DesktopMotion.of(context, DesktopMotion.springHover),
                curve: DesktopMotion.spring,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: skin.accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: Icon(
                    DesktopIcons.play,
                    size: 18,
                    color: skin.accentInk,
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

class _PosterShade extends StatelessWidget {
  const _PosterShade();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            const Color(0xFF05080A).withValues(alpha: 0.26),
            const Color(0xFF05080A).withValues(alpha: 0.72),
            const Color(0xFF05080A).withValues(alpha: 0.94),
          ],
          stops: const [0.34, 0.58, 0.80, 1.0],
        ),
      ),
    );
  }
}

Future<void> _editMovieMetadataById(
  BuildContext context,
  WidgetRef ref,
  String itemId,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final center = ref.read(movieCenterControllerProvider).asData?.value;
    final known = center?.movies.where((item) => item.id == itemId).firstOrNull;
    final item = known ?? await ref.read(movieDetailProvider(itemId).future);
    if (!context.mounted) return;
    await showDesktopMovieMetadataDialog(context, item!);
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesEditDetails, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _editContinueMetadata(
  BuildContext context,
  WidgetRef ref,
  MovieContinueWatching entry,
) async {
  final seriesId = entry.seriesId;
  if (seriesId != null && seriesId.isNotEmpty) {
    await _editSeriesMetadataById(context, ref, seriesId);
    return;
  }
  await _editMovieMetadataById(context, ref, entry.id);
}

Future<void> _editHistoryMetadata(
  BuildContext context,
  WidgetRef ref,
  MovieWatchHistory entry,
) async {
  final seriesId = entry.seriesId;
  if (seriesId != null && seriesId.isNotEmpty) {
    await _editSeriesMetadataById(context, ref, seriesId);
    return;
  }
  await _editMovieMetadataById(context, ref, entry.videoItemId);
}

Future<void> _editSeriesMetadataById(
  BuildContext context,
  WidgetRef ref,
  String seriesId,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final center = ref.read(movieCenterControllerProvider).asData?.value;
    final series =
        [
          ...?center?.tvSeries,
          ...?center?.animeSeries,
        ].where((item) => item.id == seriesId).firstOrNull ??
        (await ref.read(movieSeriesDetailProvider(seriesId).future)).series;
    if (!context.mounted) return;
    await showDesktopSeriesMetadataDialog(context, ref, series);
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesEditDetails, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _setMovieWatched(
  BuildContext context,
  WidgetRef ref,
  String itemId,
  String title, {
  required int durationSeconds,
  bool? completed,
  bool toggle = true,
}) async {
  final l10n = AppLocalizations.of(context);
  try {
    final history =
        completed == null
            ? await ref.read(movieItemHistoryProvider(itemId).future)
            : null;
    final watched = completed ?? history?.completed ?? false;
    final nextWatched = toggle ? !watched : true;
    final succeeded = await ref
        .read(movieDetailActionProvider.notifier)
        .engage(
          () => ref
              .read(movieEngagementActionsProvider)
              .setWatched(
                videoItemId: itemId,
                watched: nextWatched,
                durationSeconds: durationSeconds,
              ),
        );
    if (!context.mounted || !succeeded) return;
    ref.invalidate(movieItemHistoryProvider(itemId));
    ref.invalidate(movieDashboardProvider);
    ref.invalidate(movieCenterControllerProvider);
    showDesktopToast(
      context,
      nextWatched
          ? l10n.desktopMoviesMarkedWatched(title)
          : l10n.desktopMoviesMarkedUnwatched(title),
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.videoWatched, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _setSeriesWatched(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final intent = await ref.read(seriesPlayIntentProvider(series.id).future);
    final episodes = await ref.read(
      movieSeriesEpisodesProvider(series.id).future,
    );
    if (!context.mounted) return;
    final targetId =
        intent.kind == SeriesPlayIntentKind.resume
            ? intent.videoItemId
            : pickSeriesPlayEpisodeId(
              orderedEpisodes: sortEpisodesForPlay(episodes),
              afterVideoItemId: intent.afterVideoItemId,
            );
    final episode = episodes.where((item) => item.id == targetId).firstOrNull;
    if (targetId == null || targetId.isEmpty || episode == null) {
      showDesktopToast(
        context,
        l10n.videoDetailNoPlayableEpisode,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.info,
      );
      return;
    }
    await _setMovieWatched(
      context,
      ref,
      targetId,
      episode.title,
      durationSeconds: episode.runtimeSeconds ?? 0,
      toggle: false,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.videoWatched, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}
