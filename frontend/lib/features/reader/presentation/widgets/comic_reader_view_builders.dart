part of 'comic_reader_view.dart';

/// 漫画阅读器的内容构建与单页/双页槽位装配。
extension _ComicReaderViewBuilders on ComicReaderViewState {
  /// 全舞台滚轮统一接管：注册 pointerSignalResolver 彻底阻止 InteractiveViewer 劫持普通滚轮。
  /// - 按住 Ctrl/Meta：执行焦点缩放；
  /// - 未按 Ctrl/Meta 且未放大（!_imageZoomed）：执行 320ms 节流翻页（兼容 dx/dy）；
  /// - 未按 Ctrl/Meta 且已放大：静默消费事件，防止误缩放或误翻页。
  void _handleComicPointerSignal(
    PointerSignalEvent event,
    int slotIndex,
    Size slotSize, {
    BuildContext? viewportContext,
  }) {
    if (event is! PointerScrollEvent && event is! PointerScaleEvent) return;
    final hardware = HardwareKeyboard.instance;
    final isZoomModifier = hardware.isControlPressed || hardware.isMetaPressed;
    Offset? viewportFocal;
    final renderObj = viewportContext?.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      viewportFocal = renderObj.globalToLocal(event.position);
    }

    if (event is PointerScaleEvent) {
      GestureBinding.instance.pointerSignalResolver.register(event, (_) {
        if (!mounted || !isZoomModifier) return;
        _applyZoomScaleToSlot(
          slotIndex,
          _currentZoomScale * event.scale,
          focalPoint: viewportFocal ?? event.localPosition,
          viewportSize: slotSize,
        );
      });
      return;
    }

    final scrollEvent = event as PointerScrollEvent;
    final dx = scrollEvent.scrollDelta.dx;
    final dy = scrollEvent.scrollDelta.dy;
    final primaryDelta = dy.abs() >= dx.abs() ? dy : dx;

    GestureBinding.instance.pointerSignalResolver.register(scrollEvent, (_) {
      if (!mounted) return;
      if (isZoomModifier) {
        _handleCtrlWheelZoom(
          scrollEvent,
          slotIndex,
          slotSize,
          focalPoint: viewportFocal,
        );
        return;
      }
      if (_imageZoomed) return;
      if (primaryDelta.abs() < 24) return;
      final now = DateTime.now();
      final last = _lastWheelAt;
      if (last != null &&
          now.difference(last) < ComicReaderViewState._wheelThrottle) {
        return;
      }
      _lastWheelAt = now;
      _turnSlotByDelta(primaryDelta > 0 ? 1 : -1);
    });
  }

  /// 构建漫画内容。
  Widget _buildContent({
    required List<_ComicSpreadSlot> slots,
    required int activeSlotIndex,
    required bool useSpread,
    required bool isBookmarked,
    required Color pageSurfaceBg,
    ComicReadingMode? effectiveMode,
  }) {
    final mode = effectiveMode ?? _readingMode;
    if (_totalPages <= 0) {
      return Center(
        child: Text(
          AppLocalizations.of(context).readerNoContent,
          style: TextStyle(color: _settings.onSurfaceVariantColor),
        ),
      );
    }
    if (mode == ComicReadingMode.scroll) {
      return ReaderTapDetector(
        onTap: _handleScrollContentTap,
        child: _buildScrollMode(pageSurfaceBg),
      );
    }
    if (mode == ComicReadingMode.book) {
      return _buildBookMode(
        slots: slots,
        activeSlotIndex: activeSlotIndex,
        useSpread: useSpread,
        isBookmarked: isBookmarked,
        pageSurfaceBg: pageSurfaceBg,
      );
    }
    return _buildSwipeMode(
      slots: slots,
      activeSlotIndex: activeSlotIndex,
      useSpread: useSpread,
      isBookmarked: isBookmarked,
      pageSurfaceBg: pageSurfaceBg,
    );
  }

  /// 竖向连续滚动模式。
  Widget _buildScrollMode(Color pageSurfaceBg) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(
          constraints.maxWidth,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height,
        );
        final layout = _resolveLayout(viewport);
        _layoutIndex.updateContentWidth(layout.contentWidth);
        final mediaPad = MediaQuery.paddingOf(context);
        return ListView.builder(
          controller: _scrollController,
          padding: EdgeInsets.fromLTRB(
            layout.horizontalPadding,
            math.max(_displaySettings.pageGap, mediaPad.top + 72),
            layout.horizontalPadding,
            math.max(_displaySettings.pageGap, mediaPad.bottom + 88),
          ),
          itemCount: _totalPages,
          itemBuilder: (context, index) {
            final page = _pages[index];
            return Center(
              child: SizedBox(
                width: layout.contentWidth,
                child: Padding(
                  padding: EdgeInsets.only(bottom: _displaySettings.pageGap),
                  child: ComicPageImage(
                    page: page,
                    itemId: widget.itemId,
                    surfaceColor: pageSurfaceBg,
                    layout: ComicPageImageLayout.continuous,
                    quarterTurns: _quarterTurnsForPage(page),
                    onIntrinsicSizeResolved: _onPageIntrinsicSizeResolved,
                    onLayout:
                        (pageIndex, height) => _onPageLayout(
                          pageIndex,
                          height + _displaySettings.pageGap,
                        ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// 客户端首帧解码实测像素尺寸回填：无元数据宽图在回填后自动重算双页槽位，
  /// 且在首次获得内页（`i >= 1`）真实比例时收敛一次 Book 宽高比，
  /// 避免沿用较宽封面比例导致内页两侧露边，同时杜绝后续翻页反复重建闪烁。
  void _onPageIntrinsicSizeResolved(int pageIndex, Size size) {
    if (!mounted || pageIndex < 0 || pageIndex >= _totalPages) return;
    if (size.width <= 0 || size.height <= 0) return;
    final page = _pages[pageIndex];
    final prev = _resolvedPageSizes[page.id];
    if (prev != null &&
        (prev.width - size.width).abs() < 1.0 &&
        (prev.height - size.height).abs() < 1.0) {
      return;
    }
    final wasWide = _isWideSpreadPage(page);
    final hadInteriorAspect =
        _readingMode == ComicReadingMode.book && _hasKnownInteriorAspect();
    _resolvedPageSizes[page.id] = size;
    final nowWide = _isWideSpreadPage(page);
    final gainedInteriorAspect =
        _readingMode == ComicReadingMode.book &&
        !hadInteriorAspect &&
        pageIndex > 0 &&
        !nowWide;
    final gainedCoverOnlyAspect =
        _readingMode == ComicReadingMode.book &&
        !hadInteriorAspect &&
        _totalPages == 1 &&
        prev == null &&
        (page.width == null || page.height == null);
    if (wasWide != nowWide || gainedInteriorAspect || gainedCoverOnlyAspect) {
      _update(() {});
    }
  }

  bool _hasKnownInteriorAspect() {
    for (var i = 1; i < _pages.length; i++) {
      final page = _pages[i];
      if (!_isWideSpreadPage(page) && _resolvePageAspect(page) != null) {
        return true;
      }
    }
    return false;
  }

  /// 按整卷漫画内页（跳过通常偏宽的 `i = 0` 封面页）非宽图单页宽高比的中位数计算
  /// 仿真 Book 书壳固定比例：既紧密贴合整卷漫画内页消除左右多余色边，又确保翻页
  /// 过程中书壳尺寸恒定，不触发快照清空与闪烁重建。
  double _resolveBookAspect({required bool useSpread}) {
    final interiorAspects = <double>[];
    for (var i = 1; i < _pages.length; i++) {
      final page = _pages[i];
      if (!_isWideSpreadPage(page)) {
        final aspect = _resolvePageAspect(page);
        if (aspect != null) {
          interiorAspects.add(aspect);
        }
      }
    }
    double? singleAspect;
    if (interiorAspects.isNotEmpty) {
      interiorAspects.sort();
      singleAspect = interiorAspects[interiorAspects.length ~/ 2];
    } else if (_pages.isNotEmpty && !_isWideSpreadPage(_pages.first)) {
      singleAspect = _resolvePageAspect(_pages.first);
    }
    if (singleAspect == null) {
      return useSpread ? 1.28 : 0.64;
    }
    if (useSpread) {
      return (singleAspect * 2.0).clamp(1.05, 1.85);
    }
    return singleAspect.clamp(0.55, 0.95);
  }

  double? _resolvePageAspect(ComicPage page) {
    final resolved = _resolvedPageSizes[page.id];
    final rawW = resolved?.width ?? page.width?.toDouble();
    final rawH = resolved?.height ?? page.height?.toDouble();
    if (rawW == null || rawH == null || rawW <= 0 || rawH <= 0) {
      return null;
    }
    final oddTurn = _quarterTurnsForPage(page).isOdd;
    final w = oddTurn ? rawH : rawW;
    final h = oddTurn ? rawW : rawH;
    return w / h;
  }

  /// Book 3D 仿真翻页模式：
  /// - 双页模式直接走 `ReaderPageView(spread: true, seamlessSpine: true, bookmarkOnLeft: _isRtl, fullSurfaceDrag: true)`，
  ///   将 `_ComicSpreadSlot` 映射为 `slots.length * 2` 虚拟叶序列，实现真半页 3D 卷翻、封面封里与宽图左右无缝拆分；
  /// - 单页模式使用 `ReaderSinglePageBookShell` 包裹精装书壳；
  /// - 整体接入 `InteractiveViewer` 缩放（放大 `> 1.02` 锁翻页拖拽交由平移，复位恢复）。
  Widget _buildBookMode({
    required List<_ComicSpreadSlot> slots,
    required int activeSlotIndex,
    required bool useSpread,
    required bool isBookmarked,
    required Color pageSurfaceBg,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(
          constraints.maxWidth,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height,
        );
        // 平板竖屏在 Book 模式下同样留足 64dp 左右外距，确保 48×48 悬浮箭头落在书壳外侧。
        final horizontalInset =
            viewport.width >= 960 ? 88.0 : (viewport.width > 760 ? 64.0 : 16.0);
        // 宽屏顶部留出 68px，避开 64px 顶栏并杜绝右侧抽屉打开时顶部露白条。
        final verticalInset =
            viewport.width >= 960 ? 68.0 : (useSpread ? 36.0 : 24.0);
        final availW = math.max(240.0, viewport.width - horizontalInset * 2);
        final availH = math.max(320.0, viewport.height - verticalInset * 2);
        final maxBookW = useSpread ? 1280.0 : 720.0;
        final targetAspect = _resolveBookAspect(useSpread: useSpread);
        var bookW = math.min(availW, maxBookW);
        var bookH = bookW / targetAspect;
        if (bookH > availH) {
          bookH = availH;
          bookW = math.min(availW, bookH * targetAspect);
        }

        final imageFit = _resolveImageBoxFit();
        final isLightCanvas = _displaySettings.resolveIsLightCanvas(
          Theme.of(context).brightness == Brightness.light,
        );
        final deskBg =
            isLightCanvas
                ? ReaderReadingPalette.comicLight.bookDesk
                : _controlSettings.bookDeskColor;
        final contentRevision = Object.hash(
          useSpread,
          _displaySettings.imageFit,
          _isRtl,
          _controlSettings.palette.id,
          pageSurfaceBg.toARGB32(),
          _rotationRevision,
          slots.length,
        );

        Widget buildLeafImage(
          int pageIndex, {
          required AlignmentGeometry alignment,
          required bool forSnapshot,
          required String slotTag,
          BoxFit? fitOverride,
          String keySuffix = '',
        }) {
          final page = _pages[pageIndex];
          final tracker = forSnapshot ? _ComicSnapshotSlotTracker(1) : null;
          // 实景页使用稳定槽位 Key（不绑定 page.id），翻页时复用同一 State 与
          // Image.memory(gaplessPlayback: true)，彻底消除翻页落地瞬间卸载重建闪烁。
          return Builder(
            builder:
                (leafContext) => ComicPageImage(
                  key: ValueKey(
                    forSnapshot
                        ? 'comic-book-snap-${page.id}$keySuffix'
                        : 'comic-book-slot-$slotTag$keySuffix',
                  ),
                  page: page,
                  itemId: widget.itemId,
                  surfaceColor: pageSurfaceBg,
                  layout: ComicPageImageLayout.paged,
                  fit: fitOverride ?? imageFit,
                  alignment: alignment,
                  quarterTurns: _quarterTurnsForPage(page),
                  onIntrinsicSizeResolved:
                      forSnapshot ? null : _onPageIntrinsicSizeResolved,
                  onFirstFramePainted:
                      tracker == null
                          ? null
                          : () => tracker.markPainted(leafContext),
                ),
          );
        }

        /// 双页虚拟叶映射：`slotIndex = leafIndex ~/ 2`, `isSecondLeaf = leafIndex.isOdd`。
        Widget? buildSpreadLeaf(int leafIndex, {bool forSnapshot = false}) {
          if (leafIndex < 0) return null;
          final slotIndex = leafIndex ~/ 2;
          if (slotIndex < 0 || slotIndex >= slots.length) return null;
          final isSecondLeaf = leafIndex.isOdd;
          final slot = slots[slotIndex];
          if (slot.pageIndices.isEmpty) return null;

          // LTR: leaf(0) 在物理左叶、leaf(1) 在物理右叶；
          // RTL: ReaderPageView 将 idx 放物理右叶、idx+1 放物理左叶。
          final isPhysicalLeft = _isRtl ? isSecondLeaf : !isSecondLeaf;
          final slotTag = isPhysicalLeft ? 'left' : 'right';
          final spineAlignment =
              isPhysicalLeft ? Alignment.centerRight : Alignment.centerLeft;

          // 1. 宽图跨页槽：ClipRect + Align + FractionallySizedBox(widthFactor: 2.0) 无缝拆成左右两半。
          if (slot.isWideSpread) {
            final pageIndex = slot.pageIndices.first;
            return ClipRect(
              child: Align(
                alignment:
                    isPhysicalLeft
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 2.0,
                  heightFactor: 1.0,
                  child: buildLeafImage(
                    pageIndex,
                    alignment: Alignment.center,
                    fitOverride: imageFit,
                    forSnapshot: forSnapshot,
                    slotTag: slotTag,
                    keySuffix: isPhysicalLeft ? '-wide-l' : '-wide-r',
                  ),
                ),
              ),
            );
          }

          // 2. 常规双页槽：leaf(0) 为第一页、leaf(1) 为第二页，向中缝贴合。
          if (slot.pageIndices.length == 2) {
            final pageIndex =
                isSecondLeaf ? slot.pageIndices[1] : slot.pageIndices[0];
            return buildLeafImage(
              pageIndex,
              alignment: spineAlignment,
              forSnapshot: forSnapshot,
              slotTag: slotTag,
            );
          }

          // 3. 封面槽（i == 0）或末尾落单单页槽：首读叶放主画面，对侧铺设柔和封里纸面。
          if (isSecondLeaf) {
            return _ComicEndpaperLeaf(
              surfaceColor: pageSurfaceBg,
              deskColor: deskBg,
              forSnapshot: forSnapshot,
            );
          }
          return buildLeafImage(
            slot.pageIndices.first,
            alignment: spineAlignment,
            forSnapshot: forSnapshot,
            slotTag: slotTag,
          );
        }

        /// 单页 Book 模式槽位：复用 `ReaderSinglePageBookShell` 精装书壳。
        Widget? buildSingleBookSlot(int slotIndex, {bool forSnapshot = false}) {
          if (slotIndex < 0 || slotIndex >= slots.length) return null;
          final slot = slots[slotIndex];
          if (slot.pageIndices.isEmpty) return null;
          final lastSlot = slots.length <= 1 ? 1 : slots.length - 1;
          final rawProgress = (slotIndex / lastSlot).clamp(0.0, 1.0);
          return ReaderSinglePageBookShell(
            surfaceColor: pageSurfaceBg,
            paperEdgeColor: _controlSettings.paperEdgeColor,
            deskColor: deskBg,
            progress: rawProgress,
            bookmarked: !forSnapshot && isBookmarked,
            bookmarkOnLeft: _isRtl,
            stackOnLeft: _isRtl,
            showPaperGrain: false,
            child: buildLeafImage(
              slot.pageIndices.first,
              alignment: Alignment.center,
              forSnapshot: forSnapshot,
              slotTag: 'single',
            ),
          );
        }

        final pageView =
            useSpread
                ? ReaderPageView(
                  key: ValueKey('comic-book-spread-view-${widget.itemId}'),
                  turnMode: PageTurnMode.cover,
                  reverse: _isRtl,
                  dragEnabled: !_imageZoomed,
                  allowMouseDrag: true,
                  handlePointerSignal: false,
                  fullSurfaceDrag: true,
                  spread: true,
                  seamlessSpine: true,
                  bookmarkOnLeft: _isRtl,
                  deskColor: deskBg,
                  showPaperGrain: false,
                  surfaceColor: pageSurfaceBg,
                  paperEdgeColor: _controlSettings.paperEdgeColor,
                  bookmarked: isBookmarked,
                  controller: _pageTurnController,
                  prepareSnapshotPage:
                      (leafIndex) => _prepareComicSpreadLeafSnapshot(
                        leafIndex,
                        slots: slots,
                        bookLogicalWidth: bookW,
                      ),
                  contentRevision: contentRevision,
                  state: PagedState(
                    chapterId: widget.itemId,
                    pageIndex: activeSlotIndex * 2,
                    pageCount: slots.length * 2,
                    hasMore: false,
                  ),
                  pageBuilder: (leafIndex) => buildSpreadLeaf(leafIndex),
                  snapshotPageBuilder:
                      (leafIndex) =>
                          buildSpreadLeaf(leafIndex, forSnapshot: true),
                  callbacks: _ComicPageTurnCallbacks(
                    onPageChangedFn: (newLeafIndex) {
                      final newSlotIndex = newLeafIndex ~/ 2;
                      if (newSlotIndex < 0 || newSlotIndex >= slots.length) {
                        return;
                      }
                      _resetOffscreenSlotTransforms(newSlotIndex);
                      _onPageChanged(slots[newSlotIndex].startPageIndex);
                    },
                    onToggleControlsFn: _toggleControls,
                  ),
                )
                : ReaderPageView(
                  key: ValueKey('comic-book-single-view-${widget.itemId}'),
                  turnMode: PageTurnMode.cover,
                  reverse: _isRtl,
                  dragEnabled: !_imageZoomed,
                  allowMouseDrag: true,
                  handlePointerSignal: false,
                  fullSurfaceDrag: true,
                  spread: false,
                  seamlessSpine: true,
                  bookmarkOnLeft: _isRtl,
                  deskColor: deskBg,
                  showPaperGrain: false,
                  surfaceColor: pageSurfaceBg,
                  paperEdgeColor: _controlSettings.paperEdgeColor,
                  bookmarked: isBookmarked,
                  controller: _pageTurnController,
                  prepareSnapshotPage:
                      (slotIndex) => _prepareComicSingleSlotSnapshot(
                        slotIndex,
                        slots: slots,
                        slotLogicalWidth: bookW,
                      ),
                  contentRevision: contentRevision,
                  state: PagedState(
                    chapterId: widget.itemId,
                    pageIndex: activeSlotIndex,
                    pageCount: slots.length,
                    hasMore: false,
                  ),
                  pageBuilder: (slotIndex) => buildSingleBookSlot(slotIndex),
                  snapshotPageBuilder:
                      (slotIndex) =>
                          buildSingleBookSlot(slotIndex, forSnapshot: true),
                  callbacks: _ComicPageTurnCallbacks(
                    onPageChangedFn: (newSlotIndex) {
                      if (newSlotIndex < 0 || newSlotIndex >= slots.length) {
                        return;
                      }
                      _resetOffscreenSlotTransforms(newSlotIndex);
                      _onPageChanged(slots[newSlotIndex].startPageIndex);
                    },
                    onToggleControlsFn: _toggleControls,
                  ),
                );

        final zoomController = _controllerForSlot(activeSlotIndex);
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onDoubleTapDown:
              (details) => _lastDoubleTapLocalPosition = details.localPosition,
          onDoubleTap: () => _handlePagedDoubleTap(activeSlotIndex, viewport),
          child: InteractiveViewer(
            transformationController: zoomController,
            minScale: 1.0,
            maxScale: 4.0,
            panEnabled: _imageZoomed || _displaySettings.imageFit != 'contain',
            scaleEnabled: !isDesktopPlatform,
            trackpadScrollCausesScale: false,
            onInteractionUpdate: (_) => _syncSlotZoomScale(activeSlotIndex),
            onInteractionEnd: (_) => _syncSlotZoomScale(activeSlotIndex),
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerSignal:
                  (event) => _handleComicPointerSignal(
                    event,
                    activeSlotIndex,
                    viewport,
                    viewportContext: context,
                  ),
              child: SizedBox.expand(
                child: Center(
                  child: SizedBox(width: bookW, height: bookH, child: pageView),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Swipe 水平滑动模式：保留双页槽位、0px 无缝跨页与每页独立 `InteractiveViewer` 缩放。
  Widget _buildSwipeMode({
    required List<_ComicSpreadSlot> slots,
    required int activeSlotIndex,
    required bool useSpread,
    required bool isBookmarked,
    required Color pageSurfaceBg,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(
          constraints.maxWidth,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height,
        );
        final layout = _resolveLayout(viewport);
        return ReaderPageView(
          key: ValueKey('comic-swipe-view-${widget.itemId}'),
          turnMode: PageTurnMode.slide,
          reverse: _isRtl,
          dragEnabled: !_imageZoomed,
          allowMouseDrag: true,
          handlePointerSignal: false,
          spread: false,
          showPaperGrain: false,
          surfaceColor: pageSurfaceBg,
          paperEdgeColor: _controlSettings.paperEdgeColor,
          bookmarked: isBookmarked,
          controller: _pageTurnController,
          contentRevision: Object.hash(
            useSpread,
            _displaySettings.imageFit,
            _isRtl,
            _controlSettings.palette.id,
            pageSurfaceBg.toARGB32(),
            _rotationRevision,
          ),
          state: PagedState(
            chapterId: widget.itemId,
            pageIndex: activeSlotIndex,
            pageCount: slots.length,
            hasMore: false,
          ),
          pageBuilder: (slotIndex) {
            if (slotIndex < 0 || slotIndex >= slots.length) return null;
            return _buildSlotPage(
              slotIndex: slotIndex,
              slot: slots[slotIndex],
              layout: layout,
              slotSize: viewport,
              pageSurfaceBg: pageSurfaceBg,
              interactive: true,
            );
          },
          snapshotPageBuilder: (slotIndex) {
            if (slotIndex < 0 || slotIndex >= slots.length) return null;
            return _buildSlotPage(
              slotIndex: slotIndex,
              slot: slots[slotIndex],
              layout: layout,
              slotSize: viewport,
              pageSurfaceBg: pageSurfaceBg,
              interactive: false,
            );
          },
          callbacks: _ComicPageTurnCallbacks(
            onPageChangedFn: (newSlotIndex) {
              if (newSlotIndex < 0 || newSlotIndex >= slots.length) return;
              _resetOffscreenSlotTransforms(newSlotIndex);
              _onPageChanged(slots[newSlotIndex].startPageIndex);
            },
            onToggleControlsFn: _toggleControls,
          ),
        );
      },
    );
  }

  /// 桌面端顶部边框区域双击切换窗口最大化/还原，其余区域双击切换页面缩放。
  void _handlePagedDoubleTap(int slotIndex, Size viewport) {
    final pos = _lastDoubleTapLocalPosition;
    if (isDesktopPlatform &&
        pos != null &&
        !ref.read(windowChromeControllerProvider).isFullscreen) {
      final topBorderHeight = viewport.width >= 960 ? 46.0 : 28.0;
      if (pos.dy < topBorderHeight) {
        unawaited(
          ref.read(windowChromeControllerProvider.notifier).toggleMaximize(),
        );
        return;
      }
    }
    _toggleDoubleTapZoom(slotIndex, viewport);
  }

  /// 构建 Swipe 模式的单页或双页跨页内容（支持 LTR/RTL 拼合顺序、0px 无缝跨页、图片适应模式、旋转与独立缩放）。
  Widget _buildSlotPage({
    required int slotIndex,
    required _ComicSpreadSlot slot,
    required ComicReaderLayout layout,
    required Size slotSize,
    required Color pageSurfaceBg,
    required bool interactive,
  }) {
    final indices = slot.pageIndices;
    final orderedIndices =
        indices.length == 2 && _isRtl ? [indices[1], indices[0]] : indices;
    final imageFit = _resolveImageBoxFit();

    Widget buildFittedImage(
      int pageIndex, {
      AlignmentGeometry alignment = Alignment.center,
    }) {
      final page = _pages[pageIndex];
      return ComicPageImage(
        key: ValueKey('comic-swipe-page-${page.id}'),
        page: page,
        itemId: widget.itemId,
        surfaceColor: pageSurfaceBg,
        layout: ComicPageImageLayout.paged,
        fit: imageFit,
        alignment: alignment,
        quarterTurns: _quarterTurnsForPage(page),
        onIntrinsicSizeResolved:
            interactive ? _onPageIntrinsicSizeResolved : null,
      );
    }

    final Widget composed =
        orderedIndices.length == 1
            ? buildFittedImage(orderedIndices.first)
            : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: buildFittedImage(
                    orderedIndices[0],
                    alignment: Alignment.centerRight,
                  ),
                ),
                Expanded(
                  child: buildFittedImage(
                    orderedIndices[1],
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ],
            );

    final padded = Padding(padding: layout.pagedPadding, child: composed);
    if (!interactive) {
      return ColoredBox(color: pageSurfaceBg, child: padded);
    }

    final fitMode = _displaySettings.imageFit;
    // fitWidth / fitHeight / original 模式下图片在单轴或双轴超出视口，
    // 不能用 SizedBox.expand 锁死尺寸，改由滚动视图或宽松约束支持 1x 平移浏览。
    final Widget fitChild = switch (fitMode) {
      'fitWidth' => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: slotSize.width,
            maxWidth: slotSize.width,
            minHeight: slotSize.height,
          ),
          child: padded,
        ),
      ),
      'fitHeight' => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: slotSize.height,
            maxHeight: slotSize.height,
            minWidth: slotSize.width,
          ),
          child: padded,
        ),
      ),
      'original' => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: slotSize.width,
              minHeight: slotSize.height,
            ),
            child: padded,
          ),
        ),
      ),
      _ => SizedBox.expand(child: padded),
    };

    final controller = _controllerForSlot(slotIndex);
    return Builder(
      builder:
          (slotContext) => GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTapDown:
                (details) =>
                    _lastDoubleTapLocalPosition = details.localPosition,
            onDoubleTap: () => _handlePagedDoubleTap(slotIndex, slotSize),
            child: InteractiveViewer(
              transformationController: controller,
              minScale: 1.0,
              maxScale: 4.0,
              panEnabled: _imageZoomed || fitMode != 'contain',
              scaleEnabled: !isDesktopPlatform,
              trackpadScrollCausesScale: false,
              onInteractionUpdate: (_) => _syncSlotZoomScale(slotIndex),
              onInteractionEnd: (_) => _syncSlotZoomScale(slotIndex),
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerSignal:
                    (event) => _handleComicPointerSignal(
                      event,
                      slotIndex,
                      slotSize,
                      viewportContext: slotContext,
                    ),
                child: fitChild,
              ),
            ),
          ),
    );
  }
}
