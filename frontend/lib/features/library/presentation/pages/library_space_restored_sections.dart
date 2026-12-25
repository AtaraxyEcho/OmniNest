part of 'library_space_page.dart';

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
