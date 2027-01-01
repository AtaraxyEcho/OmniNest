import 'dart:async';
import 'package:omninest/app/session/session_epoch.dart';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/errors/user_facing_error_locale.dart';
import 'package:omninest/core/network/capability_gate_interceptor.dart';
import 'package:omninest/features/music/application/music_local_preferences_controller.dart';
import 'package:omninest/features/music/application/music_paged_track_loader.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/application/music_playback_resolver.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/data/music_api.dart';
import 'package:omninest/features/music/data/music_playback_queue_store.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/domain/music_track_sorter.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';
import 'package:omninest/core/log/dev_log.dart';

part 'music_library_content_commands.dart';
part 'music_playback_queue_commands.dart';
part 'music_providers.dart';

class MusicCenterController extends AsyncNotifier<MusicCenterState> {
  int _playRequestGeneration = 0;
  int _refreshGeneration = 0;
  int _tracksSortGeneration = 0;
  int _detailSelectionGeneration = 0;

  /// 首帧之后待补齐的恢复队列来源，以及取消在途回填的代次。
  _QueueRebuildIntent? _pendingQueueRebuild;
  int _queueRebuildGeneration = 0;
  late _MusicQueuePersistenceCoordinator _queuePersistence;
  String? _queuePersistenceErrorMessage;
  bool _controllerDisposed = false;

  /// 洗牌随机源，测试可注入固定种子保证确定性。
  @visibleForTesting
  Random random = Random();

  /// 未播洗牌序（playableKey），洗牌开启时按轮次消费。
  final List<String> _shuffleUpcoming = <String>[];

  /// 已播历史栈，previousTrack 回退依据，超出上限丢弃栈底。
  final List<String> _playHistory = <String>[];

  /// 当前洗牌轮是否已耗尽；耗尽后仅 repeat=all 才重新生成。
  bool _shuffleRoundConsumed = false;

  /// 已播历史上限。
  static const int _playHistoryLimit = 200;

  /// library 纯本地来源队列的续页游标（下一页页码，null=未初始化）。
  int? _libraryNextPage;
  int _libraryFetchGeneration = 0;
  bool _libraryFetchingMore = false;

  /// 曲库曲目分页大小，初始加载与增量加载保持一致。
  static const int musicLibraryPageSize = 100;

  /// 按已加载数量向上取整到分页大小，保证刷新请求完整覆盖已加载页。
  static int _tracksPageSizeFor(int? loadedCount) {
    if (loadedCount == null || loadedCount <= musicLibraryPageSize) {
      return musicLibraryPageSize;
    }
    final pages = (loadedCount / musicLibraryPageSize).ceil();
    return pages * musicLibraryPageSize;
  }

  MusicApi get _api => ref.read(musicApiProvider);

  /// 平台歌单渐进播放使用的受保护依赖转接，避免扩展文件直接访问 [ref]。
  MusicPlatformLibraryController get _platformLibrary =>
      ref.read(musicPlatformLibraryProvider.notifier);

  MusicPlatformLibraryState? get _platformLibrarySnapshot =>
      ref.read(musicPlatformLibraryProvider).asData?.value;

  bool get _isControllerAlive => !_controllerDisposed && ref.mounted;

  MusicCenterState? get _currentState => state.asData?.value;

  /// 播放历史门控：`ref` 只能在类体内取用，播放流程扩展经此转接。
  bool get _canManageOwnActivity =>
      ref.read(userCapabilitiesProvider).canManageOwnActivity;

  /// 恢复曲内进度：`ref` 只能在类体内取用，队列命令扩展经此转接。
  Future<void> _primeResumePosition(String? playableKey) => ref
      .read(musicPlaybackSessionProvider.notifier)
      .primeResumePosition(playableKey);

  /// 补齐外部平台整个喜欢列表：队列重建经此转接，语义与歌单整队一致。
  Future<List<OnlineTrack>> _loadAllLikedTracks(String platform) async {
    final notifier = ref.read(musicPlatformLibraryProvider.notifier);
    final tracks = await notifier.loadAllLikedTracks(platform);
    if (_controllerDisposed) {
      return const <OnlineTrack>[];
    }
    return tracks;
  }

  void _replaceState(MusicCenterState value) {
    state = AsyncData(value);
  }

  void addWeekListeningSeconds(int seconds) {
    final current = _currentState;
    if (seconds <= 0 || current == null) {
      return;
    }
    _replaceState(
      current.copyWith(
        dashboard: current.dashboard.copyWith(
          weekListeningSeconds:
              current.dashboard.weekListeningSeconds + seconds,
        ),
      ),
    );
  }

  Future<void> attachListeningHistoryToPlaybackSession(
    String historyId,
    String playableKey,
  ) {
    return ref
        .read(musicPlaybackSessionProvider.notifier)
        .attachListeningHistory(historyId, playableKey);
  }

  /// 取数或远端动作完成后的回写基准。
  ///
  /// 完成回调不得把 `await` 之前抓的 `MusicCenterState` 快照整份发布：那段窗口里发生的
  /// 写入（播放队列、分页窗口、选中详情、加载标记）会被旧快照无声覆盖。发布基准取发布
  /// 时刻的实况，仅在实况尚未就绪（首帧取数、错误态）时退回快照。
  /// 调用方保留各自的快照判空提前返回，本助手不构造默认状态。
  MusicCenterState _liveOr(MusicCenterState captured) =>
      _currentState ?? captured;

  /// 平台登录/断开后的刷新：账号资料 + 曲库重新接入。
  ///
  /// 由 application 层持有完整流程，不随登录面板关闭而丢失——此前
  /// 面板在慢速资料回源期间被用户关闭，`mounted` 守卫会跳过曲库
  /// 失效，表现为"登录成功但首页/曲库/歌单/收藏全空"。
  ///
  /// [waitForConnectedProfile] 用于扫码确认路径。二维码确认时后端会先保存
  /// Cookie，再异步回源平台资料；若在 externalUserId 落地前就读取歌单，平台会
  /// 返回空列表，前端还会把这个空列表当作成功结果。确认路径因此先等待资料落地，
  /// 再触发一次完整曲库刷新，确保账号资料、歌单和喜欢列表属于同一轮接入。
  Future<void> refreshAfterPlatformChange({
    bool waitForConnectedProfile = false,
  }) async {
    if (waitForConnectedProfile) {
      final profile = await _waitForConnectedPlatformProfile();
      if (profile == null) {
        throw const AppException(
          code: AppErrorCodes.operationFailed,
          message: AppErrorCodes.operationFailed,
        );
      }
      await _refreshPlatformLibrary(forceRefresh: true);
      // 中心控制器可能仍在首帧 build；曲库刷新完成后再回写一次资料，
      // 避免首帧结束时把已确认账号落成空状态。
      await _loadPlatformInfo();
      return;
    }

    final platformInfo = loadPlatformInfo();
    final library = _refreshPlatformLibrary();
    try {
      await platformInfo;
    } on Object {
      // 账号资料刷新失败不阻塞曲库刷新。
    }
    try {
      await library;
    } on Object {
      // 曲库状态自身保留失败原因，面板关闭或重试时会再次回源。
    }
  }

  /// 等待登录确认后由后端异步补齐的平台账号资料。
  Future<PlatformUserInfo?> _waitForConnectedPlatformProfile() async {
    const retryDelays = <Duration>[
      Duration(milliseconds: 250),
      Duration(milliseconds: 500),
      Duration(milliseconds: 1000),
    ];
    for (var attempt = 0; attempt <= retryDelays.length; attempt++) {
      if (_controllerDisposed || !ref.mounted) {
        return null;
      }
      final profile = await _loadPlatformInfo();
      if (profile != null) {
        return profile;
      }
      if (attempt < retryDelays.length) {
        await Future<void>.delayed(retryDelays[attempt]);
      }
    }
    return null;
  }

  /// 重建平台曲库并等待 Provider 的新状态落地。
  Future<void> _refreshPlatformLibrary({bool forceRefresh = false}) async {
    if (_controllerDisposed || !ref.mounted) {
      return;
    }
    final library = await ref.refresh(musicPlatformLibraryProvider.future);
    if (!forceRefresh ||
        _controllerDisposed ||
        !ref.mounted ||
        library.connectedStatuses.isEmpty) {
      return;
    }
    // 登录确认后的第一次读取可能与后端预热并行，强刷再取一次完整喜欢列表，
    // 避免渐进首帧把空结果固定成账号刚接入时的最终状态。
    await ref.read(musicPlatformLibraryProvider.notifier).refresh();
  }

  /// 作废收藏列表：收藏分区读服务端完整列表，切换收藏后必须重取。
  ///
  /// 供同库扩展调用——扩展体内取受保护的 `ref` 会被分析器拒绝。
  void invalidateFavoriteTracks() {
    if (_controllerDisposed || !ref.mounted) {
      return;
    }
    ref.invalidate(musicFavoriteTracksProvider);
  }

  Future<void> _refreshTaskState() async {
    if (_controllerDisposed || !ref.mounted) {
      return;
    }
    ref.invalidate(activeTaskSummaryProvider);
    try {
      await ref.read(taskListProvider.notifier).load();
    } on Exception catch (error) {
      // 任务列表是辅助状态：删除等业务动作已经成功，列表刷新失败不应把动作判失败；
      // 列表自身保留上一次成功结果，下次刷新会自然重试。
      if (kDebugMode) {
        devLog('[MusicTask] 刷新任务列表失败: ${error.runtimeType}');
      }
    }
  }

  late final MusicPlaybackResolver _playbackResolver = MusicPlaybackResolver(
    _api,
    preferredOnlineQuality:
        () =>
            ref.read(musicLocalPreferencesControllerProvider).asData?.value ??
            'exhigh',
  );

  @override
  Future<MusicCenterState> build() async {
    // 换号时以依赖变化语义重建，避免渲染上一账号的旧值。
    ref.watch(sessionEpochProvider);
    _controllerDisposed = false;
    // 在首个 await 前注册销毁回调，避免首帧等待期间退出导致 dispose 漏执行。
    _MusicQueuePersistenceCoordinator? queuePersistence;
    ref.onDispose(() {
      _controllerDisposed = true;
      queuePersistence?.dispose();
    });
    final ownerId = await ref.read(musicPlaybackQueueOwnerIdProvider.future);
    if (_controllerDisposed || !ref.mounted) {
      return MusicCenterState(
        dashboard: MusicDashboard.empty(),
        tracks: const [],
        albums: const [],
        artists: const [],
        playlists: const [],
      );
    }
    final api = ref.read(musicApiProvider);
    final queueStore = ref.read(musicPlaybackQueueStoreProvider);
    _queuePersistence = _MusicQueuePersistenceCoordinator(
      api: api,
      store: queueStore,
      ownerId: ownerId,
      onRemoteFailure: _reportQueuePersistenceFailure,
      onRemoteSuccess: _clearQueuePersistenceError,
    );
    queuePersistence = _queuePersistence;
    final loaded = await _loadState(includeSecondary: false);
    if (_controllerDisposed || !ref.mounted) {
      return loaded;
    }
    if (loaded.playMode == MusicPlayMode.shuffle) {
      _startShuffleRound(loaded.playbackItems, loaded.currentItem?.playableKey);
    }
    if (_queuePersistence.restoreRequiresRemoteSync) {
      _queuePersistence.schedule(loaded, delay: Duration.zero);
    }
    // 恢复的会话不经过播放请求路径：列表投影与在线曲目恢复后歌词为空，
    // 此处补拉一次，与主动播放时的行为一致。
    final restoredItem = loaded.currentItem;
    if (restoredItem != null &&
        restoredItem.track.lyricsRaw?.isNotEmpty != true) {
      if (restoredItem.ref is OnlineMusicRef) {
        unawaited(_loadOnlineLyrics(restoredItem, _playRequestGeneration));
      } else if (restoredItem.ref is LocalMusicRef) {
        unawaited(_loadLocalLyrics(restoredItem, _playRequestGeneration));
      }
    }
    unawaited(_backfillSecondary());
    return loaded;
  }

  /// 首帧之后补齐次级数据：仪表盘点、专辑与歌手全量列表、各平台账号资料。
  ///
  /// 这些切片都不参与 Music 首页首帧，此前却与必需请求排在同一栅栏里，最慢的
  /// 第三方账号资料回源会把整页压在加载态——表现就是登录平台后与首次进入时的
  /// 明显卡顿。补齐结果只在没有新的刷新启动时发布，且必须等 `build()` 的返回值
  /// 落地后再写状态，否则会用尚无数据的快照覆盖首帧。
  Future<void> _backfillSecondary() async {
    final generation = _refreshGeneration;
    // 每轮次级回填使用独立的局部错误集合，避免与并发主刷新共享字段竞态。
    final backfillErrors = <String>[];
    var reportedErrorCount = 0;
    Future<bool> publish({
      MusicDashboard? dashboard,
      List<MusicAlbum>? albums,
      List<MusicArtist>? artists,
      Map<String, PlatformUserInfo?>? platformInfo,
    }) async {
      // 回填与 build 同时启动时，快速响应可能先于首帧状态落地；持续让出事件
      // 循环，直到首帧可合并，避免这类竞态把已经取到的专辑丢掉。
      while (true) {
        if (_controllerDisposed || !ref.mounted) {
          return false;
        }
        final pending = state;
        if (pending.asData?.value != null) {
          break;
        }
        if (pending.hasError) {
          return false;
        }
        await Future<void>.delayed(Duration.zero);
      }
      final current = state.asData?.value;
      if (current == null ||
          _controllerDisposed ||
          !ref.mounted ||
          generation != _refreshGeneration) {
        return false;
      }
      final freshErrors =
          reportedErrorCount < backfillErrors.length
              ? backfillErrors.sublist(reportedErrorCount)
              : const <String>[];
      final nextDashboard = dashboard;
      final nextAlbums = albums;
      final nextArtists = artists;
      final nextPlatformInfo = platformInfo;
      state = AsyncData(
        current.copyWith(
          // 次级请求失败时保留首帧小窗口，避免一次短暂 5xx 把首页专辑清空。
          dashboard:
              nextDashboard != null &&
                      (nextDashboard.trackCount > 0 ||
                          nextDashboard.albumCount > 0 ||
                          nextDashboard.recentTracks.isNotEmpty ||
                          nextDashboard.recentAlbums.isNotEmpty)
                  ? nextDashboard
                  : current.dashboard,
          albums:
              nextAlbums != null && nextAlbums.isNotEmpty
                  ? nextAlbums
                  : current.albums,
          artists:
              nextArtists != null && nextArtists.isNotEmpty
                  ? nextArtists
                  : current.artists,
          neteaseUserInfo: nextPlatformInfo?['netease'],
          // 无新错误时不传 errorMessage（copyWith 传 null 即保持原值）；
          // 有新错误时追加到尚未关闭的旧错误之后。
          errorMessage:
              freshErrors.isEmpty
                  ? null
                  : <String>[
                    if (current.errorMessage != null) current.errorMessage!,
                    ...freshErrors,
                  ].join('；'),
        ),
      );
      reportedErrorCount = backfillErrors.length;
      return true;
    }

    // 专辑是首页可见内容，先单独发布十张，避免被慢速账号资料或仪表盘请求
    // 阻塞；其余次级切片随后合并，仍然只取一次请求结果。
    final albumsFuture = _safe(
      () async => (await _api.albums(size: 10)).items,
      <MusicAlbum>[],
      errors: backfillErrors,
    );
    final dashboardFuture = _safe(
      _api.dashboard,
      MusicDashboard.empty(),
      errors: backfillErrors,
    );
    final artistsFuture = _safe(
      () async => (await _api.artists(size: 200)).items,
      <MusicArtist>[],
      errors: backfillErrors,
    );
    final platformInfoFuture = _safePlatformInfo(errors: backfillErrors);
    final albums = await albumsFuture;
    if (!await publish(albums: albums)) {
      return;
    }
    final results = await Future.wait<Object?>([
      dashboardFuture,
      artistsFuture,
      platformInfoFuture,
    ]);
    await publish(
      dashboard: results[0] as MusicDashboard,
      artists: results[1] as List<MusicArtist>,
      platformInfo: results[2] as Map<String, PlatformUserInfo?>,
    );
  }

  /// 在应用层拉齐在线歌单全部页并随机起播，避免页面先卸载导致 Widget 侧 ref.read 抛异常。
  Future<void> shuffleOnlinePlaylist(
    OnlinePlaylist playlist, {
    required List<MusicPlayableItem> fallbackItems,
    MusicQueueSource source = MusicQueueSource.transient,
  }) async {
    if (_controllerDisposed || !ref.mounted) return;
    final libraryNotifier = ref.read(musicPlatformLibraryProvider.notifier);
    final key = '${playlist.platform}:${playlist.playlistId}';
    while (ref.mounted &&
        (ref
                .read(musicPlatformLibraryProvider)
                .asData
                ?.value
                .playlistTracks[key]
                ?.hasMore ??
            false)) {
      final before =
          ref
              .read(musicPlatformLibraryProvider)
              .asData
              ?.value
              .playlistTracks[key]
              ?.items
              .length ??
          0;
      await libraryNotifier.loadMorePlaylistTracks(playlist);
      if (_controllerDisposed || !ref.mounted) return;
      final after =
          ref
              .read(musicPlatformLibraryProvider)
              .asData
              ?.value
              .playlistTracks[key]
              ?.items
              .length ??
          0;
      if (after <= before) {
        break;
      }
    }
    if (_controllerDisposed || !ref.mounted) return;
    final loaded =
        ref
            .read(musicPlatformLibraryProvider)
            .asData
            ?.value
            .playlistTracks[key]
            ?.items;
    final fullItems =
        loaded != null && loaded.isNotEmpty
            ? loaded.map<MusicPlayableItem>(MusicPlayableItem.online).toList()
            : List<MusicPlayableItem>.of(fallbackItems);
    fullItems.shuffle();
    await playItems(fullItems, startIndex: 0, source: source);
  }

  Future<void> refresh() async {
    await _refreshState(strict: false);
  }

  /// 严格刷新实时事件涉及的音乐数据并保留播放器与当前队列。
  Future<void> refreshForRealtime() async {
    await _refreshState(strict: true);
  }

  Future<void> _refreshState({required bool strict}) async {
    final generation = ++_refreshGeneration;
    final current = state.asData?.value;
    var next = await _loadState(
      section: current?.section ?? MusicSection.songs,
      playback: current?.playbackView,
      lastScanJob: current?.lastScanJob,
      restorePlaybackQueue: false,
      selectedPlaylist: current?.selectedPlaylist,
      selectedPlaylistTracks: current?.selectedPlaylistTracks,
      selectedAlbum: current?.selectedAlbum,
      selectedAlbumTracks: current?.selectedAlbumTracks,
      selectedArtist: current?.selectedArtist,
      selectedArtistTracks: current?.selectedArtistTracks,
      // 刷新时对齐已加载页数，避免增量加载过的曲目列表被重置回首页。
      tracksPageSize: _tracksPageSizeFor(current?.tracks.length),
      tracksSort: current?.tracksSort ?? const MusicTrackSortSpec(),
    );
    if (_controllerDisposed ||
        !ref.mounted ||
        generation != _refreshGeneration) {
      return;
    }
    if (strict && next.errorMessage != null) {
      throw StateError(next.errorMessage!);
    }
    // 打开中的详情以服务端曲目为准，覆盖跨端增删与分页限制。
    final openPlaylistId =
        current?.section == MusicSection.playlistDetail
            ? current?.selectedPlaylist?.id
            : null;
    if (openPlaylistId != null) {
      try {
        final remoteTracks = await fetchAllPlaylistTracks(_api, openPlaylistId);
        if (_controllerDisposed ||
            !ref.mounted ||
            generation != _refreshGeneration) {
          return;
        }
        next = next.copyWith(selectedPlaylistTracks: remoteTracks);
      } on Exception {
        // 详情重拉失败时保留已缓存曲目，不打断中心刷新。
      }
    }
    final openAlbumId =
        current?.section == MusicSection.albumDetail
            ? current?.selectedAlbum?.id
            : null;
    if (openAlbumId != null) {
      try {
        final remoteTracks = await fetchAllAlbumTracks(_api, openAlbumId);
        if (_controllerDisposed ||
            !ref.mounted ||
            generation != _refreshGeneration) {
          return;
        }
        next = next.copyWith(selectedAlbumTracks: remoteTracks);
      } on Exception {
        // 详情重拉失败时保留已缓存曲目，不打断中心刷新。
      }
    }
    final openArtistId =
        current?.section == MusicSection.artistDetail
            ? current?.selectedArtist?.id
            : null;
    if (openArtistId != null) {
      try {
        final remoteTracks = await fetchAllArtistTracks(_api, openArtistId);
        if (_controllerDisposed ||
            !ref.mounted ||
            generation != _refreshGeneration) {
          return;
        }
        next = next.copyWith(selectedArtistTracks: remoteTracks);
      } on Exception {
        // 详情重拉失败时保留已缓存曲目，不打断中心刷新。
      }
    }
    // 刷新期间播放器仍在写入进度、缓冲与自动切歌；用最新状态覆盖回写，
    // 否则会把几百毫秒前的 playbackView 快照重新盖回去。
    final latest = state.asData?.value;
    if (latest != null) {
      next = next.copyWith(
        currentItem: latest.currentItem,
        playbackPlan: latest.playbackPlan,
        isPlaying: latest.isPlaying,
        playbackItems: latest.playbackItems,
        playbackIndex: latest.playbackIndex,
        playMode: latest.playMode,
        queueSource: latest.queueSource,
        clearCurrentTrack: latest.currentItem == null,
        clearPlaybackPlan: latest.playbackPlan == null,
      );
    }
    state = AsyncData(next);
  }

  Future<T> _safe<T>(
    Future<T> Function() call,
    T fallback, {
    List<String>? errors,
  }) async {
    try {
      return await call();
    } on Exception catch (e) {
      errors?.add(userFacingErrorText(e));
      return fallback;
    }
  }

  void _setError(String message) {
    if (_controllerDisposed || !ref.mounted) return;
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData(current.copyWith(errorMessage: message));
    }
  }

  void clearError() {
    if (_controllerDisposed || !ref.mounted) return;
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData(current.copyWith(clearError: true));
    }
  }

  void selectSection(MusicSection section) {
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        section: section,
        clearSelectedPlaylist: section != MusicSection.playlistDetail,
        clearSelectedAlbum: section != MusicSection.albumDetail,
        clearSelectedArtist: section != MusicSection.artistDetail,
      ),
    );
  }

  void _reportQueuePersistenceFailure(Object error) {
    if (kDebugMode) {
      devLog('[MusicQueue] 同步远端播放队列失败: $error');
    }
    if (_controllerDisposed) {
      return;
    }
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final message = userFacingErrorText(error);
    _queuePersistenceErrorMessage = message;
    state = AsyncData(current.copyWith(errorMessage: message));
  }

  void _clearQueuePersistenceError() {
    if (_controllerDisposed) {
      return;
    }
    final message = _queuePersistenceErrorMessage;
    final current = state.asData?.value;
    if (message != null && current?.errorMessage == message) {
      state = AsyncData(current!.copyWith(clearError: true));
    }
    _queuePersistenceErrorMessage = null;
  }

  /// 从当前歌单移除曲目。
  Future<void> removeTrackFromSelectedPlaylist(MusicTrack track) async {
    final current = _currentState;
    final playlist = current?.selectedPlaylist;
    if (current == null || playlist == null) {
      return;
    }
    try {
      final updatedPlaylist = await _api.removePlaylistItems(playlist.id, [
        track.id,
      ]);
      final live = _liveOr(current);
      final nextTracks =
          live.selectedPlaylistTracks
              .where((item) => item.id != track.id)
              .toList();
      _replaceState(
        live.copyWith(
          selectedPlaylist: updatedPlaylist,
          selectedPlaylistTracks: nextTracks,
          playlists:
              live.playlists
                  .map(
                    (item) =>
                        item.id == updatedPlaylist.id ? updatedPlaylist : item,
                  )
                  .toList(),
        ),
      );
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 拖拽调整当前自建歌单内曲目的展示与播放顺序（`newIndex` 为移出元素后的目标下标，匹配 `onReorderItem`）。
  Future<void> reorderSelectedPlaylistTracks(int oldIndex, int newIndex) async {
    final current = _currentState;
    final playlist = current?.selectedPlaylist;
    if (current == null || playlist == null) {
      return;
    }
    final previousTracks = current.selectedPlaylistTracks;
    if (oldIndex < 0 ||
        oldIndex >= previousTracks.length ||
        newIndex < 0 ||
        newIndex >= previousTracks.length ||
        oldIndex == newIndex) {
      return;
    }
    final reordered = List<MusicTrack>.of(previousTracks);
    final moved = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, moved);
    _replaceState(current.copyWith(selectedPlaylistTracks: reordered));
    try {
      final updatedPlaylist = await _api.reorderPlaylistItems(
        playlist.id,
        reordered.map((track) => track.id).toList(growable: false),
      );
      final live = _liveOr(current);
      if (live.selectedPlaylist?.id != playlist.id) {
        return;
      }
      _replaceState(
        live.copyWith(
          selectedPlaylist: updatedPlaylist,
          playlists:
              live.playlists
                  .map(
                    (item) =>
                        item.id == updatedPlaylist.id ? updatedPlaylist : item,
                  )
                  .toList(),
        ),
      );
    } on Exception catch (error) {
      final live = _liveOr(current);
      if (live.selectedPlaylist?.id == playlist.id) {
        _replaceState(live.copyWith(selectedPlaylistTracks: previousTracks));
      }
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }
}

enum MusicSection {
  songs,
  albums,
  artists,
  customPlaylists,
  playlistDetail,
  albumDetail,
  artistDetail,
}

/// 播放模式：四态互斥，单按钮按 [values] 顺序轮换（对齐原型
/// `App.tsx:270` 的 `order → loop → shuffle → one`）。
///
/// [sequential] 是默认档：按队列顺序播到队尾即停（原型的 `order`）；
/// [repeatAll] 是列表循环（原型的 `loop`）；[repeatOne] 只重复当前曲目。
///
/// 与后端快照的映射见 `music_center_mapping.dart`：`sequential → off`、
/// `repeatAll → all`、`repeatOne → one`，随机由 `shuffleEnabled` 位表达。
enum MusicPlayMode { sequential, repeatAll, shuffle, repeatOne }

/// 播放域视图：刷新链路整体携带播放状态，避免逐字段穿参遗漏导致队列被静默重置。
class MusicPlaybackView {
  const MusicPlaybackView({
    this.currentItem,
    this.playbackPlan,
    this.isPlaying = false,
    this.playbackItems = const [],
    this.playbackIndex = -1,
    this.playMode = MusicPlayMode.sequential,
    this.queueSource = MusicQueueSource.transient,
  });

  final MusicPlayableItem? currentItem;
  final MusicPlaybackPlan? playbackPlan;
  final bool isPlaying;
  final List<MusicPlayableItem> playbackItems;
  final int playbackIndex;
  final MusicPlayMode playMode;
  final MusicQueueSource queueSource;
}

/// 汇总音乐曲库、播放队列和外部平台账号状态。
class MusicCenterState {
  const MusicCenterState({
    required this.dashboard,
    required this.tracks,
    required this.albums,
    required this.artists,
    required this.playlists,
    this.recentItems = const [],
    this.section = MusicSection.songs,
    this.currentItem,
    this.playbackPlan,
    this.isPlaying = false,
    this.playbackItems = const [],
    this.playbackIndex = -1,
    this.playMode = MusicPlayMode.sequential,
    this.queueSource = MusicQueueSource.transient,
    this.selectedPlaylist,
    this.selectedPlaylistTracks = const [],
    this.selectedAlbum,
    this.selectedAlbumTracks = const [],
    this.selectedArtist,
    this.selectedArtistTracks = const [],
    this.hasMoreTracks = false,
    this.tracksLoadingMore = false,
    this.tracksSort = const MusicTrackSortSpec(),
    this.detailPaging = const MusicDetailPaging(),
    this.lastScanJob,
    this.errorMessage,
    this.neteaseUserInfo,
  });

  final MusicDashboard dashboard;
  final List<MusicTrack> tracks;
  final List<MusicAlbum> albums;
  final List<MusicArtist> artists;
  final List<MusicPlaylist> playlists;
  final List<MusicPlayableItem> recentItems;
  final MusicSection section;
  final MusicPlayableItem? currentItem;
  final MusicPlaybackPlan? playbackPlan;
  final bool isPlaying;
  final List<MusicPlayableItem> playbackItems;
  final int playbackIndex;
  final MusicPlayMode playMode;
  final MusicQueueSource queueSource;
  final MusicPlaylist? selectedPlaylist;
  final List<MusicTrack> selectedPlaylistTracks;
  final MusicAlbum? selectedAlbum;
  final List<MusicTrack> selectedAlbumTracks;
  final MusicArtist? selectedArtist;
  final List<MusicTrack> selectedArtistTracks;
  final bool hasMoreTracks;
  final bool tracksLoadingMore;
  final MusicTrackSortSpec tracksSort;

  /// 详情曲目的滚动加载分页（歌单/专辑/歌手共用一形态）。
  final MusicDetailPaging detailPaging;
  final MusicScanJob? lastScanJob;
  final String? errorMessage;
  final PlatformUserInfo? neteaseUserInfo;

  bool get hasPlatformLoggedIn => neteaseUserInfo != null;

  /// 播放域视图，供刷新链路整体携带播放状态。
  MusicPlaybackView get playbackView => MusicPlaybackView(
    currentItem: currentItem,
    playbackPlan: playbackPlan,
    isPlaying: isPlaying,
    playbackItems: playbackItems,
    playbackIndex: playbackIndex,
    playMode: playMode,
    queueSource: queueSource,
  );

  MusicTrack? get currentTrack => currentItem?.track;

  List<MusicTrack> get playbackQueue =>
      playbackItems.map((item) => item.track).toList(growable: false);

  MusicTrack? get activeTrack => currentTrack;

  MusicPlayableItem? get activeItem => currentItem;

  MusicCenterState copyWith({
    MusicDashboard? dashboard,
    List<MusicTrack>? tracks,
    List<MusicAlbum>? albums,
    List<MusicArtist>? artists,
    List<MusicPlaylist>? playlists,
    List<MusicPlayableItem>? recentItems,
    MusicSection? section,
    MusicPlayableItem? currentItem,
    MusicPlaybackPlan? playbackPlan,
    bool? isPlaying,
    List<MusicPlayableItem>? playbackItems,
    int? playbackIndex,
    MusicPlayMode? playMode,
    MusicQueueSource? queueSource,
    MusicPlaylist? selectedPlaylist,
    List<MusicTrack>? selectedPlaylistTracks,
    MusicAlbum? selectedAlbum,
    List<MusicTrack>? selectedAlbumTracks,
    MusicArtist? selectedArtist,
    List<MusicTrack>? selectedArtistTracks,
    bool? hasMoreTracks,
    bool? tracksLoadingMore,
    MusicTrackSortSpec? tracksSort,
    MusicDetailPaging? detailPaging,
    bool clearCurrentTrack = false,
    bool clearPlaybackPlan = false,
    bool clearSelectedPlaylist = false,
    bool clearSelectedAlbum = false,
    bool clearSelectedArtist = false,
    MusicScanJob? lastScanJob,
    String? errorMessage,
    bool clearError = false,
    PlatformUserInfo? neteaseUserInfo,
    bool clearNeteaseUserInfo = false,
  }) {
    return MusicCenterState(
      dashboard: dashboard ?? this.dashboard,
      tracks: tracks ?? this.tracks,
      albums: albums ?? this.albums,
      artists: artists ?? this.artists,
      playlists: playlists ?? this.playlists,
      recentItems: recentItems ?? this.recentItems,
      section: section ?? this.section,
      currentItem: clearCurrentTrack ? null : currentItem ?? this.currentItem,
      playbackPlan:
          clearCurrentTrack || clearPlaybackPlan
              ? null
              : playbackPlan ?? this.playbackPlan,
      isPlaying: isPlaying ?? this.isPlaying,
      playbackItems: playbackItems ?? this.playbackItems,
      playbackIndex: playbackIndex ?? this.playbackIndex,
      playMode: playMode ?? this.playMode,
      queueSource: queueSource ?? this.queueSource,
      selectedPlaylist:
          clearSelectedPlaylist
              ? null
              : selectedPlaylist ?? this.selectedPlaylist,
      selectedPlaylistTracks:
          clearSelectedPlaylist
              ? const []
              : selectedPlaylistTracks ?? this.selectedPlaylistTracks,
      selectedAlbum:
          clearSelectedAlbum ? null : selectedAlbum ?? this.selectedAlbum,
      selectedAlbumTracks:
          clearSelectedAlbum
              ? const []
              : selectedAlbumTracks ?? this.selectedAlbumTracks,
      selectedArtist:
          clearSelectedArtist ? null : selectedArtist ?? this.selectedArtist,
      selectedArtistTracks:
          clearSelectedArtist
              ? const []
              : selectedArtistTracks ?? this.selectedArtistTracks,
      hasMoreTracks: hasMoreTracks ?? this.hasMoreTracks,
      tracksLoadingMore: tracksLoadingMore ?? this.tracksLoadingMore,
      tracksSort: tracksSort ?? this.tracksSort,
      detailPaging: detailPaging ?? this.detailPaging,
      lastScanJob: lastScanJob ?? this.lastScanJob,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      neteaseUserInfo:
          clearNeteaseUserInfo ? null : neteaseUserInfo ?? this.neteaseUserInfo,
    );
  }
}

/// 详情曲目/封面网格滚动加载分页状态（公开：进入公共状态类字段）。
class MusicDetailPaging {
  const MusicDetailPaging({
    this.page = -1,
    this.hasMore = false,
    this.loadingMore = false,
  });

  final int page;
  final bool hasMore;
  final bool loadingMore;

  MusicDetailPaging copyWith({int? page, bool? hasMore, bool? loadingMore}) {
    return MusicDetailPaging(
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }
}

extension _MusicCenterMapping on MusicCenterController {
  List<MusicPlayableItem> _toRecentItems(List<MusicRecentEntry> entries) {
    final items = <MusicPlayableItem>[];
    for (final entry in entries) {
      final localTrack = entry.localTrack;
      final onlineTrack = entry.onlineTrack;
      if (localTrack != null) {
        items.add(MusicPlayableItem.local(localTrack));
      } else if (onlineTrack != null) {
        items.add(MusicPlayableItem.online(onlineTrack));
      }
    }
    return List<MusicPlayableItem>.unmodifiable(items);
  }
}

/// 播放模式与持久化快照字段的解码：后端契约仍是 `repeatMode`（off/all/one）
/// 加 `shuffleEnabled` 两个字段，四态互斥只在应用层收敛。
///
/// 随机优先于循环位；`off` 是"顺序播完即停"，`all` 是列表循环 —— 两者
/// 不再是同一档（原型 `order` 与 `loop` 是两个独立状态）。
MusicPlayMode _playModeFromSnapshotFields({
  required String repeatMode,
  required bool shuffleEnabled,
}) {
  if (shuffleEnabled) {
    return MusicPlayMode.shuffle;
  }
  return switch (repeatMode) {
    'one' => MusicPlayMode.repeatOne,
    'all' => MusicPlayMode.repeatAll,
    _ => MusicPlayMode.sequential,
  };
}

/// 播放模式到持久化快照字段的编码：与 [_playModeFromSnapshotFields] 互逆。
(String repeatMode, bool shuffleEnabled) _playModeToSnapshotFields(
  MusicPlayMode playMode,
) {
  return switch (playMode) {
    MusicPlayMode.sequential => ('off', false),
    MusicPlayMode.repeatAll => ('all', false),
    MusicPlayMode.shuffle => ('all', true),
    MusicPlayMode.repeatOne => ('one', false),
  };
}

/// 管理本地音乐曲库扫描和元数据刮削命令。
extension MusicLibraryMaintenanceCommands on MusicCenterController {
  /// 创建曲库扫描任务并刷新任务状态。
  Future<void> createScanJob() async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      final job = await _api.createScanJob();
      final latest = await _api.scanJobStatus(job.id);
      final refreshed = await _loadState(
        section: current.section,
        playback: current.playbackView,
        lastScanJob: latest,
      );
      _replaceState(refreshed);
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 查询指定曲目的元数据刮削候选项（支持自定义搜索词、艺人过滤与源切换）。
  Future<List<MusicScrapeCandidate>> scrapeCandidates(
    MusicTrack track, {
    String? query,
    String? artist,
    String? provider,
  }) {
    return _api.scrapeCandidates(
      track.id,
      query: query,
      artist: artist,
      provider: provider,
    );
  }

  /// 经服务端安全代理拉取刮削候选封面预览字节。
  Future<Uint8List?> fetchScrapeCoverPreview(String url) {
    return _api.fetchScrapeCoverPreview(url);
  }

  /// 应用元数据刮削候选项（支持字段级 Diff 与 LRCLIB 同步歌词）并刷新曲库。
  Future<MusicTrack?> applyScrapeCandidate(
    MusicTrack track,
    MusicScrapeCandidate candidate, {
    Set<String>? fields,
    String? lyricsRaw,
  }) async {
    final current = _currentState;
    if (current == null) {
      return null;
    }
    try {
      final updated = await _api.applyScrapeCandidate(
        track.id,
        candidate,
        fields: fields,
        lyricsRaw: lyricsRaw,
      );
      final live = _liveOr(current);
      final nextTracks =
          live.tracks
              .map((item) => item.id == updated.id ? updated : item)
              .toList();
      final nextCurrentItem =
          live.currentItem?.track.id == updated.id
              ? live.currentItem!.copyWith(track: updated)
              : live.currentItem;
      _replaceState(
        live.copyWith(tracks: nextTracks, currentItem: nextCurrentItem),
      );
      await refresh();
      return updated;
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 搜索指定曲目或候选版本的在线歌词（LRCLIB）。
  Future<MusicLyricsResult?> searchLyrics(
    MusicTrack track, {
    String? title,
    String? artist,
    String? album,
    int? durationSeconds,
  }) {
    return _api.searchLyrics(
      track.id,
      title: title,
      artist: artist,
      album: album,
      durationSeconds: durationSeconds,
    );
  }

  /// 应用在线歌词并刷新曲目元数据。
  Future<MusicTrack> applyLyrics(
    MusicTrack track,
    String lyrics, {
    String? lyricsTranslation,
  }) async {
    final current = _currentState;
    if (current == null) {
      return track;
    }
    try {
      final updated = await _api.applyLyrics(
        track.id,
        lyrics,
        lyricsTranslation: lyricsTranslation,
      );
      final live = _liveOr(current);
      final nextTracks =
          live.tracks
              .map((item) => item.id == updated.id ? updated : item)
              .toList();
      _replaceState(live.copyWith(tracks: nextTracks));
      return updated;
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 创建全曲库元数据刮削任务并刷新任务状态。
  Future<void> scrapeLibrary({bool force = false}) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      final job = await _api.scrapeLibrary(force: force);
      final refreshed = await _loadState(
        section: current.section,
        playback: current.playbackView,
        lastScanJob: job,
      );
      _replaceState(refreshed);
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }
}

/// 管理外部音乐平台账号状态和登录命令。
extension MusicPlatformAccountCommands on MusicCenterController {
  Future<Map<String, PlatformUserInfo?>> _safePlatformInfo({
    List<String>? errors,
  }) async {
    final neteaseInfo = await _safe(
      () => _api.platformInfo('netease'),
      null,
      errors: errors,
    );
    return {'netease': neteaseInfo};
  }

  /// 加载网易云的登录状态。
  Future<void> loadPlatformInfo() async {
    await _loadPlatformInfo();
  }

  /// 读取并回写平台资料，同时把结果返回给登录确认流程判定是否已落地。
  Future<PlatformUserInfo?> _loadPlatformInfo() async {
    final platformInfo = await _safePlatformInfo();
    final latest = _currentState;
    if (latest == null) {
      return platformInfo['netease'];
    }
    final info = platformInfo['netease'];
    _replaceState(latest.copyWith(neteaseUserInfo: info));
    return info;
  }

  /// 创建网易云 QR 登录会话。
  Future<QrLoginSession> neteaseQrLogin() => _api.createNeteaseQrLogin();

  /// 轮询网易云 QR 登录状态。
  Future<QrLoginStatus> checkNeteaseQrLogin(String key) =>
      _api.checkNeteaseQrLogin(key);

  /// 断开指定外部平台账号，并清理该平台派生的本地状态。
  ///
  /// 清理是"确定断开"语义，因此曲库与每日推荐走 `invalidate`（允许回落空态），
  /// 而不是 `refresh()`——后者失败时会保留上一次成功数据，退出后仍显示旧歌单。
  /// 队列侧剔除该平台在线曲目并回写，保证重启后不与远端旧队列合并复活。
  ///
  /// 失败时向上抛出，由调用方呈现错误：此前该流程的 Future 无接收方，
  /// 服务端异常会让方法在 `await` 处中断，界面既不清理也不提示。
  ///
  /// @return 从播放队列中剔除的该平台曲目数。
  Future<int> platformLogout(String platform) async {
    await _api.platformLogout(platform);
    if (platform == 'netease') {
      final current = _currentState;
      if (current != null) {
        _replaceState(current.copyWith(clearNeteaseUserInfo: true));
      }
    }
    final removedItems = purgePlatformQueueItems(platform);
    await refreshAfterPlatformChange();
    return removedItems;
  }
}

/// 曲库状态装配：首帧/刷新路径的并行加载、队列水合与本地兜底解析。
extension MusicCenterStateLoad on MusicCenterController {
  Future<MusicCenterState> _loadState({
    MusicSection section = MusicSection.songs,
    MusicPlaybackView? playback,
    MusicScanJob? lastScanJob,
    bool restorePlaybackQueue = true,
    MusicPlaylist? selectedPlaylist,
    List<MusicTrack>? selectedPlaylistTracks,
    MusicAlbum? selectedAlbum,
    List<MusicTrack>? selectedAlbumTracks,
    MusicArtist? selectedArtist,
    List<MusicTrack>? selectedArtistTracks,
    int tracksPageSize = MusicCenterController.musicLibraryPageSize,
    MusicTrackSortSpec tracksSort = const MusicTrackSortSpec(),
    bool includeSecondary = true,
  }) async {
    final currentItem = playback?.currentItem;
    final playbackPlan = playback?.playbackPlan;
    final isPlaying = playback?.isPlaying ?? false;
    final playbackItems =
        playback?.playbackItems ?? const <MusicPlayableItem>[];
    final playbackIndex = playback?.playbackIndex ?? -1;
    final playMode = playback?.playMode ?? MusicPlayMode.sequential;
    final partialErrors = <String>[];
    // 首帧只等本分区必需的请求：曲库首页、歌单、最近播放与恢复队列快照。
    // 仪表盘点、专辑/歌手全量列表与平台账号资料不参与首页渲染，
    // 交给 `_backfillSecondary` 在首帧之后补齐（`includeSecondary` 为 true 时
    // 仍按一次栅栏取齐，供手动刷新与实时事件刷新使用）。首页专辑由
    // `_backfillSecondary` 负责按小窗口发布，不把慢请求重新放回首帧栅栏。
    Future<Object?> deferred(Object? value) => Future<Object?>.value(value);
    final results = await Future.wait(<Future<Object?>>[
      includeSecondary
          ? _safe(_api.dashboard, MusicDashboard.empty(), errors: partialErrors)
          : deferred(MusicDashboard.empty()),
      includeSecondary
          ? _safe(
            () async => (await _api.albums(size: 200)).items,
            <MusicAlbum>[],
            errors: partialErrors,
          )
          : deferred(const <MusicAlbum>[]),
      includeSecondary
          ? _safe(
            () async => (await _api.artists(size: 200)).items,
            <MusicArtist>[],
            errors: partialErrors,
          )
          : deferred(const <MusicArtist>[]),
      _safe(
        () async {
          final page = await _api.tracks(
            size: tracksPageSize,
            sort: tracksSort.apiSortParam,
          );
          return _LibraryTracksPage(
            items: page.items,
            totalElements: page.totalElements,
            page: page.page,
            size: page.size,
          );
        },
        _LibraryTracksPage.empty(),
        errors: partialErrors,
      ),
      _safe(_api.playlists, <MusicPlaylist>[], errors: partialErrors),
      _safe(_api.recentItems, <MusicRecentEntry>[], errors: partialErrors),
      _safe(_api.lastPlayed, null, errors: partialErrors),
      _queuePersistence.load(),
      includeSecondary
          ? _safePlatformInfo(errors: partialErrors)
          : deferred(const <String, PlatformUserInfo?>{}),
    ]);
    final dashboard = results[0] as MusicDashboard;
    final albums = results[1] as List<MusicAlbum>;
    final artists = results[2] as List<MusicArtist>;
    final tracksPage = results[3] as _LibraryTracksPage;
    var tracks = tracksPage.items;
    var hasMoreTracks = tracksPage.hasMore;
    final playlists = results[4] as List<MusicPlaylist>;
    final recentEntries = results[5] as List<MusicRecentEntry>;
    final lastPlayed = results[6] as MusicTrack?;
    final queueSnapshot = results[7] as MusicPlaybackQueueSnapshot;
    final platformInfo = results[8] as Map<String, PlatformUserInfo?>;
    final recentItems = _toRecentItems(recentEntries);
    var resolvedQueue = List<MusicPlayableItem>.of(playbackItems);
    var resolvedQueueIndex = playbackIndex;
    var resolvedPlayMode = playMode;
    var resolvedQueueSource =
        playback?.queueSource ?? MusicQueueSource.transient;
    if (restorePlaybackQueue && resolvedQueue.isEmpty) {
      resolvedQueue = _restorePlaybackQueue(
        queueSnapshot,
        tracks,
        libraryLoadedCompletely: !hasMoreTracks,
      );
      final restoredKey = queueSnapshot.currentItem?.playableKey;
      resolvedQueueIndex = resolvedQueue.indexWhere(
        (item) => item.playableKey == restoredKey,
      );
      if (resolvedQueueIndex < 0 && resolvedQueue.isNotEmpty) {
        resolvedQueueIndex = 0;
      }
      resolvedPlayMode = _playModeFromSnapshotFields(
        repeatMode: queueSnapshot.repeatMode,
        shuffleEnabled: queueSnapshot.shuffleEnabled,
      );
      // 来源重建最多要串行取 20 页曲库，压在首帧里会让整个模块停在加载态；
      // 首帧先用窗口快照可用，回填在帧后完成（_completePendingQueueRebuild）。
      // 来源不可重建时才降级为 transient。
      final rebuildIntent =
          queueSnapshot.source.rebuildable && restoredKey != null
              ? _QueueRebuildIntent(
                source: queueSnapshot.source,
                currentKey: restoredKey,
              )
              : null;
      _pendingQueueRebuild = rebuildIntent;
      resolvedQueueSource = rebuildIntent?.source ?? MusicQueueSource.transient;
    }
    final restoredCurrentItem =
        currentItem ??
        (resolvedQueueIndex >= 0 && resolvedQueueIndex < resolvedQueue.length
            ? resolvedQueue[resolvedQueueIndex]
            : null);
    var selectedItem = _refreshPlayableItem(
      restoredCurrentItem,
      recentItems: recentItems,
      lastPlayed: lastPlayed,
      tracks: tracks,
    );
    MusicPlaybackPlan? resolvedPlan = playbackPlan;
    if (resolvedPlan != null &&
        resolvedPlan.expiresAt != null &&
        DateTime.now().isAfter(resolvedPlan.expiresAt!)) {
      // 过期播放计划不保留，避免 UI 走"重新解析"自触发循环。
      resolvedPlan = null;
    }
    if (resolvedPlan == null && selectedItem != null) {
      try {
        resolvedPlan = await _playbackResolver.resolve(selectedItem);
      } on Object catch (error) {
        final unavailable = _isUnavailableResource(error);
        if (unavailable) {
          final failedKey = selectedItem.playableKey;
          resolvedQueue.removeWhere((item) => item.playableKey == failedKey);
          final fallback = _resolveLocalFallback(
            recentItems: recentItems,
            lastPlayed: lastPlayed,
            tracks: tracks,
            excludedKeys: {failedKey},
          );
          if (fallback != null) {
            selectedItem = fallback;
            resolvedQueueIndex = resolvedQueue.indexWhere(
              (item) => item.playableKey == fallback.playableKey,
            );
            if (resolvedQueueIndex < 0) {
              resolvedQueue.insert(0, fallback);
              resolvedQueueIndex = 0;
            }
            try {
              resolvedPlan = await _playbackResolver.resolve(fallback);
            } on Object catch (fallbackError) {
              partialErrors.add(userFacingErrorText(fallbackError));
            }
          } else {
            partialErrors.add(userFacingErrorText(error));
          }
        } else {
          partialErrors.add(userFacingErrorText(error));
        }
      }
    }
    final resolvedPlaylist =
        selectedPlaylist == null
            ? null
            : playlists
                    .where((item) => item.id == selectedPlaylist.id)
                    .firstOrNull ??
                selectedPlaylist;
    final resolvedAlbum =
        selectedAlbum == null
            ? null
            : albums.where((item) => item.id == selectedAlbum.id).firstOrNull ??
                selectedAlbum;
    final resolvedArtist =
        selectedArtist == null
            ? null
            : artists
                    .where((item) => item.id == selectedArtist.id)
                    .firstOrNull ??
                selectedArtist;
    final trackById = <String, MusicTrack>{
      for (final track in tracks) track.id: track,
    };
    // 恢复分支的队列项来自窗口快照，这里统一按曲库投影补齐；当前曲可能落在已加载
    // 页之外（此时 selectedItem 已由 lastPlayed 等来源水合），要回写到队列位上，
    // 否则切到下一首再切回来又退回缺歌词的快照项。重建分支返回的是不可变列表，
    // 后续按失败剔除还需要可写，因此这里一律以可写副本承载。
    resolvedQueue = List<MusicPlayableItem>.of(
      _hydrateQueueFromLibrary(resolvedQueue, trackById),
    );
    final selectedKey = selectedItem?.playableKey;
    if (selectedItem != null && selectedKey != null) {
      final selectedIndex = resolvedQueue.indexWhere(
        (item) => item.playableKey == selectedKey,
      );
      if (selectedIndex >= 0) {
        resolvedQueue[selectedIndex] = selectedItem;
      }
    }
    // 保留打开中的歌单曲目，同步收藏状态并剔除已删除曲目。
    final resolvedPlaylistTracks =
        selectedPlaylistTracks == null
            ? const <MusicTrack>[]
            : [
              for (final track in selectedPlaylistTracks)
                if (trackById.containsKey(track.id)) trackById[track.id]!,
            ];
    // 详情曲目：优先沿用已拉取的全量列表（覆盖收藏态、剔除已删曲），
    // 未携带时回退客户端对已加载页的标题过滤（离线/旧路径）。
    final resolvedAlbumTracks = _resolveDetailTracks(
      selectedAlbumTracks,
      tracks,
      resolvedAlbum == null
          ? null
          : (track) => track.albumTitle == resolvedAlbum.title,
    );
    final resolvedArtistTracks = _resolveDetailTracks(
      selectedArtistTracks,
      tracks,
      resolvedArtist == null
          ? null
          : (track) => track.artistName == resolvedArtist.name,
    );
    if (_pendingQueueRebuild != null) {
      // 让首帧先落地，再在帧后补齐来源队列。
      unawaited(
        Future<void>.delayed(Duration.zero, _completePendingQueueRebuild),
      );
    }
    return MusicCenterState(
      dashboard: dashboard,
      tracks: tracks,
      albums: albums,
      artists: artists,
      playlists: playlists,
      hasMoreTracks: hasMoreTracks,
      tracksSort: tracksSort,
      recentItems: recentItems,
      section: section,
      currentItem: selectedItem,
      playbackPlan: resolvedPlan,
      isPlaying: isPlaying && resolvedPlan != null,
      playbackItems: List<MusicPlayableItem>.unmodifiable(resolvedQueue),
      playbackIndex: resolvedQueueIndex,
      playMode: resolvedPlayMode,
      queueSource: resolvedQueueSource,
      selectedPlaylist: resolvedPlaylist,
      selectedPlaylistTracks: resolvedPlaylistTracks,
      selectedAlbum: resolvedAlbum,
      selectedAlbumTracks: resolvedAlbumTracks,
      selectedArtist: resolvedArtist,
      selectedArtistTracks: resolvedArtistTracks,
      lastScanJob: lastScanJob,
      neteaseUserInfo: platformInfo['netease'],
      errorMessage:
          partialErrors.isEmpty ? null : partialErrors.toSet().join('；'),
    );
  }

  /// 详情曲目解析：有全量列表时按当前曲库覆盖收藏态并剔除已删曲，否则标题过滤。
  List<MusicTrack> _resolveDetailTracks(
    List<MusicTrack>? carriedTracks,
    List<MusicTrack> tracks,
    bool Function(MusicTrack track)? filter,
  ) {
    if (filter == null) {
      return const <MusicTrack>[];
    }
    if (carriedTracks != null) {
      final trackById = <String, MusicTrack>{
        for (final track in tracks) track.id: track,
      };
      return [
        for (final track in carriedTracks)
          if (trackById.containsKey(track.id)) trackById[track.id]!,
      ];
    }
    return tracks.where(filter).toList(growable: false);
  }

  /// 用曲库投影替换队列里的窗口快照项。
  ///
  /// 快照只带标题/艺人/封面等少数字段，收藏与码率在曲目实体上；内嵌封面被快照
  /// 剔除后也靠这里回填。列表投影不带歌词，歌词由起播/恢复时的 `trackDetail` 补拉。
  List<MusicPlayableItem> _hydrateQueueFromLibrary(
    List<MusicPlayableItem> items,
    Map<String, MusicTrack> trackById,
  ) {
    if (items.isEmpty || trackById.isEmpty) {
      return items;
    }
    var changed = false;
    final hydrated = <MusicPlayableItem>[];
    for (final item in items) {
      final ref = item.ref;
      final refreshed = ref is LocalMusicRef ? trackById[ref.trackId] : null;
      if (refreshed == null) {
        hydrated.add(item);
        continue;
      }
      changed = true;
      hydrated.add(
        MusicPlayableItem.local(_withLyricsFrom(refreshed, item.track)),
      );
    }
    return changed ? hydrated : items;
  }

  /// 列表投影不带歌词：在摘要曲目上补齐已知完整投影的歌词字段。
  MusicTrack _withLyricsFrom(MusicTrack summary, MusicTrack? full) {
    if (summary.lyricsRaw?.isNotEmpty == true ||
        full?.lyricsRaw?.isNotEmpty != true) {
      return summary;
    }
    return summary.copyWith(
      lyricsRaw: full!.lyricsRaw,
      lyricsTranslation: full.lyricsTranslation,
      lyricsWords: full.lyricsWords,
    );
  }

  MusicPlayableItem? _refreshPlayableItem(
    MusicPlayableItem? currentItem, {
    required List<MusicPlayableItem> recentItems,
    required MusicTrack? lastPlayed,
    required List<MusicTrack> tracks,
  }) {
    if (currentItem == null) {
      if (recentItems.isNotEmpty) {
        final recentItem = recentItems.first;
        if (recentItem.ref case LocalMusicRef(:final trackId)) {
          final refreshed = _findTrack(tracks, trackId);
          return MusicPlayableItem.local(refreshed ?? recentItem.track);
        }
        return recentItem;
      }
      if (lastPlayed != null) {
        return MusicPlayableItem.local(
          _findTrack(tracks, lastPlayed.id) ?? lastPlayed,
        );
      }
      return null;
    }
    final playableRef = currentItem.ref;
    if (playableRef is OnlineMusicRef) {
      return currentItem;
    }
    final trackId = (playableRef as LocalMusicRef).trackId;
    final refreshed = _findTrack(tracks, trackId);
    if (refreshed != null) {
      // 列表是摘要投影；lastPlayed 含歌词，合并到摘要上以保留最新收藏/封面。
      return MusicPlayableItem.local(
        lastPlayed != null && lastPlayed.id == trackId
            ? _withLyricsFrom(refreshed, lastPlayed)
            : refreshed,
      );
    }
    if (lastPlayed != null && lastPlayed.id == trackId) {
      // 恢复的当前曲常在已加载页之外（曲库按 100 条分页），lastPlayed 就是它的
      // 完整投影，缺了这一步重启后详情页取不到歌词。
      return MusicPlayableItem.local(lastPlayed);
    }
    return _resolveLocalFallback(
      recentItems: recentItems,
      lastPlayed: lastPlayed,
      tracks: tracks,
    );
  }

  /// 本地兜底候选；[excludedKeys] 用于排除刚解析失败的曲目，避免兜底选中坏曲。
  MusicPlayableItem? _resolveLocalFallback({
    required List<MusicPlayableItem> recentItems,
    required MusicTrack? lastPlayed,
    required List<MusicTrack> tracks,
    Set<String> excludedKeys = const <String>{},
  }) {
    for (final item in recentItems) {
      if (excludedKeys.contains(item.playableKey)) {
        continue;
      }
      if (item.ref case LocalMusicRef(:final trackId)) {
        return MusicPlayableItem.local(
          _findTrack(tracks, trackId) ?? item.track,
        );
      }
    }
    if (lastPlayed != null &&
        !excludedKeys.contains('local:${lastPlayed.id}')) {
      return MusicPlayableItem.local(
        _findTrack(tracks, lastPlayed.id) ?? lastPlayed,
      );
    }
    final available = tracks.where(
      (track) => !excludedKeys.contains('local:${track.id}'),
    );
    for (final track in available) {
      return MusicPlayableItem.local(track);
    }
    return null;
  }

  MusicTrack? _findTrack(List<MusicTrack> tracks, String trackId) {
    for (final track in tracks) {
      if (track.id == trackId) {
        return track;
      }
    }
    return null;
  }

  /// 判断解析失败是否属于资源确定性不可用（已删除/已下架等），可安全自动跳过；
  /// 网络瞬断类错误不匹配，会停播报错而不是移除队列条目。
  bool _isUnavailableResource(Object error) {
    // 按服务端原文做关键字匹配（旧后端只给中文文案），这里不能本地化，
    // 否则英文界面下会丢掉这些兜底判据。
    final described = describeUserFacingError(error);
    final code = described.code?.trim().toUpperCase();
    if (code == '5001' || code == 'MEDIA_NOT_FOUND' || code == '404') {
      return true;
    }
    const unavailableMarkers = <String>[
      '资源不存在',
      '歌曲不存在',
      '已删除',
      '已下架',
      '所有音质均不可用',
      '播放URL为空',
      '播放URL数据缺失',
      '无法获取在线播放地址',
    ];
    return unavailableMarkers.any(described.message.contains);
  }
}

/// 曲库加载内部使用的曲目分页载体，用于区分加载失败与空结果。
class _LibraryTracksPage {
  const _LibraryTracksPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
  });

  const _LibraryTracksPage.empty()
    : items = const <MusicTrack>[],
      page = 0,
      size = MusicCenterController.musicLibraryPageSize,
      totalElements = 0;

  final List<MusicTrack> items;
  final int page;
  final int size;
  final int totalElements;

  bool get hasMore => size > 0 && (page + 1) * size < totalElements;
}

/// library 纯本地来源的队列续页：游标推进、去重合并与失败停播。
extension MusicLibraryQueueMore on MusicCenterController {
  /// library 纯本地来源在队列末端尝试续页；成功追加后返回 true。
  Future<bool> _extendLibraryQueueIfPossible(MusicCenterState current) async {
    if (!current.queueSource.isPureLocalLibrary ||
        !current.hasMoreTracks ||
        _libraryFetchingMore) {
      return false;
    }
    return _appendLibraryPage(current);
  }

  /// 拉取曲库下一页，按 key 去重后合并进曲库与队列尾部；失败停播并报错。
  Future<bool> _appendLibraryPage(MusicCenterState current) async {
    final generation = ++_libraryFetchGeneration;
    _libraryNextPage ??=
        (current.tracks.length / MusicCenterController.musicLibraryPageSize)
            .ceil();
    final page = _libraryNextPage!;
    _libraryFetchingMore = true;
    // 乐观门闩也要以发布时刻的实况为基准：调用方传进来的 `current` 可能是更早之前
    // 抓的快照，整份发布会把期间的播放状态写回旧值。
    _replaceState(_liveOr(current).copyWith(tracksLoadingMore: true));
    try {
      final result = await _api.tracks(
        page: page,
        size: MusicCenterController.musicLibraryPageSize,
      );
      if (_controllerDisposed || generation != _libraryFetchGeneration) {
        return false;
      }
      final latest = _currentState;
      if (latest == null) {
        return false;
      }
      // 游标按已请求页数推进，与去重结果无关，避免空页导致重复取同一页。
      _libraryNextPage = page + 1;
      final knownTrackIds = latest.tracks.map((track) => track.id).toSet();
      final knownKeys =
          latest.playbackItems.map((item) => item.playableKey).toSet();
      final freshTracks = <MusicTrack>[];
      final freshItems = <MusicPlayableItem>[];
      for (final track in result.items) {
        if (knownTrackIds.add(track.id)) {
          freshTracks.add(track);
        }
        if (knownKeys.add('local:${track.id}')) {
          freshItems.add(MusicPlayableItem.local(track));
        }
      }
      final mergedTracks = List<MusicTrack>.of(latest.tracks)
        ..addAll(freshTracks);
      final mergedQueue = List<MusicPlayableItem>.of(
        _hydrateQueueFromLibrary(latest.playbackItems, {
          for (final track in freshTracks) track.id: track,
        }),
      )..addAll(freshItems);
      _replaceState(
        latest.copyWith(
          tracks: List<MusicTrack>.unmodifiable(mergedTracks),
          playbackItems: List<MusicPlayableItem>.unmodifiable(mergedQueue),
          hasMoreTracks: result.hasMore,
          tracksLoadingMore: false,
        ),
      );
      return true;
    } on Exception catch (error) {
      if (_controllerDisposed || generation != _libraryFetchGeneration) {
        return false;
      }
      final latest = _currentState;
      if (latest != null) {
        _replaceState(
          latest.copyWith(
            tracksLoadingMore: false,
            isPlaying: false,
            errorMessage: userFacingErrorText(error),
          ),
        );
      }
      return false;
    } finally {
      if (generation == _libraryFetchGeneration) {
        _libraryFetchingMore = false;
      }
    }
  }
}
