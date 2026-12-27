part of 'movie_center_page.dart';

class _SeriesGridSection extends ConsumerWidget {
  const _SeriesGridSection({
    required this.title,
    required this.subtitleEn,
    required this.subtitle,
    required this.series,
    required this.anime,
  });

  final String title;
  final String subtitleEn;
  final String subtitle;
  final List<MovieSeries> series;

  /// 动漫分区标记：滚动加载取对应分页状态。
  final bool anime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 托管态走移动形态（chip 行 + 收藏本地覆盖），桌面路径零变化。
    if (MobileShellScope.isHosted(context)) {
      return _HostedSeriesBody(series: series, anime: anime);
    }
    final l10n = AppLocalizations.of(context);
    final centerState = ref.watch(movieCenterControllerProvider).requireValue;
    final controller = ref.read(movieCenterControllerProvider.notifier);
    final filters = [
      MovieRedesignChip(value: 'all', label: l10n.videoRedesignFilterAll),
      MovieRedesignChip(
        value: 'matched',
        label: l10n.videoRedesignFilterMatched,
      ),
      MovieRedesignChip(
        value: 'pending',
        label: l10n.videoRedesignFilterPending,
      ),
      MovieRedesignChip(value: 'failed', label: l10n.videoRedesignFilterFailed),
    ];
    final sorts = [
      MovieRedesignChip(value: 'dateAdded', label: l10n.videoSortDateAdded),
      MovieRedesignChip(value: 'rating', label: l10n.videoRating),
      MovieRedesignChip(value: 'releaseDate', label: l10n.videoYear),
      MovieRedesignChip(value: 'title', label: l10n.videoSortTitle),
    ];
    final paging =
        anime ? centerState.animeSeriesPaging : centerState.tvSeriesPaging;
    return InfiniteScrollTrigger(
      enabled: paging.hasMore && !paging.isLoadingMore,
      onLoadMore: () => controller.loadMoreSeries(anime: anime),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 16),
            sliver: SliverToBoxAdapter(
              child: MovieRedesignSectionHeader(
                title: title,
                subtitleEn: subtitleEn,
                count: series.isEmpty ? null : series.length,
                subtitle: subtitle,
              ),
            ),
          ),
          if (centerState.continueWatching.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child: _sharedContinueStrip(context, ref, centerState),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 16),
            sliver: SliverToBoxAdapter(
              child: MovieRedesignFilterSortBar(
                filters: filters,
                filterValue: centerState.filter.name,
                onFilter: (value) {
                  controller.setFilter(
                    MovieLibraryFilter.values.firstWhere(
                      (f) => f.name == value,
                    ),
                  );
                },
                sorts: sorts,
                sortValue: centerState.sortBy.name,
                onSort: (value) {
                  controller.setSort(
                    MovieSortBy.values.firstWhere((s) => s.name == value),
                  );
                },
              ),
            ),
          ),
          if (series.isEmpty)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child: MovieRedesignEmptyState(
                  icon: Icons.tv_outlined,
                  title: l10n.videoNoMediaItems,
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: MovieRedesignPosterSliverGrid(
                items: [
                  for (final item in series)
                    _seriesCard(context, centerState, item),
                ],
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 48)),
        ],
      ),
    );
  }
}

/// 最近添加分区。
class _RecentSection extends ConsumerWidget {
  const _RecentSection({required this.state});

  final MovieCenterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 16),
          sliver: SliverToBoxAdapter(
            child: MovieRedesignSectionHeader(
              title: l10n.videoSectionRecent,
              subtitleEn: l10n.videoRedesignSubRecent,
              count:
                  state.recentItems.isEmpty ? null : state.recentItems.length,
              subtitle: l10n.videoRecentSubtitle,
            ),
          ),
        ),
        if (state.recentItems.isEmpty)
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverToBoxAdapter(
              child: MovieRedesignEmptyState(
                icon: Icons.new_releases_outlined,
                title: l10n.videoNoMediaItems,
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: MovieRedesignPosterSliverGrid(
              items: [
                for (final item in state.recentItems)
                  _movieCard(context, ref, item),
              ],
            ),
          ),
        const SliverPadding(padding: EdgeInsets.only(bottom: 48)),
      ],
    );
  }
}

/// 取 hero 项自身的影片条目：For-you 不保证已加载影片分页，因此在已加载的
/// 影片列表与最近添加中按 id 查；两处都没有时返回 null，元数据行不渲染。
MovieVideoItem? _heroSourceMovie(MovieCenterState state, String id) {
  for (final source in <List<MovieVideoItem>>[
    state.movies,
    state.recentItems,
  ]) {
    final match = source.where((item) => item.id == id).firstOrNull;
    if (match != null) {
      return match;
    }
  }
  return null;
}

/// hero 眉标：有续播进度时显示进度与剩余时长，无进度时显示样例的精选标注。
String _heroEyebrowLabel(AppLocalizations l10n, MovieContinueWatching? item) {
  if (item == null) {
    return '${l10n.videoHeroFeatured.toUpperCase()} · '
        '${l10n.videoHeroMovie.toUpperCase()}';
  }
  final progress = item.progressPercent.clamp(0.0, 100.0).round();
  final remainingMinutes =
      (item.durationSeconds - item.positionSeconds).clamp(
        0,
        item.durationSeconds,
      ) ~/
      60;
  return '${l10n.videoSectionContinueWatching.toUpperCase()} · $progress% · '
      '${l10n.videoHeroMinutesLeft(remainingMinutes)}';
}

/// 续播项的分集标注；优先从已加载剧集列表补充首播年与类型，否则回落到分集号。
String? _heroMetaLine(
  MovieCenterState state,
  MovieContinueWatching? continueItem,
  MovieVideoItem? heroMovie,
) {
  final movieMeta = heroMovie == null ? '' : _movieCardSubtitle(heroMovie);
  if (movieMeta.isNotEmpty) {
    return movieMeta;
  }
  final seriesId = continueItem?.seriesId ?? heroMovie?.seriesId;
  if (seriesId != null && seriesId.isNotEmpty) {
    final series =
        [
          ...state.animeSeries,
          ...state.tvSeries,
        ].where((s) => s.id == seriesId).firstOrNull;
    final parts = <String>[
      if (series?.firstAirDate != null) '${series!.firstAirDate!.year}',
      if (series != null && series.genres.isNotEmpty)
        series.genres.take(2).join(' · '),
      if (_heroEpisodeLabel(continueItem) case final ep?) ep,
    ];
    if (parts.isNotEmpty) {
      return parts.join(' · ');
    }
  }
  return _heroEpisodeLabel(continueItem);
}

/// 续播项的分集标注；元数据未入库时用它代替影片摘要行。
String? _heroEpisodeLabel(MovieContinueWatching? item) {
  final seriesId = item?.seriesId;
  if (item == null || seriesId == null || seriesId.isEmpty) {
    return null;
  }
  final season = item.seasonNumber;
  final episode = item.episodeNumber;
  if (season == null || episode == null) {
    return null;
  }
  return 'S$season E$episode';
}

/// 继续观看分区：2/4 列进度卡片。
class _ContinueSection extends ConsumerWidget {
  const _ContinueSection({required this.state});

  final MovieCenterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // 托管态即移动四段中的 For you：影院 hero（精选位）+ 续播横条。
    if (MobileShellScope.isHosted(context)) {
      final continueItem = state.continueWatching.firstOrNull;
      // 样例 cinema-hero 是精选位，不因无续播记录而整块消失：无续播时退到
      // 最近添加首项。元数据与徽标一律绑 hero 项自身，否则会出现
      // 「A 的标题配 B 的评分」。
      final heroMovie =
          continueItem == null
              ? state.recentItems.firstOrNull
              : _heroSourceMovie(state, continueItem.id);
      final heroId = continueItem?.id ?? heroMovie?.id;
      final mediaSize = MediaQuery.sizeOf(context);
      final isTablet = mediaSize.shortestSide >= 700;
      // 对齐原型 tablet.css:17-46：仅平板横屏采用 1.75fr : 1fr 左右分栏，
      // 平板竖屏保持上方 Hero + 下方 3 列续播栅格，避免竖屏左右互挤。
      final isTabletLandscapeStage =
          isTablet && mediaSize.width > mediaSize.height;
      final isTabletPortraitStage = isTablet && !isTabletLandscapeStage;
      final double horizPad =
          isTablet ? TabletV2Tokens.gutterFor(mediaSize.width) : 20.0;
      final sideContinueItems =
          state.continueWatching.where((e) => e.id != heroId).take(4).toList();
      final portraitContinueItems =
          state.continueWatching.where((e) => e.id != heroId).take(4).toList();
      final showTabletSplitStage =
          isTabletLandscapeStage &&
          heroId != null &&
          sideContinueItems.isNotEmpty;
      final heroWidget =
          heroId == null
              ? null
              : MovieMobileCinemaHero(
                title: continueItem?.title ?? heroMovie!.title,
                posterUrl: continueItem?.posterUrl ?? heroMovie?.posterUrl,
                eyebrow: _heroEyebrowLabel(l10n, continueItem),
                primaryLabel:
                    continueItem == null
                        ? l10n.videoHeroWatchNow
                        : l10n.videoHeroResume,
                metaLine: _heroMetaLine(state, continueItem, heroMovie),
                badgeText: _movieBadgeText(heroMovie),
                progress:
                    continueItem != null && continueItem.progressPercent > 0
                        ? continueItem.progressPercent / 100
                        : null,
                onPlay: () => unawaited(context.push(moviePlayRoute(heroId))),
                onInfo:
                    () => unawaited(
                      context.push(
                        movieDetailRouteFromIds(
                          videoItemId: heroId,
                          seriesId:
                              continueItem?.seriesId ?? heroMovie?.seriesId,
                        ),
                      ),
                    ),
              );
      final searchQuery = state.searchQuery.trim();
      if (searchQuery.isNotEmpty) {
        final matchedMovies = state.filteredMovies;
        final matchedSeries = state.filteredSeries;
        final matchedAnime = state.filteredAnimeSeries;
        final hasAnyMatch =
            matchedMovies.isNotEmpty ||
            matchedSeries.isNotEmpty ||
            matchedAnime.isNotEmpty;
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            if (!hasAnyMatch)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizPad, 24, horizPad, 24),
                sliver: SliverToBoxAdapter(
                  child: EnvEmptyState(
                    icon: OmniIcons.search,
                    title: l10n.videoNoMediaItems,
                    message: l10n.videoRedesignNoHistoryHint,
                  ),
                ),
              ),
            if (matchedMovies.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizPad, 4, 0, 24),
                sliver: SliverToBoxAdapter(
                  child: _hostedCategoryPosterRail(
                    context,
                    eyebrow: l10n.videoRedesignSubMovies,
                    title: l10n.videoSectionFilms,
                    actionLabel: l10n.portalMobileViewAll,
                    headerRightPadding: horizPad,
                    onSeeAll:
                        () => ref
                            .read(movieCenterControllerProvider.notifier)
                            .selectSection(MovieSection.movies),
                    cards: [
                      for (final item in matchedMovies.take(12))
                        SamplePosterCard(
                          imageUrl: item.posterUrl,
                          title: item.title,
                          subtitle: _movieCardSubtitle(item),
                          onTap: () => context.push(movieDetailRoute(item)),
                          onPlay: () => context.push(moviePlayRoute(item.id)),
                        ),
                    ],
                  ),
                ),
              ),
            if (matchedSeries.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizPad, 0, 0, 24),
                sliver: SliverToBoxAdapter(
                  child: _hostedCategoryPosterRail(
                    context,
                    eyebrow: l10n.videoRedesignSubTvShows,
                    title: l10n.videoSectionSeries,
                    actionLabel: l10n.portalMobileViewAll,
                    headerRightPadding: horizPad,
                    onSeeAll:
                        () => ref
                            .read(movieCenterControllerProvider.notifier)
                            .selectSection(MovieSection.tvShows),
                    cards: [
                      for (final entry in matchedSeries.take(12))
                        SamplePosterCard(
                          imageUrl: entry.posterUrl,
                          title: entry.title,
                          subtitle: entry.year,
                          badge: SampleSeriesBadge(
                            label: l10n.videoSectionSeries,
                          ),
                          onTap:
                              () => context.push(
                                movieSeriesDetailRoute(entry.id),
                              ),
                          onPlay:
                              () => context.push(
                                movieSeriesDetailRoute(entry.id),
                              ),
                        ),
                    ],
                  ),
                ),
              ),
            if (matchedAnime.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizPad, 0, 0, 24),
                sliver: SliverToBoxAdapter(
                  child: _hostedCategoryPosterRail(
                    context,
                    eyebrow: l10n.videoRedesignSubAnime,
                    title: l10n.videoSectionAnime,
                    actionLabel: l10n.portalMobileViewAll,
                    headerRightPadding: horizPad,
                    onSeeAll:
                        () => ref
                            .read(movieCenterControllerProvider.notifier)
                            .selectSection(MovieSection.anime),
                    cards: [
                      for (final entry in matchedAnime.take(12))
                        SamplePosterCard(
                          imageUrl: entry.posterUrl,
                          title: entry.title,
                          subtitle: entry.year,
                          badge: SampleSeriesBadge(
                            label: l10n.videoSectionAnime,
                          ),
                          onTap:
                              () => context.push(
                                movieSeriesDetailRoute(entry.id),
                              ),
                          onPlay:
                              () => context.push(
                                movieSeriesDetailRoute(entry.id),
                              ),
                        ),
                    ],
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 24,
              ),
            ),
          ],
        );
      }
      return CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          if (showTabletSplitStage && heroWidget != null)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(horizPad, 0, horizPad, 22),
              sliver: SliverToBoxAdapter(
                child: Builder(
                  builder: (context) {
                    final accent = ref.watch(
                      desktopAppearanceProvider.select((value) => value.accent),
                    );
                    final tb = TabletV2Tokens.of(context, accent: accent);
                    final isLightGlass =
                        tb.isLight &&
                        (!tb.isSolid ||
                            BackdropVisualScope.of(context).isCustomBackdrop);
                    final noBlur =
                        tb.isSolid || LowPerfScope.disablesBlur(context);
                    final sideList = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.videoSectionContinueWatching.toUpperCase(),
                              style: TextStyle(
                                color:
                                    isLightGlass
                                        ? tb.panelMuted
                                        : tb.canvasMuted,
                                fontSize: AppTypography.labelMicro,
                                letterSpacing: 1.3,
                                fontWeight: FontWeight.w600,
                                shadows: isLightGlass ? null : tb.canvasShadows,
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap:
                                  () => ref
                                      .read(
                                        movieCenterControllerProvider.notifier,
                                      )
                                      .selectSection(MovieSection.history),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Text(
                                  l10n.portalMobileViewAll,
                                  style: TextStyle(
                                    color:
                                        isLightGlass
                                            ? tb.panelInk2
                                            : tb.canvasInk2,
                                    fontSize: AppTypography.bodySmall,
                                    shadows:
                                        isLightGlass ? null : tb.canvasShadows,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (var i = 0; i < sideContinueItems.length; i++)
                          _TabletSideContinueTile(
                            item: sideContinueItems[i],
                            tokens: tb,
                            insideCrystalCard: isLightGlass,
                            showBottomBorder: i + 1 < sideContinueItems.length,
                          ),
                      ],
                    );

                    // 对齐原型 tablet-v2.css:1505-1589：Light Glass 用日光晶体面板护底，
                    // Dark Glass / Solid 保持无框细线列。
                    final Widget sidePanel =
                        isLightGlass
                            ? ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child:
                                  noBlur
                                      ? Container(
                                        padding: const EdgeInsets.fromLTRB(
                                          18,
                                          14,
                                          18,
                                          8,
                                        ),
                                        decoration: tb.panelDecoration(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          dense: true,
                                        ),
                                        child: sideList,
                                      )
                                      : MobileEnvBlur(
                                        sigma: tb.blurSigma,
                                        saturation: tb.blurSaturation,
                                        child: Container(
                                          padding: const EdgeInsets.fromLTRB(
                                            18,
                                            14,
                                            18,
                                            8,
                                          ),
                                          decoration: tb.panelDecoration(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            dense: true,
                                          ),
                                          child: sideList,
                                        ),
                                      ),
                            )
                            : sideList;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 原型 tablet-v2.css:1476-1484：1.7fr : 1fr 影院舞台 + 侧边发丝线续播列。
                        Expanded(flex: 17, child: heroWidget),
                        const SizedBox(width: 26),
                        Expanded(flex: 10, child: sidePanel),
                      ],
                    );
                  },
                ),
              ),
            )
          else ...[
            if (heroWidget != null)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizPad, 0, horizPad, 26),
                sliver: SliverToBoxAdapter(child: heroWidget),
              ),
            if (isTabletPortraitStage && portraitContinueItems.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizPad, 0, horizPad, 26),
                sliver: SliverToBoxAdapter(
                  child: Builder(
                    builder: (context) {
                      final tb = TabletV2Tokens.of(context);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                l10n.videoSectionContinueWatching.toUpperCase(),
                                style: TextStyle(
                                  color: tb.canvasMuted,
                                  fontSize: AppTypography.labelMicro,
                                  letterSpacing: 1.3,
                                  fontWeight: FontWeight.w600,
                                  shadows: tb.canvasShadows,
                                ),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap:
                                    () => ref
                                        .read(
                                          movieCenterControllerProvider
                                              .notifier,
                                        )
                                        .selectSection(MovieSection.history),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 2,
                                  ),
                                  child: Text(
                                    l10n.portalMobileViewAll,
                                    style: TextStyle(
                                      color: tb.canvasInk2,
                                      fontSize: AppTypography.bodySmall,
                                      shadows: tb.canvasShadows,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, gridConstraints) {
                              final textScale = MediaQuery.textScalerOf(
                                context,
                              ).scale(1.0).clamp(1.0, 1.6);
                              const cols = 4;
                              final tileW =
                                  (gridConstraints.maxWidth -
                                      14.0 * (cols - 1)) /
                                  cols;
                              final tileH =
                                  tileW * (9 / 16) +
                                  (32.0 * textScale).ceilToDouble();
                              return GridView.builder(
                                padding: EdgeInsets.zero,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: portraitContinueItems.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: cols,
                                      mainAxisSpacing: 14,
                                      crossAxisSpacing: 14,
                                      mainAxisExtent: tileH,
                                    ),
                                itemBuilder: (context, index) {
                                  final item = portraitContinueItems[index];
                                  final progress = (item.progressPercent /
                                          100.0)
                                      .clamp(0.0, 1.0);
                                  return MobilePressable(
                                    semanticLabel: item.title,
                                    pressedScale: 0.98,
                                    onTap:
                                        () => context.push(
                                          movieDetailRouteFromIds(
                                            videoItemId: item.id,
                                            seriesId: item.seriesId,
                                          ),
                                        ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            child: Stack(
                                              fit: StackFit.expand,
                                              children: [
                                                MoviePosterImage(
                                                  imageUrl: item.posterUrl,
                                                  fit: BoxFit.cover,
                                                ),
                                                if (progress > 0)
                                                  Positioned(
                                                    left: 8,
                                                    right: 8,
                                                    bottom: 8,
                                                    child: ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            99,
                                                          ),
                                                      child: Container(
                                                        height: 3.5,
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                        alignment:
                                                            Alignment
                                                                .centerLeft,
                                                        child: FractionallySizedBox(
                                                          widthFactor: progress,
                                                          child: ColoredBox(
                                                            color:
                                                                tb.progAccent,
                                                            child:
                                                                const SizedBox.expand(),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          item.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: tb.canvasInk,
                                            fontSize: AppTypography.bodySmall,
                                            fontWeight: FontWeight.w600,
                                            shadows: tb.canvasShadows,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              )
            else if (state.continueWatching.length > 1)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 0, 26),
                sliver: SliverToBoxAdapter(
                  child: _hostedContinueRail(context, state, excludeId: heroId),
                ),
              ),
          ],
          if (state.movies.isNotEmpty)
            Builder(
              builder: (context) {
                // 电影轨仅展示独立电影（排除带 seriesId 或 EPISODE 类型的剧集/动漫分集），并按作品去重。
                final seenKeys = <String>{};
                final standaloneMovies = <MovieVideoItem>[];
                for (final item in state.movies) {
                  if (item.seriesId != null && item.seriesId!.isNotEmpty) {
                    continue;
                  }
                  if (item.mediaType.toUpperCase() == 'EPISODE') {
                    continue;
                  }
                  final dedupKey =
                      (item.movieId?.isNotEmpty == true)
                          ? 'movie:${item.movieId}'
                          : 'title:${item.title.trim().toLowerCase()}';
                  if (seenKeys.add(dedupKey)) {
                    standaloneMovies.add(item);
                  }
                  if (standaloneMovies.length >= 8) {
                    break;
                  }
                }
                if (standaloneMovies.isEmpty) {
                  return const SliverToBoxAdapter(child: SizedBox.shrink());
                }
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(horizPad, 0, 0, 26),
                  sliver: SliverToBoxAdapter(
                    child: _hostedCategoryPosterRail(
                      context,
                      eyebrow: l10n.videoRedesignSubMovies,
                      title: l10n.videoSectionFilms,
                      actionLabel: l10n.portalMobileViewAll,
                      headerRightPadding: horizPad,
                      onSeeAll:
                          () => ref
                              .read(movieCenterControllerProvider.notifier)
                              .selectSection(MovieSection.movies),
                      cards: [
                        for (final item in standaloneMovies)
                          SamplePosterCard(
                            imageUrl: item.posterUrl,
                            title: item.title,
                            subtitle: _movieCardSubtitle(item),
                            onTap: () => context.push(movieDetailRoute(item)),
                            onPlay:
                                isTablet
                                    ? null
                                    : () =>
                                        context.push(moviePlayRoute(item.id)),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          if (state.tvSeries.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(horizPad, 0, 0, 26),
              sliver: SliverToBoxAdapter(
                child: _hostedCategoryPosterRail(
                  context,
                  eyebrow: l10n.videoRedesignSubTvShows,
                  title: l10n.videoSectionSeries,
                  actionLabel: l10n.portalMobileViewAll,
                  headerRightPadding: horizPad,
                  onSeeAll:
                      () => ref
                          .read(movieCenterControllerProvider.notifier)
                          .selectSection(MovieSection.tvShows),
                  cards: [
                    for (final entry in state.tvSeries.take(8))
                      SamplePosterCard(
                        imageUrl: entry.posterUrl,
                        title: entry.title,
                        subtitle: entry.year,
                        badge: SampleSeriesBadge(
                          label: l10n.videoSectionSeries,
                        ),
                        onTap:
                            () =>
                                context.push(movieSeriesDetailRoute(entry.id)),
                        onPlay:
                            isTablet
                                ? null
                                : () => context.push(
                                  movieSeriesDetailRoute(entry.id),
                                ),
                      ),
                  ],
                ),
              ),
            ),
          if (state.animeSeries.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(horizPad, 0, 0, 26),
              sliver: SliverToBoxAdapter(
                child: _hostedCategoryPosterRail(
                  context,
                  eyebrow: l10n.videoRedesignSubAnime,
                  title: l10n.videoSectionAnime,
                  actionLabel: l10n.portalMobileViewAll,
                  headerRightPadding: horizPad,
                  onSeeAll:
                      () => ref
                          .read(movieCenterControllerProvider.notifier)
                          .selectSection(MovieSection.anime),
                  cards: [
                    for (final entry in state.animeSeries.take(8))
                      SamplePosterCard(
                        imageUrl: entry.posterUrl,
                        title: entry.title,
                        subtitle: entry.year,
                        badge: SampleSeriesBadge(label: l10n.videoSectionAnime),
                        onTap:
                            () =>
                                context.push(movieSeriesDetailRoute(entry.id)),
                        onPlay:
                            isTablet
                                ? null
                                : () => context.push(
                                  movieSeriesDetailRoute(entry.id),
                                ),
                      ),
                  ],
                ),
              ),
            ),
          if (heroId == null && state.continueWatching.isEmpty)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child: EnvEmptyState(
                  icon: OmniIcons.play,
                  title: l10n.videoNoMediaItems,
                  message: l10n.videoRedesignNoHistoryHint,
                ),
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 48)),
        ],
      );
    }
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 16),
          sliver: SliverToBoxAdapter(
            child: MovieRedesignSectionHeader(
              title: l10n.videoSectionContinueWatching,
              subtitleEn: l10n.videoRedesignSubContinue,
              count:
                  state.continueWatching.isEmpty
                      ? null
                      : state.continueWatching.length,
            ),
          ),
        ),
        if (state.continueWatching.isEmpty)
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverToBoxAdapter(
              child: MovieRedesignEmptyState(
                icon: Icons.play_circle_outline_rounded,
                title: l10n.videoNoMediaItems,
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.zero,
            sliver: SliverToBoxAdapter(
              child: _ContinueCardWrap(
                items: _buildContinueItems(context, state),
              ),
            ),
          ),
        const SliverPadding(padding: EdgeInsets.only(bottom: 48)),
      ],
    );
  }
}

class _ContinueCardWrap extends StatelessWidget {
  const _ContinueCardWrap({required this.items});

  final List<MovieRedesignContinueItem> items;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1024 ? 4 : (width >= 640 ? 2 : 1);
    return LayoutBuilder(
      builder: (context, constraints) {
        // 原型 gap-3 sm:gap-4。
        final gap = movieRedesignAtSm(width) ? 16.0 : 12.0;
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: cardWidth,
                child: MovieRedesignContinueCard(item: item, compact: false),
              ),
          ],
        );
      },
    );
  }
}

/// 收藏分区。
class _FavoritesSection extends ConsumerWidget {
  const _FavoritesSection({required this.state});

  final MovieCenterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (MobileShellScope.isHosted(context)) {
      return _HostedFavoritesSection(state: state);
    }
    final l10n = AppLocalizations.of(context);
    // 影片收藏与系列（剧集/动漫）收藏合并展示；系列卡点击进系列详情。
    final totalCount = state.favoriteItems.length + state.favoriteSeries.length;
    final favoritesPaging = state.favoritesPaging;
    final favoriteSeriesPaging = state.favoriteSeriesPaging;
    return InfiniteScrollTrigger(
      enabled:
          (favoritesPaging.hasMore && !favoritesPaging.isLoadingMore) ||
          (favoriteSeriesPaging.hasMore && !favoriteSeriesPaging.isLoadingMore),
      onLoadMore: () {
        final controller = ref.read(movieCenterControllerProvider.notifier);
        if (favoritesPaging.hasMore && !favoritesPaging.isLoadingMore) {
          controller.loadMoreFavorites();
        }
        if (favoriteSeriesPaging.hasMore &&
            !favoriteSeriesPaging.isLoadingMore) {
          controller.loadMoreFavoriteSeries();
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 16),
            sliver: SliverToBoxAdapter(
              child: MovieRedesignSectionHeader(
                title: l10n.videoSectionFavorites,
                subtitleEn: l10n.videoRedesignSubFavorites,
                count: totalCount == 0 ? null : totalCount,
                subtitle: l10n.videoFavoritesSubtitle,
              ),
            ),
          ),
          if (totalCount == 0)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child: MovieRedesignEmptyState(
                  icon: Icons.favorite_rounded,
                  title: l10n.videoRedesignNoFavorites,
                  subtitle: l10n.videoRedesignNoFavoritesHint,
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: MovieRedesignPosterSliverGrid(
                items: [
                  for (final item in state.favoriteItems)
                    _movieCard(context, ref, item),
                  for (final series in state.favoriteSeries)
                    _seriesCard(context, state, series),
                ],
              ),
            ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 48)),
        ],
      ),
    );
  }
}

/// 分区徽标计数：优先取服务端总数，分区还没加载过（total 为 -1）时退回已加载长度。
int _pagingCount(ListPaging paging, int loadedCount) =>
    paging.total >= 0 ? paging.total : loadedCount;

/// 平板 For you 右侧续播发丝线行（严格对齐原型 `tablet-v2.css:1530-1584` `.mx-side-item`）：
/// 90×50 r12 缩略图 + 标题/进度副题 + 下方 2px 进度细线（无圆绿播放钮与叠图条）。
class _TabletSideContinueTile extends StatelessWidget {
  const _TabletSideContinueTile({
    required this.item,
    required this.tokens,
    required this.insideCrystalCard,
    required this.showBottomBorder,
  });

  final MovieContinueWatching item;
  final TabletV2Tokens tokens;
  final bool insideCrystalCard;
  final bool showBottomBorder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = (item.progressPercent / 100.0).clamp(0.0, 1.0);
    final remainingMinutes =
        item.durationSeconds > item.positionSeconds
            ? ((item.durationSeconds - item.positionSeconds) / 60).round()
            : 0;
    final epLabel = _heroEpisodeLabel(item);
    final detailParts = <String>[
      if (epLabel != null) epLabel,
      if (remainingMinutes > 0)
        l10n.libraryMinutesLeft(remainingMinutes)
      else if (item.progressPercent.round() > 0)
        '${item.progressPercent.round()}%',
    ];
    final detailText = detailParts.join(' · ');
    final titleColor = insideCrystalCard ? tokens.panelInk : tokens.canvasInk;
    final mutedColor =
        insideCrystalCard ? tokens.panelMuted : tokens.canvasMuted;
    final shadows = insideCrystalCard ? null : tokens.canvasShadows;
    return MobilePressable(
      semanticLabel: item.title,
      pressedScale: 0.985,
      onTap: () => context.push(moviePlayRoute(item.id)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          border:
              showBottomBorder
                  ? Border(bottom: BorderSide(color: tokens.line))
                  : null,
        ),
        child: Row(
          children: [
            Container(
              width: 90,
              height: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: MoviePosterImage(
                imageUrl: item.posterUrl,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                      shadows: shadows,
                    ),
                  ),
                  if (detailText.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detailText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: AppTypography.labelSmall,
                        shadows: shadows,
                      ),
                    ),
                  ],
                  if (progress > 0) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        height: 2,
                        child: ColoredBox(
                          color: tokens.line2,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress,
                              child: ColoredBox(color: tokens.progAccent),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
