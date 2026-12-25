part of 'music_deck_content.dart';

class _TrackSection extends ConsumerWidget {
  const _TrackSection({
    required this.title,
    required this.subtitle,
    required this.items,
    required this.center,
    this.isRecentSection = false,
    this.favoritesBanner = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<MusicPlayableItem> items;
  final MusicCenterState center;
  final bool isRecentSection;
  final bool favoritesBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final header =
        (favoritesBanner && hosted)
            ? _HostedFavoritesBanner(
              // 原型 .mu-fav-head 固定「Liked songs」头卡，而非分区页签标题。
              title: l10n.musicFavoritesHeadTitle,
              countLabel: l10n.musicDeckTrackCount(items.length),
              playLabel: l10n.musicPlay,
              onPlay:
                  items.isEmpty
                      ? null
                      : () {
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .playItems(items, startIndex: 0);
                        context.push('/music/now-playing');
                      },
            )
            : _ContentHeader(
              title: title,
              subtitle: subtitle,
              trailing:
                  isRecentSection
                      ? TextButton(
                        onPressed: () => context.push('/music/history'),
                        child: Text(l10n.musicHistoryViewAll),
                      )
                      : null,
            );
    final trackList = MusicDeckTrackList(
      items: items,
      scrollable: true,
      currentPlayableKey: center.currentItem?.playableKey,
      isPlaying: center.isPlaying,
      headerSlivers:
          hosted
              ? [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [header, const SizedBox(height: 12)],
                  ),
                ),
              ]
              : const <Widget>[],
      onPlay: (index) {
        ref
            .read(musicCenterControllerProvider.notifier)
            .playItems(items, startIndex: index);
        if (hosted) {
          context.push('/music/now-playing');
        }
      },
      onMore:
          hosted
              ? (item) => unawaited(
                showMusicHostedTrackActionsSheet(
                  context,
                  ref,
                  item: item,
                  center: center,
                  onSectionChanged: (_) {},
                  onOpenCollection: (_) {},
                ),
              )
              : null,
      onToggleFavorite: _favoriteHandler(context, ref),
      onDelete: _deleteTrackHandler(context, ref),
      onEnqueue: _enqueueTrackHandler(context, ref),
      onAddToPlaylist: _addToPlaylistHandler(context, ref),
    );
    // 托管移动端直接复用 MusicDeckTrackList 的 Sliver 虚拟化滚动，消除单层 ListView 全量构造。
    if (hosted) {
      return trackList;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 12),
        Expanded(child: trackList),
      ],
    );
  }
}

class _CollectionDetailHeader extends StatelessWidget {
  const _CollectionDetailHeader({
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.source,
    required this.onBack,
    required this.onPlay,
    this.eyebrow,
    this.detailSubtitle,
    this.onShuffle,
    this.onEnqueue,
  });

  final String title;
  final String subtitle;
  final String? imageUrl;
  final MusicPlatform source;
  final VoidCallback onBack;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  final VoidCallback? onEnqueue;

  /// 原型详情页的 PLAYLIST / ALBUM 眉标与「N tracks · 时长」副行。
  final String? eyebrow;
  final String? detailSubtitle;

  @override
  Widget build(BuildContext context) {
    if (MobileShellScope.isHosted(context)) {
      return _buildHostedHeader(context);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final hosted = MobileShellScope.isHosted(context);
        final identity = Row(
          children: [
            if (!hosted) ...[
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              SizedBox(width: compact ? 4 : 8),
            ],
            SizedBox.square(
              dimension: compact ? 56 : 72,
              child: MusicDeckArtwork(title: title, imageUrl: imageUrl),
            ),
            SizedBox(width: compact ? 10 : 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.musicColors.onSurface,
                      fontSize: compact ? 18 : 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      MusicDeckSourceBadge(platform: source),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.musicColors.onSurfaceVariant,
                            fontSize: AppTypography.bodySmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
        final shuffleButton = IconButton(
          tooltip: AppLocalizations.of(context).musicShuffle,
          onPressed: onShuffle,
          icon:
              hosted
                  ? const OmniIcon(icon: OmniIcons.shuffle, size: 20)
                  : const Icon(Icons.shuffle_rounded),
          color:
              hosted
                  ? context.env.inkMuted
                  : context.musicColors.onSurfaceVariant,
        );
        final queueButton = IconButton(
          tooltip: AppLocalizations.of(context).musicAddToQueue,
          onPressed: onEnqueue,
          icon:
              hosted
                  ? const OmniIcon(icon: OmniIcons.queue, size: 20)
                  : const Icon(Icons.queue_music_rounded),
          color:
              hosted
                  ? context.env.inkMuted
                  : context.musicColors.onSurfaceVariant,
        );
        final playButton = MusicPlaybackButton(
          onPressed: onPlay,
          isPlaying: false,
          tooltip: AppLocalizations.of(context).musicPlay,
          buttonSize:
              compact
                  ? MusicPlaybackButtonSize.compact
                  : MusicPlaybackButtonSize.regular,
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              identity,
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [shuffleButton, queueButton, playButton],
                ),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: identity),
            const SizedBox(width: 8),
            shuffleButton,
            queueButton,
            const SizedBox(width: 6),
            playButton,
          ],
        );
      },
    );
  }

  Widget _buildHostedHeader(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final isTablet = MediaQuery.sizeOf(context).width >= 700;
    final artSize = isTablet ? 200.0 : 182.0;
    final artwork = Container(
      width: artSize,
      height: artSize,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: MusicDeckArtwork(
          title: title,
          imageUrl: imageUrl,
          borderRadius: 0,
        ),
      ),
    );
    final actions = Row(
      mainAxisAlignment:
          isTablet ? MainAxisAlignment.start : MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          enabled: onPlay != null,
          child: Material(
            color: onPlay != null ? env.accent : env.surfaceRaised,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onPlay,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(
                      icon: OmniIcons.play,
                      size: 15,
                      filled: true,
                      color: onPlay != null ? env.onAccentDeep : env.inkMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.musicPlay,
                      style: TextStyle(
                        color: onPlay != null ? env.onAccentDeep : env.inkMuted,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          enabled: onShuffle != null,
          child: Material(
            color: env.surfaceTint,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onShuffle,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OmniIcon(icon: OmniIcons.shuffle, size: 16, color: env.ink),
                    const SizedBox(width: 7),
                    Text(
                      l10n.musicShuffle,
                      style: TextStyle(
                        color: env.ink,
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final metaColumn = Column(
      crossAxisAlignment:
          isTablet ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Text(
          (eyebrow ?? l10n.musicCollectionEyebrowPlaylist).toUpperCase(),
          style: TextStyle(
            color:
                env.brightness == Brightness.light ? env.accentInk : env.accent,
            fontSize: AppTypography.labelMicro,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: isTablet ? TextAlign.start : TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            color: env.ink,
            // ignore: font_size_whitelist
            fontSize: isTablet ? 36 : 30,
            height: 1.05,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          detailSubtitle ?? subtitle,
          textAlign: isTablet ? TextAlign.start : TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: env.inkMuted,
            fontSize: AppTypography.bodySmall,
          ),
        ),
        const SizedBox(height: 16),
        actions,
      ],
    );
    // 原型 Music.tsx:67-73 & tablet.css:171-180：无重框包裹的无边框大封面 Hero；平板切为左右双栏。
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isTablet ? 12 : 20,
        isTablet ? 12 : 8,
        isTablet ? 12 : 20,
        isTablet ? 18 : 12,
      ),
      child:
          isTablet
              ? Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  artwork,
                  const SizedBox(width: 24),
                  Expanded(child: metaColumn),
                ],
              )
              : Column(
                children: [artwork, const SizedBox(height: 18), metaColumn],
              ),
    );
  }
}

class _CollectionDetail extends ConsumerWidget {
  const _CollectionDetail({
    required this.selection,
    required this.center,
    required this.platform,
    required this.onBack,
    required this.onOpenCollection,
    super.key,
  });

  final MusicDeckCollectionSelection selection;
  final MusicCenterState center;
  final MusicPlatformLibraryState platform;
  final VoidCallback onBack;

  /// 从歌手详情点专辑时要切换外层集合视图，光改中心状态界面仍停在原地。
  final ValueChanged<MusicDeckCollectionSelection> onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (
      title,
      subtitle,
      imageUrl,
      source,
      items,
      loading,
    ) = switch (selection) {
      LocalMusicDeckCollection(:final playlist) => (
        playlist.name,
        playlist.description ??
            AppLocalizations.of(context).musicDeckLocalPlaylist,
        playlist.listCoverUrl,
        MusicPlatform.local,
        center.selectedPlaylist?.id == playlist.id
            ? center.selectedPlaylistTracks
                .map(MusicPlayableItem.local)
                .toList(growable: false)
            : const <MusicPlayableItem>[],
        center.selectedPlaylist?.id != playlist.id,
      ),
      OnlineMusicDeckCollection(:final playlist) => (
        playlist.name,
        playlist.ownerName,
        platform.coverUrlForPlaylist(playlist),
        MusicPlatform.fromApiValue(playlist.platform),
        (platform
                    .playlistTracks['${playlist.platform}:${playlist.playlistId}']
                    ?.items ??
                const <OnlineTrack>[])
            .map(MusicPlayableItem.online)
            .toList(growable: false),
        platform.loadingPlaylistKeys.contains(
          '${playlist.platform}:${playlist.playlistId}',
        ),
      ),
      DailyRecommendationMusicDeckCollection(:final recommendation) => (
        AppLocalizations.of(context).musicDailyRecommendationTitle,
        AppLocalizations.of(
          context,
        ).musicDailyRecommendationTrackCount(recommendation.tracks.length),
        recommendation.listCoverUrl,
        MusicPlatform.fromApiValue(recommendation.platform),
        recommendation.tracks
            .map(MusicPlayableItem.online)
            .toList(growable: false),
        false,
      ),
      AlbumMusicDeckCollection(:final album) => (
        album.title,
        album.artistName,
        album.listCoverUrl,
        MusicPlatform.local,
        center.selectedAlbum?.id == album.id
            ? center.selectedAlbumTracks
                .map(MusicPlayableItem.local)
                .toList(growable: false)
            : const <MusicPlayableItem>[],
        center.selectedAlbum?.id != album.id,
      ),
      ArtistMusicDeckCollection(:final artist) => (
        artist.name,
        AppLocalizations.of(context).musicDeckTrackCount(artist.trackCount),
        artist.listCoverUrl,
        MusicPlatform.local,
        center.selectedArtist?.id == artist.id
            ? center.selectedArtistTracks
                .map(MusicPlayableItem.local)
                .toList(growable: false)
            : const <MusicPlayableItem>[],
        center.selectedArtist?.id != artist.id,
      ),
      OnlineAlbumMusicDeckCollection(
        :final platform,
        :final title,
        :final artistName,
        :final coverUrl,
        :final tracks,
      ) =>
        (
          title,
          artistName,
          coverUrl,
          platform,
          tracks.map(MusicPlayableItem.online).toList(growable: false),
          false,
        ),
      OnlineArtistMusicDeckCollection(
        :final platform,
        :final name,
        :final coverUrl,
        :final tracks,
      ) =>
        (
          name,
          AppLocalizations.of(context).musicDeckTrackCount(tracks.length),
          coverUrl,
          platform,
          tracks.map(MusicPlayableItem.online).toList(growable: false),
          false,
        ),
    };
    final queueSource = switch (selection) {
      LocalMusicDeckCollection(:final playlist) => MusicQueueSource(
        kind: MusicQueueSourceKind.playlist,
        id: playlist.id,
        title: playlist.name,
      ),
      AlbumMusicDeckCollection(:final album) => MusicQueueSource(
        kind: MusicQueueSourceKind.album,
        id: album.id,
        title: album.title,
      ),
      ArtistMusicDeckCollection(:final artist) => MusicQueueSource(
        kind: MusicQueueSourceKind.artist,
        id: artist.id,
        title: artist.name,
      ),
      _ => const MusicQueueSource(),
    };
    // 在线歌单只展示已加载页：入队前由播放命令补齐整表。
    final platformPlaylist = switch (selection) {
      OnlineMusicDeckCollection(:final playlist) => playlist,
      _ => null,
    };
    final playlistKey =
        platformPlaylist == null
            ? null
            : '${platformPlaylist.platform}:${platformPlaylist.playlistId}';
    final canLoadMorePlaylistTracks =
        playlistKey != null &&
        (platform.playlistTracks[playlistKey]?.hasMore ?? false);
    final playlistTracksLoadingMore =
        playlistKey != null &&
        platform.appendingPlaylistKeys.contains(playlistKey);
    void playAt(int index) {
      final centerNotifier = ref.read(musicCenterControllerProvider.notifier);
      if (platformPlaylist != null) {
        unawaited(
          centerNotifier.playPlatformPlaylist(
            platformPlaylist,
            startItem: items[index],
            source: queueSource,
          ),
        );
        if (MobileShellScope.isHosted(context)) {
          context.push('/music/now-playing');
        }
        return;
      }
      if (center.detailPaging.hasMore) {
        // 播放队列按来源全量重建：本地详情滚动窗口未满时先补齐全量再入队。
        unawaited(() async {
          final List<MusicTrack> complete = await switch (selection) {
            LocalMusicDeckCollection() =>
              centerNotifier.ensureCompletePlaylistTracks(),
            AlbumMusicDeckCollection() =>
              centerNotifier.ensureCompleteAlbumTracks(),
            ArtistMusicDeckCollection() =>
              centerNotifier.ensureCompleteArtistTracks(),
            _ => Future.value(const <MusicTrack>[]),
          };
          final target = items[index];
          final completeItems = complete
              .map<MusicPlayableItem>(MusicPlayableItem.local)
              .toList(growable: false);
          final startIndex = completeItems.indexWhere(
            (candidate) => candidate.playableKey == target.playableKey,
          );
          await centerNotifier.playItems(
            completeItems,
            startIndex: startIndex < 0 ? 0 : startIndex,
            source: queueSource,
          );
        }());
        if (MobileShellScope.isHosted(context)) {
          context.push('/music/now-playing');
        }
        return;
      }
      unawaited(
        centerNotifier.playItems(items, startIndex: index, source: queueSource),
      );
      if (MobileShellScope.isHosted(context)) {
        context.push('/music/now-playing');
      }
    }

    final hosted = MobileShellScope.isHosted(context);
    final header = _CollectionDetailHeader(
      title: title,
      subtitle: subtitle,
      eyebrow: switch (selection) {
        AlbumMusicDeckCollection() || OnlineAlbumMusicDeckCollection() =>
          AppLocalizations.of(context).musicCollectionEyebrowAlbum,
        ArtistMusicDeckCollection() || OnlineArtistMusicDeckCollection() =>
          AppLocalizations.of(context).musicNavArtists,
        _ => AppLocalizations.of(context).musicCollectionEyebrowPlaylist,
      },
      detailSubtitle: () {
        final displayCount =
            items.isNotEmpty
                ? items.length
                : (platformPlaylist?.trackCount ?? 0);
        final countLabel = AppLocalizations.of(
          context,
        ).musicDeckTrackCount(displayCount);
        if (items.isEmpty) {
          return countLabel;
        }
        final totalDuration = Duration(
          seconds: items.fold<int>(
            0,
            (sum, item) => sum + (item.track.durationSeconds ?? 0),
          ),
        );
        return '$countLabel · ${_formatShortDuration(totalDuration)}';
      }(),
      imageUrl: imageUrl,
      source: source,
      onBack: onBack,
      onPlay: items.isEmpty ? null : () => playAt(0),
      onShuffle:
          items.isEmpty
              ? null
              : () {
                final shuffled = List<MusicPlayableItem>.of(items)..shuffle();
                unawaited(
                  ref
                      .read(musicCenterControllerProvider.notifier)
                      .playItems(shuffled, startIndex: 0, source: queueSource),
                );
                if (hosted) {
                  context.push('/music/now-playing');
                }
              },
      onEnqueue:
          items.isEmpty
              ? null
              : () {
                final notifier = ref.read(
                  musicCenterControllerProvider.notifier,
                );
                for (final item in items) {
                  notifier.enqueue(item);
                }
              },
    );
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final currentSelection = selection;
    final localPlaylist =
        currentSelection is LocalMusicDeckCollection
            ? currentSelection.playlist
            : null;
    final deletePlaylistSliver =
        hosted && localPlaylist != null
            ? SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final playlist = localPlaylist;
                    final confirmed = await showMobileConfirmSheet(
                      context,
                      title: isZh ? '删除歌单' : 'Delete playlist',
                      message:
                          isZh
                              ? '确认删除歌单「${playlist.name}」？歌单内曲目文件不会被删除。'
                              : 'Delete playlist "${playlist.name}"? Track files will remain in your library.',
                      confirmLabel: l10n.coreDelete,
                      destructive: true,
                    );
                    if (!confirmed || !context.mounted) return;
                    try {
                      await ref
                          .read(musicCenterControllerProvider.notifier)
                          .deletePlaylist(playlist);
                      if (context.mounted) {
                        onBack();
                      }
                    } on Exception catch (error) {
                      if (context.mounted) {
                        showOmniFeedback(
                          context,
                          failureToast(
                            l10n,
                            isZh ? '删除歌单失败' : 'Failed to delete playlist',
                            error,
                          ),
                          severity: OmniFeedbackSeverity.error,
                        );
                      }
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.env.statusDanger,
                    side: BorderSide(
                      color: context.env.statusDanger.withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: OmniIcon(
                    icon: OmniIcons.trash,
                    size: 16,
                    color: context.env.statusDanger,
                  ),
                  label: Text(isZh ? '删除歌单' : 'Delete playlist'),
                ),
              ),
            )
            : null;
    final hostedHeaderSlivers =
        hosted
            ? <Widget>[
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: 16),
                    if (selection case ArtistMusicDeckCollection(:final artist))
                      _ArtistAlbumsShelf(
                        artistId: artist.id,
                        onOpenAlbum:
                            (album) => onOpenCollection(
                              AlbumMusicDeckCollection(album),
                            ),
                      ),
                  ],
                ),
              ),
            ]
            : const <Widget>[];
    final trackList =
        loading && items.isEmpty
            ? (hosted
                ? CustomScrollView(
                  slivers: [
                    ...hostedHeaderSlivers,
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                    if (deletePlaylistSliver != null) deletePlaylistSliver,
                  ],
                )
                : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                ))
            : (hosted && platformPlaylist != null && items.isEmpty)
            ? CustomScrollView(
              slivers: [
                ...hostedHeaderSlivers,
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OmniIcon(
                          icon: OmniIcons.music,
                          size: 36,
                          color: context.env.inkMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.musicNoTracks,
                          style: TextStyle(
                            color: context.env.ink,
                            fontSize: AppTypography.titleSmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isZh
                              ? '未能获取该在线歌单曲目，请检查平台登录状态或点击重试。'
                              : 'Unable to load tracks for this online playlist. Check your platform connection or retry.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.env.inkMuted,
                            fontSize: AppTypography.bodySmall,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed:
                              () => unawaited(
                                ref
                                    .read(musicPlatformLibraryProvider.notifier)
                                    .loadPlaylistTracks(
                                      platformPlaylist,
                                      forceRefresh: true,
                                    ),
                              ),
                          style: FilledButton.styleFrom(
                            backgroundColor: context.env.accent,
                            foregroundColor: context.env.onAccentDeep,
                          ),
                          child: Text(l10n.desktopRetry),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
            : MusicDeckTrackList(
              items: items,
              scrollable: true,
              currentPlayableKey: center.currentItem?.playableKey,
              isPlaying: center.isPlaying,
              headerSlivers: hostedHeaderSlivers,
              footerSlivers: [
                if (deletePlaylistSliver != null) deletePlaylistSliver,
              ],
              onPlay: playAt,
              onMore:
                  hosted
                      ? (item) => unawaited(
                        showMusicHostedTrackActionsSheet(
                          context,
                          ref,
                          item: item,
                          center: center,
                          onSectionChanged: (_) {},
                          onOpenCollection: onOpenCollection,
                        ),
                      )
                      : null,
              onReachEnd: () {
                if (platformPlaylist != null) {
                  if (canLoadMorePlaylistTracks) {
                    unawaited(
                      ref
                          .read(musicPlatformLibraryProvider.notifier)
                          .loadMorePlaylistTracks(platformPlaylist),
                    );
                  }
                  return;
                }
                if (center.detailPaging.hasMore &&
                    !center.detailPaging.loadingMore) {
                  final notifier = ref.read(
                    musicCenterControllerProvider.notifier,
                  );
                  unawaited(switch (selection) {
                    LocalMusicDeckCollection() =>
                      notifier.loadMorePlaylistTracks(),
                    AlbumMusicDeckCollection() =>
                      notifier.loadMoreAlbumTracks(),
                    ArtistMusicDeckCollection() =>
                      notifier.loadMoreArtistTracks(),
                    _ => Future.value(),
                  });
                }
              },
              footer:
                  (playlistTracksLoadingMore || center.detailPaging.loadingMore)
                      ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : null,
              onToggleFavorite: _favoriteHandler(context, ref),
              onDelete:
                  selection is LocalMusicDeckCollection
                      ? _removeFromPlaylistHandler(context, ref)
                      : _deleteTrackHandler(context, ref),
              onEnqueue: _enqueueTrackHandler(context, ref),
              onAddToPlaylist: _addToPlaylistHandler(context, ref),
            );
    // 托管移动端复用 MusicDeckTrackList 的 Sliver 虚拟化与分页回调，消除 ListView 退化与分页断链。
    if (hosted) {
      return trackList;
    }
    return Column(
      children: [
        header,
        const SizedBox(height: 18),
        if (selection case ArtistMusicDeckCollection(:final artist))
          _ArtistAlbumsShelf(
            artistId: artist.id,
            onOpenAlbum:
                (album) => onOpenCollection(AlbumMusicDeckCollection(album)),
          ),
        Expanded(child: trackList),
      ],
    );
  }
}

Future<void> _confirmStartScan(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final confirmed =
      MobileShellScope.isHosted(context)
          ? await showMobileConfirmSheet(
            context,
            title: l10n.musicStartScan,
            message: l10n.musicScanConfirmMessage,
            confirmLabel: l10n.musicStartScan,
            cancelLabel: l10n.musicCancel,
          )
          : await showWorkstationDialog<bool>(
            context: context,
            builder:
                (dialogContext) => AlertDialog(
                  title: Text(l10n.musicStartScan),
                  content: Text(l10n.musicScanConfirmMessage),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(l10n.musicCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(l10n.musicStartScan),
                    ),
                  ],
                ),
          );
  if (confirmed != true || !context.mounted) {
    return;
  }
  await ref.read(musicScanJobControllerProvider.notifier).startScan();
}

Future<void> _confirmScrapeLibrary(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final confirmed =
      MobileShellScope.isHosted(context)
          ? await showMobileConfirmSheet(
            context,
            title: l10n.musicScrapeLibraryConfirmTitle,
            message: l10n.musicScrapeLibraryConfirmMessage,
            confirmLabel: l10n.musicScrapeLibrary,
            cancelLabel: l10n.musicCancel,
          )
          : await showWorkstationDialog<bool>(
            context: context,
            builder:
                (dialogContext) => AlertDialog(
                  title: Text(l10n.musicScrapeLibraryConfirmTitle),
                  content: Text(l10n.musicScrapeLibraryConfirmMessage),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: Text(l10n.musicCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      child: Text(l10n.musicScrapeLibrary),
                    ),
                  ],
                ),
          );
  if (confirmed != true || !context.mounted) {
    return;
  }
  try {
    await ref
        .read(musicCenterControllerProvider.notifier)
        .scrapeLibrary(force: true);
  } on Exception {
    // 命令层已把失败写入中心状态 errorMessage，由页面统一展示。
  }
}

/// 托管 Home（样例 MusicModule Home 段）：NOW PLAYING 卡 + 每日/收藏
/// 专辑轨 + 编号衬线续听行。
Widget _hostedHomeBody(
  BuildContext context,
  WidgetRef ref, {
  required AppLocalizations l10n,
  required MusicCenterState center,
  required List<MusicDeckCoverItem> covers,
  required List<MusicPlayableItem> recent,
  required Set<MusicPlatform> sources,
  required bool dailyVisible,
  required ValueChanged<MusicDeckSection> onSectionChanged,
  required ValueChanged<MusicDeckCollectionSelection> onOpenCollection,
  required ValueChanged<MusicDeckLibraryView> onLibraryViewChanged,
}) {
  final track = center.activeTrack;
  final player = ref.watch(musicAudioPlaybackProvider);
  final duration =
      track == null
          ? Duration.zero
          : Duration(seconds: track.durationSeconds ?? 0);
  final controller = ref.read(musicCenterControllerProvider.notifier);
  return SingleChildScrollView(
    padding: const EdgeInsets.only(bottom: 96),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (track != null)
          // 进度跟随播放会话的实时位置，而不是恒为 0:00。
          MusicThrottledPositionBuilder(
            player: player,
            builder:
                (context, position) => _HostedMusicNowHero(
                  eyebrow:
                      center.isPlaying
                          ? l10n.musicDeckNowPlaying
                          : (Localizations.localeOf(context).languageCode ==
                                  'zh'
                              ? '已暂停'
                              : 'PAUSED'),
                  title: track.title,
                  subtitle:
                      track.albumTitle.trim().isEmpty
                          ? track.artistName
                          : '${track.artistName} · ${track.albumTitle}',
                  imageUrl: track.coverUrl,
                  isPlaying: center.isPlaying,
                  progress:
                      duration.inMilliseconds > 0
                          ? (position.inMilliseconds / duration.inMilliseconds)
                              .clamp(0.0, 1.0)
                          : 0,
                  playTooltip:
                      center.isPlaying ? l10n.musicPause : l10n.musicPlay,
                  onTap: () => context.push('/music/now-playing'),
                  onTogglePlay: () {
                    OmniHaptic.tap();
                    unawaited(controller.togglePlayback());
                  },
                ),
          ),
        if (dailyVisible) ...[
          const SizedBox(height: 24),
          // 每日推荐用在线平台的推荐结果；没有推荐时才整栏隐藏。
          _DailyRecommendationSection(
            recommendation: ref.watch(musicDailyRecommendationProvider),
            onOpenCollection: onOpenCollection,
          ),
        ],
        const SizedBox(height: 24),
        _MusicSectionHeader(
          eyebrow: l10n.musicDeckYourCollections,
          title: l10n.musicNavPlaylists,
          action: _MusicSectionAction(
            label: l10n.musicViewAllSimple,
            onTap: () => onSectionChanged(MusicDeckSection.playlists),
          ),
        ),
        const SizedBox(height: 12),
        SampleRail(
          children: [
            _MusicNewPlaylistCard(
              onTap: () => _showCreatePlaylistDialog(context, ref),
            ),
            for (final cover in covers)
              _MusicAlbumRailCard(
                key: ValueKey<String>('home-playlist-${cover.id}'),
                imageUrl: cover.imageUrl,
                title: cover.title,
                subtitle: cover.subtitle,
                onTap: cover.onTap,
              ),
          ],
        ),
        const SizedBox(height: 24),
        _MusicSectionHeader(
          eyebrow: l10n.musicHomeMadeForThisMoment,
          title: l10n.musicNavAlbums,
          action: _MusicSectionAction(
            label: l10n.musicViewAllSimple,
            onTap: () {
              onLibraryViewChanged(MusicDeckLibraryView.albums);
              onSectionChanged(MusicDeckSection.library);
            },
          ),
        ),
        const SizedBox(height: 12),
        if (center.albums.isEmpty)
          _InlineEmpty(message: l10n.musicNoAlbums)
        else
          SampleRail(
            children: [
              for (final album in center.albums.take(8))
                _MusicAlbumRailCard(
                  key: ValueKey<String>('home-album-${album.id}'),
                  imageUrl: album.listCoverUrl ?? album.coverUrl,
                  title: album.title,
                  subtitle: '${album.artistName} · ${album.trackCount}',
                  onTap:
                      () => onOpenCollection(AlbumMusicDeckCollection(album)),
                ),
            ],
          ),
        const SizedBox(height: 26),
        _MusicSectionHeader(
          eyebrow: l10n.musicHomeFromYourQueue,
          title: l10n.musicHomeUpNext,
          action: _MusicSectionAction(
            label: l10n.musicHistoryTitle,
            onTap: () => unawaited(context.push('/music/history')),
          ),
        ),
        const SizedBox(height: 8),
        Builder(
          builder: (context) {
            // 对齐原型 Music.tsx:83-84：Up next 读取真实播放队列中当前曲之后的项目，无队列时才退回最近播放。
            final queue = center.playbackItems;
            final currentKey = center.currentItem?.playableKey;
            final currentIdx =
                currentKey == null
                    ? -1
                    : queue.indexWhere((e) => e.playableKey == currentKey);
            final upcomingFromQueue =
                currentIdx >= 0 && currentIdx + 1 < queue.length
                    ? queue.sublist(currentIdx + 1)
                    : (currentIdx < 0 ? queue : const <MusicPlayableItem>[]);
            final useQueue = upcomingFromQueue.isNotEmpty;
            final upNextList =
                useQueue
                    ? upcomingFromQueue.take(5).toList()
                    : recent.take(5).toList();
            if (upNextList.isEmpty) {
              return _InlineEmpty(message: l10n.musicQueueEmpty);
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, item) in upNextList.indexed)
                  _MusicUpNextRow(
                    key: ValueKey<String>('up-next-${item.playableKey}'),
                    title: item.track.title,
                    subtitle:
                        '${item.track.artistName} · ${item.track.albumTitle}',
                    imageUrl: item.track.listCoverUrl ?? item.track.coverUrl,
                    duration: _formatShortDuration(
                      Duration(seconds: item.track.durationSeconds ?? 0),
                    ),
                    isCurrent:
                        item.playableKey == center.currentItem?.playableKey,
                    isPlaying: center.isPlaying,
                    onTap: () {
                      if (useQueue) {
                        final targetQueueIndex = queue.indexWhere(
                          (e) => e.playableKey == item.playableKey,
                        );
                        if (targetQueueIndex >= 0) {
                          controller.playQueueIndex(targetQueueIndex);
                          unawaited(context.push('/music/now-playing'));
                          return;
                        }
                      }
                      controller.playItems(upNextList, startIndex: index);
                      unawaited(context.push('/music/now-playing'));
                    },
                    onMore:
                        () => unawaited(
                          showMusicHostedTrackActionsSheet(
                            context,
                            ref,
                            item: item,
                            center: center,
                            onSectionChanged: onSectionChanged,
                            onOpenCollection: onOpenCollection,
                          ),
                        ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

/// 对齐原型 `music.css:20` `saturate(1.3)` 的 Rec.709 色彩饱和度矩阵。
const List<double> _hostedNowHeroSaturateMatrix = <double>[
  1.23622,
  -0.21456,
  -0.02166,
  0,
  0,
  -0.06378,
  1.08544,
  -0.02166,
  0,
  0,
  -0.06378,
  -0.21456,
  1.27834,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

/// 托管音乐主页顶部「正在播放」模糊专辑 hero 卡（对齐原型 `.mu-now`）。
class _HostedMusicNowHero extends ConsumerWidget {
  const _HostedMusicNowHero({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.isPlaying,
    required this.progress,
    required this.playTooltip,
    required this.onTap,
    required this.onTogglePlay,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final bool isPlaying;
  final double progress;
  final String playTooltip;
  final VoidCallback onTap;
  final VoidCallback onTogglePlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final appearanceAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final photo = applyMobileEnvAccent(MobileEnvPalette.dark, appearanceAccent);
    final isLight = env.brightness == Brightness.light;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final cardRadius = isTablet ? 32.0 : 26.0;
    // 手机端收紧至 132dp 垂直居中（与 Library 续听卡一致），消除原 176dp 顶部大块留白。
    final cardHeight = isTablet ? 210.0 : 132.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        boxShadow: [
          BoxShadow(
            color:
                isLight ? env.heroGlow : Colors.black.withValues(alpha: 0.30),
            blurRadius: isLight ? 40 : 44,
            spreadRadius: isLight ? -20 : 0,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(cardRadius),
        child: Material(
          color: photo.stage,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: cardHeight,
              child: Stack(
                children: [
                  // 对齐原型 `music.css:20` `.mu-now-bg`：四边溢出 20dp 防止 blur 边角衰暗，
                  // 叠加 1.3x 饱和度保留封面色温氛围。
                  if (imageUrl != null && imageUrl!.isNotEmpty)
                    Positioned(
                      left: -20,
                      right: -20,
                      top: -20,
                      bottom: -20,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                        child: ColorFiltered(
                          colorFilter: const ColorFilter.matrix(
                            _hostedNowHeroSaturateMatrix,
                          ),
                          child: MusicDeckArtwork(
                            title: title,
                            imageUrl: imageUrl,
                            borderRadius: 0,
                          ),
                        ),
                      ),
                    ),
                  // 对齐原型 `media.css:5` / `light.css:63` `.mx-scrim.strong`：
                  // 下重上透四段纵向压暗，保证上方模糊色彩透出、下方文字清晰。
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops:
                              isLight
                                  ? const [0.0, 0.45, 0.78, 1.0]
                                  : const [0.0, 0.42, 0.78, 1.0],
                          colors:
                              isLight
                                  ? [
                                    photo.stage.withValues(alpha: 0.80),
                                    photo.stage.withValues(alpha: 0.35),
                                    photo.stage.withValues(alpha: 0.0),
                                    photo.stage.withValues(alpha: 0.0),
                                  ]
                                  : [
                                    photo.stage.withValues(alpha: 0.94),
                                    photo.stage.withValues(alpha: 0.55),
                                    photo.stage.withValues(alpha: 0.08),
                                    photo.stage.withValues(alpha: 0.28),
                                  ],
                        ),
                      ),
                    ),
                  ),
                  // 手机端垂直居中、平板锚定底部 18dp 留出封面氛围呼吸区。
                  Positioned(
                    left: 16,
                    right: 16,
                    top: isTablet ? null : 0,
                    bottom: isTablet ? 18 : 0,
                    child: Align(
                      alignment: Alignment.center,
                      child: Row(
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.40),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: SizedBox.square(
                              dimension: isTablet ? 84 : 76,
                              child: MusicDeckArtwork(
                                title: title,
                                imageUrl: imageUrl,
                                borderRadius: 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  eyebrow.toUpperCase(),
                                  style: TextStyle(
                                    color: photo.accent,
                                    fontSize: AppTypography.labelMicro,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: photo.ink,
                                    fontFamily: AppTypography.serifFamily,
                                    fontFamilyFallback:
                                        AppTypography.serifFamilyFallback,
                                    // ignore: font_size_whitelist
                                    fontSize: 26,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: photo.inkMuted,
                                    fontSize: AppTypography.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Tooltip(
                            message: playTooltip,
                            child: Semantics(
                              button: true,
                              label: playTooltip,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onTogglePlay,
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: const BoxDecoration(
                                    color: MusicChromeColors.nowHeroButtonFill,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: OmniIcon(
                                    icon:
                                        isPlaying
                                            ? OmniIcons.pause
                                            : OmniIcons.play,
                                    size: 22,
                                    filled: true,
                                    color: MusicChromeColors.nowHeroButtonInk,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // polarity-stable
                        color: Colors.white.withValues(alpha: 0.26),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: DecoratedBox(
                            decoration: BoxDecoration(color: photo.accent),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _formatShortDuration(Duration d) {
  final m = d.inMinutes;
  final sec = d.inSeconds % 60;
  return '$m:${sec.toString().padLeft(2, '0')}';
}
