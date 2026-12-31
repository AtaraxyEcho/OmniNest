part of 'reader_view_page.dart';

/// 阅读器页面的构建段：骨架、层级栈、面板与顶底栏都在此组装，
/// 状态与命令分别住在 `reader_view_page_commands.dart`。
extension _ReaderViewPageBuild on _ReaderViewPageState {
  // ── Build ──

  Widget _buildReaderSkeleton() {
    final canvasColor = _settings.readerCanvasColorFor(
      MediaQuery.sizeOf(context),
    );
    return Scaffold(
      backgroundColor: canvasColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(child: ReaderContentSkeleton(settings: _settings)),
          ),
          Positioned(
            top: MediaQuery.viewPaddingOf(context).top + 8,
            left: 12,
            child: IconButton(
              tooltip: AppLocalizations.of(context).coreBack,
              onPressed: handleReaderExit,
              icon: Icon(
                Icons.arrow_back_rounded,
                color: _settings.onSurfaceColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReader(ReaderItemDetail detail, ReaderChapterContent content) {
    // 管理员在阅读管理页切换神经语音开关或音色后，已打开的阅读页即时热刷新引擎配置。
    ref.listen<AsyncValue<ReaderTtsConfigStatus>>(
      readerTtsConfigStatusProvider,
      (_, next) {
        final ctrl = _ttsController;
        if (ctrl != null && next.hasValue) {
          unawaited(ctrl.refreshEngineConfig());
        }
      },
    );
    _annotationHandler?.chapters =
        _contentLoader?.allChapters ?? detail.chapters;

    return Focus(
      autofocus: true,
      onKeyEvent:
          (node, event) => _handleReaderKeyEvent(event, detail, content),
      child: _buildReaderStack(detail, content),
    );
  }

  Widget _buildReaderStack(
    ReaderItemDetail detail,
    ReaderChapterContent content,
  ) {
    final viewport = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.viewPaddingOf(context);
    final metrics = resolveViewportMetrics(
      viewportOverride: viewport,
      safePaddingOverride: safePadding,
    );
    final useBookDesk = metrics.usesBookSpreadShell;
    final canvasColor =
        useBookDesk ? _settings.bookDeskColor : _settings.surfaceColor;
    // 样例 ReaderFocus 皮肤只在移动壳层形态启用（Android/手机浏览器/
    // 桌面窄窗）；桌面宽窗维持工位实底 chrome。
    final sampleChrome = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: viewport.width,
    );
    final readerLayout = ReaderControlLayout.resolve(
      viewport: viewport,
      fontSize: _settings.fontSize,
      textScale: FontScaleScope.systemScalerOf(context).scale(1),
    );
    final screenWidth = viewport.width;
    final contentWidth = math.min(screenWidth, readerLayout.contentFrameWidth);
    final offset = (screenWidth - contentWidth) / 2;
    // 滚动模式全视口由正文承接，不再计算边距侧按热区。
    final animationsDisabled = MediaQuery.disableAnimationsOf(context);
    final chromeLayout = ReaderChromeLayout.resolve(
      immersiveMode: _settings.immersiveMode,
      isPageMode: _isPageMode,
      // 本页 body 未套 SafeArea（全屏排版），正文自行兜底刘海与手势条。
      safePadding: MediaQuery.viewPaddingOf(context),
    );

    return Stack(
      children: [
        // 内容层（z=1）+ 护眼暖色与亮度滤镜（z=2，严格置于顶底栏与浮层面板之下）。
        Positioned.fill(
          key: const Key('readerContentViewportPadding'),
          child: ReaderComfortFilter(
            brightness: _settings.brightness,
            warmth: _settings.warmth,
            // 舞台背景平滑渐变 + 新模式单向进场柔化过渡（绝不同时保留两棵带 ScrollController 的子树）
            child: AnimatedContainer(
              duration:
                  animationsDisabled
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              decoration:
                  useBookDesk
                      ? BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.2),
                          radius: 1.1,
                          colors: [
                            Color.lerp(
                              _settings.bookDeskColor,
                              Colors.white,
                              0.12,
                            )!,
                            _settings.bookDeskColor,
                          ],
                          stops: const [0.0, 0.70],
                        ),
                      )
                      : BoxDecoration(color: _settings.surfaceColor),
              child: FontScaleScope.withSystemScaleOnly(
                context: context,
                child: _ReaderModeTransition(
                  modeKey:
                      'mode-${_settings.readingMode}-${_settings.pageTurnMode}',
                  animationsDisabled: animationsDisabled,
                  child: ReaderTtsHighlightScope(
                    highlightListenable: _ttsController?.highlightListenable,
                    accentColor: _settings.accentColor,
                    child: _buildContent(content, detail),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Book 模式左右悬浮圆形翻页箭头（对齐样例 `.bk-arrow.l / .r`，>760px 启用）
        if (useBookDesk && viewport.width > 760) ...[
          Positioned(
            key: const ValueKey('readerBookPrevArrow'),
            left: 20,
            top: 0,
            bottom: 0,
            child: Center(
              child: _BookFloatingArrow(
                icon: Icons.chevron_left_rounded,
                tooltip: AppLocalizations.of(context).readerPreviousPage,
                onTap: () {
                  if (_selectionActive) clearReaderSelection();
                  _pageTurnController.previous();
                },
              ),
            ),
          ),
          Positioned(
            key: const ValueKey('readerBookNextArrow'),
            right: 20,
            top: 0,
            bottom: 0,
            child: Center(
              child: _BookFloatingArrow(
                icon: Icons.chevron_right_rounded,
                tooltip: AppLocalizations.of(context).readerNextPage,
                onTap: () {
                  if (_selectionActive) clearReaderSelection();
                  _pageTurnController.next();
                },
              ),
            ),
          ),
        ],
        // 本章图片降级计数提示：控制栏展开时让位，关闭后只在本章内静音。
        if (!_showControls &&
            _dismissedImageBudgetChapterId != _currentChapterId &&
            shouldShowImageBudgetNotice(content.droppedImageCount))
          Positioned(
            key: const ValueKey('readerImageBudgetNotice'),
            top: MediaQuery.viewPaddingOf(context).top + 8,
            left: offset,
            right: offset,
            child: ReaderImageBudgetNotice(
              count: content.droppedImageCount ?? 0,
              settings: _settings,
              label: AppLocalizations.of(
                context,
              ).readerImagesNotLoaded(content.droppedImageCount!),
              hint: AppLocalizations.of(context).readerImagesNotLoadedHint,
              dismissTooltip: AppLocalizations.of(context).coreClose,
              onDismiss:
                  () => _updateState(
                    () => _dismissedImageBudgetChapterId = _currentChapterId,
                  ),
            ),
          ),
        // 进度恢复加载遮罩：常驻并在定位完成后 160ms 柔和淡出，消除硬切卸载闪烁
        // 内容未加载时 skeleton 已有加载指示器，不重复显示
        Positioned.fill(
          key: const ValueKey('readerDeferredRestoreOverlay'),
          child: ReaderDeferredRestoreOverlay(
            settings: _settings,
            visible: _isRestoringProgress && _cachedContent != null,
          ),
        ),
        // 滚动模式对齐样例 ReaderView.tsx:419：不再在左右边距叠加 SideTapZone，
        // 全视口交由 ListView 响应滚轮与触控，仅中央 30%-70% 单击切换控制栏。
        // 顶栏和底栏只占自己的几何范围。正文必须一直保留指针命中，才能在
        // chrome 首次显示时继续左右翻页、上下滚动；正文的中心点击由
        // ReaderPageView/ReaderViewContent 统一切换 chrome，避免一个全屏遮罩
        // 把手势截断后只能先隐藏栏再翻页。
        // 桌面宽窗展开右侧毛玻璃抽屉时，顶栏须压在抽屉暗纱之上，
        // 保持顶栏清晰高亮并支持一步切换面板；窄屏/移动端面板全屏盖顶栏。
        // 移动端滚动模式状态栏纸面羽化遮罩：仅滚动模式正文会滚入顶部状态栏下方，
        // 翻页模式已由 pageInsets.top 避让状态栏，且底色统一取 canvasColor 杜绝黑边。
        if (sampleChrome &&
            !_isPageMode &&
            MediaQuery.viewPaddingOf(context).top > 0)
          Positioned(
            key: const ValueKey('readerMobileStatusBarFade'),
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.viewPaddingOf(context).top + 18,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.72, 1.0],
                    colors: [
                      canvasColor,
                      canvasColor.withValues(alpha: 0.94),
                      canvasColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (sampleChrome || !readerLayout.usesSidePanel)
          _buildTopBar(detail, content, sampleChrome: sampleChrome),
        // 底部栏
        _buildBottomBar(detail, content, sampleChrome: sampleChrome),
        // Positioned 必须是 Stack 的直接子节点。控件原先自己返回 Positioned，
        // 又被包进 IgnorePointer → AnimatedOpacity 的交叉淡入链里，StackParentData
        // 因此挂到 FadeTransition 上，阅读页每帧抛 Incorrect use of ParentDataWidget。
        // 定位几何上提到这里，动画链留在 Positioned 内部。
        // 常驻进度胶囊只在工位皮肤下保留：移动端样例页脚自带进度行，
        // 再挂一条就是同一条信息的两种密度叠在一起。
        if (chromeLayout.showPersistentProgress && !sampleChrome)
          Positioned(
            key: const ValueKey('readerPersistentProgressSlot'),
            left: sampleChrome ? 20 : null,
            right: sampleChrome ? 20 : 16,
            bottom:
                (sampleChrome ? 10 : 16) +
                MediaQuery.viewPaddingOf(context).bottom,
            child: ValueListenableBuilder<double?>(
              valueListenable: _bookProgressNotifier,
              builder:
                  (context, bookProgress, _) => IgnorePointer(
                    ignoring: _showControls,
                    child: AnimatedOpacity(
                      // 常驻进度胶囊与控制栏里的进度是同一条信息的两种密度。
                      // 条件挂载会让两个几何不同的控件在切换瞬间互换，观感上是"进度原地跳走"；
                      // 改为常驻并与控制栏同速交叉淡入淡出。
                      opacity: _showControls ? 0 : 1,
                      duration:
                          animationsDisabled
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                      alwaysIncludeSemantics: true,
                      child: ValueListenableBuilder<int>(
                        valueListenable: pageCountNotifier,
                        builder:
                            (context, totalPageCount, _) =>
                                ReaderProgressIndicator(
                                  key: const Key('readerPersistentProgress'),
                                  settings: _settings,
                                  progress: bookProgress ?? 0,
                                  currentPage:
                                      _isPageMode ? _pageModePage : null,
                                  totalPages:
                                      _isPageMode && totalPageCount > 0
                                          ? totalPageCount
                                          : null,
                                  sampleChrome: sampleChrome,
                                ),
                      ),
                    ),
                  ),
            ),
          ),
        ..._buildOverlays(detail, content),
        Positioned.fill(
          key: const ValueKey('readerChapterLoadingOverlay'),
          child: IgnorePointer(
            ignoring: !_showChapterLoadingOverlay,
            child: AnimatedOpacity(
              opacity: _showChapterLoadingOverlay ? 1.0 : 0.0,
              duration:
                  animationsDisabled
                      ? Duration.zero
                      : const Duration(milliseconds: 120),
              alwaysIncludeSemantics: true,
              child: ColoredBox(
                color: canvasColor,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: _settings.accentColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _currentChapterTitle,
                        style: TextStyle(
                          color: _settings.onSurfaceVariantColor,
                          fontSize: AppTypography.bodyLarge,
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        ..._buildReaderPanels(
          detail,
          content,
          readerLayout,
          sampleChrome: sampleChrome,
        ),
        if (!sampleChrome && readerLayout.usesSidePanel)
          _buildTopBar(detail, content, sampleChrome: sampleChrome),
      ],
    );
  }

  /// 构建章节列表面板（直接在 Stack 内渲染，不使用独立路由）。
  ///
  /// 书名眉标由 [ReaderAdaptivePanelOverlay] 的头部负责，这里不再传一遍。
  Widget _buildChapterPanel(ReaderItemDetail detail) {
    final allChapters = _chaptersFor(detail);

    return ChapterPanel(
      chapters: allChapters,
      currentChapterId: _currentChapterId,
      settings: _settings,
      onChapterTap: (chapterId) {
        _closeReaderPanel();
        onChapterSelected(chapterId);
      },
    );
  }

  ReaderTtsPlaybackController _ensureTtsController() {
    final existing = _ttsController;
    if (existing != null) return existing;
    final ttsService = ref.read(readerTtsServiceProvider);
    final prefStore = ref.read(readerTtsPreferenceStoreProvider);
    late final ReaderTtsPlaybackController controller;
    final fallbackEngine = FlutterTtsEngine();
    final engine = HybridReaderTtsEngine(
      synthesize:
          ({required text, required speed, provider, voice, cancelToken}) =>
              ttsService.synthesize(
                text: text,
                speed: speed,
                provider: provider,
                voice: voice,
                cancelToken: cancelToken,
              ),
      loadStatus: ttsService.loadConfig,
      fallbackEngine: fallbackEngine,
      loadSavedProvider: prefStore.loadPreferredProvider,
      loadSavedNeuralVoice: prefStore.loadNeuralVoiceOverride,
      onFallbackToSystem: () {
        if (!mounted) return;
        final isZh = Localizations.localeOf(context).languageCode == 'zh';
        showReaderSnackBar(
          context,
          isZh
              ? '神经语音服务暂不可用，已自动切换为系统语音朗读'
              : 'Neural TTS unavailable, switched to system voice',
        );
      },
      onStatusChanged: () => controller.notifyEngineStatusChanged(),
    );
    unawaited(() async {
      final savedSystemVoice = await prefStore.loadSystemVoice();
      if (!mounted || !identical(_ttsController, controller)) return;
      if (savedSystemVoice != null) {
        await fallbackEngine.setPreferredVoice(
          savedSystemVoice.$1,
          locale: savedSystemVoice.$2,
          forNeural: false,
        );
        if (!mounted || !identical(_ttsController, controller)) return;
        controller.notifyEngineStatusChanged();
      }
    }());
    controller = ReaderTtsPlaybackController(
      mediaSessionClient: ReaderTtsMediaSessionClient(
        artResolver: ref.read(readerTtsCoverArtResolverProvider),
      ),
      ownsMediaSessionClient: true,
      engine: engine,
      initialSpeed:
          ref.read(readerTtsSpeedControllerProvider).value ??
          ReaderTtsSpeedController.defaultSpeed,
      onChapterComplete: () => tryNavigateChapter(1),
      onPlaybackActiveChanged: (active) {
        if (_ttsPlaybackActive != active) {
          _ttsPlaybackActive = active;
          syncVolumeKeyPaging();
        }
      },
      onSentenceChanged: (sentenceIndex) {
        unawaited(_followTtsSentence(sentenceIndex));
      },
      onSpeedPersist:
          (speed) => ref
              .read(readerTtsSpeedControllerProvider.notifier)
              .setSpeed(speed),
      onUnavailable: () {
        if (!mounted) return;
        showReaderSnackBar(
          context,
          AppLocalizations.of(context).readerTtsUnavailable,
        );
      },
    );
    _ttsController = controller;
    unawaited(engine.warmUpConfig());
    return controller;
  }

  /// 查询当前可见视口首句的源字符偏移，让 TTS 从读者当前所看位置而非章首起播。
  int _currentVisibleViewportCharOffset() {
    if (_isPageMode) {
      return currentPageCharRange()?.$1 ?? computePageCharOffset(_pageModePage);
    }
    if (_scrollController.hasClients) {
      final topInset =
          MediaQuery.viewPaddingOf(context).top + (_showControls ? 64.0 : 24.0);
      final contentY = math.max(0.0, _scrollController.offset + topInset);
      final resolved = _contentLoader?.contentYToCharOffset(
        _currentChapterId,
        contentY,
        pageWidth: computePageWidth(),
        settings: _settings,
        textScale: _lastTextScale,
      );
      if (resolved != null) {
        return resolved;
      }
    }
    return _positionTracker.charOffset;
  }

  void _scheduleTtsChapterSync(
    ReaderItemDetail detail,
    ReaderChapterContent? content,
  ) {
    final chapterData =
        _contentLoader?.get(_currentChapterId, _settings) ??
        _contentLoader?.getByChapterId(_currentChapterId);
    final signature = Object.hash(
      detail.item.id,
      detail.item.title,
      detail.item.authorName,
      _currentChapterId,
      _currentChapterTitle,
      content == null,
      content?.content.length ?? 0,
      chapterData?.blocks.length ?? 0,
    );
    if (_lastTtsSyncSignature == signature) return;
    _lastTtsSyncSignature = signature;
    _pendingTtsDetail = detail;
    _pendingTtsContent = content;
    if (_ttsSyncScheduled) return;
    _ttsSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ttsSyncScheduled = false;
      if (!mounted || !_showTts) return;
      final d = _pendingTtsDetail;
      final c = _pendingTtsContent;
      _pendingTtsDetail = null;
      _pendingTtsContent = null;
      if (d == null) return;
      _applyTtsChapterSync(d, c);
    });
  }

  void _applyTtsChapterSync(
    ReaderItemDetail detail,
    ReaderChapterContent? content,
  ) {
    final ctrl = _ensureTtsController();
    final chapterData =
        _contentLoader?.get(_currentChapterId, _settings) ??
        _contentLoader?.getByChapterId(_currentChapterId);
    String rawText = '';
    List<int>? sourceOffsets;
    if (chapterData != null && chapterData.blocks.isNotEmpty) {
      final corpus = chapterData.searchCorpus;
      rawText = corpus.plainText;
      sourceOffsets = corpus.charOffsets;
    } else if (content != null) {
      rawText = getPlainText(content.content);
    }
    ctrl.updateChapter(
      chapterId: _currentChapterId,
      rawText: rawText,
      sourceCharOffsets: sourceOffsets,
      metadata: ReaderTtsMediaMetadata(
        itemId: detail.item.id,
        bookTitle: detail.item.title,
        chapterTitle: _currentChapterTitle,
        authorName: detail.item.authorName,
      ),
      chapterLoading: content == null,
      preferredStartCharOffset: _currentVisibleViewportCharOffset(),
    );
  }

  /// 模式 A 智能视口跟随：
  /// - 滚动模式采用中部舒适死区（视口 22%–72% 内绝不触发滚动，离开后平滑归位到 ~38%）；
  /// - 翻页/双栏模式在朗读句越出当前页区间时自动翻至目标页；
  /// - 若用户手动滚离或翻离，暂停自动跟随并展示「回到朗读处」胶囊，直至用户主动回位。
  Future<void> _followTtsSentence(
    int sentenceIndex, {
    bool force = false,
  }) async {
    if (!mounted || !_showTts || _ttsImmersiveMode) return;
    if (!force && !_ttsAutoFollowEnabled) return;
    final ctrl = _ttsController;
    if (ctrl == null ||
        ctrl.chapterId != _currentChapterId ||
        sentenceIndex < 0 ||
        sentenceIndex >= ctrl.chunks.length) {
      return;
    }
    final chunk = ctrl.chunks[sentenceIndex];
    final gen = ++_ttsFollowGeneration;

    if (_isPageMode) {
      final range = currentPageCharRange();
      // 句区间与当前页（或跨页双栏）有交集即视为可见，避免跨页长句首次起播意外往回翻页。
      if (!force &&
          range != null &&
          chunk.endOffset > range.$1 &&
          chunk.startOffset < range.$2) {
        return;
      }
      final chapterData = _contentLoader?.get(_currentChapterId, _settings);
      if (chapterData == null) return;
      final targetPage = await findPageByCharOffset(
        chapterData,
        chunk.startOffset,
      );
      if (!mounted ||
          gen != _ttsFollowGeneration ||
          !_isPageMode ||
          _ttsImmersiveMode ||
          (!force && !_ttsAutoFollowEnabled) ||
          targetPage == null) {
        return;
      }
      final metrics = resolveViewportMetrics();
      final aligned = metrics.alignPageIndex(targetPage);
      if (aligned != _pageModePage) {
        _ttsProgrammaticNavUntil = DateTime.now().add(
          const Duration(milliseconds: 520),
        );
        _updateState(() => _pageModePage = aligned);
        updateProgressFromPage();
      }
      return;
    }

    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final viewportH = position.viewportDimension;
    if (viewportH <= 0) return;
    final contentY = _contentLoader?.charOffsetToPixelOffset(
      _currentChapterId,
      chunk.startOffset,
      pageWidth: computePageWidth(),
      settings: _settings,
      textScale: _lastTextScale,
    );
    if (contentY == null) return;
    final scrollInsets = ReaderChromeLayout.scrollContentInsets(
      viewportHeight: MediaQuery.sizeOf(context).height,
      frame:
          ReaderChromeLayout.resolve(
            immersiveMode: _settings.immersiveMode,
            isPageMode: false,
          ).contentPadding,
      immersiveMode: _settings.immersiveMode,
      safePadding: MediaQuery.viewPaddingOf(context),
    );
    final listY = scrollInsets.top + contentY;
    final screenY = listY - _scrollController.offset;
    final deadZoneTop = viewportH * 0.22;
    final deadZoneBottom = viewportH * 0.72;
    if (!force && screenY >= deadZoneTop && screenY <= deadZoneBottom) {
      return;
    }
    final desiredOffset = (listY - viewportH * 0.38).clamp(
      0.0,
      position.maxScrollExtent,
    );
    if ((desiredOffset - _scrollController.offset).abs() < 4.0) {
      return;
    }
    final dur = MotionToken.reduced(context, MotionToken.normal);
    _ttsProgrammaticNavUntil = DateTime.now().add(
      Duration(milliseconds: math.max(380, dur.inMilliseconds + 160)),
    );
    if (dur == Duration.zero) {
      _scrollController.jumpTo(desiredOffset);
    } else {
      await _scrollController.animateTo(
        desiredOffset,
        duration: dur,
        curve: MotionToken.curve,
      );
    }
  }

  void _openTtsImmersiveMode() {
    final ctrl = _ensureTtsController();
    if (ctrl.isStopped) {
      ctrl.alignCursorToCharOffset(_currentVisibleViewportCharOffset());
    }
    _updateState(() {
      _panelCoordinator.close();
      _ttsImmersiveMode = true;
    });
  }

  void _exitTtsImmersiveMode() {
    if (!_ttsImmersiveMode) return;
    _updateState(() {
      _ttsImmersiveMode = false;
      _ttsAutoFollowEnabled = true;
    });
    final ctrl = _ttsController;
    if (ctrl != null && ctrl.hasChunks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_followTtsSentence(ctrl.chunkIndex, force: true));
        }
      });
    }
  }

  void _closeTts() {
    final ctrl = _ttsController;
    if (ctrl != null) {
      unawaited(ctrl.stop());
    }
    if (_ttsPlaybackActive) {
      _ttsPlaybackActive = false;
      syncVolumeKeyPaging();
    }
    _lastTtsSyncSignature = null;
    _updateState(() {
      _ttsImmersiveMode = false;
      _ttsAutoFollowEnabled = true;
      _showTts = false;
    });
  }

  /// 独立于章节骨架分支之外的双模式 TTS 浮层：
  /// - 模式 A：阅读内跟随高亮 + 底部轻量控制条 + 离位「回到朗读处」胶囊；
  /// - 模式 B：全屏歌词式句子级沉浸听书视图（共享同一播控器，零中断切换）。
  List<Widget> _buildTtsOverlays(
    ReaderItemDetail detail,
    ReaderChapterContent? content,
  ) {
    final ctrl = _ensureTtsController();
    final chapters = _chaptersFor(detail);
    final chapterIdx = chapters.indexWhere((c) => c.id == _currentChapterId);
    final hasPrevChapter = chapterIdx > 0;
    final hasNextChapter = chapterIdx >= 0 && chapterIdx < chapters.length - 1;
    final bottomBarHeight = _showControls ? 82.0 : 0.0;
    final safeBottom = MediaQuery.viewPaddingOf(context).bottom;

    return [
      // 模式 A：用户手动滚离/翻离后浮起的「回到朗读处」胶囊
      if (!_ttsImmersiveMode)
        Positioned(
          key: const ValueKey('readerTtsReturnPillSlot'),
          bottom: bottomBarHeight + safeBottom + 86,
          left: 16,
          right: 16,
          child: ListenableBuilder(
            listenable: ctrl,
            builder: (context, _) {
              final showReturnPill = !_ttsAutoFollowEnabled && ctrl.isActive;
              if (!showReturnPill) return const SizedBox.shrink();
              return Center(
                child: ReaderTtsReturnToSpeakingPill(
                  settings: _settings,
                  onTap: () {
                    _updateState(() => _ttsAutoFollowEnabled = true);
                    unawaited(_followTtsSentence(ctrl.chunkIndex, force: true));
                  },
                ),
              );
            },
          ),
        ),
      // 模式 A：底部紧凑朗读控制条
      if (!_ttsImmersiveMode)
        Positioned(
          key: const ValueKey('readerTtsControlsOverlay'),
          bottom: bottomBarHeight,
          left: 0,
          right: 0,
          child: SafeArea(
            top: false,
            child: ReaderTtsControls(
              controller: ctrl,
              settings: _settings,
              onRequestStartCharOffset: _currentVisibleViewportCharOffset,
              onOpenImmersive: _openTtsImmersiveMode,
              onClose: _closeTts,
            ),
          ),
        ),
      // 模式 B：独立「歌词式」句子级沉浸听书视图
      if (_ttsImmersiveMode)
        Positioned.fill(
          key: const ValueKey('readerTtsImmersiveOverlay'),
          child: ReaderTtsImmersiveView(
            controller: ctrl,
            settings: _settings,
            bookTitle: detail.item.title,
            chapterTitle: _currentChapterTitle,
            authorName: detail.item.authorName,
            hasPreviousChapter: hasPrevChapter,
            hasNextChapter: hasNextChapter,
            onPreviousChapter:
                hasPrevChapter ? () => tryNavigateChapter(-1) : null,
            onNextChapter: hasNextChapter ? () => tryNavigateChapter(1) : null,
            onBackToText: _exitTtsImmersiveMode,
          ),
        ),
    ];
  }

  List<Widget> _buildOverlays(
    ReaderItemDetail detail,
    ReaderChapterContent content,
  ) => [
    if (_activeSearchQuery.isNotEmpty &&
        _panelCoordinator.active != ReaderPanelType.search)
      _buildActiveSearchNavigatorOverlay(),
    if (_showReturnControl) buildReturnToProgressControl(),
    if (_showRemoteProgressCue) buildRemoteProgressCue(),
  ];

  /// 搜索命中跳转后的紧凑悬浮导航胶囊：保留正文高亮并支持上一处/下一处切换与一键清除。
  Widget _buildActiveSearchNavigatorOverlay() {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomOffset = (_showControls ? 96.0 : 20.0) + bottomInset;
    final total = _activeSearchMatches.length;
    final current =
        total > 0 && _activeSearchMatchIndex >= 0
            ? _activeSearchMatchIndex + 1
            : 0;
    final countText = total > 0 ? '$current/$total' : '';
    final surface = _settings.elevatedColor.withValues(alpha: 0.94);
    final border = _settings.lineColor;
    final ink = _settings.onSurfaceColor;
    final muted = _settings.onSurfaceVariantColor;
    return Positioned(
      key: const ValueKey('readerActiveSearchNavigator'),
      bottom: bottomOffset,
      left: 16,
      right: 16,
      child: Center(
        child: Material(
          color: surface,
          elevation: 6,
          shadowColor: _settings.shadowColor.withValues(alpha: 0.25),
          shape: StadiumBorder(side: BorderSide(color: border)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 15,
                  color: _settings.accentColor,
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    _activeSearchQuery,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (countText.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    countText,
                    style: TextStyle(
                      color: muted,
                      fontSize: AppTypography.labelMicro,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (total > 1) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: AppLocalizations.of(context).readerPreviousPage,
                    icon: Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 18,
                      color: ink,
                    ),
                    onPressed: () => _stepActiveSearchMatch(-1),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: AppLocalizations.of(context).readerNextPage,
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: ink,
                    ),
                    onPressed: () => _stepActiveSearchMatch(1),
                  ),
                ],
                const SizedBox(width: 2),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  padding: EdgeInsets.zero,
                  tooltip: AppLocalizations.of(context).coreClose,
                  icon: Icon(Icons.close_rounded, size: 16, color: muted),
                  onPressed: _clearActiveSearch,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 底部浮动"返回原进度"控件（参考微信读书样式）。
  ///
  /// 底部栏显示时，控件上移到底部栏上方。

  Widget _buildTopBar(
    ReaderItemDetail detail,
    ReaderChapterContent content, {
    bool sampleChrome = false,
  }) {
    final dur =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240);
    final badgeCount =
        (_annotationHandler?.annotations.length ?? 0) + _bookmarks.length;
    final topBarVisible =
        _showControls || (!sampleChrome && _panelCoordinator.isOpen);
    final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;
    return Positioned(
      key: const ValueKey('readerTopBarSlot'),
      top: 0,
      left: 0,
      right: 0,
      child: Stack(
        children: [
          if (isDesktopPlatform && !topBarVisible)
            Positioned(
              key: const ValueKey('readerTopBarDragFallback'),
              top: 0,
              left: isMacOS ? 80 : 0,
              right: 0,
              height: 46,
              child: const DesktopWindowDragRegion(
                behavior: HitTestBehavior.translucent,
                child: SizedBox.expand(),
              ),
            ),
          AnimatedSlide(
            key: const ValueKey('readerTopBarAnimatedSlide'),
            offset: topBarVisible ? Offset.zero : const Offset(0, -0.15),
            duration: dur,
            curve: MotionToken.curve,
            child: AnimatedOpacity(
              opacity: topBarVisible ? 1.0 : 0.0,
              duration: dur,
              alwaysIncludeSemantics: true,
              child: IgnorePointer(
                ignoring: !topBarVisible,
                child: MouseRegion(
                  onEnter: (_) => onHoverControls(true),
                  onExit: (_) => onHoverControls(false),
                  child: ReaderViewTopBar(
                    settings: _settings,
                    bookTitle: detail.item.title,
                    chapterTitle: content.title,
                    sampleChrome: sampleChrome,
                    onBack: handleReaderExit,
                    onSearch: () => _toggleReaderPanel(ReaderPanelType.search),
                    onShowShortcuts:
                        () => _toggleReaderPanel(ReaderPanelType.shortcuts),
                    // 重入保护由 toggleBookmark 内部 _bookmarkBusy 承担，
                    // 不置 null 避免书签按钮在保存间隙闪灰失活。
                    onAddBookmark: () => toggleBookmark(detail, content),
                    onToggleBookshelf: () => toggleBookshelf(detail),
                    onToggleTts: () {
                      _hideTimer?.cancel();
                      if (_showTts) {
                        _closeTts();
                        return;
                      }
                      _ensureTtsController();
                      _lastTtsSyncSignature = null;
                      _updateState(() {
                        _panelCoordinator.close();
                        _ttsAutoFollowEnabled = true;
                        _ttsImmersiveMode = false;
                        _showTts = true;
                      });
                      _applyTtsChapterSync(detail, content);
                    },
                    onShowAnnotations:
                        () => _toggleReaderPanel(ReaderPanelType.annotations),
                    isBookmarked: _isBookmarked,
                    isInBookshelf:
                        _bookshelfOverride ?? detail.item.addedToBookshelf,
                    desktopPrototypeChrome: !sampleChrome,
                    pageModeEnabled: supportsPageMode,
                    activePanel: _panelCoordinator.active,
                    annotationBadgeCount: badgeCount,
                    onSettingsChanged: onSettingsChanged,
                    onShowContents:
                        () => _toggleReaderPanel(ReaderPanelType.contents),
                    onShowSettings:
                        () => _toggleReaderPanel(ReaderPanelType.settings),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(
    ReaderItemDetail detail,
    ReaderChapterContent content, {
    bool sampleChrome = false,
  }) {
    final chapters = _chaptersFor(detail);
    final metrics = resolveViewportMetrics();
    final dur =
        MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240);
    return Positioned(
      key: const ValueKey('readerBottomBarSlot'),
      bottom: 0,
      left: 0,
      right: 0,
      child: AnimatedSlide(
        offset: _showControls ? Offset.zero : const Offset(0, 0.15),
        duration: dur,
        curve: MotionToken.curve,
        child: AnimatedOpacity(
          opacity: _showControls ? 1.0 : 0.0,
          duration: dur,
          alwaysIncludeSemantics: true,
          child: IgnorePointer(
            ignoring: !_showControls,
            child: MouseRegion(
              onEnter: (_) => onHoverControls(true),
              onExit: (_) => onHoverControls(false),
              child: ValueListenableBuilder<double?>(
                valueListenable: _bookProgressNotifier,
                builder:
                    (context, bookProgress, _) => ValueListenableBuilder<int>(
                      valueListenable: pageCountNotifier,
                      builder:
                          (context, pageCount, _) => ReaderViewBottomBar(
                            settings: _settings,
                            progress: bookProgress ?? 0,
                            isPageMode: _isPageMode,
                            isSpread: metrics.isSpread,
                            remainingMinutes: _estimateRemainingMinutes(
                              bookProgress,
                            ),
                            currentPage: _isPageMode ? pageModePage : null,
                            totalPages: _isPageMode ? pageCount : null,
                            bookTitle: detail.item.title,
                            sampleChrome: sampleChrome,
                            desktopPrototypeChrome: !sampleChrome,
                            onPrevious:
                                () => _navigateReader(detail, forward: false),
                            onNext:
                                () => _navigateReader(detail, forward: true),
                            onPreviousChapter: () => tryNavigateChapter(-1),
                            onNextChapter: () => tryNavigateChapter(1),
                            chapterIndex: _currentChapterPosition(chapters),
                            chapterCount: chapters.length,
                            chapterTitle: content.title,
                            onShowContents:
                                () => _toggleReaderPanel(
                                  ReaderPanelType.contents,
                                ),
                            onShowSettings:
                                () => _toggleReaderPanel(
                                  ReaderPanelType.settings,
                                ),
                            onToggleImmersive: _toggleReaderImmersive,
                            onAddBookmark:
                                () => toggleBookmark(detail, content),
                            onProgressSeek: (value) => _seekBookProgress(value),
                          ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 阅读页章节列表的统一来源：已装载的内容加载器优先（正在读的就是这一份），
  /// 其次服务端清单映射，最后才是详情响应带的章节。
  ///
  /// 后端详情响应不下发章节，只读 `detail.chapters` 时目录恒空，底栏的
  /// "第 N / M 章" 整块不出现，章节位次也永远解析不到。
  List<ReaderChapter> _chaptersFor(ReaderItemDetail detail) {
    final parsedBook = ref.read(parsedBookProvider(widget.itemId)).value;
    return readerChapterSource(
      loaded: _contentLoader?.allChapters,
      manifest: parsedBook == null ? null : _cachedChaptersFor(parsedBook),
      fromDetail: detail.chapters,
    );
  }

  /// 估算剩余阅读时长（分钟）：基于当前章与全书清单真实字符数（中文约 480 字/分），
  /// 替代旧版用"剩余页数 × 0.8"导致大字号/长章估算严重失真的问题。
  int? _estimateRemainingMinutes(double? bookProgress) {
    final parsedBook = ref.read(parsedBookProvider(widget.itemId)).value;
    if (parsedBook != null && parsedBook.chapters.isNotEmpty) {
      var totalBookChars = 0;
      for (final ch in parsedBook.chapters) {
        totalBookChars += math.max(0, ch.charCount);
      }
      if (totalBookChars > 0 && bookProgress != null) {
        final remainingChars =
            (totalBookChars * (1.0 - bookProgress.clamp(0.0, 1.0))).round();
        if (remainingChars <= 0) return 1;
        return math.max(1, (remainingChars / 480.0).ceil());
      }
    }
    final data = _contentLoader?.get(_currentChapterId, _settings);
    if (data != null && data.totalChars > 0) {
      final offset = _positionTracker.charOffset.clamp(0, data.totalChars);
      final remainingChars = data.totalChars - offset;
      return math.max(1, (remainingChars / 480.0).ceil());
    }
    return null;
  }

  /// 当前章在目录里的 1-based 序号；章节尚未装载或不在册时返回 null。
  int? _currentChapterPosition(List<ReaderChapter> chapters) {
    final index = chapters.indexWhere(
      (chapter) => chapter.id == _currentChapterId,
    );
    return index < 0 ? null : index + 1;
  }

  Widget _buildContent(ReaderChapterContent content, ReaderItemDetail detail) {
    if (kDebugMode) {
      readerDebugLog(
        'ReaderView: rendering content — '
        'mode=${_isPageMode ? "page" : "scroll"}, '
        'contentLength=${content.content.length}',
      );
    }
    if (_isPageMode) return buildPageModeContent(content, detail);
    return buildScrollModeContent(content, detail);
  }
}

/// 阅读页章节列表的来源优先级：已装载的章节 > 服务端清单映射 > 详情响应带的章节。
///
/// 后端详情响应只带 item 与 progress，`ReaderItemDetail.chapters` 恒为空：
/// 直接读它时底栏的"第 N / M 章"整块不出现，章末卡的位次与"下一章"也解析不到。
/// 前两级为 null 或空列表时继续降级，避免章节切换的瞬间目录空掉。
List<ReaderChapter> readerChapterSource({
  required List<ReaderChapter>? loaded,
  required List<ReaderChapter>? manifest,
  required List<ReaderChapter> fromDetail,
}) {
  if (loaded != null && loaded.isNotEmpty) {
    return loaded;
  }
  if (manifest != null && manifest.isNotEmpty) {
    return manifest;
  }
  return fromDetail;
}

/// 阅读/翻页模式切换柔化过渡：首次挂载直接以 `1.0` 显示避免与路由入场叠跑，
/// 仅在运行期 `readingMode` / `pageTurnMode` 变更时触发 220ms 缩放淡入。
class _ReaderModeTransition extends StatefulWidget {
  const _ReaderModeTransition({
    required this.modeKey,
    required this.animationsDisabled,
    required this.child,
  });

  final String modeKey;
  final bool animationsDisabled;
  final Widget child;

  @override
  State<_ReaderModeTransition> createState() => _ReaderModeTransitionState();
}

class _ReaderModeTransitionState extends State<_ReaderModeTransition>
    with SingleTickerProviderStateMixin {
  // 220ms 与原型 `.pg` 模式切换节奏一致；走 token 以便系统开启减少动效时直接落终态。
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionToken.resolveForPlatform(MotionToken.pageSwitch),
    value: 1.0,
  );
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void didUpdateWidget(covariant _ReaderModeTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.modeKey == widget.modeKey) {
      return;
    }
    if (widget.animationsDisabled) {
      _controller.value = 1.0;
      return;
    }
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        final t = _curved.value;
        return Opacity(
          opacity: t,
          alwaysIncludeSemantics: true,
          child: Transform.scale(scale: 0.988 + 0.012 * t, child: child),
        );
      },
      child: widget.child,
    );
  }
}

/// Book 模式左右悬浮圆形翻页按钮（对齐样例 `.bk-arrow`：48×48 圆形半透明，悬停放大 1.1x）。
class _BookFloatingArrow extends StatefulWidget {
  const _BookFloatingArrow({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_BookFloatingArrow> createState() => _BookFloatingArrowState();
}

class _BookFloatingArrowState extends State<_BookFloatingArrow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.tooltip,
        child: AnimatedScale(
          scale: _hovered ? 1.1 : 1.0,
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          curve: Curves.easeOutBack,
          child: Material(
            color: Colors.white.withValues(alpha: _hovered ? 0.18 : 0.08),
            shape: const CircleBorder(),
            child: InkWell(
              onTap: widget.onTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(widget.icon, size: 24, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
