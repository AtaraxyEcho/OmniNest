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
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_media_import_dialog.dart'
    show
        DesktopMediaImportKind,
        DesktopMediaImportSelection,
        showDesktopMediaImportDialog;
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_track_hue.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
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
part 'desktop_music_rows.dart';
part 'desktop_music_discovery.dart';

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
      showDesktopToast(context, l10n.musicAddToQueue, icon: DesktopIcons.queue);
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
            notification.metrics.axis != Axis.vertical ||
            notification is! ScrollUpdateNotification) {
          return false;
        }
        if (notification.metrics.extentAfter >= 320) {
          return false;
        }
        if (selectedOnlinePlaylist != null) {
          if (onlinePlaylistPage?.hasMore == true &&
              !onlinePlaylistLoadingMore) {
            unawaited(
              ref
                  .read(musicPlatformLibraryProvider.notifier)
                  .loadMorePlaylistTracks(selectedOnlinePlaylist),
            );
          }
        } else if (selectedPlaylist != null) {
          if (state?.detailPaging.hasMore == true &&
              state?.detailPaging.loadingMore != true) {
            unawaited(
              ref
                  .read(musicCenterControllerProvider.notifier)
                  .loadMorePlaylistTracks(),
            );
          }
        } else if (selectedArtist != null) {
          if (state?.detailPaging.hasMore == true &&
              state?.detailPaging.loadingMore != true) {
            unawaited(
              ref
                  .read(musicCenterControllerProvider.notifier)
                  .loadMoreArtistTracks(),
            );
          }
        } else if (selectedAlbum != null) {
          if (state?.detailPaging.hasMore == true &&
              state?.detailPaging.loadingMore != true) {
            unawaited(
              ref
                  .read(musicCenterControllerProvider.notifier)
                  .loadMoreAlbumTracks(),
            );
          }
        } else if (_tab == DesktopMusicTab.tracks) {
          if (state?.hasMoreTracks == true &&
              state?.tracksLoadingMore != true) {
            unawaited(
              ref.read(musicCenterControllerProvider.notifier).loadMoreTracks(),
            );
          }
          if (likedHasMore && !likedLoadingMore) {
            loadMoreLikedTracks();
          }
        } else if (_tab == DesktopMusicTab.favorites) {
          if (likedHasMore && !likedLoadingMore) {
            loadMoreLikedTracks();
          }
          if (ref.read(musicFavoriteTracksProvider).asData == null &&
              state?.hasMoreTracks == true &&
              state?.tracksLoadingMore != true) {
            unawaited(
              ref.read(musicCenterControllerProvider.notifier).loadMoreTracks(),
            );
          }
        } else if (_tab == DesktopMusicTab.history) {
          final historyState =
              ref.read(musicHistoryControllerProvider).asData?.value;
          if (historyState?.hasMore == true &&
              historyState?.loadingMore != true) {
            unawaited(
              ref.read(musicHistoryControllerProvider.notifier).loadMore(),
            );
          }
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
            // 音乐页头部采用无框悬浮羽化头：标题 + 内联计数 + 主导航分段 | 导入动作。
            DesktopStickySliver(
              child: DesktopPageHead(
                title: l10n.desktopNavMusic,
                countLabel:
                    (state?.tracks.length ?? 0) > 0
                        ? '${state!.tracks.length}'
                        : null,
                sticky: true,
                actions: [
                  _MusicNavigation(
                    value: _tab,
                    labels: labels,
                    onChanged: selectTab,
                  ),
                ],
                secondaryActions: [_importAction(context, l10n)],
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
                onSearchChanged: () => setState(() {}),
                onFavoritesOnlyChanged:
                    (value) => setState(() => _tracksFavoritesOnly = value),
                onSortChanged: (value) => setState(() => _tracksSort = value),
                onClearFilters: () {
                  _search.clear();
                  setState(() => _tracksFavoritesOnly = false);
                },
                onPlay: (track) => actions.playTrackById(track.id),
                onPlayOnline: (track) => _playOnlineLikedTrack(track).ignore(),
                loadingMore: state.tracksLoadingMore || likedLoadingMore,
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
                  if (likedLoadingMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: DesktopSpinner(size: 20)),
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

/// 音乐首页标签页内容：与页面状态分离，便于单独演进。
class _Home extends StatelessWidget {
  const _Home({
    required this.state,
    required this.playlists,
    required this.onlinePlaylists,
    required this.onlineTracks,
    required this.onlineLibrary,
    required this.currentId,
    required this.playing,
    required this.onSeeAlbums,
    required this.onOpenAlbum,
    required this.onOpenPlaylist,
    required this.onPlayPlaylist,
    required this.onOpenOnlinePlaylist,
    required this.onPlayOnlinePlaylist,
    required this.onPlayOnlineTracks,
    required this.onSeePlaylists,
    required this.onSeeArtists,
    required this.onSeeHistory,
    required this.onSeeDaily,
    required this.onTogglePlayback,
    required this.onOpenQueue,
    required this.onPlayQueueItem,
  });

  final MusicCenterState? state;
  final List<MusicPlaylist> playlists;
  final List<OnlinePlaylist> onlinePlaylists;
  final List<OnlineTrack> onlineTracks;
  final MusicPlatformLibraryState onlineLibrary;
  final String? currentId;
  final bool playing;
  final VoidCallback onSeeAlbums;
  final ValueChanged<MusicAlbum> onOpenAlbum;
  final ValueChanged<MusicPlaylist> onOpenPlaylist;
  final ValueChanged<MusicPlaylist> onPlayPlaylist;
  final ValueChanged<OnlinePlaylist> onOpenOnlinePlaylist;
  final ValueChanged<OnlinePlaylist> onPlayOnlinePlaylist;
  final ValueChanged<List<OnlineTrack>> onPlayOnlineTracks;
  final VoidCallback onSeePlaylists;
  final VoidCallback onSeeArtists;
  final VoidCallback onSeeHistory;
  final VoidCallback onSeeDaily;
  final VoidCallback onTogglePlayback;
  final VoidCallback onOpenQueue;
  final ValueChanged<int> onPlayQueueItem;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final albums =
        state?.albums.isNotEmpty == true
            ? state!.albums
            : (state?.dashboard.recentAlbums ?? const <MusicAlbum>[]);
    final album = albums.take(10).toList(growable: false);
    final onlineAlbums = _onlineAlbumGroups(onlineTracks);
    final localAlbumCount =
        (state?.dashboard.albumCount ?? 0) > 0
            ? state!.dashboard.albumCount
            : albums.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FocusHero(state: state, onTogglePlayback: onTogglePlayback),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DesktopChipButton(
              label: l10n.musicNavArtists,
              selected: false,
              onTap: onSeeArtists,
            ),
            DesktopChipButton(
              label: l10n.musicHistoryTitle,
              selected: false,
              onTap: onSeeHistory,
            ),
            DesktopChipButton(
              label: l10n.musicDailyRecommendationSection,
              selected: false,
              onTap: onSeeDaily,
            ),
          ],
        ),
        const SizedBox(height: 24),
        DesktopSection(
          title: l10n.musicNavAlbums,
          actionLabel: l10n.desktopSeeAllCount(
            localAlbumCount + onlineAlbums.length,
          ),
          onAction: onSeeAlbums,
          child: _AlbumRail(
            albums: album,
            onlineAlbums: onlineAlbums,
            currentId: currentId,
            playing: playing,
            onOpen: onOpenAlbum,
            onPlayOnline: onPlayOnlineTracks,
          ),
        ),
        DesktopSection(
          eyebrow: l10n.desktopMusicLibraryEyebrow,
          title: l10n.musicDeckPlaylists,
          actionLabel: l10n.desktopSeeAllCount(
            playlists.length + onlinePlaylists.length,
          ),
          onAction: onSeePlaylists,
          child: _PlaylistRail(
            playlists: playlists.take(8).toList(growable: false),
            onOpen: onOpenPlaylist,
            onPlay: onPlayPlaylist,
            onlinePlaylists: onlinePlaylists,
            onlineLibrary: onlineLibrary,
            onOpenOnline: onOpenOnlinePlaylist,
            onPlayOnline: onPlayOnlinePlaylist,
          ),
        ),
        DesktopSection(
          title: l10n.desktopUpNext,
          actionLabel: l10n.desktopOpenQueue,
          onAction: onOpenQueue,
          child: _QueueRows(state: state, onPlayAt: onPlayQueueItem),
        ),
      ],
    );
  }
}

/// 首次取曲库数据时保留当前分区的内容结构，避免空列表先闪成空态。
class _MusicLoadingSkeleton extends StatelessWidget {
  const _MusicLoadingSkeleton({required this.tab});

  final DesktopMusicTab tab;

  @override
  Widget build(BuildContext context) {
    return switch (tab) {
      DesktopMusicTab.home => const _MusicHomeSkeleton(),
      DesktopMusicTab.tracks ||
      DesktopMusicTab.favorites ||
      DesktopMusicTab.history ||
      DesktopMusicTab.daily => const _MusicTracksSkeleton(),
      DesktopMusicTab.albums ||
      DesktopMusicTab.artists ||
      DesktopMusicTab.playlists => const _MusicGridSkeleton(),
    };
  }
}

class _MusicHomeSkeleton extends StatelessWidget {
  const _MusicHomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 350,
          child: Row(
            children: [
              const SizedBox(
                width: 280,
                height: 280,
                child: DesktopSkeletonBox(radius: 16),
              ),
              const SizedBox(width: 40),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const DesktopSkeletonBox(width: 132, height: 11),
                    const SizedBox(height: 14),
                    const FractionallySizedBox(
                      widthFactor: 0.68,
                      alignment: Alignment.centerLeft,
                      child: DesktopSkeletonBox(height: 48, radius: 12),
                    ),
                    const SizedBox(height: 12),
                    const DesktopSkeletonBox(width: 220, height: 14),
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        const DesktopSkeletonBox(width: 88, height: 38),
                        const SizedBox(width: 10),
                        const DesktopSkeletonBox(width: 132, height: 38),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const DesktopSkeletonBox(width: 82, height: 10),
        const SizedBox(height: 7),
        const DesktopSkeletonBox(width: 140, height: 24),
        const SizedBox(height: 18),
        const _MusicGridSkeleton(),
      ],
    );
  }
}

class _MusicTracksSkeleton extends StatelessWidget {
  const _MusicTracksSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const DesktopSkeletonBox(width: 250, height: 36),
            const SizedBox(width: 12),
            const DesktopSkeletonBox(width: 90, height: 32),
            const Spacer(),
            const DesktopSkeletonBox(width: 120, height: 32),
          ],
        ),
        const SizedBox(height: 16),
        const DesktopSkeletonRows(count: 8, avatar: false),
      ],
    );
  }
}

class _MusicGridSkeleton extends StatelessWidget {
  const _MusicGridSkeleton();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 200).floor().clamp(2, 8);
        final width = (constraints.maxWidth - (columns - 1) * 18) / columns;
        return Wrap(
          spacing: 18,
          runSpacing: 24,
          children: [
            for (var index = 0; index < columns; index++)
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: DesktopSkeletonBox(radius: 14, index: index * 3),
                    ),
                    const SizedBox(height: 10),
                    FractionallySizedBox(
                      widthFactor: 0.72,
                      alignment: Alignment.centerLeft,
                      child: DesktopSkeletonBox(
                        height: 13,
                        index: index * 3 + 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    FractionallySizedBox(
                      widthFactor: 0.48,
                      alignment: Alignment.centerLeft,
                      child: DesktopSkeletonBox(
                        height: 11,
                        index: index * 3 + 2,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 首页“接下来播放”前五条队列行（支持拖拽调整顺序；无待播条目时展示紧凑空态占位）。
class _QueueRows extends ConsumerWidget {
  const _QueueRows({required this.state, required this.onPlayAt});

  final MusicCenterState? state;
  final ValueChanged<int> onPlayAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = state?.playbackItems.take(5).toList() ?? const [];
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TrackHead(),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: DesktopEmpty(
              small: true,
              icon: DesktopIcons.queue,
              message: l10n.desktopMusicEmptyQueue,
              description: l10n.desktopMusicEmptyQueueHint,
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: items.length,
            onReorderItem: (oldIndex, adjustedIndex) {
              final rawIndex =
                  adjustedIndex >= oldIndex ? adjustedIndex + 1 : adjustedIndex;
              ref
                  .read(musicCenterControllerProvider.notifier)
                  .reorderQueue(oldIndex, rawIndex);
            },
            itemBuilder: (context, i) {
              final entry = items[i];
              return ReorderableDelayedDragStartListener(
                key: ValueKey<String>('home-queue-${entry.playableKey}-$i'),
                index: i,
                child: _TrackRow(
                  index: i,
                  track: entry.track,
                  current: entry.playableKey == state?.currentItem?.playableKey,
                  playing: state?.isPlaying ?? false,
                  onPlay: (_) => onPlayAt(i),
                  draggableToQueue: false,
                ),
              );
            },
          ),
        const SizedBox(height: 8),
        Divider(height: 1, color: DesktopCanvasTextTone.of(context).hairline),
      ],
    );
  }
}

/// 导入动作独立于页面骨架，避免新增发现入口后挤压主页面的源码长度预算。
extension _DesktopMusicImport on _DesktopMusicPageState {
  Widget _importAction(BuildContext context, AppLocalizations l10n) {
    final appContainer = ProviderScope.containerOf(context, listen: false);
    bool isCurrentSession(int epoch) =>
        appContainer.read(sessionEpochProvider) == epoch;

    Future<void> completeImport(
      MediaImportBatchResult result, {
      required int sessionEpoch,
    }) async {
      if (result.imported.isEmpty || !isCurrentSession(sessionEpoch)) return;
      final taskWaiter = appContainer.read(mediaImportTaskWaiterProvider);
      for (final file in result.imported) {
        if (!isCurrentSession(sessionEpoch)) return;
        final taskId = file.mediaAutoImportTaskId;
        if (taskId == null || taskId.isEmpty) continue;
        try {
          await taskWaiter.waitForTerminal(taskId);
        } on Object catch (error) {
          if (isCurrentSession(sessionEpoch) && mounted && context.mounted) {
            showDesktopToast(
              context,
              failureToast(l10n, l10n.filesImport, error),
              kind: DesktopToastKind.warn,
            );
          }
        }
        if (!isCurrentSession(sessionEpoch)) return;
      }
      if (!isCurrentSession(sessionEpoch)) return;
      await appContainer
          .read(musicScanJobControllerProvider.notifier)
          .startScan();
      if (!isCurrentSession(sessionEpoch)) return;
      await appContainer.read(musicCenterControllerProvider.notifier).refresh();
    }

    return MediaImportButton(
      key: _mediaImportKey,
      subsystemDirectory: 'Music',
      allowSharedSpace: true,
      acceptedExtensions: importExtensionsFor(DesktopImportModule.music),
      label: l10n.filesImport,
      onPressedOverride: () => unawaited(_openImportDialog(context, l10n)),
      buttonBuilder:
          (context, {required onPressed, required busy}) => DesktopButton(
            label: l10n.filesImport,
            icon: DesktopIcons.download,
            variant: DesktopButtonVariant.soft,
            subtle: true,
            topZone: true,
            onPressed: onPressed,
            busy: busy,
          ),
      onFilesPicked: (files, spaceType) {
        final importSessionEpoch = appContainer.read(sessionEpochProvider);
        ref
            .read(mediaImportQueueProvider.notifier)
            .enqueue(
              files: files,
              directoryName: 'Music',
              spaceType: spaceType,
              reuseExistingFiles: false,
              titleForFile:
                  (file) =>
                      '${l10n.desktopMediaImportTaskMusic} · ${file.name}',
              onComplete: (result) async {
                await completeImport(result, sessionEpoch: importSessionEpoch);
                if (!isCurrentSession(importSessionEpoch) ||
                    !mounted ||
                    !context.mounted) {
                  return;
                }
                if (result.failures.isEmpty) {
                  showDesktopToast(
                    context,
                    l10n.importComplete(result.imported.length),
                    icon: DesktopIcons.check,
                  );
                } else {
                  showDesktopToast(
                    context,
                    l10n.importFailed,
                    kind: DesktopToastKind.warn,
                  );
                }
              },
            );
        showDesktopToast(
          context,
          l10n.desktopMediaImportQueued(files.length),
          icon: DesktopIcons.download,
          actionLabel: l10n.desktopViewTasks,
          onAction:
              () => appContainer
                  .read(desktopShellProvider.notifier)
                  .setPanel(DesktopPanel.tasks),
        );
      },
      onImportComplete: () async {
        await appContainer
            .read(musicScanJobControllerProvider.notifier)
            .startScan();
        if (!mounted || !context.mounted) return;
        await appContainer
            .read(musicCenterControllerProvider.notifier)
            .refresh();
      },
    );
  }

  Future<void> _openImportDialog(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final selection = await showDesktopMediaImportDialog(
      context,
      kind: DesktopMediaImportKind.music,
      allowSharedSpace: true,
    );
    if (!mounted || !context.mounted || selection == null) return;
    if (selection.deviceFiles.isNotEmpty) {
      await _mediaImportKey.currentState?.importFiles(
        selection.deviceFiles,
        spaceType: selection.spaceType,
      );
      return;
    }
    if (selection.fileNodeIds.isNotEmpty) {
      await _importExistingFiles(context, l10n, selection);
    }
  }

  Future<void> _importExistingFiles(
    BuildContext context,
    AppLocalizations l10n,
    DesktopMediaImportSelection selection,
  ) async {
    try {
      final tasks = await ref
          .read(fileBrowserControllerProvider.notifier)
          .requestMediaImports(
            fileNodeIds: selection.fileNodeIds,
            mediaType: 'MUSIC',
          );
      if (!mounted || !context.mounted) return;
      showDesktopToast(
        context,
        l10n.importProcessing(tasks.length),
        kind: DesktopToastKind.info,
      );
      final taskWaiter = ref.read(mediaImportTaskWaiterProvider);
      for (final task in tasks) {
        try {
          await taskWaiter.waitForTerminal(task.taskId);
        } on Object catch (error) {
          if (!mounted || !context.mounted) return;
          showDesktopToast(
            context,
            failureToast(l10n, l10n.filesImport, error),
            kind: DesktopToastKind.warn,
          );
        }
        if (!mounted || !context.mounted) return;
      }
      await ref.read(musicCenterControllerProvider.notifier).refresh();
    } on Object catch (error) {
      if (!mounted || !context.mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesImport, error),
        kind: DesktopToastKind.error,
      );
    }
  }
}

/// 专辑点入的详情 Sliver 组：统一编辑感英雄卡 + 虚拟化曲目表。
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
  final skin = DesktopSkin.of(context);
  final runtime = tracks.fold<int>(
    0,
    (total, track) => total + (track.durationSeconds ?? 0),
  );
  final albumCoverUrl = _resolveAlbumCoverUrl(album, tracks);
  final tint = desktopTrackHue(tracks.firstOrNull?.hue, skin.accent);

  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        key: ValueKey<String>('desktop-music-album-detail-${album.id}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopDetailBackBar(label: l10n.musicNavAlbums, onBack: onBack),
          DesktopDetailHeroSurface(
            tintColor: tint,
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 700;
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
                        color: Colors.black.withValues(alpha: 0.32),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                        spreadRadius: -8,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    child: DesktopCover(
                      url: albumCoverUrl,
                      kind: DesktopCoverKind.music,
                      fallbackIcon: DesktopIcons.music,
                      cacheKey: 'desktop-album-detail-${album.id}',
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
                    DesktopChip(l10n.musicNavAlbums, solid: true),
                    const SizedBox(height: 12),
                    Text(
                      album.title,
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
                        album.artistName,
                        l10n.musicDeckTrackCount(tracks.length),
                        if (runtime > 0)
                          formatDesktopClock(Duration(seconds: runtime)),
                      ].join(' · '),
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
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
    if (tracks.isEmpty)
      SliverToBoxAdapter(
        child: DesktopDetailPanel(
          padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
          child: DesktopEmpty(
            icon: DesktopIcons.music,
            message: l10n.musicAlbumNoTracks,
            large: true,
          ),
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
