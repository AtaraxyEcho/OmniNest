part of 'desktop_music_page.dart';

class _DesktopOnlineTrackRow extends StatelessWidget {
  const _DesktopOnlineTrackRow({
    required this.index,
    required this.track,
    required this.current,
    required this.playing,
    required this.onPlay,
    this.sourceBadge,
  });

  final int index;
  final OnlineTrack track;
  final bool current;
  final bool playing;
  final VoidCallback onPlay;
  final String? sourceBadge;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final duration = track.durationText.isEmpty ? '—' : track.durationText;
    return RepaintBoundary(
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onPlay,
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 58,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color:
                      current
                          ? skin.accentWash(0.10)
                          : hovered
                          ? tone.hoverFill
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusContextMenu,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: Center(
                        child:
                            current && playing
                                ? DesktopEqualizer(color: tone.accent, size: 13)
                                : hovered
                                ? Icon(
                                  DesktopIcons.play,
                                  size: 14,
                                  color: tone.accent,
                                )
                                : Text(
                                  '${index + 1}',
                                  style: DesktopType.numeric(
                                    current ? tone.accent : tone.text3,
                                  ).copyWith(shadows: tone.textShadows),
                                ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            height: 40,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: DesktopCover(
                                url: track.listCoverUrl,
                                kind: DesktopCoverKind.music,
                                fallbackIcon: DesktopIcons.music,
                                cacheKey:
                                    'desktop-online-track-${track.platform}-${track.songId}',
                                cacheWidth: 96,
                                cacheHeight: 96,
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
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.rowTitle(
                                          current ? tone.accent : tone.text,
                                        ).copyWith(shadows: tone.textShadows),
                                      ),
                                    ),
                                    if (sourceBadge != null) ...[
                                      const SizedBox(width: 8),
                                      DesktopChip(
                                        sourceBadge!,
                                        tone: tone.accent,
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  track.artistName.isEmpty
                                      ? '—'
                                      : track.artistName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.caption(
                                    tone.text3,
                                  ).copyWith(shadows: tone.textShadows),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        track.albumTitle.isEmpty ? '—' : track.albumTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.dense(
                          tone.text2,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                    ),
                    SizedBox(
                      width: 70,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          duration,
                          style: DesktopType.numeric(
                            tone.text3,
                          ).copyWith(shadows: tone.textShadows),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Icon(
                          current && playing
                              ? DesktopIcons.pause
                              : DesktopIcons.play,
                          size: 16,
                          color:
                              current
                                  ? tone.accent
                                  : hovered
                                  ? tone.text2
                                  : tone.text2.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

/// 曲目表定高 Sliver 虚拟化构建：支持普通歌单/专辑/歌手 O(1) 定高滚动，
/// 以及自定义歌单原生 `SliverReorderableList` 懒加载拖拽排序，彻底消除百首以上歌单的整表挂载卡顿。
List<Widget> _buildTrackSlivers({
  required BuildContext context,
  required List<MusicTrack> tracks,
  required String? currentId,
  required bool playing,
  required ValueChanged<MusicTrack> onPlay,
  ValueChanged<MusicTrack>? onRemoveFromPlaylist,
  void Function(int oldIndex, int newIndex)? onReorder,
}) {
  final skin = DesktopSkin.of(context);
  final tone = DesktopCanvasTextTone.of(context);
  return <Widget>[
    SliverToBoxAdapter(child: _TrackHead()),
    if (onReorder != null && tracks.length > 1)
      SliverReorderableList(
        onReorderItem: onReorder,
        proxyDecorator:
            (child, _, _) => Material(
              color: Colors.transparent,
              child: DesktopSurfaceContext(
                onCardSurface: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: skin.pop,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusContextMenu,
                    ),
                    border: Border.all(color: skin.accentWash(0.45)),
                    boxShadow: skin.shadow,
                  ),
                  child: child,
                ),
              ),
            ),
        itemCount: tracks.length,
        itemBuilder: (context, i) {
          final track = tracks[i];
          return ReorderableDelayedDragStartListener(
            key: ValueKey<String>('desktop-pl-track-${track.id}-$i'),
            index: i,
            child: _TrackRow(
              index: i,
              track: track,
              current: track.id == currentId,
              playing: playing,
              onPlay: onPlay,
              onRemoveFromPlaylist: onRemoveFromPlaylist,
              draggableToQueue: false,
            ),
          );
        },
      )
    else
      SliverFixedExtentList.builder(
        itemExtent: 58.0,
        itemCount: tracks.length,
        itemBuilder:
            (context, i) => _TrackRow(
              index: i,
              track: tracks[i],
              current: tracks[i].id == currentId,
              playing: playing,
              onPlay: onPlay,
              onRemoveFromPlaylist: onRemoveFromPlaylist,
            ),
      ),
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Divider(height: 1, color: tone.hairline),
      ),
    ),
  ];
}

/// 在线平台曲目表定高 Sliver 虚拟化构建（58px 定高 O(1) 滚动）。
List<Widget> _buildOnlineTrackSlivers({
  required BuildContext context,
  required List<OnlineTrack> tracks,
  required String? currentId,
  required bool playing,
  required ValueChanged<OnlineTrack> onPlay,
  String? sourceBadge,
}) {
  final tone = DesktopCanvasTextTone.of(context);
  return <Widget>[
    SliverToBoxAdapter(child: _TrackHead()),
    SliverFixedExtentList.builder(
      itemExtent: 58.0,
      itemCount: tracks.length,
      itemBuilder:
          (context, i) => _DesktopOnlineTrackRow(
            index: i,
            track: tracks[i],
            current: _onlineTrackKey(tracks[i]) == currentId,
            playing: playing,
            onPlay: () => onPlay(tracks[i]),
            sourceBadge: sourceBadge,
          ),
    ),
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Divider(height: 1, color: tone.hairline),
      ),
    ),
  ];
}

class _TrackHead extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final style = DesktopType.tableHead(
      tone.text3,
    ).copyWith(shadows: tone.textShadows);
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tone.hairline)),
      ),
      child: Row(
        children: [
          SizedBox(width: 52, child: Text('#', style: style)),
          Expanded(flex: 3, child: Text(l10n.desktopColTitle, style: style)),
          Expanded(flex: 2, child: Text(l10n.desktopColAlbum, style: style)),
          SizedBox(
            width: 70,
            child: Align(
              alignment: Alignment.centerRight,
              child: Icon(DesktopIcons.clock, size: 13, color: tone.text3),
            ),
          ),
          // 行内动作区（收藏 + 检查器 i + 更多）。
          const SizedBox(width: 96),
        ],
      ),
    );
  }
}

class _TrackRow extends ConsumerStatefulWidget {
  const _TrackRow({
    required this.index,
    required this.track,
    required this.current,
    required this.playing,
    required this.onPlay,
    this.sourceBadge,
    this.onRemoveFromPlaylist,
    this.draggableToQueue = true,
  });

  final int index;
  final MusicTrack track;
  final bool current;
  final bool playing;
  final ValueChanged<MusicTrack> onPlay;
  final String? sourceBadge;
  final ValueChanged<MusicTrack>? onRemoveFromPlaylist;
  final bool draggableToQueue;

  @override
  ConsumerState<_TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends ConsumerState<_TrackRow> {
  bool _hovered = false;

  static String _formatAudioBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _toggleFavorite(MusicTrack track) async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .toggleFavorite(track);
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.photosFavorite, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  void _openMore() {
    _openMoreAt();
  }

  void _openMoreAt([Offset? requestedPosition]) {
    final l10n = AppLocalizations.of(context);
    final track = widget.track;
    final box = context.findRenderObject();
    final position =
        requestedPosition ??
        (box is RenderBox
            ? box.localToGlobal(Offset(0, box.size.height))
            : Offset.zero);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed: () => widget.onPlay(track),
      ),
      DesktopMenuItem(
        label: l10n.musicPlayNext,
        icon: DesktopIcons.moveRight,
        onPressed: () {
          ref.read(musicCenterControllerProvider.notifier).enqueueItems([
            MusicPlayableItem.local(track),
          ], playNext: true);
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
          ref.read(musicCenterControllerProvider.notifier).enqueueItems([
            MusicPlayableItem.local(track),
          ], playNext: false);
          showDesktopToast(
            context,
            l10n.musicAddToQueue,
            icon: DesktopIcons.queue,
          );
        },
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: track.favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
        icon: track.favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
        onPressed: () => _toggleFavorite(track).ignore(),
      ),
      DesktopMenuItem(
        label: l10n.musicAddToPlaylist,
        icon: DesktopIcons.plus,
        onPressed:
            () =>
                showDesktopMusicPlaylistPickerDrawer(
                  context: context,
                  track: track,
                ).ignore(),
      ),
      if (widget.onRemoveFromPlaylist != null)
        DesktopMenuItem(
          label: l10n.musicRemoveFromPlaylist,
          icon: DesktopIcons.trash,
          danger: true,
          onPressed: () => widget.onRemoveFromPlaylist!(track),
        ),
      const DesktopMenuItem.separator(),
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
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed: _openDetails,
      ),
      DesktopMenuItem(
        label: l10n.filesShare,
        icon: DesktopIcons.share,
        onPressed: () {
          final text = '${track.title} — ${track.artistName}';
          unawaited(() async {
            final copied = await copyTextToClipboard(text);
            if (!mounted) return;
            showDesktopToast(
              context,
              copied ? l10n.desktopFilesLinkCopied : l10n.filesCopyLink,
              icon: DesktopIcons.copy,
              kind: copied ? DesktopToastKind.success : DesktopToastKind.warn,
            );
          }());
        },
      ),
    ]);
  }

  DesktopDetailData _buildDetailData(AppLocalizations l10n) {
    final track = widget.track;
    final duration = track.durationSeconds;
    final sampleRateText =
        track.sampleRate != null && track.sampleRate! > 0
            ? '${(track.sampleRate! / 1000).toStringAsFixed(track.sampleRate! % 1000 == 0 ? 0 : 1)} kHz'
            : null;
    final bitrateText =
        track.bitrate != null && track.bitrate! > 0
            ? '${track.bitrate} kbps'
            : null;
    final matchingAlbum =
        ref
            .read(musicCenterControllerProvider)
            .asData
            ?.value
            .albums
            .where((album) => album.title == track.albumTitle)
            .firstOrNull;

    return DesktopDetailData(
      id: 'track:${track.id}',
      kind: 'track',
      title: track.title,
      subtitle: '${track.artistName} · ${track.albumTitle}',
      imageUrl: track.coverUrl ?? track.coverThumbUrl,
      badge: track.format.toUpperCase(),
      squareArt: true,
      factsLabel: l10n.desktopNavMusic,
      facts: [
        MapEntry(l10n.desktopColAlbum, track.albumTitle),
        MapEntry(
          l10n.musicFieldDuration,
          duration == null
              ? '—'
              : formatDesktopClock(Duration(seconds: duration)),
        ),
        MapEntry(l10n.musicFieldFormat, track.format.toUpperCase()),
        if (bitrateText != null)
          MapEntry(l10n.desktopMusicFieldBitrate, bitrateText),
        if (sampleRateText != null)
          MapEntry(l10n.desktopMusicFieldSampleRate, sampleRateText),
        if (track.fileSize != null && track.fileSize! > 0)
          MapEntry(l10n.desktopFilesSize, _formatAudioBytes(track.fileSize!)),
        if (track.genre != null && track.genre!.trim().isNotEmpty)
          MapEntry(l10n.desktopMusicFieldGenre, track.genre!.trim()),
      ],
      primary: DesktopDetailAction(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed:
            (ctx, r) =>
                r.read(musicPortalActionsProvider).playTrackById(track.id),
      ),
      secondary: DesktopDetailAction(
        label: l10n.desktopPlayNext,
        icon: DesktopIcons.queue,
        onPressed: (ctx, r) {
          r
              .read(musicCenterControllerProvider.notifier)
              .enqueue(MusicPlayableItem.local(track));
          showDesktopToast(ctx, l10n.desktopPlayNext, icon: DesktopIcons.queue);
        },
      ),
      extraActions: [
        if (matchingAlbum != null)
          DesktopDetailAction(
            label: l10n.desktopMusicOpenAlbum,
            icon: DesktopIcons.album,
            onPressed: (ctx, r) {
              unawaited(
                r
                    .read(musicCenterControllerProvider.notifier)
                    .openAlbum(matchingAlbum),
              );
            },
          ),
        DesktopDetailAction(
          label: l10n.musicEditDetailsLyrics,
          icon: DesktopIcons.edit,
          onPressed: (ctx, _) {
            showDesktopMusicMetadataDrawer(context: ctx, track: track).ignore();
          },
        ),
      ],
    );
  }

  void _selectDetails() {
    final l10n = AppLocalizations.of(context);
    ref
        .read(desktopShellProvider.notifier)
        .selectDetail(_buildDetailData(l10n));
  }

  void _openDetails() {
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).showDetail(_buildDetailData(l10n));
  }

  void _playFromRow() {
    if (widget.current && widget.playing) {
      ref.read(musicPortalActionsProvider).togglePlayback().ignore();
      return;
    }
    widget.onPlay(widget.track);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final track = widget.track;
    final duration = track.durationSeconds;
    final rowContent = RepaintBoundary(
      child: MouseRegion(
        onEnter: (_) {
          if (!_hovered && !DesktopScrollMotion.isWheelScrolling) {
            setState(() => _hovered = true);
          }
        },
        onHover: (_) {
          if (!_hovered && !DesktopScrollMotion.isWheelScrolling) {
            setState(() => _hovered = true);
          }
        },
        onExit: (_) {
          if (_hovered) {
            setState(() => _hovered = false);
          }
        },
        child: GestureDetector(
          onTap: _selectDetails,
          onDoubleTap: () => widget.onPlay(track),
          onSecondaryTapDown: (details) => _openMoreAt(details.globalPosition),
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color:
                  widget.current
                      ? skin.accentWash(0.10)
                      : _hovered
                      ? tone.hoverFill
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(
                DesktopMetrics.radiusContextMenu,
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Center(
                    child: SizedBox(
                      width: 30,
                      height: 30,
                      child:
                          _hovered
                              ? GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _playFromRow,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: tone.text,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    widget.current && widget.playing
                                        ? DesktopIcons.pause
                                        : DesktopIcons.play,
                                    size: 13,
                                    color:
                                        tone.text.computeLuminance() < 0.4
                                            ? Colors.white
                                            : DesktopPalette.bgDark,
                                  ),
                                ),
                              )
                              : Center(
                                child:
                                    widget.current && widget.playing
                                        ? DesktopEqualizer(
                                          color: tone.accent,
                                          size: 13,
                                        )
                                        : Text(
                                          '${widget.index + 1}',
                                          style: DesktopType.numeric(
                                            tone.text3,
                                          ).copyWith(shadows: tone.textShadows),
                                        ),
                              ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: DesktopCover(
                            url: track.coverUrl ?? track.coverThumbUrl,
                            kind: DesktopCoverKind.music,
                            fallbackIcon: DesktopIcons.music,
                            cacheKey: 'desktop-track-${track.id}',
                            cacheWidth: 96,
                            cacheHeight: 96,
                            iconSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.rowTitle(
                                      widget.current ? tone.accent : tone.text,
                                    ).copyWith(shadows: tone.textShadows),
                                  ),
                                ),
                                if (widget.sourceBadge != null) ...[
                                  const SizedBox(width: 8),
                                  DesktopChip(widget.sourceBadge!),
                                ],
                              ],
                            ),
                            Text(
                              track.artistName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.caption(
                                tone.text3,
                              ).copyWith(shadows: tone.textShadows),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    track.albumTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.caption(
                      tone.text2,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ),
                SizedBox(
                  width: 70,
                  child: Text(
                    duration == null
                        ? '—'
                        : formatDesktopClock(Duration(seconds: duration)),
                    textAlign: TextAlign.right,
                    style: DesktopType.numeric(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // 静止态仅保留已收藏红心，避免每行常驻 4 个隐藏 AnimatedOpacity 控制器。
                      if (_hovered || widget.current || track.favorite)
                        _TrackAction(
                          icon:
                              track.favorite
                                  ? DesktopIcons.heartFilled
                                  : DesktopIcons.heart,
                          active: track.favorite,
                          tooltip:
                              track.favorite
                                  ? l10n.photosUnfavorite
                                  : l10n.photosFavorite,
                          onTap: () => _toggleFavorite(track).ignore(),
                        ),
                      if (_hovered || widget.current) ...[
                        _TrackAction(
                          icon: DesktopIcons.info,
                          tooltip: l10n.desktopOpenDetails,
                          onTap: _openDetails,
                        ),
                        _TrackAction(
                          icon: DesktopIcons.more,
                          tooltip: l10n.desktopMoreActions,
                          onTap: _openMore,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!widget.draggableToQueue) {
      return rowContent;
    }
    return LongPressDraggable<List<MusicPlayableItem>>(
      delay: DesktopMotion.photoReorderHold,
      data: <MusicPlayableItem>[MusicPlayableItem.local(track)],
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          width: 248,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: skin.pop,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
            border: Border.all(color: skin.accent),
            boxShadow: skin.shadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: DesktopCover(
                    url: track.coverUrl ?? track.coverThumbUrl,
                    kind: DesktopCoverKind.music,
                    fallbackIcon: DesktopIcons.music,
                    cacheKey: 'desktop-track-${track.id}',
                    cacheWidth: 64,
                    cacheHeight: 64,
                    iconSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.denseStrong(skin.text),
                    ),
                    Text(
                      track.artistName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(DesktopIcons.queue, size: 14, color: skin.accent),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.45,
        alwaysIncludeSemantics: true,
        child: rowContent,
      ),
      child: rowContent,
    );
  }
}

/// 行内动作按钮：子级手势消费点击，避免触发整行的播放（样例里的
/// `e.stopPropagation()`）。
class _TrackAction extends StatefulWidget {
  const _TrackAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  State<_TrackAction> createState() => _TrackActionState();
}

class _TrackActionState extends State<_TrackAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onDoubleTap: () {},
        child: Tooltip(
          message: widget.tooltip,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              widget.icon,
              size: 16,
              color:
                  widget.active
                      ? tone.accent
                      : _hovered
                      ? tone.text
                      : tone.text3,
            ),
          ),
        ),
      ),
    );
  }
}
