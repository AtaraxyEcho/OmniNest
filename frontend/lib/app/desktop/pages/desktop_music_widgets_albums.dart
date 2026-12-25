part of 'desktop_music_page.dart';

class _AlbumCard extends ConsumerWidget {
  const _AlbumCard({required this.album, required this.onTap});

  final MusicAlbum album;
  final VoidCallback onTap;

  Future<void> _playAlbum(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final tracks = await controller.fetchAlbumTracks(album);
    if (tracks.isNotEmpty) {
      await controller.playItems(
        tracks.map(MusicPlayableItem.local).toList(growable: false),
        source: MusicQueueSource(
          kind: MusicQueueSourceKind.album,
          id: album.id,
          title: album.title,
        ),
      );
      return;
    }
    onTap();
  }

  Future<void> _enqueueAlbum(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final tracks = await controller.fetchAlbumTracks(album);
    if (!context.mounted) return;
    if (tracks.isNotEmpty) {
      controller.enqueueItems(
        tracks.map(MusicPlayableItem.local),
        playNext: false,
      );
      showDesktopToast(context, l10n.musicAddToQueue, icon: DesktopIcons.queue);
      return;
    }
    onTap();
  }

  void _openContextMenu(BuildContext context, WidgetRef ref, Offset position) {
    final l10n = AppLocalizations.of(context);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.musicPlay,
        icon: DesktopIcons.play,
        onPressed: () => unawaited(_playAlbum(context, ref)),
      ),
      DesktopMenuItem(
        label: l10n.musicAddToQueue,
        icon: DesktopIcons.queue,
        onPressed: () => unawaited(_enqueueAlbum(context, ref)),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed: onTap,
      ),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    final resolvedCoverUrl =
        _firstMusicCover(album.listCoverUrl, album.coverUrl) ??
        ref.watch(
          musicCenterControllerProvider.select(
            (async) => _resolveAlbumCoverUrl(
              album,
              async.asData?.value.tracks ?? const <MusicTrack>[],
            ),
          ),
        );
    final subtitle =
        album.trackCount > 0
            ? '${album.artistName} · ${l10n.musicDeckTrackCount(album.trackCount)}'
            : album.artistName;
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            key: ValueKey<String>('desktop-music-album-${album.id}'),
            onTap: onTap,
            onSecondaryTapDown:
                (details) =>
                    _openContextMenu(context, ref, details.globalPosition),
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
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final discSize = constraints.maxWidth * 0.88;
                        final slideOffset =
                            hovered ? constraints.maxWidth * 0.16 : 0.0;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // 悬停滑出黑胶盘。
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: AnimatedContainer(
                                    duration: DesktopMotion.of(
                                      context,
                                      const Duration(milliseconds: 320),
                                    ),
                                    curve: DesktopMotion.spring,
                                    transform: Matrix4.translationValues(
                                      slideOffset,
                                      0,
                                      0,
                                    ),
                                    child: AnimatedOpacity(
                                      duration: DesktopMotion.of(
                                        context,
                                        DesktopMotion.fast,
                                      ),
                                      opacity: hovered ? 1.0 : 0.0,
                                      alwaysIncludeSemantics: true,
                                      child: _AlbumSlideVinyl(
                                        size: discSize,
                                        accent: skin.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // 专辑封面主体。
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.6,
                                      ),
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
                                    url: resolvedCoverUrl,
                                    kind: DesktopCoverKind.music,
                                    fallbackIcon: DesktopIcons.music,
                                    cacheKey: 'desktop-album-${album.id}',
                                    cacheWidth: 420,
                                    cacheHeight: 420,
                                    iconSize: 28,
                                  ),
                                ),
                              ),
                            ),
                            // 右下悬停播放钮。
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
                                  scale: hovered ? 1.0 : 0.86,
                                  child: IgnorePointer(
                                    ignoring: !hovered,
                                    child: Tooltip(
                                      message: l10n.musicPlay,
                                      child: GestureDetector(
                                        onTap:
                                            () => unawaited(
                                              _playAlbum(context, ref),
                                            ),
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
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.bodyStrong(
                      tone.text,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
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

/// 专辑卡悬停时从右侧滑出的装饰黑胶盘。
class _AlbumSlideVinyl extends StatelessWidget {
  const _AlbumSlideVinyl({required this.size, required this.accent});

  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const RadialGradient(
          colors: [
            Color(0xFF18181A),
            Color(0xFF0A0A0B),
            Color(0xFF1A1B1E),
            Color(0xFF0B0B0C),
          ],
          stops: [0.0, 0.45, 0.72, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 16,
            offset: const Offset(4, 6),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.30,
          height: size * 0.30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.85),
            border: Border.all(color: Colors.black, width: 2),
          ),
          child: Center(
            child: Container(
              width: size * 0.06,
              height: size * 0.06,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF0A0A0B),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _MusicTrackSort { title, artist, album, duration }

class _UnifiedTrackEntry {
  const _UnifiedTrackEntry.local(this.local) : online = null;
  const _UnifiedTrackEntry.online(this.online) : local = null;

  final MusicTrack? local;
  final OnlineTrack? online;

  String get title => local?.title ?? online?.title ?? '';
  String get artist => local?.artistName ?? online?.artistName ?? '';
  String get album => local?.albumTitle ?? online?.albumTitle ?? '';
  int get durationSeconds {
    if (local != null) return local!.durationSeconds ?? 0;
    final text = online?.durationText ?? '';
    final parts = text.split(':');
    if (parts.length == 2) {
      return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
    }
    return 0;
  }

  bool get isFavorite => local?.favorite ?? true;
}

/// 曲目页 Sliver 虚拟化构建：筛选/排序栏单盒 + `SliverFixedExtentList.builder(58)` O(1) 定高滚动，
/// 即使单页选择 100 首也仅实例化视口可见行。
List<Widget> _buildTracksViewSlivers({
  required BuildContext context,
  required List<MusicTrack> tracks,
  required List<OnlineTrack> onlineTracks,
  required TextEditingController search,
  required bool favoritesOnly,
  required _MusicTrackSort sort,
  required int page,
  required int pageSize,
  required VoidCallback onSearchChanged,
  required ValueChanged<bool> onFavoritesOnlyChanged,
  required ValueChanged<_MusicTrackSort> onSortChanged,
  required ValueChanged<int> onPageChanged,
  required ValueChanged<int> onPageSizeChanged,
  required VoidCallback onClearFilters,
  required ValueChanged<MusicTrack> onPlay,
  required ValueChanged<OnlineTrack>? onPlayOnline,
  required bool hasMoreOnline,
  required bool loadingMoreOnline,
  required VoidCallback? onLoadMoreOnline,
  required String? currentId,
  required bool playing,
}) {
  final l10n = AppLocalizations.of(context);
  final tone = DesktopCanvasTextTone.of(context);
  final allEntries = <_UnifiedTrackEntry>[
    for (final track in tracks) _UnifiedTrackEntry.local(track),
    for (final track in onlineTracks) _UnifiedTrackEntry.online(track),
  ];
  final query = search.text.trim().toLowerCase();
  final filtered =
      allEntries.where((entry) {
        if (favoritesOnly && !entry.isFavorite) {
          return false;
        }
        if (query.isEmpty) {
          return true;
        }
        return '${entry.title} ${entry.artist} ${entry.album}'
            .toLowerCase()
            .contains(query);
      }).toList();
  filtered.sort((a, b) {
    return switch (sort) {
      _MusicTrackSort.title => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
      _MusicTrackSort.artist => a.artist.toLowerCase().compareTo(
        b.artist.toLowerCase(),
      ),
      _MusicTrackSort.album => a.album.toLowerCase().compareTo(
        b.album.toLowerCase(),
      ),
      _MusicTrackSort.duration => a.durationSeconds.compareTo(
        b.durationSeconds,
      ),
    };
  });

  final showSourceBadges = onlineTracks.isNotEmpty;
  final totalPages = (filtered.length / pageSize).ceil().clamp(1, 1 << 30);
  final clampedPage = page.clamp(0, totalPages - 1);
  final start = clampedPage * pageSize;
  final visible = filtered.skip(start).take(pageSize).toList(growable: false);

  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 18,
                runSpacing: 12,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 300,
                        child: DesktopTextField(
                          key: const ValueKey<String>('desktop-music-search'),
                          controller: search,
                          onChanged: (_) => onSearchChanged(),
                          hint: l10n.desktopMusicSearchHint,
                          prefixIcon: DesktopIcons.search,
                          height: 36,
                        ),
                      ),
                      DesktopChipButton(
                        soft: true,
                        label: l10n.desktopFilterAll,
                        selected: !favoritesOnly,
                        count: allEntries.length,
                        onTap: () => onFavoritesOnlyChanged(false),
                      ),
                      DesktopChipButton(
                        soft: true,
                        label: l10n.desktopPinnedFavorites,
                        selected: favoritesOnly,
                        count:
                            allEntries
                                .where((entry) => entry.isFavorite)
                                .length,
                        onTap: () => onFavoritesOnlyChanged(true),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.desktopReaderSortLabel,
                        style: DesktopType.caption(
                          tone.text3,
                        ).copyWith(shadows: tone.textShadows),
                      ),
                      const SizedBox(width: 8),
                      DesktopSelect<_MusicTrackSort>(
                        value: sort,
                        variant: DesktopSelectVariant.small,
                        width: 158,
                        height: 36,
                        options: [
                          DesktopSelectOption(
                            value: _MusicTrackSort.title,
                            label: l10n.desktopSortTitle,
                          ),
                          DesktopSelectOption(
                            value: _MusicTrackSort.artist,
                            label: l10n.musicFieldArtist,
                          ),
                          DesktopSelectOption(
                            value: _MusicTrackSort.album,
                            label: l10n.desktopColAlbum,
                          ),
                          DesktopSelectOption(
                            value: _MusicTrackSort.duration,
                            label: l10n.musicFieldDuration,
                          ),
                        ],
                        onChanged: onSortChanged,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _TrackHead(),
        ],
      ),
    ),
    if (visible.isEmpty)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
          child: Row(
            children: [
              Text(
                l10n.desktopMusicNoTracks,
                style: DesktopType.dense(
                  tone.text3,
                ).copyWith(shadows: tone.textShadows),
              ),
              if (search.text.isNotEmpty || favoritesOnly) ...[
                const SizedBox(width: 12),
                DesktopButton(
                  label: l10n.desktopReaderClearFilters,
                  variant: DesktopButtonVariant.ghost,
                  onPressed: onClearFilters,
                ),
              ],
            ],
          ),
        ),
      )
    else
      SliverFixedExtentList.builder(
        itemExtent: 58.0,
        itemCount: visible.length,
        itemBuilder: (context, i) {
          final entry = visible[i];
          if (entry.local case final local?) {
            return _TrackRow(
              index: start + i,
              track: local,
              current:
                  'local:${local.id}' == currentId || local.id == currentId,
              playing: playing,
              onPlay: onPlay,
              sourceBadge: showSourceBadges ? l10n.musicDeckSourceLocal : null,
            );
          }
          final online = entry.online!;
          return _DesktopOnlineTrackRow(
            index: start + i,
            track: online,
            current: _onlineTrackKey(online) == currentId,
            playing: playing,
            onPlay: () => onPlayOnline?.call(online),
            sourceBadge: _musicPlatformBadgeLabel(l10n, online.platform),
          );
        },
      ),
    SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Divider(height: 1, color: tone.hairline),
          if (hasMoreOnline && onLoadMoreOnline != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Center(
                child: DesktopButton(
                  label: l10n.desktopMusicLoadMore,
                  variant: DesktopButtonVariant.soft,
                  busy: loadingMoreOnline,
                  onPressed: loadingMoreOnline ? null : onLoadMoreOnline,
                ),
              ),
            ),
          if (filtered.isNotEmpty)
            DesktopPager(
              page: clampedPage,
              totalItems: filtered.length,
              onPageChanged: onPageChanged,
              pageSize: pageSize,
              pageSizeOptions: const [20, 50, 100],
              onPageSizeChanged: onPageSizeChanged,
            ),
        ],
      ),
    ),
  ];
}
