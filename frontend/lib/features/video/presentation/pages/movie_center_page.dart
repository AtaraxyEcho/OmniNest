import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_engagement_actions.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:omninest/features/video/presentation/theme/movie_redesign_theme.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_mobile_chips.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/video/presentation/widgets/movie_poster_image.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/application/movie_watchlist_controller.dart';
import 'package:omninest/features/video/presentation/widgets/movie_collections.dart';
import 'package:omninest/features/video/presentation/widgets/movie_history.dart';
import 'package:omninest/features/video/presentation/widgets/movie_management.dart';
import 'package:omninest/features/video/presentation/widgets/movie_shell.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_continue.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_empty_state.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_filter_sort_bar.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_poster_card.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_section_header.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_time.dart';
part 'movie_center_sample_rails.dart';
part 'movie_center_hosted_lists.dart';
part 'movie_center_sections.dart';

class MovieCenterPage extends ConsumerStatefulWidget {
  const MovieCenterPage({this.initialSection, super.key});

  /// 深链直达的分区（工具总入口按分区进入）；为空时托管态落 For you。
  final MovieSection? initialSection;

  @override
  ConsumerState<MovieCenterPage> createState() => _MovieCenterPageState();
}

class _MovieCenterPageState extends ConsumerState<MovieCenterPage> {
  // 进入页面的重进刷新节流：provider 常驻内存，posterUrl 是 2h/6h 的
  // 临时地址，不刷新则过期后海报灰块；15s 内往返不重复拉取。
  static DateTime? _lastEntryRefreshAt;
  static int? _lastEntryRefreshEpoch;
  bool _hostedScope = false;

  /// 由托管「片单/记录」入口 push 的二级子区（Favorites/Watchlist/Collections/History）：
  /// 保持局部覆盖而不改写底层四段主壳的全局 section，返回时无感回到来源 Tab。
  MovieSection? get _hostedSubSection {
    final entry = widget.initialSection;
    if (!_hostedScope || entry == null) {
      return null;
    }
    const hostedMainSections = <MovieSection>{
      MovieSection.continueWatching,
      MovieSection.movies,
      MovieSection.tvShows,
      MovieSection.anime,
      MovieSection.favorites,
      MovieSection.watchlist,
      MovieSection.history,
    };
    return hostedMainSections.contains(entry) ? null : entry;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hostedScope = MobileShellScope.isHosted(context);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final controller = ref.read(movieCenterControllerProvider.notifier);
      // 进入即定位第一栏 For you（托管态），深链带分区时以深链为准：
      // 先同步切分区再刷新，单一写入顺序；若属于 push 进来的片单/历史子页，
      // 仅预加载该子区数据，避免破坏底层主页已停驻的 Tab。
      final subSection = _hostedSubSection;
      if (subSection != null) {
        unawaited(controller.ensureSectionLoaded(subSection));
      } else if (widget.initialSection case final entrySection?) {
        controller.selectSection(entrySection);
      } else if (_hostedScope) {
        controller.selectSection(MovieSection.continueWatching);
      }
      // 节流时间戳按会话世代隔离：跨账号仍沿用上一账号的窗口会让换号后
      // 15 秒内进入影视中心拿到旧账号数据。
      final epoch = ref.read(sessionEpochProvider);
      if (_lastEntryRefreshEpoch != epoch) {
        _lastEntryRefreshEpoch = epoch;
        _lastEntryRefreshAt = null;
      }
      final now = DateTime.now();
      final last = _lastEntryRefreshAt;
      if (last != null && now.difference(last) < const Duration(seconds: 15)) {
        return;
      }
      _lastEntryRefreshAt = now;
      unawaited(controller.refresh());
    });
  }

  @override
  Widget build(BuildContext context) {
    // 错误用浮层提示，不再用 MaterialBanner 插入顶栏：后者会把整个
    // MovieShell 向下顶约 56px，切换失败时整页跳动。
    ref.listen(movieCenterControllerProvider, (previous, next) {
      final message = next.value?.errorMessage;
      if (message == null || message.isEmpty) {
        return;
      }
      showMovieFeedback(context, message, isError: true);
      ref.read(movieCenterControllerProvider.notifier).clearError();
    });
    final state = ref.watch(movieCenterControllerProvider);
    // 托管态底由环境层绘制，异常/骨架页不再压一块重设计实底。
    final pageBackground =
        MobileShellScope.isHosted(context)
            ? Colors.transparent
            : context.movieRedesign.background;
    return state.when(
      data: (data) {
        // 管理分区不再静默回退到电影：无权限时由内容区显示明确提示，
        // 避免用户点击「媒体库管理」等管理项后被悄悄带回电影页。
        final visibleState = data;
        final activeSection = _hostedSubSection ?? visibleState.section;
        final hostedSubSection = _hostedSubSection;
        final scopedState = visibleState.copyWith(
          section: activeSection,
          clearSearch: hostedSubSection != null,
        );
        return MovieShell(
          section: activeSection,
          childOwnsScroll: true,
          onSectionSelected:
              ref.read(movieCenterControllerProvider.notifier).selectSection,
          counts: {
            MovieSection.movies: visibleState.dashboard.stats.movieCount,
            // 剧集/动漫徽标读各自分页的服务端总数：列表只加载首屏 50 部，
            // 用已加载长度会在超过首屏后永远停在 50。
            MovieSection.tvShows: _pagingCount(
              visibleState.tvSeriesPaging,
              visibleState.tvSeries.length,
            ),
            MovieSection.anime: _pagingCount(
              visibleState.animeSeriesPaging,
              visibleState.animeSeries.length,
            ),
            // 收藏/历史/合集/继续观看读服务端权威统计，
            // 分区列表仍懒加载，徽标不受访问与否影响。
            MovieSection.collections:
                visibleState.dashboard.stats.collectionsCount,
            MovieSection.continueWatching:
                visibleState.dashboard.stats.continueWatchingCount,
            MovieSection.favorites: visibleState.dashboard.stats.favoritesCount,
            MovieSection.history: visibleState.dashboard.stats.historyCount,
          },
          onRefresh: () async {
            await ref.read(movieCenterControllerProvider.notifier).refresh();
          },
          childFor:
              (section) =>
                  _MovieContent(state: scopedState.copyWith(section: section)),
        );
      },
      error:
          (error, stackTrace) => Scaffold(
            backgroundColor: pageBackground,
            body: AppErrorView(
              message:
                  describeUserFacingError(
                    error,
                    l10n: AppLocalizations.of(context),
                  ).displayMessage,
              onRetry: () => ref.invalidate(movieCenterControllerProvider),
            ),
          ),
      loading:
          () => Scaffold(backgroundColor: pageBackground, body: AppLoading()),
    );
  }
}

class _MovieContent extends ConsumerWidget {
  const _MovieContent({required this.state});

  final MovieCenterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final canManage = ref.watch(userCapabilitiesProvider).canManageMediaLibrary;
    if (state.section.requiresManagementRole && !canManage) {
      // 托管态走环境空态族；工位态保留原图标加文案块，两形态各按自己的
      // 密度排布，不为统一而把工位块放大。
      return MobileShellScope.isHosted(context)
          ? EnvEmptyState(
            icon: OmniIcons.settings,
            title: l10n.videoManageAdminOnly,
          )
          : _ManagementAccessDenied(l10n: l10n);
    }
    if (state.loadingSections.contains(state.section) &&
        !state.loadedSections.contains(state.section)) {
      return Padding(padding: const EdgeInsets.all(16), child: AppLoading());
    }
    // 无 activity:write 的角色隐藏删历史入口，只保留浏览；托管与工位共用
    // 同一组回调，避免两处能力判断漂移。
    final canManageActivity =
        ref.watch(userCapabilitiesProvider).canManageOwnActivity;
    final historyController = ref.read(movieCenterControllerProvider.notifier);
    final ValueChanged<MovieWatchHistory>? onHistoryDelete =
        canManageActivity
            ? (entry) => historyController.deleteHistoryItem(entry)
            : null;
    final VoidCallback? onHistoryClear =
        canManageActivity
            ? () {
              final snapshot = List<MovieWatchHistory>.of(state.watchHistory);
              unawaited(() async {
                final confirmed =
                    MobileShellScope.isHosted(context)
                        ? await showMobileConfirmSheet(
                          context,
                          title: l10n.videoClearHistory,
                          message: l10n.videoClearHistoryConfirm,
                          confirmLabel: l10n.coreClear,
                          destructive: true,
                        )
                        : await showDialog<bool>(
                              context: context,
                              builder:
                                  (dialogContext) => AlertDialog(
                                    title: Text(l10n.videoClearHistory),
                                    content: Text(
                                      l10n.videoClearHistoryConfirm,
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed:
                                            () => Navigator.of(
                                              dialogContext,
                                            ).pop(false),
                                        child: Text(l10n.coreCancel),
                                      ),
                                      FilledButton(
                                        onPressed:
                                            () => Navigator.of(
                                              dialogContext,
                                            ).pop(true),
                                        child: Text(l10n.coreClear),
                                      ),
                                    ],
                                  ),
                            ) ??
                            false;
                if (!confirmed || !context.mounted) {
                  return;
                }
                try {
                  await historyController.clearHistory();
                  if (!context.mounted) {
                    return;
                  }
                  showMovieFeedback(
                    context,
                    l10n.videoClearHistory,
                    actionLabel: l10n.desktopUndo,
                    onAction:
                        snapshot.isEmpty
                            ? null
                            : () => unawaited(() async {
                              try {
                                await historyController.restoreHistory(
                                  snapshot,
                                );
                                if (context.mounted) {
                                  showMovieFeedback(
                                    context,
                                    l10n.videoHistoryRestored,
                                  );
                                }
                              } on Object catch (error) {
                                if (context.mounted) {
                                  showMovieFeedback(
                                    context,
                                    movieErrorMessage(error, l10n),
                                    isError: true,
                                  );
                                }
                              }
                            }()),
                  );
                } on Exception catch (error) {
                  if (context.mounted) {
                    showMovieFeedback(
                      context,
                      movieErrorMessage(error, l10n),
                      isError: true,
                    );
                  }
                }
              }());
            }
            : null;
    return switch (state.section) {
      MovieSection.movies => _MovieLibrarySection(state: state),
      MovieSection.tvShows => _SeriesGridSection(
        title: l10n.videoSectionTvShows,
        subtitleEn: l10n.videoRedesignSubTvShows,
        subtitle: l10n.videoSeriesLibrarySubtitle,
        series: state.filteredSeries,
        anime: false,
      ),
      MovieSection.anime => _SeriesGridSection(
        title: l10n.videoSectionAnime,
        subtitleEn: l10n.videoRedesignSubAnime,
        subtitle: l10n.videoAnimeLibrarySubtitle,
        series: state.filteredAnimeSeries,
        anime: true,
      ),
      MovieSection.collections =>
        MobileShellScope.isHosted(context)
            ? Padding(
              padding: EdgeInsets.fromLTRB(
                _hostedMovieHorizPad(context),
                4,
                _hostedMovieHorizPad(context),
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: HostedCollectionsSection(collections: state.collections),
            )
            : CollectionsSection(collections: state.collections),
      MovieSection.recent => _RecentSection(state: state),
      MovieSection.continueWatching => _ContinueSection(state: state),
      MovieSection.favorites => _FavoritesSection(state: state),
      MovieSection.watchlist => _HostedWatchlistSection(state: state),
      MovieSection.history => () {
        final query = state.searchQuery.trim().toLowerCase();
        final filteredHistory =
            query.isEmpty
                ? state.watchHistory
                : state.watchHistory
                    .where((item) => item.title.toLowerCase().contains(query))
                    .toList(growable: false);
        return MobileShellScope.isHosted(context)
            ? Padding(
              padding: EdgeInsets.fromLTRB(
                _hostedMovieHorizPad(context),
                4,
                _hostedMovieHorizPad(context),
                MediaQuery.paddingOf(context).bottom,
              ),
              child: HostedHistorySection(
                items: filteredHistory,
                hasMore: query.isEmpty && state.historyPaging.hasMore,
                isLoadingMore: state.historyPaging.isLoadingMore,
                onLoadMore: () => historyController.loadMoreHistory(),
                onDelete: onHistoryDelete,
                onClearAll: onHistoryClear,
              ),
            )
            : HistorySection(
              items: filteredHistory,
              hasMore: query.isEmpty && state.historyPaging.hasMore,
              isLoadingMore: state.historyPaging.isLoadingMore,
              onLoadMore: () => historyController.loadMoreHistory(),
              onDelete: onHistoryDelete,
              onClearAll: onHistoryClear,
            );
      }(),
      MovieSection.management => const MovieAdminSection(),
    };
  }
}

class _ManagementAccessDenied extends StatelessWidget {
  const _ManagementAccessDenied({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.admin_panel_settings_outlined,
            size: 48,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              l10n.videoManageAdminOnly,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: AppTypography.bodyLarge,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 电影卡片：点击打开页内详情抽屉，系列分集进剧集详情，播放进播放器。
MovieRedesignCardData _movieCard(
  BuildContext context,
  WidgetRef ref,
  MovieVideoItem item,
) {
  return MovieRedesignCardData.fromVideoItem(item).copyWith(
    onTap: () {
      // 分集持有 seriesId 时进剧集详情选集；电影进影片详情。
      // 不能用 mediaType=='TV'（后端仅有 MOVIE/EPISODE），也不能用分集 id 拼系列路由。
      context.push(movieDetailRoute(item));
    },
    onPlay: () {
      unawaited(context.push(moviePlayRoute(item.id)));
    },
  );
}

/// 系列卡片：悬停播放优先续播该系列，否则进系列详情；点击仍进详情。
MovieRedesignCardData _seriesCard(
  BuildContext context,
  MovieCenterState state,
  MovieSeries series,
) {
  return MovieRedesignCardData.fromSeries(series).copyWith(
    onTap: () => context.push(movieSeriesDetailRoute(series.id)),
    onPlay: () {
      final resume =
          state.continueWatching
              .where((item) => item.seriesId == series.id)
              .firstOrNull;
      final targetId = resume?.id;
      unawaited(
        context.push(
          targetId == null
              ? movieSeriesDetailRoute(series.id)
              : moviePlayRoute(targetId),
        ),
      );
    },
  );
}

String? _episodeLabelOf(MovieContinueWatching item) {
  final season = item.seasonNumber;
  final episode = item.episodeNumber;
  if (season == null || episode == null) {
    return null;
  }
  // 通用记法 SxxExx，固定两位。
  final seasonText = season.toString().padLeft(2, '0');
  final episodeText = episode.toString().padLeft(2, '0');
  return 'S${seasonText}E$episodeText';
}

/// 共用继续观看条目：分集补 SxxExx（主标题已是系列名）。
List<MovieRedesignContinueItem> _buildContinueItems(
  BuildContext context,
  MovieCenterState state,
) {
  return [
    for (final item in state.continueWatching)
      MovieRedesignContinueItem(
        data: item,
        episodeLabel: _episodeLabelOf(item),
        timeText: movieRedesignRelativeTime(context, item.updatedAt),
        onPlay: () => unawaited(context.push(moviePlayRoute(item.id))),
      ),
  ];
}

/// 继续观看横条：Movies / TV / Anime 共用；溢出横向滚动且隐藏滚动条。
Widget _sharedContinueStrip(
  BuildContext context,
  WidgetRef ref,
  MovieCenterState state,
) {
  final l10n = AppLocalizations.of(context);
  final items = _buildContinueItems(context, state);
  if (items.isEmpty) {
    return const SizedBox.shrink();
  }
  return MovieRedesignContinueStrip(
    title: l10n.videoSectionContinueWatching,
    subtitleEn: l10n.videoRedesignSubContinue,
    items: items,
    onViewAll:
        () => ref
            .read(movieCenterControllerProvider.notifier)
            .selectSection(MovieSection.continueWatching),
  );
}

/// 电影分区：标题 + 继续观看横条 + 状态筛选/排序 + 海报分页网格。
class _MovieLibrarySection extends ConsumerStatefulWidget {
  const _MovieLibrarySection({required this.state});

  final MovieCenterState state;

  @override
  ConsumerState<_MovieLibrarySection> createState() =>
      _MovieLibrarySectionState();
}

class _MovieLibrarySectionState extends ConsumerState<_MovieLibrarySection> {
  final ScrollController _scrollController = ScrollController();
  bool _requestingNextPage = false;
  bool _favoritesOnly = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _maybeLoadNextPage(ScrollMetrics position) {
    if (!mounted || _requestingNextPage) {
      return;
    }
    if (position.maxScrollExtent - position.pixels > 720) {
      return;
    }
    final state = widget.state;
    if (state.section != MovieSection.movies) {
      return;
    }
    // 收藏视图有独立分页：主列表的 movieHasMore 与收藏页无关，按当前视图取门闩。
    final hasMore =
        _favoritesOnly ? state.favoritesPaging.hasMore : state.movieHasMore;
    final loadingMore =
        _favoritesOnly
            ? state.favoritesPaging.isLoadingMore
            : state.movieLoadingMore;
    if (!hasMore || loadingMore) {
      return;
    }
    _requestingNextPage = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _requestingNextPage = false;
        return;
      }
      unawaited(_loadNextPage());
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    _maybeLoadNextPage(_scrollController.position);
  }

  Future<void> _loadNextPage() async {
    try {
      final controller = ref.read(movieCenterControllerProvider.notifier);
      if (_favoritesOnly) {
        await controller.loadMoreFavorites();
      } else {
        await controller.loadNextLibraryPage();
      }
    } finally {
      _requestingNextPage = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(movieCenterControllerProvider.notifier);
    final hosted = MobileShellScope.isHosted(context);
    // 收藏 chip 为移动本地展示态：切到收藏条目，但筛选/排序口径不变。
    final filteredItems =
        hosted && _favoritesOnly
            ? state.filteredFavoriteItems
            : state.filteredMovies;
    final loadingMore =
        _favoritesOnly
            ? state.favoritesPaging.isLoadingMore
            : state.movieLoadingMore;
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
    // 移动端托管在 NestedScrollView 内时必须继承 PrimaryScrollController 以协调顶栏滚动；
    // 通过 NotificationListener 统一触发触底分页，避免自建 controller 打断嵌套联动。
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (hosted && notification.metrics.axis == Axis.vertical) {
          _maybeLoadNextPage(notification.metrics);
        }
        return false;
      },
      child: CustomScrollView(
        controller: hosted ? null : _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          // 托管态不渲染档内标题栏：样例影视视图把计数放在模块头副题，
          // 分段条已在壳层与内容之间，段内再出一条同名标题即重复。
          if (!hosted)
            SliverPadding(
              padding: const EdgeInsets.only(top: 4),
              sliver: SliverToBoxAdapter(
                child: MovieRedesignSectionHeader(
                  title: l10n.videoMovieLibrary,
                  subtitleEn: l10n.videoRedesignSubMovies,
                  count: filteredItems.isEmpty ? null : filteredItems.length,
                  subtitle: l10n.videoMovieLibrarySubtitle,
                ),
              ),
            ),
          if (!hosted && state.continueWatching.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child: _sharedContinueStrip(context, ref, state),
              ),
            ),
          SliverPadding(
            // 样例 `.chip-row` 外边距 2px 0 14px，且整行坐在
            // `.module-overlay > main` 的 20px 页边距内（index.css:490）：
            // 此前只给上下，首枚胶囊贴住屏幕左缘、状态筛选钮贴住右缘。
            // 工位排序条保持原内衬。
            padding:
                hosted
                    ? EdgeInsets.fromLTRB(
                      _hostedMovieHorizPad(context),
                      2,
                      _hostedMovieHorizPad(context),
                      14,
                    )
                    : const EdgeInsets.only(bottom: 16),
            sliver: SliverToBoxAdapter(
              child:
                  hosted
                      ? MovieRedesignMobileChips(
                        sortBy: state.sortBy,
                        onSortBy: controller.setSort,
                        favoritesOnly: _favoritesOnly,
                        onFavoritesOnly: (value) {
                          setState(() => _favoritesOnly = value);
                          if (value) {
                            // 收藏分区可能从未加载过：先取首屏，否则网格为空且
                            // 续页门闩永远为 false。
                            unawaited(controller.ensureFavoritesLoaded());
                          }
                        },
                        filter: state.filter,
                        onFilter: controller.setFilter,
                      )
                      : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          MovieRedesignFilterSortBar(
                            filters: filters,
                            filterValue: state.filter.name,
                            onFilter: (value) {
                              controller.setFilter(
                                MovieLibraryFilter.values.firstWhere(
                                  (f) => f.name == value,
                                ),
                              );
                            },
                            sorts: sorts,
                            sortValue: state.sortBy.name,
                            onSort: (value) {
                              controller.setSort(
                                MovieSortBy.values.firstWhere(
                                  (s) => s.name == value,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
            ),
          ),
          if (filteredItems.isEmpty)
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: SliverToBoxAdapter(
                child:
                    hosted
                        // 托管态空态走样例 .empty-action 玻璃族。
                        ? EnvEmptyState(
                          icon: OmniIcons.film,
                          title: l10n.videoRedesignNoMatches,
                          message: l10n.videoRedesignAdjustFilters,
                        )
                        : MovieRedesignEmptyState(
                          icon: Icons.movie_outlined,
                          title: l10n.videoRedesignNoMatches,
                          subtitle: l10n.videoRedesignAdjustFilters,
                        ),
              ),
            )
          else if (hosted)
            _hostedFilmRows(filteredItems)
          else
            SliverPadding(
              padding: EdgeInsets.zero,
              sliver: MovieRedesignPosterSliverGrid(
                items: [
                  for (final item in filteredItems)
                    _movieCard(context, ref, item),
                ],
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              0,
              24,
              0,
              48 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverToBoxAdapter(
              child: Center(
                child:
                    loadingMore
                        ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 剧集/动漫分区：系列海报网格，点击进剧集详情。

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
            padding: EdgeInsets.fromLTRB(
              _hostedMovieHorizPad(context),
              2,
              _hostedMovieHorizPad(context),
              14,
            ),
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
                final isTablet = ResponsiveBreakpoints.isTabletViewport(
                  MediaQuery.sizeOf(context),
                );
                final typeLabel =
                    widget.anime
                        ? l10n.videoSectionAnime
                        : l10n.videoSectionSeries;
                if (isTablet) {
                  final horizPad = _hostedMovieHorizPad(context);
                  final gridWidth = (constraints.crossAxisExtent - horizPad * 2)
                      .clamp(280.0, 1320.0);
                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(horizPad, 8, horizPad, 0),
                    sliver: SliverGrid(
                      gridDelegate: _tabletPosterGridDelegate(
                        context,
                        gridWidth: gridWidth,
                      ),
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final item = effective[index];
                        final parts = <String>[
                          typeLabel,
                          if (item.year.isNotEmpty) item.year,
                          if (item.rating != null && item.rating! > 0)
                            '★ ${item.rating!.toStringAsFixed(1)}',
                        ];
                        return SamplePosterCard(
                          imageUrl: item.posterUrl,
                          title: item.title,
                          subtitle: item.year,
                          badge: SampleSeriesBadge(label: typeLabel),
                          topRightAction: _SeriesMoreButton(
                            series: item,
                            typeLabel: typeLabel,
                            subtitle: parts.join(' · '),
                            overlayCircle: true,
                          ),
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
          if (!_favoritesOnly &&
              (paging.hasMore || paging.total > effective.length))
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
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: 48 + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }
}
