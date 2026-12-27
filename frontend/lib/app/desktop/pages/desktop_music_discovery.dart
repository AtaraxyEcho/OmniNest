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
              duration: DesktopMotion.of(context, DesktopMotion.springHover),
              curve: DesktopMotion.spring,
              transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _AlbumCoverWithVinyl(
                    hovered: hovered,
                    coverUrl: first.listCoverUrl,
                    cacheKey:
                        'desktop-online-album-${first.platform}-${first.albumTitle}-${first.artistName}',
                    accent: skin.accent,
                    accentInk: skin.accentInk,
                    playing: current && playing,
                    onPlay: onPlay,
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Text(
                      first.albumTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.bodyStrong(
                        tone.text,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Text(
                      '${first.artistName} · ${tracks.length}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.caption(
                        tone.text3,
                      ).copyWith(shadows: tone.textShadows),
                    ),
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
        AppLocalizations.of(context).musicAddToQueue,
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

const _kPrimaryMusicTabs = <DesktopMusicTab>[
  DesktopMusicTab.home,
  DesktopMusicTab.tracks,
  DesktopMusicTab.albums,
  DesktopMusicTab.playlists,
  DesktopMusicTab.favorites,
];

class _MusicNavigation extends StatelessWidget {
  const _MusicNavigation({
    required this.value,
    required this.labels,
    required this.onChanged,
  });

  final DesktopMusicTab value;
  final Map<DesktopMusicTab, String> labels;
  final ValueChanged<DesktopMusicTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final activePrimary = _kPrimaryMusicTabs.contains(value) ? value : null;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DesktopSeg<DesktopMusicTab>(
          options: _kPrimaryMusicTabs,
          value: activePrimary,
          topZone: true,
          labelOf: (tab) => labels[tab] ?? '',
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _OnlineArtistGroup {
  const _OnlineArtistGroup({
    required this.name,
    required this.coverUrl,
    required this.tracks,
  });

  final String name;
  final String coverUrl;
  final List<OnlineTrack> tracks;
}

List<_OnlineArtistGroup> _onlineArtistGroups(List<OnlineTrack> tracks) {
  final groups = <String, List<OnlineTrack>>{};
  for (final track in tracks) {
    final name = track.artistName.trim();
    if (name.isEmpty) continue;
    groups.putIfAbsent(name, () => <OnlineTrack>[]).add(track);
  }
  return groups.entries
      .map((entry) {
        final items = entry.value;
        return _OnlineArtistGroup(
          name: entry.key,
          coverUrl: items.first.listCoverUrl,
          tracks: List<OnlineTrack>.unmodifiable(items),
        );
      })
      .toList(growable: false);
}

class _ArtistsView extends StatelessWidget {
  const _ArtistsView({
    required this.artists,
    required this.onlineTracks,
    required this.currentId,
    required this.playing,
    required this.onOpenLocal,
    required this.onPlayLocal,
    required this.onPlayOnline,
  });

  final List<MusicArtist> artists;
  final List<OnlineTrack> onlineTracks;
  final String? currentId;
  final bool playing;
  final ValueChanged<MusicArtist> onOpenLocal;
  final ValueChanged<MusicArtist> onPlayLocal;
  final ValueChanged<List<OnlineTrack>> onPlayOnline;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final online = _onlineArtistGroups(onlineTracks);
    if (artists.isEmpty && online.isEmpty) {
      return DesktopEmpty(
        icon: DesktopIcons.user,
        message: l10n.musicNoArtists,
        description: l10n.musicArtistsHint,
        large: true,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 208).floor().clamp(2, 8);
        final width = (constraints.maxWidth - (columns - 1) * 18) / columns;
        return Wrap(
          spacing: 18,
          runSpacing: 24,
          children: [
            for (var index = 0; index < artists.length; index++)
              SizedBox(
                width: width,
                child: DesktopStagger(
                  index: index,
                  child: _ArtistCard(
                    artist: artists[index],
                    onOpen: () => onOpenLocal(artists[index]),
                    onPlay: () => onPlayLocal(artists[index]),
                  ),
                ),
              ),
            for (var index = 0; index < online.length; index++)
              SizedBox(
                width: width,
                child: DesktopStagger(
                  index: artists.length + index,
                  child: _ArtistCard(
                    name: online[index].name,
                    coverUrl: online[index].coverUrl,
                    trackCount: online[index].tracks.length,
                    current: online[index].tracks.any(
                      (track) => _onlineTrackKey(track) == currentId,
                    ),
                    playing: playing,
                    onOpen: () => onPlayOnline(online[index].tracks),
                    onPlay: () => onPlayOnline(online[index].tracks),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ArtistCard extends ConsumerWidget {
  const _ArtistCard({
    required this.onOpen,
    required this.onPlay,
    this.artist,
    this.name,
    this.coverUrl,
    this.trackCount,
    this.current = false,
    this.playing = false,
  }) : assert(artist != null || name != null);

  final MusicArtist? artist;
  final String? name;
  final String? coverUrl;
  final int? trackCount;
  final bool current;
  final bool playing;
  final VoidCallback onOpen;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final title = artist?.name ?? name ?? '';
    final count = artist?.trackCount ?? trackCount ?? 0;
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onOpen,
            onSecondaryTapDown:
                (details) => ref
                    .read(desktopShellProvider.notifier)
                    .openMenu(details.globalPosition, [
                      DesktopMenuItem(
                        label: l10n.musicPlay,
                        icon: DesktopIcons.play,
                        onPressed: onPlay,
                      ),
                      if (artist != null)
                        DesktopMenuItem(
                          label: l10n.desktopOpenDetails,
                          icon: DesktopIcons.info,
                          onPressed: onOpen,
                        ),
                    ]),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.springHover,
              curve: DesktopMotion.spring,
              transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: DesktopCover(
                              url: artist?.listCoverUrl ?? coverUrl,
                              kind: DesktopCoverKind.music,
                              fallbackIcon: DesktopIcons.user,
                              cacheKey: 'desktop-artist-${artist?.id ?? title}',
                              cacheWidth: 420,
                              cacheHeight: 420,
                              iconSize: 30,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: IgnorePointer(
                            ignoring: !(hovered || (current && playing)),
                            child: AnimatedOpacity(
                              duration: DesktopMotion.of(
                                context,
                                DesktopMotion.fast,
                              ),
                              opacity: hovered || (current && playing) ? 1 : 0,
                              alwaysIncludeSemantics: true,
                              child: GestureDetector(
                                onTap: onPlay,
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: skin.accent,
                                    shape: BoxShape.circle,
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
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.bodyStrong(
                      tone.text,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.musicDeckTrackCount(count),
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

List<Widget> _buildArtistDetailSlivers({
  required BuildContext context,
  required MusicArtist artist,
  required List<MusicTrack> tracks,
  required String? currentId,
  required bool playing,
  required bool loadingMore,
  required VoidCallback onBack,
  required VoidCallback onPlay,
  required VoidCallback onShuffle,
  required VoidCallback onAddToQueue,
  required ValueChanged<MusicTrack> onTrackPlay,
  required ValueChanged<MusicAlbum> onOpenAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  return <Widget>[
    SliverToBoxAdapter(
      child: _ArtistDetailHeader(
        artist: artist,
        hasTracks: tracks.isNotEmpty,
        onBack: onBack,
        onPlay: onPlay,
        onShuffle: onShuffle,
        onAddToQueue: onAddToQueue,
        onOpenAlbum: onOpenAlbum,
      ),
    ),
    if (tracks.isEmpty)
      SliverToBoxAdapter(
        child: DesktopEmpty(
          icon: DesktopIcons.music,
          message: l10n.desktopMusicNoTracks,
          large: true,
        ),
      )
    else
      ..._buildTrackSlivers(
        context: context,
        tracks: tracks,
        currentId: currentId,
        playing: playing,
        onPlay: onTrackPlay,
      ),
    if (loadingMore)
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(child: DesktopSpinner(size: 20)),
        ),
      ),
  ];
}

class _ArtistDetailHeader extends ConsumerStatefulWidget {
  const _ArtistDetailHeader({
    required this.artist,
    required this.hasTracks,
    required this.onBack,
    required this.onPlay,
    required this.onShuffle,
    required this.onAddToQueue,
    required this.onOpenAlbum,
  });

  final MusicArtist artist;
  final bool hasTracks;
  final VoidCallback onBack;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;
  final VoidCallback onAddToQueue;
  final ValueChanged<MusicAlbum> onOpenAlbum;

  @override
  ConsumerState<_ArtistDetailHeader> createState() =>
      _ArtistDetailHeaderState();
}

class _ArtistDetailHeaderState extends ConsumerState<_ArtistDetailHeader> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref
              .read(musicArtistAlbumsControllerProvider.notifier)
              .ensureLoaded(widget.artist.id),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final albumsState = ref.watch(musicArtistAlbumsControllerProvider);
    final albums = albumsState.albumsByArtist[widget.artist.id];
    final loadingAlbums = albumsState.loadingArtistIds.contains(
      widget.artist.id,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopLink(
          label: l10n.musicNavArtists,
          icon: DesktopIcons.left,
          color: tone.onDarkBackdrop ? tone.accent : null,
          shadows: tone.textShadows,
          trailing: false,
          onPressed: widget.onBack,
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 190,
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                  child: DesktopCover(
                    url: widget.artist.listCoverUrl,
                    kind: DesktopCoverKind.music,
                    fallbackIcon: DesktopIcons.user,
                    cacheKey: 'desktop-artist-detail-${widget.artist.id}',
                    cacheWidth: 380,
                    cacheHeight: 380,
                    iconSize: 36,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DesktopEyebrow(l10n.musicNavArtists, color: tone.text3),
                  const SizedBox(height: 8),
                  Text(
                    widget.artist.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.displayXl(
                      tone.text,
                      MediaQuery.sizeOf(context).width,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.musicModuleSubtitle(
                      widget.artist.trackCount,
                      widget.artist.albumCount,
                    ),
                    style: DesktopType.body(
                      tone.text2,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      DesktopButton(
                        label: l10n.musicPlay,
                        icon: DesktopIcons.play,
                        variant: DesktopButtonVariant.primary,
                        onPressed: widget.hasTracks ? widget.onPlay : null,
                      ),
                      DesktopButton(
                        label: l10n.musicShuffle,
                        icon: DesktopIcons.shuffle,
                        variant: DesktopButtonVariant.soft,
                        onPressed: widget.hasTracks ? widget.onShuffle : null,
                      ),
                      DesktopButton(
                        label: l10n.musicAddToQueue,
                        icon: DesktopIcons.queue,
                        variant: DesktopButtonVariant.ghost,
                        onPressed:
                            widget.hasTracks ? widget.onAddToQueue : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (loadingAlbums)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: DesktopSkeletonBox(width: 24, height: 24, radius: 12),
            ),
          )
        else if (albums != null && albums.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 28),
            child: SizedBox(
              height: 250,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: albums.length,
                separatorBuilder: (_, _) => const SizedBox(width: 18),
                itemBuilder:
                    (context, index) => SizedBox(
                      width: 180,
                      child: _AlbumCard(
                        album: albums[index],
                        onTap: () => widget.onOpenAlbum(albums[index]),
                      ),
                    ),
              ),
            ),
          ),
        const SizedBox(height: 28),
      ],
    );
  }
}

class _DailyRecommendationView extends ConsumerWidget {
  const _DailyRecommendationView({
    required this.currentId,
    required this.playing,
    required this.onPlayAll,
    required this.onPlayTrack,
  });

  final String? currentId;
  final bool playing;
  final VoidCallback? onPlayAll;
  final void Function(List<OnlineTrack> tracks, OnlineTrack track) onPlayTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final recommendation = ref.watch(musicDailyRecommendationProvider);
    return recommendation.when(
      data: (value) {
        if (value == null || value.tracks.isEmpty) {
          return DesktopEmpty(
            icon: DesktopIcons.sparkle,
            message: l10n.musicDailyRecommendationEmpty,
            large: true,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DesktopEyebrow(
                        l10n.musicDailyRecommendationSection,
                        color: DesktopCanvasTextTone.of(context).text3,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.musicDailyRecommendationTitle,
                        style: DesktopType.displayXl(
                          DesktopCanvasTextTone.of(context).text,
                          MediaQuery.sizeOf(context).width,
                        ).copyWith(
                          shadows:
                              DesktopCanvasTextTone.of(context).textShadows,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.musicDailyRecommendationTrackCount(
                          value.tracks.length,
                        ),
                        style: DesktopType.body(
                          DesktopCanvasTextTone.of(context).text2,
                        ).copyWith(
                          shadows:
                              DesktopCanvasTextTone.of(context).textShadows,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                DesktopButton(
                  label: l10n.musicPlay,
                  icon: DesktopIcons.play,
                  variant: DesktopButtonVariant.primary,
                  onPressed: onPlayAll,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _TrackHead(),
            for (var index = 0; index < value.tracks.length; index++)
              _DesktopOnlineTrackRow(
                index: index,
                track: value.tracks[index],
                current: _onlineTrackKey(value.tracks[index]) == currentId,
                playing: playing,
                onPlay: () => onPlayTrack(value.tracks, value.tracks[index]),
              ),
          ],
        );
      },
      error:
          (error, stackTrace) => DesktopErrorView(
            message: errorReason(error, l10n),
            onRetry:
                () =>
                    ref.read(musicDailyRecommendationProvider.notifier).retry(),
          ),
      loading: () => const _MusicTracksSkeleton(),
    );
  }
}

class _HistoryView extends ConsumerWidget {
  const _HistoryView({
    required this.currentId,
    required this.playing,
    required this.onPlay,
  });

  final String? currentId;
  final bool playing;
  final ValueChanged<MusicPlayHistoryEntry> onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final history = ref.watch(musicHistoryControllerProvider);
    return history.when(
      data: (state) {
        if (state.groups.isEmpty) {
          return DesktopEmpty(
            icon: DesktopIcons.history,
            message: state.errorMessage ?? l10n.musicHistoryEmpty,
            large: true,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DesktopEyebrow(
                        l10n.musicDeckRecent,
                        color: DesktopCanvasTextTone.of(context).text3,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.musicHistoryTitle,
                        style: DesktopType.displayXl(
                          DesktopCanvasTextTone.of(context).text,
                          MediaQuery.sizeOf(context).width,
                        ).copyWith(
                          shadows:
                              DesktopCanvasTextTone.of(context).textShadows,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.musicDeckTrackCount(state.totalElements),
                        style: DesktopType.body(
                          DesktopCanvasTextTone.of(context).text2,
                        ).copyWith(
                          shadows:
                              DesktopCanvasTextTone.of(context).textShadows,
                        ),
                      ),
                    ],
                  ),
                ),
                DesktopButton(
                  label: l10n.commonRetry,
                  icon: DesktopIcons.retry,
                  variant: DesktopButtonVariant.ghost,
                  onPressed:
                      () => unawaited(
                        ref
                            .read(musicHistoryControllerProvider.notifier)
                            .refresh(),
                      ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            for (final group in state.groups) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                child: Text(
                  _historyDayLabel(context, group),
                  style: DesktopType.sectionTitle(
                    DesktopCanvasTextTone.of(context).text,
                  ).copyWith(
                    shadows: DesktopCanvasTextTone.of(context).textShadows,
                  ),
                ),
              ),
              for (final entry in group.entries)
                _HistoryRow(
                  entry: entry,
                  current: entry.playableKey == currentId,
                  playing: playing,
                  onPlay: () => onPlay(entry),
                ),
            ],
            if (state.loadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: DesktopSpinner(size: 20)),
              ),
          ],
        );
      },
      error:
          (error, stackTrace) => DesktopErrorView(
            message: errorReason(error, l10n),
            onRetry: () => ref.invalidate(musicHistoryControllerProvider),
          ),
      loading: () => const _MusicTracksSkeleton(),
    );
  }
}

String _historyDayLabel(BuildContext context, MusicHistoryDayGroup group) {
  final l10n = AppLocalizations.of(context);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(group.dayKey.year, group.dayKey.month, group.dayKey.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return l10n.musicHistoryToday;
  if (diff == 1) return l10n.musicHistoryYesterday;
  return '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.current,
    required this.playing,
    required this.onPlay,
  });

  final MusicPlayHistoryEntry entry;
  final bool current;
  final bool playing;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final local = entry.playedAt.toLocal();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onPlay,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 62,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color:
                    current
                        ? skin.accentWash(0.10)
                        : hovered
                        ? tone.hoverFill
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: DesktopCover(
                        url: entry.listCoverUrl,
                        kind: DesktopCoverKind.music,
                        fallbackIcon: DesktopIcons.music,
                        cacheKey: 'desktop-history-${entry.playableKey}',
                        iconSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.rowTitle(
                            current ? tone.accent : tone.text,
                          ).copyWith(shadows: tone.textShadows),
                        ),
                        Text(
                          entry.artistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(
                            tone.text3,
                          ).copyWith(shadows: tone.textShadows),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (current && playing)
                    Icon(DesktopIcons.pause, size: 15, color: tone.accent),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 52,
                    child: Text(
                      time,
                      style: DesktopType.caption(
                        tone.text3,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

extension _DesktopMusicDiscovery on _DesktopMusicPageState {
  Future<void> _openArtist(MusicArtist artist) async {
    _setSelectedOnlinePlaylist(null);
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(musicCenterControllerProvider.notifier).openArtist(artist);
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicNavArtists, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _playArtist(MusicArtist artist) async {
    await _openArtist(artist);
    if (mounted) await _playArtistTracks();
  }

  Future<void> _playArtistTracks({
    bool shuffle = false,
    MusicTrack? startTrack,
  }) async {
    final current = ref.read(musicCenterControllerProvider).asData?.value;
    final artist = current?.selectedArtist;
    if (artist == null) return;
    final l10n = AppLocalizations.of(context);
    try {
      final complete =
          await ref
              .read(musicCenterControllerProvider.notifier)
              .ensureCompleteArtistTracks();
      if (!mounted || complete.isEmpty) return;
      final ordered = complete.toList(growable: true);
      if (shuffle) ordered.shuffle();
      final start =
          startTrack == null
              ? 0
              : ordered.indexWhere((track) => track.id == startTrack.id);
      await ref
          .read(musicCenterControllerProvider.notifier)
          .playItems(
            ordered.map(MusicPlayableItem.local).toList(growable: false),
            startIndex: start < 0 ? 0 : start,
            source: MusicQueueSource(
              kind: MusicQueueSourceKind.artist,
              id: artist.id,
              title: artist.name,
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

  Future<void> _enqueueArtistTracks() async {
    final current = ref.read(musicCenterControllerProvider).asData?.value;
    if (current?.selectedArtist == null) return;
    final l10n = AppLocalizations.of(context);
    try {
      final tracks =
          await ref
              .read(musicCenterControllerProvider.notifier)
              .ensureCompleteArtistTracks();
      if (!mounted || tracks.isEmpty) return;
      ref
          .read(musicCenterControllerProvider.notifier)
          .enqueueItems(tracks.map(MusicPlayableItem.local), playNext: false);
      showDesktopToast(
        context,
        l10n.musicPlayNextAdded,
        icon: DesktopIcons.queue,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicAddToQueue, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _playHistoryEntry(MusicPlayHistoryEntry entry) async {
    final l10n = AppLocalizations.of(context);
    try {
      final controller = ref.read(musicCenterControllerProvider.notifier);
      if (entry.playableKey.startsWith('local:')) {
        final trackId = entry.playableKey.substring('local:'.length);
        final loaded =
            ref
                .read(musicCenterControllerProvider)
                .asData
                ?.value
                .tracks
                .where((track) => track.id == trackId)
                .firstOrNull;
        if (loaded != null) {
          await controller.playTrack(loaded);
          return;
        }
        final detail = await ref
            .read(musicHistoryControllerProvider.notifier)
            .trackDetail(trackId);
        if (!mounted) return;
        if (detail == null) {
          showDesktopToast(context, l10n.musicHistoryTrackUnavailable);
          return;
        }
        await controller.playTrack(detail);
        return;
      }
      final segments = entry.playableKey.split(':');
      if (segments.length != 3 || segments[0] != 'online') return;
      final online = OnlineTrack(
        platform: segments[1],
        songId: segments[2],
        title: entry.title,
        artistName: entry.artistName,
        albumTitle: entry.albumTitle ?? '',
        coverUrl: entry.coverUrl ?? '',
        durationSeconds: entry.durationSeconds,
      );
      await controller.playOnlineTrack(online);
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
}

/// 在线平台歌单详情 Sliver 组：头部单盒 + 曲目表定高 Sliver 虚拟化，
/// 支持数百首在线歌单丝滑滚动与流式分页追加。
List<Widget> _buildOnlinePlaylistDetailSlivers({
  required BuildContext context,
  required OnlinePlaylist playlist,
  required String coverUrl,
  required List<OnlineTrack> tracks,
  required bool loading,
  required bool loadingMore,
  required String? errorMessage,
  required String? currentId,
  required bool playing,
  required VoidCallback onBack,
  required VoidCallback onRetry,
  required VoidCallback onPlay,
  required VoidCallback onShuffle,
  required VoidCallback onAddToQueue,
  required ValueChanged<OnlineTrack> onTrackPlay,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final badge = _musicPlatformBadgeLabel(l10n, playlist.platform);
  final totalCount = playlist.trackCount ?? tracks.length;
  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        key: ValueKey<String>(
          'desktop-music-online-playlist-detail-${playlist.platform}-${playlist.playlistId}',
        ),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopDetailBackBar(label: l10n.musicDeckPlaylists, onBack: onBack),
          DesktopDetailHeroSurface(
            tintColor: skin.accent,
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 700;
                final coverSize = stacked ? 168.0 : 196.0;
                final cover = Container(
                  width: coverSize,
                  height: coverSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    border: Border.all(color: skin.line2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.30),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                        spreadRadius: -8,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    child: DesktopCover(
                      url: coverUrl,
                      kind: DesktopCoverKind.music,
                      fallbackIcon: DesktopIcons.queue,
                      cacheKey:
                          'desktop-online-playlist-detail-${playlist.platform}-${playlist.playlistId}',
                      cacheWidth: 420,
                      cacheHeight: 420,
                      iconSize: 36,
                    ),
                  ),
                );
                final info = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DesktopChip(l10n.musicDeckPlaylists, solid: true),
                        DesktopChip(badge),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      playlist.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.displayXl(
                        skin.text,
                        MediaQuery.sizeOf(context).width,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.musicDeckTrackCount(totalCount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.body(skin.text2),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        DesktopButton(
                          label: l10n.musicPlay,
                          icon: DesktopIcons.play,
                          variant: DesktopButtonVariant.primary,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onPlay,
                        ),
                        DesktopButton(
                          label: l10n.musicShuffle,
                          icon: DesktopIcons.shuffle,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onShuffle,
                        ),
                        DesktopButton(
                          label: l10n.musicAddToQueue,
                          icon: DesktopIcons.queue,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onAddToQueue,
                        ),
                      ],
                    ),
                  ],
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [cover, const SizedBox(height: 22), info],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    cover,
                    const SizedBox(width: 30),
                    Expanded(child: info),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
    if (loading && tracks.isEmpty)
      const SliverToBoxAdapter(
        child: DesktopDetailPanel(
          child: DesktopSkeletonRows(count: 8, avatar: true),
        ),
      )
    else if (tracks.isEmpty && errorMessage != null)
      SliverToBoxAdapter(
        child: DesktopErrorView(message: errorMessage, onRetry: onRetry),
      )
    else if (tracks.isEmpty)
      SliverToBoxAdapter(
        child: DesktopDetailPanel(
          padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
          child: DesktopEmpty(
            icon: DesktopIcons.music,
            message: l10n.musicPlaylistEmptyHint,
            large: true,
          ),
        ),
      )
    else
      ..._buildOnlineTrackSlivers(
        context: context,
        tracks: tracks,
        currentId: currentId,
        playing: playing,
        onPlay: onTrackPlay,
        sourceBadge: null,
      ),
    if (loadingMore)
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 22),
          child: Center(child: DesktopSpinner(size: 18)),
        ),
      ),
  ];
}

extension _DesktopMusicOnlinePlaylistActions on _DesktopMusicPageState {
  void _openOnlinePlaylist(OnlinePlaylist playlist) {
    _setSelectedOnlinePlaylist(playlist);
    unawaited(
      ref
          .read(musicPlatformLibraryProvider.notifier)
          .loadPlaylistTracks(playlist),
    );
  }

  Future<void> _playOnlinePlaylistTracks(
    OnlinePlaylist playlist,
    List<OnlineTrack> tracks, {
    bool shuffle = false,
    OnlineTrack? startTrack,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    try {
      final ordered = tracks.toList(growable: true);
      if (shuffle) ordered.shuffle();
      final startIndex =
          startTrack == null
              ? 0
              : ordered.indexWhere(
                (track) =>
                    track.platform == startTrack.platform &&
                    track.songId == startTrack.songId,
              );
      await ref
          .read(musicCenterControllerProvider.notifier)
          .playItems(
            ordered.map(MusicPlayableItem.online).toList(growable: false),
            startIndex: startIndex < 0 ? 0 : startIndex,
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

  void _enqueueOnlinePlaylistTracks(
    OnlinePlaylist playlist,
    List<OnlineTrack> tracks,
  ) {
    if (tracks.isEmpty) return;
    ref
        .read(musicCenterControllerProvider.notifier)
        .enqueueItems(tracks.map(MusicPlayableItem.online), playNext: false);
    unawaited(
      _streamOnlinePlaylistQueue(
        playlist: playlist,
        seededSongIds: tracks.map((item) => item.songId).toSet(),
      ),
    );
    showDesktopToast(
      context,
      AppLocalizations.of(context).musicAddToQueue,
      icon: DesktopIcons.queue,
    );
  }
}
