part of 'movie_center_page.dart';

/// 剧集/动漫分区的托管形态（自适应多列竖向海报网格）：
/// chip 行 + 收藏覆盖 + SliverGrid（手机 3 列、平板 4~5 列）；
/// 纵向滚到底触发 InfiniteScrollTrigger 无限分页，且不再与横滑切分段冲突。
class _HostedSeriesBody extends ConsumerStatefulWidget {
  const _HostedSeriesBody({required this.series, required this.anime});

  final List<MovieSeries> series;
  final bool anime;

  @override
  ConsumerState<_HostedSeriesBody> createState() => _HostedSeriesBodyState();
}

class _HostedSeriesBodyState extends ConsumerState<_HostedSeriesBody> {
  bool _favoritesOnly = false;

  int _gridColumnsForWidth(double width) {
    if (width >= 700) {
      return 5;
    }
    if (width >= 500) {
      return 4;
    }
    return 3;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final centerState = ref.watch(movieCenterControllerProvider).requireValue;
    final controller = ref.read(movieCenterControllerProvider.notifier);
    final effective =
        _favoritesOnly
            ? centerState.filteredFavoriteSeries(anime: widget.anime)
            : widget.series;
    final paging =
        widget.anime
            ? centerState.animeSeriesPaging
            : centerState.tvSeriesPaging;
    return InfiniteScrollTrigger(
      enabled:
          (_favoritesOnly
              ? (centerState.favoriteSeriesPaging.hasMore &&
                  !centerState.favoriteSeriesPaging.isLoadingMore)
              : (paging.hasMore && !paging.isLoadingMore)),
      onLoadMore:
          _favoritesOnly
              ? controller.loadMoreFavoriteSeries
              : () => controller.loadMoreSeries(anime: widget.anime),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
            sliver: SliverToBoxAdapter(
              child: MovieRedesignMobileChips(
                sortBy: centerState.sortBy,
                onSortBy: controller.setSort,
                favoritesOnly: _favoritesOnly,
                onFavoritesOnly: (value) {
                  setState(() => _favoritesOnly = value);
                  if (value) {
                    unawaited(controller.ensureFavoritesLoaded());
                  }
                },
                filter: centerState.filter,
                onFilter: controller.setFilter,
              ),
            ),
          ),
          if (effective.isEmpty)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child: EnvEmptyState(
                  icon: OmniIcons.film,
                  title: l10n.videoNoMediaItems,
                  message:
                      _favoritesOnly
                          ? l10n.videoRedesignNoFavoritesHint
                          : centerState.searchQuery.trim().isNotEmpty
                          ? l10n.videoSearchNoHitsLoadMore
                          : l10n.videoRedesignAdjustFilters,
                ),
              ),
            )
          else
            SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = _gridColumnsForWidth(
                  constraints.crossAxisExtent,
                );
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.54,
                    ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final item = effective[index];
                      return _HostedSeriesPosterTile(
                        series: item,
                        anime: widget.anime,
                        onTap:
                            () => context.push(movieSeriesDetailRoute(item.id)),
                      );
                    }, childCount: effective.length),
                  ),
                );
              },
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: Text(
                  l10n.videoSeriesLoadedCount(
                    effective.length,
                    paging.total > 0 ? paging.total : effective.length,
                  ),
                  style: TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.bodySmall,
                  ),
                ),
              ),
            ),
          ),
          if (!_favoritesOnly && paging.hasMore)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: TextButton(
                    // 加载中同样渲染按钮但禁用：静态可点区域，不加第二个转圈。
                    onPressed:
                        paging.isLoadingMore
                            ? null
                            : () =>
                                controller.loadMoreSeries(anime: widget.anime),
                    child: Text(l10n.videoSeriesLoadMore),
                  ),
                ),
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 48)),
        ],
      ),
    );
  }
}

class _HostedSeriesPosterTile extends StatelessWidget {
  const _HostedSeriesPosterTile({
    required this.series,
    required this.anime,
    required this.onTap,
  });

  final MovieSeries series;
  final bool anime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final subtitle = series.firstAirDate?.year.toString() ?? series.year;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'movie-poster-${series.id}',
                    child: MoviePosterImage(
                      imageUrl: series.posterUrl,
                      cacheKey: 'movie-series-poster:${series.id}',
                      cacheWidth: MoviePosterImage.decodeWidth(
                        context,
                        160,
                        cap: 420,
                      ),
                      fallback: ColoredBox(
                        color: env.surfaceRaised,
                        child: Icon(
                          Icons.tv_outlined,
                          size: 26,
                          color: env.inkMuted,
                        ),
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.42),
                        ],
                        stops: const [0.45, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: SampleSeriesBadge(
                      label:
                          anime
                              ? l10n.videoSectionAnime
                              : l10n.videoSectionSeries,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            series.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.bodySmall,
              fontWeight: FontWeight.w600,
              color: env.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.labelNano,
              color: env.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
