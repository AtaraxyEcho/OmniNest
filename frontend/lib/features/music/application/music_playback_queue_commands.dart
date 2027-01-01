part of 'music_controller.dart';

/// 管理音乐播放队列和播放导航命令。
extension MusicPlaybackQueueCommands on MusicCenterController {
  /// 选择并播放本地曲目。
  Future<void> selectTrack(MusicTrack track) async {
    await playTrack(track);
  }

  /// 播放本地曲目并解析对应队列位置。
  Future<void> playTrack(MusicTrack track) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final item = _itemForTrack(current, track);
    // 目标已在当前队列内：按队列内跳播处理，不重绑上下文，
    // 防止恢复队列后按播放键把"播放自"上下文覆盖成曲库。
    final inQueueIndex = current.playbackItems.indexWhere(
      (candidate) => candidate.playableKey == item.playableKey,
    );
    if (inQueueIndex >= 0) {
      await _playItemInQueue(current, current.playbackItems, inQueueIndex);
      return;
    }
    final (queue, source) = _resolveQueueContext(current, item);
    final index = queue.indexWhere(
      (candidate) => candidate.playableKey == item.playableKey,
    );
    await _playItemInQueue(
      current,
      queue,
      index < 0 ? 0 : index,
      source: source,
    );
  }

  /// 播放当前队列中的指定位置：不改变队列与来源，仅切换当前曲并入历史。
  Future<void> playQueueIndex(int index) async {
    final current = _currentState;
    if (current == null || index < 0 || index >= current.playbackItems.length) {
      return;
    }
    await _playItemInQueue(current, current.playbackItems, index);
  }

  /// 使用统一可播放对象替换当前队列并播放指定位置。
  ///
  /// [startIndex] 以调用方传入的原始列表为准取目标曲目，再按 key 在去重后的
  /// 队列中定位，避免重复曲目导致起始位偏移。[source] 显式声明队列来源。
  Future<void> playItems(
    List<MusicPlayableItem> items, {
    int startIndex = 0,
    MusicQueueSource source = MusicQueueSource.transient,
  }) async {
    final current = _currentState;
    if (current == null || items.isEmpty) {
      return;
    }
    final startKey =
        items[startIndex.clamp(0, items.length - 1).toInt()].playableKey;
    final uniqueItems = <MusicPlayableItem>[];
    final keys = <String>{};
    for (final item in items) {
      if (keys.add(item.playableKey)) {
        uniqueItems.add(item);
      }
    }
    final targetIndex = uniqueItems.indexWhere(
      (candidate) => candidate.playableKey == startKey,
    );
    final resolvedTarget = targetIndex < 0 ? 0 : targetIndex;
    if (current.playMode == MusicPlayMode.shuffle &&
        (!_samePlayableKeySet(current.playbackItems, uniqueItems) ||
            current.queueSource.identityKey != source.identityKey)) {
      // 整队替换且 key 集合或来源变化：按新队列重开一轮洗牌序。
      _startShuffleRound(uniqueItems, uniqueItems[resolvedTarget].playableKey);
    }
    await _playItemInQueue(
      current,
      uniqueItems,
      resolvedTarget,
      source: source,
    );
  }

  /// 播放外部平台歌单：首屏先入队，余页在后台追加。
  ///
  /// 在线歌单的队列来源是瞬态的（重启后无法按来源重建），但播放首曲不需要等整表；
  /// 分页回填仍会保留统一队列语义，避免点击播放时一次解析上千条 JSON。
  Future<void> playPlatformPlaylist(
    OnlinePlaylist playlist, {
    required MusicPlayableItem startItem,
    MusicQueueSource source = MusicQueueSource.transient,
  }) async {
    final library = _platformLibrary;
    final key = '${playlist.platform}:${playlist.playlistId}';
    final cached = _platformLibrarySnapshot?.playlistTracks[key]?.items;
    final tracks =
        cached?.isNotEmpty == true
            ? cached!
            : await library.loadPlaylistTracks(playlist);
    if (_controllerDisposed || tracks.isEmpty) {
      return;
    }
    final items = tracks.map(MusicPlayableItem.online).toList(growable: false);
    final index = items.indexWhere(
      (item) => item.playableKey == startItem.playableKey,
    );
    await playItems(items, startIndex: index < 0 ? 0 : index, source: source);
    unawaited(_streamPlatformPlaylistQueue(library, playlist, tracks));
  }

  Future<void> _streamPlatformPlaylistQueue(
    MusicPlatformLibraryController library,
    OnlinePlaylist playlist,
    List<OnlineTrack> seeded,
  ) async {
    final knownIds = seeded.map((track) => track.songId).toSet();
    final key = '${playlist.platform}:${playlist.playlistId}';
    while (_isControllerAlive) {
      final current = _platformLibrarySnapshot;
      final page = current?.playlistTracks[key];
      if (page == null || !page.hasMore) {
        return;
      }
      final beforeCount = page.items.length;
      try {
        await library.loadMorePlaylistTracks(playlist);
      } on Object {
        // 队列是播放器的瞬态补齐任务；窗口关闭或账号切换时平台库可能
        // 先于中心控制器销毁，后台续载应安静结束，不得把异步异常抛到界面。
        return;
      }
      if (!_isControllerAlive) {
        return;
      }
      final latest = _platformLibrarySnapshot;
      final next = latest?.playlistTracks[key];
      if (next == null || next.items.length <= beforeCount) {
        return;
      }
      enqueueItems(
        next.items
            .where((track) => knownIds.add(track.songId))
            .map(MusicPlayableItem.online),
        playNext: false,
      );
    }
  }

  /// 将可播放对象插入当前曲目之后（下一首播放），已存在时不重复添加。
  void enqueue(MusicPlayableItem item) {
    enqueueItems(<MusicPlayableItem>[item]);
  }

  /// 批量加入播放队列。
  ///
  /// 分页回填使用尾部追加并且只持久化一次，避免逐曲触发状态发布、队列写入和
  /// UI 重建。默认仍保持“下一首播放”的单曲入队语义，供菜单操作兼容。
  void enqueueItems(
    Iterable<MusicPlayableItem> incoming, {
    bool playNext = true,
  }) {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final knownKeys =
        current.playbackItems.map((item) => item.playableKey).toSet();
    final additions = <MusicPlayableItem>[];
    for (final item in incoming) {
      if (knownKeys.add(item.playableKey)) {
        additions.add(item);
      }
    }
    if (additions.isEmpty) {
      return;
    }
    final items = [...current.playbackItems];
    final insertAt =
        playNext
            ? (current.playbackIndex + 1).clamp(0, items.length)
            : items.length;
    items.insertAll(insertAt, additions);
    if (current.playMode == MusicPlayMode.shuffle) {
      // 下一首播放语义插到洗牌序队头；尾部续载按顺序追加到未播序末端。
      if (playNext) {
        _shuffleUpcoming.insertAll(
          0,
          additions.map((item) => item.playableKey),
        );
      } else {
        _shuffleUpcoming.addAll(additions.map((item) => item.playableKey));
      }
    }
    final next = current.copyWith(playbackItems: items);
    _replaceState(next);
    _queuePersistence.schedule(next);
  }

  /// 将队列内的曲目移动到当前曲目之后（下一首播放）。
  ///
  /// 与 [enqueue] 的插播语义一致（当前曲目之后插入 + 洗牌序队头同步），
  /// 但目标已在队列内：按位移动且不清除已播历史（上一首仍可回退到它）。
  void moveToPlayNext(String playableKey) {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final index = current.playbackItems.indexWhere(
      (candidate) => candidate.playableKey == playableKey,
    );
    // 不在队列内或已是当前曲目：无从"下一首"。
    if (index < 0 || index == current.playbackIndex) {
      return;
    }
    if (current.playMode == MusicPlayMode.shuffle) {
      // 洗牌模式下实际播放序由洗牌序决定：把该曲目同步到未播序队头即可，
      // 线性队列保持原位（展示顺序与播放索引都不变，无需重排与持久化）。
      _shuffleUpcoming
        ..remove(playableKey)
        ..insert(0, playableKey);
      return;
    }
    if (index == current.playbackIndex + 1) {
      return;
    }
    final items = [...current.playbackItems];
    final item = items.removeAt(index);
    final insertAt = (current.playbackIndex + 1).clamp(0, items.length);
    items.insert(insertAt, item);
    final activeIndex = items.indexWhere(
      (candidate) => candidate.playableKey == current.currentItem?.playableKey,
    );
    final next = current.copyWith(
      playbackItems: items,
      playbackIndex: activeIndex,
    );
    _replaceState(next);
    _queuePersistence.schedule(next);
  }

  /// 从当前队列移除指定对象，但不停止正在播放的音频。
  void removeFromQueue(String playableKey) {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final next =
        current.playbackItems
            .where((item) => item.playableKey != playableKey)
            .toList();
    final nextIndex = next.indexWhere(
      (item) => item.playableKey == current.currentItem?.playableKey,
    );
    final nextState = current.copyWith(
      playbackItems: next,
      playbackIndex: nextIndex,
    );
    _purgeShuffleKey(playableKey);
    _replaceState(nextState);
    _queuePersistence.schedule(nextState);
  }

  /// 清空播放队列并停止播放，当前曲目仅保留展示。
  void clearQueue() {
    final current = _currentState;
    if (current == null || current.playbackItems.isEmpty) {
      return;
    }
    final nextState = current.copyWith(
      playbackItems: const <MusicPlayableItem>[],
      playbackIndex: -1,
      isPlaying: false,
    );
    _shuffleUpcoming.clear();
    _playHistory.clear();
    _shuffleRoundConsumed = true;
    _replaceState(nextState);
    _queuePersistence.schedule(nextState);
  }

  /// 剔除队列中属于指定平台的在线曲目（平台账号断开后调用）。
  ///
  /// 与 [clearQueue] 的差异：只清该平台条目，本地曲目保持原序；当前项命中时同时清空
  /// 当前曲目与播放计划并停播，避免继续用已删除的凭据拉流。最后回写持久化，
  /// 防止重启后与远端旧队列合并复活。
  ///
  /// @return 实际剔除的曲目数，供界面提示使用。
  int purgePlatformQueueItems(String platform) {
    final current = _currentState;
    if (current == null || current.playbackItems.isEmpty) {
      return 0;
    }
    final removedKeys = <String>[];
    final remaining = <MusicPlayableItem>[];
    for (final item in current.playbackItems) {
      final ref = item.ref;
      if (ref is OnlineMusicRef && ref.platform.apiValue == platform) {
        removedKeys.add(item.playableKey);
        continue;
      }
      remaining.add(item);
    }
    if (removedKeys.isEmpty) {
      return 0;
    }
    final activeKey = current.currentItem?.playableKey;
    final activeRemoved = activeKey != null && removedKeys.contains(activeKey);
    final nextIndex =
        activeRemoved
            ? -1
            : remaining.indexWhere((item) => item.playableKey == activeKey);
    final nextState = current.copyWith(
      playbackItems: remaining,
      playbackIndex: nextIndex,
      isPlaying: activeRemoved ? false : current.isPlaying,
      clearCurrentTrack: activeRemoved,
    );
    for (final key in removedKeys) {
      _purgeShuffleKey(key);
    }
    if (activeRemoved) {
      _shuffleUpcoming.clear();
      _playHistory.clear();
      _shuffleRoundConsumed = true;
    }
    _replaceState(nextState);
    _queuePersistence.schedule(nextState);
    return removedKeys.length;
  }

  /// 调整统一播放队列顺序。
  void reorderQueue(int oldIndex, int newIndex) {
    final current = _currentState;
    if (current == null ||
        oldIndex < 0 ||
        oldIndex >= current.playbackItems.length ||
        newIndex < 0 ||
        newIndex > current.playbackItems.length) {
      return;
    }
    final next = List<MusicPlayableItem>.of(current.playbackItems);
    final adjustedIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
    final item = next.removeAt(oldIndex);
    next.insert(adjustedIndex, item);
    final activeIndex = next.indexWhere(
      (candidate) => candidate.playableKey == current.currentItem?.playableKey,
    );
    final nextState = current.copyWith(
      playbackItems: next,
      playbackIndex: activeIndex,
    );
    _replaceState(nextState);
    _queuePersistence.schedule(nextState);
  }

  /// 播放当前选中的曲目。
  Future<void> playActiveTrack() async {
    final track = _currentState?.activeTrack;
    if (track == null) {
      return;
    }
    await playTrack(track);
  }

  /// 设置播放状态，缺少播放计划时先解析当前曲目。
  Future<void> setPlaying(bool playing) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    if (current.playbackPlan == null && playing) {
      // 没有播放计划却按了播放键，就是“继续上次”的手势：先把已保存的曲内位置
      // 交给会话，随后解析计划开流时一并生效。点歌走 playTrack，不受这里影响。
      await _primeResumePosition(current.currentItem?.playableKey);
      await playActiveTrack();
      return;
    }
    _replaceState(current.copyWith(isPlaying: playing));
  }

  /// 切换播放和暂停状态。
  Future<void> togglePlayback() async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    await setPlaying(!current.isPlaying);
  }

  /// 按播放模式播放下一项；清空后的队列不会复活。
  ///
  /// [autoAdvance] 表示曲目自然播完的自动推进：单曲循环档原地重播当前曲目，
  /// 列表循环与随机档回绕到队首，顺序档播到队尾即停（原型 `order` 语义）。
  /// 手动下一首（按钮/媒体键）总是前进一格且同样回绕。
  Future<void> nextTrack({bool autoAdvance = false}) async {
    final current = _currentState;
    if (current == null || current.playbackItems.isEmpty) {
      return;
    }
    final queue = current.playbackItems;
    if (autoAdvance &&
        current.playMode == MusicPlayMode.repeatOne &&
        current.playbackIndex >= 0) {
      await _playItemInQueue(current, queue, current.playbackIndex);
      return;
    }
    if (current.playMode == MusicPlayMode.shuffle && queue.length > 1) {
      if (await _nextShuffledTrack(current, queue)) {
        return;
      }
      // 洗牌序无法重生成（队列已空）：按停播收尾。回写基准取发布时刻的实况，
      // 洗牌推进与队列续页在途时不能拿发起时的快照整份发布。
      _replaceState(_liveOr(current).copyWith(isPlaying: false));
      return;
    }
    final nextIndex = current.playbackIndex + 1;
    if (nextIndex < queue.length) {
      await _playItemInQueue(current, queue, nextIndex);
      return;
    }
    // 队列末端：纯本地曲库来源先续页（F4 优先级：有页续播，无页才回绕）。
    final extendApplicable =
        current.queueSource.isPureLocalLibrary &&
        current.hasMoreTracks &&
        !_libraryFetchingMore;
    if (extendApplicable) {
      final extended = await _extendLibraryQueueIfPossible(current);
      if (!extended) {
        // 续页失败时 _appendLibraryPage 已停播并报错，不能用旧状态覆盖。
        return;
      }
      final latest = _currentState;
      if (latest != null && nextIndex < latest.playbackItems.length) {
        await _playItemInQueue(latest, latest.playbackItems, nextIndex);
        return;
      }
      // 空页（hasMore 陈旧）：落入回绕判定。
    }
    // 队列末端：顺序档（原型 `order`）自动播完即停，不再回绕；
    // 列表循环/随机档与手动手势都回绕队首。
    if (autoAdvance && current.playMode == MusicPlayMode.sequential) {
      _replaceState(_liveOr(current).copyWith(isPlaying: false));
      return;
    }
    await _playItemInQueue(current, queue, 0);
  }

  /// 洗牌推进：消费未播洗牌序；未播序耗尽时先尝试续页，再重开一轮
  /// （随机档与顺序档一样是列表首尾循环语义，不会在队尾停播）。
  Future<bool> _nextShuffledTrack(
    MusicCenterState current,
    List<MusicPlayableItem> queue,
  ) async {
    if (_shuffleUpcoming.isEmpty && !_shuffleRoundConsumed) {
      // 尚未开轮（如恢复场景）：按需生成。
      _startShuffleRound(queue, current.currentItem?.playableKey);
    }
    if (await _consumeShuffleUpcoming(current, queue)) {
      return true;
    }
    if (await _extendLibraryQueueIfPossible(current)) {
      final latest = _currentState;
      if (latest != null) {
        _startShuffleRound(
          latest.playbackItems,
          latest.currentItem?.playableKey,
        );
        return _consumeShuffleUpcoming(latest, latest.playbackItems);
      }
    }
    _startShuffleRound(queue, current.currentItem?.playableKey);
    return _consumeShuffleUpcoming(current, queue);
  }

  /// 依次消费洗牌序，跳过已不在队列中的 key；耗尽即标记本轮结束。
  Future<bool> _consumeShuffleUpcoming(
    MusicCenterState current,
    List<MusicPlayableItem> queue,
  ) async {
    while (_shuffleUpcoming.isNotEmpty) {
      final key = _shuffleUpcoming.removeAt(0);
      final index = queue.indexWhere((item) => item.playableKey == key);
      if (index < 0) {
        continue;
      }
      await _playItemInQueue(current, queue, index);
      if (_shuffleUpcoming.isEmpty) {
        _shuffleRoundConsumed = true;
      }
      return true;
    }
    _shuffleRoundConsumed = true;
    return false;
  }

  /// 以 Fisher-Yates 生成洗牌未播序（排除当前曲）并开启新一轮。
  void _startShuffleRound(List<MusicPlayableItem> queue, String? currentKey) {
    final keys = <String>[
      for (final item in queue)
        if (item.playableKey != currentKey) item.playableKey,
    ];
    for (var i = keys.length - 1; i > 0; i--) {
      final j = random.nextInt(i + 1);
      final swapped = keys[i];
      keys[i] = keys[j];
      keys[j] = swapped;
    }
    _shuffleUpcoming
      ..clear()
      ..addAll(keys);
    _shuffleRoundConsumed = false;
  }

  /// 将 key 从洗牌序与已播历史中剔除（移除/删除/跳过坏曲时调用）。
  void _purgeShuffleKey(String playableKey) {
    _shuffleUpcoming.remove(playableKey);
    _playHistory.remove(playableKey);
  }

  /// 播放切换时维护洗牌序与历史：新曲移出未播序，被替换的当前曲入历史栈。
  void _recordQueueTransitions(
    MusicCenterState current,
    MusicPlayableItem item, {
    required bool pushHistory,
  }) {
    if (_shuffleUpcoming.remove(item.playableKey) && _shuffleUpcoming.isEmpty) {
      _shuffleRoundConsumed = true;
    }
    final previousKey = current.currentItem?.playableKey;
    if (!pushHistory ||
        previousKey == null ||
        previousKey == item.playableKey) {
      return;
    }
    if (_playHistory.isNotEmpty && _playHistory.last == previousKey) {
      return;
    }
    _playHistory.add(previousKey);
    if (_playHistory.length > MusicCenterController._playHistoryLimit) {
      _playHistory.removeAt(0);
    }
  }

  bool _samePlayableKeySet(
    List<MusicPlayableItem> left,
    List<MusicPlayableItem> right,
  ) {
    if (left.length != right.length) {
      return false;
    }
    final keys = left.map((item) => item.playableKey).toSet();
    return right.every((item) => keys.contains(item.playableKey));
  }

  /// 播放上一项：优先沿已播历史回退，历史为空时按线性回退。
  Future<void> previousTrack() async {
    final current = _currentState;
    if (current == null || current.playbackItems.isEmpty) {
      return;
    }
    while (_playHistory.isNotEmpty) {
      final key = _playHistory.removeLast();
      final index = current.playbackItems.indexWhere(
        (item) => item.playableKey == key,
      );
      if (index >= 0) {
        await _playItemInQueue(
          current,
          current.playbackItems,
          index,
          pushHistory: false,
        );
        return;
      }
    }
    final previousIndex = current.playbackIndex - 1;
    // 手动上一首总是回绕：队首回退到队尾。
    final wrappedIndex =
        previousIndex >= 0 ? previousIndex : current.playbackItems.length - 1;
    await _playItemInQueue(
      current,
      current.playbackItems,
      wrappedIndex,
      pushHistory: false,
    );
  }

  /// 应用播放模式：四态互斥，进入随机档时按当前队列开一轮洗牌序，
  /// 离开随机档时丢弃未播序并回到线性队列顺序。
  void setPlayMode(MusicPlayMode playMode) {
    final current = _currentState;
    if (current == null || current.playMode == playMode) {
      return;
    }
    final nextState = current.copyWith(playMode: playMode);
    _replaceState(nextState);
    if (playMode == MusicPlayMode.shuffle) {
      _startShuffleRound(
        nextState.playbackItems,
        nextState.currentItem?.playableKey,
      );
    } else {
      _shuffleUpcoming.clear();
    }
    _queuePersistence.schedule(nextState);
  }

  /// 单按钮轮换播放模式：顺序 → 列表循环 → 随机 → 单曲循环 → 顺序
  /// （对齐原型 `App.tsx` 的 `order → loop → shuffle → one`）。
  void cyclePlayMode() {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final modes = MusicPlayMode.values;
    setPlayMode(modes[(current.playMode.index + 1) % modes.length]);
  }
}

/// 恢复播放队列时按快照来源重建全量队列的读路径。
///
/// 与 `music_playback_queue_commands.dart` 的播放命令相对：这里只负责
/// 「把持久化的窗口快照还原成可继续播放的完整队列」，重建失败一律返回 null，
/// 由调用方降级为窗口快照。
extension MusicCenterQueueRestore on MusicCenterController {
  /// 在首帧之后补齐恢复队列的完整来源。
  ///
  /// 首帧只带窗口快照（最多 100 条），补齐把「播放自某歌单/曲库」的真实全量队列接回来。
  /// 回填是整队替换，期间用户换了队列或曲目就丢弃结果，不能打断正在听的内容。
  Future<void> _completePendingQueueRebuild() async {
    final intent = _pendingQueueRebuild;
    _pendingQueueRebuild = null;
    if (intent == null || _controllerDisposed) {
      return;
    }
    final generation = ++_queueRebuildGeneration;
    // 等 `build()` 的返回值落地后再写状态，否则会用尚无数据的快照覆盖首帧。
    for (var attempt = 0; attempt < 5 && _currentState == null; attempt++) {
      await Future<void>.delayed(Duration.zero);
    }
    final baseline = _currentState;
    if (baseline == null ||
        _controllerDisposed ||
        generation != _queueRebuildGeneration) {
      return;
    }
    final windowLength = baseline.playbackItems.length;
    final playGeneration = _playRequestGeneration;
    final rebuilt = await _rebuildQueueFromSource(
      intent.source,
      intent.currentKey,
      baseline.tracks,
    );
    if (rebuilt == null ||
        _controllerDisposed ||
        generation != _queueRebuildGeneration) {
      return;
    }
    final latest = _currentState;
    if (latest == null ||
        latest.queueSource.identityKey != intent.source.identityKey ||
        // 播放请求或队列内容变过（插播、删除、切歌）就丢弃回填：整队替换会打断听歌。
        _playRequestGeneration != playGeneration ||
        latest.playbackItems.length != windowLength) {
      return;
    }
    if (latest.playMode == MusicPlayMode.shuffle) {
      // 洗牌序按全量队列重开一轮，与同步重建时的行为一致。
      _startShuffleRound(rebuilt.items, latest.currentItem?.playableKey);
    }
    if (rebuilt.nextPage != null) {
      _libraryNextPage = rebuilt.nextPage;
    }
    _replaceState(
      latest.copyWith(
        tracks:
            rebuilt.tracks != null
                ? List<MusicTrack>.unmodifiable(rebuilt.tracks!)
                : latest.tracks,
        hasMoreTracks: rebuilt.hasMore ?? latest.hasMoreTracks,
        playbackItems: List<MusicPlayableItem>.unmodifiable(rebuilt.items),
        playbackIndex: rebuilt.index,
        // 首帧可能用最近播放兜底过 currentItem，这里必须跟随重建结果纠正，
        // 否则队列指向全量而当前曲还是另一首。
        currentItem: rebuilt.items[rebuilt.index],
        queueSource: rebuilt.source,
      ),
    );
    // 来源列表是摘要投影，重建后的当前曲缺歌词，与起播/恢复路径对齐补拉一次。
    final rebuiltCurrent = rebuilt.items[rebuilt.index];
    if (rebuiltCurrent.track.lyricsRaw?.isNotEmpty != true) {
      if (rebuiltCurrent.ref is OnlineMusicRef) {
        unawaited(_loadOnlineLyrics(rebuiltCurrent, _playRequestGeneration));
      } else if (rebuiltCurrent.ref is LocalMusicRef) {
        unawaited(_loadLocalLyrics(rebuiltCurrent, _playRequestGeneration));
      }
    }
  }

  /// 按快照来源重建全量队列；来源不可重建或未命中当前曲时返回 null（降级窗口快照）。
  Future<_QueueSourceRebuild?> _rebuildQueueFromSource(
    MusicQueueSource source,
    String currentKey,
    List<MusicTrack> loadedTracks,
  ) async {
    try {
      switch (source.kind) {
        case MusicQueueSourceKind.playlist:
        case MusicQueueSourceKind.album:
        case MusicQueueSourceKind.artist:
          final tracks = await _fetchSourceTracks(source);
          if (tracks == null) {
            return null;
          }
          return _rebuildFromTrackList(tracks, source, currentKey);
        case MusicQueueSourceKind.library:
          if (source.isPureLocalLibrary) {
            return await _rebuildLibraryQueue(currentKey);
          }
          // 喜欢列表分页化后快照只含已加载页；队列重建必须持有完整列表，
          // 走整表单飞加载（与歌单整队一致），失败时由方法内部回退已加载页。
          final likedItems = <MusicPlayableItem>[
            for (final platform in (source.platforms ?? const <String>[]).where(
              (item) => item != 'local',
            ))
              ...(await _loadAllLikedTracks(
                platform,
              )).map(MusicPlayableItem.online),
          ];
          if (likedItems.isEmpty) {
            return null;
          }
          final includeLocal = source.platforms?.contains('local') ?? false;
          final mergedItems = <MusicPlayableItem>[
            if (includeLocal) ...loadedTracks.map(MusicPlayableItem.local),
            ...likedItems,
          ];
          final index = mergedItems.indexWhere(
            (item) => item.playableKey == currentKey,
          );
          if (index < 0) {
            return null;
          }
          return _QueueSourceRebuild(
            items: mergedItems,
            index: index,
            source: source,
          );
        case MusicQueueSourceKind.transient:
          return null;
      }
    } on Exception {
      return null;
    }
  }

  Future<List<MusicTrack>?> _fetchSourceTracks(MusicQueueSource source) async {
    final id = source.id;
    if (id == null) {
      return null;
    }
    return switch (source.kind) {
      MusicQueueSourceKind.playlist => fetchAllPlaylistTracks(_api, id),
      MusicQueueSourceKind.album => fetchAllAlbumTracks(_api, id),
      MusicQueueSourceKind.artist => fetchAllArtistTracks(_api, id),
      _ => null,
    };
  }

  _QueueSourceRebuild? _rebuildFromTrackList(
    List<MusicTrack> tracks,
    MusicQueueSource source,
    String currentKey,
  ) {
    if (tracks.isEmpty) {
      return null;
    }
    final items = tracks.map(MusicPlayableItem.local).toList();
    final index = items.indexWhere((item) => item.playableKey == currentKey);
    if (index < 0) {
      return null;
    }
    return _QueueSourceRebuild(items: items, index: index, source: source);
  }

  /// 顺序取页重建纯本地曲库队列，直到命中当前曲或曲库取尽。
  Future<_QueueSourceRebuild?> _rebuildLibraryQueue(String currentKey) async {
    final items = <MusicPlayableItem>[];
    final tracks = <MusicTrack>[];
    final seenKeys = <String>{};
    var hasMore = false;
    int? hitIndex;
    for (var page = 0; page < _libraryPageLimit; page++) {
      final result = await _api.tracks(
        page: page,
        size: MusicCenterController.musicLibraryPageSize,
      );
      hasMore = result.hasMore;
      for (final track in result.items) {
        if (seenKeys.add('local:${track.id}')) {
          tracks.add(track);
          items.add(MusicPlayableItem.local(track));
          if (hitIndex == null && 'local:${track.id}' == currentKey) {
            hitIndex = items.length - 1;
          }
        }
      }
      if (hitIndex != null || !hasMore) {
        break;
      }
    }
    if (hitIndex == null) {
      return null;
    }
    return _QueueSourceRebuild(
      items: items,
      index: hitIndex,
      source: MusicQueueSource.localLibrary(),
      tracks: tracks,
      hasMore: hasMore,
      nextPage:
          hasMore
              ? (tracks.length / MusicCenterController.musicLibraryPageSize)
                  .ceil()
              : null,
    );
  }
}

/// 首帧之后待补齐的队列来源意图。
class _QueueRebuildIntent {
  const _QueueRebuildIntent({required this.source, required this.currentKey});

  final MusicQueueSource source;
  final String currentKey;
}

/// 按来源重建队列的结果载体。
class _QueueSourceRebuild {
  const _QueueSourceRebuild({
    required this.items,
    required this.index,
    required this.source,
    this.tracks,
    this.hasMore,
    this.nextPage,
  });

  final List<MusicPlayableItem> items;
  final int index;
  final MusicQueueSource source;
  final List<MusicTrack>? tracks;
  final bool? hasMore;

  /// library 重建后的续页游标（仍有更多页时非空）。
  final int? nextPage;
}

/// 纯本地曲库重建的最大取页数。
const int _libraryPageLimit = 20;

extension MusicQueuePersistenceActions on MusicCenterController {
  Future<void> flushPlaybackQueue() {
    return _queuePersistence.flush();
  }
}

extension _MusicQueueRestore on MusicCenterController {
  /// 从持久化快照恢复队列。
  ///
  /// 这里**不**按"平台是否已连接"过滤在线曲目：`platformInfo` 在"未连接"与"请求失败"
  /// 两种情况下都返回 null，按它过滤会在瞬时故障时静默丢弃用户队列。平台断开后的清理
  /// 由注销流程的确定性剔除 + 远端回写完成（远端较新时本地会整体采用远端快照），
  /// 多端场景同样覆盖。
  ///
  /// [libraryLoadedCompletely] 表示已加载的曲目就是全量曲库。只有此时"本地项找不到曲目"
  /// 才能判定为曲目已被删除；曲库还在分页阶段时，未命中只是尚未取到，剪掉会让每次重启
  /// 丢掉首页之后的整段队列，保留后由后续页投影补齐。
  List<MusicPlayableItem> _restorePlaybackQueue(
    MusicPlaybackQueueSnapshot snapshot,
    List<MusicTrack> tracks, {
    required bool libraryLoadedCompletely,
  }) {
    final restored = <MusicPlayableItem>[];
    final keys = <String>{};
    for (final item in snapshot.items) {
      MusicPlayableItem? resolved;
      switch (item.ref) {
        case LocalMusicRef(:final trackId):
          final track = _findTrack(tracks, trackId);
          resolved =
              track != null
                  ? MusicPlayableItem.local(track)
                  : (libraryLoadedCompletely ? null : item);
        case OnlineMusicRef():
          resolved = item;
      }
      if (resolved != null && keys.add(resolved.playableKey)) {
        restored.add(resolved);
      }
    }
    return restored;
  }
}

class _MusicQueuePersistenceCoordinator {
  _MusicQueuePersistenceCoordinator({
    required this.api,
    required this.store,
    required this.ownerId,
    required this.onRemoteFailure,
    required this.onRemoteSuccess,
  });

  static const int _cacheLimit = 100;
  static const List<Duration> _retryDelays = <Duration>[
    Duration(milliseconds: 120),
    Duration(milliseconds: 360),
  ];

  final MusicApi api;
  final MusicPlaybackQueueStore store;
  final String? ownerId;
  final ValueChanged<Object> onRemoteFailure;
  final VoidCallback onRemoteSuccess;

  Timer? _timer;
  MusicPlaybackQueueSnapshot? _pendingSnapshot;
  MusicPlaybackQueueSnapshot? _latestSnapshot;
  Future<void>? _persistFuture;
  bool _disposed = false;
  bool restoreRequiresRemoteSync = false;

  Future<MusicPlaybackQueueSnapshot> load() async {
    restoreRequiresRemoteSync = false;
    final currentOwnerId = ownerId;
    if (currentOwnerId == null) {
      return const MusicPlaybackQueueSnapshot();
    }
    MusicPlaybackQueueSnapshot? remote;
    try {
      remote = await api.playbackQueue();
    } on Exception catch (error) {
      _logFailure('读取远端播放队列失败', error);
    }
    MusicPlaybackQueueSnapshot? local;
    try {
      local = await store.load(currentOwnerId);
    } on Exception catch (error) {
      _logFailure('读取本地播放队列失败', error);
    }
    if (local == null) {
      final resolved = remote ?? const MusicPlaybackQueueSnapshot();
      if (remote != null) {
        unawaited(_saveLocal(currentOwnerId, remote));
      }
      return resolved;
    }
    if (remote == null || _isLocalNewer(local, remote)) {
      restoreRequiresRemoteSync = true;
      return local;
    }
    unawaited(_saveLocal(currentOwnerId, remote));
    return remote;
  }

  void schedule(
    MusicCenterState current, {
    Duration delay = const Duration(milliseconds: 160),
  }) {
    _timer?.cancel();
    final queue = current.playbackItems;
    final limit = min(_cacheLimit, queue.length);
    final preferredStart = current.playbackIndex - limit ~/ 2;
    final maxStart = max(0, queue.length - limit);
    final start = preferredStart.clamp(0, maxStart).toInt();
    final items = queue.sublist(start, start + limit);
    final currentIndex =
        current.playbackIndex < 0 || items.isEmpty
            ? -1
            : (current.playbackIndex - start)
                .clamp(0, items.length - 1)
                .toInt();
    final (repeatMode, shuffleEnabled) = _playModeToSnapshotFields(
      current.playMode,
    );
    final snapshot = MusicPlaybackQueueSnapshot(
      items: List<MusicPlayableItem>.unmodifiable(items),
      currentIndex: currentIndex,
      repeatMode: repeatMode,
      shuffleEnabled: shuffleEnabled,
      source: current.queueSource,
      truncated: queue.length > _cacheLimit,
      // 未同步脏标志：updatedAt 留空，仅在远端保存成功回显后写入服务端时间戳。
    );
    _latestSnapshot = snapshot;
    _pendingSnapshot = snapshot;
    final currentOwnerId = ownerId;
    if (currentOwnerId == null) {
      _pendingSnapshot = null;
      return;
    }
    unawaited(_saveLocal(currentOwnerId, snapshot));
    _timer = Timer(delay, () {
      unawaited(_flushPending());
    });
  }

  Future<void> flush() async {
    _timer?.cancel();
    final snapshot = _latestSnapshot;
    final currentOwnerId = ownerId;
    if (currentOwnerId == null) {
      _pendingSnapshot = null;
      return;
    }
    if (snapshot != null) {
      _pendingSnapshot = snapshot;
      await _saveLocal(currentOwnerId, snapshot);
    }
    await _flushPending();
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _timer?.cancel();
    final snapshot = _latestSnapshot;
    if (snapshot == null) {
      return;
    }
    final currentOwnerId = ownerId;
    if (currentOwnerId == null) {
      return;
    }
    unawaited(_saveLocal(currentOwnerId, snapshot));
    unawaited(_persistOnDispose(snapshot));
  }

  Future<void> _flushPending() async {
    while (!_disposed) {
      final active = _persistFuture;
      if (active != null) {
        await active;
        continue;
      }
      final snapshot = _pendingSnapshot;
      if (snapshot == null) {
        return;
      }
      _pendingSnapshot = null;
      final operation = _persist(snapshot);
      _persistFuture = operation;
      try {
        await operation;
      } finally {
        if (identical(_persistFuture, operation)) {
          _persistFuture = null;
        }
      }
    }
  }

  Future<void> _persist(MusicPlaybackQueueSnapshot snapshot) async {
    if (!api.apiClient.hasPermission(activityWritePermission)) {
      // 无能力时只保留本地快照，不触远端、不触发远端成功回调，
      // 避免把"跳过"伪装成"远端保存成功"后覆盖本地队列状态。
      final owner = ownerId;
      if (_disposed || owner == null) {
        return;
      }
      if (identical(_latestSnapshot, snapshot)) {
        await _saveLocal(owner, snapshot);
      }
      return;
    }
    final (response, error) = await _saveRemoteWithRetry(snapshot);
    if (_disposed) {
      return;
    }
    if (error == null) {
      // 仅当保存的仍是最新快照时，整体采用服务端规范化结果（时间戳＋过滤后的条目）；
      // 保存期间又有新变更入列时，该快照会有自己的保存回程，不在此覆盖。
      final owner = ownerId;
      if (response != null &&
          owner != null &&
          identical(_latestSnapshot, snapshot)) {
        if (response.items.length < snapshot.items.length && kDebugMode) {
          _logFailure(
            '服务端过滤播放键 ${snapshot.items.length - response.items.length} 条',
            'snapshot=${snapshot.items.length}',
          );
        }
        _latestSnapshot = response;
        unawaited(_saveLocal(owner, response));
      }
      onRemoteSuccess();
    } else {
      onRemoteFailure(error);
    }
  }

  Future<void> _persistOnDispose(MusicPlaybackQueueSnapshot snapshot) async {
    final (_, error) = await _saveRemoteWithRetry(snapshot);
    if (error != null) {
      _logFailure('退出前同步播放队列失败', error);
    }
  }

  /// 单次远端保存（含重试），成功返回服务端规范化快照，失败返回最后一次错误。
  Future<(MusicPlaybackQueueSnapshot?, Object?)> _saveRemoteWithRetry(
    MusicPlaybackQueueSnapshot snapshot,
  ) async {
    Object? lastError;
    for (var attempt = 0; attempt <= _retryDelays.length; attempt++) {
      try {
        final response = await api.savePlaybackQueue(snapshot);
        return (response, null);
      } on Exception catch (error) {
        lastError = error;
        if (attempt < _retryDelays.length) {
          await Future<void>.delayed(_retryDelays[attempt]);
        }
      }
    }
    return (null, lastError);
  }

  Future<void> _saveLocal(
    String currentOwnerId,
    MusicPlaybackQueueSnapshot snapshot,
  ) async {
    try {
      await store.save(currentOwnerId, snapshot);
    } on Exception catch (error) {
      _logFailure('写入本地播放队列失败', error);
    }
  }

  bool _isLocalNewer(
    MusicPlaybackQueueSnapshot local,
    MusicPlaybackQueueSnapshot remote,
  ) {
    final localUpdatedAt = local.updatedAt;
    final remoteUpdatedAt = remote.updatedAt;
    if (localUpdatedAt == null) {
      // 本地时间戳留空即含未同步变更（schedule 落盘形态），无论条目多少判本地新，
      // 与客户端时钟无关；弃用设备残留未同步变更胜过他端较新已同步变更为既定取舍。
      return true;
    }
    if (remoteUpdatedAt == null) {
      return true;
    }
    return localUpdatedAt.isAfter(remoteUpdatedAt);
  }

  void _logFailure(String message, Object error) {
    if (kDebugMode) {
      devLog('[MusicQueue] $message: $error');
    }
  }
}

/// 播放请求内部流程：入队播放、失败跳过、最近项提升与在线歌词补齐。
extension MusicPlaybackHelpers on MusicCenterController {
  Future<void> _playItemInQueue(
    MusicCenterState current,
    List<MusicPlayableItem> queue,
    int index, {
    bool pushHistory = true,
    MusicQueueSource? source,
  }) async {
    if (queue.isEmpty || index < 0 || index >= queue.length) {
      return;
    }
    final generation = ++_playRequestGeneration;
    final item = queue[index];
    _recordQueueTransitions(current, item, pushHistory: pushHistory);
    if (source != null &&
        source.isPureLocalLibrary &&
        source.identityKey != current.queueSource.identityKey) {
      // 绑定新的纯本地曲库来源：重置续页游标。
      _libraryNextPage = null;
    }
    // 基准取发布时刻的实况：`current` 由调用方透传，可能是更早之前抓的快照，
    // 整份发布会抹掉期间的分页与队列写入。播放字段本身仍按本次传入的队列与下标落定。
    final pendingState = _liveOr(current).copyWith(
      currentItem: item,
      clearPlaybackPlan: true,
      isPlaying: true,
      playbackItems: queue,
      playbackIndex: index,
      queueSource: source,
    );
    _replaceState(pendingState);
    _queuePersistence.schedule(pendingState);
    if (item.ref is OnlineMusicRef) {
      unawaited(_loadOnlineLyrics(item, generation));
    } else if (item.ref is LocalMusicRef &&
        item.track.lyricsRaw?.isNotEmpty != true) {
      unawaited(_loadLocalLyrics(item, generation));
    }
    MusicPlaybackPlan plan;
    try {
      plan = await _playbackResolver.resolve(item);
    } on Object catch (error) {
      if (generation != _playRequestGeneration) {
        return;
      }
      final latest = _currentState;
      if (_isUnavailableResource(error)) {
        await _skipUnavailableQueueItem(
          latest ?? pendingState,
          queue,
          index,
          item,
          error,
        );
        return;
      }
      if (latest?.currentItem?.playableKey == item.playableKey) {
        _replaceState(
          latest!.copyWith(
            isPlaying: false,
            errorMessage: userFacingErrorText(error),
          ),
        );
      }
      return;
    }
    if (generation != _playRequestGeneration) {
      return;
    }
    final latest = _currentState;
    if (latest == null || latest.currentItem?.playableKey != item.playableKey) {
      // 解析完成前队列上下文已被替换：不再写计划/历史，避免旧请求污染新曲。
      return;
    }
    // 解析期间队列可能已被 reorder/remove 改变，回写索引按 key 重定位而非沿用旧几何。
    final resolvedIndex = latest.playbackItems.indexWhere(
      (candidate) => candidate.playableKey == item.playableKey,
    );
    _replaceState(
      latest.copyWith(
        playbackPlan: plan,
        isPlaying: true,
        playbackIndex:
            resolvedIndex >= 0 ? resolvedIndex : latest.playbackIndex,
      ),
    );
    _promoteRecentItem(item);
    // 历史写入与起播同拍完成，避免调用方在 await playTrack 后立刻读到未落库的历史。
    await _recordPlayableHistory(item);
    final nextIndex = index + 1;
    if (nextIndex < queue.length && queue[nextIndex].ref is OnlineMusicRef) {
      unawaited(_playbackResolver.prefetch(queue[nextIndex]));
    }
  }

  Future<void> _skipUnavailableQueueItem(
    MusicCenterState current,
    List<MusicPlayableItem> queue,
    int failedIndex,
    MusicPlayableItem failedItem,
    Object error,
  ) async {
    final remaining = <MusicPlayableItem>[
      for (final item in queue)
        if (item.playableKey != failedItem.playableKey) item,
    ];
    if (remaining.isNotEmpty) {
      final nextIndex = failedIndex.clamp(0, remaining.length - 1).toInt();
      await _playItemInQueue(
        current.copyWith(
          playbackItems: remaining,
          playbackIndex: nextIndex,
          isPlaying: false,
        ),
        remaining,
        nextIndex,
      );
      _purgeShuffleKey(failedItem.playableKey);
      return;
    }
    final fallback = _resolveLocalFallback(
      recentItems: current.recentItems,
      lastPlayed: null,
      tracks: current.tracks,
      excludedKeys: {failedItem.playableKey},
    );
    if (fallback != null && fallback.playableKey != failedItem.playableKey) {
      await _playItemInQueue(current, <MusicPlayableItem>[fallback], 0);
      _purgeShuffleKey(failedItem.playableKey);
      return;
    }
    final failedState = current.copyWith(
      playbackItems: const <MusicPlayableItem>[],
      playbackIndex: -1,
      isPlaying: false,
      errorMessage: userFacingErrorText(error),
    );
    _replaceState(failedState);
    _queuePersistence.schedule(failedState);
  }

  void _promoteRecentItem(MusicPlayableItem item) {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final recentItems = <MusicPlayableItem>[
      item,
      ...current.recentItems.where(
        (candidate) => candidate.playableKey != item.playableKey,
      ),
    ].take(50).toList(growable: false);
    _replaceState(current.copyWith(recentItems: recentItems));
  }

  Future<void> _recordPlayableHistory(MusicPlayableItem item) async {
    if (!_canManageOwnActivity) {
      return;
    }
    try {
      final historyId = await _api.recordPlayableHistory(
        playableKey: item.playableKey,
        title: item.track.title,
        artistName: item.track.artistName,
        albumTitle: item.track.albumTitle,
        coverUrl: item.track.coverUrl ?? '',
        durationSeconds: item.track.durationSeconds,
      );
      if (historyId != null) {
        await attachListeningHistoryToPlaybackSession(
          historyId,
          item.playableKey,
        );
      }
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('[MusicHistory] 记录播放历史失败: ${error.runtimeType}');
      }
    }
  }

  Future<void> _loadOnlineLyrics(MusicPlayableItem item, int generation) async {
    final ref = item.ref;
    if (ref is! OnlineMusicRef || item.track.lyricsRaw?.isNotEmpty == true) {
      return;
    }
    try {
      final result = await _api.platformTrackLyrics(
        ref.platform.apiValue,
        ref.songId,
      );
      if (result == null || generation != _playRequestGeneration) {
        return;
      }
      final current = _currentState;
      if (current?.currentItem?.playableKey != item.playableKey) {
        return;
      }
      // 原文、译文与逐字三轨保存：译文为空时行级 translation 全部为 null，
      // 逐字为空时词级 words 全部为空，渲染层退回行级显示。
      final updatedItem = item.copyWith(
        lyricsLoadFailed: false,
        track: item.track.copyWith(
          lyricsRaw: result.lyrics,
          lyricsTranslation: result.translation,
          lyricsWords: result.words,
        ),
      );
      _replaceState(
        current!.copyWith(
          currentItem: updatedItem,
          playbackItems: current.playbackItems
              .map(
                (candidate) =>
                    candidate.playableKey == item.playableKey
                        ? updatedItem
                        : candidate,
              )
              .toList(growable: false),
          recentItems: current.recentItems
              .map(
                (candidate) =>
                    candidate.playableKey == item.playableKey
                        ? updatedItem
                        : candidate,
              )
              .toList(growable: false),
        ),
      );
    } on Object catch (error) {
      // 歌词补拉失败要让用户看见：写入 errorMessage 由中心页 SnackBar 展示。
      if (generation == _playRequestGeneration) {
        _reportLyricsLoadFailure(error, item.playableKey);
      }
    }
  }

  /// 列表投影不带歌词，本地曲起播或恢复后按 trackId 补拉完整曲目。
  Future<void> _loadLocalLyrics(MusicPlayableItem item, int generation) async {
    final ref = item.ref;
    if (ref is! LocalMusicRef || item.track.lyricsRaw?.isNotEmpty == true) {
      return;
    }
    try {
      final detail = await _api.trackDetail(ref.trackId);
      if (generation != _playRequestGeneration) {
        return;
      }
      final current = _currentState;
      if (current == null) {
        return;
      }
      final stillNeeded = [current.currentItem, ...current.playbackItems].any(
        (candidate) =>
            candidate != null &&
            candidate.playableKey == item.playableKey &&
            candidate.track.lyricsRaw?.isNotEmpty != true,
      );
      if (!stillNeeded) {
        return;
      }
      _mergeTrackDetail(detail, playableKey: item.playableKey);
    } on Object catch (error) {
      if (generation == _playRequestGeneration) {
        _reportLyricsLoadFailure(error, item.playableKey);
      }
    }
  }

  /// 把完整曲目投影合并回曲库列表与播放队列（列表投影不带歌词）。
  void _mergeTrackDetail(MusicTrack detail, {String? playableKey}) {
    final current = _currentState;
    if (current == null) {
      return;
    }
    final key = playableKey ?? 'local:${detail.id}';
    final updatedItem = MusicPlayableItem.local(detail);
    MusicPlayableItem patch(MusicPlayableItem candidate) =>
        candidate.playableKey == key ? updatedItem : candidate;
    _replaceState(
      current.copyWith(
        currentItem:
            current.currentItem?.playableKey == key
                ? updatedItem
                : current.currentItem,
        playbackItems: current.playbackItems.map(patch).toList(growable: false),
        tracks: current.tracks
            .map((track) => track.id == detail.id ? detail : track)
            .toList(growable: false),
        recentItems: current.recentItems.map(patch).toList(growable: false),
      ),
    );
  }

  /// 歌词补拉失败：写入 `errorMessage` 让中心页 SnackBar 立即反馈，
  /// 并按 [failedKey] 给对应队列项打上 [MusicPlayableItem.lyricsLoadFailed]。
  void _reportLyricsLoadFailure(Object error, String failedKey) {
    if (kDebugMode) {
      devLog('[MusicLyrics] 加载失败: $error');
    }
    // 写内部错误码会把 'MUSIC_LYRICS_LOAD_FAILED' 原样弹给用户，必须走本地化文案。
    _setError(UserFacingErrorLocale.resolve().musicLyricsLoadFailed);
    final current = _currentState;
    if (current == null) {
      return;
    }
    var changed = false;
    MusicPlayableItem markFailed(MusicPlayableItem candidate) {
      if (candidate.playableKey != failedKey || candidate.lyricsLoadFailed) {
        return candidate;
      }
      changed = true;
      return candidate.copyWith(lyricsLoadFailed: true);
    }

    final nextCurrent =
        current.currentItem == null ? null : markFailed(current.currentItem!);
    final nextPlaybackItems = current.playbackItems
        .map(markFailed)
        .toList(growable: false);
    if (!changed) {
      return;
    }
    _replaceState(
      current.copyWith(
        currentItem: nextCurrent,
        playbackItems: nextPlaybackItems,
      ),
    );
  }

  MusicPlayableItem _itemForTrack(MusicCenterState state, MusicTrack track) {
    final currentItem = state.currentItem;
    if (currentItem?.track.id == track.id) {
      return currentItem!;
    }
    for (final item in state.playbackItems) {
      if (item.track.id == track.id) {
        return item;
      }
    }
    return MusicPlayableItem.local(track);
  }

  /// 解析曲目所在的播放队列与来源（playTrack 路径的上下文物化）。
  (List<MusicPlayableItem>, MusicQueueSource) _resolveQueueContext(
    MusicCenterState state,
    MusicPlayableItem item,
  ) {
    if (item.ref is OnlineMusicRef) {
      if (state.playbackItems.any(
        (candidate) => candidate.playableKey == item.playableKey,
      )) {
        return (state.playbackItems, state.queueSource);
      }
      return (<MusicPlayableItem>[item], MusicQueueSource.transient);
    }
    // 详情页使用对应列表与来源。
    if (state.section == MusicSection.playlistDetail &&
        state.selectedPlaylist != null &&
        state.selectedPlaylistTracks.any(
          (track) => track.id == item.track.id,
        )) {
      return (
        state.selectedPlaylistTracks.map(MusicPlayableItem.local).toList(),
        MusicQueueSource(
          kind: MusicQueueSourceKind.playlist,
          id: state.selectedPlaylist!.id,
          title: state.selectedPlaylist!.name,
        ),
      );
    }
    if (state.section == MusicSection.albumDetail &&
        state.selectedAlbum != null &&
        state.selectedAlbumTracks.any((track) => track.id == item.track.id)) {
      return (
        state.selectedAlbumTracks.map(MusicPlayableItem.local).toList(),
        MusicQueueSource(
          kind: MusicQueueSourceKind.album,
          id: state.selectedAlbum!.id,
          title: state.selectedAlbum!.title,
        ),
      );
    }
    if (state.section == MusicSection.artistDetail &&
        state.selectedArtist != null &&
        state.selectedArtistTracks.any((track) => track.id == item.track.id)) {
      return (
        state.selectedArtistTracks.map(MusicPlayableItem.local).toList(),
        MusicQueueSource(
          kind: MusicQueueSourceKind.artist,
          id: state.selectedArtist!.id,
          title: state.selectedArtist!.name,
        ),
      );
    }
    if (state.tracks.any((track) => track.id == item.track.id)) {
      return (
        state.tracks.map(MusicPlayableItem.local).toList(),
        MusicQueueSource.localLibrary(),
      );
    }
    return (<MusicPlayableItem>[item], MusicQueueSource.transient);
  }

  /// 播放在线曲目。
  Future<void> playOnlineTrack(OnlineTrack track) async {
    final current = _currentState;
    if (current == null) {
      return;
    }
    try {
      final item = MusicPlayableItem.online(track);
      await _playItemInQueue(
        current,
        <MusicPlayableItem>[item],
        0,
        source: MusicQueueSource.transient,
      );
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
    }
  }
}
