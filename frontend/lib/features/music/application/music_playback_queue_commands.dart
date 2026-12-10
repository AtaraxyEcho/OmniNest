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
