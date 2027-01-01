part of 'music_controller.dart';

/// 管理音乐曲库内容、歌单和详情导航命令。
extension MusicLibraryContentCommands on MusicCenterController {
  /// 切换曲目列表排序规格：先即时回写状态保证 0ms 响应；
  /// 当曲库尚未全量加载（`hasMoreTracks == true`）时按新排序参数重新拉取首页，
  /// 确保大曲库分页排序与全库顺序一致。
  Future<void> setTracksSort(MusicTrackSortSpec spec) async {
    final current = _currentState;
    if (current == null || current.tracksSort == spec) {
      return;
    }
    if (!current.hasMoreTracks) {
      _replaceState(current.copyWith(tracksSort: spec));
      return;
    }
    final sortGeneration = ++_tracksSortGeneration;
    final refreshGeneration = _refreshGeneration;
    _replaceState(current.copyWith(tracksSort: spec, tracksLoadingMore: true));
    try {
      final result = await _api.tracks(
        page: 0,
        size: MusicCenterController.musicLibraryPageSize,
        sort: spec.apiSortParam,
      );
      if (_controllerDisposed ||
          sortGeneration != _tracksSortGeneration ||
          refreshGeneration != _refreshGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest == null || latest.tracksSort != spec) {
        return;
      }
      _replaceState(
        latest.copyWith(
          tracks: List<MusicTrack>.unmodifiable(result.items),
          hasMoreTracks: result.hasMore,
          tracksLoadingMore: false,
        ),
      );
    } on Exception catch (error) {
      final latest = _currentState;
      if (latest != null && latest.tracksLoadingMore) {
        _replaceState(latest.copyWith(tracksLoadingMore: false));
      }
      _setError(userFacingErrorText(error));
    }
  }

  /// 增量加载下一页曲目，按 id 去重后追加并维护分页状态。
  Future<void> loadMoreTracks() async {
    final current = _currentState;
    if (current == null ||
        !current.hasMoreTracks ||
        current.tracksLoadingMore) {
      return;
    }
    _replaceState(current.copyWith(tracksLoadingMore: true));
    final generation = _refreshGeneration;
    final sortGeneration = _tracksSortGeneration;
    final sortParam = current.tracksSort.apiSortParam;
    try {
      final page =
          current.tracks.length ~/ MusicCenterController.musicLibraryPageSize;
      final result = await _api.tracks(
        page: page,
        size: MusicCenterController.musicLibraryPageSize,
        sort: sortParam,
      );
      if (_controllerDisposed ||
          generation != _refreshGeneration ||
          sortGeneration != _tracksSortGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest == null) {
        return;
      }
      final knownIds = latest.tracks.map((track) => track.id).toSet();
      final merged = List<MusicTrack>.of(latest.tracks)
        ..addAll(result.items.where((track) => knownIds.add(track.id)));
      _replaceState(
        latest.copyWith(
          tracks: List<MusicTrack>.unmodifiable(merged),
          hasMoreTracks: result.hasMore,
          tracksLoadingMore: false,
        ),
      );
    } on Exception catch (error) {
      final latest = _currentState;
      if (latest != null && latest.tracksLoadingMore) {
        _replaceState(latest.copyWith(tracksLoadingMore: false));
      }
      _setError(userFacingErrorText(error));
    }
  }

  /// 列表投影不带歌词：编辑页等打开时按需补拉完整曲目并回写中心状态。
  ///
  /// 已有歌词时直接返回本地投影；失败时返回已知摘要并写入 errorMessage。
  Future<MusicTrack?> ensureTrackDetail(String trackId) async {
    final current = _currentState;
    MusicTrack? known;
    if (current != null) {
      known =
          _findTrack(current.tracks, trackId) ??
          _findTrack(current.selectedPlaylistTracks, trackId) ??
          _findTrack(current.selectedAlbumTracks, trackId) ??
          _findTrack(current.selectedArtistTracks, trackId) ??
          _findTrack(current.playbackQueue, trackId);
    }
    if (known?.lyricsRaw?.isNotEmpty == true) {
      return known;
    }
    try {
      final detail = await _api.trackDetail(trackId);
      if (_controllerDisposed) {
        return detail;
      }
      _mergeTrackDetail(detail);
      return detail;
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      return known;
    }
  }

  /// 轻量化同步单条/少量曲目的实时更新（如收藏变更回波），避免整页 `_loadState` 抖动。
  ///
  /// 返回 `true` 表示已就地合并；若曲目已删除或批量变更，返回 `false` 交由全量刷新兜底。
  Future<bool> syncTracksLightweight(List<String> trackIds) async {
    if (trackIds.isEmpty || trackIds.length > 5) {
      return false;
    }
    final uniqueIds = trackIds.toSet();
    for (final trackId in uniqueIds) {
      final MusicTrack detail;
      try {
        detail = await _api.trackDetail(trackId);
      } on Object {
        // 解析失败抛的是 TypeError/StateError（Error 而非 Exception），
        // 轻量同步必须降级回全量刷新，不能把异常抛进实时同步处理链。
        return false;
      }
      if (_controllerDisposed) {
        return true;
      }
      final live = _currentState;
      if (live == null) {
        return false;
      }
      List<MusicTrack> patchTrackList(List<MusicTrack> items) {
        return items
            .map((item) => item.id == detail.id ? detail : item)
            .toList(growable: false);
      }

      List<MusicPlayableItem> patchPlayableList(List<MusicPlayableItem> items) {
        return items
            .map(
              (item) =>
                  item.ref is LocalMusicRef && item.track.id == detail.id
                      ? item.copyWith(track: detail)
                      : item,
            )
            .toList(growable: false);
      }

      final nextCurrentItem =
          live.currentItem != null &&
                  live.currentItem!.ref is LocalMusicRef &&
                  live.currentItem!.track.id == detail.id
              ? live.currentItem!.copyWith(track: detail)
              : live.currentItem;
      _replaceState(
        live.copyWith(
          tracks: patchTrackList(live.tracks),
          selectedPlaylistTracks: patchTrackList(live.selectedPlaylistTracks),
          selectedAlbumTracks: patchTrackList(live.selectedAlbumTracks),
          selectedArtistTracks: patchTrackList(live.selectedArtistTracks),
          playbackItems: patchPlayableList(live.playbackItems),
          recentItems: patchPlayableList(live.recentItems),
          currentItem: nextCurrentItem,
        ),
      );
    }
    return true;
  }

  /// 更新本地曲目元数据，并在需要时先上传自定义封面。
  ///
  /// [clearCover] 为 true 时显式清空封面（与 [coverBytes] 互斥，新封面优先）；
  /// [lyricsRaw] 传空字符串表示清空歌词。
  Future<void> updateTrackMetadata({
    required String trackId,
    required String title,
    String? artistName,
    String? albumTitle,
    String? genre,
    String? lyricsRaw,
    String? lyricsTranslation,
    String? lyricsWords,
    List<int>? coverBytes,
    String? coverFileName,
    String? coverUrl,
    bool clearCover = false,
  }) async {
    try {
      final coverFileId =
          coverBytes == null
              ? null
              : await _api.uploadCover(
                bytes: coverBytes,
                fileName: coverFileName ?? 'cover.jpg',
              );
      await _api.updateTrack(
        trackId: trackId,
        title: title,
        artistName: artistName,
        albumTitle: albumTitle,
        genre: genre,
        lyricsRaw: lyricsRaw,
        lyricsTranslation: lyricsTranslation,
        lyricsWords: lyricsWords,
        coverFileId: coverFileId,
        clearCover: clearCover && coverBytes == null,
        coverUrl: coverUrl,
      );
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 将曲目元数据恢复到最近一次刮削或导入得到的服务端快照。
  Future<void> restoreTrackMetadata(String trackId) async {
    try {
      await _api.updateTrack(trackId: trackId, restoreOriginal: true);
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 切换本地曲目的收藏状态。
  Future<void> toggleFavorite(MusicTrack track) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      if (track.favorite) {
        await _api.removeFavorite(track.id);
      } else {
        await _api.favorite(track.id);
      }
      // 收藏分区读服务端完整列表，切换后必须作废重取，否则岛内停在旧集合。
      invalidateFavoriteTracks();
      List<MusicTrack> patchFavorite(List<MusicTrack> items) {
        return items
            .map(
              (item) =>
                  item.id == track.id
                      ? item.copyWith(favorite: !track.favorite)
                      : item,
            )
            .toList(growable: false);
      }

      List<MusicPlayableItem> patchPlayableFavorite(
        List<MusicPlayableItem> items,
      ) {
        return items
            .map(
              (item) =>
                  item.track.id == track.id
                      ? item.copyWith(
                        track: item.track.copyWith(favorite: !track.favorite),
                      )
                      : item,
            )
            .toList(growable: false);
      }

      // 收藏回写取发布时刻的实况：远端请求窗口内的队列与分页变化不能被旧快照覆盖。
      final live = _liveOr(current);
      final nextCurrentItem =
          live.currentItem?.track.id == track.id
              ? live.currentItem!.copyWith(
                track: live.currentItem!.track.copyWith(
                  favorite: !track.favorite,
                ),
              )
              : live.currentItem;
      _replaceState(
        live.copyWith(
          tracks: patchFavorite(live.tracks),
          selectedPlaylistTracks: patchFavorite(live.selectedPlaylistTracks),
          selectedAlbumTracks: patchFavorite(live.selectedAlbumTracks),
          selectedArtistTracks: patchFavorite(live.selectedArtistTracks),
          playbackItems: patchPlayableFavorite(live.playbackItems),
          recentItems: patchPlayableFavorite(live.recentItems),
          currentItem: nextCurrentItem,
        ),
      );
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 删除本地曲目并刷新曲库。
  Future<TaskSubmission> deleteTrack(
    MusicTrack track, {
    bool cascade = false,
  }) async {
    try {
      final submission = await _api.deleteTrack(track.id, cascade: cascade);
      if (_currentState?.currentItem?.playableKey == 'local:${track.id}') {
        await setPlaying(false);
      }
      removeFromQueue('local:${track.id}');
      await refresh();
      await _refreshTaskState();
      return submission;
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 创建自定义歌单并返回创建结果。
  Future<MusicPlaylist?> createPlaylist({
    required String name,
    String? description,
    List<int>? coverBytes,
    String? coverFileName,
  }) async {
    final current = _currentState;
    if (current == null) {
      return null;
    }
    try {
      final coverFileId =
          coverBytes == null
              ? null
              : await _api.uploadCover(
                bytes: coverBytes,
                fileName: coverFileName ?? 'playlist-cover.jpg',
              );
      final playlist = await _api.createPlaylist(
        name: name,
        description: description,
        coverFileId: coverFileId,
      );
      final live = _liveOr(current);
      _replaceState(live.copyWith(playlists: [playlist, ...live.playlists]));
      return playlist;
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 更新自定义歌单。[clearCover] 为 true 时显式清空封面（新封面优先）。
  Future<void> updatePlaylist(
    MusicPlaylist playlist, {
    required String name,
    String? description,
    List<int>? coverBytes,
    String? coverFileName,
    bool clearCover = false,
  }) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      final coverFileId =
          coverBytes == null
              ? null
              : await _api.uploadCover(
                bytes: coverBytes,
                fileName: coverFileName ?? 'playlist-cover.jpg',
              );
      final updated = await _api.updatePlaylist(
        playlistId: playlist.id,
        name: name,
        description: description,
        coverFileId: coverFileId,
        clearCover: clearCover && coverBytes == null,
      );
      final live = _liveOr(current);
      _replaceState(
        live.copyWith(
          playlists: live.playlists
              .map((item) => item.id == updated.id ? updated : item)
              .toList(growable: false),
          selectedPlaylist:
              live.selectedPlaylist?.id == updated.id
                  ? updated
                  : live.selectedPlaylist,
        ),
      );
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 删除自定义歌单。
  Future<void> deletePlaylist(MusicPlaylist playlist) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      await _api.deletePlaylist(playlist.id);
      final live = _liveOr(current);
      final removingSelected = live.selectedPlaylist?.id == playlist.id;
      _replaceState(
        live.copyWith(
          playlists:
              live.playlists.where((item) => item.id != playlist.id).toList(),
          clearSelectedPlaylist: removingSelected,
          section:
              removingSelected ? MusicSection.customPlaylists : live.section,
        ),
      );
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 将曲目加入自定义歌单。
  Future<void> addTrackToPlaylist(
    MusicPlaylist playlist,
    MusicTrack track,
  ) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      final updated = await _api.addPlaylistItems(playlist.id, [track.id]);
      final live = _liveOr(current);
      final isSelectedPlaylist = live.selectedPlaylist?.id == playlist.id;
      final nextSelectedTracks =
          isSelectedPlaylist &&
                  !live.selectedPlaylistTracks.any(
                    (item) => item.id == track.id,
                  )
              ? [...live.selectedPlaylistTracks, track]
              : live.selectedPlaylistTracks;
      _replaceState(
        live.copyWith(
          playlists:
              live.playlists
                  .map((item) => item.id == updated.id ? updated : item)
                  .toList(),
          selectedPlaylist:
              isSelectedPlaylist ? updated : live.selectedPlaylist,
          selectedPlaylistTracks: nextSelectedTracks,
        ),
      );
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 打开歌单详情并加载曲目首页；余下曲目滚动加载。
  Future<void> openPlaylist(MusicPlaylist playlist) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final detailGen = ++_detailSelectionGeneration;
    try {
      final page = await _api.playlistTracksPage(playlist.id);
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final live = _liveOr(current);
      _replaceState(
        live.copyWith(
          section: MusicSection.playlistDetail,
          selectedPlaylist: playlist,
          selectedPlaylistTracks: page.items,
          detailPaging: MusicDetailPaging(
            page: page.page,
            hasMore: page.hasMore,
          ),
        ),
      );
    } on Exception catch (error) {
      if (_isControllerAlive && detailGen == _detailSelectionGeneration) {
        _setError(userFacingErrorText(error));
      }
      rethrow;
    }
  }

  /// 歌单详情续页：以曲目 id 去重追加，门闩经状态回写，失败回滚。
  Future<void> loadMorePlaylistTracks() async {
    final current = _currentState;
    if (current == null || current.selectedPlaylist == null) {
      return;
    }
    final paging = current.detailPaging;
    if (!paging.hasMore || paging.loadingMore) {
      return;
    }
    final playlistId = current.selectedPlaylist!.id;
    final detailGen = _detailSelectionGeneration;
    _replaceState(
      current.copyWith(detailPaging: paging.copyWith(loadingMore: true)),
    );
    try {
      final next = await _api.playlistTracksPage(
        playlistId,
        page: paging.page + 1,
      );
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest == null || latest.selectedPlaylist?.id != playlistId) {
        return;
      }
      final seen =
          latest.selectedPlaylistTracks.map((track) => track.id).toSet();
      _replaceState(
        latest.copyWith(
          selectedPlaylistTracks: <MusicTrack>[
            ...latest.selectedPlaylistTracks,
            ...next.items.where((track) => !seen.contains(track.id)),
          ],
          detailPaging: MusicDetailPaging(
            page: next.page,
            hasMore: next.hasMore,
          ),
        ),
      );
    } on Exception {
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest != null && latest.selectedPlaylist?.id == playlistId) {
        _replaceState(latest.copyWith(detailPaging: paging));
      }
    }
  }

  /// 播放前确保歌单曲目全量：播放队列按来源全量重建，滚动窗口不够。
  Future<List<MusicTrack>> ensureCompletePlaylistTracks() async {
    final snapshot = _currentState;
    if (snapshot == null) {
      return const <MusicTrack>[];
    }
    if (!snapshot.detailPaging.hasMore || snapshot.selectedPlaylist == null) {
      return snapshot.selectedPlaylistTracks;
    }
    final playlistId = snapshot.selectedPlaylist!.id;
    final detailGen = _detailSelectionGeneration;
    final all = await fetchAllPlaylistTracks(_api, playlistId);
    if (_isControllerAlive && detailGen == _detailSelectionGeneration) {
      final live = _liveOr(snapshot);
      if (live.selectedPlaylist?.id == playlistId) {
        _replaceState(
          live.copyWith(
            selectedPlaylistTracks: all,
            detailPaging: const MusicDetailPaging(),
          ),
        );
      }
    }
    return all;
  }

  /// 关闭歌单详情。
  void closePlaylist() {
    _detailSelectionGeneration++;
    final current = _currentState;
    if (current == null) {
      return;
    }
    _replaceState(
      current.copyWith(
        section: MusicSection.customPlaylists,
        clearSelectedPlaylist: true,
      ),
    );
  }

  /// 拉取专辑全量曲目（失败时回退已加载曲库页子集），供卡片直接播放或入队。
  Future<List<MusicTrack>> fetchAlbumTracks(MusicAlbum album) async {
    try {
      final fetched = await fetchAllAlbumTracks(_api, album.id);
      if (fetched.isNotEmpty) {
        return fetched;
      }
    } on Exception {
      // 网络失败时回退已加载曲库子集。
    }
    final current = _currentState;
    return current?.tracks
            .where((track) => track.albumTitle == album.title)
            .toList(growable: false) ??
        const <MusicTrack>[];
  }

  /// 打开专辑详情并加载曲目首页（失败回退已加载页过滤子集）。
  Future<void> openAlbum(MusicAlbum album) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final detailGen = ++_detailSelectionGeneration;
    var albumTracks =
        current.tracks
            .where((track) => track.albumTitle == album.title)
            .toList();
    var paging = const MusicDetailPaging();
    try {
      final fetched = await _api.albumTracksPage(album.id);
      if (fetched.items.isNotEmpty) {
        albumTracks = fetched.items;
        paging = MusicDetailPaging(
          page: fetched.page,
          hasMore: fetched.hasMore,
        );
      }
    } on Exception {
      // 首页拉取失败时回退客户端过滤子集。
    }
    if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
      return;
    }
    _replaceState(
      _liveOr(current).copyWith(
        section: MusicSection.albumDetail,
        selectedAlbum: album,
        selectedAlbumTracks: albumTracks,
        detailPaging: paging,
      ),
    );
  }

  /// 专辑详情续页：以曲目 id 去重追加，门闩经状态回写，失败回滚。
  Future<void> loadMoreAlbumTracks() async {
    final current = _currentState;
    if (current == null || current.selectedAlbum == null) {
      return;
    }
    final paging = current.detailPaging;
    if (!paging.hasMore || paging.loadingMore) {
      return;
    }
    final albumId = current.selectedAlbum!.id;
    final detailGen = _detailSelectionGeneration;
    _replaceState(
      current.copyWith(detailPaging: paging.copyWith(loadingMore: true)),
    );
    try {
      final next = await _api.albumTracksPage(albumId, page: paging.page + 1);
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest == null || latest.selectedAlbum?.id != albumId) {
        return;
      }
      final seen = latest.selectedAlbumTracks.map((track) => track.id).toSet();
      _replaceState(
        latest.copyWith(
          selectedAlbumTracks: <MusicTrack>[
            ...latest.selectedAlbumTracks,
            ...next.items.where((track) => !seen.contains(track.id)),
          ],
          detailPaging: MusicDetailPaging(
            page: next.page,
            hasMore: next.hasMore,
          ),
        ),
      );
    } on Exception {
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest != null && latest.selectedAlbum?.id == albumId) {
        _replaceState(latest.copyWith(detailPaging: paging));
      }
    }
  }

  /// 播放前确保专辑曲目全量：播放队列按来源全量重建。
  Future<List<MusicTrack>> ensureCompleteAlbumTracks() async {
    final snapshot = _currentState;
    if (snapshot == null) {
      return const <MusicTrack>[];
    }
    if (!snapshot.detailPaging.hasMore || snapshot.selectedAlbum == null) {
      return snapshot.selectedAlbumTracks;
    }
    final albumId = snapshot.selectedAlbum!.id;
    final detailGen = _detailSelectionGeneration;
    final all = await fetchAllAlbumTracks(_api, albumId);
    if (_isControllerAlive && detailGen == _detailSelectionGeneration) {
      final live = _liveOr(snapshot);
      if (live.selectedAlbum?.id == albumId) {
        _replaceState(
          live.copyWith(
            selectedAlbumTracks: all,
            detailPaging: const MusicDetailPaging(),
          ),
        );
      }
    }
    return all;
  }

  /// 关闭专辑详情。
  void closeAlbum() {
    _detailSelectionGeneration++;
    final current = _currentState;
    if (current == null) {
      return;
    }
    _replaceState(
      current.copyWith(section: MusicSection.albums, clearSelectedAlbum: true),
    );
  }

  /// 打开歌手详情并加载曲目首页（失败回退已加载页过滤子集）。
  Future<void> openArtist(MusicArtist artist) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final detailGen = ++_detailSelectionGeneration;
    var artistTracks =
        current.tracks
            .where((track) => track.artistName == artist.name)
            .toList();
    var artistPaging = const MusicDetailPaging();
    try {
      final fetched = await _api.artistTracksPage(artist.id);
      if (fetched.items.isNotEmpty) {
        artistTracks = fetched.items;
        artistPaging = MusicDetailPaging(
          page: fetched.page,
          hasMore: fetched.hasMore,
        );
      }
    } on Exception {
      // 首页拉取失败时回退客户端过滤子集。
    }
    if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
      return;
    }
    _replaceState(
      _liveOr(current).copyWith(
        section: MusicSection.artistDetail,
        selectedArtist: artist,
        selectedArtistTracks: artistTracks,
        detailPaging: artistPaging,
      ),
    );
  }

  /// 歌手详情续页：以曲目 id 去重追加，门闩经状态回写，失败回滚。
  Future<void> loadMoreArtistTracks() async {
    final current = _currentState;
    if (current == null || current.selectedArtist == null) {
      return;
    }
    final paging = current.detailPaging;
    if (!paging.hasMore || paging.loadingMore) {
      return;
    }
    final artistId = current.selectedArtist!.id;
    final detailGen = _detailSelectionGeneration;
    _replaceState(
      current.copyWith(
        selectedArtistTracks: current.selectedArtistTracks,
        detailPaging: paging.copyWith(loadingMore: true),
      ),
    );
    try {
      final next = await _api.artistTracksPage(artistId, page: paging.page + 1);
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest == null || latest.selectedArtist?.id != artistId) {
        return;
      }
      final seen = latest.selectedArtistTracks.map((track) => track.id).toSet();
      _replaceState(
        latest.copyWith(
          selectedArtistTracks: <MusicTrack>[
            ...latest.selectedArtistTracks,
            ...next.items.where((track) => !seen.contains(track.id)),
          ],
          detailPaging: MusicDetailPaging(
            page: next.page,
            hasMore: next.hasMore,
          ),
        ),
      );
    } on Exception {
      if (!_isControllerAlive || detailGen != _detailSelectionGeneration) {
        return;
      }
      final latest = _currentState;
      if (latest != null && latest.selectedArtist?.id == artistId) {
        _replaceState(latest.copyWith(detailPaging: paging));
      }
    }
  }

  /// 播放前确保歌手曲目全量：播放队列按来源全量重建。
  Future<List<MusicTrack>> ensureCompleteArtistTracks() async {
    final snapshot = _currentState;
    if (snapshot == null) {
      return const <MusicTrack>[];
    }
    if (!snapshot.detailPaging.hasMore || snapshot.selectedArtist == null) {
      return snapshot.selectedArtistTracks;
    }
    final artistId = snapshot.selectedArtist!.id;
    final detailGen = _detailSelectionGeneration;
    final all = await fetchAllArtistTracks(_api, artistId);
    if (_isControllerAlive && detailGen == _detailSelectionGeneration) {
      final live = _liveOr(snapshot);
      if (live.selectedArtist?.id == artistId) {
        _replaceState(
          live.copyWith(
            selectedArtistTracks: all,
            detailPaging: const MusicDetailPaging(),
          ),
        );
      }
    }
    return all;
  }

  /// 关闭歌手详情。
  void closeArtist() {
    _detailSelectionGeneration++;
    final current = _currentState;
    if (current == null) {
      return;
    }
    _replaceState(
      current.copyWith(
        section: MusicSection.artists,
        clearSelectedArtist: true,
      ),
    );
  }
}
