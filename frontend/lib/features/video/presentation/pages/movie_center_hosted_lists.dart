part of 'movie_center_page.dart';

/// 托管收藏分区（Living Glass）：影片/系列统一行表。
class _HostedFavoritesSection extends ConsumerStatefulWidget {
  const _HostedFavoritesSection({required this.state});

  final MovieCenterState state;

  @override
  ConsumerState<_HostedFavoritesSection> createState() =>
      _HostedFavoritesSectionState();
}

class _HostedFavoritesSectionState
    extends ConsumerState<_HostedFavoritesSection> {
  List<MovieVideoItem> _sortedMovies(List<MovieVideoItem> items) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return List<MovieVideoItem>.from(items)
      ..sort((a, b) => (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch));
  }

  List<MovieSeries> _sortedSeries(List<MovieSeries> items) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return List<MovieSeries>.from(items)
      ..sort((a, b) => (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final controller = ref.read(movieCenterControllerProvider.notifier);
    final movies = _sortedMovies(state.filteredFavoriteItems);
    // 剧集与动漫先合并再统一排序，避免动漫条目漏排始终坠尾。
    final series = _sortedSeries(<MovieSeries>[
      ...state.filteredFavoriteSeries(anime: false),
      ...state.filteredFavoriteSeries(anime: true),
    ]);
    final totalCount = movies.length + series.length;
    final favoritesPaging = state.favoritesPaging;
    final seriesPaging = state.favoriteSeriesPaging;

    return InfiniteScrollTrigger(
      enabled:
          (favoritesPaging.hasMore && !favoritesPaging.isLoadingMore) ||
          (seriesPaging.hasMore && !seriesPaging.isLoadingMore),
      onLoadMore: () {
        if (favoritesPaging.hasMore && !favoritesPaging.isLoadingMore) {
          unawaited(controller.loadMoreFavorites());
        }
        if (seriesPaging.hasMore && !seriesPaging.isLoadingMore) {
          unawaited(controller.loadMoreFavoriteSeries());
        }
      },
      child:
          totalCount == 0
              ? ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
                children: [
                  EnvEmptyState(
                    icon: OmniIcons.heart,
                    title: l10n.videoRedesignNoFavorites,
                    message: l10n.videoRedesignNoFavoritesHint,
                  ),
                ],
              )
              : ResponsiveBreakpoints.isTabletViewport(
                MediaQuery.sizeOf(context),
              )
              ? LayoutBuilder(
                builder: (context, constraints) {
                  final horizPad = _hostedMovieHorizPad(context);
                  final gridWidth = (constraints.maxWidth - horizPad * 2).clamp(
                    280.0,
                    1320.0,
                  );
                  return GridView.builder(
                    padding: EdgeInsets.fromLTRB(
                      horizPad,
                      8,
                      horizPad,
                      48 + MediaQuery.paddingOf(context).bottom,
                    ),
                    gridDelegate: _tabletPosterGridDelegate(
                      context,
                      gridWidth: gridWidth,
                    ),
                    itemCount: movies.length + series.length,
                    itemBuilder: (context, index) {
                      if (index < movies.length) {
                        final item = movies[index];
                        return SamplePosterCard(
                          imageUrl: item.posterUrl,
                          title: item.title,
                          subtitle: _movieCardSubtitle(item),
                          topRightAction: _FilmMoreButton(
                            item: item,
                            overlayCircle: true,
                          ),
                          onTap: () => context.push(movieDetailRoute(item)),
                          onPlay: () => context.push(moviePlayRoute(item.id)),
                        );
                      }
                      final entry = series[index - movies.length];
                      final seriesTypeLabel =
                          entry.seriesType.toUpperCase() == 'ANIME'
                              ? l10n.videoSectionAnime
                              : l10n.videoSectionSeries;
                      return SamplePosterCard(
                        imageUrl: entry.posterUrl,
                        title: entry.title,
                        subtitle: entry.year,
                        badge: SampleSeriesBadge(label: seriesTypeLabel),
                        topRightAction: _SeriesMoreButton(
                          series: entry,
                          typeLabel: seriesTypeLabel,
                          subtitle: _seriesSubtitle(context, entry),
                          overlayCircle: true,
                        ),
                        onTap:
                            () =>
                                context.push(movieSeriesDetailRoute(entry.id)),
                        onPlay:
                            () =>
                                context.push(movieSeriesDetailRoute(entry.id)),
                      );
                    },
                  );
                },
              )
              : ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
                children: [
                  for (final item in movies)
                    SampleFilmRow(
                      imageUrl: item.posterUrl,
                      title: item.title,
                      subtitle: _movieCardSubtitle(item),
                      onTap: () => context.push(movieDetailRoute(item)),
                      trailing: _FilmMoreButton(item: item),
                    ),
                  for (final entry in series)
                    SampleFilmRow(
                      imageUrl: entry.posterUrl,
                      title: entry.title,
                      subtitle: _seriesSubtitle(context, entry),
                      onTap:
                          () => context.push(movieSeriesDetailRoute(entry.id)),
                      trailing: IconButton(
                        tooltip: l10n.videoMore,
                        onPressed:
                            () => unawaited(
                              showMobileActionSheet(
                                context,
                                title: entry.title,
                                subtitle: _seriesSubtitle(context, entry),
                                actions: [
                                  MobileActionItem(
                                    vector: OmniIcons.info,
                                    label:
                                        Localizations.localeOf(
                                                  context,
                                                ).languageCode ==
                                                'zh'
                                            ? '查看详情'
                                            : 'View details',
                                    onTap:
                                        () => context.push(
                                          movieSeriesDetailRoute(entry.id),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                        icon: OmniIcon(
                          icon: OmniIcons.more,
                          size: 18,
                          color: context.env.inkFaint,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
    );
  }

  String _seriesSubtitle(BuildContext context, MovieSeries series) {
    final l10n = AppLocalizations.of(context);
    final parts = <String>[
      if (series.seriesType.toUpperCase() == 'ANIME')
        l10n.videoSectionAnime
      else
        l10n.videoSectionSeries,
      if (series.year.isNotEmpty) series.year,
      if (series.rating != null && series.rating! > 0)
        '★ ${series.rating!.toStringAsFixed(1)}',
    ];
    return parts.join(' · ');
  }
}

/// 托管待看清单（Watchlist）分区（Living Glass）。
class _HostedWatchlistSection extends ConsumerStatefulWidget {
  const _HostedWatchlistSection({required this.state});

  final MovieCenterState state;

  @override
  ConsumerState<_HostedWatchlistSection> createState() =>
      _HostedWatchlistSectionState();
}

class _HostedWatchlistSectionState
    extends ConsumerState<_HostedWatchlistSection> {
  List<MovieVideoItem> _sorted(List<MovieVideoItem> source) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return List<MovieVideoItem>.from(source)
      ..sort((a, b) => (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch));
  }

  Future<void> _removeWatchlistItem(MovieVideoItem item) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(movieWatchlistProvider.notifier).toggle(item);
      if (!mounted) {
        return;
      }
      showMovieFeedback(context, l10n.desktopMoviesRemovedWatchlist);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showMovieFeedback(
        context,
        failureToast(l10n, l10n.desktopMoviesRemoveWatchlist, error),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = widget.state.searchQuery.trim().toLowerCase();
    final items = _sorted(
      ref.watch(movieWatchlistProvider).where((item) {
        if (query.isEmpty) return true;
        return item.title.toLowerCase().contains(query) ||
            (item.originalTitle ?? '').toLowerCase().contains(query) ||
            (item.overview ?? '').toLowerCase().contains(query);
      }).toList(),
    );
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
        children: [
          EnvEmptyState(
            icon: OmniIcons.bookmark,
            title: l10n.desktopMoviesEmptyWatchlistTitle,
            message: l10n.desktopMoviesEmptyWatchlistBody,
          ),
        ],
      );
    }
    if (ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final horizPad = _hostedMovieHorizPad(context);
          final gridWidth = (constraints.maxWidth - horizPad * 2).clamp(
            280.0,
            1320.0,
          );
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              horizPad,
              8,
              horizPad,
              48 + MediaQuery.paddingOf(context).bottom,
            ),
            gridDelegate: _tabletPosterGridDelegate(
              context,
              gridWidth: gridWidth,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return SamplePosterCard(
                imageUrl: item.posterUrl,
                title: item.title,
                subtitle: _movieCardSubtitle(item),
                topRightAction: _FilmMoreButton(
                  item: item,
                  overlayCircle: true,
                ),
                onTap: () => context.push(movieDetailRoute(item)),
                onPlay: () => context.push(moviePlayRoute(item.id)),
              );
            },
          );
        },
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        48 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final item in items)
          SampleFilmRow(
            imageUrl: item.posterUrl,
            title: item.title,
            subtitle: _movieCardSubtitle(item),
            onTap: () => context.push(movieDetailRoute(item)),
            trailing: IconButton(
              tooltip: l10n.videoMore,
              onPressed:
                  () => unawaited(
                    showMobileActionSheet(
                      context,
                      title: item.title,
                      subtitle: _movieCardSubtitle(item),
                      actions: [
                        MobileActionItem(
                          vector: OmniIcons.play,
                          label: l10n.videoHeroWatchNow,
                          onTap: () => context.push(moviePlayRoute(item.id)),
                        ),
                        MobileActionItem(
                          vector: OmniIcons.info,
                          label:
                              Localizations.localeOf(context).languageCode ==
                                      'zh'
                                  ? '查看详情'
                                  : 'View details',
                          onTap: () => context.push(movieDetailRoute(item)),
                        ),
                        MobileActionItem(
                          vector: OmniIcons.bookmark,
                          label: l10n.desktopMoviesRemoveWatchlist,
                          destructive: true,
                          onTap: () => unawaited(_removeWatchlistItem(item)),
                        ),
                      ],
                    ),
                  ),
              icon: OmniIcon(
                icon: OmniIcons.more,
                size: 18,
                color: context.env.inkFaint,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ),
      ],
    );
  }
}
