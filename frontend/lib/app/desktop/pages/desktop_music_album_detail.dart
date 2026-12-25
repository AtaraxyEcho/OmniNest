part of 'desktop_music_page.dart';

/// 专辑点入的集合页 Sliver 组：头部与曲目表分离，曲目表走 O(1) 定高虚拟化。
List<Widget> _buildAlbumDetailSlivers({
  required BuildContext context,
  required MusicAlbum album,
  required List<MusicTrack> tracks,
  required String? currentId,
  required bool playing,
  required VoidCallback onBack,
  required VoidCallback onPlay,
  required VoidCallback onShuffle,
  required VoidCallback onAddToQueue,
  required ValueChanged<MusicTrack> onTrackPlay,
}) {
  final l10n = AppLocalizations.of(context);
  final tone = DesktopCanvasTextTone.of(context);
  final runtime = tracks.fold<int>(
    0,
    (total, track) => total + (track.durationSeconds ?? 0),
  );
  final albumCoverUrl = _resolveAlbumCoverUrl(album, tracks);
  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        key: ValueKey<String>('desktop-music-album-detail-${album.id}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopLink(
            label: l10n.musicNavAlbums,
            icon: DesktopIcons.left,
            color: tone.onDarkBackdrop ? tone.accent : null,
            shadows: tone.textShadows,
            trailing: false,
            onPressed: onBack,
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
                      url: albumCoverUrl,
                      kind: DesktopCoverKind.music,
                      fallbackIcon: DesktopIcons.music,
                      cacheKey: 'desktop-album-detail-${album.id}',
                      cacheWidth: 380,
                      cacheHeight: 380,
                      iconSize: 32,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DesktopEyebrow(l10n.musicNavAlbums, color: tone.text3),
                      const SizedBox(height: 8),
                      Text(
                        album.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.displayXl(
                          tone.text,
                          MediaQuery.sizeOf(context).width,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${album.artistName} · ${l10n.musicDeckTrackCount(tracks.length)} · ${formatDesktopClock(Duration(seconds: runtime))}',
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
              ),
            ],
          ),
          const SizedBox(height: 28),
        ],
      ),
    ),
    if (tracks.isEmpty)
      SliverToBoxAdapter(
        child: DesktopEmpty(
          icon: DesktopIcons.music,
          message: l10n.musicAlbumNoTracks,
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
  ];
}
