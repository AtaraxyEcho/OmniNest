part of 'desktop_movies_page.dart';

/// E-06：使用 `SliverLayoutBuilder` + `SliverGrid.builder` 恢复视口懒加载虚拟化。
class _PosterSliverGrid extends StatelessWidget {
  const _PosterSliverGrid({required this.items});

  final List<MovieVideoItem> items;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _posterGridColumns(
          context,
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 22,
              mainAxisSpacing: 22,
              childAspectRatio: 2 / 3,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) => DesktopStagger(
                  index: index < 12 ? index : 0,
                  child: _PosterCard(item: items[index]),
                ),
          ),
        );
      },
    );
  }
}

class _SeriesSliverGrid extends StatelessWidget {
  const _SeriesSliverGrid({required this.items});

  final List<MovieSeries> items;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _posterGridColumns(
          context,
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 22,
              mainAxisSpacing: 22,
              childAspectRatio: 2 / 3,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) => DesktopStagger(
                  index: index < 12 ? index : 0,
                  child: _SeriesPoster(series: items[index]),
                ),
          ),
        );
      },
    );
  }
}

class _HistorySliverGrid extends StatelessWidget {
  const _HistorySliverGrid({required this.entries});

  final List<MovieWatchHistory> entries;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _posterGridColumns(
          context,
          constraints.crossAxisExtent,
        );
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 22,
              mainAxisSpacing: 22,
              childAspectRatio: 2 / 3,
            ),
            itemCount: entries.length,
            itemBuilder:
                (context, index) => DesktopStagger(
                  index: index < 12 ? index : 0,
                  child: _HistoryPoster(entry: entries[index]),
                ),
          ),
        );
      },
    );
  }
}

/// 构造桌面影院 Hero 横幅条目：优先精选带背景图条目，缺电影时回退已扫描系列，避免纯剧集库误显空态。
List<MovieVideoItem> _buildDesktopHeroItems({
  required List<MovieVideoItem> recentItems,
  required List<MovieVideoItem> movies,
  required List<MovieSeries> series,
  required List<MovieSeries> anime,
}) {
  final featured =
      recentItems.where((item) => item.backdropUrl != null).take(3).toList();
  if (featured.isNotEmpty) {
    return featured;
  }
  if (movies.isNotEmpty) {
    return movies.take(3).toList();
  }
  final allSeries = [...series, ...anime];
  allSeries.sort((a, b) {
    final aHasArt = (a.backdropUrl ?? a.posterUrl) != null ? 1 : 0;
    final bHasArt = (b.backdropUrl ?? b.posterUrl) != null ? 1 : 0;
    return bHasArt.compareTo(aHasArt);
  });
  return [
    for (final s in allSeries.take(3))
      MovieVideoItem(
        id: '',
        fileNodeId: '',
        mediaType: 'EPISODE',
        title: s.title,
        originalTitle: s.originalTitle,
        releaseDate: s.firstAirDate,
        overview: s.overview,
        backdropUrl: s.backdropUrl ?? s.posterUrl,
        posterUrl: s.posterUrl,
        rating: s.rating,
        genres: s.genres,
        seriesId: s.id,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: const {},
      ),
  ];
}

/// 桌面切栏或首屏进入需按需加载的分页数据时静默触发对应分区加载。
void _ensureDesktopMoviesTabData(WidgetRef ref, DesktopMoviesTab tab) {
  final notifier = ref.read(movieCenterControllerProvider.notifier);
  switch (tab) {
    case DesktopMoviesTab.favorites:
      unawaited(notifier.ensureSectionLoaded(MovieSection.favorites));
    case DesktopMoviesTab.history:
      unawaited(notifier.ensureSectionLoaded(MovieSection.history));
    case DesktopMoviesTab.series:
      unawaited(notifier.ensureSectionLoaded(MovieSection.tvShows));
    case DesktopMoviesTab.anime:
      unawaited(notifier.ensureSectionLoaded(MovieSection.anime));
    case DesktopMoviesTab.forYou:
    case DesktopMoviesTab.movies:
    case DesktopMoviesTab.continueWatching:
    case DesktopMoviesTab.watchlist:
      break;
  }
}

bool _isDesktopMoviesTabLoading(
  MovieCenterState? center,
  DesktopMoviesTab tab,
) {
  if (center == null) return false;
  return switch (tab) {
    DesktopMoviesTab.favorites => center.loadingSections.contains(
      MovieSection.favorites,
    ),
    DesktopMoviesTab.history => center.loadingSections.contains(
      MovieSection.history,
    ),
    DesktopMoviesTab.series => center.loadingSections.contains(
      MovieSection.tvShows,
    ),
    DesktopMoviesTab.anime => center.loadingSections.contains(
      MovieSection.anime,
    ),
    _ => false,
  };
}

/// 接近桌面影库底部时为当前可分页标签触发下一页拉取。
void _handleDesktopMoviesScroll(
  WidgetRef ref,
  ScrollController scroll,
  DesktopMoviesTab tab,
) {
  if (!scroll.hasClients) return;
  final position = scroll.position;
  if (position.maxScrollExtent <= 0 ||
      position.pixels < position.maxScrollExtent - 320) {
    return;
  }
  final notifier = ref.read(movieCenterControllerProvider.notifier);
  switch (tab) {
    case DesktopMoviesTab.movies:
      unawaited(notifier.loadMoreMovies());
    case DesktopMoviesTab.series:
      unawaited(notifier.loadMoreSeries(anime: false));
    case DesktopMoviesTab.anime:
      unawaited(notifier.loadMoreSeries(anime: true));
    case DesktopMoviesTab.history:
      unawaited(notifier.loadMoreHistory());
    case DesktopMoviesTab.favorites:
      unawaited(notifier.loadMoreFavorites());
      unawaited(notifier.loadMoreFavoriteSeries());
    case DesktopMoviesTab.forYou:
    case DesktopMoviesTab.continueWatching:
    case DesktopMoviesTab.watchlist:
      break;
  }
}

/// 分档空态（样例 `Movies.tsx:83` 的 `Empty size="lg"`）。
class _MoviesEmpty extends StatelessWidget {
  const _MoviesEmpty({required this.tab});

  final DesktopMoviesTab tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final l10nIcons = switch (tab) {
      DesktopMoviesTab.favorites => DesktopIcons.heart,
      DesktopMoviesTab.watchlist => DesktopIcons.plus,
      DesktopMoviesTab.history ||
      DesktopMoviesTab.continueWatching => DesktopIcons.history,
      DesktopMoviesTab.anime => DesktopIcons.sparkle,
      _ => DesktopIcons.film,
    };
    final title = switch (tab) {
      DesktopMoviesTab.favorites => l10n.desktopMoviesEmptyFavoritesTitle,
      DesktopMoviesTab.watchlist => l10n.desktopMoviesEmptyWatchlistTitle,
      DesktopMoviesTab.series => l10n.desktopMoviesEmptySeriesTitle,
      DesktopMoviesTab.anime => l10n.desktopMoviesEmptyAnimeTitle,
      DesktopMoviesTab.history ||
      DesktopMoviesTab.continueWatching => l10n.desktopMoviesEmptyHistoryTitle,
      _ => l10n.libraryNoMovies,
    };
    final body = switch (tab) {
      DesktopMoviesTab.favorites => l10n.desktopMoviesEmptyFavoritesBody,
      DesktopMoviesTab.watchlist => l10n.desktopMoviesEmptyWatchlistBody,
      DesktopMoviesTab.series => l10n.desktopMoviesEmptySeriesBody,
      DesktopMoviesTab.anime => l10n.desktopMoviesEmptyAnimeBody,
      DesktopMoviesTab.history ||
      DesktopMoviesTab.continueWatching => l10n.desktopMoviesEmptyHistoryBody,
      _ => l10n.desktopMoviesEmptyLibraryBody,
    };
    return DesktopEmpty(
      icon: l10nIcons,
      message: title,
      description: body,
      large: true,
    );
  }
}

enum _MoviesSort { recent, rating, year }

class _Head extends StatelessWidget {
  const _Head({
    required this.tab,
    required this.onChanged,
    required this.importAction,
    required this.subtitle,
  });

  final DesktopMoviesTab tab;
  final ValueChanged<DesktopMoviesTab> onChanged;
  final Widget importAction;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopPageHead(
      eyebrow: subtitle.toUpperCase(),
      title: l10n.moduleMoviesTitle,
      sticky: true,
      actionsRightAlignedWhenWrapped: true,
      actions: [
        importAction,
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DesktopSeg<DesktopMoviesTab>(
              options: desktopMoviesSegTabs,
              value: tab,
              labelOf:
                  (value) => switch (value) {
                    DesktopMoviesTab.forYou => l10n.desktopForYou,
                    DesktopMoviesTab.movies => l10n.videoSectionFilms,
                    DesktopMoviesTab.series => l10n.videoSectionSeries,
                    DesktopMoviesTab.anime => l10n.videoSectionAnime,
                    DesktopMoviesTab.favorites => l10n.photosTabFavorites,
                    DesktopMoviesTab.watchlist => l10n.desktopWatchlist,
                    DesktopMoviesTab.history => l10n.desktopHistory,
                    DesktopMoviesTab.continueWatching => l10n.desktopForYou,
                  },
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
