part of 'reader_page_view.dart';

/// 连点翻页时把当前卷页动画加速收尾的时长。
const _accelerateFlipDuration = Duration(milliseconds: 120);

/// Cover/Fade 模式手势拖动与翻页动画（v8：0.0 平滑起跳 + easeOutCubic + RTL 与缩放拖拽保护 + 加速收尾）。
extension _ReaderPageViewCustom on _ReaderPageViewState {
  /// 3D 图书模式左右外缘抓页条宽度：与纸页外边距同源（36–76px），
  /// 既提供直观可抓的翻页手势区，又绝不侵占正文首末字划选。
  double _bookCurlEdgeWidth(double totalWidth) {
    if (totalWidth <= 0) return 0.0;
    final ratio = widget.spread ? 0.055 : 0.08;
    return (totalWidth * ratio).clamp(36.0, 76.0);
  }

  bool get _canTurnForward =>
      widget.state.hasMore ||
      widget.state.pageIndex + pageStep < _localPageCount ||
      widget.state.hasNextChapter;

  bool get _canTurnBackward =>
      !widget.state.isFirstPage || widget.state.hasPreviousChapter;

  bool get _canTurnVisualLeft =>
      widget.reverse ? _canTurnForward : _canTurnBackward;

  bool get _canTurnVisualRight =>
      widget.reverse ? _canTurnBackward : _canTurnForward;

  Widget _buildCustomMode() {
    final content = _buildAnimationContent();
    // 触控设备非选字状态下向 Flutter 手势竞技场注册水平拖拽识别器：
    // 一旦手指开始左右滑动，竞技场主动否决 SelectionArea 的长按识别器，
    // 确保水平滑动翻页绝不与批注选字打架（桌面鼠标保留中段划选）。
    // 关键：始终保持 RawGestureDetector 与 Stack 挂载在固定节点深度，只动态切换
    // gestures 映射表与外缘抓页条的 IgnorePointer，避免选区启停时子树重挂载造成 SelectionArea 闪烁。
    final usesBookEdgeStrips =
        widget.turnMode == PageTurnMode.cover && !widget.fullSurfaceDrag;
    Widget buildGuarded(bool selectionActive, Widget? child) {
      final gestures =
          widget.dragEnabled && !selectionActive
              ? <Type, GestureRecognizerFactory>{
                HorizontalDragGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      HorizontalDragGestureRecognizer
                    >(
                      () => HorizontalDragGestureRecognizer(
                        supportedDevices: const <PointerDeviceKind>{
                          PointerDeviceKind.touch,
                          PointerDeviceKind.stylus,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      (instance) {
                        instance
                          ..onStart = (_) {}
                          ..onUpdate = (_) {}
                          ..onEnd = (_) {};
                      },
                    ),
              }
              : const <Type, GestureRecognizerFactory>{};
      final showCurlEdges =
          usesBookEdgeStrips && widget.dragEnabled && !selectionActive;
      final edgeCursor =
          _isDragging ? SystemMouseCursors.grabbing : SystemMouseCursors.grab;
      return RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: gestures,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            child!,
            if (usesBookEdgeStrips)
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !showCurlEdges,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final edgeW = _bookCurlEdgeWidth(constraints.maxWidth);
                      if (edgeW <= 0) return const SizedBox.shrink();
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_canTurnVisualLeft)
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: edgeW,
                              child: MouseRegion(
                                key: const Key('readerBookLeftCurlEdge'),
                                cursor: edgeCursor,
                                child: const Listener(
                                  behavior: HitTestBehavior.opaque,
                                ),
                              ),
                            ),
                          if (_canTurnVisualRight)
                            Positioned(
                              right: 0,
                              top: 0,
                              bottom: 0,
                              width: edgeW,
                              child: MouseRegion(
                                key: const Key('readerBookRightCurlEdge'),
                                cursor: edgeCursor,
                                child: const Listener(
                                  behavior: HitTestBehavior.opaque,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final arenaGuardedContent =
        widget.selectionActiveListenable != null
            ? ValueListenableBuilder<bool>(
              valueListenable: widget.selectionActiveListenable!,
              builder:
                  (_, selectionActive, child) =>
                      buildGuarded(selectionActive, child),
              child: content,
            )
            : buildGuarded(widget.selectionActive, content);
    return MouseRegion(
      cursor:
          _isDragging ? SystemMouseCursors.grabbing : SystemMouseCursors.basic,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerCancel,
        onPointerSignal: _onPointerSignal,
        child: arenaGuardedContent,
      ),
    );
  }

  void _onDragStart(DragStartDetails details, {double initialDeltaX = 0}) {
    if (!widget.dragEnabled ||
        ReaderInteractionGate.blocksInput(_blockReason)) {
      return;
    }
    final w = context.size?.width ?? 1;
    final h = context.size?.height ?? 1;
    // 优先以真实滑动方向（左滑前进 / 右滑后退）判定翻页方向；
    // 无位移初值时回退按起手左右半屏判定（兼容键盘/边缘试探）。
    final dragTowardNext =
        initialDeltaX != 0
            ? initialDeltaX < 0
            : details.localPosition.dx >= w * 0.5;
    final wantForward = widget.reverse ? !dragTowardNext : dragTowardNext;

    // 边界预检：在末页/末双页向前或首页向后时直接拒绝启动拖拽，不残留任何状态。
    final atLastSpread =
        !widget.state.hasMore &&
        widget.state.pageIndex + pageStep >= widget.state.pageCount;
    if (wantForward && atLastSpread && !widget.state.hasNextChapter) {
      return;
    }
    if (!wantForward &&
        widget.state.isFirstPage &&
        !widget.state.hasPreviousChapter) {
      return;
    }

    // 单向锁定整次拖拽方向（1:1 对齐样例 ReaderView.tsx:182），
    // 按右侧只能左拉，按左侧只能右拉，拉回起点绝不反转触发反方向翻页。
    if (_isSelectionActive) {
      widget.onClearSelection?.call();
    }
    _isDragging = true;
    _isForward = wantForward;
    _dragLockedDir = _curlDirectionFor(wantForward);
    _totalDeltaX = 0;
    _dragStartX = details.localPosition.dx;
    final fy = (details.localPosition.dy / math.max(1.0, h)).clamp(0.08, 0.92);
    _activeCurlConfig = CurlGrabConfig.fromPointerFy(fy);
    _prepareCurlCapture(_dragLockedDir!);
    _updateState(() {});
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!widget.dragEnabled ||
        !_isDragging ||
        ReaderInteractionGate.blocksInput(_blockReason)) {
      return;
    }
    final lockedDir = _dragLockedDir;
    if (lockedDir == null) return;

    final w = context.size?.width ?? 1;
    final h = context.size?.height ?? 1;
    _totalDeltaX = details.localPosition.dx - _dragStartX;

    // 严禁中途修改 _isForward：始终按锁定方向计算单向有效位移。
    final dist = lockedDir == CurlDirection.next ? -_totalDeltaX : _totalDeltaX;
    final leafWidth = widget.spread ? w / 2.0 : w;
    final dragSpan =
        widget.turnMode == PageTurnMode.fade
            ? math.max(120.0, leafWidth * 0.90)
            : math.max(120.0, leafWidth * 1.35);

    if (dist <= 0) {
      _flipProgress = 0.0;
      if (widget.turnMode == PageTurnMode.cover &&
          _curlFrameNotifier.value.active) {
        _curlFrameNotifier.value = CurlFrame.idle;
        if (mounted) _updateState(() {});
      }
      return;
    }

    _flipProgress = (dist / dragSpan).clamp(0.0, 1.0);

    // 长按拖拽保留全角度 fy 跟随手感，纸角自然粘在指针上。
    final fy = (details.localPosition.dy / math.max(1.0, h)).clamp(0.08, 0.92);
    final targetCfg = CurlGrabConfig.fromPointerFy(fy);
    _activeCurlConfig = CurlGrabConfig(
      bottomCorner: _activeCurlConfig.bottomCorner,
      slant:
          _activeCurlConfig.slant +
          (targetCfg.slant - _activeCurlConfig.slant) * 0.25,
    );

    if (widget.turnMode == PageTurnMode.cover && _flipProgress > 0.005) {
      if (!_hasReadyCurlPair(lockedDir)) {
        _prepareCurlCapture(lockedDir);
      } else {
        final wasActive = _curlFrameNotifier.value.active;
        _curlFrameNotifier.value = CurlFrame(
          progress: _flipProgress,
          direction: lockedDir,
          config: _activeCurlConfig,
        );
        if (!wasActive && mounted) _updateState(() {});
      }
    }
    if (widget.turnMode == PageTurnMode.fade &&
        _flipProgress > 0.05 &&
        _targetPageWidget == null) {
      final targetIndex =
          _isForward
              ? widget.state.pageIndex + pageStep
              : widget.state.pageIndex - pageStep;
      if (targetIndex >= 0) {
        _targetPageWidget = pageAt(targetIndex);
        if (mounted) _updateState(() {});
      }
    }
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_isDragging || ReaderInteractionGate.blocksInput(_blockReason)) {
      _isDragging = false;
      _dragLockedDir = null;
      return;
    }
    _isDragging = false;
    final lockedDir = _dragLockedDir;
    _dragLockedDir = null;
    if (lockedDir == null) {
      _cancelFlip();
      return;
    }

    final velocity = details.velocity.pixelsPerSecond.dx;
    final directionalFling =
        lockedDir == CurlDirection.next ? velocity < -340 : velocity > 340;
    final shouldFlip =
        _flipProgress > _ReaderPageViewState._commitThreshold ||
        (_flipProgress >= 0.06 && directionalFling);

    if (shouldFlip) {
      _startAutoFlip();
    } else {
      _cancelFlip();
    }
  }

  void _syncCurlFrameFromAnim() {
    if (widget.turnMode != PageTurnMode.cover) return;
    final ctrl = _animController;
    if (ctrl == null) return;
    final dir = _curlDirectionFor(_isForward);
    if (_hasReadyCurlPair(dir)) {
      final wasActive = _curlFrameNotifier.value.active;
      final nextFrame = CurlFrame(
        progress: ctrl.value,
        direction: dir,
        config: _activeCurlConfig,
        isTurning: _isAnimating,
      );
      _curlFrameNotifier.value = nextFrame;
      if (!wasActive && nextFrame.active && mounted) {
        _updateState(() {});
      }
    }
  }

  Duration _curlDuration({
    required double from,
    required double to,
    required bool commit,
  }) {
    final delta = (to - from).abs();
    final ms =
        commit
            ? (520 + 320 * delta).round().clamp(220, 860)
            : (260 + 260 * delta).round().clamp(180, 560);
    return Duration(milliseconds: ms);
  }

  Future<void> _startAutoFlip() async {
    if (_awaitingCurlStart) return;
    final dir = _curlDirectionFor(_isForward);

    if (widget.turnMode == PageTurnMode.cover && !_hasReadyCurlPair(dir)) {
      _awaitingCurlStart = true;
      final ready = await _ensureCurlPairReady(dir);
      _awaitingCurlStart = false;
      if (!mounted) return;
      if (!ready) {
        _transitionInFlight = false;
        _isAnimating = false;
        _commitFlip();
        return;
      }
    }
    _runAutoFlipAnimation(useCurl: widget.turnMode == PageTurnMode.cover);
  }

  /// 连点快翻平滑加速收尾：取消硬切断，120ms 自然落平并无缝衔接 `_pendingTurnDirection`。
  void _accelerateActiveFlip() {
    final ctrl = _animController;
    if (ctrl == null || !_isAnimating) return;
    final current = ctrl.value.clamp(0.0, 1.0);
    if (current >= 0.995) {
      _animGeneration++;
      _isAnimating = false;
      _commitFlip();
      return;
    }
    final gen = ++_animGeneration;
    ctrl.removeListener(_syncCurlFrameFromAnim);
    ctrl.addListener(_syncCurlFrameFromAnim);
    ctrl
        .animateTo(
          1.0,
          duration: _accelerateFlipDuration,
          curve: Curves.easeOutCubic,
        )
        .then<void>(
          (_) {
            if (!mounted || gen != _animGeneration) return;
            _commitFlip();
          },
          onError: (_) {
            if (!mounted || gen != _animGeneration) return;
            _resetFlip();
          },
        );
  }

  void _runAutoFlipAnimation({required bool useCurl}) {
    final ctrl = _animController;
    if (ctrl == null) {
      _commitFlip();
      return;
    }
    _transitionInFlight = true;
    if (!useCurl && _targetPageWidget == null) {
      final targetIndex =
          _isForward
              ? widget.state.pageIndex + pageStep
              : widget.state.pageIndex - pageStep;
      if (targetIndex >= 0) {
        _targetPageWidget = pageAt(targetIndex);
      }
    }

    // 关键修复：点击/键盘/滚轮翻页以 0.002 起跳并标记 isTurning=true，根治 CurlFrame.active 首帧拦截。
    final startValue =
        _curlFrameNotifier.value.isPeek
            ? _curlFrameNotifier.value.progress
            : math.max(0.002, _flipProgress.clamp(0.0, 1.0));

    // 关键修复：若已拖到 1.0，AnimationController.animateTo(1) 不会派发 completed 回调！
    // 直接提交翻页，彻底根除 gate=pageAnimation 永久锁死。
    if (startValue >= 0.995) {
      _isAnimating = false;
      _commitFlip();
      return;
    }

    final gen = ++_animGeneration;
    _isAnimating = true;
    ctrl.duration = _curlDuration(from: startValue, to: 1.0, commit: true);
    ctrl.removeListener(_syncCurlFrameFromAnim);
    ctrl.addListener(_syncCurlFrameFromAnim);
    ctrl.value = startValue;
    if (useCurl) {
      final dir = _curlDirectionFor(_isForward);
      _curlFrameNotifier.value = CurlFrame(
        progress: startValue,
        direction: dir,
        config: _activeCurlConfig,
        isTurning: true,
      );
    }
    if (mounted) _updateState(() {});

    ctrl
        .animateTo(1.0, duration: ctrl.duration, curve: Curves.easeOutCubic)
        .then<void>(
          (_) {
            if (!mounted || gen != _animGeneration) return;
            _commitFlip();
          },
          onError: (_) {
            if (!mounted || gen != _animGeneration) return;
            _resetFlip();
          },
        );
  }

  void _onAutoFlipStatus(AnimationStatus status) {
    // 保留空方法体以兼容 reader_page_view_turn.dart 中的 dispose removeStatusListener 调用。
  }

  void _commitFlip() {
    final newPage =
        _isForward
            ? widget.state.pageIndex + pageStep
            : widget.state.pageIndex - pageStep;

    if (newPage < 0) {
      _resetFlip();
      _dispatchBoundaryRequest(
        widget.callbacks.onPreviousChapter,
        hasNeighbor: widget.state.hasPreviousChapter,
      );
      return;
    }
    if (newPage >= _localPageCount && !widget.state.hasMore) {
      _resetFlip();
      _dispatchBoundaryRequest(
        widget.callbacks.onNextChapter,
        hasNeighbor: widget.state.hasNextChapter,
      );
      return;
    }

    if (widget.turnMode == PageTurnMode.cover) {
      _animController?.removeListener(_syncCurlFrameFromAnim);
      _isAnimating = false;
      _commitResetFallbackTimer?.cancel();
      _commitResetFallbackTimer = Timer(const Duration(milliseconds: 120), () {
        if (mounted &&
            (_curlFrameNotifier.value.active ||
                _transitionInFlight ||
                _isAnimating)) {
          _resetFlip();
        }
      });
      widget.callbacks.onPageChanged(newPage);
      return;
    }

    _resetFlip();
    widget.callbacks.onPageChanged(newPage);
  }

  void _cancelFlip() {
    _dragLockedDir = null;
    final ctrl = _animController;
    // 零位移松手直接同步复位，绝不空跑 reverse(from: 0) 导致锁死。
    if (ctrl == null || _flipProgress <= 0.005) {
      _animGeneration++;
      ctrl?.removeListener(_syncCurlFrameFromAnim);
      _curlFrameNotifier.value = CurlFrame.idle;
      _flipProgress = 0;
      _isAnimating = false;
      _transitionInFlight = false;
      if (mounted) _updateState(() {});
      _scheduleIdleNextCurlWarmup();
      return;
    }

    final gen = ++_animGeneration;
    _isAnimating = true;
    ctrl.removeListener(_syncCurlFrameFromAnim);
    ctrl.addListener(_syncCurlFrameFromAnim);
    ctrl.duration = _curlDuration(from: _flipProgress, to: 0.0, commit: false);
    ctrl.reverse(from: _flipProgress).whenComplete(() {
      if (gen != _animGeneration) return;
      ctrl.removeListener(_syncCurlFrameFromAnim);
      _curlFrameNotifier.value = CurlFrame.idle;
      _flipProgress = 0;
      _isAnimating = false;
      _transitionInFlight = false;
      if (mounted) _updateState(() {});
      _scheduleIdleNextCurlWarmup();
    });
  }

  void _resetFlip() {
    _animGeneration++;
    _awaitingCurlStart = false;
    _dragLockedDir = null;
    _isDragging = false;
    _pendingTurnAttachRetry = false;
    _commitResetFallbackTimer?.cancel();
    _commitResetFallbackTimer = null;
    _animController?.removeListener(_syncCurlFrameFromAnim);
    _curlFrameNotifier.value = CurlFrame.idle;
    _flipProgress = 0;
    _isAnimating = false;
    _transitionInFlight = false;
    _targetPageWidget = null;
    _clearCurlImages();
    if (mounted) _updateState(() {});
    _scheduleIdleNextCurlWarmup();
  }
}
