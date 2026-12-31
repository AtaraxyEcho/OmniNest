part of 'desktop_photos_page.dart';

mixin _JustifiedPhotosStateMixin<W extends StatefulWidget>
    on State<W>, TickerProviderStateMixin<W> {
  List<PhotoItem> get _photos;
  double get _targetHeight;
  Set<String> get _selection;
  void Function(PhotoItem photo, List<PhotoItem> photos) get _onActivate;
  ValueChanged<PhotoItem> get _onToggleSelect;
  ValueChanged<PhotoItem>? get _onToggleFavorite => null;
  void Function(PhotoItem photo, List<PhotoItem> photos, Offset globalPosition)?
  get _onSecondaryTap;
  void Function(PhotoItem photo, List<PhotoItem> photos)? get _onInspect =>
      null;
  bool get _selectionMode;
  String? get _orderContext;
  _PhotoOrderChanged? get _onOrderChanged;
  bool get _showCaption;
  bool get _showFavorite;
  bool get _showSelectionControls;
  VoidCallback? get _onRowHoverEnter => null;
  VoidCallback? get _onRowHoverExit => null;
  static const double _dragSlop = 8.0;
  static const double _edgeScrollZone = 80.0;

  List<String>? _dragOrder;
  List<String>? _settlingOrder;
  String? _lastSwapTarget;
  DateTime? _lastSwapAt;
  Offset? _lastSwapPointer;
  String? _draggedPhotoId;
  bool _settling = false;
  _PhotoDragPayload? _activeDragPayload;
  ({String contextKey, List<String> order, int movedCount})?
  _pendingCommitOrder;
  late final _PhotoFlipTracker _flipTracker;
  Ticker? _dragTicker;
  AnimationController? _settleController;
  bool _keyboardHandlerAttached = false;
  Rect? _settleStartRect;
  Rect? _settleTargetRect;
  OverlayEntry? _ghostOverlay;
  final ValueNotifier<_GhostPose?> _ghostPose = ValueNotifier<_GhostPose?>(
    null,
  );

  Offset _dragPointer = Offset.zero;
  Offset _dragPointerSmooth = Offset.zero;
  double _grabCenterK = 0.0;

  Timer? _pressTimer;
  Timer? _holdTimer;
  Timer? _landedTimer;
  Timer? _clickGuardTimer;
  bool _trailingClickGuard = false;
  bool _globalPointerAttached = false;

  int? _pressPointer;
  Offset? _pressOrigin;

  Set<String> _pressingPhotoIds = <String>{};
  Set<String> _landedPhotoIds = <String>{};
  List<PhotoItem>? _cachedLayoutPhotos;
  double? _cachedLayoutWidth;
  double? _cachedLayoutHeight;
  List<List<_SizedPhoto>>? _cachedLayoutRows;
  bool get _justDragged => _trailingClickGuard;
  bool get _isDragging => _draggedPhotoId != null && !_settling;

  double _currentScrollOffset() {
    if (!mounted) return 0.0;
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null || !scrollable.position.hasPixels) return 0.0;
    return scrollable.position.pixels;
  }

  @override
  void initState() {
    super.initState();
    _flipTracker = _PhotoFlipTracker(scrollOffsetOf: _currentScrollOffset);
  }

  Ticker _ensureDragTicker() => _dragTicker ??= createTicker(_onDragTick);

  AnimationController _ensureSettleController() {
    return _settleController ??= AnimationController(
      vsync: this,
      duration: DesktopMotion.photoReorderSettle,
    )..addListener(_onSettleTick);
  }

  void _attachKeyHandler() {
    if (_keyboardHandlerAttached) return;
    _keyboardHandlerAttached = true;
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  void _detachKeyHandler() {
    if (!_keyboardHandlerAttached) return;
    _keyboardHandlerAttached = false;
    HardwareKeyboard.instance.removeHandler(_handleKey);
  }

  void _attachGlobalPointer() {
    if (_globalPointerAttached) return;
    _globalPointerAttached = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(
      _handleGlobalPointerEvent,
    );
  }

  void _detachGlobalPointer() {
    if (!_globalPointerAttached) return;
    _globalPointerAttached = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _handleGlobalPointerEvent,
    );
  }

  void _handleGlobalPointerEvent(PointerEvent event) {
    if (!_isDragging || _pressPointer != event.pointer) return;
    if (event is PointerMoveEvent) {
      _dragPointer = event.position;
      _checkSwap();
    } else if (event is PointerUpEvent) {
      _finishDrag(accepted: true);
    } else if (event is PointerCancelEvent) {
      _finishDrag(accepted: false);
    }
  }

  void _startTrailingClickGuard() {
    _clickGuardTimer?.cancel();
    _trailingClickGuard = true;
    _clickGuardTimer = Timer(DesktopMotion.photoReorderClickGuard, () {
      _trailingClickGuard = false;
    });
  }

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        (_draggedPhotoId == null && _pressPointer == null)) {
      return false;
    }
    if (_isDragging) {
      _finishDrag(accepted: false, canceledByEsc: true);
    } else {
      _abortPress();
    }
    return true;
  }

  void _abortPress() {
    _detachGlobalPointer();
    _detachKeyHandler();
    _pressTimer?.cancel();
    _holdTimer?.cancel();
    _pressPointer = null;
    _pressOrigin = null;
    if (_pressingPhotoIds.isNotEmpty && mounted) {
      setState(() => _pressingPhotoIds = <String>{});
    }
  }

  void _cleanupImmediate() {
    _detachGlobalPointer();
    _detachKeyHandler();
    _pressTimer?.cancel();
    _holdTimer?.cancel();
    _landedTimer?.cancel();
    _clickGuardTimer?.cancel();
    _trailingClickGuard = false;
    if (_dragTicker?.isActive == true) _dragTicker!.stop();
    if (_settleController?.isAnimating == true) _settleController!.stop();
    _removeGhostOverlay();
    _flipTracker.clear();
    _pressPointer = null;
    _pressOrigin = null;
    _settleStartRect = null;
    _settleTargetRect = null;
    _pendingCommitOrder = null;
    if (mounted) {
      setState(() {
        _dragOrder = null;
        _settlingOrder = null;
        _draggedPhotoId = null;
        _settling = false;
        _activeDragPayload = null;
        _lastSwapTarget = null;
        _lastSwapAt = null;
        _lastSwapPointer = null;
        _pressingPhotoIds = <String>{};
        _landedPhotoIds = <String>{};
      });
    }
  }

  List<String> _expandedOrder(
    List<String> collapsed,
    _PhotoDragPayload payload,
  ) => [
    for (final id in collapsed)
      if (id == payload.draggedId) ...payload.movingIds else id,
  ];

  void _onTilePointerDown(
    _PhotoDragPayload payload,
    PointerDownEvent event,
    Offset localPosition,
  ) {
    if (_draggedPhotoId != null || _settling) return;
    if ((event.buttons & kPrimaryButton) == 0) return;

    // 勾选圈是独立点击目标，按住勾选圈不触发长按拖动。
    if (_showSelectionControls &&
        localPosition.dx >= 10 &&
        localPosition.dx <= 36 &&
        localPosition.dy >= 10 &&
        localPosition.dy <= 36) {
      return;
    }
    // 收藏按钮位于右上角 top: 10, right: 10；排除右上角操作热区避免误触发拖拽。
    if (_onToggleFavorite != null &&
        payload.tileWidth > 0 &&
        localPosition.dx >= payload.tileWidth - 40.0 &&
        localPosition.dy <= 40) {
      return;
    }
    if (payload.orderIds.length < 2) return;

    _pressTimer?.cancel();
    _holdTimer?.cancel();
    _pressPointer = event.pointer;
    _pressOrigin = event.position;
    _dragPointer = event.position;
    _attachKeyHandler();
    final pointerId = event.pointer;
    _pressTimer = Timer(DesktopMotion.photoReorderPressPreview, () {
      if (!mounted || _pressPointer != pointerId || _draggedPhotoId != null) {
        return;
      }
      setState(() => _pressingPhotoIds = Set<String>.of(payload.movingIds));
    });
    _holdTimer = Timer(DesktopMotion.photoReorderHold, () {
      if (!mounted || _pressPointer != pointerId || _draggedPhotoId != null) {
        return;
      }
      _beginDrag(payload);
    });
  }

  void _onTilePointerMove(PointerMoveEvent event) {
    if (_globalPointerAttached) return;
    if (_pressPointer != event.pointer) return;
    _dragPointer = event.position;
    if (!_isDragging) {
      final origin = _pressOrigin;
      if (origin != null && (event.position - origin).distance > _dragSlop) {
        _abortPress();
      }
      return;
    }
    _checkSwap();
  }

  void _onTilePointerUp(PointerUpEvent event) {
    if (_globalPointerAttached) return;
    if (_pressPointer != event.pointer) return;
    if (_isDragging) {
      _finishDrag(accepted: true);
    } else {
      _abortPress();
    }
  }

  void _onTilePointerCancel(PointerCancelEvent event) {
    if (_globalPointerAttached) return;
    if (_pressPointer != event.pointer) return;
    if (_isDragging) {
      _finishDrag(accepted: false);
    } else {
      _abortPress();
    }
  }

  void _beginDrag(_PhotoDragPayload payload) {
    _pressTimer?.cancel();
    _holdTimer?.cancel();
    final startRects = <String, Rect>{};
    for (final id in payload.movingIds) {
      final rect = _rectFor(id);
      if (rect != null) startRects[id] = rect;
    }
    final originRect =
        startRects[payload.draggedId] ?? _rectFor(payload.draggedId);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject();
    if (overlay == null || overlayBox is! RenderBox || !overlayBox.hasSize) {
      _abortPress();
      return;
    }

    final fanOffsets = _computeFanOffsets(
      origin: originRect,
      startRects: startRects,
      movingPhotos: payload.movingPhotos,
      feedbackWidth: payload.feedbackWidth,
      feedbackHeight: payload.feedbackHeight,
    );
    final livePayload = _PhotoDragPayload(
      contextKey: payload.contextKey,
      orderIds: payload.orderIds,
      baseOrderIds: payload.baseOrderIds,
      draggedId: payload.draggedId,
      movingIds: payload.movingIds,
      movingPhotos: payload.movingPhotos,
      tileWidth: payload.tileWidth,
      feedbackWidth: payload.feedbackWidth,
      feedbackHeight: payload.feedbackHeight,
      fanOffsets: fanOffsets,
      grabOffset: payload.grabOffset,
    );

    // 起拖折叠多选前先拍 FLIP 快照，让兄弟卡片平滑补位。
    _flipTracker.skipPhotoId = livePayload.draggedId;
    _flipTracker.snapshot();

    _dragPointerSmooth = _dragPointer;
    _grabCenterK = 0.0;
    _activeDragPayload = livePayload;
    _pendingCommitOrder = null;
    final localPointer = overlayBox.globalToLocal(_dragPointerSmooth);
    final initialPose = _GhostPose(
      left: localPointer.dx - livePayload.grabOffset.dx,
      top: localPointer.dy - livePayload.grabOffset.dy,
      width: livePayload.feedbackWidth,
      height: livePayload.feedbackHeight,
    );
    _insertGhostOverlay(overlay, livePayload, initialPose);
    _attachGlobalPointer();

    setState(() {
      _pressingPhotoIds = <String>{};
      _draggedPhotoId = livePayload.draggedId;
      _settling = false;
      _settlingOrder = null;
      _dragOrder = livePayload.baseOrderIds;
      _lastSwapTarget = null;
      _lastSwapAt = null;
      _lastSwapPointer = null;
    });

    final dragTicker = _ensureDragTicker();
    if (!dragTicker.isActive) {
      dragTicker.start();
    }
  }

  void _insertGhostOverlay(
    OverlayState overlay,
    _PhotoDragPayload payload,
    _GhostPose initialPose,
  ) {
    _removeGhostOverlay();
    _ghostPose.value = initialPose;
    final entry = OverlayEntry(
      builder: (overlayContext) {
        // Positioned 必须直贴 Overlay 的 Stack：语义隔离要放在 Positioned 内部，
        // 否则 ExcludeSemantics 的代理 RenderObject 会截走 StackParentData。
        return ValueListenableBuilder<_GhostPose?>(
          valueListenable: _ghostPose,
          builder: (context, pose, _) {
            if (pose == null) return const SizedBox.shrink();
            return Positioned(
              left: pose.left,
              top: pose.top,
              width: pose.width,
              height: pose.height,
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: _PhotoDragFeedback(
                    photos: payload.movingPhotos,
                    fanOffsets: payload.fanOffsets,
                    width: pose.width,
                    height: pose.height,
                    dropping: pose.dropping,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _ghostOverlay = entry;
    overlay.insert(entry);
  }

  void _removeGhostOverlay() {
    final entry = _ghostOverlay;
    _ghostOverlay = null;
    _ghostPose.value = null;
    entry?.remove();
    entry?.dispose();
  }

  void _onDragTick(Duration _) {
    final payload = _activeDragPayload;
    if (!mounted || !_isDragging || payload == null) return;

    // 60fps 阻尼跟随（0.22 收敛系数），多选堆抓点平滑缓动至指针中心。
    final delta = _dragPointer - _dragPointerSmooth;
    if (delta.distanceSquared < 0.01) {
      _dragPointerSmooth = _dragPointer;
    } else {
      _dragPointerSmooth += delta * DesktopMotion.photoReorderPointerSmoothing;
    }
    final isMulti = payload.movingPhotos.length > 1;
    if (isMulti && _grabCenterK < 1.0) {
      _grabCenterK = math.min(1.0, _grabCenterK + 0.06);
    }

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject();
    if (overlayBox is RenderBox && overlayBox.hasSize) {
      final localPointer = overlayBox.globalToLocal(_dragPointerSmooth);
      final fx =
          payload.grabOffset.dx +
          (payload.feedbackWidth / 2 - payload.grabOffset.dx) * _grabCenterK;
      final fy =
          payload.grabOffset.dy +
          (payload.feedbackHeight / 2 - payload.grabOffset.dy) * _grabCenterK;
      _ghostPose.value = _GhostPose(
        left: localPointer.dx - fx,
        top: localPointer.dy - fy,
        width: payload.feedbackWidth,
        height: payload.feedbackHeight,
      );
    }

    // 持续边缘自动滚屏（80px 热区，1..18px/帧），滚屏后立即复检换位。
    if (_autoScroll(_dragPointer)) {
      _checkSwap();
    }
  }

  bool _autoScroll(Offset pointer) {
    final scrollable = Scrollable.maybeOf(context);
    final renderObject = scrollable?.context.findRenderObject();
    if (scrollable == null ||
        renderObject is! RenderBox ||
        !renderObject.hasSize) {
      return false;
    }
    final top = renderObject.localToGlobal(Offset.zero).dy;
    final bottom = top + renderObject.size.height;
    final distanceFromTop = top + _edgeScrollZone - pointer.dy;
    final distanceFromBottom = pointer.dy - (bottom - _edgeScrollZone);
    final delta =
        distanceFromTop > 0
            ? -((distanceFromTop / 5).ceil().clamp(1, 18))
            : distanceFromBottom > 0
            ? (distanceFromBottom / 5).ceil().clamp(1, 18)
            : 0;
    if (delta == 0) return false;
    final position = scrollable.position;
    final next = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (next == position.pixels) return false;
    position.jumpTo(next);
    return true;
  }

  void _checkSwap() {
    final payload = _activeDragPayload;
    if (payload == null || !_isDragging) return;
    final pointer = _dragPointer;
    final now = DateTime.now();
    final lastSwapAt = _lastSwapAt;
    if (lastSwapAt != null &&
        now.difference(lastSwapAt) < DesktopMotion.photoReorderSwapCooldown) {
      return;
    }

    final currentOrder = _dragOrder ?? payload.baseOrderIds;
    String? targetId;
    Rect? targetRect;
    for (final id in currentOrder) {
      if (id == payload.draggedId) continue;
      final rect = _rectFor(id);
      if (rect != null && rect.contains(pointer)) {
        targetId = id;
        targetRect = rect;
        break;
      }
    }
    if (targetId == null || targetRect == null) return;

    // 22% 内缩命中区，避免指针擦边触发换位。
    final marginX = targetRect.width * 0.22;
    final marginY = targetRect.height * 0.22;
    if (pointer.dx < targetRect.left + marginX ||
        pointer.dx > targetRect.right - marginX ||
        pointer.dy < targetRect.top + marginY ||
        pointer.dy > targetRect.bottom - marginY) {
      return;
    }

    // 刚交换的目标需移出 max(36, width*0.35) 才允许回换。
    final lastSwapPointer = _lastSwapPointer;
    if (_lastSwapTarget == targetId &&
        lastSwapPointer != null &&
        (pointer - lastSwapPointer).distance <
            math.max(36.0, targetRect.width * 0.35)) {
      return;
    }

    final nextOrder = movePhotoDisplayOrder(
      order: currentOrder,
      draggedId: payload.draggedId,
      targetId: targetId,
      selectedIds: const <String>{},
    );
    if (_sameOrder(currentOrder, nextOrder)) return;

    // 同步 FLIP 快照：在 setState 之前记录所有卡片的滚动补偿坐标。
    _flipTracker.skipPhotoId = payload.draggedId;
    _flipTracker.snapshot();

    setState(() {
      _dragOrder = nextOrder;
      _lastSwapTarget = targetId;
      _lastSwapAt = now;
      _lastSwapPointer = pointer;
    });
  }

  void _finishDrag({required bool accepted, bool canceledByEsc = false}) {
    final payload = _activeDragPayload;
    _detachGlobalPointer();
    if (!mounted || payload == null || _settling) {
      _cleanupImmediate();
      return;
    }

    if (_dragTicker?.isActive == true) _dragTicker!.stop();
    _pressTimer?.cancel();
    _holdTimer?.cancel();
    _pressPointer = null;
    _pressOrigin = null;

    // Esc 取消也要屏蔽尾随 click：否则真实松手会被当成一次点击打开照片。
    _startTrailingClickGuard();
    final collapsedOrder = _dragOrder ?? payload.baseOrderIds;
    final expandedOrder =
        accepted ? _expandedOrder(collapsedOrder, payload) : payload.orderIds;
    final orderChanged =
        accepted && !_sameOrder(payload.orderIds, expandedOrder);

    // 原地松手与 Esc 取消：先让实体图 0ms 恢复 1.0 不透明，再于下一帧销毁幽灵 Overlay。
    if (!orderChanged) {
      final staleOverlay = _ghostOverlay;
      _ghostOverlay = null;
      _flipTracker.clear();
      _pendingCommitOrder = null;
      if (mounted) {
        setState(() {
          _settling = false;
          _settlingOrder = null;
          _dragOrder = null;
          _draggedPhotoId = null;
          _activeDragPayload = null;
          _pressingPhotoIds = <String>{};
          _landedPhotoIds = <String>{};
          _lastSwapTarget = null;
          _lastSwapAt = null;
          _lastSwapPointer = null;
        });
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _ghostPose.value = null;
        }
        staleOverlay?.remove();
        staleOverlay?.dispose();
      });
      return;
    }

    // 阶段 1：保持 `_draggedPhotoId` 占位态不清空（零双影），延后提交顺序直至落位完成。
    _flipTracker.skipPhotoId = payload.draggedId;
    _flipTracker.snapshot();
    _pendingCommitOrder = (
      contextKey: payload.contextKey,
      order: expandedOrder,
      movedCount: payload.movingPhotos.length,
    );

    setState(() {
      _settling = true;
      _dragOrder = null;
      _settlingOrder = expandedOrder;
      _lastSwapTarget = null;
      _lastSwapAt = null;
      _lastSwapPointer = null;
    });

    // 阶段 2：单次 postFrameCallback 直接测量真实目标槽位并飞入，避免双层嵌套造成 ~1s 停顿。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_settling) return;
      _animateGhostSettle(payload: payload, accepted: accepted);
    });
  }

  void _animateGhostSettle({
    required _PhotoDragPayload payload,
    required bool accepted,
    bool retried = false,
  }) {
    final currentPose = _ghostPose.value;
    final targetGlobal = _rectFor(payload.draggedId);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final overlayBox = overlay?.context.findRenderObject();

    if (targetGlobal == null && !retried) {
      WidgetsBinding.instance.scheduleFrame();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_settling) return;
        _animateGhostSettle(
          payload: payload,
          accepted: accepted,
          retried: true,
        );
      });
      return;
    }

    if (currentPose == null ||
        targetGlobal == null ||
        overlayBox is! RenderBox ||
        !overlayBox.hasSize) {
      _completeSettle(payload: payload, accepted: accepted);
      return;
    }

    final targetLocalTopLeft = overlayBox.globalToLocal(targetGlobal.topLeft);
    _settleStartRect = currentPose.rect;
    _settleTargetRect = targetLocalTopLeft & targetGlobal.size;
    _ghostPose.value = currentPose.copyWith(dropping: true);
    final centerDistance =
        (_settleStartRect!.center - _settleTargetRect!.center).distance;
    final rawDuration =
        centerDistance < 24.0
            ? Duration(
              milliseconds: (220 + (centerDistance / 24.0) * 100).round().clamp(
                220,
                320,
              ),
            )
            : DesktopMotion.photoReorderSettle;
    final duration = DesktopMotion.of(context, rawDuration);
    if (duration == Duration.zero) {
      _completeSettle(payload: payload, accepted: accepted);
      return;
    }
    final settleController = _ensureSettleController();
    settleController.duration = duration;
    settleController.forward(from: 0.0).whenComplete(() {
      if (!mounted || !_settling) return;
      _completeSettle(payload: payload, accepted: accepted);
    });
  }

  void _onSettleTick() {
    final start = _settleStartRect;
    final target = _settleTargetRect;
    final settleController = _settleController;
    if (start == null ||
        target == null ||
        _ghostOverlay == null ||
        settleController == null) {
      return;
    }
    final t = DesktopMotion.photoReorderSettleCurve.transform(
      settleController.value.clamp(0.0, 1.0),
    );
    final rect = Rect.lerp(start, target, t)!;
    _ghostPose.value = _GhostPose(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      dropping: true,
    );
  }

  void _completeSettle({
    required _PhotoDragPayload payload,
    required bool accepted,
  }) {
    _detachKeyHandler();
    final staleOverlay = _ghostOverlay;
    _ghostOverlay = null;
    _flipTracker.clear();
    _settleStartRect = null;
    _settleTargetRect = null;
    final pendingCommit = _pendingCommitOrder;
    _pendingCommitOrder = null;
    final companions =
        accepted && payload.movingIds.length > 1
            ? payload.movingIds.where((id) => id != payload.draggedId).toSet()
            : <String>{};

    if (companions.isNotEmpty) {
      _landedTimer?.cancel();
      _landedTimer = Timer(DesktopMotion.photoReorderLanded, () {
        if (mounted) setState(() => _landedPhotoIds = <String>{});
      });
    }

    // 关键修复：先清除 _draggedPhotoId 让实体图以 0ms 瞬时恢复 opacity: 1.0 渲染，
    // 在本帧实体图上屏后的 postFrameCallback 中再销毁幽灵 Overlay，并提交新顺序。
    setState(() {
      _settling = false;
      _draggedPhotoId = null;
      _activeDragPayload = null;
      _landedPhotoIds = companions;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _ghostPose.value = null;
      }
      staleOverlay?.remove();
      staleOverlay?.dispose();
      if (mounted && _settlingOrder != null) {
        setState(() => _settlingOrder = null);
      }
    });
    final onOrderChanged = _onOrderChanged;
    if (pendingCommit != null && onOrderChanged != null) {
      unawaited(
        onOrderChanged(
          pendingCommit.contextKey,
          pendingCommit.order,
          pendingCommit.movedCount,
        ),
      );
    }
  }

  Rect? _rectFor(String id) => _flipTracker.rectFor(id);

  List<_PhotoFlyOffset> _computeFanOffsets({
    required Rect? origin,
    required Map<String, Rect> startRects,
    required List<PhotoItem> movingPhotos,
    required double feedbackWidth,
    required double feedbackHeight,
  }) {
    return movingPhotos
        .map((photo) {
          final source = startRects[photo.id];
          if (origin == null ||
              source == null ||
              feedbackWidth <= 0 ||
              feedbackHeight <= 0) {
            return const _PhotoFlyOffset();
          }
          final originCenterX = origin.left + feedbackWidth / 2;
          final originCenterY = origin.top + feedbackHeight / 2;
          return _PhotoFlyOffset(
            dx: source.center.dx - originCenterX,
            dy: source.center.dy - originCenterY,
            sx: source.width / feedbackWidth,
            sy: source.height / feedbackHeight,
          );
        })
        .toList(growable: false);
  }

  @override
  void dispose() {
    _detachGlobalPointer();
    _detachKeyHandler();
    _pressTimer?.cancel();
    _holdTimer?.cancel();
    _landedTimer?.cancel();
    _clickGuardTimer?.cancel();
    _removeGhostOverlay();
    _flipTracker.clear();
    _dragTicker?.dispose();
    _settleController
      ?..removeListener(_onSettleTick)
      ..dispose();
    _ghostPose.dispose();
    super.dispose();
  }
}

/// 按行 Sliver 虚拟化的 Justified 照片流，供按日分组、收藏、地点与相册详情统一消费。
class _SliverJustifiedPhotos extends StatefulWidget {
  const _SliverJustifiedPhotos({
    super.key,
    required this.photos,
    required this.targetHeight,
    required this.selection,
    required this.onActivate,
    required this.onToggleSelect,
    this.onToggleFavorite,
    this.onSecondaryTap,
    this.onInspect,
    this.selectionMode = false,
    this.orderContext,
    this.onOrderChanged,
    this.showCaption = true,
    this.showFavorite = true,
    this.showSelectionControls = true,
    this.header,
    this.footer,
  });

  final List<PhotoItem> photos;
  final double targetHeight;
  final Set<String> selection;
  final void Function(PhotoItem photo, List<PhotoItem> photos) onActivate;
  final ValueChanged<PhotoItem> onToggleSelect;
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final void Function(
    PhotoItem photo,
    List<PhotoItem> photos,
    Offset globalPosition,
  )?
  onSecondaryTap;
  final void Function(PhotoItem photo, List<PhotoItem> photos)? onInspect;
  final bool selectionMode;
  final String? orderContext;
  final _PhotoOrderChanged? onOrderChanged;
  final bool showCaption;
  final bool showFavorite;
  final bool showSelectionControls;
  final Widget? header;
  final Widget? footer;

  @override
  State<_SliverJustifiedPhotos> createState() => _SliverJustifiedPhotosState();
}

/// 相册缩略图右上角收藏切换钮（对齐原型 `.ph-heart`：未收藏悬停白描边、已收藏常驻红心）。
///
/// 组合 [DesktopPressScale] 按压回弹、[DesktopHover] 1.12× 悬停轻浮与
/// [DesktopConfirmPop] 0.7→1.28→1.0 弹簧确认动效，配合 0ms 乐观态提供即时丝滑反馈。
class _PhotoFavoriteButton extends StatelessWidget {
  const _PhotoFavoriteButton({required this.favorite, this.onTap});

  final bool favorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fast = DesktopMotion.of(context, DesktopMotion.fast);
    final springHover = DesktopMotion.of(context, DesktopMotion.springHover);
    Widget buildBadge({required bool hovered}) {
      return AnimatedScale(
        scale: hovered ? 1.12 : 1.0,
        duration: springHover,
        curve: DesktopMotion.spring,
        child: DesktopConfirmPop(
          active: favorite,
          child: AnimatedContainer(
            duration: fast,
            curve: DesktopMotion.ease,
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color:
                  favorite
                      ? DesktopPalette.photoHeartBg
                      : Colors.black.withValues(alpha: hovered ? 0.74 : 0.56),
              shape: BoxShape.circle,
              border: Border.all(
                color:
                    favorite
                        ? DesktopPalette.photoHeart.withValues(
                          alpha: hovered ? 0.55 : 0.0,
                        )
                        : Colors.white.withValues(alpha: hovered ? 0.55 : 0.28),
              ),
              boxShadow:
                  hovered
                      ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.32),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                      : const <BoxShadow>[],
            ),
            child: Center(
              child: Icon(
                favorite ? DesktopIcons.heartFilled : DesktopIcons.heart,
                size: 14,
                color: favorite ? DesktopPalette.photoHeart : Colors.white,
                shadows: const [Shadow(blurRadius: 4, color: Colors.black54)],
              ),
            ),
          ),
        ),
      );
    }

    if (onTap == null) {
      return buildBadge(hovered: false);
    }
    return Tooltip(
      message: favorite ? l10n.photosUnfavorite : l10n.photosFavorite,
      child: DesktopPressScale(
        enabled: true,
        scale: 0.84,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: buildBadge(hovered: hovered),
              ),
        ),
      ),
    );
  }
}

/// 照片缩略图懒加载缩放器：常规浏览与高速滚动期间（`scale == 1.0`）
/// 零 `AnimationController` 与 `Ticker` 分配，仅在首次悬停/选中/按压时按需创建并补间。
class _LazyPhotoScale extends StatefulWidget {
  const _LazyPhotoScale({
    required this.scale,
    required this.duration,
    required this.curve,
    required this.child,
  });

  final double scale;
  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  State<_LazyPhotoScale> createState() => _LazyPhotoScaleState();
}

class _LazyPhotoScaleState extends State<_LazyPhotoScale>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  double _fromScale = 1.0;
  double _toScale = 1.0;
  double _currentScale = 1.0;
  Curve _activeCurve = DesktopMotion.ease;

  @override
  void initState() {
    super.initState();
    _fromScale = widget.scale;
    _toScale = widget.scale;
    _currentScale = widget.scale;
  }

  AnimationController _ensureController() {
    return _controller ??= AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addListener(_onTick);
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null) return;
    final t = _activeCurve.transform(controller.value.clamp(0.0, 1.0));
    final next = _fromScale + (_toScale - _fromScale) * t;
    if ((next - _currentScale).abs() > 0.0005 ||
        controller.isCompleted ||
        controller.isDismissed) {
      setState(() => _currentScale = controller.isCompleted ? _toScale : next);
    }
  }

  @override
  void didUpdateWidget(_LazyPhotoScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.scale - _toScale).abs() <= 0.0005) {
      return;
    }
    _fromScale = _currentScale;
    _toScale = widget.scale;
    _activeCurve = widget.curve;
    if (widget.duration == Duration.zero) {
      _controller?.stop();
      _currentScale = widget.scale;
      return;
    }
    final controller = _ensureController();
    controller.duration = widget.duration;
    controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller
      ?..removeListener(_onTick)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 恒定树深：始终保留 Transform.scale（1.0 为恒等矩阵零离屏开销），
    // 杜绝悬停/按压态切换时卸载重建内层 DesktopCover 或 GestureDetector。
    return Transform.scale(scale: _currentScale, child: widget.child);
  }
}

/// 等高流布局行构建与容器包装（从 desktop_photos_justified.dart 拆出）。
extension _JustifiedPhotosLayout<W extends StatefulWidget>
    on _JustifiedPhotosStateMixin<W> {
  List<PhotoItem> _resolveOrderedPhotosFor(
    List<PhotoItem> source, {
    String? contextKey,
  }) {
    final activeOrder = _dragOrder ?? _settlingOrder;
    final matchesActiveGroup =
        activeOrder != null &&
        (_activeDragPayload == null ||
            contextKey == null ||
            _activeDragPayload!.contextKey == contextKey);
    if (!matchesActiveGroup) {
      return source;
    }
    return applyPhotoDisplayOrder(
      source
          .where((photo) => activeOrder.contains(photo.id))
          .toList(growable: false),
      activeOrder,
    );
  }

  List<PhotoItem> _resolveOrderedPhotos() =>
      _resolveOrderedPhotosFor(_photos, contextKey: _orderContext);

  Widget _buildJustifiedRow(
    BuildContext context,
    List<_SizedPhoto> row,
    List<PhotoItem> photos, {
    required double rowWidth,
    required double dpr,
    required bool isReordering,
    required bool selectionActive,
    String? orderContextOverride,
    VoidCallback? rowHoverEnter,
    VoidCallback? rowHoverExit,
  }) {
    final totalRatio = row.fold<double>(0.0, (sum, item) => sum + item.ratio);
    final availableRowWidth = math.max(0.0, rowWidth - (row.length - 1) * 8.0);
    // 末行仅有少量照片且自然总宽不足容器 72% 时，不再强行铺满整行把竖图拉成 8:1 宽幅裁切。
    final naturalRowWidth = totalRatio * _targetHeight;
    final incompleteTrailingRow =
        availableRowWidth > 0 &&
        naturalRowWidth > 0 &&
        naturalRowWidth < availableRowWidth * 0.72;
    final orderContext = orderContextOverride ?? _orderContext;
    final onOrderChanged = _onOrderChanged;
    final canReorder =
        orderContext != null && onOrderChanged != null && photos.length >= 2;
    final enterCallback = rowHoverEnter ?? _onRowHoverEnter;
    final exitCallback = rowHoverExit ?? _onRowHoverExit;

    final rowWidget = RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            for (var i = 0; i < row.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              () {
                final sized = row[i];
                final photo = sized.photo;
                final tileWidth =
                    incompleteTrailingRow
                        ? math.min(
                          availableRowWidth,
                          sized.ratio * _targetHeight,
                        )
                        : (totalRatio > 0
                            ? availableRowWidth * (sized.ratio / totalRatio)
                            : availableRowWidth);
                final cacheWidth = quantizedDecodeWidth(
                  logicalWidth: tileWidth > 0 ? tileWidth : _targetHeight,
                  devicePixelRatio: dpr,
                  step: 128,
                  min: 128,
                  max: 640,
                  scale: 1,
                );
                // 保持单张照片卡片在点击/长按/拖拽起落全过程节点树恒定，杜绝 90ms 按压预览时
                // 卸载重建 GestureDetector 导致首次点击丢失；通过 ValueKey + Context 登记替代 GlobalKey。
                final tile = _PhotoTile(
                  key: ValueKey<String>('desktop-photo-${photo.id}'),
                  photo: photo,
                  height: _targetHeight,
                  cacheWidth: cacheWidth,
                  onTap: (selectedPhoto) {
                    if (_draggedPhotoId != null) {
                      return;
                    }
                    if (_justDragged) return;
                    _onActivate(selectedPhoto, photos);
                  },
                  onToggleSelect: _onToggleSelect,
                  onToggleFavorite: _onToggleFavorite,
                  onSecondaryTap:
                      _onSecondaryTap == null
                          ? null
                          : (targetPhoto, globalPos) =>
                              _onSecondaryTap!(targetPhoto, photos, globalPos),
                  onInspect:
                      _onInspect == null
                          ? null
                          : (targetPhoto) => _onInspect!(targetPhoto, photos),
                  selected: _selection.contains(photo.id),
                  pressing: _pressingPhotoIds.contains(photo.id),
                  dragging: _draggedPhotoId == photo.id,
                  reordering: isReordering,
                  landed: _landedPhotoIds.contains(photo.id),
                  selectionActive: selectionActive,
                  showCaption: _showCaption,
                  showFavorite: _showFavorite,
                  showSelectionControls: _showSelectionControls,
                );
                Widget child = tile;
                if (canReorder) {
                  final listener = Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (event) {
                      // 拖拽载荷仅在真实按下时按需构造，消除滚动建帧期间每张照片的 4 份列表分配。
                      final orderIds = photos
                          .map((item) => item.id)
                          .toList(growable: false);
                      final selectedIds = _selection;
                      final movingPhotos =
                          selectedIds.contains(photo.id) &&
                                  selectedIds.length > 1
                              ? photos
                                  .where(
                                    (item) => selectedIds.contains(item.id),
                                  )
                                  .toList(growable: false)
                              : <PhotoItem>[photo];
                      final movingIds = movingPhotos
                          .map((item) => item.id)
                          .toList(growable: false);
                      final feedbackWidth =
                          movingPhotos.length > 1 && tileWidth > 190
                              ? 190.0
                              : tileWidth;
                      final feedbackHeight =
                          tileWidth > 0
                              ? _targetHeight * feedbackWidth / tileWidth
                              : _targetHeight;
                      final payload = _PhotoDragPayload(
                        contextKey: orderContext,
                        orderIds: orderIds,
                        baseOrderIds: orderIds
                            .where(
                              (id) => id == photo.id || !movingIds.contains(id),
                            )
                            .toList(growable: false),
                        draggedId: photo.id,
                        movingIds: movingIds,
                        movingPhotos: movingPhotos,
                        tileWidth: tileWidth,
                        feedbackWidth: feedbackWidth,
                        feedbackHeight: feedbackHeight,
                        fanOffsets: const <_PhotoFlyOffset>[],
                        grabOffset: event.localPosition,
                      );
                      _onTilePointerDown(payload, event, event.localPosition);
                    },
                    onPointerMove: _onTilePointerMove,
                    onPointerUp: _onTilePointerUp,
                    onPointerCancel: _onTilePointerCancel,
                    child: tile,
                  );
                  child = _FlipPhotoTile(
                    key: ValueKey<String>('photo-flip-${photo.id}'),
                    photoId: photo.id,
                    tracker: _flipTracker,
                    epoch: _flipTracker.epoch,
                    child: listener,
                  );
                }
                if (incompleteTrailingRow) {
                  return SizedBox(width: tileWidth, child: child);
                }
                return Expanded(
                  flex: (sized.ratio * 1000).round(),
                  child: child,
                );
              }(),
            ],
          ],
        ),
      ),
    );
    if (enterCallback == null && exitCallback == null) {
      return rowWidget;
    }
    return MouseRegion(
      cursor: SystemMouseCursors.basic,
      onEnter: (_) => enterCallback?.call(),
      onExit: (_) => exitCallback?.call(),
      child: rowWidget,
    );
  }

  /// 按行虚拟化 Sliver 构建：通过 [SliverLayoutBuilder] + [SliverFixedExtentList.builder] /
  /// [SliverList.builder] 仅实例化视口及缓存区内的行，显著降低百张以上照片的首屏构建与滚动开销。
  Widget _buildSliverJustified(
    BuildContext context, {
    Widget? header,
    Widget? footer,
  }) {
    final photos = _resolveOrderedPhotos();
    final isReordering = _draggedPhotoId != null;
    final selectionActive = _selection.isNotEmpty || _selectionMode;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        if (photos.isEmpty) {
          if (header == null && footer == null) {
            return const SliverToBoxAdapter(child: SizedBox.shrink());
          }
          return SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (header != null) header,
                if (footer != null) footer,
              ],
            ),
          );
        }
        if (photos.length == 1) {
          final solo = _soloLayout(
            context,
            photos.first,
            width,
            selectionActive,
          );
          final wrappedSolo =
              _onRowHoverEnter == null && _onRowHoverExit == null
                  ? solo
                  : MouseRegion(
                    cursor: SystemMouseCursors.basic,
                    onEnter: (_) => _onRowHoverEnter?.call(),
                    onExit: (_) => _onRowHoverExit?.call(),
                    child: solo,
                  );
          if (header == null && footer == null) {
            return SliverToBoxAdapter(child: wrappedSolo);
          }
          return SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (header != null) header,
                wrappedSolo,
                if (footer != null) footer,
              ],
            ),
          );
        }
        final rows = _cachedLayout(width, photos);
        if (header == null && footer == null) {
          return SliverFixedExtentList.builder(
            itemExtent: _targetHeight + 8.0,
            itemCount: rows.length,
            itemBuilder: (context, rowIndex) {
              return _buildJustifiedRow(
                context,
                rows[rowIndex],
                photos,
                rowWidth: width,
                dpr: dpr,
                isReordering: isReordering,
                selectionActive: selectionActive,
              );
            },
          );
        }
        final hasHeader = header != null;
        final hasFooter = footer != null;
        final totalCount =
            rows.length + (hasHeader ? 1 : 0) + (hasFooter ? 1 : 0);
        return SliverList.builder(
          itemCount: totalCount,
          itemBuilder: (context, index) {
            if (hasHeader && index == 0) {
              return header;
            }
            final rowIndex = hasHeader ? index - 1 : index;
            if (rowIndex >= rows.length) {
              return footer!;
            }
            return _buildJustifiedRow(
              context,
              rows[rowIndex],
              photos,
              rowWidth: width,
              dpr: dpr,
              isReordering: isReordering,
              selectionActive: selectionActive,
            );
          },
        );
      },
    );
  }

  /// 单张照片：照片按原比例 + `.solo-note` 旁注（polish.css:324-328）。
  Widget _soloLayout(
    BuildContext context,
    PhotoItem photo,
    double width,
    bool selectionActive,
  ) {
    final ratio = _ratioOf(photo);
    // 对齐原型 Photos.tsx:138 `.justified.solo`：单图日高度放大至 1.45× 行高。
    final soloHeight = _targetHeight * 1.45;
    final photoWidth = (soloHeight * ratio).clamp(120.0, width);
    final noteWidth = (width - photoWidth - 20).clamp(220.0, 320.0);
    final singleList = <PhotoItem>[photo];
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final soloCacheWidth = quantizedDecodeWidth(
      logicalWidth: photoWidth,
      devicePixelRatio: dpr,
      step: 128,
      min: 128,
      max: 640,
      scale: 1,
    );
    final tile = SizedBox(
      width: photoWidth,
      height: soloHeight,
      child: _PhotoTile(
        photo: photo,
        height: soloHeight,
        cacheWidth: soloCacheWidth,
        onTap: (selectedPhoto) => _onActivate(selectedPhoto, singleList),
        onToggleSelect: _onToggleSelect,
        onToggleFavorite: _onToggleFavorite,
        onSecondaryTap:
            _onSecondaryTap == null
                ? null
                : (targetPhoto, globalPos) =>
                    _onSecondaryTap!(targetPhoto, singleList, globalPos),
        onInspect:
            _onInspect == null
                ? null
                : (targetPhoto) => _onInspect!(targetPhoto, singleList),
        selected: _selection.contains(photo.id),
        selectionActive: selectionActive,
        showCaption: _showCaption,
        showFavorite: _showFavorite,
        showSelectionControls: _showSelectionControls,
      ),
    );
    return Wrap(
      spacing: 20,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        tile,
        SizedBox(width: noteWidth, child: _SoloNote(photo: photo)),
      ],
    );
  }

  List<List<_SizedPhoto>> _cachedLayout(double width, List<PhotoItem> photos) {
    final cached = _cachedLayoutRows;
    if (cached != null &&
        identical(_cachedLayoutPhotos, photos) &&
        _cachedLayoutWidth == width &&
        _cachedLayoutHeight == _targetHeight) {
      return cached;
    }
    final next = _layout(width, photos);
    _cachedLayoutPhotos = photos;
    _cachedLayoutWidth = width;
    _cachedLayoutHeight = _targetHeight;
    _cachedLayoutRows = next;
    return next;
  }

  List<List<_SizedPhoto>> _layout(double width, List<PhotoItem> photos) {
    final rows = <List<_SizedPhoto>>[];
    var current = <_SizedPhoto>[];
    var ratioSum = 0.0;
    for (final photo in photos) {
      final ratio = _ratioOf(photo);
      current.add(_SizedPhoto(photo: photo, ratio: ratio));
      ratioSum += ratio;
      if (ratioSum * _targetHeight >= width) {
        rows.add(current);
        current = <_SizedPhoto>[];
        ratioSum = 0;
      }
    }
    if (current.isNotEmpty) {
      rows.add(current);
    }
    return rows;
  }

  /// 宽高比夹在 0.5–2.2：极端长图会把整行压成一条缝。
  double _ratioOf(PhotoItem photo) {
    final width = photo.width ?? 0;
    final height = photo.height ?? 0;
    if (width <= 0 || height <= 0) {
      return 1.5;
    }
    return (width / height).clamp(0.5, 2.2);
  }

  bool _sameOrder(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }
}

class _SliverJustifiedPhotosState extends State<_SliverJustifiedPhotos>
    with
        TickerProviderStateMixin,
        _JustifiedPhotosStateMixin<_SliverJustifiedPhotos> {
  @override
  List<PhotoItem> get _photos => widget.photos;
  @override
  double get _targetHeight => widget.targetHeight;
  @override
  Set<String> get _selection => widget.selection;
  @override
  void Function(PhotoItem photo, List<PhotoItem> photos) get _onActivate =>
      widget.onActivate;
  @override
  ValueChanged<PhotoItem> get _onToggleSelect => widget.onToggleSelect;
  @override
  ValueChanged<PhotoItem>? get _onToggleFavorite => widget.onToggleFavorite;
  @override
  void Function(PhotoItem photo, List<PhotoItem> photos, Offset globalPosition)?
  get _onSecondaryTap => widget.onSecondaryTap;
  @override
  void Function(PhotoItem photo, List<PhotoItem> photos)? get _onInspect =>
      widget.onInspect;
  @override
  bool get _selectionMode => widget.selectionMode;
  @override
  String? get _orderContext => widget.orderContext;
  @override
  _PhotoOrderChanged? get _onOrderChanged => widget.onOrderChanged;
  @override
  bool get _showCaption => widget.showCaption;
  @override
  bool get _showFavorite => widget.showFavorite;
  @override
  bool get _showSelectionControls => widget.showSelectionControls;

  @override
  Widget build(BuildContext context) => _buildSliverJustified(
    context,
    header: widget.header,
    footer: widget.footer,
  );
}

sealed class _PhotoDayStreamEntry {
  const _PhotoDayStreamEntry();
}

final class _PhotoDayHeaderEntry extends _PhotoDayStreamEntry {
  const _PhotoDayHeaderEntry({required this.day, required this.isFirst});

  final _PreparedPhotoDayGroup day;
  final bool isFirst;
}

final class _PhotoDayRowEntry extends _PhotoDayStreamEntry {
  const _PhotoDayRowEntry({
    required this.day,
    required this.orderedPhotos,
    required this.row,
  });

  final _PreparedPhotoDayGroup day;
  final List<PhotoItem> orderedPhotos;
  final List<_SizedPhoto> row;
}

final class _PhotoDaySoloEntry extends _PhotoDayStreamEntry {
  const _PhotoDaySoloEntry({required this.day, required this.photo});

  final _PreparedPhotoDayGroup day;
  final PhotoItem photo;
}

final class _PhotoDayGapEntry extends _PhotoDayStreamEntry {
  const _PhotoDayGapEntry({required this.contextKey});

  final String contextKey;
}

/// 照片库按日分组单 Sliver 虚拟化流：
///
/// 将全部日期分组的日期头、等高排布行、单图行与组间距压平为单一 `SliverLayoutBuilder`
/// + `SliverList.builder`。无论照片库跨多少天（100~1000+ 天），`RenderViewport`
/// 每帧只需布局 1 个 Sliver 而非 3×N 个 Sliver 与 N 个 `SliverLayoutBuilder`，
/// 彻底消除大库在办公模式下的每帧视口遍历与布局开销。
class _SliverPhotoDayStream extends StatefulWidget {
  const _SliverPhotoDayStream({
    required this.days,
    required this.browsePhotos,
    required this.targetHeight,
    required this.selection,
    required this.selectionMode,
    required this.onActivate,
    required this.onToggleSelect,
    required this.onSelectMany,
    required this.onOrderChanged,
    required this.onResetOrder,
    this.firstHeaderTrailing,
    this.onToggleFavorite,
    this.onSecondaryTap,
    this.onInspect,
    this.hoverStateOf,
  });

  final List<_PreparedPhotoDayGroup> days;
  final List<PhotoItem> browsePhotos;
  final double targetHeight;
  final Set<String> selection;
  final bool selectionMode;
  final Widget? firstHeaderTrailing;
  final void Function(PhotoItem photo, List<PhotoItem> photos) onActivate;
  final ValueChanged<PhotoItem> onToggleSelect;
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final void Function(
    PhotoItem photo,
    List<PhotoItem> photos,
    Offset globalPosition,
  )?
  onSecondaryTap;
  final void Function(PhotoItem photo, List<PhotoItem> photos)? onInspect;
  final ValueChanged<List<PhotoItem>> onSelectMany;
  final _PhotoOrderChanged onOrderChanged;
  final ValueChanged<String> onResetOrder;
  final _PhotoDayHoverState Function(String contextKey)? hoverStateOf;

  @override
  State<_SliverPhotoDayStream> createState() => _SliverPhotoDayStreamState();
}

class _SliverPhotoDayStreamState extends State<_SliverPhotoDayStream>
    with
        TickerProviderStateMixin,
        _JustifiedPhotosStateMixin<_SliverPhotoDayStream> {
  final Map<String, _PhotoDayHoverState> _ownedHoverStates =
      <String, _PhotoDayHoverState>{};
  List<_PreparedPhotoDayGroup>? _cachedDays;
  double? _cachedStreamWidth;
  double? _cachedStreamHeight;
  List<String>? _cachedDragOrder;
  List<String>? _cachedSettlingOrder;
  String? _cachedDragContextKey;
  List<_PhotoDayStreamEntry>? _cachedEntries;

  @override
  List<PhotoItem> get _photos => widget.browsePhotos;
  @override
  double get _targetHeight => widget.targetHeight;
  @override
  Set<String> get _selection => widget.selection;
  @override
  void Function(PhotoItem photo, List<PhotoItem> photos) get _onActivate =>
      (photo, _) => widget.onActivate(photo, widget.browsePhotos);
  @override
  ValueChanged<PhotoItem> get _onToggleSelect => widget.onToggleSelect;
  @override
  ValueChanged<PhotoItem>? get _onToggleFavorite => widget.onToggleFavorite;
  @override
  void Function(PhotoItem photo, List<PhotoItem> photos, Offset globalPosition)?
  get _onSecondaryTap =>
      widget.onSecondaryTap == null
          ? null
          : (photo, _, globalPos) =>
              widget.onSecondaryTap!(photo, widget.browsePhotos, globalPos);
  @override
  void Function(PhotoItem photo, List<PhotoItem> photos)? get _onInspect =>
      widget.onInspect == null
          ? null
          : (photo, _) => widget.onInspect!(photo, widget.browsePhotos);
  @override
  bool get _selectionMode => widget.selectionMode;
  @override
  String? get _orderContext => _activeDragPayload?.contextKey;
  @override
  _PhotoOrderChanged? get _onOrderChanged => widget.onOrderChanged;
  @override
  bool get _showCaption => true;
  @override
  bool get _showFavorite => true;
  @override
  bool get _showSelectionControls => true;

  _PhotoDayHoverState _resolveHoverState(String contextKey) {
    final external = widget.hoverStateOf;
    if (external != null) {
      return external(contextKey);
    }
    return _ownedHoverStates.putIfAbsent(contextKey, _PhotoDayHoverState.new);
  }

  @override
  void dispose() {
    for (final state in _ownedHoverStates.values) {
      state.dispose();
    }
    _ownedHoverStates.clear();
    super.dispose();
  }

  List<_PhotoDayStreamEntry> _resolveEntries(double width) {
    final dragContextKey = _activeDragPayload?.contextKey;
    final cached = _cachedEntries;
    if (cached != null &&
        identical(_cachedDays, widget.days) &&
        _cachedStreamWidth == width &&
        _cachedStreamHeight == widget.targetHeight &&
        identical(_cachedDragOrder, _dragOrder) &&
        identical(_cachedSettlingOrder, _settlingOrder) &&
        _cachedDragContextKey == dragContextKey) {
      return cached;
    }
    final entries = <_PhotoDayStreamEntry>[];
    for (var i = 0; i < widget.days.length; i += 1) {
      final day = widget.days[i];
      final ordered = _resolveOrderedPhotosFor(
        day.photos,
        contextKey: day.contextKey,
      );
      entries.add(_PhotoDayHeaderEntry(day: day, isFirst: i == 0));
      if (ordered.length == 1) {
        entries.add(_PhotoDaySoloEntry(day: day, photo: ordered.first));
      } else if (ordered.length > 1) {
        final rows = _layout(width, ordered);
        for (final row in rows) {
          entries.add(
            _PhotoDayRowEntry(day: day, orderedPhotos: ordered, row: row),
          );
        }
      }
      entries.add(_PhotoDayGapEntry(contextKey: day.contextKey));
    }
    _cachedDays = widget.days;
    _cachedStreamWidth = width;
    _cachedStreamHeight = widget.targetHeight;
    _cachedDragOrder = _dragOrder;
    _cachedSettlingOrder = _settlingOrder;
    _cachedDragContextKey = dragContextKey;
    _cachedEntries = entries;
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final isReordering = _draggedPhotoId != null;
    final selectionActive = _selection.isNotEmpty || _selectionMode;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final entries = _resolveEntries(width);
        return SliverList.builder(
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            return switch (entry) {
              _PhotoDayHeaderEntry(:final day, :final isFirst) => () {
                final hoverState = _resolveHoverState(day.contextKey);
                final selectedCount =
                    _selection.isEmpty
                        ? 0
                        : day.photos
                            .where((photo) => _selection.contains(photo.id))
                            .length;
                return Semantics(
                  key: ValueKey<String>('photo-day-head-${day.contextKey}'),
                  container: true,
                  child: _PhotoDayHeaderHost(
                    hoverState: hoverState,
                    ownsHoverState: false,
                    label: day.label,
                    count: day.photos.length,
                    selectedCount: selectedCount,
                    selectionActive: selectionActive,
                    onToggleDay: () => widget.onSelectMany(day.photos),
                    onReset:
                        day.hasCustomOrder
                            ? () => widget.onResetOrder(day.contextKey)
                            : null,
                    trailing: isFirst ? widget.firstHeaderTrailing : null,
                  ),
                );
              }(),
              _PhotoDaySoloEntry(:final day, :final photo) => () {
                final hoverState = _resolveHoverState(day.contextKey);
                return MouseRegion(
                  cursor: SystemMouseCursors.basic,
                  onEnter: (_) => hoverState.enter(),
                  onExit: (_) => hoverState.exit(),
                  child: _soloLayout(context, photo, width, selectionActive),
                );
              }(),
              _PhotoDayRowEntry(:final day, :final orderedPhotos, :final row) =>
                () {
                  final hoverState = _resolveHoverState(day.contextKey);
                  return _buildJustifiedRow(
                    context,
                    row,
                    orderedPhotos,
                    rowWidth: width,
                    dpr: dpr,
                    isReordering:
                        isReordering &&
                        _activeDragPayload?.contextKey == day.contextKey,
                    selectionActive: selectionActive,
                    orderContextOverride: day.contextKey,
                    rowHoverEnter: hoverState.enter,
                    rowHoverExit: hoverState.exit,
                  );
                }(),
              _PhotoDayGapEntry(:final contextKey) => SizedBox(
                key: ValueKey<String>('photo-day-gap-$contextKey'),
                height: 34,
              ),
            };
          },
        );
      },
    );
  }
}
