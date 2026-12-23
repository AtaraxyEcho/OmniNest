import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/desktop_import_filter.dart';
import 'package:omninest/app/desktop/desktop_player_bar.dart'
    show formatDesktopClock;
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/pages/desktop_music_metadata_drawer.dart';
import 'package:omninest/app/desktop/pages/desktop_music_playlist_picker.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_media_import_dialog.dart'
    show
        DesktopMediaImportKind,
        DesktopMediaImportSelection,
        showDesktopMediaImportDialog;
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_track_hue.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show MediaImportButton, MediaImportButtonState;
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/application/media_import_queue_controller.dart';
import 'package:omninest/features/files/application/media_import_service.dart'
    show MediaImportBatchResult;
import 'package:omninest/features/music/application/music_artist_albums_controller.dart';
import 'package:omninest/features/music/application/music_daily_recommendation_controller.dart';
import 'package:omninest/features/music/application/music_history_controller.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/video/application/media_import_task_waiter.dart';

// 页面骨架、主视觉和曲目行分开放置，以职责拆分满足单文件长度守卫。
part 'desktop_music_widgets.dart';
part 'desktop_music_widgets_lists.dart';
part 'desktop_music_widgets_albums.dart';
part 'desktop_music_rows.dart';
part 'desktop_music_loading.dart';
part 'desktop_music_album_detail.dart';
part 'desktop_music_platform.dart';
part 'desktop_music_home.dart';
part 'desktop_music_import.dart';
part 'desktop_music_discovery.dart';
part 'desktop_music_discovery_actions.dart';
part 'desktop_music_online_playlist_detail.dart';

/// 桌面音乐页（样例 `Music.tsx` 的 Home/Tracks/Albums）。
enum DesktopMusicTab {
  home,
  tracks,
  albums,
  artists,
  playlists,
  favorites,
  history,
  daily,
}

class DesktopMusicPage extends ConsumerStatefulWidget {
  const DesktopMusicPage({this.initialTab = DesktopMusicTab.home, super.key});

  final DesktopMusicTab initialTab;

  @override
  ConsumerState<DesktopMusicPage> createState() => _DesktopMusicPageState();
}

class _DesktopMusicPageState extends ConsumerState<DesktopMusicPage> {
  late DesktopMusicTab _tab = widget.initialTab;
  OnlinePlaylist? _selectedOnlinePlaylist;
  final TextEditingController _search = TextEditingController();
  bool _tracksFavoritesOnly = false;
  _MusicTrackSort _tracksSort = _MusicTrackSort.title;
  int _tracksPage = 0;
  int _tracksPageSize = 20;
  final GlobalKey<MediaImportButtonState> _mediaImportKey =
      GlobalKey<MediaImportButtonState>();

  void _setSelectedOnlinePlaylist(OnlinePlaylist? playlist) {
    if (_selectedOnlinePlaylist == playlist) return;
    setState(() => _selectedOnlinePlaylist = playlist);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openPlaylist(MusicPlaylist playlist) async {
    if (_selectedOnlinePlaylist != null) {
      setState(() => _selectedOnlinePlaylist = null);
    }
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .openPlaylist(playlist);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.musicOpenPlaylist, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _openAlbum(MusicAlbum album) async {
    if (_selectedOnlinePlaylist != null) {
      setState(() => _selectedOnlinePlaylist = null);
    }
    final l10n = AppLocalizations.of(context);
    try {
      await ref.read(musicCenterControllerProvider.notifier).openAlbum(album);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.musicNavAlbums, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _playSelectedPlaylist({
    bool shuffle = false,
    MusicTrack? startTrack,
  }) async {
    final current = ref.read(musicCenterControllerProvider).asData?.value;
    final playlist = current?.selectedPlaylist;
    if (playlist == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    try {
      final tracks = current?.selectedPlaylistTracks ?? const <MusicTrack>[];
      if (!mounted || tracks.isEmpty) {
        return;
      }
      final ordered = tracks.toList(growable: true);
      if (shuffle) {
        ordered.shuffle();
      }
      final startIndex =
          startTrack == null
              ? 0
              : ordered.indexWhere((track) => track.id == startTrack.id);
      await controller.playItems(
        ordered.map(MusicPlayableItem.local).toList(growable: false),
        startIndex: startIndex < 0 ? 0 : startIndex,
        source: MusicQueueSource(
          kind: MusicQueueSourceKind.playlist,
          id: playlist.id,
          title: playlist.name,
        ),
      );
      unawaited(
        _streamPlaylistQueue(
          playlistId: playlist.id,
          seededTrackIds: tracks.map((track) => track.id).toSet(),
          shuffle: shuffle,
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.musicPlay, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _playFavoriteTrack(MusicTrack startTrack) async {
    final controller = ref.read(musicCenterControllerProvider.notifier);
    try {
      final remoteFavorites =
          ref.read(musicFavoriteTracksProvider).asData?.value;
      final current = ref.read(musicCenterControllerProvider).asData?.value;
      final favorites =
          remoteFavorites ??
          current?.tracks
              .where((track) => track.favorite)
              .toList(growable: false) ??
          const <MusicTrack>[];
      final startIndex = favorites.indexWhere(
        (track) => track.id == startTrack.id,
      );
      if (favorites.isEmpty || startIndex < 0) {
        return;
      }
      await controller.playItems(
        favorites.map(MusicPlayableItem.local).toList(growable: false),
        startIndex: startIndex,
        source: MusicQueueSource.transient,
      );
      if (remoteFavorites == null) {
        unawaited(
          _streamFavoriteQueue(
            seededTrackIds: favorites.map((track) => track.id).toSet(),
            startTrackId: startTrack.id,
          ),
        );
      }
    } on Object catch (error) {
      if (mounted) {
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
  }

  Future<void> _addSelectedPlaylistToQueue() async {
    final current = ref.read(musicCenterControllerProvider).asData?.value;
    final playlist = current?.selectedPlaylist;
    if (playlist == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(musicCenterControllerProvider.notifier);
    try {
      final tracks = current?.selectedPlaylistTracks ?? const <MusicTrack>[];
      if (!mounted) {
        return;
      }
      if (tracks.isEmpty) {
        return;
      }
      controller.enqueueItems(
        tracks.map(MusicPlayableItem.local),
        playNext: false,
      );
      unawaited(
        _streamPlaylistQueue(
          playlistId: playlist.id,
          seededTrackIds: tracks.map((track) => track.id).toSet(),
        ),
      );
      showDesktopToast(
        context,
        l10n.musicPlayNextAdded,
        icon: DesktopIcons.queue,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.musicAddToQueue, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _streamPlaylistQueue({
    required String playlistId,
    required Set<String> seededTrackIds,
    bool shuffle = false,
  }) async {
    // 使用容器级引用继续流式追加：切到「正在播放」或其它页面后不会中途断流。
    final container = ProviderScope.containerOf(context, listen: false);
    final controller = container.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededTrackIds};
    while (true) {
      final current =
          container.read(musicCenterControllerProvider).asData?.value;
      final playlist = current?.selectedPlaylist;
      if (current == null || playlist == null || playlist.id != playlistId) {
        return;
      }
      final paging = current.detailPaging;
      if (!paging.hasMore || paging.loadingMore) {
        return;
      }
      final beforeCount = current.selectedPlaylistTracks.length;
      await controller.loadMorePlaylistTracks();
      final latest =
          container.read(musicCenterControllerProvider).asData?.value;
      if (latest == null ||
          latest.selectedPlaylist?.id != playlistId ||
          latest.selectedPlaylistTracks.length <= beforeCount) {
        return;
      }
      final additions = latest.selectedPlaylistTracks
          .where((track) => knownIds.add(track.id))
          .toList(growable: true);
      if (shuffle) additions.shuffle();
      controller.enqueueItems(
        additions.map(MusicPlayableItem.local),
        playNext: false,
      );
    }
  }

  Future<void> _streamFavoriteQueue({
    required Set<String> seededTrackIds,
    required String startTrackId,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final controller = container.read(musicCenterControllerProvider.notifier);
    final knownIds = <String>{...seededTrackIds};
    while (true) {
      final current =
          container.read(musicCenterControllerProvider).asData?.value;
      if (current == null ||
          !current.hasMoreTracks ||
          !current.playbackItems.any(
            (item) => item.playableKey == 'local:$startTrackId',
          )) {
        return;
      }
      final beforeCount = current.tracks.length;
      await controller.loadMoreTracks();
      final latest =
          container.read(musicCenterControllerProvider).asData?.value;
      if (latest == null || latest.tracks.length <= beforeCount) {
        return;
      }
      final additions = latest.tracks
          .where((track) => track.favorite && knownIds.add(track.id))
          .map(MusicPlayableItem.local)
          .toList(growable: false);
      controller.enqueueItems(additions, playNext: false);
    }
  }

  Future<void> _reorderSelectedPlaylistTracks(
    int oldIndex,
    int newIndex,
  ) async {
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .reorderSelectedPlaylistTracks(oldIndex, newIndex);
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
        kind: DesktopToastKind.error,
      );
    }
  }

  Future<void> _editPlaylist({MusicPlaylist? playlist}) async {
    final l10n = AppLocalizations.of(context);
    final taken =
        ref
            .read(musicCenterControllerProvider)
            .asData
            ?.value
            .playlists
            .where((item) => item.id != playlist?.id)
            .map((item) => item.name.toLowerCase())
            .toSet() ??
        const <String>{};
    final result = await showDesktopDrawer<(String, String)>(
      context,
      width: 440,
      builder: (_) => _PlaylistEditor(playlist: playlist, takenNames: taken),
    );
    if (result == null || !mounted) {
      return;
    }
    final controller = ref.read(musicCenterControllerProvider.notifier);
    try {
      if (playlist == null) {
        await controller.createPlaylist(
          name: result.$1,
          description: result.$2.isEmpty ? null : result.$2,
        );
      } else {
        await controller.updatePlaylist(
          playlist,
          name: result.$1,
          description: result.$2.isEmpty ? null : result.$2,
        );
      }
      if (mounted) {
        showDesktopToast(
          context,
          playlist == null ? l10n.musicCreatePlaylist : l10n.musicMetadataSaved,
          icon: DesktopIcons.check,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(
            l10n,
            playlist == null
                ? l10n.musicCreatePlaylist
                : l10n.musicEditPlaylist,
            error,
          ),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _deletePlaylist(MusicPlaylist playlist) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            eyebrow: l10n.musicDeckPlaylists,
            title: l10n.musicDeletePlaylistTitle,
            content: Text(
              l10n.musicDeletePlaylistMessage(playlist.name),
              style: DesktopType.dense(DesktopSkin.of(dialogContext).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.filesCancel,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.musicDeletePlaylist,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .deletePlaylist(playlist);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.musicDeletePlaylist, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  Future<void> _playPlaylistDirect(MusicPlaylist playlist) async {
    await ref
        .read(musicCenterControllerProvider.notifier)
        .openPlaylist(playlist);
    if (!mounted) {
      return;
    }
    await _playSelectedPlaylist();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final musicAsync = ref.watch(musicCenterControllerProvider);
    final state = musicAsync.asData?.value;
    final platformAsync = ref.watch(musicPlatformLibraryProvider);
    final platform =
        platformAsync.asData?.value ?? const MusicPlatformLibraryState();
    final likedTracks = platform.likedTracks;
    final onlinePlaylists = platform.playlists;
    final knownPlatformTracks = _knownPlatformTracks(platform);
    final dailyRecommendation =
        ref.watch(musicDailyRecommendationProvider).asData?.value;
    final likedPlatformApis = _likedPlatformApis(platform);
    final likedHasMore = platform.hasMoreLikedTracks(likedPlatformApis);
    final likedLoadingMore = platform.loadingMoreLiked;
    void loadMoreLikedTracks() {
      if (likedPlatformApis.isEmpty || likedLoadingMore || !likedHasMore) {
        return;
      }
      unawaited(
        ref
            .read(musicPlatformLibraryProvider.notifier)
            .loadMoreLikedTracks(likedPlatformApis),
      );
    }

    final actions = ref.watch(musicPortalActionsProvider);
    final selectedPlaylist =
        state?.section == MusicSection.playlistDetail
            ? state?.selectedPlaylist
            : null;
    final selectedAlbum =
        state?.section == MusicSection.albumDetail
            ? state?.selectedAlbum
            : null;
    final selectedArtist =
        state?.section == MusicSection.artistDetail
            ? state?.selectedArtist
            : null;
    final albumTracks = state?.selectedAlbumTracks ?? const <MusicTrack>[];
    final artistTracks = state?.selectedArtistTracks ?? const <MusicTrack>[];
    Widget initialContent() =>
        musicAsync.hasError
            ? DesktopErrorView(
              message: errorReason(musicAsync.error!, l10n),
              onRetry: () => ref.invalidate(musicCenterControllerProvider),
            )
            : _MusicLoadingSkeleton(tab: _tab);

    final labels = <DesktopMusicTab, String>{
      DesktopMusicTab.home: l10n.desktopNavHome,
      DesktopMusicTab.tracks: l10n.desktopMusicTracks,
      DesktopMusicTab.albums: l10n.musicNavAlbums,
      DesktopMusicTab.artists: l10n.musicNavArtists,
      DesktopMusicTab.playlists: l10n.musicNavPlaylists,
      DesktopMusicTab.favorites: l10n.musicNavFavorites,
      DesktopMusicTab.history: l10n.musicHistoryTitle,
      DesktopMusicTab.daily: l10n.musicDailyRecommendationSection,
    };
    void selectTab(DesktopMusicTab value) {
      setState(() {
        _tab = value;
        _selectedOnlinePlaylist = null;
      });
      if (value == DesktopMusicTab.history) {
        unawaited(ref.read(musicHistoryControllerProvider.notifier).refresh());
      }
    }

    final selectedOnlinePlaylist = _selectedOnlinePlaylist;
    final onlinePlaylistKey =
        selectedOnlinePlaylist == null
            ? null
            : '${selectedOnlinePlaylist.platform}:${selectedOnlinePlaylist.playlistId}';
    final onlinePlaylistPage =
        onlinePlaylistKey == null
            ? null
            : platform.playlistTracks[onlinePlaylistKey];
    final onlinePlaylistLoading =
        onlinePlaylistKey != null &&
        platform.loadingPlaylistKeys.contains(onlinePlaylistKey);
    final onlinePlaylistLoadingMore =
        onlinePlaylistKey != null &&
        platform.appendingPlaylistKeys.contains(onlinePlaylistKey);
    final onlinePlaylistError =
        onlinePlaylistKey == null ? null : platform.failures[onlinePlaylistKey];

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
            notification is! ScrollUpdateNotification) {
          return false;
        }
        if (selectedOnlinePlaylist != null &&
            notification.metrics.extentAfter < 320 &&
            onlinePlaylistPage?.hasMore == true &&
            !onlinePlaylistLoadingMore) {
          unawaited(
            ref
                .read(musicPlatformLibraryProvider.notifier)
                .loadMorePlaylistTracks(selectedOnlinePlaylist),
          );
        } else if (selectedPlaylist != null &&
            notification.metrics.extentAfter < 320 &&
            state?.detailPaging.hasMore == true &&
            state?.detailPaging.loadingMore != true) {
          unawaited(
            ref
                .read(musicCenterControllerProvider.notifier)
                .loadMorePlaylistTracks(),
          );
        } else if (selectedArtist != null &&
            notification.metrics.extentAfter < 320 &&
            state?.detailPaging.hasMore == true &&
            state?.detailPaging.loadingMore != true) {
          unawaited(
            ref
                .read(musicCenterControllerProvider.notifier)
                .loadMoreArtistTracks(),
          );
        } else if (selectedAlbum != null &&
            notification.metrics.extentAfter < 320 &&
            state?.detailPaging.hasMore == true &&
            state?.detailPaging.loadingMore != true) {
          unawaited(
            ref
                .read(musicCenterControllerProvider.notifier)
                .loadMoreAlbumTracks(),
          );
        } else if (selectedAlbum == null &&
            selectedArtist == null &&
            selectedPlaylist == null &&
            selectedOnlinePlaylist == null &&
            _tab == DesktopMusicTab.tracks &&
            notification.metrics.extentAfter < 320 &&
            state?.hasMoreTracks == true &&
            state?.tracksLoadingMore != true) {
          unawaited(
            ref.read(musicCenterControllerProvider.notifier).loadMoreTracks(),
          );
        }
        return false;
      },
      child: DesktopSliverPage(
        scrollStorageKey: const PageStorageKey<String>('desktop-music-scroll'),
        topPadding: DesktopMetrics.pageTopPaddingCompact,
        slivers: [
          if (selectedArtist != null)
            ..._buildArtistDetailSlivers(
              context: context,
              artist: selectedArtist,
              tracks: artistTracks,
              currentId: state?.currentItem?.track.id,
              playing: state?.isPlaying ?? false,
              loadingMore: state?.detailPaging.loadingMore ?? false,
              onBack:
                  () =>
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .closeArtist(),
              onPlay: () => _playArtistTracks(),
              onShuffle: () => _playArtistTracks(shuffle: true),
              onAddToQueue: _enqueueArtistTracks,
              onTrackPlay: (track) => _playArtistTracks(startTrack: track),
              onOpenAlbum: (album) => _openAlbum(album).ignore(),
            )
          else if (selectedAlbum != null)
            ..._buildAlbumDetailSlivers(
              context: context,
              album: selectedAlbum,
              tracks: albumTracks,
              currentId: state?.currentItem?.track.id,
              playing: state?.isPlaying ?? false,
              onBack:
                  () =>
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .closeAlbum(),
              onPlay: () => _playAlbumTracks(albumTracks),
              onShuffle: () => _playAlbumTracks(albumTracks, shuffle: true),
              onAddToQueue: () => _enqueueAlbumTracks(albumTracks),
              onTrackPlay:
                  (track) => _playAlbumTracks(albumTracks, startTrack: track),
            )
          else if (selectedOnlinePlaylist != null)
            ..._buildOnlinePlaylistDetailSlivers(
              context: context,
              playlist: selectedOnlinePlaylist,
              coverUrl: platform.coverUrlForPlaylist(selectedOnlinePlaylist),
              tracks: onlinePlaylistPage?.items ?? const <OnlineTrack>[],
              loading: onlinePlaylistLoading,
              loadingMore: onlinePlaylistLoadingMore,
              errorMessage: onlinePlaylistError,
              currentId: state?.currentItem?.playableKey,
              playing: state?.isPlaying ?? false,
              onBack: () => setState(() => _selectedOnlinePlaylist = null),
              onRetry:
                  () => unawaited(
                    ref
                        .read(musicPlatformLibraryProvider.notifier)
                        .loadPlaylistTracks(
                          selectedOnlinePlaylist,
                          forceRefresh: true,
                        ),
                  ),
              onPlay:
                  () => unawaited(
                    _playOnlinePlaylistTracks(
                      selectedOnlinePlaylist,
                      onlinePlaylistPage?.items ?? const <OnlineTrack>[],
                    ),
                  ),
              onShuffle:
                  () => unawaited(
                    _playOnlinePlaylistTracks(
                      selectedOnlinePlaylist,
                      onlinePlaylistPage?.items ?? const <OnlineTrack>[],
                      shuffle: true,
                    ),
                  ),
              onAddToQueue:
                  () => _enqueueOnlinePlaylistTracks(
                    selectedOnlinePlaylist,
                    onlinePlaylistPage?.items ?? const <OnlineTrack>[],
                  ),
              onTrackPlay:
                  (track) => unawaited(
                    _playOnlinePlaylistTracks(
                      selectedOnlinePlaylist,
                      onlinePlaylistPage?.items ?? const <OnlineTrack>[],
                      startTrack: track,
                    ),
                  ),
            )
          else if (selectedPlaylist != null)
            ..._buildPlaylistDetailSlivers(
              context: context,
              playlist: selectedPlaylist,
              tracks: state?.selectedPlaylistTracks ?? const <MusicTrack>[],
              loadingMore: state?.detailPaging.loadingMore ?? false,
              currentId: state?.currentItem?.track.id,
              playing: state?.isPlaying ?? false,
              onBack:
                  () =>
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .closePlaylist(),
              onPlay: () => _playSelectedPlaylist(),
              onShuffle: () => _playSelectedPlaylist(shuffle: true),
              onAddToQueue: _addSelectedPlaylistToQueue,
              onEdit: () => _editPlaylist(playlist: selectedPlaylist),
              onDelete: () => _deletePlaylist(selectedPlaylist),
              onTrackPlay: (track) => _playSelectedPlaylist(startTrack: track),
              onRemoveTrack:
                  (track) => unawaited(
                    removeDesktopTrackFromSelectedPlaylist(
                      context: context,
                      ref: ref,
                      playlist: selectedPlaylist,
                      track: track,
                    ),
                  ),
              onReorderTracks:
                  selectedPlaylist.playlistType.toUpperCase() == 'CUSTOM'
                      ? (oldIndex, newIndex) => unawaited(
                        _reorderSelectedPlaylistTracks(oldIndex, newIndex),
                      )
                      : null,
              onBrowseTracks: () {
                ref
                    .read(musicCenterControllerProvider.notifier)
                    .closePlaylist();
                setState(() => _tab = DesktopMusicTab.tracks);
              },
            )
          else ...[
            // 音乐页头部（标题 + 导入 + 分类栏）统一走吸顶磨砂分类栏。
            DesktopStickySliver(
              child: DesktopPageHead(
                eyebrow:
                    l10n
                        .desktopMusicHeadline(
                          state?.tracks.length ?? 0,
                          state?.albums.length ?? 0,
                        )
                        .toUpperCase(),
                title: l10n.desktopNavMusic,
                sticky: true,
                actions: [
                  _importAction(context, l10n),
                  _MusicNavigation(
                    value: _tab,
                    labels: labels,
                    onChanged: selectTab,
                  ),
                ],
              ),
            ),
            if (_tab == DesktopMusicTab.playlists && state != null)
              ..._buildPlaylistGridSlivers(
                context: context,
                playlists: state.playlists,
                onlinePlaylists: onlinePlaylists,
                onlineLibrary: platform,
                onOpen: _openPlaylist,
                onPlay: (playlist) => unawaited(_playPlaylistDirect(playlist)),
                onEdit: (playlist) => _editPlaylist(playlist: playlist),
                onDelete: (playlist) => _deletePlaylist(playlist),
                onOpenOnline: _openOnlinePlaylist,
                onPlayOnline:
                    (playlist) => _playOnlinePlaylist(playlist).ignore(),
                onCreate: () => _editPlaylist(),
              )
            else if (_tab == DesktopMusicTab.albums && state != null)
              ..._buildAlbumGridSlivers(
                context: context,
                albums: state.albums,
                emptyLabel: l10n.musicNoAlbums,
                onOpen: (album) => _openAlbum(album).ignore(),
                onlineTracks: knownPlatformTracks,
                currentId: state.currentItem?.playableKey,
                playing: state.isPlaying,
                onPlayOnline: _playOnlineTracks,
              )
            else if (_tab == DesktopMusicTab.tracks && state != null)
              ..._buildTracksViewSlivers(
                context: context,
                tracks: state.tracks,
                onlineTracks: likedTracks,
                search: _search,
                favoritesOnly: _tracksFavoritesOnly,
                sort: _tracksSort,
                page: _tracksPage,
                pageSize: _tracksPageSize,
                onSearchChanged: () => setState(() => _tracksPage = 0),
                onFavoritesOnlyChanged:
                    (value) => setState(() {
                      _tracksFavoritesOnly = value;
                      _tracksPage = 0;
                    }),
                onSortChanged:
                    (value) => setState(() {
                      _tracksSort = value;
                      _tracksPage = 0;
                    }),
                onPageChanged: (value) => setState(() => _tracksPage = value),
                onPageSizeChanged:
                    (value) => setState(() {
                      _tracksPageSize = value;
                      _tracksPage = 0;
                    }),
                onClearFilters: () {
                  _search.clear();
                  setState(() {
                    _tracksFavoritesOnly = false;
                    _tracksPage = 0;
                  });
                },
                onPlay: (track) => actions.playTrackById(track.id),
                onPlayOnline: (track) => _playOnlineLikedTrack(track).ignore(),
                hasMoreOnline: likedHasMore,
                loadingMoreOnline: likedLoadingMore,
                onLoadMoreOnline: loadMoreLikedTracks,
                currentId: state.currentItem?.playableKey,
                playing: state.isPlaying,
              )
            else if (_tab == DesktopMusicTab.favorites && state != null)
              ...() {
                final favLocals =
                    ref.watch(musicFavoriteTracksProvider).asData?.value ??
                    state.tracks
                        .where((track) => track.favorite)
                        .toList(growable: false);
                final favEntries = <_UnifiedTrackEntry>[
                  for (final track in favLocals)
                    _UnifiedTrackEntry.local(track),
                  for (final track in likedTracks)
                    _UnifiedTrackEntry.online(track),
                ];
                if (favEntries.isEmpty) {
                  return <Widget>[
                    SliverToBoxAdapter(
                      child: DesktopEmpty(
                        message: l10n.musicNoFavoritesYet,
                        icon: DesktopIcons.heart,
                        description: l10n.musicNoFavoritesHint,
                        large: true,
                      ),
                    ),
                  ];
                }
                final showSourceBadges = likedTracks.isNotEmpty;
                final currentKey = state.currentItem?.playableKey;
                final isPlaying = state.isPlaying;
                return <Widget>[
                  SliverToBoxAdapter(child: _TrackHead()),
                  SliverFixedExtentList.builder(
                    itemExtent: 58.0,
                    itemCount: favEntries.length,
                    itemBuilder: (context, i) {
                      final entry = favEntries[i];
                      if (entry.local case final local?) {
                        return _TrackRow(
                          index: i,
                          track: local,
                          current:
                              'local:${local.id}' == currentKey ||
                              local.id == currentKey,
                          playing: isPlaying,
                          onPlay: _playFavoriteTrack,
                          sourceBadge:
                              showSourceBadges
                                  ? l10n.musicDeckSourceLocal
                                  : null,
                        );
                      }
                      final online = entry.online!;
                      return _DesktopOnlineTrackRow(
                        index: i,
                        track: online,
                        current: _onlineTrackKey(online) == currentKey,
                        playing: isPlaying,
                        onPlay: () => _playOnlineLikedTrack(online).ignore(),
                        sourceBadge: _musicPlatformBadgeLabel(
                          l10n,
                          online.platform,
                        ),
                      );
                    },
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Divider(
                        height: 1,
                        color: DesktopCanvasTextTone.of(context).hairline,
                      ),
                    ),
                  ),
                  if (likedHasMore)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Center(
                          child: DesktopButton(
                            label: l10n.desktopMusicLoadMore,
                            variant: DesktopButtonVariant.soft,
                            busy: likedLoadingMore,
                            onPressed:
                                likedLoadingMore ? null : loadMoreLikedTracks,
                          ),
                        ),
                      ),
                    ),
                ];
              }()
            else
              SliverToBoxAdapter(
                child: switch (_tab) {
                  DesktopMusicTab.home when state == null => initialContent(),
                  DesktopMusicTab.home => _Home(
                    state: state,
                    playlists: state?.playlists ?? const <MusicPlaylist>[],
                    onlinePlaylists: onlinePlaylists,
                    onlineTracks: knownPlatformTracks,
                    onlineLibrary: platform,
                    currentId: state?.currentItem?.playableKey,
                    playing: state?.isPlaying ?? false,
                    onSeeAlbums:
                        () => setState(() => _tab = DesktopMusicTab.albums),
                    onOpenAlbum: (album) => _openAlbum(album).ignore(),
                    onOpenPlaylist: _openPlaylist,
                    onPlayPlaylist: _playPlaylistDirect,
                    onOpenOnlinePlaylist: _openOnlinePlaylist,
                    onPlayOnlinePlaylist:
                        (playlist) => _playOnlinePlaylist(playlist).ignore(),
                    onPlayOnlineTracks: _playOnlineTracks,
                    onSeePlaylists:
                        () => setState(() => _tab = DesktopMusicTab.playlists),
                    onSeeArtists: () => selectTab(DesktopMusicTab.artists),
                    onSeeHistory: () => selectTab(DesktopMusicTab.history),
                    onSeeDaily: () => selectTab(DesktopMusicTab.daily),
                    onTogglePlayback: () => actions.togglePlayback(),
                    onOpenQueue:
                        () => ref
                            .read(desktopShellProvider.notifier)
                            .setDockTab(DesktopDockTab.queue),
                    onPlayQueueItem:
                        (index) => actions.playQueueAt(index).ignore(),
                  ),
                  DesktopMusicTab.artists when state == null =>
                    initialContent(),
                  DesktopMusicTab.artists => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: DesktopLink(
                          label: l10n.desktopNavMusic,
                          icon: DesktopIcons.left,
                          trailing: false,
                          onPressed: () => selectTab(DesktopMusicTab.home),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ArtistsView(
                        artists: state?.artists ?? const <MusicArtist>[],
                        onlineTracks: knownPlatformTracks,
                        currentId: state?.currentItem?.playableKey,
                        playing: state?.isPlaying ?? false,
                        onOpenLocal: (artist) => _openArtist(artist).ignore(),
                        onPlayLocal: (artist) => _playArtist(artist).ignore(),
                        onPlayOnline:
                            (tracks) => _playOnlineTracks(tracks).ignore(),
                      ),
                    ],
                  ),
                  DesktopMusicTab.daily => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: DesktopLink(
                          label: l10n.desktopNavMusic,
                          icon: DesktopIcons.left,
                          trailing: false,
                          onPressed: () => selectTab(DesktopMusicTab.home),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _DailyRecommendationView(
                        currentId: state?.currentItem?.playableKey,
                        playing: state?.isPlaying ?? false,
                        onPlayAll:
                            dailyRecommendation == null
                                ? null
                                : () => unawaited(
                                  _playOnlineTracks(dailyRecommendation.tracks),
                                ),
                        onPlayTrack:
                            (tracks, track) =>
                                _playOnlineTracks(
                                  tracks,
                                  startTrack: track,
                                ).ignore(),
                      ),
                    ],
                  ),
                  DesktopMusicTab.history => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: DesktopLink(
                          label: l10n.desktopNavMusic,
                          icon: DesktopIcons.left,
                          trailing: false,
                          onPressed: () => selectTab(DesktopMusicTab.home),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _HistoryView(
                        currentId: state?.currentItem?.playableKey,
                        playing: state?.isPlaying ?? false,
                        onPlay: (entry) => _playHistoryEntry(entry).ignore(),
                      ),
                    ],
                  ),
                  DesktopMusicTab.playlists => initialContent(),
                  DesktopMusicTab.tracks => initialContent(),
                  DesktopMusicTab.favorites => initialContent(),
                  DesktopMusicTab.albums => initialContent(),
                },
              ),
          ],
        ],
      ),
    );
  }
}
