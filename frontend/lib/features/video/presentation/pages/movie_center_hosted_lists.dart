part of 'movie_center_page.dart';

/// 托管收藏分区（Living Glass）：排序 + 影片/系列统一行表。
class _HostedFavoritesSection extends ConsumerStatefulWidget {
  const _HostedFavoritesSection({required this.state});

  final MovieCenterState state;

  @override
  ConsumerState<_HostedFavoritesSection> createState() =>
      _HostedFavoritesSectionState();
}

class _HostedFavoritesSectionState
    extends ConsumerState<_HostedFavoritesSection> {
  MovieSortBy _sortBy = MovieSortBy.dateAdded;

  List<MovieVideoItem> _sortedMovies(List<MovieVideoItem> items) {
    final list = List<MovieVideoItem>.from(items);
    switch (_sortBy) {
      case MovieSortBy.dateAdded:
        list.sort((a, b) {
          final ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
      case MovieSortBy.rating:
        list.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      case MovieSortBy.releaseDate:
        list.sort((a, b) {
          final ad = a.releaseDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.releaseDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
      case MovieSortBy.title:
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }
    return list;
  }

  List<MovieSeries> _sortedSeries(List<MovieSeries> items) {
    final list = List<MovieSeries>.from(items);
    switch (_sortBy) {
      case MovieSortBy.dateAdded:
        list.sort((a, b) {
          final ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
      case MovieSortBy.rating:
        list.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      case MovieSortBy.releaseDate:
        list.sort((a, b) {
          final ad = a.firstAirDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.firstAirDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
      case MovieSortBy.title:
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }
    return list;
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
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
        children: [
          MobileEnvSectionHeader(
            title: l10n.videoSectionFavorites,
            eyebrow: l10n.videoFavoritesSubtitle,
          ),
          if (totalCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HostedSortStrip(
                sortBy: _sortBy,
                onChanged: (value) => setState(() => _sortBy = value),
              ),
            ),
          if (totalCount == 0)
            EnvEmptyState(
              icon: OmniIcons.film,
              title: l10n.videoRedesignNoFavorites,
              message: l10n.videoRedesignNoFavoritesHint,
            )
          else ...[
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
                onTap: () => context.push(movieSeriesDetailRoute(entry.id)),
                trailing: IconButton(
                  tooltip: l10n.videoMore,
                  onPressed:
                      () => context.push(movieSeriesDetailRoute(entry.id)),
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    size: 18,
                    color: context.env.inkFaint,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
          ],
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
  MovieSortBy _sortBy = MovieSortBy.dateAdded;

  List<MovieVideoItem> _sorted(List<MovieVideoItem> source) {
    final items = List<MovieVideoItem>.from(source);
    switch (_sortBy) {
      case MovieSortBy.dateAdded:
        items.sort((a, b) {
          final ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
      case MovieSortBy.rating:
        items.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
      case MovieSortBy.releaseDate:
        items.sort((a, b) {
          final ad = a.releaseDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.releaseDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
      case MovieSortBy.title:
        items.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
    }
    return items;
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
      children: [
        MobileEnvSectionHeader(
          title: l10n.desktopMoviesWatchlist,
          eyebrow: l10n.desktopWatchlist,
        ),
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _HostedSortStrip(
              sortBy: _sortBy,
              onChanged: (value) => setState(() => _sortBy = value),
            ),
          ),
        if (items.isEmpty)
          EnvEmptyState(
            icon: OmniIcons.bookmark,
            title: l10n.desktopMoviesEmptyWatchlistTitle,
            message: l10n.desktopMoviesEmptyWatchlistBody,
          )
        else
          for (final item in items)
            SampleFilmRow(
              imageUrl: item.posterUrl,
              title: item.title,
              subtitle: _movieCardSubtitle(item),
              onTap: () => context.push(movieDetailRoute(item)),
              trailing: MobileEnvInlineIconButton(
                tooltip: l10n.desktopMoviesRemoveWatchlist,
                icon: Icons.close,
                onTap: () => unawaited(_removeWatchlistItem(item)),
              ),
            ),
      ],
    );
  }
}

/// 与桌面对齐的 4 档排序胶囊条（最近 / 评分 / 年份 / 标题）。
class _HostedSortStrip extends StatelessWidget {
  const _HostedSortStrip({required this.sortBy, required this.onChanged});

  final MovieSortBy sortBy;
  final ValueChanged<MovieSortBy> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = <(MovieSortBy, String)>[
      (MovieSortBy.dateAdded, l10n.videoMobileSortRecent),
      (MovieSortBy.rating, l10n.videoRating),
      (MovieSortBy.releaseDate, l10n.videoYear),
      (MovieSortBy.title, l10n.videoSortTitle),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < options.length; index++) ...[
            if (index > 0) const SizedBox(width: 7),
            _SortChip(
              label: options[index].$2,
              selected: sortBy == options[index].$1,
              onTap: () => onChanged(options[index].$1),
            ),
          ],
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final accent = env.accentInk;
    return Material(
      color: selected ? accent.withValues(alpha: 0.10) : env.surfaceTint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(
          color: selected ? accent.withValues(alpha: 0.38) : env.line09,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              height: 1.2,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? env.ink : env.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}
