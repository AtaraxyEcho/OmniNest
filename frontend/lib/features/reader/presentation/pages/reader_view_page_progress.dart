part of 'reader_view_page.dart';

/// 阅读会话计时状态（从 State 主文件拆出，按职责独立并守住源码行数棘轮）。
mixin _ReaderViewPageSessionClock on ConsumerState<ReaderViewPage> {
  // 进入阅读页即计时：late final 会在首次读取（dispose）时才求值，
  // 导致会话时长恒为 0，统计永不入队。
  final DateTime _sessionStart = DateTime.now();

  // 前台活跃阅读时长：切后台/窗口隐藏的挂机时间不计入阅读统计。
  DateTime _lastResumedAt = DateTime.now();
  Duration _accumulatedActive = Duration.zero;
  bool _lifecycleReading = true;

  /// 15s 阅读心跳（对齐原型 `Reader.tsx:182` 的 `setInterval(…, 15000)`）。
  ///
  /// 只在页面可见时计时；已上报的秒数走 [_reportedSeconds]，退出时只冲刷
  /// 尚未上报的余量，避免"心跳 + 退出"把同一段时间记两遍。
  Timer? heartbeatTimer;
  int reportedSeconds = 0;

  /// 心跳分片序号：给每片一个独立幂等键，重放时按 clientSessionId 去重。
  int _heartbeatSegment = 0;

  /// 每次心跳的结算粒度：原型一次记 0.25 分钟（15 秒）。
  static const Duration readerHeartbeatInterval = Duration(seconds: 15);
}

/// 阅读心跳：把前台活跃时长按固定节拍切片上报。
///
/// 对齐原型 `Reader.tsx:182` 的 `setInterval(() => addReadingMinutes(0.25), 15000)`
/// —— 长会话不必等到退出才入账，中途崩溃也只丢最后一片。
extension _ReaderViewPageHeartbeat on _ReaderViewPageState {
  /// 启动 15s 心跳；重复调用会先取消旧定时器，避免切前后台后叠加多份。
  void _startReadingHeartbeat() {
    heartbeatTimer?.cancel();
    heartbeatTimer = Timer.periodic(
      _ReaderViewPageSessionClock.readerHeartbeatInterval,
      (_) => _flushReadingHeartbeat(),
    );
  }

  /// 结算一次心跳：只上报自上次结算以来新增的前台活跃秒数。
  ///
  /// 后台/暂停态直接跳过——挂机时间不该算成阅读时长。
  void _flushReadingHeartbeat() {
    if (!mounted || !_lifecycleReading) {
      return;
    }
    final elapsed = _activeReadingDuration.inSeconds;
    final delta = elapsed - reportedSeconds;
    // 不足一秒的余量留到下一次心跳，避免高频空写。
    if (delta < 1) {
      return;
    }
    reportedSeconds = elapsed;
    ReaderSessionRecorder.recordHeartbeat(
      itemId: widget.itemId,
      sessionStart: _sessionStart,
      segmentIndex: _heartbeatSegment++,
      segmentReading: Duration(seconds: delta),
    );
  }
}

/// 全书进度重算、回声判定与退出时强制上报。
extension _ReaderViewPageProgress on _ReaderViewPageState {
  /// 防抖重算全书进度（O 章节），滚动期间最多每 200ms 一次。
  void _scheduleBookProgressRecompute() {
    if (_bookProgressRecomputeTimer != null) {
      return;
    }
    final input = _scrollProgressNotifier.value;
    if ((input - _lastBookProgressInput).abs() < 0.0005) {
      return;
    }
    _bookProgressRecomputeTimer = Timer(const Duration(milliseconds: 200), () {
      _bookProgressRecomputeTimer = null;
      if (!mounted) {
        return;
      }
      // 切章/加载期间 tracker 仍是旧章偏移，此时重算会得到错误中间值；
      // 挂起重算，待加载完成后由 refreshBookProgressNow 一次到位。
      if (_isSwitchingChapter || _isLoadingChapter) {
        return;
      }
      _lastBookProgressInput = _scrollProgressNotifier.value;
      _bookProgressNotifier.value = _bookProgress;
    });
  }

  /// 判断服务端回灌的进度快照是否为本机刚保存的自身回声。
  ///
  /// 本机保存→服务端落库→详情 provider 刷新会产生一条与本地快照内容相同、
  /// 时间戳略新的记录；不跳过就会把刚保存的位置重新施加回 UI，表现为每次
  /// 滚动/点击后内容回跳"刷新"。
  ///
  /// 判据只看内容与章节归属，不比时间：连续滚动时上一条上报的刷新回包可能
  /// 晚于新快照数秒，而跨端时钟偏差会让"服务端时间不早于本机保存 + 30 秒"
  /// 恒为假——两种情况下本机回声都会被当成远端新进度重放。
  bool _isOwnProgressEcho(ReaderProgressSnapshot snapshot) {
    if (_recentOwnSaves.isEmpty) {
      return false;
    }
    return _recentOwnSaves.any(
      (own) =>
          own.chapterId == snapshot.chapterId &&
          (own.charOffset - snapshot.charOffset).abs() <=
              progressEchoCharTolerance &&
          ((own.bookProgress ?? 0) - (snapshot.bookProgress ?? 0)).abs() <=
              0.002,
    );
  }

  /// 退出阅读器时把当前记账强制上报服务端。
  ///
  /// 书级续读指针以服务端为准，常规上报按节流窗口执行：跳章后未再
  /// 产生滚动/翻页就退出时，指针仍停在跳章前的章节，下次打开会回退
  /// 到旧章。退出是强一致节点，必须在页面仍在树内（ref 可用）时发出
  /// 强制上报，并交给调用方在上报结束后再失效详情页。
  Future<void> _syncProgressOnExit() {
    final snapshot = buildProgressSnapshot();
    if (snapshot == null) {
      return Future<void>.value();
    }
    final bookProgress = snapshot.bookProgress;
    if (bookProgress == null) {
      // 全书口径未知：上报会写入误导性百分比，本地记账已经落盘。
      return Future<void>.value();
    }
    noteOwnProgressSave(snapshot);
    return _progressSync.sync(
      itemId: widget.itemId,
      charOffset: snapshot.charOffset,
      progressPercent: bookProgress,
      readingMode: snapshot.mode,
      chapterId: snapshot.chapterId,
      manifestVersion: snapshot.manifestVersion,
      clientUpdatedAt: snapshot.updatedAt,
    );
  }

  /// 当前章节标题，用于加载遮罩显示。
  String get _currentChapterTitle {
    // 优先从已加载的章节内容获取
    if (_cachedContent?.title.isNotEmpty == true) return _cachedContent!.title;
    // 从 contentLoader 获取
    final data = _contentLoader?.getByChapterId(_currentChapterId);
    if (data != null) return data.content.title;
    // 从章节列表获取
    final chapters = _contentLoader?.allChapters ?? [];
    final idx = chapters.indexWhere((c) => c.id == _currentChapterId);
    if (idx >= 0 && chapters[idx].title.isNotEmpty) return chapters[idx].title;
    return '';
  }

  /// 全书进度百分比（0.0-1.0）；null 表示从未算出过（清单尚未就绪）。
  double? get _bookProgress {
    final parsedBook = ref.read(parsedBookProvider(widget.itemId)).value;
    final chapterData = _contentLoader?.getByChapterId(_currentChapterId);
    final currentChapterIdx =
        _contentLoader?.allChapters.indexWhere(
          (c) => c.id == _currentChapterId,
        ) ??
        0;
    return resolveBookProgress(
      manifestCharCounts:
          parsedBook?.chapters.map((chapter) => chapter.charCount).toList(),
      currentChapterIndex: currentChapterIdx,
      paintedChapterChars: chapterData?.totalChars ?? 0,
      chapterOffsetChars: _positionTracker.charOffset,
      lastKnown: _bookProgressNotifier.value,
      // 封面章与全屏插图章没有绘出字符，本章内容加载完成后要按章首基准读数，
      // 而不是回退到上一章的全书比例。
      chapterLoaded: chapterData != null,
    );
  }

  /// dispose 兜底备份用的本章字符偏移；无法可信地确定时返回 null。
  ///
  /// 滚动模式用视口缓存换算（元素已 defunct，viewportAnchorY/computePageWidth
  /// 内的 MediaQuery 查找会断言，只能用 didChangeDependencies 捕获的视口）。
  /// 翻页模式按当前页起始字符偏移记入 positionTracker，因此直接取 tracker，
  /// 不能以 `hasClients` 作门——旧实现整块挂在 hasClients 下，页模式下这条
  /// 兜底从未执行过；模式切换后残留的 scroll client 也会拿旧章偏移解释新页。
  int? _exitBackupCharOffset() {
    if (_isPageMode || !_scrollController.hasClients) {
      if (positionTracker.chapterId != _currentChapterId) {
        return null;
      }
      return positionTracker.charOffset;
    }
    final max = _scrollController.position.maxScrollExtent;
    if (max <= 0) {
      return null;
    }
    final size = _lastViewportSize ?? _pageViewportSize;
    if (size == null || size.width <= 0) {
      return null;
    }
    final chromeLayout = ReaderChromeLayout.resolve(
      immersiveMode: _settings.immersiveMode,
      isPageMode: _isPageMode,
    );
    final topInset = _settings.immersiveMode ? 0.0 : _lastViewPaddingTop;
    final anchorY =
        (size.height - topInset - chromeLayout.viewportVerticalReserve) * 0.25;
    final controlLayout = ReaderControlLayout.resolve(
      viewport: size,
      fontSize: _settings.fontSize,
      textScale: _lastTextScale,
    );
    return _contentLoader?.contentYToCharOffset(
      _currentChapterId,
      _scrollController.offset + anchorY,
      pageWidth: controlLayout.textColumnWidth,
      settings: _settings,
      textScale: _lastTextScale,
    );
  }
}

/// 全书进度读数：口径暂时无法确定时沿用最近一次已知值。
///
/// 与「未知不上报」是两件事：切章或尚未精测出本章字符数时，读数仍可用，
/// 常驻进度胶囊就不必掉回 0%；而真的从未算出过时返回 null，调用方跳过上报，
/// 绝不回退成章内比例。
double? resolveBookProgress({
  required List<int>? manifestCharCounts,
  required int currentChapterIndex,
  required int paintedChapterChars,
  required int chapterOffsetChars,
  required double? lastKnown,
  bool chapterLoaded = true,
}) {
  if (manifestCharCounts == null || manifestCharCounts.isEmpty) {
    return lastKnown;
  }
  return computeBookProgress(
        manifestCharCounts: manifestCharCounts,
        currentChapterIndex: currentChapterIndex,
        paintedChapterChars: paintedChapterChars,
        chapterOffsetChars: chapterOffsetChars,
        chapterLoaded: chapterLoaded,
      ) ??
      lastKnown;
}

/// 全书进度：分母恒为清单字符数，当前章按「章内比例 × 清单权重」计入。
///
/// 旧的写法把当前章的 painted 字符数写回权重数组，等于每打开一章就改掉分母：
/// EPUB 的清单 `charCount` 由服务端按 DOM 文本节点统计，与客户端折叠空白后的
/// painted 值本就不同口径，于是读数会随「翻开某章」而不是「读到某处」变化。
/// 章内比例本来就是 painted 空间内的相对量，乘回清单权重即可与分母同口径。
///
/// 本章已加载但没有绘出字符（封面章、全屏插图章）时按章首基准
/// `previousChars / totalChars` 读数：这类章的"读到哪儿"就是章首，沿用
/// 上一章读数会把新章节 ID 配上旧章节的全书比例上报给服务端。
///
/// 返回 null 表示口径无法确定（清单缺失、当前章不在清单、本章尚未加载）。
/// 调用方必须跳过上报而不是回退成章内比例：章节比例作为全书比例上传会在
/// 读到任意长章章尾时被记成接近读完。
double? computeBookProgress({
  required List<int> manifestCharCounts,
  required int currentChapterIndex,
  required int paintedChapterChars,
  required int chapterOffsetChars,
  bool chapterLoaded = true,
}) {
  if (currentChapterIndex < 0 || (!chapterLoaded && paintedChapterChars <= 0)) {
    return null;
  }
  final totalChars = manifestCharCounts.fold<int>(
    0,
    (sum, count) => sum + count,
  );
  if (manifestCharCounts.isEmpty || totalChars <= 0) {
    return null;
  }
  final index = currentChapterIndex.clamp(0, manifestCharCounts.length - 1);
  final chapterRatio =
      paintedChapterChars <= 0
          ? 0.0
          : (chapterOffsetChars / paintedChapterChars).clamp(0.0, 1.0);
  var previousChars = 0;
  for (var i = 0; i < index; i++) {
    previousChars += manifestCharCounts[i];
  }
  final weighted = previousChars + manifestCharCounts[index] * chapterRatio;
  return (weighted / totalChars).clamp(0.0, 1.0);
}

/// 全书比例 → 目标章与章内比例：[computeBookProgress] 的逆运算。
///
/// 拖拽底栏进度条时只有清单字符数可用，而落位偏移归客户端块字符域管：两个口径
/// 不可互换，把清单余量直接当偏移传过去，长章节会落到别处。这里只算到"第几章的
/// 百分之几"，偏移交给持有当章 painted 字符数的一侧换算。
({int chapterIndex, double chapterRatio}) seekTargetFromBookProgress({
  required List<int> manifestCharCounts,
  required double progress,
}) {
  if (manifestCharCounts.isEmpty) {
    return (chapterIndex: 0, chapterRatio: 0.0);
  }
  final counts = manifestCharCounts
      .map((count) => math.max(1, count))
      .toList(growable: false);
  final total = counts.fold<int>(0, (sum, count) => sum + count);
  var remainder = progress.clamp(0.0, 1.0) * total;
  var chapterIndex = 0;
  while (chapterIndex < counts.length - 1 &&
      remainder >= counts[chapterIndex]) {
    remainder -= counts[chapterIndex];
    chapterIndex++;
  }
  return (
    chapterIndex: chapterIndex,
    chapterRatio: (remainder / counts[chapterIndex]).clamp(0.0, 1.0),
  );
}
