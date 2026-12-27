import 'dart:async';

import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/module_entry_refresh_listener.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';
import 'package:omninest/features/library/presentation/widgets/library_space_prototype_cards.dart';
import 'package:omninest/features/library/presentation/widgets/library_space_tier.dart';
import 'package:omninest/features/library/presentation/widgets/library_space_widgets.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_portal_integration.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/domain/photo_group.dart';
import 'package:omninest/features/portal/portal_ui.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_watchlist_controller.dart';
import 'package:omninest/features/video/domain/movie_detail_routes.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';

/// Library 媒体空间：Photos/Movies/Music 的统一媒体首页。
///
/// 以真实媒体内容为主体（相册横幅、照片马赛克、海报轨、专辑轨），
/// 分段轻量切换内容族；完整模块能力经「查看全部」进入全屏模块页。
class LibrarySpacePage extends ConsumerStatefulWidget {
  const LibrarySpacePage({super.key});

  @override
  ConsumerState<LibrarySpacePage> createState() => _LibrarySpacePageState();
}

class _LibrarySpacePageState extends ConsumerState<LibrarySpacePage>
    with SingleTickerProviderStateMixin, _LibrarySpaceRestoredSections {
  LibrarySegment _segment = LibrarySegment.all;
  late final AnimationController _contentController = AnimationController(
    vsync: this,
    duration: MotionToken.tabEnter,
    value: 1,
  );

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  void _selectSegment(LibrarySegment segment) {
    if (_segment == segment) return;
    setState(() => _segment = segment);
    if (MotionToken.prefersReduced(context)) {
      _contentController.value = 1;
      return;
    }
    _contentController.forward(from: 0);
  }

  /// 回到 Library 分支时按当前分段定向节流刷新对应媒体仪表盘。
  void _refreshOnEntry() {
    unawaited(_refreshDashboardSections(_segment));
  }

  Future<void> _refreshDashboardSections([
    LibrarySegment segment = LibrarySegment.all,
  ]) async {
    try {
      switch (segment) {
        case LibrarySegment.all:
          final center = ref.read(musicCenterControllerProvider.notifier);
          await Future.wait(<Future<void>>[
            ref.read(photoDashboardProvider.notifier).reload(),
            ref.refresh(photoAlbumsProvider.future),
            ref.refresh(movieDashboardProvider.future),
            center.refresh(),
          ]);
        case LibrarySegment.photos:
          await Future.wait(<Future<void>>[
            ref.read(photoDashboardProvider.notifier).reload(),
            ref.refresh(photoAlbumsProvider.future),
            ref.refresh(photoLocationGroupsProvider.future),
          ]);
        case LibrarySegment.movies:
          final _ = await ref.refresh(movieDashboardProvider.future);
        case LibrarySegment.music:
          await ref.read(musicCenterControllerProvider.notifier).refresh();
      }
    } on Object {
      // 各仪表盘的失败已由自身 AsyncValue 呈现；后台刷新不能把异常
      // 抛进 zone（断网时进页即产生未捕获异步错误）。
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photos = ref.watch(photoDashboardProvider);
    final albums = ref.watch(photoAlbumsProvider);
    final movies = ref.watch(movieDashboardProvider);
    final musicCenter = ref.watch(musicCenterControllerProvider);
    final tier = LibrarySpaceTier.resolve(context);
    final padding = tier.horizontalPadding;

    final shellInsets = MobileShellScope.overlayInsetsOf(context);
    // 仅在相邻两个非空区块之间插入段间距，避免可选区块返回 SizedBox.shrink 时叠加 52-104dp 空白。
    List<Widget> spacedSections(List<Widget> raw) {
      final nonEmpty = <Widget>[
        for (final w in raw)
          if (w is! SizedBox || (w.width ?? 0) > 0 || (w.height ?? 0) > 0) w,
      ];
      return <Widget>[
        for (var i = 0; i < nonEmpty.length; i++) ...[
          if (i > 0) const SizedBox(height: MobileLayoutTokens.sectionGap),
          nonEmpty[i],
        ],
      ];
    }

    // 原型把分段条放在唯一的滚动容器内，切换内容时胶囊保持同一实例并沿
    // 真实标签边界移动；所有分段共用滚动偏移，和 `.content-scroll` 一致。
    final content = switch (_segment) {
      LibrarySegment.all => <Widget>[
        _buildAllSpotlight(l10n, albums, photos, movies),
        const SizedBox(height: 14),
        _buildQuickStatsStrip(l10n, photos, movies, musicCenter),
        const SizedBox(height: 28),
        ...spacedSections([
          _buildPhotosSection(l10n, photos, _segment),
          _buildMoviesSection(l10n, movies, _segment),
          _buildRecentlyAddedMovies(l10n, movies, excludeSpotlight: true),
          _buildMusicPlaylistsRail(l10n, musicCenter),
          _buildMusicSection(l10n, musicCenter, _segment),
        ]),
      ],
      LibrarySegment.photos => spacedSections([
        _buildPhotosSection(l10n, photos, _segment),
        _buildPhotoFavoritesSection(l10n, photos),
        _buildAlbumsRail(l10n, albums),
        _LibraryPlacesSection(onSelectPlace: _openPhotoPlace),
      ]),
      LibrarySegment.movies => <Widget>[
        _buildMoviesHeroCard(l10n, movies),
        const SizedBox(height: 20),
        ...spacedSections([
          _buildMoviesSection(l10n, movies, _segment),
          _buildTopPicksRail(l10n, movies),
          _buildMoviesWatchlistRail(l10n),
          _buildMoviesFavoritesRail(l10n),
          _buildMoviesByKindRail(l10n, movies, LibraryMovieKind.film),
          _buildMoviesByKindRail(l10n, movies, LibraryMovieKind.series),
          _buildMoviesByKindRail(l10n, movies, LibraryMovieKind.anime),
        ]),
      ],
      LibrarySegment.music => spacedSections([
        _buildMusicSection(l10n, musicCenter, _segment),
        _buildMusicPlaylistsRail(l10n, musicCenter),
        _buildMusicAlbumsRail(l10n, musicCenter),
        _buildRecentTrackRows(l10n, musicCenter),
        _buildMusicArtistsRail(l10n, musicCenter),
        _buildFavoriteTrackRows(l10n, musicCenter),
      ]),
    };

    return ModuleEntryRefreshListener(
      modulePath: '/library',
      onRefresh: _refreshOnEntry,
      // 阶梯：分段页不是路由，先回「全部」段；已在全部段才回门户。媒体库是
      // 分支里的唯一路由，没有 PopScope 时一次侧滑就被引擎当成无路由可退，
      // 直接结束 Activity（观感是「在媒体库侧滑→回到桌面」）。
      child: PopScope(
        canPop: !MobileShellScope.isHosted(context),
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (_segment != LibrarySegment.all) {
            _selectSegment(LibrarySegment.all);
            return;
          }
          context.go('/portal');
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: MobileEnvironmentScope(
            child: RefreshIndicator(
              color: context.env.accent,
              onRefresh: () => _refreshDashboardSections(_segment),
              child: MobileContentTopFade(
                enabled: shellInsets.top > 0,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: tier.contentMaxWidth),
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            padding,
                            shellInsets.top > 0
                                ? MobileContentTopFade.scrollTopPadding(
                                  context,
                                  isHome: false,
                                )
                                : 8,
                            padding,
                            shellInsets.bottom + 28,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                MobilePageScrollHead(
                                  title: l10n.mobileNavLibrary,
                                  subtitle: l10n.mobileSpaceLibrarySubtitle,
                                ),
                                LibrarySegmentBar(
                                  segment: _segment,
                                  onChanged: _selectSegment,
                                ),
                                const SizedBox(height: 16),
                                AnimatedBuilder(
                                  animation: _contentController,
                                  child: Column(
                                    key: ValueKey<LibrarySegment>(_segment),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: content,
                                  ),
                                  builder: (context, child) {
                                    final progress = MobileLayoutTokens
                                        .motionCurve
                                        .transform(
                                          _contentController.value.clamp(
                                            0.0,
                                            1.0,
                                          ),
                                        )
                                        .clamp(0.0, 1.0);
                                    return Opacity(
                                      opacity: progress,
                                      alwaysIncludeSemantics: true,
                                      child: Transform.translate(
                                        offset: Offset(0, 10 * (1 - progress)),
                                        child: child,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 媒体库三项快跳统计条（对齐原型 All 段 Photos / Movies / Music 计数跳转条）。
  Widget _buildQuickStatsStrip(
    AppLocalizations l10n,
    AsyncValue<PhotoDashboard> photos,
    AsyncValue<MovieDashboard> movies,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final numberFormat = NumberFormat.decimalPattern();
    final photoCount = photos.asData?.value.totalPhotos;
    final movieStats = movies.asData?.value.stats;
    final movieCount =
        movieStats == null
            ? null
            : movieStats.movieCount + movieStats.seriesCount;
    final trackCount = musicCenter.asData?.value.dashboard.trackCount;
    final entries = <(LibrarySegment, OmniIconsData, String, String)>[
      (
        LibrarySegment.photos,
        OmniIcons.image,
        l10n.portalDockPhotos,
        photoCount == null ? '—' : numberFormat.format(photoCount),
      ),
      (
        LibrarySegment.movies,
        OmniIcons.film,
        // 原型 `.lb-stats` 的第二格写的是「电影」，不是导航里的「影视」。
        l10n.libraryStatsMovies,
        movieCount == null ? '—' : numberFormat.format(movieCount),
      ),
      (
        LibrarySegment.music,
        OmniIcons.music,
        l10n.desktopMusicTracks,
        trackCount == null ? '—' : numberFormat.format(trackCount),
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: MobilePressable(
              semanticLabel: '${entries[i].$3} ${entries[i].$4}',
              onTap: () {
                OmniHaptic.tap();
                _selectSegment(entries[i].$1);
              },
              child: Builder(
                builder: (context) {
                  final solid = LowPerfScope.isSolidSurface(context);
                  final bv = BackdropVisualScope.of(context);
                  final crystal = bv.isLightGlassOverDarkWallpaper(
                    env,
                    solidSurface: solid,
                  );
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: DecoratedBox(
                      decoration:
                          crystal
                              ? bv.l1CardDecoration(
                                env,
                                solidSurface: solid,
                                borderRadius: BorderRadius.circular(18),
                              )
                              : BoxDecoration(
                                color:
                                    solid || isLight
                                        ? env.surfaceGlass
                                        : env.surfaceTint,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color:
                                      solid || !isLight
                                          ? env.line09
                                          : env.line07,
                                ),
                                boxShadow:
                                    !solid && isLight
                                        ? [
                                          BoxShadow(
                                            color: env.cardGlow,
                                            blurRadius: 20,
                                            spreadRadius: -14,
                                            offset: const Offset(0, 8),
                                          ),
                                        ]
                                        : null,
                              ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entries[i].$4,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: bv.l1CardInk(env, solidSurface: solid),
                                fontFamily: AppTypography.serifFamily,
                                fontFamilyFallback:
                                    AppTypography.serifFamilyFallback,
                                fontSize: AppTypography.headlineSmall,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entries[i].$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: bv.l1CardMutedInk(
                                  env,
                                  solidSurface: solid,
                                ),
                                fontSize: AppTypography.labelMicro,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// All 分段顶部聚焦大片卡：优先展示在看/新片 Spotlight，无影视时退回照片回忆横幅。
  Widget _buildAllSpotlight(
    AppLocalizations l10n,
    AsyncValue<List<PhotoAlbum>> albums,
    AsyncValue<PhotoDashboard> photos,
    AsyncValue<MovieDashboard> movies,
  ) {
    final dashboard = movies.asData?.value;
    final continueItem = dashboard?.continueWatching.firstOrNull;
    if (continueItem != null) {
      final pct = continueItem.progressPercent.clamp(0.0, 100.0).round();
      // 续看条目本身不带年份/评分，回到最近添加里按 id 找同一作品补齐；
      // 找不到就退回「剩 N 分钟」，不留空行。
      final catalogItem =
          dashboard?.recentlyAdded
              .where((item) => item.id == continueItem.id)
              .firstOrNull;
      final subtitle =
          catalogItem != null
              ? _movieMetaSummary(catalogItem)
              : libraryContinueDetail(l10n, continueItem);
      return LibrarySpotlightCard(
        imageUrl: continueItem.posterUrl,
        chipLabel: '${l10n.libraryContinueWatchingTitle} · $pct%',
        title: continueItem.title,
        // 原型 `.lb-spot-copy p` 是 `年份 · 时长 · 评分`；
        // 「剩 N 分钟」属于续看轨的副题，不是聚焦卡的描述。
        subtitle: subtitle,
        playSemanticLabel: '${l10n.corePlay} ${continueItem.title}',
        progress: continueItem.progressPercent / 100,
        heroId: _heroIdForVideo(
          id: continueItem.id,
          seriesId: continueItem.seriesId,
        ),
        onTap:
            () => context.push(
              movieDetailRouteFromIds(
                videoItemId: continueItem.id,
                seriesId: continueItem.seriesId,
              ),
            ),
        onPlay: () => context.push(moviePlayRoute(continueItem.id)),
      );
    }
    final recentItem = dashboard?.recentlyAdded.firstOrNull;
    if (recentItem != null) {
      return LibrarySpotlightCard(
        imageUrl: recentItem.posterUrl,
        chipLabel: l10n.videoHeroFeatured,
        title: recentItem.title,
        subtitle: _movieMetaSummary(recentItem),
        playSemanticLabel: '${l10n.corePlay} ${recentItem.title}',
        heroId: _heroIdForVideo(
          id: recentItem.id,
          seriesId: recentItem.seriesId,
        ),
        onTap: () => context.push(movieDetailRoute(recentItem)),
        onPlay: () => context.push(moviePlayRoute(recentItem.id)),
      );
    }
    return _buildBanner(l10n, albums, photos);
  }

  /// Movies 分段顶部 340dp Hero 大片卡（对齐原型 `.mx-hero.lb-feat`）。
  Widget _buildMoviesHeroCard(
    AppLocalizations l10n,
    AsyncValue<MovieDashboard> movies,
  ) {
    final dashboard = movies.asData?.value;
    if (dashboard == null) {
      return const SizedBox.shrink();
    }
    final continueItem = dashboard.continueWatching.firstOrNull;
    if (continueItem != null) {
      final pct = continueItem.progressPercent.clamp(0.0, 100.0).round();
      final catalogItem =
          dashboard.recentlyAdded
              .where((item) => item.id == continueItem.id)
              .firstOrNull;
      return LibraryMovieHeroCard(
        imageUrl: continueItem.posterUrl,
        badgeLabel: _libraryMovieQualityBadge(catalogItem),
        eyebrow: '${l10n.libraryContinueWatchingTitle} · $pct%',
        title: continueItem.title,
        // 原型 `.mx-hero-copy p` 是 `★ 评分 · 年份 · 时长 · 类型`。
        metaLine:
            catalogItem != null
                ? _movieMetaSummary(catalogItem)
                : libraryContinueDetail(l10n, continueItem),
        primaryLabel: l10n.videoHeroResume,
        secondaryLabel: l10n.desktopAllMovies,
        progress: continueItem.progressPercent / 100,
        onPrimary: () => context.push(moviePlayRoute(continueItem.id)),
        onSecondary: () => context.push('/video'),
      );
    }
    final recentItem = dashboard.recentlyAdded.firstOrNull;
    if (recentItem != null) {
      return LibraryMovieHeroCard(
        imageUrl: recentItem.posterUrl,
        badgeLabel: _libraryMovieQualityBadge(recentItem),
        eyebrow: l10n.videoHeroFeatured,
        title: recentItem.title,
        metaLine: _movieMetaSummary(recentItem),
        primaryLabel: l10n.corePlay,
        secondaryLabel: l10n.desktopAllMovies,
        onPrimary: () => context.push(moviePlayRoute(recentItem.id)),
        onSecondary: () => context.push('/video'),
      );
    }
    return const SizedBox.shrink();
  }

  /// 按真实视频分辨率生成质量徽标，缺失时隐藏，避免硬编码 `4K · HDR`。
  String? _libraryMovieQualityBadge(MovieVideoItem? item) {
    final height = item?.resolutionHeight;
    if (height == null || height <= 0) {
      return null;
    }
    if (height >= 2000) {
      return '4K';
    }
    if (height >= 1000) {
      return '1080P';
    }
    return '${height}P';
  }

  String _movieMetaSummary(MovieVideoItem item) {
    final runtime = item.runtimeSeconds;
    final mins = runtime != null && runtime > 0 ? '${runtime ~/ 60}m' : '';
    final rating =
        item.rating != null && item.rating! > 0
            ? '★ ${item.rating!.toStringAsFixed(1)}'
            : '';
    return [rating, item.year, mins].where((s) => s.isNotEmpty).join(' · ');
  }

  void _openPhotoPlace(PhotoGroup group) {
    final name = Uri.encodeQueryComponent(group.groupKey);
    context.push('/photos?tab=locations&location=$name');
  }

  /// 高分精选海报轨（Movies 分段第二轨，对齐原型 `Top picks`）。
  Widget _buildTopPicksRail(
    AppLocalizations l10n,
    AsyncValue<MovieDashboard> movies,
  ) {
    return movies.when(
      loading:
          () => MobileSkeletonBlock(height: libraryPosterRailHeight(context)),
      error: (_, _) => const SizedBox.shrink(),
      data: (dashboard) {
        final candidates = [...dashboard.recentlyAdded]
          ..sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
        final topPicks = candidates.take(8).toList(growable: false);
        if (topPicks.isEmpty) {
          return const SizedBox.shrink();
        }
        final usedHeroIds = _moviesSectionHeroIds(
          dashboard,
          isMoviesSegment: true,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LibrarySectionHeader(
              eyebrow: l10n.libraryMoviesTopPicksEyebrow,
              title: l10n.libraryMoviesTopPicks,
              actionLabel: l10n.portalMobileViewAll,
              onAction: () => context.push('/video?section=movies'),
            ),
            const SizedBox(height: 12),
            LibraryRail(
              height: libraryPosterRailHeight(context),
              children: [
                for (final item in topPicks)
                  LibraryPosterCard(
                    imageUrl: item.posterUrl,
                    title: item.title,
                    detail: _movieMetaSummary(item),
                    badgeLabel:
                        item.seriesId != null && item.seriesId!.isNotEmpty
                            ? l10n.videoSectionSeries
                            : null,
                    progress: null,
                    heroId: _claimHeroId(
                      usedHeroIds,
                      _heroIdForVideo(id: item.id, seriesId: item.seriesId),
                    ),
                    onTap: () => context.push(movieDetailRoute(item)),
                    onPlay: () => context.push(moviePlayRoute(item.id)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// 保留照片档 44×44+ 的影集横滑（Photos 分段中间段）。
  ///
  /// 原型这一栏恒在（没有相册时也要看得见入口），不能因为列表为空就整栏消失。
  Widget _buildAlbumsRail(
    AppLocalizations l10n,
    AsyncValue<List<PhotoAlbum>> albums,
  ) {
    final albumList = albums.asData?.value ?? const <PhotoAlbum>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          // 原型这一栏的眉标是 `COLLECTIONS`。
          eyebrow: l10n.libraryCollectionsEyebrow,
          title: l10n.photosTabAlbums,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/photos?tab=albums'),
        ),
        const SizedBox(height: 12),
        if (albumList.isEmpty)
          EnvEmptyState(
            icon: OmniIcons.image,
            title: l10n.photosNoAlbums,
            compact: true,
          )
        else
          LibraryRail(
            height: libraryAlbumRailHeight(context),
            children: [
              for (final album in albumList.take(10))
                LibraryAlbumCard(
                  imageUrl: album.coverUrl,
                  title: album.name,
                  detail: l10n.libraryBannerPhotoCount(album.photoCount),
                  onTap: () => context.push('/photos/albums/${album.id}'),
                ),
            ],
          ),
      ],
    );
  }

  /// 正在播放卡（音乐档顶部，样例 music-hero）。
  Widget _buildNowPlayingCard(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    final center = musicCenter.asData?.value;
    final track = center?.activeTrack;
    if (track == null) {
      return const SizedBox.shrink();
    }
    return _LibraryNowPlayingCard(
      eyebrow: l10n.musicDeckNowPlaying,
      title: track.title,
      subtitle: track.artistName,
      imageUrl: track.listCoverUrl ?? track.coverUrl,
      trackId: track.id,
      metadataDuration: Duration(seconds: track.durationSeconds ?? 0),
      onTap: () => context.push('/music/now-playing'),
    );
  }

  /// 最近曲目编号行（音乐档补充内容）。
  Widget _buildRecentTrackRows(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    final center = musicCenter.asData?.value;
    final items = center?.recentItems ?? const <MusicPlayableItem>[];
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    // 继续收听是一个队列：点击任意一行都从该行起播，并把整个可见列表入队。
    final recentItems = items.take(5).toList(growable: false);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final totalTracks =
        (center?.dashboard.trackCount ?? 0) > 0
            ? center!.dashboard.trackCount
            : (center?.tracks.length ?? items.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow: l10n.libraryCollectionEyebrow,
          title: isZh ? '最常播放' : 'Top tracks',
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/music'),
        ),
        const SizedBox(height: 4),
        for (final item in recentItems)
          _LibraryTrackRow(
            imageUrl: item.track.coverUrl,
            title: item.track.title,
            artistName: item.track.artistName,
            onTap:
                () => unawaited(
                  ref
                      .read(musicCenterControllerProvider.notifier)
                      .playItems(
                        recentItems,
                        startIndex: recentItems.indexOf(item),
                      ),
                ),
          ),
        if (totalTracks > 0) ...[
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final env = context.env;
              final solidSurface = LowPerfScope.isSolidSurface(context);
              final backdropVisual = BackdropVisualScope.of(context);
              final rowInk = backdropVisual.l1CardMutedInk(
                env,
                solidSurface: solidSurface,
              );
              return MobilePressable(
                semanticLabel:
                    isZh
                        ? '查看全部 $totalTracks 首'
                        : 'See all $totalTracks tracks',
                onTap: () => context.push('/music'),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: backdropVisual.l1CardDecoration(
                    env,
                    solidSurface: solidSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          isZh
                              ? '查看全部 $totalTracks 首'
                              : 'See all $totalTracks tracks',
                          style: TextStyle(
                            color: rowInk,
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 15,
                        color: rowInk,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  /// 记忆横幅：优先最新相册，其次最新照片；两者皆无则隐藏。
  Widget _buildBanner(
    AppLocalizations l10n,
    AsyncValue<List<PhotoAlbum>> albums,
    AsyncValue<PhotoDashboard> photos,
  ) {
    final albumList = albums.asData?.value ?? const <PhotoAlbum>[];
    final recentPhotos =
        photos.asData?.value.recentPhotos ?? const <PhotoItem>[];
    final album = albumList.isNotEmpty ? albumList.first : null;
    if (album != null && album.hasCover) {
      return LibraryFeatureBanner(
        imageUrl: album.coverUrl,
        eyebrow: l10n.libraryBannerEyebrow,
        title: album.name,
        detail: l10n.libraryBannerPhotoCount(album.photoCount),
        actionLabel: l10n.libraryOpenAlbum,
        onTap: () => context.push('/photos/albums/${album.id}'),
      );
    }
    if (recentPhotos.isNotEmpty) {
      final photo = recentPhotos.first;
      return LibraryFeatureBanner(
        imageUrl: photo.coverUrl,
        eyebrow: l10n.libraryBannerEyebrow,
        title: l10n.libraryRecentPhotosTitle,
        detail: l10n.libraryBannerPhotoCount(
          photos.asData?.value.totalPhotos ?? recentPhotos.length,
        ),
        actionLabel: l10n.portalMobileViewAll,
        onTap: () => context.push('/photos'),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildPhotosSection(
    AppLocalizations l10n,
    AsyncValue<PhotoDashboard> photos,
    LibrarySegment segment,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow:
              segment == LibrarySegment.all
                  ? l10n.libraryJustInEyebrow
                  : l10n.libraryCollectionEyebrow,
          title:
              segment == LibrarySegment.all
                  ? l10n.libraryRecentPhotosTitle
                  : l10n.portalDockPhotos,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/photos'),
        ),
        const SizedBox(height: 12),
        photos.when(
          loading:
              () => MobileSkeletonBlock(
                height: LibrarySpaceTier.resolve(context).mosaicHeight,
              ),
          error:
              (_, _) => EnvEmptyState(
                icon: OmniIcons.image,
                title: l10n.libraryEmptyPhotosTitle,
                message: l10n.libraryEmptyPhotosMessage,
                actionLabel: l10n.coreRetry,
                onAction:
                    () => unawaited(
                      ref.read(photoDashboardProvider.notifier).reload(),
                    ),
              ),
          data:
              (dashboard) => LibraryPhotoMosaic(
                photos: dashboard.recentPhotos,
                totalCount: dashboard.totalPhotos,
                maxTiles: segment == LibrarySegment.all ? 5 : 7,
                onOpenModule: () => context.push('/photos'),
              ),
        ),
      ],
    );
  }

  Widget _buildMoviesSection(
    AppLocalizations l10n,
    AsyncValue<MovieDashboard> movies,
    LibrarySegment segment,
  ) {
    final isMoviesSegment = segment == LibrarySegment.movies;
    final loaded = movies.asData?.value;
    if (loaded != null &&
        loaded.continueWatching.isEmpty &&
        loaded.recentlyAdded.isEmpty &&
        loaded.series.isEmpty) {
      // 原型是静态演示数据，没有空媒体库形态；移动端必须给出空态，否则影视
      // 分区整段消失（照片与音乐分区都有空态，影视不能是唯一没有的那个）。
      return EnvEmptyState(
        icon: OmniIcons.film,
        title: l10n.libraryEmptyMoviesTitle,
        message: l10n.libraryEmptyMoviesMessage,
        compact: true,
      );
    }
    if (loaded != null &&
        (isMoviesSegment
            ? loaded.continueWatching.isEmpty
            : loaded.continueWatching.length <= 1)) {
      // 原型 `filter !== "All" || resuming.length > 1`：All 段只在除首推外还有
      // 其余在看项时显示续看轨；Movies 段只要存在在看项即展示全部在看条目。
      return const SizedBox.shrink();
    }
    final spotlightId =
        loaded?.continueWatching.firstOrNull?.id ??
        loaded?.recentlyAdded.firstOrNull?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow:
              isMoviesSegment
                  ? l10n.libraryContinueEyebrow
                  : l10n.libraryPickUpEyebrow,
          title: l10n.libraryContinueWatchingTitle,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/video?section=continueWatching'),
        ),
        const SizedBox(height: 12),
        movies.when(
          loading: () => const MobileSkeletonBlock(height: 136),
          error:
              (_, _) => EnvEmptyState(
                icon: OmniIcons.film,
                title: l10n.libraryEmptyMoviesTitle,
                message: l10n.libraryEmptyMoviesMessage,
                actionLabel: l10n.coreRetry,
                onAction:
                    () => unawaited(ref.refresh(movieDashboardProvider.future)),
              ),
          data: (dashboard) {
            final usedHeroIds = <String>{
              if (!isMoviesSegment &&
                  dashboard.continueWatching.firstOrNull != null)
                _heroIdForVideo(
                  id: dashboard.continueWatching.first.id,
                  seriesId: dashboard.continueWatching.first.seriesId,
                )
              else if (!isMoviesSegment &&
                  dashboard.recentlyAdded.firstOrNull != null)
                _heroIdForVideo(
                  id: dashboard.recentlyAdded.first.id,
                  seriesId: dashboard.recentlyAdded.first.seriesId,
                ),
            };
            final continueItems = dashboard.continueWatching
                .where((item) => isMoviesSegment || item.id != spotlightId)
                .take(isMoviesSegment ? 10 : 6)
                .toList(growable: false);
            if (continueItems.isNotEmpty) {
              final isTabletRail = ResponsiveBreakpoints.isTabletViewport(
                MediaQuery.sizeOf(context),
              );
              return LibraryRail(
                height: isTabletRail ? 158 : 136,
                children: [
                  for (final item in continueItems)
                    LibraryContinueWideCard(
                      imageUrl: item.posterUrl,
                      title: item.title,
                      detail: libraryContinueDetail(l10n, item),
                      playSemanticLabel: '${l10n.corePlay} ${item.title}',
                      progress: item.progressPercent / 100,
                      heroId: _claimHeroId(
                        usedHeroIds,
                        _heroIdForVideo(id: item.id, seriesId: item.seriesId),
                      ),
                      onTap:
                          () => context.push(
                            movieDetailRouteFromIds(
                              videoItemId: item.id,
                              seriesId: item.seriesId,
                            ),
                          ),
                      onPlay: () => context.push(moviePlayRoute(item.id)),
                    ),
                ],
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }

  Widget _buildMusicSection(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
    LibrarySegment segment,
  ) {
    if (segment == LibrarySegment.music) {
      final loaded = musicCenter.asData?.value;
      if (loaded != null &&
          loaded.activeTrack == null &&
          (loaded.playlists.isNotEmpty ||
              loaded.albums.isNotEmpty ||
              loaded.tracks.isNotEmpty)) {
        return const SizedBox.shrink();
      }
      // 原型 Music 分段直接以 `.mu-now` 正在播放卡起头，顶部不重复叠 Music 栏标题。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (musicCenter.asData?.value.activeTrack != null)
            _buildNowPlayingCard(l10n, musicCenter),
          musicCenter.when(
            loading: () => const MobileSkeletonBlock(height: 92),
            error:
                (_, _) => EnvEmptyState(
                  icon: OmniIcons.music,
                  title: l10n.libraryEmptyMusicTitle,
                  message: l10n.libraryEmptyMusicMessage,
                  actionLabel: l10n.coreRetry,
                  onAction:
                      () => unawaited(
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .refresh(),
                      ),
                ),
            data: (center) {
              if (center.activeTrack != null ||
                  center.playlists.isNotEmpty ||
                  center.albums.isNotEmpty ||
                  center.tracks.isNotEmpty) {
                return const SizedBox.shrink();
              }
              return EnvEmptyState(
                icon: OmniIcons.music,
                title: l10n.libraryEmptyMusicTitle,
                message: l10n.libraryEmptyMusicMessage,
                compact: true,
              );
            },
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow:
              segment == LibrarySegment.music
                  ? l10n.libraryCollectionEyebrow
                  : l10n.libraryMadeForNowEyebrow,
          title:
              segment == LibrarySegment.music
                  ? l10n.mobileNavMusic
                  : l10n.libraryEveningListeningTitle,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/music'),
        ),
        const SizedBox(height: 12),
        // 失败必须给重试入口：此前 hasError 且列表为空会被渲染成"暂无音乐"，
        // 用户既看不到失败原因也没有恢复路径。
        musicCenter.when(
          loading:
              () =>
                  MobileSkeletonBlock(height: libraryAlbumRailHeight(context)),
          error:
              (_, _) => EnvEmptyState(
                icon: OmniIcons.music,
                title: l10n.libraryEmptyMusicTitle,
                message: l10n.libraryEmptyMusicMessage,
                actionLabel: l10n.coreRetry,
                onAction:
                    () => unawaited(
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .refresh(),
                    ),
              ),
          data: (center) {
            final albums = center.albums.take(10).toList();
            if (albums.isEmpty) {
              return EnvEmptyState(
                icon: OmniIcons.music,
                title: l10n.libraryEmptyMusicTitle,
                message: l10n.libraryEmptyMusicMessage,
                compact: true,
              );
            }
            return LibraryRail(
              height: libraryAlbumRailHeight(context),
              children: [
                for (final album in albums)
                  LibraryAlbumCard(
                    imageUrl: album.coverUrl,
                    title: album.title,
                    detail: album.artistName,
                    onTap: () {
                      unawaited(
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .openAlbum(album),
                      );
                      context.push('/music');
                    },
                    onPlay: () {
                      unawaited(
                        ref.read(musicPortalActionsProvider).playAlbum(album),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

String _heroIdForVideo({required String id, String? seriesId}) {
  if (seriesId != null && seriesId.isNotEmpty) {
    return seriesId;
  }
  return id;
}

String? _claimHeroId(Set<String> usedHeroIds, String candidate) {
  if (candidate.isEmpty || !usedHeroIds.add(candidate)) {
    return null;
  }
  return candidate;
}

Set<String> _moviesSectionHeroIds(
  MovieDashboard dashboard, {
  required bool isMoviesSegment,
}) {
  final limit = isMoviesSegment ? 10 : 6;
  if (dashboard.continueWatching.isNotEmpty) {
    return {
      for (final item in dashboard.continueWatching.take(limit))
        _heroIdForVideo(id: item.id, seriesId: item.seriesId),
    };
  }
  return {
    for (final item in dashboard.recentlyAdded.take(limit))
      _heroIdForVideo(id: item.id, seriesId: item.seriesId),
  };
}

class _LibraryPlacesSection extends ConsumerWidget {
  const _LibraryPlacesSection({required this.onSelectPlace});

  final ValueChanged<PhotoGroup> onSelectPlace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final groupsAsync = ref.watch(photoLocationGroupsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          // 原型这一栏的眉标是 `TRAVEL`。
          eyebrow: l10n.libraryTravelEyebrow,
          title: l10n.photosTabPlaces,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/photos?tab=locations'),
        ),
        const SizedBox(height: 12),
        groupsAsync.when(
          loading: () => const MobileSkeletonBlock(height: 184),
          error:
              (_, _) => EnvEmptyState(
                icon: OmniIcons.pin,
                title: l10n.photosNoPlaces,
                compact: true,
              ),
          data:
              (groups) => LibraryPlacesGrid(
                groups: groups,
                onSelectPlace: onSelectPlace,
              ),
        ),
      ],
    );
  }
}

/// Music 分段最近常听曲目行（对齐原型 `.lb-tracks`：46 r11 封面 + 13px 无衬线曲名）。
class _LibraryTrackRow extends StatelessWidget {
  const _LibraryTrackRow({
    required this.imageUrl,
    required this.title,
    required this.artistName,
    required this.onTap,
  });

  final String? imageUrl;
  final String title;
  final String artistName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: env.line07)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: 46,
                height: 46,
                child:
                    imageUrl != null && imageUrl!.isNotEmpty
                        ? PortalMediaThumbnail(
                          imageUrl: imageUrl!,
                          cacheHeight: 140,
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.zero,
                          fallback: ColoredBox(
                            color: env.surfaceTint,
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.music,
                                size: 18,
                                color: env.ink40,
                              ),
                            ),
                          ),
                        )
                        : ColoredBox(
                          color: env.surfaceTint,
                          child: Center(
                            child: OmniIcon(
                              icon: OmniIcons.music,
                              size: 18,
                              color: env.ink40,
                            ),
                          ),
                        ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Builder(
                builder: (context) {
                  final visual = BackdropVisualScope.of(context);
                  final shadows = visual.floatingShadows(env);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: visual.floatingInk(env),
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                          shadows: shadows,
                        ),
                      ),
                      if (artistName.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          artistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: visual.floatingMutedInk(env),
                            fontSize: AppTypography.labelSmall,
                            shadows: shadows,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            OmniIcon(
              icon: OmniIcons.play,
              size: 15,
              color: BackdropVisualScope.of(context).floatingMutedInk(env),
              filled: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// 正在播放卡：真实播放位置的唯一持有者。
///
/// 播放位置按流自持节流刷新，只重建本卡片。不得把逐 tick 变化的位置写进
/// 页面状态或整页监听的 Provider，否则每次 tick 都会重排整个媒体库列表。
class _LibraryNowPlayingCard extends ConsumerStatefulWidget {
  const _LibraryNowPlayingCard({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.trackId,
    required this.metadataDuration,
    required this.onTap,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final String? imageUrl;

  /// 当前曲目标识：切曲时用于归零并重新绑定播放器。
  final String trackId;

  /// 元数据时长：播放器尚未报出时长时的兜底总长。
  final Duration metadataDuration;

  final VoidCallback onTap;

  @override
  ConsumerState<_LibraryNowPlayingCard> createState() =>
      _LibraryNowPlayingCardState();
}

class _LibraryNowPlayingCardState
    extends ConsumerState<_LibraryNowPlayingCard> {
  /// 重绘节流：位置流按帧推送，卡片只需秒级观感。
  static const Duration _repaintInterval = Duration(milliseconds: 500);

  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  Duration _position = Duration.zero;
  Duration? _playerDuration;
  DateTime _lastPaint = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _bindPlayer();
  }

  @override
  void didUpdateWidget(covariant _LibraryNowPlayingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trackId == widget.trackId) {
      return;
    }
    _bindPlayer();
  }

  @override
  void dispose() {
    unawaited(_positionSubscription?.cancel());
    unawaited(_durationSubscription?.cancel());
    super.dispose();
  }

  void _bindPlayer() {
    final player = ref.read(musicPlaybackSessionProvider).player;
    unawaited(_positionSubscription?.cancel());
    unawaited(_durationSubscription?.cancel());
    _position = player.state.position;
    _playerDuration = player.state.duration;
    _lastPaint = DateTime.fromMillisecondsSinceEpoch(0);
    _positionSubscription = player.stream.position.listen((position) {
      final now = DateTime.now();
      if (now.difference(_lastPaint) < _repaintInterval) {
        return;
      }
      _lastPaint = now;
      if (!mounted) {
        return;
      }
      setState(() => _position = position);
    });
    _durationSubscription = player.stream.duration.listen((duration) {
      if (!mounted) {
        return;
      }
      setState(() => _playerDuration = duration);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reported = _playerDuration;
    final total =
        (reported != null && reported > Duration.zero)
            ? reported
            : widget.metadataDuration;
    final position =
        total > Duration.zero && _position > total ? total : _position;
    final progress =
        total.inMilliseconds <= 0
            ? 0.0
            : (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final isPlaying = ref.watch(
      musicPlaybackSessionProvider.select(
        (session) => session.player.state.playing,
      ),
    );
    final l10n = AppLocalizations.of(context);
    final coverUrl = widget.imageUrl?.trim() ?? '';
    return SampleNowPlayingCard(
      eyebrow: isPlaying ? widget.eyebrow : l10n.spatialResume,
      title: widget.title,
      subtitle: widget.subtitle,
      imageUrl: coverUrl,
      artworkBuilder:
          coverUrl.isNotEmpty
              ? (_) => PortalMediaThumbnail(
                imageUrl: coverUrl,
                cacheHeight: 320,
                fit: BoxFit.cover,
                borderRadius: BorderRadius.zero,
                fallback: ColoredBox(color: MobileEnvPalette.dark.stageSolid),
              )
              : null,
      progress: progress,
      progressText: '',
      isPlaying: isPlaying,
      onTogglePlay:
          () =>
              unawaited(ref.read(musicPortalActionsProvider).togglePlayback()),
      onTap: widget.onTap,
    );
  }
}

/// 媒体库影视分段的三个内容族（对齐原型 Films / Series / Anime 三轨）。
enum LibraryMovieKind { film, series, anime }

/// 动画/动漫判定：后端没有独立类型位，只能按题材标签识别。
bool _looksLikeAnime(Iterable<String> genres) {
  for (final genre in genres) {
    final normalized = genre.toLowerCase();
    if (normalized.contains('动画') ||
        normalized.contains('动漫') ||
        normalized.contains('animation') ||
        normalized.contains('anime')) {
      return true;
    }
  }
  return false;
}

/// 原型缺失的照片与音乐分区内容集中在此 mixin，避免页面协调器超出文件尺寸门限。
mixin _LibrarySpaceRestoredSections on ConsumerState<LibrarySpacePage> {
  /// 影视分段的 Films / Series / Anime 三轨。
  ///
  /// 电影取 `recentlyAdded` 里的影片条目；剧集与动漫取 `series`，
  /// 动漫按题材标签从剧集里再分出一轨（后端无独立类型位）。
  Widget _buildMoviesByKindRail(
    AppLocalizations l10n,
    AsyncValue<MovieDashboard> movies,
    LibraryMovieKind kind,
  ) {
    final dashboard = movies.asData?.value;
    if (dashboard == null) {
      return const SizedBox.shrink();
    }
    final (eyebrow, title) = switch (kind) {
      LibraryMovieKind.film => (
        l10n.libraryFeatureFilmsEyebrow,
        l10n.videoSectionFilms,
      ),
      LibraryMovieKind.series => (
        l10n.libraryTvSeriesEyebrow,
        l10n.videoSectionSeries,
      ),
      LibraryMovieKind.anime => (
        l10n.libraryFromYourShelfEyebrow,
        l10n.videoSectionAnime,
      ),
    };
    final films =
        kind == LibraryMovieKind.film
            ? dashboard.recentlyAdded
                .where(
                  (item) =>
                      item.mediaType.toUpperCase() == 'MOVIE' &&
                      !_looksLikeAnime(item.genres),
                )
                .take(10)
                .toList(growable: false)
            : const <MovieVideoItem>[];
    final seriesList =
        kind == LibraryMovieKind.film
            ? const <MovieSeries>[]
            : dashboard.series
                .where(
                  (item) =>
                      kind == LibraryMovieKind.anime
                          ? _looksLikeAnime(item.genres)
                          : !_looksLikeAnime(item.genres),
                )
                .take(10)
                .toList(growable: false);
    if (films.isEmpty && seriesList.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow: eyebrow,
          title: title,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/video'),
        ),
        const SizedBox(height: 12),
        LibraryRail(
          height: libraryPosterRailHeight(context),
          children: [
            for (final item in films)
              LibraryPosterCard(
                imageUrl: item.posterUrl,
                title: item.title,
                detail: _restoredMovieMetaSummary(item),
                onTap: () => context.push(movieDetailRoute(item)),
                onPlay: () => context.push(moviePlayRoute(item.id)),
              ),
            for (final item in seriesList)
              LibraryPosterCard(
                imageUrl: item.posterUrl,
                title: item.title,
                detail: _restoredSeriesMetaSummary(item),
                onTap: () => context.push('/video/series/${item.id}'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhotoFavoritesSection(
    AppLocalizations l10n,
    AsyncValue<PhotoDashboard> photos,
  ) {
    final dashboard = photos.asData?.value;
    final favorites = dashboard?.favoritePhotos ?? const <PhotoItem>[];
    // 原型这一栏整体包在 `favPhotos.length > 0` 里：没有收藏就整栏不出现，
    // 而不是渲染一个「还没有收藏」的空态占位。
    if (favorites.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          // 原型这一栏的眉标是 `HEARTED`，不是通用的「你的收藏」。
          eyebrow: l10n.libraryHeartedEyebrow,
          title: l10n.photosTabFavorites,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/photos?tab=favorites'),
        ),
        const SizedBox(height: 12),
        LibraryPhotoMosaic(
          photos: favorites,
          totalCount: null,
          maxTiles: 4,
          source: PhotoBrowseSource.favorites,
          onOpenModule: () => context.push('/photos?tab=favorites'),
        ),
      ],
    );
  }

  Widget _buildRecentlyAddedMovies(
    AppLocalizations l10n,
    AsyncValue<MovieDashboard> movies, {
    required bool excludeSpotlight,
  }) {
    return movies.when(
      loading:
          () => MobileSkeletonBlock(height: libraryPosterRailHeight(context)),
      error: (_, _) => const SizedBox.shrink(),
      data: (dashboard) {
        final excluded = <String>{
          for (final item in dashboard.continueWatching) item.id,
          if (excludeSpotlight && dashboard.continueWatching.isEmpty)
            if (dashboard.recentlyAdded.firstOrNull != null)
              dashboard.recentlyAdded.first.id,
        };
        final items = dashboard.recentlyAdded
            .where((item) => !excluded.contains(item.id))
            .take(10)
            .toList(growable: false);
        if (items.isEmpty) {
          return const SizedBox.shrink();
        }
        final usedHeroIds = <String>{
          for (final item in dashboard.continueWatching)
            _heroIdForVideo(id: item.id, seriesId: item.seriesId),
          if (excludeSpotlight && dashboard.continueWatching.isEmpty)
            if (dashboard.recentlyAdded.firstOrNull != null)
              _heroIdForVideo(
                id: dashboard.recentlyAdded.first.id,
                seriesId: dashboard.recentlyAdded.first.seriesId,
              ),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LibrarySectionHeader(
              // 原型以 `RECENTLY ADDED` 为眉标、`New movies` 为标题。
              eyebrow: l10n.libraryRecentlyAddedEyebrow,
              title: l10n.libraryNewMoviesTitle,
              actionLabel: l10n.portalMobileViewAll,
              onAction: () => context.push('/video?section=recent'),
            ),
            const SizedBox(height: 12),
            LibraryRail(
              height: libraryPosterRailHeight(context),
              children: [
                for (final item in items)
                  LibraryPosterCard(
                    imageUrl: item.posterUrl,
                    title: item.title,
                    detail: _restoredMovieMetaSummary(item),
                    badgeLabel:
                        item.seriesId != null && item.seriesId!.isNotEmpty
                            ? l10n.videoSectionSeries
                            : null,
                    heroId: _claimHeroId(
                      usedHeroIds,
                      _heroIdForVideo(id: item.id, seriesId: item.seriesId),
                    ),
                    onTap: () => context.push(movieDetailRoute(item)),
                    onPlay: () => context.push(moviePlayRoute(item.id)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildMusicPlaylistsRail(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    final center = musicCenter.asData?.value;
    final platformState = ref.watch(musicPlatformLibraryProvider).asData?.value;
    if (center == null && platformState == null) {
      return const SizedBox.shrink();
    }
    final localPlaylists = center?.playlists ?? const [];
    final onlinePlaylists = platformState?.playlists ?? const [];
    final hasAnyPlaylists =
        localPlaylists.isNotEmpty || onlinePlaylists.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow: l10n.libraryYourCollectionsEyebrow,
          title: l10n.musicDeckPlaylists,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/music'),
        ),
        const SizedBox(height: 12),
        if (!hasAnyPlaylists)
          // 原型 `.lb-pl-empty`：仅在本地与已绑定平台均无歌单时显示创建入口。
          MobilePressable(
            semanticLabel: l10n.libraryCreateFirstPlaylist,
            onTap: () => context.push('/music'),
            child: Builder(
              builder: (context) {
                final env = context.env;
                final solidSurface = LowPerfScope.isSolidSurface(context);
                final backdropVisual = BackdropVisualScope.of(context);
                final cardInk = backdropVisual.l1CardInk(
                  env,
                  solidSurface: solidSurface,
                );
                final cardMuted = backdropVisual.l1CardMutedInk(
                  env,
                  solidSurface: solidSurface,
                );
                return DecoratedBox(
                  decoration: backdropVisual.l1CardDecoration(
                    env,
                    solidSurface: solidSurface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: env.accent.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: OmniIcon(
                            icon: OmniIcons.music,
                            size: 20,
                            color: cardInk,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.libraryCreateFirstPlaylist,
                                style: TextStyle(
                                  color: cardInk,
                                  fontSize: AppTypography.bodyLarge,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.libraryCollectYourFavourites,
                                style: TextStyle(
                                  color: cardMuted,
                                  fontSize: AppTypography.labelSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: env.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            Localizations.localeOf(context).languageCode == 'zh'
                                ? '新建 +'
                                : 'New +',
                            style: TextStyle(
                              color: env.onAccentDeep,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          )
        else
          LibraryRail(
            height: libraryAlbumRailHeight(context),
            children: [
              for (final playlist in localPlaylists.take(10))
                LibraryAlbumCard(
                  imageUrl: playlist.coverUrl,
                  title: playlist.name,
                  detail: l10n.musicDeckTrackCount(playlist.trackCount),
                  onTap: () {
                    unawaited(
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .openPlaylist(playlist),
                    );
                    context.push('/music');
                  },
                ),
              for (final playlist in onlinePlaylists.take(10))
                LibraryAlbumCard(
                  imageUrl:
                      platformState?.coverUrlForPlaylist(playlist) ??
                      playlist.coverUrl,
                  title: playlist.name,
                  detail: l10n.musicDeckTrackCount(playlist.trackCount ?? 0),
                  onTap: () => context.push('/music'),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildMusicAlbumsRail(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    return musicCenter.when(
      loading:
          () => MobileSkeletonBlock(height: libraryAlbumRailHeight(context)),
      error: (_, _) => const SizedBox.shrink(),
      data: (center) {
        final albums = center.albums.take(10).toList(growable: false);
        if (albums.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LibrarySectionHeader(
              eyebrow: l10n.libraryListenNowEyebrow,
              title: l10n.musicNavAlbums,
              actionLabel: l10n.portalMobileViewAll,
              onAction: () => context.push('/music'),
            ),
            const SizedBox(height: 12),
            LibraryRail(
              height: libraryAlbumRailHeight(context),
              children: [
                for (final album in albums)
                  LibraryAlbumCard(
                    imageUrl: album.coverUrl,
                    title: album.title,
                    detail: album.artistName,
                    onTap: () {
                      unawaited(
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .openAlbum(album),
                      );
                      context.push('/music');
                    },
                    onPlay: () {
                      unawaited(
                        ref.read(musicPortalActionsProvider).playAlbum(album),
                      );
                    },
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildMusicArtistsRail(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    return musicCenter.when(
      loading:
          () => MobileSkeletonBlock(height: libraryAlbumRailHeight(context)),
      error: (_, _) => const SizedBox.shrink(),
      data: (center) {
        final artists = center.artists.take(10).toList(growable: false);
        if (artists.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LibrarySectionHeader(
              eyebrow: l10n.libraryPeopleYouListenToEyebrow,
              title: l10n.musicNavArtists,
              actionLabel: l10n.portalMobileViewAll,
              onAction: () => context.push('/music'),
            ),
            const SizedBox(height: 12),
            LibraryRail(
              height: libraryAlbumRailHeight(context),
              children: [
                for (final artist in artists)
                  Builder(
                    builder: (context) {
                      final fallbackCover =
                          center.tracks
                              .where((t) => t.artistName == artist.name)
                              .map((t) => t.listCoverUrl)
                              .whereType<String>()
                              .where((u) => u.isNotEmpty)
                              .firstOrNull;
                      final coverUrl =
                          artist.avatarUrl?.isNotEmpty == true
                              ? artist.avatarUrl
                              : fallbackCover;
                      return LibraryAlbumCard(
                        imageUrl: coverUrl,
                        title: artist.name,
                        detail: l10n.musicDeckTrackCount(artist.trackCount),
                        onTap: () {
                          unawaited(
                            ref
                                .read(musicCenterControllerProvider.notifier)
                                .openArtist(artist),
                          );
                          context.push('/music');
                        },
                      );
                    },
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildFavoriteTrackRows(
    AppLocalizations l10n,
    AsyncValue<MusicCenterState> musicCenter,
  ) {
    final tracks = musicCenter.asData?.value.tracks
        .where((track) => track.favorite)
        .take(5)
        .toList(growable: false);
    if (tracks == null || tracks.isEmpty) {
      return const SizedBox.shrink();
    }
    final favoriteItems = tracks.map(MusicPlayableItem.local).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow: l10n.libraryHeartedEyebrow,
          title: l10n.musicDeckFavorites,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/music'),
        ),
        const SizedBox(height: 4),
        for (var index = 0; index < favoriteItems.length; index++)
          _LibraryTrackRow(
            imageUrl: favoriteItems[index].track.listCoverUrl,
            title: favoriteItems[index].track.title,
            artistName: favoriteItems[index].track.artistName,
            onTap:
                () => unawaited(
                  ref
                      .read(musicCenterControllerProvider.notifier)
                      .playItems(favoriteItems, startIndex: index),
                ),
          ),
      ],
    );
  }

  /// 媒体库 → 电影页签「待看（Watchlist）」轨道（对齐原型 Library.tsx:101-103）。
  Widget _buildMoviesWatchlistRail(AppLocalizations l10n) {
    final items = ref.watch(movieWatchlistProvider);
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow: isZh ? '待看清单' : 'WATCHLIST',
          title: l10n.desktopMoviesWatchlist,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/video?section=watchlist'),
        ),
        const SizedBox(height: 12),
        LibraryRail(
          height: libraryPosterRailHeight(context),
          children: [
            for (final item in items.take(10))
              LibraryPosterCard(
                imageUrl: item.posterUrl,
                title: item.title,
                detail: _restoredMovieMetaSummary(item),
                progress: null,
                onTap: () => context.push(movieDetailRoute(item)),
                onPlay: () => context.push(moviePlayRoute(item.id)),
              ),
          ],
        ),
      ],
    );
  }

  /// 媒体库 → 电影页签「我的收藏（Favorites）」轨道（对齐原型 Library.tsx:101-103）。
  Widget _buildMoviesFavoritesRail(AppLocalizations l10n) {
    final state = ref.watch(movieCenterControllerProvider).asData?.value;
    final favMovies = state?.favoriteItems ?? const <MovieVideoItem>[];
    final favSeries = state?.favoriteSeries ?? const <MovieSeries>[];
    if (favMovies.isEmpty && favSeries.isEmpty) {
      return const SizedBox.shrink();
    }
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LibrarySectionHeader(
          eyebrow: isZh ? '收藏' : 'FAVORITES',
          title: l10n.videoSectionFavorites,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.push('/video?section=favorites'),
        ),
        const SizedBox(height: 12),
        LibraryRail(
          height: libraryPosterRailHeight(context),
          children: [
            for (final item in favMovies.take(8))
              LibraryPosterCard(
                imageUrl: item.posterUrl,
                title: item.title,
                detail: _restoredMovieMetaSummary(item),
                progress: null,
                onTap: () => context.push(movieDetailRoute(item)),
                onPlay: () => context.push(moviePlayRoute(item.id)),
              ),
            for (final series in favSeries.take(6))
              LibraryPosterCard(
                imageUrl: series.posterUrl,
                title: series.title,
                detail: _restoredSeriesMetaSummary(series),
                progress: null,
                onTap: () => context.push(movieSeriesDetailRoute(series.id)),
                onPlay: () => context.push(movieSeriesDetailRoute(series.id)),
              ),
          ],
        ),
      ],
    );
  }
}

String _restoredMovieMetaSummary(MovieVideoItem item) {
  final runtime = item.runtimeSeconds;
  final mins = runtime != null && runtime > 0 ? '${runtime ~/ 60}m' : '';
  final rating =
      item.rating != null && item.rating! > 0
          ? '★ ${item.rating!.toStringAsFixed(1)}'
          : '';
  return [
    rating,
    item.year,
    mins,
  ].where((value) => value.isNotEmpty).join(' · ');
}

String _restoredSeriesMetaSummary(MovieSeries item) {
  final rating =
      item.rating != null && item.rating! > 0
          ? '★ ${item.rating!.toStringAsFixed(1)}'
          : '';
  final year = item.firstAirDate?.year.toString() ?? '';
  return [rating, year].where((value) => value.isNotEmpty).join(' · ');
}
