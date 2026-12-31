import 'dart:async';

import 'package:flutter/services.dart';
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
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_track_hue.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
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
import 'package:omninest/features/music/application/music_daily_recommendation_controller.dart';
import 'package:omninest/features/music/application/music_deck_source_selection_controller.dart';
import 'package:omninest/features/music/application/music_history_controller.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/domain/music_track_sorter.dart';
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
  final ScrollController _scroll = ScrollController();
  late DesktopMusicTab _tab = widget.initialTab;
  OnlinePlaylist? _selectedOnlinePlaylist;
  List<OnlineTrack>? _selectedOnlineAlbum;
  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _tracksFavoritesOnly = false;
  MusicTrackSortSpec _favoritesSort = const MusicTrackSortSpec();
  final GlobalKey<MediaImportButtonState> _mediaImportKey =
      GlobalKey<MediaImportButtonState>();

  void _clearOnlineSelections() {
    if (_selectedOnlinePlaylist == null && _selectedOnlineAlbum == null) {
      return;
    }
    setState(() {
      _selectedOnlinePlaylist = null;
      _selectedOnlineAlbum = null;
    });
  }

  void _resetScrollToTop() {
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.jumpTo(0);
    }
  }

  void _setSelectedOnlinePlaylist(OnlinePlaylist? playlist) {
    if (_selectedOnlinePlaylist == playlist && _selectedOnlineAlbum == null) {
      return;
    }
    setState(() {
      _selectedOnlinePlaylist = playlist;
      _selectedOnlineAlbum = null;
    });
    _resetScrollToTop();
  }

  void _openOnlineAlbum(List<OnlineTrack> tracks) {
    if (tracks.isEmpty) return;
    setState(() {
      _selectedOnlineAlbum = tracks;
      _selectedOnlinePlaylist = null;
    });
    _resetScrollToTop();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _openPlaylist(MusicPlaylist playlist) async {
    _clearOnlineSelections();
    _resetScrollToTop();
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
    _clearOnlineSelections();
    _resetScrollToTop();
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
    final knownPlatformTracks = ref.watch(_desktopKnownPlatformTracksProvider);
    final onlineAlbumGroups = ref.watch(_desktopOnlineAlbumGroupsProvider);
    final availableOnlinePlatforms = <MusicPlatform>{
      for (final status in platform.connectedStatuses)
        if (MusicPlatform.tryFromApiValue(status.platform) case final p?
            when p != MusicPlatform.local)
          p,
      for (final entry in platform.playlistsByPlatform.entries)
        if (entry.value.isNotEmpty)
          if (MusicPlatform.tryFromApiValue(entry.key) case final p?
              when p != MusicPlatform.local)
            p,
      for (final entry in platform.likedTracksByPlatform.entries)
        if (entry.value.items.isNotEmpty)
          if (MusicPlatform.tryFromApiValue(entry.key) case final p?
              when p != MusicPlatform.local)
            p,
    }.toList(growable: false);
    final showSourceFilter = availableOnlinePlatforms.isNotEmpty;
    final selectedSources =
        showSourceFilter
            ? ref.watch(musicDeckSourceSelectionProvider)
            : const <MusicPlatform>{};
    final includeLocal =
        !showSourceFilter ||
        selectedSources.isEmpty ||
        selectedSources.contains(MusicPlatform.local);
    final selectedOnlinePlatforms =
        showSourceFilter
            ? selectedSources
                .where((source) => source != MusicPlatform.local)
                .toSet()
            : const <MusicPlatform>{};
    final includeOnline =
        !showSourceFilter ||
        selectedSources.isEmpty ||
        selectedOnlinePlatforms.isNotEmpty;
    final MusicPlatform? activeSourceChoice =
        !showSourceFilter
            ? null
            : includeLocal &&
                (selectedOnlinePlatforms.isEmpty && selectedSources.isEmpty ||
                    selectedOnlinePlatforms.length >=
                        availableOnlinePlatforms.length)
            ? null
            : includeLocal && selectedOnlinePlatforms.isEmpty
            ? MusicPlatform.local
            : !includeLocal && selectedOnlinePlatforms.length == 1
            ? selectedOnlinePlatforms.first
            : null;
    bool matchesOnlinePlatform(String rawPlatform) {
      if (!includeOnline) return false;
      if (selectedOnlinePlatforms.isEmpty) return true;
      final parsed = MusicPlatform.tryFromApiValue(rawPlatform);
      return parsed == null || selectedOnlinePlatforms.contains(parsed);
    }

    final filteredLocalTracks =
        includeLocal
            ? (state?.tracks ?? const <MusicTrack>[])
            : const <MusicTrack>[];
    final filteredLikedTracks =
        includeOnline
            ? likedTracks
                .where((track) => matchesOnlinePlatform(track.platform))
                .toList(growable: false)
            : const <OnlineTrack>[];
    final filteredOnlinePlaylists =
        includeOnline
            ? onlinePlaylists
                .where((playlist) => matchesOnlinePlatform(playlist.platform))
                .toList(growable: false)
            : const <OnlinePlaylist>[];
    final filteredKnownPlatformTracks =
        includeOnline
            ? knownPlatformTracks
                .where((track) => matchesOnlinePlatform(track.platform))
                .toList(growable: false)
            : const <OnlineTrack>[];
    final filteredOnlineAlbumGroups =
        includeOnline
            ? onlineAlbumGroups
                .where(
                  (group) =>
                      group.isNotEmpty &&
                      matchesOnlinePlatform(group.first.platform),
                )
                .toList(growable: false)
            : const <List<OnlineTrack>>[];
    final filteredLocalAlbums =
        includeLocal
            ? (state?.albums ?? const <MusicAlbum>[])
            : const <MusicAlbum>[];
    final filteredLocalPlaylists =
        includeLocal
            ? (state?.playlists ?? const <MusicPlaylist>[])
            : const <MusicPlaylist>[];
    final filteredRecentItems = (state?.recentItems ??
            const <MusicPlayableItem>[])
        .where((item) {
          if (item.isLocal) return includeLocal;
          if (!includeOnline) return false;
          if (selectedOnlinePlatforms.isEmpty) return true;
          final refObj = item.ref;
          return refObj is! OnlineMusicRef ||
              selectedOnlinePlatforms.contains(refObj.platform);
        })
        .toList(growable: false);
    final showSourceBadges =
        includeLocal && includeOnline && filteredLikedTracks.isNotEmpty;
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
    final albumTracks = state?.selectedAlbumTracks ?? const <MusicTrack>[];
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
      DesktopMusicTab.playlists: l10n.musicNavPlaylists,
      DesktopMusicTab.favorites: l10n.musicNavFavorites,
      DesktopMusicTab.history: l10n.musicHistoryTitle,
      DesktopMusicTab.daily: l10n.musicDailyRecommendationSection,
    };
    void selectTab(DesktopMusicTab value) {
      final changed =
          _tab != value ||
          _selectedOnlinePlaylist != null ||
          _selectedOnlineAlbum != null;
      if (!changed) {
        if (_scroll.hasClients && _scroll.offset > 1.0) {
          unawaited(
            _scroll.animateTo(
              0,
              duration: DesktopMotion.of(context, DesktopMotion.fade),
              curve: DesktopMotion.ease,
            ),
          );
        }
        return;
      }
      setState(() {
        _tab = value;
        _selectedOnlinePlaylist = null;
        _selectedOnlineAlbum = null;
      });
      _resetScrollToTop();
      if (value == DesktopMusicTab.history) {
        unawaited(ref.read(musicHistoryControllerProvider.notifier).refresh());
      }
    }

    final selectedOnlinePlaylist = _selectedOnlinePlaylist;
    final selectedOnlineAlbum = _selectedOnlineAlbum;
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

    void handleEscapeBack() {
      if (_searchFocusNode.hasFocus) {
        if (_search.text.isNotEmpty) {
          _search.clear();
          setState(() {});
        }
        _searchFocusNode.unfocus();
        return;
      }
      if (selectedAlbum != null) {
        ref.read(musicCenterControllerProvider.notifier).closeAlbum();
      } else if (selectedOnlinePlaylist != null ||
          selectedOnlineAlbum != null) {
        _clearOnlineSelections();
      } else if (selectedPlaylist != null) {
        ref.read(musicCenterControllerProvider.notifier).closePlaylist();
      } else if (_tab == DesktopMusicTab.daily ||
          _tab == DesktopMusicTab.history) {
        selectTab(DesktopMusicTab.home);
      }
    }

    void focusSearch() {
      if (_tab != DesktopMusicTab.tracks) {
        selectTab(DesktopMusicTab.tracks);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _searchFocusNode.requestFocus();
        });
        return;
      }
      _searchFocusNode.requestFocus();
    }

    final totalTrackCount =
        filteredLocalTracks.length + filteredLikedTracks.length;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): handleEscapeBack,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            focusSearch,
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): focusSearch,
      },
      child: Focus(
        autofocus: true,
        child: NotificationListener<ScrollNotification>(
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
                  ref
                      .read(musicCenterControllerProvider.notifier)
                      .loadMoreTracks(),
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
                  ref
                      .read(musicCenterControllerProvider.notifier)
                      .loadMoreTracks(),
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
            controller: _scroll,
            scrollStorageKey: const PageStorageKey<String>(
              'desktop-music-scroll',
            ),
            topPadding: DesktopMetrics.pageTopPaddingCompact,
            slivers: [
              if (selectedAlbum != null)
                ..._buildAlbumDetailSlivers(
                  context: context,
                  album: selectedAlbum,
                  tracks: albumTracks,
                  currentId: state?.currentItem?.playableKey,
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
                      (track) =>
                          _playAlbumTracks(albumTracks, startTrack: track),
                  onViewAlbum: _viewAlbumForItem,
                )
              else if (selectedOnlinePlaylist != null)
                ..._buildOnlinePlaylistDetailSlivers(
                  context: context,
                  playlist: selectedOnlinePlaylist,
                  coverUrl: platform.coverUrlForPlaylist(
                    selectedOnlinePlaylist,
                  ),
                  tracks: onlinePlaylistPage?.items ?? const <OnlineTrack>[],
                  loading: onlinePlaylistLoading,
                  loadingMore: onlinePlaylistLoadingMore,
                  errorMessage: onlinePlaylistError,
                  currentId: state?.currentItem?.playableKey,
                  playing: state?.isPlaying ?? false,
                  onBack: _clearOnlineSelections,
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
                  onViewAlbum: _viewAlbumForItem,
                )
              else if (selectedOnlineAlbum != null)
                ..._buildOnlineAlbumDetailSlivers(
                  context: context,
                  tracks: selectedOnlineAlbum,
                  currentId: state?.currentItem?.playableKey,
                  playing: state?.isPlaying ?? false,
                  onBack: _clearOnlineSelections,
                  onPlay: () => _playOnlineTracks(selectedOnlineAlbum).ignore(),
                  onShuffle:
                      () =>
                          _playOnlineTracks(
                            selectedOnlineAlbum,
                            shuffle: true,
                          ).ignore(),
                  onAddToQueue: () {
                    ref
                        .read(musicCenterControllerProvider.notifier)
                        .enqueueItems(
                          selectedOnlineAlbum.map(_safeOnlinePlayableItem),
                          playNext: false,
                        );
                    showDesktopToast(
                      context,
                      l10n.musicAddToQueue,
                      icon: DesktopIcons.queue,
                    );
                  },
                  onTrackPlay:
                      (track) =>
                          _playOnlineTracks(
                            selectedOnlineAlbum,
                            startTrack: track,
                          ).ignore(),
                )
              else if (selectedPlaylist != null)
                ..._buildPlaylistDetailSlivers(
                  context: context,
                  playlist: selectedPlaylist,
                  tracks: state?.selectedPlaylistTracks ?? const <MusicTrack>[],
                  loadingMore: state?.detailPaging.loadingMore ?? false,
                  currentId: state?.currentItem?.playableKey,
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
                  onTrackPlay:
                      (track) => _playSelectedPlaylist(startTrack: track),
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
                  onViewAlbum: _viewAlbumForItem,
                )
              else if (_tab == DesktopMusicTab.daily)
                ..._buildDailyRecommendationSlivers(
                  context: context,
                  ref: ref,
                  recommendation: ref.watch(musicDailyRecommendationProvider),
                  currentId: state?.currentItem?.playableKey,
                  playing: state?.isPlaying ?? false,
                  onBack: () => selectTab(DesktopMusicTab.home),
                  onPlayAll: (tracks) => _playOnlineTracks(tracks).ignore(),
                  onShuffleAll:
                      (tracks) =>
                          _playOnlineTracks(tracks, shuffle: true).ignore(),
                  onEnqueueAll: (tracks) {
                    ref
                        .read(musicCenterControllerProvider.notifier)
                        .enqueueItems(
                          tracks.map(_safeOnlinePlayableItem),
                          playNext: false,
                        );
                    showDesktopToast(
                      context,
                      l10n.musicAddToQueue,
                      icon: DesktopIcons.queue,
                    );
                  },
                  onPlayTrack:
                      (tracks, track) =>
                          _playOnlineTracks(tracks, startTrack: track).ignore(),
                  onViewAlbum: _viewAlbumForItem,
                )
              else if (_tab == DesktopMusicTab.history)
                ..._buildHistorySlivers(
                  context: context,
                  ref: ref,
                  history: ref.watch(musicHistoryControllerProvider),
                  localTracks: state?.tracks ?? const <MusicTrack>[],
                  currentId: state?.currentItem?.playableKey,
                  playing: state?.isPlaying ?? false,
                  onBack: () => selectTab(DesktopMusicTab.home),
                  onPlay: (entry) => _playHistoryEntry(entry).ignore(),
                  onViewAlbum: _viewAlbumForItem,
                  includeLocal: includeLocal,
                  includeOnline: includeOnline,
                  selectedOnlinePlatforms: selectedOnlinePlatforms,
                  showSourceBadges: includeLocal && includeOnline,
                )
              else ...[
                // 音乐页头部采用无框悬浮羽化头：标题 + 合并曲目计数 + 5 项主导航分段 | 来源筛选 + 导入动作。
                DesktopStickySliver(
                  child: DesktopPageHead(
                    title: l10n.desktopNavMusic,
                    countLabel: totalTrackCount > 0 ? '$totalTrackCount' : null,
                    sticky: true,
                    actionsRightAlignedWhenWrapped: true,
                    actions: [
                      _MusicNavigation(
                        value: _tab,
                        labels: labels,
                        onChanged: selectTab,
                      ),
                    ],
                    secondaryActions: [
                      if (showSourceFilter)
                        _MusicSourceFilter(
                          onlinePlatforms: availableOnlinePlatforms,
                          selected: activeSourceChoice,
                          onChanged:
                              (next) => ref
                                  .read(
                                    musicDeckSourceSelectionProvider.notifier,
                                  )
                                  .selectSingleOrAll(
                                    next,
                                    available: <MusicPlatform>{
                                      MusicPlatform.local,
                                      ...availableOnlinePlatforms,
                                    },
                                  ),
                        ),
                      _importAction(context, l10n),
                    ],
                  ),
                ),
                if (_tab == DesktopMusicTab.playlists && state != null)
                  ..._buildPlaylistGridSlivers(
                    context: context,
                    playlists: filteredLocalPlaylists,
                    onlinePlaylists: filteredOnlinePlaylists,
                    onlineLibrary: platform,
                    onOpen: _openPlaylist,
                    onPlay:
                        (playlist) => unawaited(_playPlaylistDirect(playlist)),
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
                    albums: filteredLocalAlbums,
                    emptyLabel: l10n.musicNoAlbums,
                    onOpen: (album) => _openAlbum(album).ignore(),
                    onlineTracks: filteredKnownPlatformTracks,
                    currentId: state.currentItem?.playableKey,
                    playing: state.isPlaying,
                    onOpenOnline: _openOnlineAlbum,
                    onPlayOnline: _playOnlineTracks,
                  )
                else if (_tab == DesktopMusicTab.tracks && state != null)
                  ..._buildTracksViewSlivers(
                    context: context,
                    tracks: filteredLocalTracks,
                    onlineTracks: filteredLikedTracks,
                    showSourceBadges: showSourceBadges,
                    hasActiveSourceFilter:
                        showSourceFilter && activeSourceChoice != null,
                    search: _search,
                    searchFocusNode: _searchFocusNode,
                    favoritesOnly: _tracksFavoritesOnly,
                    sort: state.tracksSort,
                    onSearchChanged: () => setState(() {}),
                    onFavoritesOnlyChanged:
                        (value) => setState(() => _tracksFavoritesOnly = value),
                    onSortFieldSelected:
                        (field) => unawaited(
                          ref
                              .read(musicCenterControllerProvider.notifier)
                              .setTracksSort(
                                MusicTrackSortSpec(
                                  field: field,
                                  ascending: field.defaultAscending,
                                ),
                              ),
                        ),
                    onSortColumnTapped:
                        (field) => unawaited(
                          ref
                              .read(musicCenterControllerProvider.notifier)
                              .setTracksSort(
                                state.tracksSort.toggleOrSelect(field),
                              ),
                        ),
                    onToggleSortDirection:
                        () => unawaited(
                          ref
                              .read(musicCenterControllerProvider.notifier)
                              .setTracksSort(state.tracksSort.flipped()),
                        ),
                    onClearFilters: () {
                      _search.clear();
                      setState(() => _tracksFavoritesOnly = false);
                      if (showSourceFilter && activeSourceChoice != null) {
                        ref
                            .read(musicDeckSourceSelectionProvider.notifier)
                            .selectSingleOrAll(
                              null,
                              available: <MusicPlatform>{
                                MusicPlatform.local,
                                ...availableOnlinePlatforms,
                              },
                            );
                      }
                    },
                    onPlay: (track) => actions.playTrackById(track.id),
                    onPlayOnline:
                        (track) => _playOnlineLikedTrack(track).ignore(),
                    loadingMore:
                        (includeLocal && state.tracksLoadingMore) ||
                        (includeOnline && likedLoadingMore),
                    currentId: state.currentItem?.playableKey,
                    playing: state.isPlaying,
                    onViewAlbum: _viewAlbumForItem,
                  )
                else if (_tab == DesktopMusicTab.favorites && state != null)
                  ...() {
                    final favLocals =
                        includeLocal
                            ? (ref
                                    .watch(musicFavoriteTracksProvider)
                                    .asData
                                    ?.value ??
                                state.tracks
                                    .where((track) => track.favorite)
                                    .toList(growable: false))
                            : const <MusicTrack>[];
                    final favEntries = sortMusicEntries<_UnifiedTrackEntry>(
                      <_UnifiedTrackEntry>[
                        for (final track in favLocals)
                          _UnifiedTrackEntry.local(track),
                        for (final track in filteredLikedTracks)
                          _UnifiedTrackEntry.online(track),
                      ],
                      spec: _favoritesSort,
                      titleOf: (entry) => entry.title,
                      artistOf: (entry) => entry.artist,
                      albumOf: (entry) => entry.album,
                      durationSecondsOf: (entry) => entry.durationSeconds,
                      discNumberOf: (entry) => entry.discNumber,
                      trackNumberOf: (entry) => entry.trackNumber,
                    );
                    if (favEntries.isEmpty) {
                      return <Widget>[
                        SliverToBoxAdapter(
                          child: DesktopDetailPanel(
                            padding: const EdgeInsets.symmetric(
                              vertical: 42,
                              horizontal: 24,
                            ),
                            child: DesktopEmpty(
                              message: l10n.musicNoFavoritesYet,
                              icon: DesktopIcons.heart,
                              description: l10n.musicNoFavoritesHint,
                              large: true,
                            ),
                          ),
                        ),
                      ];
                    }
                    final currentKey = state.currentItem?.playableKey;
                    final isPlaying = state.isPlaying;
                    return <Widget>[
                      DesktopDetailSliverPanel(
                        slivers: [
                          SliverToBoxAdapter(
                            child: _TrackHead(
                              sortSpec: _favoritesSort,
                              onSortColumn:
                                  (field) => setState(
                                    () =>
                                        _favoritesSort = _favoritesSort
                                            .toggleOrSelect(field),
                                  ),
                            ),
                          ),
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
                                  onViewAlbum: _viewAlbumForItem,
                                );
                              }
                              final online = entry.online!;
                              return _DesktopMusicTrackRow(
                                index: i,
                                item: _safeOnlinePlayableItem(online),
                                current: _onlineTrackKey(online) == currentKey,
                                playing: isPlaying,
                                onPlay:
                                    () =>
                                        _playOnlineLikedTrack(online).ignore(),
                                sourceBadge:
                                    showSourceBadges
                                        ? _musicPlatformBadgeLabel(
                                          l10n,
                                          online.platform,
                                        )
                                        : null,
                                onViewAlbum: _viewAlbumForItem,
                              );
                            },
                          ),
                        ],
                      ),
                      if (includeOnline && likedLoadingMore)
                        const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(child: DesktopSpinner(size: 20)),
                          ),
                        ),
                    ];
                  }()
                else if (_tab == DesktopMusicTab.home && state != null)
                  ..._buildHomeSlivers(
                    context: context,
                    state: state,
                    includeLocal: includeLocal,
                    showDailySpotlight: includeOnline,
                    recentItems: filteredRecentItems,
                    playlists: filteredLocalPlaylists,
                    onlinePlaylists: filteredOnlinePlaylists,
                    onlineAlbums: filteredOnlineAlbumGroups,
                    onlineLibrary: platform,
                    currentId: state.currentItem?.playableKey,
                    playing: state.isPlaying,
                    onSeeAlbums:
                        () => setState(() => _tab = DesktopMusicTab.albums),
                    onOpenAlbum: (album) => _openAlbum(album).ignore(),
                    onOpenOnlineAlbum: _openOnlineAlbum,
                    onOpenPlaylist: _openPlaylist,
                    onPlayPlaylist: _playPlaylistDirect,
                    onOpenOnlinePlaylist: _openOnlinePlaylist,
                    onPlayOnlinePlaylist:
                        (playlist) => _playOnlinePlaylist(playlist).ignore(),
                    onPlayOnlineTracks:
                        (tracks) => _playOnlineTracks(tracks).ignore(),
                    onPlayDailyTrack:
                        (tracks, track) =>
                            _playOnlineTracks(
                              tracks,
                              startTrack: track,
                            ).ignore(),
                    onPlayRecentAt: (index) {
                      if (index < 0 || index >= filteredRecentItems.length) {
                        return;
                      }
                      ref
                          .read(musicCenterControllerProvider.notifier)
                          .playItems(filteredRecentItems, startIndex: index)
                          .ignore();
                    },
                    onSeePlaylists:
                        () => setState(() => _tab = DesktopMusicTab.playlists),
                    onSeeHistory: () => selectTab(DesktopMusicTab.history),
                    onSeeDaily: () => selectTab(DesktopMusicTab.daily),
                    onTogglePlayback: () => actions.togglePlayback(),
                    onOpenQueue:
                        () => ref
                            .read(desktopShellProvider.notifier)
                            .setDockTab(DesktopDockTab.queue),
                    onPlayQueueItem:
                        (index) => actions.playQueueAt(index).ignore(),
                    onViewAlbum: _viewAlbumForItem,
                  )
                else
                  SliverToBoxAdapter(child: initialContent()),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 将音乐首页拆分为独立 Slivers（焦点 Bento / 最近听过 / 专辑轨 / 歌单轨 / 接下来播放），
/// 让屏外轨道与队列随滚动按需挂载与解码，消除首次进入 `/music` 的单帧全量构建与 25+ 封面解码风暴。
List<Widget> _buildHomeSlivers({
  required BuildContext context,
  required MusicCenterState state,
  required bool includeLocal,
  required bool showDailySpotlight,
  required List<MusicPlayableItem> recentItems,
  required List<MusicPlaylist> playlists,
  required List<OnlinePlaylist> onlinePlaylists,
  required List<List<OnlineTrack>> onlineAlbums,
  required MusicPlatformLibraryState onlineLibrary,
  required String? currentId,
  required bool playing,
  required VoidCallback onSeeAlbums,
  required ValueChanged<MusicAlbum> onOpenAlbum,
  required ValueChanged<List<OnlineTrack>> onOpenOnlineAlbum,
  required ValueChanged<MusicPlaylist> onOpenPlaylist,
  required ValueChanged<MusicPlaylist> onPlayPlaylist,
  required ValueChanged<OnlinePlaylist> onOpenOnlinePlaylist,
  required ValueChanged<OnlinePlaylist> onPlayOnlinePlaylist,
  required ValueChanged<List<OnlineTrack>> onPlayOnlineTracks,
  required void Function(List<OnlineTrack> tracks, OnlineTrack track)
  onPlayDailyTrack,
  required ValueChanged<int> onPlayRecentAt,
  required VoidCallback onSeePlaylists,
  required VoidCallback onSeeHistory,
  required VoidCallback onSeeDaily,
  required VoidCallback onTogglePlayback,
  required VoidCallback onOpenQueue,
  required ValueChanged<int> onPlayQueueItem,
  required ValueChanged<MusicPlayableItem> onViewAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  final albums =
      !includeLocal
          ? const <MusicAlbum>[]
          : state.albums.isNotEmpty
          ? state.albums
          : state.dashboard.recentAlbums;
  final album = albums.take(10).toList(growable: false);
  final localAlbumCount =
      !includeLocal
          ? 0
          : state.dashboard.albumCount > 0
          ? state.dashboard.albumCount
          : albums.length;

  return <Widget>[
    SliverToBoxAdapter(
      key: const ValueKey<String>('desktop-music-home-hero'),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 30),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bentoWide =
                showDailySpotlight && constraints.maxWidth >= 1020;
            final hero = _FocusHero(
              state: state,
              compact: bentoWide,
              onTogglePlayback: onTogglePlayback,
            );
            if (!showDailySpotlight) {
              return hero;
            }
            final dailyCard = _HomeDailySpotlightCard(
              currentId: currentId,
              playing: playing,
              onOpenDaily: onSeeDaily,
              onPlayAll: onPlayOnlineTracks,
              onPlayTrack: onPlayDailyTrack,
            );
            if (bentoWide) {
              return SizedBox(
                height: 320,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 13, child: hero),
                    const SizedBox(width: 18),
                    Expanded(flex: 9, child: dailyCard),
                  ],
                ),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [hero, const SizedBox(height: 16), dailyCard],
            );
          },
        ),
      ),
    ),
    SliverToBoxAdapter(
      key: const ValueKey<String>('desktop-music-home-recent'),
      child: DesktopSection(
        title: l10n.musicHistoryTitle,
        actionLabel: l10n.musicViewAllSimple,
        onAction: onSeeHistory,
        child: _HomeRecentQuickGrid(
          items: recentItems,
          currentId: currentId,
          playing: playing,
          onPlay: onPlayRecentAt,
          onSeeHistory: onSeeHistory,
        ),
      ),
    ),
    SliverToBoxAdapter(
      key: const ValueKey<String>('desktop-music-home-albums'),
      child: DesktopSection(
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
          onOpenOnline: onOpenOnlineAlbum,
          onPlayOnline: onPlayOnlineTracks,
        ),
      ),
    ),
    SliverToBoxAdapter(
      key: const ValueKey<String>('desktop-music-home-playlists'),
      child: DesktopSection(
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
    ),
    SliverToBoxAdapter(
      key: const ValueKey<String>('desktop-music-home-queue'),
      child: DesktopSection(
        title: l10n.desktopUpNext,
        actionLabel: l10n.desktopOpenQueue,
        onAction: onOpenQueue,
        child: _QueueRows(
          state: state,
          onPlayAt: onPlayQueueItem,
          onViewAlbum: onViewAlbum,
        ),
      ),
    ),
  ];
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

/// 首页“接下来播放”前五条队列行（统一磨砂容器承载 + 能力感知右键菜单，
/// 彻底禁止把在线队列曲目误送入本地 `_TrackRow` 触发在线匹配 400 错误）。
class _QueueRows extends ConsumerWidget {
  const _QueueRows({
    required this.state,
    required this.onPlayAt,
    required this.onViewAlbum,
  });

  final MusicCenterState? state;
  final ValueChanged<int> onPlayAt;
  final ValueChanged<MusicPlayableItem> onViewAlbum;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = state?.playbackItems.take(5).toList() ?? const [];
    final l10n = AppLocalizations.of(context);
    return DesktopDetailPanel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TrackHead(),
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
                    adjustedIndex >= oldIndex
                        ? adjustedIndex + 1
                        : adjustedIndex;
                ref
                    .read(musicCenterControllerProvider.notifier)
                    .reorderQueue(oldIndex, rawIndex);
              },
              itemBuilder: (context, i) {
                final entry = items[i];
                return ReorderableDelayedDragStartListener(
                  key: ValueKey<String>('home-queue-${entry.playableKey}-$i'),
                  index: i,
                  child: _DesktopMusicTrackRow(
                    index: i,
                    item: entry,
                    current:
                        entry.playableKey == state?.currentItem?.playableKey,
                    playing: state?.isPlaying ?? false,
                    onPlay: () => onPlayAt(i),
                    sourceBadge:
                        entry.isOnline
                            ? _musicPlatformBadgeLabel(
                              l10n,
                              entry.ref is OnlineMusicRef
                                  ? (entry.ref as OnlineMusicRef)
                                      .platform
                                      .apiValue
                                  : '',
                            )
                            : null,
                    onViewAlbum: onViewAlbum,
                    draggableToQueue: false,
                  ),
                );
              },
            ),
        ],
      ),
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
  ValueChanged<MusicPlayableItem>? onViewAlbum,
}) {
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final runtime = tracks.fold<int>(
    0,
    (total, track) => total + (track.durationSeconds ?? 0),
  );
  final albumCoverUrl = _resolveAlbumCoverUrl(album, tracks);
  final tint = desktopTrackHue(tracks.firstOrNull?.hue, skin.accent);
  final formats = tracks
      .map((track) => track.format.trim().toUpperCase())
      .where((format) => format.isNotEmpty)
      .toSet()
      .take(3)
      .toList(growable: false);
  final summaryRows = <(String, String)>[
    if (album.artistName.trim().isNotEmpty)
      (l10n.musicFieldArtist, album.artistName.trim()),
    (l10n.desktopMusicTracks, l10n.musicDeckTrackCount(tracks.length)),
    if (runtime > 0)
      (l10n.musicFieldDuration, formatDesktopClock(Duration(seconds: runtime))),
    if (formats.isNotEmpty) (l10n.musicFieldFormat, formats.join(' / ')),
  ];

  return <Widget>[
    SliverToBoxAdapter(
      child: Column(
        key: ValueKey<String>('desktop-music-album-detail-${album.id}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopDetailBackBar(label: l10n.musicNavAlbums, onBack: onBack),
          DesktopDetailHeroSurface(
            tintColor: tint,
            backdropCoverUrl: albumCoverUrl,
            backdropCacheKey: 'desktop-album-bg-${album.id}',
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 30),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 700;
                final showSummary = constraints.maxWidth >= 980;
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
                    if (showSummary) ...[
                      const SizedBox(width: 24),
                      _DetailHeroSummaryColumn(rows: summaryRows),
                    ],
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
        onViewAlbum: onViewAlbum,
        showSectionHeader: true,
      ),
  ];
}
