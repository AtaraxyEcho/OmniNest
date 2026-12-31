part of 'desktop_music_page.dart';

/// 桌面端只读曲目音频参数弹窗（本地与在线曲目共用）。
Future<void> showDesktopMusicTrackInfoDialog({
  required BuildContext context,
  required MusicPlayableItem item,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final track = item.track;
  final isLocal = item.isLocal;
  final sourceLabel =
      isLocal
          ? l10n.musicDeckSourceLocal
          : _musicPlatformBadgeLabel(
            l10n,
            item.ref is OnlineMusicRef
                ? (item.ref as OnlineMusicRef).platform.apiValue
                : '',
          );
  final durationText =
      track.durationSeconds == null || track.durationSeconds! <= 0
          ? '—'
          : formatDesktopClock(Duration(seconds: track.durationSeconds!));
  final rows = <(String, String)>[
    (l10n.musicFieldTitle, track.title),
    (l10n.musicFieldArtist, track.artistName.isEmpty ? '—' : track.artistName),
    if (track.albumTitle.trim().isNotEmpty)
      (l10n.musicFieldAlbum, track.albumTitle.trim()),
    (l10n.musicDeckSources, sourceLabel),
    (l10n.musicFieldDuration, durationText),
    if (isLocal && track.format.trim().isNotEmpty)
      (l10n.musicFieldFormat, track.format.toUpperCase()),
    if (track.bitrate != null && track.bitrate! > 0)
      (l10n.musicFieldBitrate, '${track.bitrate} kbps'),
    if (track.sampleRate != null && track.sampleRate! > 0)
      (
        l10n.musicFieldSampleRate,
        '${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz',
      ),
    if (track.fileSize != null && track.fileSize! > 0)
      (
        l10n.musicFieldFileSize,
        '${(track.fileSize! / (1024 * 1024)).toStringAsFixed(1)} MB',
      ),
  ];

  return showDesktopDialog<void>(
    context,
    builder:
        (dialogContext) => DesktopDialog(
          eyebrow: sourceLabel,
          title: l10n.musicTrackInfo,
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: DesktopCover(
                          url: _firstMusicCover(
                            track.listCoverUrl,
                            track.coverUrl,
                          ),
                          kind: DesktopCoverKind.music,
                          fallbackIcon: DesktopIcons.music,
                          cacheKey: 'desktop-track-info-${item.playableKey}',
                          cacheWidth: 128,
                          cacheHeight: 128,
                          iconSize: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.sectionTitle(skin.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artistName.isEmpty ? '—' : track.artistName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.dense(skin.text2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: skin.line),
                const SizedBox(height: 12),
                for (final (label, value) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            label,
                            style: DesktopType.caption(skin.text3),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            value,
                            style: DesktopType.dense(skin.text),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            DesktopButton(
              label: l10n.musicClose,
              variant: DesktopButtonVariant.primary,
              onPressed: () => closeDesktopModal(dialogContext),
            ),
          ],
        ),
  );
}

/// 详情页 Hero 卡片宽屏右侧元信息摘要列（竖线分隔，填补宽屏右侧视觉留白）。
class _DetailHeroSummaryColumn extends StatelessWidget {
  const _DetailHeroSummaryColumn({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final skin = DesktopSkin.of(context);
    return Container(
      width: 248,
      padding: const EdgeInsets.only(left: 26),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color:
                skin.isDark ? Colors.white.withValues(alpha: 0.10) : skin.line,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Text(rows[i].$1, style: DesktopType.micro(skin.text3)),
            const SizedBox(height: 2),
            Text(
              rows[i].$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.denseStrong(skin.text),
            ),
          ],
        ],
      ),
    );
  }
}

/// 详情页曲目表上方的轻节标题栏：明确信息层级并拉出舒适呼吸间距。
class _DetailTracksSectionHeader extends StatelessWidget {
  const _DetailTracksSectionHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(
            l10n.desktopMusicTracks,
            style: DesktopType.sectionTitle(
              tone.text,
            ).copyWith(shadows: tone.textShadows),
          ),
          const SizedBox(width: 10),
          Text(
            l10n.musicDeckTrackCount(count),
            style: DesktopType.caption(
              tone.text3,
            ).copyWith(shadows: tone.textShadows),
          ),
        ],
      ),
    );
  }
}

/// 曲目表定高 Sliver 虚拟化构建（带统一磨砂背板）：支持普通歌单/专辑 O(1) 定高滚动，
/// 以及自定义歌单原生 `SliverReorderableList` 懒加载拖拽排序，彻底消除百首以上歌单的整表挂载卡顿。
List<Widget> _buildTrackSlivers({
  required BuildContext context,
  required List<MusicTrack> tracks,
  required String? currentId,
  required bool playing,
  required ValueChanged<MusicTrack> onPlay,
  ValueChanged<MusicTrack>? onRemoveFromPlaylist,
  void Function(int oldIndex, int newIndex)? onReorder,
  ValueChanged<MusicPlayableItem>? onViewAlbum,
  bool showSectionHeader = false,
}) {
  final skin = DesktopSkin.of(context);
  return <Widget>[
    if (showSectionHeader)
      SliverToBoxAdapter(
        child: _DetailTracksSectionHeader(count: tracks.length),
      ),
    DesktopDetailSliverPanel(
      slivers: [
        const SliverToBoxAdapter(child: _TrackHead()),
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
                  current:
                      track.id == currentId || 'local:${track.id}' == currentId,
                  playing: playing,
                  onPlay: onPlay,
                  onRemoveFromPlaylist: onRemoveFromPlaylist,
                  onViewAlbum: onViewAlbum,
                  draggableToQueue: false,
                  showReorderHandle: true,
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
                  current:
                      tracks[i].id == currentId ||
                      'local:${tracks[i].id}' == currentId,
                  playing: playing,
                  onPlay: onPlay,
                  onRemoveFromPlaylist: onRemoveFromPlaylist,
                  onViewAlbum: onViewAlbum,
                ),
          ),
      ],
    ),
  ];
}

/// 在线平台曲目表定高 Sliver 虚拟化构建（58px 定高 O(1) 滚动 + 统一磨砂背板 + 完整右键菜单）。
List<Widget> _buildOnlineTrackSlivers({
  required BuildContext context,
  required List<OnlineTrack> tracks,
  required String? currentId,
  required bool playing,
  required ValueChanged<OnlineTrack> onPlay,
  String? sourceBadge,
  ValueChanged<MusicPlayableItem>? onViewAlbum,
  bool showSectionHeader = false,
}) {
  return <Widget>[
    if (showSectionHeader)
      SliverToBoxAdapter(
        child: _DetailTracksSectionHeader(count: tracks.length),
      ),
    DesktopDetailSliverPanel(
      slivers: [
        const SliverToBoxAdapter(child: _TrackHead()),
        SliverFixedExtentList.builder(
          itemExtent: 58.0,
          itemCount: tracks.length,
          itemBuilder: (context, i) {
            final track = tracks[i];
            final item = _safeOnlinePlayableItem(track);
            return _DesktopMusicTrackRow(
              index: i,
              item: item,
              current: _onlineTrackKey(track) == currentId,
              playing: playing,
              onPlay: () => onPlay(track),
              sourceBadge: sourceBadge,
              onViewAlbum: onViewAlbum,
            );
          },
        ),
      ],
    ),
  ];
}

/// 将 [OnlineTrack] 安全包装为 [MusicPlayableItem]，未知平台名时不抛异常破坏整表渲染。
MusicPlayableItem _safeOnlinePlayableItem(OnlineTrack track) {
  final platform = MusicPlatform.tryFromApiValue(track.platform);
  if (platform != null) {
    return MusicPlayableItem.online(track);
  }
  final fallbackRef = OnlineMusicRef(
    platform: MusicPlatform.netease,
    songId: track.songId,
  );
  return MusicPlayableItem(
    ref: fallbackRef,
    track: MusicTrack(
      id: 'online:${track.platform}:${track.songId}',
      fileNodeId: '',
      title: track.title,
      artistName: track.artistName,
      albumTitle: track.albumTitle,
      format: 'AUDIO',
      favorite: false,
      durationSeconds: track.durationSeconds,
      coverUrl: track.coverUrl,
      coverThumbUrl: track.thumbUrl.isEmpty ? null : track.thumbUrl,
    ),
  );
}

class _TrackHead extends StatelessWidget {
  const _TrackHead({this.sortSpec, this.onSortColumn});

  final MusicTrackSortSpec? sortSpec;
  final ValueChanged<MusicTrackSortField>? onSortColumn;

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
          SizedBox(
            width: 52,
            child: _SortableHeadCell(
              key: const ValueKey<String>('desktop-music-head-added'),
              field: MusicTrackSortField.added,
              sortSpec: sortSpec,
              onSortColumn: onSortColumn,
              tooltip: l10n.desktopSortAdded,
              child: Text('#', style: style),
            ),
          ),
          Expanded(
            flex: 3,
            child: _SortableHeadCell(
              key: const ValueKey<String>('desktop-music-head-title'),
              field: MusicTrackSortField.title,
              sortSpec: sortSpec,
              onSortColumn: onSortColumn,
              tooltip: l10n.musicFieldTitle,
              child: Text(l10n.desktopColTitle, style: style),
            ),
          ),
          Expanded(
            flex: 2,
            child: _SortableHeadCell(
              key: const ValueKey<String>('desktop-music-head-album'),
              field: MusicTrackSortField.album,
              sortSpec: sortSpec,
              onSortColumn: onSortColumn,
              tooltip: l10n.musicFieldAlbum,
              child: Text(l10n.desktopColAlbum, style: style),
            ),
          ),
          SizedBox(
            width: 72,
            child: _SortableHeadCell(
              key: const ValueKey<String>('desktop-music-head-duration'),
              field: MusicTrackSortField.duration,
              sortSpec: sortSpec,
              onSortColumn: onSortColumn,
              alignEnd: true,
              tooltip: l10n.musicFieldDuration,
              child: Icon(DesktopIcons.clock, size: 13, color: tone.text3),
            ),
          ),
          // 行内动作区（收藏 + 更多）。
          const SizedBox(width: 72),
        ],
      ),
    );
  }
}

/// 可点击排序表头单元格：仅在提供 [onSortColumn] 时启用交互，高亮当前排序列并展示升/降序箭头。
class _SortableHeadCell extends StatelessWidget {
  const _SortableHeadCell({
    required this.field,
    required this.sortSpec,
    required this.onSortColumn,
    required this.tooltip,
    required this.child,
    this.alignEnd = false,
    super.key,
  });

  final MusicTrackSortField field;
  final MusicTrackSortSpec? sortSpec;
  final ValueChanged<MusicTrackSortField>? onSortColumn;
  final String tooltip;
  final Widget child;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final handler = onSortColumn;
    if (handler == null) {
      return alignEnd
          ? Align(alignment: Alignment.centerRight, child: child)
          : Align(alignment: Alignment.centerLeft, child: child);
    }
    final tone = DesktopCanvasTextTone.of(context);
    final active = sortSpec?.field == field;
    final ascending = sortSpec?.ascending ?? field.defaultAscending;
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder: (context, hovered) {
        final color =
            active
                ? tone.accent
                : hovered
                ? tone.text
                : tone.text3;
        final labelStyle = DesktopType.tableHead(
          color,
        ).copyWith(shadows: tone.textShadows);
        final indicator =
            active
                ? Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: AnimatedRotation(
                    turns: ascending ? 0.5 : 0.0,
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.springSoft,
                    child: Icon(
                      DesktopIcons.chevDown,
                      size: 13,
                      color: tone.accent,
                    ),
                  ),
                )
                : const SizedBox.shrink();
        final content = Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment:
              alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
          children: [
            if (alignEnd && active) indicator,
            IconTheme(
              data: IconThemeData(color: color, size: 13),
              child: DefaultTextStyle.merge(style: labelStyle, child: child),
            ),
            if (!alignEnd && active) indicator,
          ],
        );
        return Tooltip(
          message: tooltip,
          waitDuration: const Duration(milliseconds: 500),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => handler(field),
            child: Align(
              alignment:
                  alignEnd ? Alignment.centerRight : Alignment.centerLeft,
              child: content,
            ),
          ),
        );
      },
    );
  }
}

/// 本地曲目行便捷封装：内部委托统一能力感知的 [_DesktopMusicTrackRow]。
class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.index,
    required this.track,
    required this.current,
    required this.playing,
    required this.onPlay,
    this.sourceBadge,
    this.onRemoveFromPlaylist,
    this.onViewAlbum,
    this.draggableToQueue = true,
    this.showReorderHandle = false,
  });

  final int index;
  final MusicTrack track;
  final bool current;
  final bool playing;
  final ValueChanged<MusicTrack> onPlay;
  final String? sourceBadge;
  final ValueChanged<MusicTrack>? onRemoveFromPlaylist;
  final ValueChanged<MusicPlayableItem>? onViewAlbum;
  final bool draggableToQueue;
  final bool showReorderHandle;

  @override
  Widget build(BuildContext context) {
    return _DesktopMusicTrackRow(
      index: index,
      item: MusicPlayableItem.local(track),
      current: current,
      playing: playing,
      onPlay: () => onPlay(track),
      sourceBadge: sourceBadge,
      onRemoveFromPlaylist:
          onRemoveFromPlaylist == null
              ? null
              : () => onRemoveFromPlaylist!(track),
      onViewAlbum: onViewAlbum,
      draggableToQueue: draggableToQueue,
      showReorderHandle: showReorderHandle,
    );
  }
}

/// 桌面端统一曲目行：同时承接本地曲库曲目与第三方在线平台曲目。
///
/// 关键约束：
/// 1. 无论本地还是在线曲目，均提供一致的悬停播放钮、双击播放、右键菜单与 `...` 更多按钮；
/// 2. 菜单项按「播放与队列 → 曲库与导航 → 编辑/匹配/信息 → 危险操作置底」四段规范排序，
///    且严格按 [MusicPlayableItem.isLocal] 做能力隔离，在线曲目绝不暴露本地写操作。
class _DesktopMusicTrackRow extends ConsumerStatefulWidget {
  const _DesktopMusicTrackRow({
    required this.index,
    required this.item,
    required this.current,
    required this.playing,
    required this.onPlay,
    this.sourceBadge,
    this.trailingTimeText,
    this.onRemoveFromPlaylist,
    this.onViewAlbum,
    this.draggableToQueue = true,
    this.showReorderHandle = false,
  });

  final int index;
  final MusicPlayableItem item;
  final bool current;
  final bool playing;
  final VoidCallback onPlay;
  final String? sourceBadge;

  /// 可选右侧时间文案（如播放历史记录的播放时间 `14:20`），缺省展示曲目时长。
  final String? trailingTimeText;
  final VoidCallback? onRemoveFromPlaylist;
  final ValueChanged<MusicPlayableItem>? onViewAlbum;
  final bool draggableToQueue;
  final bool showReorderHandle;

  @override
  ConsumerState<_DesktopMusicTrackRow> createState() =>
      _DesktopMusicTrackRowState();
}

class _DesktopMusicTrackRowState extends ConsumerState<_DesktopMusicTrackRow> {
  bool _hovered = false;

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
    final item = widget.item;
    final track = item.track;
    final isLocal = item.isLocal;
    final box = context.findRenderObject();
    final position =
        requestedPosition ??
        (box is RenderBox
            ? box.localToGlobal(Offset(box.size.width - 16, box.size.height))
            : Offset.zero);
    final hasAlbumJump =
        widget.onViewAlbum != null && track.albumTitle.trim().isNotEmpty;

    final menuItems = <DesktopMenuItem>[
      // 第 1 组：播放与队列
      DesktopMenuItem(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed: widget.onPlay,
      ),
      DesktopMenuItem(
        label: l10n.musicPlayNext,
        icon: DesktopIcons.moveRight,
        onPressed: () {
          ref.read(musicCenterControllerProvider.notifier).enqueueItems([
            item,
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
            item,
          ], playNext: false);
          showDesktopToast(
            context,
            l10n.musicAddToQueue,
            icon: DesktopIcons.queue,
          );
        },
      ),
      // 第 2 组：曲库管理与专辑导航
      if (isLocal || hasAlbumJump) const DesktopMenuItem.separator(),
      if (isLocal)
        DesktopMenuItem(
          label: track.favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
          icon: track.favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
          onPressed: () => _toggleFavorite(track).ignore(),
        ),
      if (isLocal)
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
      if (hasAlbumJump)
        DesktopMenuItem(
          label: l10n.musicViewAlbum,
          icon: DesktopIcons.album,
          onPressed: () => widget.onViewAlbum!(item),
        ),
      // 第 3 组：编辑、在线匹配与信息分享
      const DesktopMenuItem.separator(),
      if (isLocal)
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
      if (isLocal)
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
      // 第 4 组：危险操作独立置底
      if (isLocal && widget.onRemoveFromPlaylist != null) ...[
        const DesktopMenuItem.separator(),
        DesktopMenuItem(
          label: l10n.musicRemoveFromPlaylist,
          icon: DesktopIcons.trash,
          danger: true,
          onPressed: widget.onRemoveFromPlaylist!,
        ),
      ],
    ];

    ref.read(desktopShellProvider.notifier).openMenu(position, menuItems);
  }

  void _playFromRow() {
    if (widget.current && widget.playing) {
      ref.read(musicPortalActionsProvider).togglePlayback().ignore();
      return;
    }
    widget.onPlay();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final track = item.track;
    final isLocal = item.isLocal;
    final duration = track.durationSeconds;
    final timeLabel =
        widget.trailingTimeText ??
        (duration == null || duration <= 0
            ? '—'
            : formatDesktopClock(Duration(seconds: duration)));
    final coverUrl = _firstMusicCover(track.listCoverUrl, track.coverUrl);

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
          onDoubleTap: widget.onPlay,
          onSecondaryTapDown: (details) => _openMoreAt(details.globalPosition),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            curve: DesktopMotion.ease,
            height: 58,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color:
                  widget.current
                      ? skin.accentWash(0.13)
                      : _hovered
                      ? tone.hoverFill
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(
                DesktopMetrics.radiusContextMenu,
              ),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // 播放中曲目左侧高辨识度 3px 强调色竖指示条。
                Positioned(
                  left: -10,
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      duration: DesktopMotion.of(context, DesktopMotion.fast),
                      opacity: widget.current ? 1.0 : 0.0,
                      alwaysIncludeSemantics: true,
                      child: Container(
                        width: 3,
                        height: 24,
                        decoration: BoxDecoration(
                          color: tone.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    SizedBox(
                      width: 52,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (widget.showReorderHandle)
                            Positioned(
                              left: 0,
                              child: IgnorePointer(
                                child: AnimatedOpacity(
                                  duration: DesktopMotion.of(
                                    context,
                                    DesktopMotion.fast,
                                  ),
                                  opacity: _hovered ? 0.85 : 0.0,
                                  alwaysIncludeSemantics: true,
                                  child: Icon(
                                    Icons.drag_indicator_rounded,
                                    size: 14,
                                    color: tone.text3,
                                  ),
                                ),
                              ),
                            ),
                          SizedBox(
                            width: 30,
                            height: 30,
                            child: AnimatedSwitcher(
                              duration: DesktopMotion.of(
                                context,
                                DesktopMotion.fast,
                              ),
                              switchInCurve: DesktopMotion.springSoft,
                              switchOutCurve: DesktopMotion.easeOutExit,
                              layoutBuilder: excludeExitingSemanticsStack,
                              transitionBuilder:
                                  (child, animation) => FadeTransition(
                                    opacity: animation,
                                    alwaysIncludeSemantics: true,
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.84,
                                        end: 1.0,
                                      ).animate(animation),
                                      child: child,
                                    ),
                                  ),
                              child:
                                  _hovered
                                      ? DesktopPressScale(
                                        key: ValueKey<String>(
                                          'play-btn-${widget.playing}',
                                        ),
                                        enabled: true,
                                        scale: 0.88,
                                        child: GestureDetector(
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
                                                  tone.text.computeLuminance() <
                                                          0.4
                                                      ? Colors.white
                                                      : DesktopPalette.bgDark,
                                            ),
                                          ),
                                        ),
                                      )
                                      : Center(
                                        key: ValueKey<String>(
                                          'idx-${widget.current}-${widget.playing}',
                                        ),
                                        child:
                                            widget.current && widget.playing
                                                ? DesktopEqualizer(
                                                  color: tone.accent,
                                                  size: 13,
                                                )
                                                : Text(
                                                  '${widget.index + 1}',
                                                  style: DesktopType.numeric(
                                                    widget.current
                                                        ? tone.accent
                                                        : tone.text3,
                                                  ).copyWith(
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                    shadows: tone.textShadows,
                                                  ),
                                                ),
                                      ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: DesktopMotion.of(
                              context,
                              DesktopMotion.fast,
                            ),
                            width: 40,
                            height: 40,
                            foregroundDecoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    widget.current
                                        ? tone.accent.withValues(alpha: 0.55)
                                        : Colors.transparent,
                                width: 1.2,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DesktopCover(
                              url: coverUrl,
                              kind: DesktopCoverKind.music,
                              fallbackIcon: DesktopIcons.music,
                              cacheKey: 'desktop-track-${item.playableKey}',
                              cacheWidth: 96,
                              cacheHeight: 96,
                              iconSize: 14,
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
                                          widget.current
                                              ? tone.accent
                                              : tone.text,
                                        ).copyWith(shadows: tone.textShadows),
                                      ),
                                    ),
                                    if (widget.sourceBadge != null) ...[
                                      const SizedBox(width: 8),
                                      DesktopChip(
                                        widget.sourceBadge!,
                                        tone: isLocal ? null : tone.accent,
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
                      child:
                          widget.onViewAlbum != null &&
                                  track.albumTitle.trim().isNotEmpty
                              ? _InlineAlbumLink(
                                title: track.albumTitle.trim(),
                                onTap: () => widget.onViewAlbum!(item),
                              )
                              : Text(
                                track.albumTitle.isEmpty
                                    ? '—'
                                    : track.albumTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.caption(
                                  tone.text2,
                                ).copyWith(shadows: tone.textShadows),
                              ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(
                        timeLabel,
                        textAlign: TextAlign.right,
                        style: DesktopType.numeric(tone.text3).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          shadows: tone.textShadows,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isLocal &&
                              (_hovered || widget.current || track.favorite))
                            _TrackAction(
                              icon:
                                  track.favorite
                                      ? DesktopIcons.heartFilled
                                      : DesktopIcons.heart,
                              active: track.favorite,
                              popOnActive: true,
                              tooltip:
                                  track.favorite
                                      ? l10n.photosUnfavorite
                                      : l10n.photosFavorite,
                              onTap: () => _toggleFavorite(track).ignore(),
                            ),
                          if (_hovered || widget.current)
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
      data: <MusicPlayableItem>[item],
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
                    url: coverUrl,
                    kind: DesktopCoverKind.music,
                    fallbackIcon: DesktopIcons.music,
                    cacheKey: 'desktop-track-${item.playableKey}',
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

/// 曲目表专辑列直达链接：悬停提亮并显示下划线，单击直达所属专辑详情页。
class _InlineAlbumLink extends StatelessWidget {
  const _InlineAlbumLink({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: DesktopHover(
        cursor: SystemMouseCursors.click,
        builder:
            (context, hovered) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onDoubleTap: () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(
                    hovered ? tone.text : tone.text2,
                  ).copyWith(
                    decoration: hovered ? TextDecoration.underline : null,
                    decorationColor: tone.text2,
                    shadows: tone.textShadows,
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

/// 行内动作按钮：子级手势消费点击，避免触发整行的播放。
class _TrackAction extends StatefulWidget {
  const _TrackAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.popOnActive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final bool popOnActive;

  @override
  State<_TrackAction> createState() => _TrackActionState();
}

class _TrackActionState extends State<_TrackAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tone = DesktopCanvasTextTone.of(context);
    final iconWidget = Icon(
      widget.icon,
      size: 16,
      color:
          widget.active
              ? tone.accent
              : _hovered
              ? tone.text
              : tone.text3,
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DesktopPressScale(
        enabled: true,
        scale: 0.88,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onDoubleTap: () {},
          child: Tooltip(
            message: widget.tooltip,
            child: SizedBox(
              width: 32,
              height: 32,
              child:
                  widget.popOnActive
                      ? DesktopConfirmPop(
                        active: widget.active,
                        child: iconWidget,
                      )
                      : iconWidget,
            ),
          ),
        ),
      ),
    );
  }
}
