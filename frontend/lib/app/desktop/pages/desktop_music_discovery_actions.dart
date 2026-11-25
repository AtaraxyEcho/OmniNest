part of 'desktop_music_page.dart';

const List<String> _desktopMusicQualityLevels = <String>[
  'hires',
  'lossless',
  'exhigh',
  'higher',
  'standard',
];

const Map<String, int> _desktopMusicQualityOrder = <String, int>{
  'jymaster': 0,
  'jyeffect': 1,
  'sky': 2,
  'dolby': 3,
  'hires': 4,
  'lossless': 5,
  'exhigh': 6,
  'higher': 7,
  'standard': 8,
};

Future<void> _saveMusicQuality(BuildContext context, String quality) async {
  final l10n = AppLocalizations.of(context);
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    await container
        .read(musicLocalPreferencesControllerProvider.notifier)
        .setOnlineQuality(quality);
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      l10n.musicSaveFailed(errorReason(error, l10n)),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

extension _DesktopMusicDiscovery on _DesktopMusicPageState {
  Future<void> _openArtist(MusicArtist artist) async {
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
