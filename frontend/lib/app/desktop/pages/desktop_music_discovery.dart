part of 'desktop_music_page.dart';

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
    final activePrimary =
        _kPrimaryMusicTabs.contains(value) ? value : DesktopMusicTab.home;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DesktopSeg<DesktopMusicTab>(
          options: _kPrimaryMusicTabs,
          value: activePrimary,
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
            if (state.hasMore)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Center(
                  child: DesktopButton(
                    label: l10n.musicHistoryLoadMore,
                    variant: DesktopButtonVariant.soft,
                    busy: state.loadingMore,
                    onPressed:
                        () => unawaited(
                          ref
                              .read(musicHistoryControllerProvider.notifier)
                              .loadMore(),
                        ),
                  ),
                ),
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
