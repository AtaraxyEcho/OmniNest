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
    final duration = track.durationText.isEmpty ? '—' : track.durationText;
    return DesktopHover(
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
                        ? skin.raise
                        : skin.raise.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(
                  DesktopMetrics.radiusContextMenu,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    child: Center(
                      child: Text(
                        current && playing ? '▶' : '${index + 1}',
                        style: DesktopType.caption(
                          current ? skin.accent : skin.text3,
                        ),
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
                                        current ? skin.accent : skin.text,
                                      ),
                                    ),
                                  ),
                                  if (sourceBadge != null) ...[
                                    const SizedBox(width: 8),
                                    DesktopChip(
                                      sourceBadge!,
                                      tone: skin.accent,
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
                                style: DesktopType.caption(skin.text3),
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
                      style: DesktopType.dense(skin.text2),
                    ),
                  ),
                  SizedBox(
                    width: 70,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        duration,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: AnimatedOpacity(
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        opacity: hovered || current ? 1.0 : 0.45,
                        alwaysIncludeSemantics: true,
                        child: Icon(
                          current && playing
                              ? DesktopIcons.pause
                              : DesktopIcons.play,
                          size: 16,
                          color: current ? skin.accent : skin.text2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _TrackRows extends StatelessWidget {
  const _TrackRows({
    required this.tracks,
    required this.currentId,
    required this.playing,
    required this.onPlay,
    this.onRemoveFromPlaylist,
    this.onReorder,
  });

  final List<MusicTrack> tracks;
  final String? currentId;
  final bool playing;
  final ValueChanged<MusicTrack> onPlay;
  final ValueChanged<MusicTrack>? onRemoveFromPlaylist;
  final void Function(int oldIndex, int newIndex)? onReorder;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final reorder = onReorder;
    return Column(
      children: [
        _TrackHead(),
        if (reorder != null && tracks.length > 1)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: reorder,
            proxyDecorator:
                (child, _, _) => Material(
                  color: Colors.transparent,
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
            itemCount: tracks.length,
            itemBuilder: (context, i) {
              final track = tracks[i];
              return ReorderableDragStartListener(
                key: ValueKey<String>('desktop-pl-track-${track.id}-$i'),
                index: i,
                child: _TrackRow(
                  index: i,
                  track: track,
                  current: track.id == currentId,
                  playing: playing,
                  onPlay: onPlay,
                  onRemoveFromPlaylist: onRemoveFromPlaylist,
                ),
              );
            },
          )
        else
          for (var i = 0; i < tracks.length; i++)
            _TrackRow(
              index: i,
              track: tracks[i],
              current: tracks[i].id == currentId,
              playing: playing,
              onPlay: onPlay,
              onRemoveFromPlaylist: onRemoveFromPlaylist,
            ),
        const SizedBox(height: 8),
        Divider(height: 1, color: skin.line),
      ],
    );
  }
}

class _TrackHead extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final style = DesktopType.tableHead(skin.text3);
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: skin.line)),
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
              child: Icon(DesktopIcons.clock, size: 13, color: skin.text3),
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
  });

  final int index;
  final MusicTrack track;
  final bool current;
  final bool playing;
  final ValueChanged<MusicTrack> onPlay;
  final String? sourceBadge;
  final ValueChanged<MusicTrack>? onRemoveFromPlaylist;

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
    final l10n = AppLocalizations.of(context);
    final track = widget.track;
    final duration = track.durationSeconds;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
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
                    ? skin.raise
                    : skin.raise.withValues(alpha: 0),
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
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        AnimatedOpacity(
                          opacity: _hovered ? 0 : 1,
                          duration: DesktopMotion.fast,
                          alwaysIncludeSemantics: true,
                          child:
                              widget.current && widget.playing
                                  ? DesktopEqualizer(
                                    color: skin.accent,
                                    size: 13,
                                  )
                                  : Text(
                                    '${widget.index + 1}',
                                    style: DesktopType.numeric(skin.text3),
                                  ),
                        ),
                        IgnorePointer(
                          ignoring: !_hovered,
                          child: AnimatedScale(
                            scale: _hovered ? 1 : 0.72,
                            duration: DesktopMotion.fast,
                            curve: Curves.easeOutBack,
                            child: AnimatedOpacity(
                              opacity: _hovered ? 1 : 0,
                              duration: DesktopMotion.fast,
                              alwaysIncludeSemantics: true,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _playFromRow,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: skin.text,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    widget.current && widget.playing
                                        ? DesktopIcons.pause
                                        : DesktopIcons.play,
                                    size: 13,
                                    color: skin.bg,
                                  ),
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
                                    widget.current ? skin.accent : skin.text,
                                  ),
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
                            style: DesktopType.caption(skin.text3),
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
                  style: DesktopType.caption(skin.text2),
                ),
              ),
              SizedBox(
                width: 70,
                child: Text(
                  duration == null
                      ? '—'
                      : formatDesktopClock(Duration(seconds: duration)),
                  textAlign: TextAlign.right,
                  style: DesktopType.numeric(skin.text3),
                ),
              ),
              SizedBox(
                width: 96,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // 对齐 desktop.css:368：行尾动作默认隐藏，悬停显现；已收藏红心常驻。
                    AnimatedOpacity(
                      duration: DesktopMotion.of(context, DesktopMotion.fast),
                      opacity:
                          (_hovered || widget.current || track.favorite)
                              ? 1
                              : 0,
                      alwaysIncludeSemantics: true,
                      child: _TrackAction(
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
                    ),
                    AnimatedOpacity(
                      duration: DesktopMotion.of(context, DesktopMotion.fast),
                      opacity: (_hovered || widget.current) ? 1 : 0,
                      alwaysIncludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
    final skin = DesktopSkin.of(context);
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
                      ? skin.accent
                      : _hovered
                      ? skin.text
                      : skin.text3,
            ),
          ),
        ),
      ),
    );
  }
}
