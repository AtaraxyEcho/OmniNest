part of 'desktop_music_page.dart';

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
  final tone = DesktopCanvasTextTone.of(context);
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
          Align(
            alignment: Alignment.centerLeft,
            child: DesktopButton(
              label: l10n.musicDeckPlaylists,
              icon: DesktopIcons.left,
              variant: DesktopButtonVariant.ghost,
              onPressed: onBack,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 190,
                height: 190,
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
                    cacheWidth: 380,
                    cacheHeight: 380,
                    iconSize: 36,
                  ),
                ),
              ),
              const SizedBox(width: 28),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DesktopEyebrow(
                          l10n.musicDeckPlaylists.toUpperCase(),
                          color: tone.text3,
                        ),
                        const SizedBox(width: 8),
                        DesktopChip(badge, tone: tone.accent),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      playlist.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.displayXl(
                        tone.text,
                        MediaQuery.sizeOf(context).width,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.musicDeckTrackCount(totalCount),
                      style: DesktopType.caption(
                        tone.text3,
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
                          variant: DesktopButtonVariant.ghost,
                          large: true,
                          onPressed: tracks.isEmpty ? null : onAddToQueue,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
        ],
      ),
    ),
    if (loading && tracks.isEmpty)
      const SliverToBoxAdapter(child: _MusicTracksSkeleton())
    else if (tracks.isEmpty && errorMessage != null)
      SliverToBoxAdapter(
        child: DesktopErrorView(message: errorMessage, onRetry: onRetry),
      )
    else if (tracks.isEmpty)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 50),
          child: Center(
            child: Text(
              l10n.musicPlaylistEmptyHint,
              style: DesktopType.medium(
                tone.text3,
              ).copyWith(shadows: tone.textShadows),
            ),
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
        sourceBadge: badge,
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
      AppLocalizations.of(context).musicPlayNextAdded,
      icon: DesktopIcons.queue,
    );
  }
}
