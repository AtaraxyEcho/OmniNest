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
              builder: (context, _) {
                final isTablet = ResponsiveBreakpoints.isTabletViewport(
                  MediaQuery.sizeOf(context),
                );
                final typeLabel =
                    widget.anime
                        ? l10n.videoSectionAnime
                        : l10n.videoSectionSeries;
                if (isTablet) {
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 176,
                            mainAxisSpacing: 18,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.56,
                          ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = effective[index];
                        return SamplePosterCard(
                          imageUrl: item.posterUrl,
                          title: item.title,
                          subtitle: item.year,
                          badge: SampleSeriesBadge(label: typeLabel),
                          onTap:
                              () =>
                                  context.push(movieSeriesDetailRoute(item.id)),
                          onPlay:
                              () =>
                                  context.push(movieSeriesDetailRoute(item.id)),
                        );
                      }, childCount: effective.length),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  sliver: SliverList.separated(
                    itemCount: effective.length,
                    separatorBuilder: (_, _) => const SizedBox.shrink(),
                    itemBuilder: (context, index) {
                      final item = effective[index];
                      final parts = <String>[
                        typeLabel,
                        if (item.year.isNotEmpty) item.year,
                        if (item.rating != null && item.rating! > 0)
                          '★ ${item.rating!.toStringAsFixed(1)}',
                      ];
                      return SampleFilmRow(
                        imageUrl: item.posterUrl,
                        title: item.title,
                        subtitle: parts.join(' · '),
                        onTap:
                            () => context.push(movieSeriesDetailRoute(item.id)),
                        trailing: IconButton(
                          tooltip: l10n.videoMore,
                          onPressed:
                              () => unawaited(
                                showMobileActionSheet(
                                  context,
                                  eyebrow: typeLabel,
                                  title: item.title,
                                  subtitle: parts.join(' · '),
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
                                            movieSeriesDetailRoute(item.id),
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
                      );
                    },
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
