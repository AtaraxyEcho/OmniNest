part of 'movie_controller.dart';

/// 影视中心的查询条件与条目、收藏、合集命令段；状态与加载留在主文件。
extension MovieCenterCommands on MovieCenterController {
  /// 桌面 For you 的合集入口只加载合集，不切换影视中心的当前分区。
  Future<void> loadCollections() => _loadSection(MovieSection.collections);

  /// 桌面端按需懒加载指定分区，不切换移动端影视中心当前分区。
  Future<void> ensureSectionLoaded(MovieSection section) =>
      _loadSection(section);

  /// 桌面端独立加载下一页电影，不依赖移动端当前所处分区枚举。
  Future<void> loadMoreMovies() => _loadPage(movies: true);

  void selectSection(MovieSection section) {
    _searchDebounce?.cancel();
    _searchKeyword = '';
    centerRef.read(movieCenterSectionProvider.notifier).select(section);
    final current = centerState.asData?.value;
    if (current == null) {
      // controller 正在重建（如 apply 完成后实时刷新）：记录待恢复分区，
      // build() 完成后会从 provider / pending 恢复，避免点击被静默丢弃。
      _pendingSection = section;
      return;
    }
    _pendingSection = null;
    centerState = AsyncData(
      current.copyWith(
        section: section,
        searchQuery: '',
        filter: MovieLibraryFilter.all,
        selectedGenres: {},
        clearYearFrom: true,
        clearYearTo: true,
        clearMinRating: true,
      ),
    );
    unawaited(_loadSection(section));
  }

  void setSearchQuery(String query) {
    // 防抖：避免每键一次触发全库检索与整页重建。
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      final current = centerState.asData?.value;
      if (current == null || current.searchQuery == query) {
        return;
      }
      // 关键词先落到数据侧：结果覆盖全库，不再受客户端已加载分页限制。
      _searchKeyword = query;
      centerState = AsyncData(current.copyWith(searchQuery: query));
      unawaited(refresh());
    });
  }

  void cancelSearchDebounce() {
    _searchDebounce?.cancel();
  }

  void setFilter(MovieLibraryFilter filter) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(current.copyWith(filter: filter));
  }

  void toggleGenre(String genre) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    final genres = Set<String>.from(current.selectedGenres);
    if (genres.contains(genre)) {
      genres.remove(genre);
    } else {
      genres.add(genre);
    }
    centerState = AsyncData(current.copyWith(selectedGenres: genres));
  }

  void setYearRange({int? from, int? to}) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(
      current.copyWith(
        yearFrom: from,
        yearTo: to,
        clearYearFrom: from == null && current.yearFrom != null,
        clearYearTo: to == null && current.yearTo != null,
      ),
    );
  }

  void setMinRating(double? rating) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(
      current.copyWith(
        minRating: rating,
        clearMinRating: rating == null && current.minRating != null,
      ),
    );
  }

  void clearFilters() {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(
      current.copyWith(
        selectedGenres: {},
        clearYearFrom: true,
        clearYearTo: true,
        clearMinRating: true,
      ),
    );
  }

  void setSort(MovieSortBy sortBy, {bool? ascending}) {
    final current = centerState.asData?.value;
    if (current == null) return;
    centerState = AsyncData(
      current.copyWith(
        sortBy: sortBy,
        sortAscending:
            ascending ??
            (current.sortBy == sortBy ? !current.sortAscending : false),
      ),
    );
  }

  void setViewMode(MovieViewMode mode) {
    final current = centerState.asData?.value;
    if (current == null) return;
    centerState = AsyncData(current.copyWith(viewMode: mode));
  }

  Future<void> createScrapeTask(MovieVideoItem item) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.createScrapeTask(fileNodeId: item.fileNodeId);
      await refresh();
      final refreshed = centerState.asData?.value ?? current;
      centerState = AsyncData(refreshed.copyWith(lastTask: task));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> createScrapeTaskForFileNodeId(String fileNodeId) async {
    try {
      await _api.createScrapeTask(fileNodeId: fileNodeId);
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> probeItem(MovieVideoItem item) async {
    try {
      await _api.probeItem(item.id);
      await refresh();
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> createTranscodeTask(MovieVideoItem item) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.createTranscodeTask(item.id);
      final tasks = await _api.tasks();
      centerState = AsyncData(
        _liveOr(current).copyWith(lastTask: task, tasks: tasks),
      );
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> createAudioExtractTask(MovieVideoItem item) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.createTranscodeTask(item.id, audioOnly: true);
      final tasks = await _api.tasks();
      centerState = AsyncData(
        _liveOr(current).copyWith(lastTask: task, tasks: tasks),
      );
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 复制外部视频到 OmniNest（管理员原地晋升或成员另存到个人网盘）。
  Future<ScrapeTask> promoteExternalVideo(
    MovieVideoItem item, {
    String? mode,
  }) async {
    final current = centerState.asData?.value;
    try {
      final task = await _api.promoteExternalVideo(item.id, mode: mode);
      final tasks = await _api.tasks();
      if (current != null && centerRef.mounted) {
        centerState = AsyncData(
          _liveOr(current).copyWith(lastTask: task, tasks: tasks),
        );
      }
      centerRef.invalidate(activeTaskSummaryProvider);
      return task;
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 严格刷新实时事件涉及的影视数据并保留当前视图状态（并发实时事件单飞合并并在尾部补齐一次）。
  Future<void> refreshForRealtime() async {
    final active = _realtimeRefreshInFlight;
    if (active != null) {
      _realtimeRefreshPending = true;
      return active;
    }
    final loop = _drainRealtimeRefresh();
    _realtimeRefreshInFlight = loop;
    try {
      await loop;
    } finally {
      if (identical(_realtimeRefreshInFlight, loop)) {
        _realtimeRefreshInFlight = null;
      }
    }
  }

  Future<void> _drainRealtimeRefresh() async {
    do {
      _realtimeRefreshPending = false;
      final generation = ++_refreshGeneration;
      _moviePageGeneration++;
      _episodePageGeneration++;
      final current = centerState.asData?.value;
      final next = await _loadState();
      if (!centerRef.mounted || generation != _refreshGeneration) {
        return;
      }
      if (next.errorMessage != null) {
        throw StateError(next.errorMessage!);
      }
      _applyRefreshedState(current, next);
      // 分区同样以回写时刻的实况为准：await 期间页面可能已切栏。
      final liveSection =
          centerState.asData?.value.section ??
          _pendingSection ??
          current?.section ??
          MovieSection.movies;
      await _loadSection(liveSection, force: true);
    } while (_realtimeRefreshPending && centerRef.mounted);
  }

  /// 仅刷新影视任务状态，不重载媒体列表或播放器数据（单飞合并并发调用）。
  Future<void> refreshTasksForRealtime() async {
    final active = _tasksRefreshInFlight;
    if (active != null) {
      _tasksRefreshPending = true;
      return active;
    }
    final loop = _drainTasksRefresh();
    _tasksRefreshInFlight = loop;
    try {
      await loop;
    } finally {
      if (identical(_tasksRefreshInFlight, loop)) {
        _tasksRefreshInFlight = null;
      }
    }
  }

  Future<void> _drainTasksRefresh() async {
    do {
      _tasksRefreshPending = false;
      final current = centerState.asData?.value;
      if (current == null || !centerRef.mounted) return;
      final tasks = await _api.tasks();
      if (!centerRef.mounted) return;
      centerState = AsyncData(_liveOr(current).copyWith(tasks: tasks));
    } while (_tasksRefreshPending && centerRef.mounted);
  }

  Future<void> toggleFavorite(
    MovieVideoItem item, {
    bool favorite = true,
  }) async {
    try {
      await _api.favorite(videoItemId: item.id, favorite: favorite);
      await refresh();
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<TaskSubmission> deleteItem(
    MovieVideoItem item, {
    bool cascade = false,
  }) async {
    try {
      final submission = await _api.deleteItem(item.id, cascade: cascade);
      await refresh();
      centerRef.invalidate(activeTaskSummaryProvider);
      unawaited(centerRef.read(taskListProvider.notifier).load());
      return submission;
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 更新影视条目元数据。
  Future<void> updateMetadata({
    required String videoItemId,
    required String title,
    String? originalTitle,
    DateTime? releaseDate,
    String? overview,
    String? posterFileId,
    String? backdropFileId,
    int? runtimeSeconds,
    String metadataStatus = 'MANUAL',
  }) async {
    try {
      await _api.updateMetadata(
        videoItemId: videoItemId,
        title: title,
        originalTitle: originalTitle,
        releaseDate: releaseDate,
        overview: overview,
        posterFileId: posterFileId,
        backdropFileId: backdropFileId,
        runtimeSeconds: runtimeSeconds,
        metadataStatus: metadataStatus,
      );
      await refresh();
      centerRef.invalidate(movieDetailProvider(videoItemId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 幂等设定剧集收藏状态。
  Future<void> setSeriesFavorite(
    String seriesId, {
    required bool favorite,
  }) async {
    try {
      await _api.setSeriesFavorite(seriesId, favorite: favorite);
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 上传并绑定外挂字幕。
  Future<void> uploadSubtitle({
    required String videoItemId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String language,
  }) async {
    try {
      final session = await _api.createUploadSession(
        fileName: fileName,
        sizeBytes: bytes.length,
        mimeType: mimeType,
      );
      final uploadUrl = session.uploadUrl;
      if (uploadUrl != null && uploadUrl.isNotEmpty) {
        await _api.uploadToPresignedUrl(
          presignedUrl: uploadUrl,
          bytes: bytes,
          mimeType: mimeType,
        );
      }
      final completion = await _api.completeUploadSession(
        uploadId: session.uploadId,
      );
      final fileNodeId = await _awaitSubtitleFileNodeId(completion);
      await _api.uploadSubtitle(
        videoItemId: videoItemId,
        fileNodeId: fileNodeId,
        language: language,
        label: fileName,
      );
      centerRef.invalidate(movieSubtitlesProvider(videoItemId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 等待上传完成后的安全扫描晋升，返回可绑定到影视条目的文件节点。
  ///
  /// 扫描中只有 taskId、没有 fileNodeId；直接拿完成响应里的节点字段会让
  /// 后续绑定恒定收到空 UUID 并返回 400。
  Future<String> _awaitSubtitleFileNodeId(
    FileUploadCompleteResult completion,
  ) async {
    if (!completion.isScanning) {
      final fileNodeId = completion.fileNodeId;
      if (fileNodeId == null || fileNodeId.isEmpty) {
        throw const AppException(
          code: 'INVALID_RESPONSE',
          message: '上传完成但未返回文件节点，请稍后重试',
        );
      }
      return fileNodeId;
    }
    final taskId = completion.taskId;
    if (taskId == null || taskId.isEmpty) {
      throw completion.scanFailedException('安全扫描任务缺失，请稍后重试');
    }
    final task = await centerRef
        .read(taskApiProvider)
        .waitForTerminal(
          taskId,
          timeout: const Duration(minutes: 2),
          interval: const Duration(seconds: 1),
        );
    if (task.status != 'COMPLETED') {
      throw completion.scanFailedException(task.errorMessage);
    }
    final payload =
        task.result == null
            ? const <String, dynamic>{}
            : jsonDecode(task.result!) as Map<String, dynamic>;
    final fileNodeId = payload['fileNodeId']?.toString();
    if (fileNodeId == null || fileNodeId.isEmpty) {
      throw completion.scanFailedException('安全扫描完成但未返回文件节点');
    }
    return fileNodeId;
  }

  /// 删除外挂字幕。
  Future<void> deleteSubtitle({
    required String videoItemId,
    required String subtitleId,
  }) async {
    try {
      await _api.deleteSubtitle(subtitleId);
      centerRef.invalidate(movieSubtitlesProvider(videoItemId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> deleteHistoryItem(MovieWatchHistory entry) async {
    try {
      await _api.deleteHistoryItem(entry.id);
      // 本地移除保持已加载窗口，避免全量重拉清掉滚动累积；当前页被删空
      // 时由下次触底续页自然补齐。
      final current = centerState.asData?.value;
      if (current != null) {
        centerState = AsyncData(
          current.copyWith(
            watchHistory:
                current.watchHistory.where((h) => h.id != entry.id).toList(),
          ),
        );
      }
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> clearHistory() async {
    try {
      await _api.clearHistory();
      final current = centerState.asData?.value;
      if (current != null) {
        centerState = AsyncData(
          current.copyWith(
            watchHistory: const [],
            historyPaging: const ListPaging(),
          ),
        );
      }
      centerRef.invalidate(movieDashboardProvider);
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 按清空前快照重建播放进度，供桌面清空历史后的 Undo 使用。
  Future<void> restoreHistory(List<MovieWatchHistory> snapshot) async {
    try {
      for (final entry in snapshot) {
        await _api.updateProgress(
          videoItemId: entry.videoItemId,
          positionSeconds: entry.positionSeconds,
          durationSeconds: entry.durationSeconds,
          completed: entry.completed,
          requireWritePermission: true,
        );
      }
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> createCollection({
    required String name,
    String? description,
    String? coverFileId,
  }) async {
    await _api.createCollection(
      name: name,
      description: description,
      coverFileId: coverFileId,
    );
    await refresh();
  }

  Future<List<MovieVideoItem>> collectionItems(String collectionId) async {
    return _api.collectionItems(collectionId);
  }

  /// 拉取合集添加选择器的电影候选列表（最近更新前 100 部）。
  ///
  /// 剧集/动漫为系列实体，后端合集条目仅支持视频条目，故只返回电影。
  Future<List<MovieVideoItem>> loadMovieCandidates() async {
    final page = await _api.libraryPage(mediaType: 'MOVIE', page: 0, size: 100);
    return page.items.where((item) => item.mediaType == 'MOVIE').toList();
  }

  /// 收藏分区同时拉取影片收藏与系列（剧集/动漫）收藏首页：滚动加载续页。
  Future<List<Object>> _loadFavoriteLists() async {
    final favorites = await Future.wait([
      _api.favoritesPage(),
      _api.favoriteSeriesPage(),
    ]);
    return [favorites[0], favorites[1]];
  }

  /// 更新系列（剧集/动漫）的可编辑元数据。
  Future<void> updateSeriesMetadata({
    required String seriesId,
    required String title,
    String? overview,
    String? seriesType,
    DateTime? firstAirDate,
    double? rating,
    List<String>? genres,
    List<String>? cast,
    String? runtime,
    String? posterUrl,
    List<int>? posterBytes,
    String? posterFileName,
    String? posterFileId,
    bool clearPoster = false,
    bool restoreOriginal = false,
  }) async {
    try {
      final uploadedPosterId =
          posterBytes == null
              ? posterFileId
              : await _api.uploadPoster(
                bytes: posterBytes,
                fileName: posterFileName ?? 'poster.jpg',
              );
      await _api.updateSeriesMetadata(
        seriesId: seriesId,
        title: title,
        overview: overview,
        seriesType: seriesType,
        firstAirDate: firstAirDate,
        rating: rating,
        genres: genres,
        cast: cast,
        runtime: runtime,
        posterUrl: uploadedPosterId != null ? null : posterUrl,
        posterFileId: uploadedPosterId,
        clearPoster: clearPoster && uploadedPosterId == null,
        restoreOriginal: restoreOriginal,
      );
      await refresh();
      centerRef.invalidate(movieSeriesDetailProvider(seriesId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> addCollectionItem({
    required String collectionId,
    required String videoItemId,
  }) async {
    try {
      await _api.addCollectionItem(
        collectionId: collectionId,
        videoItemId: videoItemId,
      );
      await refresh();
      centerRef.invalidate(collectionItemsProvider(collectionId));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> removeCollectionItem({
    required String collectionId,
    required String videoItemId,
  }) async {
    try {
      await _api.removeCollectionItem(
        collectionId: collectionId,
        videoItemId: videoItemId,
      );
      await refresh();
      centerRef.invalidate(collectionItemsProvider(collectionId));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> deleteCollection(String collectionId) async {
    try {
      await _api.deleteCollection(collectionId);
      await refresh();
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }
}

/// 库源策略更新复用来源元数据，避免桌面卡片直接调用网络层。
extension VideoLibrarySourcePolicyActions on VideoLibrarySourceActions {
  Future<void> updateImportPolicy({
    required VideoLibrarySource source,
    required String importPolicy,
  }) async {
    await _api.updateLibrarySource(
      sourceId: source.id,
      name: source.name,
      relativeRoot: source.relativeRoot,
      libraryType: source.libraryType,
      enabled: source.enabled,
      importPolicy: importPolicy,
    );
    ref.invalidate(videoLibrarySourcesProvider);
  }
}

/// 分页页对象到滚动加载状态的映射。
ListPaging _pagingOf<T>(MediaPage<T> page) => ListPaging(
  page: page.page,
  hasMore: page.page + 1 < page.totalPages,
  total: page.totalElements,
);
