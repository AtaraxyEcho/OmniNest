part of 'desktop_music_page.dart';

const int _desktopOnlinePlaylistLimit = 12;
const int _desktopOnlineAlbumLimit = 12;

List<OnlineTrack> _knownPlatformTracks(MusicPlatformLibraryState library) {
  final seen = <String>{};
  final tracks = <OnlineTrack>[];
  // 喜欢列表与已预热歌单共同构成当前会话可见的在线曲目窗口；只取喜欢列表
  // 会让没有收藏歌曲的账号在首页和 Albums 页看不到第三方专辑。
  final candidates = <OnlineTrack>[
    ...library.likedTracks,
    for (final page in library.playlistTracks.values) ...page.items,
  ];
  for (final track in candidates) {
    if (seen.add('${track.platform}:${track.songId}')) tracks.add(track);
  }
  return List<OnlineTrack>.unmodifiable(tracks);
}

/// 将平台曲目按专辑聚合，供专辑网格和播放动作共用同一份数据。
/// 专辑名为空的曲目没有稳定的专辑卡语义，因此继续由曲目列表承载。
List<List<OnlineTrack>> _onlineAlbumGroups(List<OnlineTrack> tracks) {
  final groups = <String, List<OnlineTrack>>{};
  for (final track in tracks) {
    final album = track.albumTitle.trim();
    if (album.isEmpty) {
      continue;
    }
    final key = '$album\u0000${track.artistName}';
    groups.putIfAbsent(key, () => <OnlineTrack>[]).add(track);
  }
  return groups.values
      .take(_desktopOnlineAlbumLimit)
      .map(List<OnlineTrack>.unmodifiable)
      .toList(growable: false);
}

List<String> _likedPlatformApis(MusicPlatformLibraryState library) {
  return library.connectedStatuses
      .where((status) => status.capabilities.likedTracks)
      .map((status) => status.platform)
      .toList(growable: false);
}

class _PlaylistRail extends StatelessWidget {
  const _PlaylistRail({
    required this.playlists,
    required this.onOpen,
    required this.onPlay,
    this.onlinePlaylists = const <OnlinePlaylist>[],
    this.onlineLibrary,
    this.onOpenOnline,
    this.onPlayOnline,
  });

  final List<MusicPlaylist> playlists;
  final ValueChanged<MusicPlaylist> onOpen;
  final ValueChanged<MusicPlaylist> onPlay;
  final List<OnlinePlaylist> onlinePlaylists;
  final MusicPlatformLibraryState? onlineLibrary;
  final ValueChanged<OnlinePlaylist>? onOpenOnline;
  final ValueChanged<OnlinePlaylist>? onPlayOnline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final visibleOnline = onlinePlaylists
        .take(_desktopOnlinePlaylistLimit)
        .toList(growable: false);
    if (playlists.isEmpty && visibleOnline.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: DesktopEmpty(
          small: true,
          icon: DesktopIcons.queue,
          message: l10n.desktopMusicEmptyPlaylists,
          description: l10n.desktopMusicEmptyPlaylistsHint,
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth * 0.14).clamp(168.0, 210.0);
        return SizedBox(
          height: width + 70,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            itemCount: playlists.length + visibleOnline.length,
            separatorBuilder: (_, _) => const SizedBox(width: 20),
            itemBuilder: (context, index) {
              if (index < playlists.length) {
                final playlist = playlists[index];
                return SizedBox(
                  width: width,
                  child: DesktopStagger(
                    index: index,
                    child: _PlaylistCard(
                      playlist: playlist,
                      onOpen: () => onOpen(playlist),
                      onPlay: () => onPlay(playlist),
                    ),
                  ),
                );
              }
              final onlineIndex = index - playlists.length;
              final playlist = visibleOnline[onlineIndex];
              final library = onlineLibrary;
              final open = onOpenOnline;
              final play = onPlayOnline;
              if (library == null || open == null) {
                return const SizedBox.shrink();
              }
              return SizedBox(
                width: width,
                child: DesktopStagger(
                  index: index,
                  child: _DesktopOnlinePlaylistCard(
                    playlist: playlist,
                    coverUrl: library.coverUrlForPlaylist(playlist),
                    onOpen: () => open(playlist),
                    onPlay: play == null ? null : () => play(playlist),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// 歌单分页 Sliver 组：使用 `SliverGrid.builder` 按需虚拟化歌单卡片，
/// 避免歌单数量多时一次性全量挂载导致滚动掉帧。
List<Widget> _buildPlaylistGridSlivers({
  required BuildContext context,
  required List<MusicPlaylist> playlists,
  required ValueChanged<MusicPlaylist> onOpen,
  required VoidCallback onCreate,
  ValueChanged<MusicPlaylist>? onPlay,
  ValueChanged<MusicPlaylist>? onEdit,
  ValueChanged<MusicPlaylist>? onDelete,
  List<OnlinePlaylist> onlinePlaylists = const <OnlinePlaylist>[],
  MusicPlatformLibraryState? onlineLibrary,
  ValueChanged<OnlinePlaylist>? onOpenOnline,
  ValueChanged<OnlinePlaylist>? onPlayOnline,
}) {
  final l10n = AppLocalizations.of(context);
  final visibleOnline =
      onlineLibrary != null && onOpenOnline != null
          ? onlinePlaylists
              .take(_desktopOnlinePlaylistLimit)
              .toList(growable: false)
          : const <OnlinePlaylist>[];
  final hasNoPlaylists = playlists.isEmpty && visibleOnline.isEmpty;
  final totalCount = playlists.length + visibleOnline.length + 1;
  return <Widget>[
    if (hasNoPlaylists)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DesktopEmpty(
            small: true,
            icon: DesktopIcons.queue,
            message: l10n.desktopMusicEmptyPlaylists,
            description: l10n.desktopMusicEmptyPlaylistsHint,
          ),
        ),
      ),
    SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.crossAxisExtent / 208).floor().clamp(2, 8);
        final width =
            (constraints.crossAxisExtent - (columns - 1) * 18) / columns;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 18,
            mainAxisSpacing: 24,
            mainAxisExtent: width + 66,
          ),
          itemCount: totalCount,
          itemBuilder: (context, index) {
            if (index < playlists.length) {
              final playlist = playlists[index];
              return _PlaylistCard(
                playlist: playlist,
                onOpen: () => onOpen(playlist),
                onPlay: onPlay == null ? null : () => onPlay(playlist),
                onEdit: onEdit == null ? null : () => onEdit(playlist),
                onDelete: onDelete == null ? null : () => onDelete(playlist),
              );
            }
            final onlineIndex = index - playlists.length;
            if (onlineIndex < visibleOnline.length) {
              final online = visibleOnline[onlineIndex];
              return _DesktopOnlinePlaylistCard(
                playlist: online,
                coverUrl: onlineLibrary!.coverUrlForPlaylist(online),
                onOpen: () => onOpenOnline!(online),
                onPlay:
                    onPlayOnline == null ? null : () => onPlayOnline(online),
              );
            }
            return _NewPlaylistCard(onCreate: onCreate);
          },
        );
      },
    ),
  ];
}

/// 桌面端本地与平台曲目继续复用各自的数据接口，展示层把歌单卡片合并到同一组。
/// 这样不会把平台曲目伪装成本地文件，也不会把平台歌单 ID 送进本地接口。
class _DesktopOnlinePlaylistCard extends StatelessWidget {
  const _DesktopOnlinePlaylistCard({
    required this.playlist,
    required this.coverUrl,
    required this.onOpen,
    this.onPlay,
  });

  final OnlinePlaylist playlist;
  final String coverUrl;
  final VoidCallback onOpen;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    return RepaintBoundary(
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              key: ValueKey<String>(
                'desktop-online-playlist-${playlist.platform}-${playlist.playlistId}',
              ),
              onTap: onOpen,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.springHover,
                curve: DesktopMotion.spring,
                transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.6),
                                blurRadius: 30,
                                offset: const Offset(0, 14),
                                spreadRadius: -12,
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: DesktopCover(
                                url: coverUrl,
                                kind: DesktopCoverKind.music,
                                fallbackIcon: DesktopIcons.queue,
                                cacheKey:
                                    'desktop-online-playlist-${playlist.platform}-${playlist.playlistId}',
                                cacheWidth: 420,
                                cacheHeight: 420,
                                iconSize: 28,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: AnimatedOpacity(
                            duration: DesktopMotion.of(
                              context,
                              const Duration(milliseconds: 220),
                            ),
                            opacity: hovered ? 1.0 : 0.0,
                            alwaysIncludeSemantics: true,
                            child: AnimatedScale(
                              duration: DesktopMotion.of(
                                context,
                                const Duration(milliseconds: 260),
                              ),
                              curve: DesktopMotion.spring,
                              scale: hovered ? 1.0 : 0.84,
                              child: IgnorePointer(
                                ignoring: !hovered,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onPlay ?? onOpen,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: skin.accent,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.45,
                                          ),
                                          blurRadius: 16,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      DesktopIcons.play,
                                      size: 17,
                                      color: skin.accentInk,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.bodyStrong(
                        tone.text,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.musicDeckTrackCount(playlist.trackCount ?? 0),
                      style: DesktopType.caption(
                        tone.text3,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

class _DesktopOnlineAlbumCard extends StatelessWidget {
  const _DesktopOnlineAlbumCard({
    required this.tracks,
    required this.currentId,
    required this.playing,
    required this.onPlay,
  });

  final List<OnlineTrack> tracks;
  final String? currentId;
  final bool playing;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final first = tracks.first;
    final current = tracks.any((track) => _onlineTrackKey(track) == currentId);
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onPlay,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.springHover,
              curve: DesktopMotion.spring,
              transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  blurRadius: 30,
                                  offset: const Offset(0, 14),
                                  spreadRadius: -12,
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: DesktopCover(
                                url: first.listCoverUrl,
                                kind: DesktopCoverKind.music,
                                fallbackIcon: DesktopIcons.music,
                                cacheKey:
                                    'desktop-online-album-${first.platform}-${first.albumTitle}-${first.artistName}',
                                iconSize: 28,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: AnimatedOpacity(
                            duration: DesktopMotion.of(
                              context,
                              const Duration(milliseconds: 220),
                            ),
                            opacity:
                                hovered || (current && playing) ? 1.0 : 0.0,
                            alwaysIncludeSemantics: true,
                            child: AnimatedScale(
                              duration: DesktopMotion.of(
                                context,
                                const Duration(milliseconds: 260),
                              ),
                              curve: DesktopMotion.spring,
                              scale:
                                  hovered || (current && playing) ? 1.0 : 0.84,
                              child: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: skin.accent,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.45,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  current && playing
                                      ? DesktopIcons.pause
                                      : DesktopIcons.play,
                                  size: 17,
                                  color: skin.accentInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    first.albumTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.bodyStrong(
                      tone.text,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${first.artistName} · ${tracks.length}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.caption(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

String _musicPlatformBadgeLabel(AppLocalizations l10n, String platform) {
  final lower = platform.trim().toLowerCase();
  if (lower.contains('netease') || lower == 'ncm') {
    return l10n.musicDeckSourceNetease;
  }
  if (lower.contains('qq')) {
    return 'QQ';
  }
  return platform.isEmpty
      ? l10n.musicDeckSourceNetease
      : platform.toUpperCase();
}

String _onlineTrackKey(OnlineTrack track) {
  return 'online:${track.platform.trim().toLowerCase()}:${track.songId}';
}

extension on _DesktopMusicPageState {
  Future<void> _playAlbumTracks(
    List<MusicTrack> tracks, {
    bool shuffle = false,
    MusicTrack? startTrack,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    try {
      final ordered = tracks.toList(growable: true);
      final selectedAlbum =
          ref.read(musicCenterControllerProvider).asData?.value.selectedAlbum;
      if (shuffle) ordered.shuffle();
      final startIndex =
          startTrack == null
              ? 0
              : ordered.indexWhere((track) => track.id == startTrack.id);
      await controller.playItems(
        ordered.map(MusicPlayableItem.local).toList(growable: false),
        startIndex: startIndex < 0 ? 0 : startIndex,
        source:
            selectedAlbum == null
                ? MusicQueueSource.transient
                : MusicQueueSource(
                  kind: MusicQueueSourceKind.album,
                  id: selectedAlbum.id,
                  title: selectedAlbum.title,
                ),
      );
      if (selectedAlbum != null) {
        unawaited(
          _streamAlbumQueue(
            albumId: selectedAlbum.id,
            seededTrackIds: tracks.map((track) => track.id).toSet(),
            shuffle: shuffle,
          ),
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicPlay, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _playOnlineLikedTrack(OnlineTrack track) async {
    try {
      final snapshot = ref.read(musicPlatformLibraryProvider).asData?.value;
      final tracks =
          snapshot?.likedTracksByPlatform[track.platform]?.items ??
          const <OnlineTrack>[];
      if (!mounted || tracks.isEmpty) {
        return;
      }
      final startIndex = tracks.indexWhere(
        (candidate) => candidate.songId == track.songId,
      );
      if (startIndex < 0) {
        return;
      }
      await ref
          .read(musicCenterControllerProvider.notifier)
          .playItems(
            tracks.map(MusicPlayableItem.online).toList(growable: false),
            startIndex: startIndex,
          );
      unawaited(
        _streamOnlineLikedQueue(
          platform: track.platform,
          seededSongIds: tracks.map((item) => item.songId).toSet(),
          startSongId: track.songId,
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(
          AppLocalizations.of(context),
          AppLocalizations.of(context).musicPlay,
          error,
        ),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  /// 在线歌单卡片先加载首屏，再在后台向队尾追加后续页。
  ///
  /// 桌面端旧页面只认识本地 [MusicPlaylist]，这里显式走平台歌单命令，
  /// 避免把平台歌单 ID 误传给本地曲库接口。
  Future<void> _playOnlinePlaylist(OnlinePlaylist playlist) async {
    final l10n = AppLocalizations.of(context);
    try {
      final tracks = await ref
          .read(musicPlatformLibraryProvider.notifier)
          .loadPlaylistTracks(playlist);
      if (!mounted || tracks.isEmpty) return;
      await ref
          .read(musicCenterControllerProvider.notifier)
          .playItems(
            tracks.map(MusicPlayableItem.online).toList(growable: false),
          );
      unawaited(
        _streamOnlinePlaylistQueue(
          playlist: playlist,
          seededSongIds: tracks.map((item) => item.songId).toSet(),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicPlay, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _playOnlineTracks(
    List<OnlineTrack> tracks, {
    OnlineTrack? startTrack,
  }) async {
    if (tracks.isEmpty) return;
    try {
      final startIndex =
          startTrack == null
              ? 0
              : tracks.indexWhere(
                (track) =>
                    track.platform == startTrack.platform &&
                    track.songId == startTrack.songId,
              );
      await ref
          .read(musicCenterControllerProvider.notifier)
          .playItems(
            tracks.map(MusicPlayableItem.online).toList(),
            startIndex: startIndex < 0 ? 0 : startIndex,
          );
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicPlay, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  void _enqueueAlbumTracks(List<MusicTrack> tracks) {
    final controller = ref.read(musicCenterControllerProvider.notifier);
    controller.enqueueItems(
      tracks.map(MusicPlayableItem.local),
      playNext: false,
    );
    final album =
        ref.read(musicCenterControllerProvider).asData?.value.selectedAlbum;
    if (album != null) {
      unawaited(
        _streamAlbumQueue(
          albumId: album.id,
          seededTrackIds: tracks.map((track) => track.id).toSet(),
        ),
      );
    }
    if (tracks.isNotEmpty) {
      showDesktopToast(
        context,
        AppLocalizations.of(context).musicPlayNextAdded,
        icon: DesktopIcons.queue,
      );
    }
  }

  /// 专辑只先播放首屏，剩余页到达后批量追加到队尾。
  Future<void> _streamAlbumQueue({
    required String albumId,
    required Set<String> seededTrackIds,
    bool shuffle = false,
  }) async {
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededTrackIds};
    while (mounted) {
      final current = ref.read(musicCenterControllerProvider).asData?.value;
      if (current?.selectedAlbum?.id != albumId) return;
      final paging = current!.detailPaging;
      if (!paging.hasMore || paging.loadingMore) return;
      final beforeCount = current.selectedAlbumTracks.length;
      await controller.loadMoreAlbumTracks();
      if (!mounted) return;
      final latest = ref.read(musicCenterControllerProvider).asData?.value;
      if (latest == null ||
          latest.selectedAlbum?.id != albumId ||
          latest.selectedAlbumTracks.length <= beforeCount) {
        return;
      }
      final additions = latest.selectedAlbumTracks
          .where((track) => knownIds.add(track.id))
          .toList(growable: true);
      if (shuffle) additions.shuffle();
      controller.enqueueItems(
        additions.map(MusicPlayableItem.local),
        playNext: false,
      );
    }
  }

  /// 在线歌单按首屏页宽向后续载，避免播放按钮触发 1000 条 JSON 的同步解析。
  Future<void> _streamOnlinePlaylistQueue({
    required OnlinePlaylist playlist,
    required Set<String> seededSongIds,
  }) async {
    final library = ref.read(musicPlatformLibraryProvider.notifier);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededSongIds};
    while (mounted) {
      final current = ref.read(musicPlatformLibraryProvider).asData?.value;
      final page =
          current
              ?.playlistTracks['${playlist.platform}:${playlist.playlistId}'];
      if (page == null || !page.hasMore) return;
      final beforeCount = page.items.length;
      await library.loadMorePlaylistTracks(playlist);
      if (!mounted) return;
      final latest = ref.read(musicPlatformLibraryProvider).asData?.value;
      final next =
          latest?.playlistTracks['${playlist.platform}:${playlist.playlistId}'];
      if (next == null || next.items.length <= beforeCount) return;
      final additions = next.items
          .where((track) => knownIds.add(track.songId))
          .map(MusicPlayableItem.online)
          .toList(growable: false);
      controller.enqueueItems(additions, playNext: false);
    }
  }

  /// 在线喜欢列表按平台分页续载，首屏先播放，后续曲目批量入队。
  Future<void> _streamOnlineLikedQueue({
    required String platform,
    required Set<String> seededSongIds,
    required String startSongId,
  }) async {
    final library = ref.read(musicPlatformLibraryProvider.notifier);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededSongIds};
    while (mounted) {
      final current = ref.read(musicPlatformLibraryProvider).asData?.value;
      final page = current?.likedTracksByPlatform[platform];
      final musicState = ref.read(musicCenterControllerProvider).asData?.value;
      if (page == null ||
          !page.hasMore ||
          musicState == null ||
          !musicState.playbackItems.any(
            (item) => item.playableKey == 'online:$platform:$startSongId',
          )) {
        return;
      }
      final beforeCount = page.items.length;
      await library.loadMoreLikedTracks(<String>[platform]);
      if (!mounted) return;
      final latest = ref.read(musicPlatformLibraryProvider).asData?.value;
      final next = latest?.likedTracksByPlatform[platform];
      if (next == null || next.items.length <= beforeCount) return;
      final additions = next.items
          .where((track) => knownIds.add(track.songId))
          .map(MusicPlayableItem.online)
          .toList(growable: false);
      controller.enqueueItems(additions, playNext: false);
    }
  }
}
