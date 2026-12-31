part of 'desktop_music_page.dart';

const int _desktopOnlinePlaylistLimit = 12;
const int _desktopOnlineAlbumLimit = 12;

/// 缓存当前会话可见的去重在线曲目，仅在平台喜欢列表或预热歌单曲目变化时重算，
/// 避免桌面音乐页因播放/暂停/悬停重建反复扫描大集合。
final _desktopKnownPlatformTracksProvider = Provider<List<OnlineTrack>>((ref) {
  final liked = ref.watch(
    musicPlatformLibraryProvider.select(
      (async) =>
          async.asData?.value.likedTracksByPlatform ??
          const <String, MusicPagedResult<OnlineTrack>>{},
    ),
  );
  final playlistTracks = ref.watch(
    musicPlatformLibraryProvider.select(
      (async) =>
          async.asData?.value.playlistTracks ??
          const <String, MusicPagedResult<OnlineTrack>>{},
    ),
  );
  final seen = <String>{};
  final tracks = <OnlineTrack>[];
  for (final page in liked.values) {
    for (final track in page.items) {
      if (seen.add('${track.platform}:${track.songId}')) {
        tracks.add(track);
      }
    }
  }
  for (final page in playlistTracks.values) {
    for (final track in page.items) {
      if (seen.add('${track.platform}:${track.songId}')) {
        tracks.add(track);
      }
    }
  }
  return List<OnlineTrack>.unmodifiable(tracks);
});

final _desktopOnlineAlbumGroupsProvider = Provider<List<List<OnlineTrack>>>((
  ref,
) {
  final tracks = ref.watch(_desktopKnownPlatformTracksProvider);
  return _onlineAlbumGroups(tracks);
});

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
        return _DesktopScrollRail(
          height: width + 78,
          itemCount: playlists.length + visibleOnline.length,
          separatorWidth: 20,
          itemBuilder: (context, index) {
            if (index < playlists.length) {
              final playlist = playlists[index];
              return SizedBox(
                width: width,
                child: _PlaylistCard(
                  playlist: playlist,
                  onOpen: () => onOpen(playlist),
                  onPlay: () => onPlay(playlist),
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
              child: _DesktopOnlinePlaylistCard(
                playlist: playlist,
                coverUrl: library.coverUrlForPlaylist(playlist),
                onOpen: () => open(playlist),
                onPlay: play == null ? null : () => play(playlist),
              ),
            );
          },
        );
      },
    );
  }
}

/// 歌单分页 Sliver 组：使用 `SliverGrid.builder` 按需虚拟化歌单卡片。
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
            mainAxisExtent: width + 78,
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

class _DesktopOnlinePlaylistCard extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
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
              onSecondaryTapDown:
                  (details) => ref
                      .read(desktopShellProvider.notifier)
                      .openMenu(details.globalPosition, [
                        DesktopMenuItem(
                          label: l10n.desktopPlay,
                          icon: DesktopIcons.play,
                          onPressed: onPlay ?? onOpen,
                        ),
                        DesktopMenuItem(
                          label: l10n.desktopOpenDetails,
                          icon: DesktopIcons.info,
                          onPressed: onOpen,
                        ),
                      ]),
              behavior: HitTestBehavior.opaque,
              child: DesktopPressScale(
                enabled: true,
                scale: 0.985,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(
                    context,
                    DesktopMotion.springHover,
                  ),
                  curve: DesktopMotion.spring,
                  transform: Matrix4.translationValues(0, hovered ? -4 : 0, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PlaylistStackedCover(
                        hovered: hovered,
                        playOverlay: Positioned(
                          right: 10,
                          bottom: 10,
                          child: AnimatedOpacity(
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            opacity: hovered ? 1.0 : 0.0,
                            alwaysIncludeSemantics: true,
                            child: AnimatedScale(
                              duration: DesktopMotion.of(
                                context,
                                DesktopMotion.springHover,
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
                                          blurRadius: 14,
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
                        child: DesktopCover(
                          url: coverUrl,
                          kind: DesktopCoverKind.music,
                          fallbackIcon: DesktopIcons.queue,
                          cacheKey:
                              'desktop-online-playlist-${playlist.platform}-${playlist.playlistId}',
                          cacheWidth: 360,
                          cacheHeight: 360,
                          iconSize: 28,
                        ),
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
      ),
    );
  }
}

class _DesktopOnlineAlbumCard extends ConsumerWidget {
  const _DesktopOnlineAlbumCard({
    required this.tracks,
    required this.currentId,
    required this.playing,
    required this.onOpen,
    required this.onPlay,
  });

  final List<OnlineTrack> tracks;
  final String? currentId;
  final bool playing;
  final VoidCallback onOpen;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final first = tracks.first;
    final current = tracks.any((track) => _onlineTrackKey(track) == currentId);
    return RepaintBoundary(
      child: DesktopHover(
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
                        DesktopMenuItem(
                          label: l10n.musicAddToQueue,
                          icon: DesktopIcons.queue,
                          onPressed: () {
                            ref
                                .read(musicCenterControllerProvider.notifier)
                                .enqueueItems(
                                  tracks.map(_safeOnlinePlayableItem),
                                  playNext: false,
                                );
                            showDesktopToast(
                              context,
                              l10n.musicAddToQueue,
                              icon: DesktopIcons.queue,
                            );
                          },
                        ),
                        const DesktopMenuItem.separator(),
                        DesktopMenuItem(
                          label: l10n.desktopOpenDetails,
                          icon: DesktopIcons.info,
                          onPressed: onOpen,
                        ),
                      ]),
              behavior: HitTestBehavior.opaque,
              child: DesktopPressScale(
                enabled: true,
                scale: 0.985,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(
                    context,
                    DesktopMotion.springHover,
                  ),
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
            ),
      ),
    );
  }
}

/// 首页 Bento 右侧「今日推荐」杂志精选卡：
/// 彻底替代此前被埋在 Hero 下方的隐身小胶囊，以日历徽章 + 封面拼贴 + 精选曲目预览呈现，
/// 未接入或空态时也保留清晰的入口卡片。
class _HomeDailySpotlightCard extends ConsumerWidget {
  const _HomeDailySpotlightCard({
    required this.currentId,
    required this.playing,
    required this.onOpenDaily,
    required this.onPlayAll,
    required this.onPlayTrack,
  });

  final String? currentId;
  final bool playing;
  final VoidCallback onOpenDaily;
  final ValueChanged<List<OnlineTrack>> onPlayAll;
  final void Function(List<OnlineTrack> tracks, OnlineTrack track) onPlayTrack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final dailyAsync = ref.watch(musicDailyRecommendationProvider);
    final rec = dailyAsync.asData?.value;
    final tracks = rec?.tracks ?? const <OnlineTrack>[];
    final preview = tracks.take(3).toList(growable: false);
    final date = rec?.recommendationDate ?? DateTime.now();
    const months = <String>[
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final monthLabel = months[(date.month - 1).clamp(0, 11)];
    final dayLabel = date.day.toString().padLeft(2, '0');
    final accentTint = skin.accent;
    final spotlightCover = preview.firstOrNull?.listCoverUrl ?? '';

    return DesktopDetailHeroSurface(
      tintColor: accentTint,
      backdropCoverUrl: spotlightCover.isEmpty ? null : spotlightCover,
      backdropCacheKey: 'desktop-home-daily-bg-${date.toIso8601String()}',
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 240),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accentTint.withValues(alpha: 0.90),
                        Color.lerp(accentTint, Colors.black, 0.35)!,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        monthLabel,
                        style: DesktopType.micro(
                          skin.accentInk.withValues(alpha: 0.85),
                        ),
                      ),
                      Text(
                        dayLabel,
                        style: DesktopType.sectionTitle(
                          skin.accentInk,
                        ).copyWith(height: 1.05),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.musicDailyRecommendationSection,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.sectionTitle(skin.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tracks.isNotEmpty
                            ? l10n.musicDailyRecommendationTrackCount(
                              tracks.length,
                            )
                            : l10n.musicDailyRecommendationTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                DesktopButton(
                  label: l10n.musicViewAllSimple,
                  icon: DesktopIcons.chevron,
                  variant: DesktopButtonVariant.ghost,
                  onPressed: onOpenDaily,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (dailyAsync.isLoading && tracks.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: DesktopSkeletonRows(count: 3, avatar: true),
              )
            else if (preview.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  l10n.musicDailyRecommendationEmpty,
                  style: DesktopType.dense(skin.text2),
                ),
              )
            else ...[
              Column(
                children: [
                  for (var i = 0; i < preview.length; i++)
                    _DailySpotlightMiniRow(
                      track: preview[i],
                      current: _onlineTrackKey(preview[i]) == currentId,
                      playing: playing,
                      showDivider: i < preview.length - 1,
                      onPlay: () => onPlayTrack(tracks, preview[i]),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  DesktopButton(
                    label: l10n.musicPlay,
                    icon: DesktopIcons.play,
                    variant: DesktopButtonVariant.primary,
                    onPressed: () => onPlayAll(tracks),
                  ),
                  const SizedBox(width: 8),
                  DesktopButton(
                    label: l10n.musicAddToQueue,
                    icon: DesktopIcons.queue,
                    variant: DesktopButtonVariant.soft,
                    onPressed: () {
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .enqueueItems(
                            tracks.map(_safeOnlinePlayableItem),
                            playNext: false,
                          );
                      showDesktopToast(
                        context,
                        l10n.musicAddToQueue,
                        icon: DesktopIcons.queue,
                      );
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DailySpotlightMiniRow extends ConsumerWidget {
  const _DailySpotlightMiniRow({
    required this.track,
    required this.current,
    required this.playing,
    required this.onPlay,
    this.showDivider = false,
  });

  final OnlineTrack track;
  final bool current;
  final bool playing;
  final VoidCallback onPlay;
  final bool showDivider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final item = _safeOnlinePlayableItem(track);
    final duration = track.durationSeconds;
    final durationLabel =
        duration == null || duration <= 0
            ? ''
            : formatDesktopClock(Duration(seconds: duration));
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            onTap: onPlay,
            onSecondaryTapDown: (details) {
              ref.read(desktopShellProvider.notifier).openMenu(
                details.globalPosition,
                [
                  DesktopMenuItem(
                    label: l10n.desktopPlay,
                    icon: DesktopIcons.play,
                    onPressed: onPlay,
                  ),
                  DesktopMenuItem(
                    label: l10n.musicPlayNext,
                    icon: DesktopIcons.moveRight,
                    onPressed: () {
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .enqueueItems([item], playNext: true);
                      showDesktopToast(
                        context,
                        l10n.musicPlayNextAdded,
                        icon: DesktopIcons.queue,
                      );
                    },
                  ),
                  DesktopMenuItem(
                    label: l10n.musicAddToQueue,
                    icon: DesktopIcons.queue,
                    onPressed: () {
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .enqueueItems([item], playNext: false);
                      showDesktopToast(
                        context,
                        l10n.musicAddToQueue,
                        icon: DesktopIcons.queue,
                      );
                    },
                  ),
                  const DesktopMenuItem.separator(),
                  DesktopMenuItem(
                    label: l10n.musicTrackInfo,
                    icon: DesktopIcons.info,
                    onPressed:
                        () =>
                            showDesktopMusicTrackInfoDialog(
                              context: context,
                              item: item,
                            ).ignore(),
                  ),
                ],
              );
            },
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color:
                    current
                        ? skin.accentWash(0.14)
                        : hovered
                        ? skin.raise2
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
                border: Border(
                  bottom: BorderSide(
                    color:
                        showDivider && !hovered && !current
                            ? (skin.isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : skin.line)
                            : Colors.transparent,
                  ),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    height: 36,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: DesktopCover(
                        url: track.listCoverUrl,
                        kind: DesktopCoverKind.music,
                        fallbackIcon: DesktopIcons.music,
                        cacheKey: 'desktop-daily-mini-${item.playableKey}',
                        cacheWidth: 96,
                        cacheHeight: 96,
                        iconSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.denseStrong(
                            current ? skin.accent : skin.text,
                          ),
                        ),
                        Text(
                          track.artistName.isEmpty ? '—' : track.artistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (current && playing)
                    DesktopEqualizer(color: skin.accent, size: 12)
                  else if (hovered)
                    Icon(DesktopIcons.play, size: 14, color: skin.accent)
                  else if (durationLabel.isNotEmpty)
                    Text(
                      durationLabel,
                      style: DesktopType.numeric(skin.text3).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  else
                    Icon(DesktopIcons.play, size: 13, color: skin.text3),
                ],
              ),
            ),
          ),
    );
  }
}

/// 首页「播放历史 / 最近听过」双列/三列快捷卡片网格（参照 Spotify / Apple Music Quick Picks）。
class _HomeRecentQuickGrid extends ConsumerWidget {
  const _HomeRecentQuickGrid({
    required this.items,
    required this.currentId,
    required this.playing,
    required this.onPlay,
    required this.onSeeHistory,
  });

  final List<MusicPlayableItem> items;
  final String? currentId;
  final bool playing;
  final ValueChanged<int> onPlay;
  final VoidCallback onSeeHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    if (items.isEmpty) {
      return DesktopDetailPanel(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(DesktopIcons.history, size: 18, color: skin.text3),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.musicHistoryEmpty,
                style: DesktopType.dense(skin.text2),
              ),
            ),
          ],
        ),
      );
    }
    final visible = items.take(6).toList(growable: false);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 1080
                ? 3
                : constraints.maxWidth >= 640
                ? 2
                : 1;
        final tileWidth = (constraints.maxWidth - (columns - 1) * 14) / columns;
        return Wrap(
          spacing: 14,
          runSpacing: 12,
          children: [
            for (var i = 0; i < visible.length; i++)
              SizedBox(
                width: tileWidth,
                child: _RecentQuickTile(
                  item: visible[i],
                  current: visible[i].playableKey == currentId,
                  playing: playing,
                  onTap: () => onPlay(i),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RecentQuickTile extends ConsumerWidget {
  const _RecentQuickTile({
    required this.item,
    required this.current,
    required this.playing,
    required this.onTap,
  });

  final MusicPlayableItem item;
  final bool current;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final track = item.track;
    final coverUrl = _firstMusicCover(track.listCoverUrl, track.coverUrl);
    return RepaintBoundary(
      child: DesktopHover(
        cursor: SystemMouseCursors.click,
        builder:
            (context, hovered) => GestureDetector(
              onTap: onTap,
              onSecondaryTapDown: (details) {
                ref.read(desktopShellProvider.notifier).openMenu(
                  details.globalPosition,
                  [
                    DesktopMenuItem(
                      label: l10n.desktopPlay,
                      icon: DesktopIcons.play,
                      onPressed: onTap,
                    ),
                    DesktopMenuItem(
                      label: l10n.musicPlayNext,
                      icon: DesktopIcons.moveRight,
                      onPressed: () {
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .enqueueItems([item], playNext: true);
                        showDesktopToast(
                          context,
                          l10n.musicPlayNextAdded,
                          icon: DesktopIcons.queue,
                        );
                      },
                    ),
                    DesktopMenuItem(
                      label: l10n.musicAddToQueue,
                      icon: DesktopIcons.queue,
                      onPressed: () {
                        ref
                            .read(musicCenterControllerProvider.notifier)
                            .enqueueItems([item], playNext: false);
                        showDesktopToast(
                          context,
                          l10n.musicAddToQueue,
                          icon: DesktopIcons.queue,
                        );
                      },
                    ),
                    const DesktopMenuItem.separator(),
                    if (item.isLocal)
                      DesktopMenuItem(
                        label: l10n.musicEditDetailsLyrics,
                        icon: DesktopIcons.edit,
                        onPressed:
                            () =>
                                showDesktopMusicMetadataDrawer(
                                  context: context,
                                  track: track,
                                ).ignore(),
                      ),
                    if (item.isLocal)
                      DesktopMenuItem(
                        label: l10n.musicScrapeMatch,
                        icon: DesktopIcons.sparkle,
                        onPressed:
                            () =>
                                showMusicMetadataMatchModal(
                                  context: context,
                                  track: track,
                                ).ignore(),
                      ),
                    DesktopMenuItem(
                      label: l10n.musicTrackInfo,
                      icon: DesktopIcons.info,
                      onPressed:
                          () =>
                              showDesktopMusicTrackInfoDialog(
                                context: context,
                                item: item,
                              ).ignore(),
                    ),
                  ],
                );
              },
              behavior: HitTestBehavior.opaque,
              child: DesktopPressScale(
                enabled: true,
                scale: 0.985,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(
                    context,
                    DesktopMotion.springHover,
                  ),
                  curve: DesktopMotion.spring,
                  transform: Matrix4.translationValues(0, hovered ? -2 : 0, 0),
                  // 悬停/当前态描边必须画在 foregroundDecoration 中，避免切换 border 改变盒子占位高度导致下方区块抖动。
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color:
                          current
                              ? skin.accentWash(0.45)
                              : hovered
                              ? Colors.white.withValues(alpha: 0.16)
                              : Colors.transparent,
                    ),
                  ),
                  child: DesktopDetailPanel(
                    padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                    radius: 14,
                    blur: 14,
                    // 6 张密集小卡片关闭独立 BackdropFilter，消除音乐首页首帧 6 次离屏模糊。
                    enableBlur: false,
                    child: Row(
                      children: [
                        SizedBox(
                          width: 46,
                          height: 46,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: DesktopCover(
                                  url: coverUrl,
                                  kind: DesktopCoverKind.music,
                                  fallbackIcon: DesktopIcons.music,
                                  cacheKey:
                                      'desktop-recent-${item.playableKey}',
                                  cacheWidth: 96,
                                  cacheHeight: 96,
                                  iconSize: 16,
                                ),
                              ),
                              if (hovered || (current && playing))
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.48),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Center(
                                    child:
                                        current && playing
                                            ? DesktopEqualizer(
                                              color: skin.accent,
                                              size: 13,
                                            )
                                            : const Icon(
                                              DesktopIcons.play,
                                              size: 16,
                                              color: Colors.white,
                                            ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.denseStrong(
                                  current ? skin.accent : skin.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track.artistName.isEmpty
                                    ? '—'
                                    : track.artistName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.caption(skin.text3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          track.durationSeconds == null ||
                                  track.durationSeconds! <= 0
                              ? ''
                              : formatDesktopClock(
                                Duration(seconds: track.durationSeconds!),
                              ),
                          style: DesktopType.numeric(skin.text3).copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
            tracks.map(_safeOnlinePlayableItem).toList(growable: false),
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
            tracks.map(_safeOnlinePlayableItem).toList(growable: false),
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
    bool shuffle = false,
  }) async {
    if (tracks.isEmpty) return;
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
            ordered.map(_safeOnlinePlayableItem).toList(growable: false),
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

  Future<void> _streamAlbumQueue({
    required String albumId,
    required Set<String> seededTrackIds,
    bool shuffle = false,
  }) async {
    // 使用容器级引用继续流式追加并校验队列来源，避免切到正在播放页中断流或快速连点串队。
    final container = ProviderScope.containerOf(context, listen: false);
    final controller = container.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededTrackIds};
    while (true) {
      final current =
          container.read(musicCenterControllerProvider).asData?.value;
      if (current == null ||
          current.selectedAlbum?.id != albumId ||
          current.queueSource.kind != MusicQueueSourceKind.album ||
          current.queueSource.id != albumId) {
        return;
      }
      final paging = current.detailPaging;
      if (!paging.hasMore || paging.loadingMore) return;
      final beforeCount = current.selectedAlbumTracks.length;
      await controller.loadMoreAlbumTracks();
      final latest =
          container.read(musicCenterControllerProvider).asData?.value;
      if (latest == null ||
          latest.selectedAlbum?.id != albumId ||
          latest.queueSource.kind != MusicQueueSourceKind.album ||
          latest.queueSource.id != albumId ||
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

  Future<void> _streamOnlinePlaylistQueue({
    required OnlinePlaylist playlist,
    required Set<String> seededSongIds,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final library = container.read(musicPlatformLibraryProvider.notifier);
    final controller = container.read(musicCenterControllerProvider.notifier);
    final playlistKey = '${playlist.platform}:${playlist.playlistId}';
    final knownIds = <String>{...seededSongIds};
    while (true) {
      final current =
          container.read(musicPlatformLibraryProvider).asData?.value;
      final musicState =
          container.read(musicCenterControllerProvider).asData?.value;
      final page = current?.playlistTracks[playlistKey];
      if (page == null ||
          !page.hasMore ||
          musicState == null ||
          musicState.queueSource.id != playlistKey) {
        return;
      }
      final beforeCount = page.items.length;
      await library.loadMorePlaylistTracks(playlist);
      final latest = container.read(musicPlatformLibraryProvider).asData?.value;
      final latestMusic =
          container.read(musicCenterControllerProvider).asData?.value;
      final next = latest?.playlistTracks[playlistKey];
      if (next == null ||
          latestMusic == null ||
          latestMusic.queueSource.id != playlistKey ||
          next.items.length <= beforeCount) {
        return;
      }
      final additions = next.items
          .where((track) => knownIds.add(track.songId))
          .map(_safeOnlinePlayableItem)
          .toList(growable: false);
      controller.enqueueItems(additions, playNext: false);
    }
  }

  Future<void> _streamOnlineLikedQueue({
    required String platform,
    required Set<String> seededSongIds,
    required String startSongId,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final library = container.read(musicPlatformLibraryProvider.notifier);
    final controller = container.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededSongIds};
    while (true) {
      final current =
          container.read(musicPlatformLibraryProvider).asData?.value;
      final page = current?.likedTracksByPlatform[platform];
      final musicState =
          container.read(musicCenterControllerProvider).asData?.value;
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
      final latest = container.read(musicPlatformLibraryProvider).asData?.value;
      final latestMusic =
          container.read(musicCenterControllerProvider).asData?.value;
      final next = latest?.likedTracksByPlatform[platform];
      if (next == null ||
          latestMusic == null ||
          !latestMusic.playbackItems.any(
            (item) => item.playableKey == 'online:$platform:$startSongId',
          ) ||
          next.items.length <= beforeCount) {
        return;
      }
      final additions = next.items
          .where((track) => knownIds.add(track.songId))
          .map(_safeOnlinePlayableItem)
          .toList(growable: false);
      controller.enqueueItems(additions, playNext: false);
    }
  }
}

/// 顶栏主分段保持 5 项核心曲库维度（首页 / 曲目 / 专辑 / 歌单 / 收藏）。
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
      constraints: const BoxConstraints(maxWidth: 680),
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

/// 桌面音乐模块级来源筛选器（仅在连接至少一个第三方平台时展示）：
/// 3 项及以内使用顶部玻璃分段（全部 / 本地 / 网易云），超过 3 项自动收拢为紧凑下拉选择器。
class _MusicSourceFilter extends StatelessWidget {
  const _MusicSourceFilter({
    required this.onlinePlatforms,
    required this.selected,
    required this.onChanged,
  });

  final List<MusicPlatform> onlinePlatforms;

  /// `null` 表示全部来源，其余表示单一来源过滤。
  final MusicPlatform? selected;
  final ValueChanged<MusicPlatform?> onChanged;

  String _labelOf(AppLocalizations l10n, MusicPlatform? source) {
    if (source == null) return l10n.desktopFilterAll;
    if (source == MusicPlatform.local) return l10n.musicDeckSourceLocal;
    return _musicPlatformBadgeLabel(l10n, source.apiValue);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = <MusicPlatform?>[
      null,
      MusicPlatform.local,
      ...onlinePlatforms,
    ];
    if (options.length <= 3) {
      return DesktopSeg<MusicPlatform?>(
        key: const ValueKey<String>('desktop-music-source-filter'),
        options: options,
        value: selected,
        topZone: true,
        labelOf: (option) => _labelOf(l10n, option),
        onChanged: onChanged,
      );
    }
    return DesktopSelect<MusicPlatform?>(
      key: const ValueKey<String>('desktop-music-source-filter'),
      value: selected,
      variant: DesktopSelectVariant.small,
      width: 132,
      height: 34,
      options: [
        for (final option in options)
          DesktopSelectOption<MusicPlatform?>(
            value: option,
            label: _labelOf(l10n, option),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// 在线平台专辑详情 Sliver 组（统一二级页返回栏 + 氛围晕染 Hero + 虚拟化磨砂曲目表）。
List<Widget> _buildOnlineAlbumDetailSlivers({
  required BuildContext context,
  required List<OnlineTrack> tracks,
  required String? currentId,
  required bool playing,
  required VoidCallback onBack,
  required VoidCallback onPlay,
  required VoidCallback onShuffle,
  required VoidCallback onAddToQueue,
  required ValueChanged<OnlineTrack> onTrackPlay,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final first = tracks.first;
  final badge = _musicPlatformBadgeLabel(l10n, first.platform);
  final runtime = tracks.fold<int>(
    0,
    (sum, track) => sum + (track.durationSeconds ?? 0),
  );
  final summaryRows = <(String, String)>[
    if (first.artistName.trim().isNotEmpty)
      (l10n.musicFieldArtist, first.artistName.trim()),
    (l10n.musicDeckSources, badge),
    (l10n.desktopMusicTracks, l10n.musicDeckTrackCount(tracks.length)),
    if (runtime > 0)
      (l10n.musicFieldDuration, formatDesktopClock(Duration(seconds: runtime))),
  ];
  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopDetailBackBar(label: l10n.musicNavAlbums, onBack: onBack),
          DesktopDetailHeroSurface(
            tintColor: skin.accent,
            backdropCoverUrl: first.listCoverUrl,
            backdropCacheKey:
                'desktop-online-album-bg-${first.platform}-${first.albumTitle}',
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 700;
                final showSummary = constraints.maxWidth >= 980;
                final coverSize = stacked ? 168.0 : 196.0;
                final cover = Container(
                  width: coverSize,
                  height: coverSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    border: Border.all(color: skin.line2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    child: DesktopCover(
                      url: first.listCoverUrl,
                      kind: DesktopCoverKind.music,
                      fallbackIcon: DesktopIcons.album,
                      cacheKey:
                          'desktop-online-album-detail-${first.platform}-${first.albumTitle}',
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
                      children: [
                        DesktopChip(l10n.musicNavAlbums, solid: true),
                        DesktopChip(badge),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      first.albumTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.displayXl(
                        skin.text,
                        MediaQuery.sizeOf(context).width,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        first.artistName,
                        l10n.musicDeckTrackCount(tracks.length),
                        if (runtime > 0)
                          formatDesktopClock(Duration(seconds: runtime)),
                      ].where((part) => part.isNotEmpty).join(' · '),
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
                          onPressed: onPlay,
                        ),
                        DesktopButton(
                          label: l10n.musicShuffle,
                          icon: DesktopIcons.shuffle,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: onShuffle,
                        ),
                        DesktopButton(
                          label: l10n.musicAddToQueue,
                          icon: DesktopIcons.queue,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed: onAddToQueue,
                        ),
                      ],
                    ),
                  ],
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [cover, const SizedBox(height: 20), info],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    cover,
                    const SizedBox(width: 28),
                    Expanded(child: info),
                    if (showSummary) ...[
                      const SizedBox(width: 24),
                      _DetailHeroSummaryColumn(rows: summaryRows),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
    ..._buildOnlineTrackSlivers(
      context: context,
      tracks: tracks,
      currentId: currentId,
      playing: playing,
      onPlay: onTrackPlay,
      showSectionHeader: true,
    ),
  ];
}

/// 每日推荐二级页全量 Sliver 虚拟化构建：
/// 隐藏一级主导航，统一采用高辨识玻璃胶囊返回栏 + 日历编辑感 Hero + 磨砂虚拟化曲目表。
List<Widget> _buildDailyRecommendationSlivers({
  required BuildContext context,
  required WidgetRef ref,
  required AsyncValue<DailyRecommendedTracks?> recommendation,
  required String? currentId,
  required bool playing,
  required VoidCallback onBack,
  required ValueChanged<List<OnlineTrack>> onPlayAll,
  required ValueChanged<List<OnlineTrack>> onShuffleAll,
  required ValueChanged<List<OnlineTrack>> onEnqueueAll,
  required void Function(List<OnlineTrack> tracks, OnlineTrack track)
  onPlayTrack,
  ValueChanged<MusicPlayableItem>? onViewAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);

  final backBar = SliverToBoxAdapter(
    child: DesktopDetailBackBar(label: l10n.desktopNavMusic, onBack: onBack),
  );

  return recommendation.when(
    loading:
        () => <Widget>[
          backBar,
          const SliverToBoxAdapter(
            child: DesktopDetailPanel(
              child: DesktopSkeletonRows(count: 8, avatar: true),
            ),
          ),
        ],
    error:
        (error, _) => <Widget>[
          backBar,
          SliverToBoxAdapter(
            child: DesktopDetailPanel(
              child: DesktopErrorView(
                message: errorReason(error, l10n),
                onRetry:
                    () =>
                        ref
                            .read(musicDailyRecommendationProvider.notifier)
                            .retry(),
              ),
            ),
          ),
        ],
    data: (value) {
      if (value == null || value.tracks.isEmpty) {
        return <Widget>[
          backBar,
          SliverToBoxAdapter(
            child: DesktopDetailPanel(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              child: DesktopEmpty(
                icon: DesktopIcons.sparkle,
                message: l10n.musicDailyRecommendationEmpty,
                large: true,
              ),
            ),
          ),
        ];
      }
      final tracks = value.tracks;
      final date = value.recommendationDate;
      const months = <String>[
        'JAN',
        'FEB',
        'MAR',
        'APR',
        'MAY',
        'JUN',
        'JUL',
        'AUG',
        'SEP',
        'OCT',
        'NOV',
        'DEC',
      ];
      final monthLabel = months[(date.month - 1).clamp(0, 11)];
      final dayLabel = date.day.toString().padLeft(2, '0');
      final heroCover = value.listCoverUrl;
      final dailyRuntime = tracks.fold<int>(
        0,
        (sum, track) => sum + (track.durationSeconds ?? 0),
      );
      final dailySummaryRows = <(String, String)>[
        (l10n.musicDeckSources, _musicPlatformBadgeLabel(l10n, value.platform)),
        (l10n.desktopMusicTracks, l10n.musicDeckTrackCount(tracks.length)),
        if (dailyRuntime > 0)
          (
            l10n.musicFieldDuration,
            formatDesktopClock(Duration(seconds: dailyRuntime)),
          ),
      ];
      return <Widget>[
        backBar,
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopDetailHeroSurface(
                tintColor: skin.accent,
                backdropCoverUrl: heroCover,
                backdropCacheKey: 'desktop-daily-bg-${date.toIso8601String()}',
                padding: const EdgeInsets.symmetric(
                  horizontal: 34,
                  vertical: 30,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 700;
                    final showSummary = constraints.maxWidth >= 980;
                    final coverSize = stacked ? 156.0 : 184.0;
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
                            color: Colors.black.withValues(alpha: 0.32),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                            spreadRadius: -8,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (heroCover.isNotEmpty)
                            DesktopCover(
                              url: heroCover,
                              kind: DesktopCoverKind.music,
                              fallbackIcon: DesktopIcons.sparkle,
                              cacheKey:
                                  'desktop-daily-hero-${date.toIso8601String()}',
                              cacheWidth: 380,
                              cacheHeight: 380,
                              iconSize: 36,
                            )
                          else
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    skin.accent.withValues(alpha: 0.85),
                                    Color.lerp(
                                      skin.accent,
                                      Colors.black,
                                      0.45,
                                    )!,
                                  ],
                                ),
                              ),
                            ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.12),
                                  Colors.black.withValues(alpha: 0.68),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 16,
                            bottom: 14,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  monthLabel,
                                  style: DesktopType.eyebrow(
                                    Colors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                                Text(
                                  dayLabel,
                                  style: DesktopType.displayXl(
                                    Colors.white,
                                    1280,
                                  ).copyWith(height: 0.96),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                    final info = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            DesktopChip(
                              l10n.musicDailyRecommendationSection,
                              solid: true,
                            ),
                            DesktopChip(
                              _musicPlatformBadgeLabel(l10n, value.platform),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.musicDailyRecommendationTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.displayXl(
                            skin.text,
                            MediaQuery.sizeOf(context).width,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.musicDailyRecommendationTrackCount(
                            tracks.length,
                          ),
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
                              onPressed: () => onPlayAll(tracks),
                            ),
                            DesktopButton(
                              label: l10n.musicShuffle,
                              icon: DesktopIcons.shuffle,
                              variant: DesktopButtonVariant.soft,
                              large: true,
                              onPressed: () => onShuffleAll(tracks),
                            ),
                            DesktopButton(
                              label: l10n.musicAddToQueue,
                              icon: DesktopIcons.queue,
                              variant: DesktopButtonVariant.soft,
                              large: true,
                              onPressed: () => onEnqueueAll(tracks),
                            ),
                          ],
                        ),
                      ],
                    );
                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [cover, const SizedBox(height: 20), info],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        cover,
                        const SizedBox(width: 28),
                        Expanded(child: info),
                        if (showSummary) ...[
                          const SizedBox(width: 24),
                          _DetailHeroSummaryColumn(rows: dailySummaryRows),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
        ..._buildOnlineTrackSlivers(
          context: context,
          tracks: tracks,
          currentId: currentId,
          playing: playing,
          onPlay: (track) => onPlayTrack(tracks, track),
          onViewAlbum: onViewAlbum,
          showSectionHeader: true,
        ),
      ];
    },
  );
}

/// 播放历史二级页全量 Sliver 虚拟化构建：
/// 统一采用玻璃胶囊返回栏 + 染色 Hero + 按日期分组的虚拟化磨砂曲目表，
/// 彻底替换此前全量挂载且漏设 `cacheWidth` 的 `Column` + `_HistoryRow`。
List<Widget> _buildHistorySlivers({
  required BuildContext context,
  required WidgetRef ref,
  required AsyncValue<MusicHistoryState> history,
  required List<MusicTrack> localTracks,
  required String? currentId,
  required bool playing,
  required VoidCallback onBack,
  required ValueChanged<MusicPlayHistoryEntry> onPlay,
  ValueChanged<MusicPlayableItem>? onViewAlbum,
  bool includeLocal = true,
  bool includeOnline = true,
  Set<MusicPlatform> selectedOnlinePlatforms = const <MusicPlatform>{},
  bool showSourceBadges = true,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final localById = <String, MusicTrack>{
    for (final track in localTracks) track.id: track,
  };
  bool matchesHistorySource(MusicPlayHistoryEntry entry) {
    if (entry.playableKey.startsWith('local:')) {
      return includeLocal;
    }
    if (!includeOnline) return false;
    if (selectedOnlinePlatforms.isEmpty) return true;
    final segments = entry.playableKey.split(':');
    final platform =
        segments.length >= 2
            ? MusicPlatform.tryFromApiValue(segments[1])
            : null;
    return platform == null || selectedOnlinePlatforms.contains(platform);
  }

  final backBar = SliverToBoxAdapter(
    child: DesktopDetailBackBar(label: l10n.desktopNavMusic, onBack: onBack),
  );

  return history.when(
    loading:
        () => <Widget>[
          backBar,
          const SliverToBoxAdapter(
            child: DesktopDetailPanel(
              child: DesktopSkeletonRows(count: 8, avatar: true),
            ),
          ),
        ],
    error:
        (error, _) => <Widget>[
          backBar,
          SliverToBoxAdapter(
            child: DesktopDetailPanel(
              child: DesktopErrorView(
                message: errorReason(error, l10n),
                onRetry: () => ref.invalidate(musicHistoryControllerProvider),
              ),
            ),
          ),
        ],
    data: (state) {
      final filteredGroups = <MusicHistoryDayGroup>[
        for (final group in state.groups)
          if (group.entries.any(matchesHistorySource))
            MusicHistoryDayGroup(
              dayKey: group.dayKey,
              label: group.label,
              entries: group.entries
                  .where(matchesHistorySource)
                  .toList(growable: false),
            ),
      ];
      if (filteredGroups.isEmpty) {
        return <Widget>[
          backBar,
          SliverToBoxAdapter(
            child: DesktopDetailPanel(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              child: DesktopEmpty(
                icon: DesktopIcons.history,
                message: state.errorMessage ?? l10n.musicHistoryEmpty,
                large: true,
              ),
            ),
          ),
        ];
      }
      final firstEntry = filteredGroups.first.entries.firstOrNull;
      return <Widget>[
        backBar,
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopDetailHeroSurface(
                tintColor: skin.accent,
                backdropCoverUrl:
                    firstEntry?.listCoverUrl ?? firstEntry?.coverUrl,
                backdropCacheKey:
                    'desktop-history-bg-${firstEntry?.playableKey ?? 'empty'}',
                padding: const EdgeInsets.symmetric(
                  horizontal: 34,
                  vertical: 28,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: skin.accentWash(0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: skin.accentWash(0.35)),
                      ),
                      child: Icon(
                        DesktopIcons.history,
                        size: 36,
                        color: skin.accent,
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DesktopChip(l10n.musicDeckRecent, solid: true),
                          const SizedBox(height: 10),
                          Text(
                            l10n.musicHistoryTitle,
                            style: DesktopType.displayXl(
                              skin.text,
                              MediaQuery.sizeOf(context).width,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.musicDeckTrackCount(state.totalElements),
                            style: DesktopType.body(skin.text2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        if (firstEntry != null)
                          DesktopButton(
                            label: l10n.musicPlay,
                            icon: DesktopIcons.play,
                            variant: DesktopButtonVariant.primary,
                            large: true,
                            onPressed: () => onPlay(firstEntry),
                          ),
                        DesktopButton(
                          label: l10n.commonRetry,
                          icon: DesktopIcons.retry,
                          variant: DesktopButtonVariant.soft,
                          large: true,
                          onPressed:
                              () => unawaited(
                                ref
                                    .read(
                                      musicHistoryControllerProvider.notifier,
                                    )
                                    .refresh(),
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],
          ),
        ),
        for (final group in filteredGroups) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 10),
              child: Text(
                _historyDayLabel(context, group),
                style: DesktopType.sectionTitle(
                  DesktopCanvasTextTone.of(context).text,
                ).copyWith(
                  shadows: DesktopCanvasTextTone.of(context).textShadows,
                ),
              ),
            ),
          ),
          DesktopDetailSliverPanel(
            slivers: [
              SliverFixedExtentList.builder(
                itemExtent: 58.0,
                itemCount: group.entries.length,
                itemBuilder: (context, index) {
                  final entry = group.entries[index];
                  final localTime = entry.playedAt.toLocal();
                  final timeLabel =
                      '${localTime.hour.toString().padLeft(2, '0')}:${localTime.minute.toString().padLeft(2, '0')}';
                  final item = _historyEntryToPlayableItem(entry, localById);
                  return _DesktopMusicTrackRow(
                    index: index,
                    item: item,
                    current: entry.playableKey == currentId,
                    playing: playing,
                    onPlay: () => onPlay(entry),
                    trailingTimeText: timeLabel,
                    sourceBadge:
                        showSourceBadges && item.isOnline
                            ? _musicPlatformBadgeLabel(
                              l10n,
                              item.ref is OnlineMusicRef
                                  ? (item.ref as OnlineMusicRef)
                                      .platform
                                      .apiValue
                                  : '',
                            )
                            : null,
                    onViewAlbum: onViewAlbum,
                  );
                },
              ),
            ],
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
        ],
        if (state.loadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: DesktopSpinner(size: 20)),
            ),
          ),
      ];
    },
  );
}

MusicPlayableItem _historyEntryToPlayableItem(
  MusicPlayHistoryEntry entry,
  Map<String, MusicTrack> localById,
) {
  if (entry.playableKey.startsWith('local:')) {
    final trackId = entry.playableKey.substring('local:'.length);
    final hydrated = localById[trackId];
    if (hydrated != null) {
      return MusicPlayableItem.local(hydrated);
    }
    return MusicPlayableItem.local(
      MusicTrack(
        id: trackId,
        fileNodeId: '',
        title: entry.title,
        artistName: entry.artistName,
        albumTitle: entry.albumTitle ?? '',
        format: 'AUDIO',
        favorite: false,
        durationSeconds: entry.durationSeconds,
        coverUrl: entry.coverUrl,
        coverThumbUrl: entry.listCoverUrl,
      ),
    );
  }
  final segments = entry.playableKey.split(':');
  final platformValue = segments.length == 3 ? segments[1] : 'netease';
  final songId = segments.length == 3 ? segments[2] : entry.playableKey;
  return _safeOnlinePlayableItem(
    OnlineTrack(
      platform: platformValue,
      songId: songId,
      title: entry.title,
      artistName: entry.artistName,
      albumTitle: entry.albumTitle ?? '',
      coverUrl: entry.coverUrl ?? '',
      thumbUrl: entry.listCoverUrl ?? '',
      durationSeconds: entry.durationSeconds,
    ),
  );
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

extension _DesktopMusicDiscovery on _DesktopMusicPageState {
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

  /// 从任意曲目右键菜单跳转至所属专辑详情（本地优先匹配本地专辑，否则构造在线专辑详情）。
  void _viewAlbumForItem(MusicPlayableItem item) {
    final albumTitle = item.track.albumTitle.trim();
    if (albumTitle.isEmpty) return;
    final state = ref.read(musicCenterControllerProvider).asData?.value;
    if (item.isLocal && state != null) {
      final target = albumTitle.toLowerCase();
      final matched =
          state.albums
              .where((album) => album.title.trim().toLowerCase() == target)
              .firstOrNull;
      if (matched != null) {
        _openAlbum(matched).ignore();
        return;
      }
    }
    final known = ref.read(_desktopKnownPlatformTracksProvider);
    final onlineMatches = known
        .where(
          (track) =>
              track.albumTitle.trim().toLowerCase() == albumTitle.toLowerCase(),
        )
        .toList(growable: false);
    if (onlineMatches.isNotEmpty) {
      _openOnlineAlbum(onlineMatches);
      return;
    }
    if (item.ref case OnlineMusicRef(:final platform, :final songId)) {
      _openOnlineAlbum([
        OnlineTrack(
          platform: platform.apiValue,
          songId: songId,
          title: item.track.title,
          artistName: item.track.artistName,
          albumTitle: albumTitle,
          coverUrl: item.track.coverUrl ?? '',
          thumbUrl: item.track.coverThumbUrl ?? '',
          durationSeconds: item.track.durationSeconds,
        ),
      ]);
    }
  }
}

/// 在线平台歌单详情 Sliver 组：头部单盒 + 曲目表定高 Sliver 虚拟化。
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
  ValueChanged<MusicPlayableItem>? onViewAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final badge = _musicPlatformBadgeLabel(l10n, playlist.platform);
  final totalCount = playlist.trackCount ?? tracks.length;
  final runtime = tracks.fold<int>(
    0,
    (sum, track) => sum + (track.durationSeconds ?? 0),
  );
  final summaryRows = <(String, String)>[
    (l10n.musicDeckSources, badge),
    (l10n.desktopMusicTracks, l10n.musicDeckTrackCount(totalCount)),
    if (runtime > 0)
      (l10n.musicFieldDuration, formatDesktopClock(Duration(seconds: runtime))),
  ];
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
            backdropCoverUrl: coverUrl,
            backdropCacheKey:
                'desktop-online-playlist-bg-${playlist.platform}-${playlist.playlistId}',
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 700;
                final showSummary = constraints.maxWidth >= 980;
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
                        blurRadius: 24,
                        offset: const Offset(0, 12),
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
                    if (showSummary) ...[
                      const SizedBox(width: 24),
                      _DetailHeroSummaryColumn(rows: summaryRows),
                    ],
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
        onViewAlbum: onViewAlbum,
        showSectionHeader: true,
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
            ordered.map(_safeOnlinePlayableItem).toList(growable: false),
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
        .enqueueItems(tracks.map(_safeOnlinePlayableItem), playNext: false);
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
