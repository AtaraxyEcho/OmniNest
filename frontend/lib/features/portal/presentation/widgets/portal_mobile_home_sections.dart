part of 'portal_mobile_shell.dart';

/// 站内封面必须带 Bearer 才能取到：统一交给 [PortalMediaThumbnail]，
/// 走通用网络图会拿到 401，表现为封面整块空白。
Widget _authCoverBuilder(BuildContext context, String url) =>
    PortalMediaThumbnail(
      imageUrl: url,
      fit: BoxFit.cover,
      borderRadius: BorderRadius.zero,
      fallback: ColoredBox(color: context.env.surfaceTint),
    );

/// 续看副题：优先「剩 N 分钟」，否则退回百分比。
String _continueDetailLabel(
  AppLocalizations l10n,
  int durationSeconds,
  int positionSeconds,
  double progressPercent,
) {
  if (durationSeconds > 0 &&
      positionSeconds >= 0 &&
      durationSeconds > positionSeconds) {
    final minutes = ((durationSeconds - positionSeconds) / 60).round();
    if (minutes > 0) {
      return l10n.libraryMinutesLeft(minutes);
    }
  }
  final percent = progressPercent.round();
  return percent > 0 ? '$percent%' : '';
}

/// Home 四个高频空间入口（对齐原型 `.home-shortcuts` 手机四列档）。
///
/// 每格自上而下：32×32 r11 图标舱 → 11px 名称 → 15px 计数；
/// 计数取真实仪表盘（影视=电影+剧集、照片=总量、音乐=曲目、阅读=条目）。
class _SpatialShortcutGrid extends ConsumerWidget {
  const _SpatialShortcutGrid({this.compactLandscape = false});

  /// 手机横屏左栏紧凑版（对齐 `foundation.css:217-220`）。
  final bool compactLandscape;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final numberFormat = NumberFormat.decimalPattern();
    final movieData = ref.watch(portalMovieDashboardProvider).asData?.value;
    final movieStats = movieData?.stats;
    final movieCount =
        movieStats == null
            ? null
            : movieStats.movieCount + movieStats.seriesCount;
    final movieDetail =
        movieData != null && movieData.continueWatching.isNotEmpty
            ? '${movieData.continueWatching.length} ${l10n.readerStatsInProgress}'
            : null;
    final photoData = ref.watch(portalPhotoDashboardProvider).asData?.value;
    final photoCount = photoData?.totalPhotos;
    final photoDetail =
        photoData != null && photoData.totalAlbums > 0
            ? '${photoData.totalAlbums} ${l10n.photosTabAlbums}'
            : null;
    final musicData = ref.watch(portalMusicSnapshotProvider).asData?.value;
    final trackCount = musicData?.trackCount;
    final musicDetail =
        musicData != null && musicData.recentTracks.isNotEmpty
            ? l10n.musicDeckTrackCount(musicData.recentTracks.length)
            : null;
    final readerData = ref.watch(portalReaderDashboardProvider).asData?.value;
    final bookCount = readerData?.overview.totalItems;
    final readerDetail =
        readerData != null && readerData.continueReading.isNotEmpty
            ? '${readerData.continueReading.length} ${l10n.readerStatsInProgress}'
            : null;
    final shortcuts = <
      ({
        String label,
        OmniIconsData icon,
        String route,
        int? count,
        String? detail,
      })
    >[
      (
        label: l10n.moduleMoviesTitle,
        icon: OmniIcons.film,
        route: '/video',
        count: movieCount,
        detail: movieDetail,
      ),
      (
        label: l10n.mobileNavMusic,
        icon: OmniIcons.music,
        route: '/music',
        count: trackCount,
        detail: musicDetail,
      ),
      (
        label: l10n.portalDockPhotos,
        icon: OmniIcons.image,
        route: '/photos',
        count: photoCount,
        detail: photoDetail,
      ),
      (
        label: l10n.mobileNavReader,
        icon: OmniIcons.book,
        route: '/reader',
        count: bookCount,
        detail: readerDetail,
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < shortcuts.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            Expanded(
              child: Builder(
                builder: (context) {
                  final solidSurface = LowPerfScope.isSolidSurface(context);
                  final backdropVisual = BackdropVisualScope.of(context);
                  final crystal = backdropVisual.isLightGlassOverDarkWallpaper(
                    env,
                    solidSurface: solidSurface,
                  );
                  final cardInk = backdropVisual.l1CardInk(
                    env,
                    solidSurface: solidSurface,
                  );
                  final cardMuted = backdropVisual.l1CardMutedInk(
                    env,
                    solidSurface: solidSurface,
                  );
                  return MobilePressable(
                    semanticLabel:
                        '${shortcuts[index].label} '
                        '${shortcuts[index].count ?? '—'}',
                    onTap: () {
                      final route = shortcuts[index].route;
                      // /reader 属于壳内分支走 go；影视/音乐/照片属于壳外全屏模块页，
                      // 必须 push 以保留壳层状态与返回首页路径。
                      if (route == '/reader') {
                        context.go(route);
                      } else {
                        unawaited(context.push(route));
                      }
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(19),
                      child: Container(
                        padding:
                            compactLandscape
                                ? const EdgeInsets.fromLTRB(4, 10, 4, 8)
                                : const EdgeInsets.fromLTRB(6, 12, 6, 10),
                        decoration:
                            crystal
                                ? backdropVisual.l1CardDecoration(
                                  env,
                                  solidSurface: solidSurface,
                                  borderRadius: BorderRadius.circular(19),
                                )
                                : BoxDecoration(
                                  color:
                                      solidSurface
                                          ? env.surfaceGlass
                                          : isLight
                                          ? env.surfaceGlass
                                          : env.stage.withValues(alpha: 0.56),
                                  borderRadius: BorderRadius.circular(19),
                                  border: Border.all(
                                    color:
                                        solidSurface ? env.line09 : env.line10,
                                  ),
                                ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: compactLandscape ? 28 : 32,
                              height: compactLandscape ? 28 : 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    crystal
                                        ? MobileSurfaceTokens.crystalGlassFill
                                        : env.line09,
                                borderRadius: BorderRadius.circular(
                                  compactLandscape ? 9 : 11,
                                ),
                              ),
                              child: OmniIcon(
                                icon: shortcuts[index].icon,
                                size: compactLandscape ? 15 : 17,
                                color: cardInk,
                              ),
                            ),
                            SizedBox(height: compactLandscape ? 3 : 6),
                            Text(
                              shortcuts[index].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: cardMuted,
                                fontSize: AppTypography.labelSmall,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              shortcuts[index].count == null
                                  ? '—'
                                  : numberFormat.format(shortcuts[index].count),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: cardInk,
                                // ignore: font_size_whitelist
                                fontSize: compactLandscape ? 18 : 15,
                                fontWeight: FontWeight.w500,
                                height: 1.15,
                              ),
                            ),
                            if (!compactLandscape &&
                                (shortcuts[index].detail?.isNotEmpty ??
                                    false)) ...[
                              const SizedBox(height: 2),
                              Text(
                                shortcuts[index].detail!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: cardMuted,
                                  fontSize: AppTypography.labelNano,
                                  height: 1.15,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 「从上次读到的地方继续」：续看宽幅卡与继续阅读卡同轨（对齐原型 Home 的 Continue 轨）。
class _SpatialContinueSections extends ConsumerWidget {
  const _SpatialContinueSections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final movie = ref.watch(portalMovieDashboardProvider).asData?.value;
    final reader = ref.watch(portalReaderDashboardProvider).asData?.value;
    final movies = movie?.continueWatching.take(4).toList() ?? const [];
    // 对齐原型 Home Continue 轨：影视续看后最多跟 1 本在读书籍，保持轨面紧凑。
    final reading = reader?.continueReading.take(1).toList() ?? const [];
    if (movies.isEmpty && reading.isEmpty) {
      return const SizedBox.shrink();
    }
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SpatialHomeSectionHeading(
          eyebrow: l10n.libraryPickUpEyebrow,
          title: l10n.spatialResume,
          actionLabel: l10n.portalMobileViewAll,
          onAction: () => context.go(isTablet ? '/tablet/movies' : '/library'),
        ),
        const SizedBox(height: 12),
        Builder(
          builder: (context) {
            final size = MediaQuery.sizeOf(context);
            final isTablet = size.width >= 700 && size.height > 480;
            final baseHeight = isTablet ? 168.0 : 134.0;
            final scaledHeight = math.max(
              baseHeight,
              MobileLayoutTokens.scaleHeight(context, isTablet ? 156.0 : 124.0),
            );
            return SampleRail(
              height: scaledHeight,
              children: [
                for (final item in movies)
                  SampleWideCard(
                    imageUrl: item.posterUrl,
                    title: item.title,
                    subtitle: _continueDetailLabel(
                      l10n,
                      item.durationSeconds,
                      item.positionSeconds,
                      item.progressPercent,
                    ),
                    progress: item.progressPercent / 100,
                    imageBuilder: (url) => _authCoverBuilder(context, url),
                    onTap:
                        () => context.push(
                          movieDetailRouteFromIds(
                            videoItemId: item.id,
                            seriesId: item.seriesId,
                          ),
                        ),
                    onPlay: () => context.push(moviePlayRoute(item.id)),
                  ),
                for (final item in reading)
                  SampleBookCard(
                    // 站内书籍/漫画封面是鉴权接口：必须走 AuthCoverImage，
                    // 通用网络图会拿到 401，表现为整块空白。
                    cover: AuthCoverImage(
                      itemId: item.id,
                      coverUrl: item.coverUrl,
                      thumbnailWidth: 300,
                      fit: BoxFit.cover,
                      fallback: ColoredBox(color: context.env.surfaceTint),
                    ),
                    eyebrow: l10n.readerSpaceContinueEyebrow,
                    title: item.title,
                    author: item.authorName ?? '',
                    progress: item.progressPercent ?? 0,
                    progressLabel:
                        '${((item.progressPercent ?? 0) * 100).round()}%',
                    onTap: () => context.push('/reader/items/${item.id}'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Home 聆听栏：优先呈现当前精选专辑，再接真实的最近曲目。
class _SpatialListeningSection extends ConsumerWidget {
  const _SpatialListeningSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final music = ref.watch(portalMusicSnapshotProvider).asData?.value;
    final rawTracks = music?.recentTracks ?? const [];
    final album = music?.featuredAlbum;
    // 按专辑名去重，避免同一张专辑的多首曲目在 Home 聆听轨重复出现；
    // 同时对齐原型移除封面播放角标，保持画面安静克制。
    final seenAlbums = <String>{
      if (album != null && album.title.isNotEmpty) album.title.toLowerCase(),
    };
    final tracks = [
      for (final track in rawTracks)
        if (seenAlbums.add(
          (track.albumTitle.isNotEmpty ? track.albumTitle : track.id)
              .toLowerCase(),
        ))
          track,
    ].take(8).toList(growable: false);
    if (album == null && tracks.isEmpty && music?.featuredTrack == null) {
      return const SizedBox.shrink();
    }
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SpatialHomeSectionHeading(
          eyebrow: l10n.libraryMadeForNowEyebrow,
          title: l10n.libraryRecentListeningTitle,
          actionLabel: l10n.portalMobileViewAll,
          onAction:
              () =>
                  isTablet
                      ? context.go('/tablet/music')
                      : context.push('/music'),
        ),
        const SizedBox(height: 12),
        // 专辑卡是方形封面 + 两行文字，平板档放宽至 168dp，轨高随字号缩放。
        SampleRail(
          height: MobileLayoutTokens.scaleHeight(context, isTablet ? 228 : 192),
          children: [
            if (album != null)
              SampleAlbumCard(
                size: isTablet ? 168 : 132,
                imageUrl: album.listCoverUrl ?? album.coverUrl,
                title: album.title,
                subtitle: album.artistName,
                imageBuilder: (url) => _authCoverBuilder(context, url),
                onTap:
                    () =>
                        isTablet
                            ? context.go('/tablet/music')
                            : context.push('/music'),
              ),
            for (final track in tracks)
              SampleAlbumCard(
                size: isTablet ? 168 : 132,
                imageUrl: track.listCoverUrl ?? track.coverUrl,
                title:
                    track.albumTitle.isNotEmpty
                        ? track.albumTitle
                        : track.title,
                subtitle: track.artistName,
                imageBuilder: (url) => _authCoverBuilder(context, url),
                onTap: () {
                  unawaited(
                    ref
                        .read(portalMusicActionsProvider)
                        .playTrackById(track.id),
                  );
                  unawaited(context.push('/music/now-playing'));
                },
              ),
            if (album == null && tracks.isEmpty && music?.featuredTrack != null)
              SampleAlbumCard(
                size: isTablet ? 168 : 132,
                imageUrl:
                    music!.featuredTrack!.listCoverUrl ??
                    music.featuredTrack!.coverUrl,
                title: music.featuredTrack!.title,
                subtitle: music.featuredTrack!.artistName,
                imageBuilder: (url) => _authCoverBuilder(context, url),
                onTap:
                    () => unawaited(
                      ref
                          .read(portalMusicActionsProvider)
                          .playTrackById(music.featuredTrack!.id),
                    ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Home 最近照片轨：样例用 `.lb-album` 132 方形卡 + 标题 + 地点，
/// 最多 8 张，点选后保留最近照片的浏览序列。
class _SpatialRecentPhotosSection extends ConsumerWidget {
  const _SpatialRecentPhotosSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final photos =
        ref.watch(portalPhotoDashboardProvider).asData?.value.recentPhotos ??
        const <PhotoItem>[];
    if (photos.isEmpty) {
      return const SizedBox.shrink();
    }
    final localizations = MaterialLocalizations.of(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SpatialHomeSectionHeading(
          eyebrow: l10n.libraryJustInEyebrow,
          title: l10n.libraryRecentPhotosTitle,
          actionLabel: l10n.portalMobileViewAll,
          onAction:
              () =>
                  isTablet
                      ? context.go('/tablet/photos')
                      : context.push('/photos'),
        ),
        const SizedBox(height: 12),
        SampleRail(
          height: MobileLayoutTokens.scaleHeight(context, isTablet ? 216 : 176),
          children: [
            for (final photo in photos.take(8))
              LayoutBuilder(
                builder:
                    (tileContext, _) => PhotoTransitionSourceVisibility(
                      photoId: photo.id,
                      sourceRadius: 15,
                      child: SampleAlbumCard(
                        size: isTablet ? 168 : 132,
                        imageUrl: photo.coverUrl,
                        title: photo.title,
                        // 样例副题是拍摄地点；后端未回传地点时退回拍摄日期。
                        subtitle:
                            photo.dateTaken == null
                                ? ''
                                : localizations.formatShortDate(
                                  photo.dateTaken!,
                                ),
                        titleFontSize: 12,
                        artToTitleGap: 8,
                        imageBuilder:
                            (url) => _authCoverBuilder(tileContext, url),
                        onTap: () {
                          ref
                              .read(photoBrowseScopeProvider.notifier)
                              .set(photos, PhotoBrowseSource.library);
                          final cover = photo.coverUrl;
                          if (cover != null &&
                              cover.isNotEmpty &&
                              !photo.isVideo) {
                            final renderObject = tileContext.findRenderObject();
                            if (renderObject is RenderBox &&
                                renderObject.hasSize) {
                              final origin = renderObject.localToGlobal(
                                Offset.zero,
                              );
                              final side = math.min(
                                renderObject.size.width,
                                ResponsiveBreakpoints.isTabletViewport(
                                      MediaQuery.sizeOf(context),
                                    )
                                    ? 168.0
                                    : 132.0,
                              );
                              PhotoTransitionRegistry.capture(
                                context: tileContext,
                                photoId: photo.id,
                                imageUrl: cover,
                                cacheKey: photo.coverCacheKey,
                                sourceRadius: 15,
                                sourceRect: Rect.fromLTWH(
                                  origin.dx,
                                  origin.dy,
                                  side,
                                  side,
                                ),
                              );
                            }
                          }
                          context.push('/photos/${photo.id}');
                        },
                      ),
                    ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Home 最近文件列表（样例 `.home-list`）：32×32 r10 图标舱 + 13px 文件名 + 11px 大小。
class _SpatialRecentFilesSection extends ConsumerWidget {
  const _SpatialRecentFilesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final files =
        ref.watch(fileRecentEntriesProvider).asData?.value ?? const [];
    final recent = files
        .where((file) => !file.isFolder)
        .take(3)
        .toList(growable: false);
    if (recent.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SpatialEyebrowHeading(
          eyebrow: l10n.spatialRecentFiles,
          actionLabel: l10n.mobileNavFiles,
          onAction: () => context.go('/files'),
        ),
        for (final file in recent)
          _HomeListRow(
            icon: _homeFileKindIcon(file.mimeType),
            iconSize: 16,
            title: file.name,
            trailing: formatFileSize(file.sizeBytes),
            onTap:
                () =>
                    file.isFolder
                        ? context.go('/files')
                        : context.push(
                          '/files/preview/${Uri.encodeComponent(file.id)}',
                        ),
          ),
      ],
    );
  }
}

/// 样例按文件种类给图标：视频→胶片、音频→音符、图片→图片、其余→书本。
OmniIconsData _homeFileKindIcon(String? mimeType) {
  final mime = mimeType ?? '';
  if (mime.startsWith('video/')) {
    return OmniIcons.film;
  }
  if (mime.startsWith('audio/')) {
    return OmniIcons.music;
  }
  if (mime.startsWith('image/')) {
    return OmniIcons.image;
  }
  return OmniIcons.book;
}

/// Home Activity：样例 `.home-list.act` 逐条活动，图标舱 + 标题/描述 + 时间。
class _SpatialActivitySection extends ConsumerWidget {
  const _SpatialActivitySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final activity = ref.watch(notificationRecentPreviewProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SpatialEyebrowHeading(
          eyebrow: l10n.desktopActivity,
          actionLabel: l10n.notificationTitle,
          onAction: () => context.push('/notifications'),
        ),
        activity.when(
          loading: () => const MobileSkeletonBlock(height: 64),
          error:
              (_, _) => EnvEmptyState(
                icon: OmniIcons.clock,
                title: l10n.errorOperationFailed,
                actionLabel: l10n.coreRetry,
                onAction:
                    () => unawaited(
                      ref.refresh(notificationRecentPreviewProvider.future),
                    ),
                compact: true,
              ),
          data: (items) {
            if (items.isEmpty) {
              return _HomeListRow(
                icon: OmniIcons.clock,
                iconSize: 15,
                title: l10n.notificationEmpty,
                subtitle: l10n.notificationEmptyHint,
                onTap: () => context.push('/notifications'),
              );
            }
            return Column(
              children: [
                for (final item in items.take(3))
                  _SpatialActivityItem(notification: item),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SpatialActivityItem extends StatelessWidget {
  const _SpatialActivityItem({required this.notification});

  final NotificationDto notification;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suppliedTitle = notification.title?.trim();
    final title =
        suppliedTitle?.isNotEmpty == true
            ? suppliedTitle!
            : synthesizedNotificationText(notification, l10n) ??
                notificationTypeLabel(notification.type, l10n);
    final suppliedMessage = notification.message?.trim();
    final subtitle =
        suppliedMessage?.isNotEmpty == true
            ? suppliedMessage!
            : notificationTypeDescription(notification.type, l10n) ?? '';
    return _HomeListRow(
      icon: _notificationHomeIcon(notification.type),
      iconSize: 15,
      title: title,
      subtitle: subtitle,
      trailing: formatNotificationTime(context, notification.createdAt),
      onTap: () => context.push('/notifications'),
    );
  }
}

/// 样例活动行的图标按活动种类给：导入完成→图片、转码就绪→胶片、
/// 分享被打开→分享、播放列表更新→音符；其余回落到铃铛。
OmniIconsData _notificationHomeIcon(String type) {
  return switch (type) {
    'MEDIA_AUTO_IMPORT_COMPLETED' => OmniIcons.image,
    'MEDIA_SCRAPED' => OmniIcons.film,
    'SHARE_ACCESS' || 'SHARE_ACCESSED' => OmniIcons.share,
    'TASK_COMPLETED' => OmniIcons.check,
    'TASK_FAILED' => OmniIcons.info,
    'QUOTA_WARNING' => OmniIcons.cloud,
    'NEW_DEVICE_LOGIN' ||
    'PASSWORD_CHANGED' ||
    'SECURITY_THREAT' ||
    'SECURITY_SCAN_FAILED' => OmniIcons.shield,
    _ => OmniIcons.bell,
  };
}

/// 样例 `.section-heading`：只有 11px 大写眉标，右侧可选 40dp 文字动作。
class _SpatialEyebrowHeading extends StatelessWidget {
  const _SpatialEyebrowHeading({
    required this.eyebrow,
    this.actionLabel,
    this.onAction,
  });

  final String eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    final shadows = backdropVisual.floatingShadows(env);
    final actionInk = backdropVisual.floatingWhite70(env);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              eyebrow.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: backdropVisual.floatingEyebrowInk(env),
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.65,
                height: 1.45,
                shadows: shadows,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: actionInk,
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  shadows: shadows,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(actionLabel!),
                  const SizedBox(width: 1),
                  OmniIcon(icon: OmniIcons.chevron, size: 16, color: actionInk),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 样例 `.home-list` 行：32×32 r10 图标舱 + 13px 标题（可带 11px 描述）+ 尾部 11px 文本。
class _HomeListRow extends StatelessWidget {
  const _HomeListRow({
    required this.icon,
    required this.title,
    this.iconSize = 16,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final OmniIconsData icon;
  final double iconSize;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    final ink = backdropVisual.floatingInk(env);
    final muted = backdropVisual.floatingMutedInk(env);
    final shadows = backdropVisual.floatingShadows(env);
    final iconBg =
        backdropVisual.active && backdropVisual.shouldUseLightInkOnBody(env)
            ? MobileEnvPalette.dark.line12
            : env.line09;
    final divider =
        backdropVisual.active && backdropVisual.shouldUseLightInkOnBody(env)
            ? MobileEnvPalette.dark.line09
            : env.line07;
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: divider)),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: OmniIcon(icon: icon, size: iconSize, color: ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w500,
                      shadows: shadows,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: AppTypography.labelSmall,
                        shadows: shadows,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null && trailing!.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                trailing!,
                maxLines: 1,
                style: TextStyle(
                  color: muted,
                  fontSize: AppTypography.labelSmall,
                  shadows: shadows,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 统一轻量栏目标题：eyebrow + 衬线标题与右侧「查看全部」形成原型的 editorial 层级。
class _SpatialHomeSectionHeading extends StatelessWidget {
  const _SpatialHomeSectionHeading({
    required this.title,
    this.eyebrow,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? eyebrow;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final shadows = backdropVisual.floatingShadows(env);
    final pillInk = backdropVisual.actionPillInk(
      env,
      solidSurface: solidSurface,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                Text(
                  eyebrow!.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: backdropVisual.floatingGroupLabelInk(env),
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    height: 1.45,
                    shadows: shadows,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: backdropVisual.floatingInk(env),
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  // 原型 `.mx-sect-head h2` 是 24px 衬线。
                  fontSize: AppTypography.headlineSmall,
                  height: 1.0,
                  shadows: shadows,
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          Builder(
            builder: (context) {
              final size = MediaQuery.sizeOf(context);
              final isTablet = size.width >= 700 && size.height > 480;
              final tb = isTablet ? TabletV2Tokens.of(context) : null;
              final fg = isTablet ? tb!.panelInk2 : pillInk;
              final bg =
                  isTablet
                      ? (tb!.panelColor ??
                          tb.panelGradient?.colors.first ??
                          backdropVisual.actionPillFill(
                            env,
                            solidSurface: solidSurface,
                          ))
                      : backdropVisual.actionPillFill(
                        env,
                        solidSurface: solidSurface,
                      );
              final border =
                  isTablet
                      ? tb!.panelBorder
                      : backdropVisual.actionPillBorder(
                        env,
                        solidSurface: solidSurface,
                      );
              return TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  backgroundColor: bg,
                  foregroundColor: fg,
                  side: BorderSide(color: border),
                  minimumSize: Size(48, isTablet ? 36 : 32),
                  padding: EdgeInsets.symmetric(horizontal: isTablet ? 14 : 11),
                  shape: const StadiumBorder(),
                  textStyle: TextStyle(
                    fontSize:
                        isTablet
                            ? AppTypography.bodySmall
                            : AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(actionLabel!),
                    const SizedBox(width: 2),
                    OmniIcon(icon: OmniIcons.chevron, size: 14, color: fg),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
