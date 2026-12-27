part of 'reader_view_page.dart';

/// 滚动模式跳章首/章尾的滑行时长；减动效下改走 jumpTo。
const Duration _chapterBoundaryScrollDuration = Duration(milliseconds: 220);

extension _ReaderViewPageCommands on _ReaderViewPageState {
  KeyEventResult _handleReaderKeyEvent(
    KeyEvent event,
    ReaderItemDetail detail,
    ReaderChapterContent content,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final hardware = HardwareKeyboard.instance;
    final focusContext = FocusManager.instance.primaryFocus?.context;
    final inputFocused =
        focusContext?.widget is EditableText ||
        focusContext?.findAncestorWidgetOfExactType<EditableText>() != null;
    // 关键修复：输入框（批注/搜索）获焦时严禁截胡 1–5 / N 等选区快捷键！
    final selectionActions = _selectionKeyActions;
    if (!inputFocused &&
        runReaderSelectionKeyShortcut(event.logicalKey, selectionActions)) {
      return KeyEventResult.handled;
    }
    final command = const ReaderShortcutResolver().resolve(
      key: event.logicalKey,
      mode:
          _isPageMode
              ? ReaderShortcutMode.textPage
              : ReaderShortcutMode.textScroll,
      shiftPressed: hardware.isShiftPressed,
      controlPressed: hardware.isControlPressed || hardware.isMetaPressed,
      textInputFocused: inputFocused,
      selectionActionsActive: selectionActions != null,
    );
    if (command == null) {
      return KeyEventResult.ignored;
    }
    if (event is KeyRepeatEvent && !_isRepeatableReaderCommand(command)) {
      return KeyEventResult.handled;
    }
    if (!_acceptReaderCommandGate(command)) {
      return KeyEventResult.handled;
    }
    _executeReaderCommand(command, detail, content);
    return KeyEventResult.handled;
  }

  bool _isRepeatableReaderCommand(ReaderCommand command) {
    return command == ReaderCommand.scrollForward ||
        command == ReaderCommand.scrollBackward ||
        command == ReaderCommand.nextViewport ||
        command == ReaderCommand.previousViewport;
  }

  bool _requiresReaderCommandGate(ReaderCommand command) {
    return command == ReaderCommand.nextPage ||
        command == ReaderCommand.previousPage ||
        command == ReaderCommand.nextChapter ||
        command == ReaderCommand.previousChapter ||
        command == ReaderCommand.increaseFont ||
        command == ReaderCommand.decreaseFont ||
        command == ReaderCommand.resetTypography;
  }

  bool _acceptReaderCommandGate(ReaderCommand command) {
    if (!_requiresReaderCommandGate(command)) {
      return true;
    }
    if ((command == ReaderCommand.nextPage ||
            command == ReaderCommand.previousPage) &&
        _isPageMode &&
        _settings.pageTurnMode == 'cover') {
      return _bookPageCommandGate.accept();
    }
    return _readerCommandGate.accept();
  }

  void _executeReaderCommand(
    ReaderCommand command,
    ReaderItemDetail detail,
    ReaderChapterContent content,
  ) {
    switch (command) {
      case ReaderCommand.closeLayer:
        _closeReaderLayer();
        return;
      case ReaderCommand.toggleContents:
        _toggleReaderPanel(ReaderPanelType.contents);
        return;
      case ReaderCommand.toggleBookmark:
        if (!_bookmarkBusy) {
          unawaited(toggleBookmark(detail, content));
        }
        return;
      case ReaderCommand.openSearch:
        _toggleReaderPanel(ReaderPanelType.search);
        return;
      case ReaderCommand.openAnnotations:
        _toggleReaderPanel(ReaderPanelType.annotations);
        return;
      case ReaderCommand.toggleImmersive:
        _toggleReaderImmersive();
        return;
      case ReaderCommand.toggleFullscreen:
        _toggleReaderFullscreen();
        return;
      case ReaderCommand.showShortcuts:
        _toggleReaderPanel(ReaderPanelType.shortcuts);
        return;
      case ReaderCommand.increaseFont:
        onSettingsChanged(
          _settings.copyWith(
            fontSize: (_settings.fontSize + 1).clamp(
              ReaderViewSettings.minFontSize,
              ReaderViewSettings.maxFontSize,
            ),
          ),
        );
        return;
      case ReaderCommand.decreaseFont:
        onSettingsChanged(
          _settings.copyWith(
            fontSize: (_settings.fontSize - 1).clamp(
              ReaderViewSettings.minFontSize,
              ReaderViewSettings.maxFontSize,
            ),
          ),
        );
        return;
      case ReaderCommand.resetTypography:
        onSettingsChanged(
          _settings.copyWith(
            fontFamily: 'serif',
            fontSize: ReaderViewSettings.defaultFontSize,
            lineHeight: ReaderViewSettings.defaultLineHeight,
            paragraphSpacing: ReaderViewSettings.defaultParagraphSpacing,
            marginPreset: 'standard',
            columnMode: 'single',
            justify: true,
          ),
        );
        return;
      case ReaderCommand.nextPage:
        _pageTurnController.next();
        return;
      case ReaderCommand.previousPage:
        _pageTurnController.previous();
        return;
      case ReaderCommand.nextViewport:
        unawaited(_scrollReaderViewport(0.88));
        return;
      case ReaderCommand.previousViewport:
        unawaited(_scrollReaderViewport(-0.88));
        return;
      case ReaderCommand.scrollForward:
        unawaited(_scrollReaderViewport(0.16));
        return;
      case ReaderCommand.scrollBackward:
        unawaited(_scrollReaderViewport(-0.16));
        return;
      case ReaderCommand.chapterStart:
        _jumpToReaderChapterBoundary(start: true);
        return;
      case ReaderCommand.chapterEnd:
        _jumpToReaderChapterBoundary(start: false);
        return;
      case ReaderCommand.nextChapter:
        tryNavigateChapter(1);
        return;
      case ReaderCommand.previousChapter:
        tryNavigateChapter(-1);
        return;
      case ReaderCommand.toggleReadingMode:
        // 手机浏览器与不支持翻页的正文保持静默，与设置面板隐藏分页开关的口径一致。
        if (!supportsPageMode) {
          return;
        }
        onSettingsChanged(_settings.withReadingModeToggled());
        return;
    }
  }

  void _closeReaderLayer() {
    if (_panelCoordinator.close()) {
      _updateState(() => _activeSearchQuery = '');
      return;
    }
    if (_showTts) {
      _updateState(() => _showTts = false);
      return;
    }
    final inFullscreen =
        isDesktopPlatform
            ? ref.read(windowChromeControllerProvider).isFullscreen
            : (isWebPlatform && fs.isFullscreen);
    if (inFullscreen) {
      _toggleReaderFullscreen();
      _updateState(() => _showControls = true);
      return;
    }
    final isDesktopShell =
        !shouldUseResponsiveMobileShell(
          mobilePlatform: isMobilePlatform,
          width: MediaQuery.sizeOf(context).width,
        );
    // 桌面阅读器顶栏常驻（样例 ReaderView.tsx:256）：无面板/朗读/全屏时按 Esc 直接退出阅读器，
    // 避免第一次 Esc 仅收起工具栏把用户留在阅读页。
    if (!isDesktopShell && _showControls) {
      _updateState(() => _showControls = false);
      return;
    }
    if (!isDesktopShell && _settings.immersiveMode) {
      _toggleReaderImmersive();
      return;
    }
    handleReaderExit();
  }

  void _toggleReaderPanel(ReaderPanelType panel) {
    _hideTimer?.cancel();
    final viewport = MediaQuery.sizeOf(context);
    final isDesktopShell =
        !shouldUseResponsiveMobileShell(
          mobilePlatform: isMobilePlatform,
          width: viewport.width,
        );
    _updateState(() {
      _panelCoordinator.toggle(panel);
      if (_panelCoordinator.active != ReaderPanelType.search) {
        _activeSearchQuery = '';
      }
      _showControls = isDesktopShell ? true : false;
      _showTts = false;
    });
  }

  void _closeReaderPanel() {
    if (_panelCoordinator.close()) {
      _updateState(() => _activeSearchQuery = '');
    }
  }

  void _onSearchQueryChanged(String query) {
    final trimmed = query.trim();
    if (trimmed == _activeSearchQuery) return;
    _updateState(() => _activeSearchQuery = trimmed);
  }

  void _toggleReaderImmersive() {
    final enableImmersive = !_settings.immersiveMode;
    if (enableImmersive) {
      _hideTimer?.cancel();
      _panelCoordinator.close();
      _updateState(() {
        _showControls = false;
        _activeSearchQuery = '';
      });
    }
    onSettingsChanged(_settings.copyWith(immersiveMode: enableImmersive));
  }

  void _toggleReaderFullscreen() {
    final entering =
        isDesktopPlatform
            ? !ref.read(windowChromeControllerProvider).isFullscreen
            : !fs.isFullscreen;
    if (entering) {
      _hideTimer?.cancel();
      _panelCoordinator.close();
      _updateState(() {
        _showControls = false;
        _activeSearchQuery = '';
      });
    }
    switch (resolveFullscreenCommandTarget(
      isWeb: isWebPlatform,
      isDesktop: isDesktopPlatform,
    )) {
      case FullscreenCommandTarget.browser:
        fs.toggleFullscreen();
      case FullscreenCommandTarget.windowChrome:
        unawaited(
          ref.read(windowChromeControllerProvider.notifier).toggleFullscreen(),
        );
      case FullscreenCommandTarget.none:
        break;
    }
  }

  void _navigateReader(ReaderItemDetail detail, {required bool forward}) {
    if (_selectionActive) clearReaderSelection();
    if (_isPageMode) {
      if (forward) {
        _pageTurnController.next();
      } else {
        _pageTurnController.previous();
      }
      return;
    }
    unawaited(handleSideTap(detail, forward: forward));
  }

  Future<void> _scrollReaderViewport(double viewportFactor) async {
    final didScroll = await scrollBy(
      MediaQuery.sizeOf(context).height * viewportFactor,
    );
    if (!didScroll && mounted) {
      tryNavigateChapter(viewportFactor > 0 ? 1 : -1);
    }
  }

  void _jumpToReaderChapterBoundary({required bool start}) {
    if (_isPageMode) {
      final data = _contentLoader?.get(_currentChapterId, _settings);
      final targetOffset =
          start || data == null ? 0 : math.max(0, data.totalChars - 1);
      _pendingRestoreCharOffset = targetOffset;
      _isRestoringProgress = true;
      _updateState(() {
        if (start) {
          _pageModePage = 0;
        }
      });
      return;
    }
    if (!_scrollController.hasClients) {
      return;
    }
    final target = start ? 0.0 : _scrollController.position.maxScrollExtent;
    // 减动效下不做全书高度的滑行：位移本身是导航目的，动画只是过程。
    if (MotionToken.prefersReduced(context)) {
      _scrollController.jumpTo(target);
      return;
    }
    unawaited(
      _scrollController.animateTo(
        target,
        duration: _chapterBoundaryScrollDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  /// 底栏进度条拖拽：按全书比例定位到目标章与章内比例。
  ///
  /// 口径见 [seekTargetFromBookProgress]：跨章只带比例，同章按当章 painted 字符数
  /// 换算成块字符偏移。
  Future<void> _seekBookProgress(double progress) async {
    final parsedBook = ref.read(parsedBookProvider(widget.itemId)).value;
    if (parsedBook == null || parsedBook.chapters.isEmpty) {
      return;
    }
    final target = seekTargetFromBookProgress(
      manifestCharCounts: parsedBook.chapters
          .map((chapter) => chapter.charCount)
          .toList(growable: false),
      progress: progress,
    );
    final chapters = _contentLoader?.allChapters ?? const <ReaderChapter>[];
    if (target.chapterIndex >= chapters.length) {
      return;
    }
    final targetChapter = chapters[target.chapterIndex];
    final chapterData = _contentLoader?.get(targetChapter.id, _settings);
    if (targetChapter.id == _currentChapterId && chapterData != null) {
      _seekWithinChapter(
        (target.chapterRatio * chapterData.totalChars).round(),
      );
      return;
    }
    await switchToChapter(
      targetChapter.id,
      intent: ReaderChapterNavigationIntent.proportion(
        target.chapterRatio,
        offerReturn: true,
      ),
    );
  }

  /// 同章跳转落位并按目标位置记账。
  ///
  /// 恢复静默窗口会丢弃这一段的滚动读数，用户主动拖到的位置若只等滚动回调写入，
  /// 进度显示与落盘都停在拖拽之前。
  void _seekWithinChapter(int charOffset) {
    _openReaderSearchResult(charOffset);
    _positionTracker.setCharOffset(charOffset, _currentChapterId);
    refreshBookProgressNow();
    final snapshot = buildProgressSnapshot();
    if (snapshot == null) {
      return;
    }
    scheduleLocalProgressSave(
      chapterProgress: snapshot.chapterProgress,
      charOffset: snapshot.charOffset,
      mode: snapshot.mode,
    );
    unawaited(
      syncProgressAsync(
        progressOverride: snapshot.chapterProgress,
        chapterId: snapshot.chapterId,
        charOffset: snapshot.charOffset,
        generation: ++syncProgressGeneration,
        force: true,
      ),
    );
  }

  void _openReaderSearchResult(int offset) {
    _closeReaderPanel();
    _pendingRestoreCharOffset = offset;
    _isRestoringProgress = true;
    if (_isPageMode) {
      repaginateCurrentChapter(restoreCharOffset: offset);
    } else {
      restoreScrollPositionFromOffset(offset);
    }
    _updateState(() {});
  }

  /// 批注卡片点按：跳到批注所在章节与章内偏移。
  ///
  /// 同章复用章内搜索命中的落位通道；跨章带偏移意图切章，内容由
  /// [ReaderChapterNavigationIntent] 在加载完成后落位。
  void onAnnotationSelected(String? chapterId, int startOffset) {
    _closeReaderPanel();
    if (chapterId == null || chapterId == _currentChapterId) {
      _openReaderSearchResult(startOffset);
      return;
    }
    unawaited(
      switchToChapter(
        chapterId,
        intent: ReaderChapterNavigationIntent.offset(
          startOffset,
          offerReturn: true,
        ),
      ),
    );
  }

  /// 全书搜索面板。
  ///
  /// 检索源使用块模型文本，而不是 `stripHtml(章节 HTML)`：后者是第三套下标域——HTML 标签
  /// 换出的空格在它里面占字符、在块字符域里不占，行首缩进与 TXT 掩码空白反过来在它里面被
  /// 折叠掉。命中下标直接当 `charOffset` 用，长章节能偏出几段。
  Widget _buildSearchPanel(ReaderChapterContent content) {
    final corpus =
        _contentLoader?.get(_currentChapterId, _settings)?.searchCorpus;
    return ReaderFindPanel(
      plainText: corpus?.plainText ?? getPlainText(content.content),
      settings: _settings,
      searchBook: _searchBook,
      onQueryChanged: _onSearchQueryChanged,
      onSelectBookMatch: _openReaderBookSearchResult,
      onSelect:
          corpus == null
              ? _openReaderSearchResult
              : (plainIndex) =>
                  _openReaderSearchResult(corpus.toCharOffset(plainIndex)),
    );
  }

  Future<ReaderBookSearchResponse> _searchBook(
    String query,
    bool Function() isCancelled,
  ) async {
    final loader = _contentLoader;
    if (loader == null) {
      return (
        matches: const <ReaderBookSearchMatch>[],
        truncated: false,
        incomplete: true,
      );
    }
    final book = await ref.read(parsedBookProvider(widget.itemId).future);
    if (isCancelled()) {
      return (
        matches: const <ReaderBookSearchMatch>[],
        truncated: false,
        incomplete: false,
      );
    }
    final chapters = loader.allChapters;
    final results = <ReaderBookSearchMatch>[];
    var incomplete = false;
    var truncated = false;
    for (var index = 0; index < chapters.length; index++) {
      if (isCancelled()) break;
      final chapter = chapters[index];
      try {
        final cachedData = loader.getByChapterId(chapter.id);
        final ChapterSearchCorpus corpus;
        if (cachedData != null) {
          corpus = cachedData.searchCorpus;
        } else {
          final content =
              loader.contentFor(chapter.id) ??
              await getChapterContent(ref, widget.itemId, book, chapter.id);
          if (isCancelled()) break;
          if (content == null) {
            incomplete = true;
            continue;
          }
          corpus = await loader.searchCorpusForChapter(
            chapterId: chapter.id,
            content: content,
          );
          if (isCancelled()) break;
        }
        final remaining = readerSearchMatchLimit - results.length;
        final scan =
            !kIsWeb && corpus.plainText.length >= readerSearchIsolateThreshold
                ? await compute(scanReaderSearchChunk, (
                  corpus.plainText,
                  query,
                  remaining,
                ))
                : scanReaderSearchChunk((corpus.plainText, query, remaining));
        for (final offset in scan.offsets) {
          results.add(
            ReaderBookSearchMatch.fromText(
              chapterId: chapter.id,
              chapterTitle: chapter.title,
              plainText: corpus.plainText,
              plainOffset: offset,
              matchLength: query.length,
              charOffset: corpus.toCharOffset(offset),
            ),
          );
        }
        if (scan.truncated) {
          truncated = true;
          break;
        }
      } catch (_) {
        incomplete = true;
      }
      await Future<void>.delayed(Duration.zero);
    }
    return (matches: results, truncated: truncated, incomplete: incomplete);
  }

  void _openReaderBookSearchResult(ReaderBookSearchMatch result) {
    if (result.chapterId == _currentChapterId) {
      _openReaderSearchResult(result.charOffset);
      return;
    }
    _closeReaderPanel();
    unawaited(
      switchToChapter(
        result.chapterId,
        intent: ReaderChapterNavigationIntent.offset(
          result.charOffset,
          offerReturn: true,
        ),
      ),
    );
  }

  String? _extractPreviewExcerpt() {
    final data = _contentLoader?.get(_currentChapterId, _settings);
    if (data == null) return null;
    for (final block in data.blocks) {
      if (block is ParagraphBlock) {
        final buf = StringBuffer();
        for (final line in block.lines) {
          for (final span in line.spans) {
            buf.write(span.text);
          }
        }
        final text = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
        if (text.length >= 24) {
          return text.length > 140 ? '${text.substring(0, 140)}…' : text;
        }
      }
    }
    return null;
  }

  List<Widget> _buildReaderPanels(
    ReaderItemDetail detail,
    ReaderChapterContent content,
    ReaderControlLayout layout, {
    bool sampleChrome = false,
  }) {
    final active = _panelCoordinator.active;
    final l10n = AppLocalizations.of(context);
    final title = switch (active) {
      ReaderPanelType.contents => l10n.readerTableOfContents,
      ReaderPanelType.settings => l10n.readerSettingsTitle,
      ReaderPanelType.search => l10n.readerSearchInBook,
      ReaderPanelType.annotations => l10n.readerAnnotations,
      ReaderPanelType.shortcuts => l10n.readerShortcutsTitle,
      null => '',
    };
    final Widget? panelChild =
        active == null
            ? null
            : switch (active) {
              ReaderPanelType.contents => _buildChapterPanel(detail),
              ReaderPanelType.settings => ReaderViewSettingsPanel(
                settings: _settings,
                onSettingsChanged: onSettingsChanged,
                mobile: sampleChrome,
                previewText: _extractPreviewExcerpt(),
                isFullscreen:
                    isDesktopPlatform
                        ? ref.watch(
                          windowChromeControllerProvider.select(
                            (s) => s.isFullscreen,
                          ),
                        )
                        : fs.isFullscreen,
                onToggleFullscreen:
                    (isDesktopPlatform || isWebPlatform)
                        ? _toggleReaderFullscreen
                        : null,
              ),
              ReaderPanelType.search => _buildSearchPanel(content),
              ReaderPanelType.annotations =>
                _annotationHandler?.buildPanel(
                      context,
                      bookmarks: _bookmarks,
                      onSelectBookmark: (bm) {
                        onAnnotationSelected(bm.chapterId, bm.charOffset);
                      },
                      onDeleteBookmark: (bm) async {
                        await ref
                            .read(readerDataManagerProvider)
                            .deleteBookmark(bm.id);
                        await checkBookmarkState();
                      },
                      // 原型页脚无操作条，书签入口迁到本书签页签。
                      onAddBookmark:
                          _bookmarkBusy
                              ? null
                              : () =>
                                  unawaited(toggleBookmark(detail, content)),
                      isBookmarked: _isBookmarked,
                    ) ??
                    const SizedBox.shrink(),
              ReaderPanelType.shortcuts => ReaderShortcutPanel(
                settings: _settings,
                isComic: false,
              ),
            };

    // 桌面宽窗：由 DesktopReaderPopoverHost 常驻管理，解耦遮罩淡入淡出与抽屉水平滑移，
    // 严格跟随浅色 / 护眼 / 深色纸面主题，阅读设置面板不加暗纱以保正文色彩还原。
    if (!sampleChrome && layout.usesSidePanel) {
      final popoverWidth = switch (active) {
        ReaderPanelType.contents => 360.0,
        ReaderPanelType.settings => 376.0,
        ReaderPanelType.search => 396.0,
        ReaderPanelType.annotations => 376.0,
        ReaderPanelType.shortcuts => 360.0,
        null => 376.0,
      };
      return [
        Positioned.fill(
          child: DesktopReaderPopoverHost(
            key: const ValueKey('desktop-reader-popover-host'),
            isOpen: active != null,
            alignLeft: false,
            width: popoverWidth,
            eyebrow: title,
            palette: _settings.palette,
            showScrim: active != ReaderPanelType.settings,
            onDismissOutside: _closeReaderPanel,
            child:
                panelChild == null
                    ? null
                    : KeyedSubtree(key: ValueKey(active), child: panelChild),
          ),
        ),
      ];
    }

    final Widget overlay;
    if (active == null || panelChild == null) {
      overlay = const SizedBox.shrink(key: ValueKey('reader-panel-none'));
    } else if (sampleChrome &&
        ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))) {
      // 平板端（短边 >= 700dp）按原型 `.mr-aside` 呈现右侧 360dp 悬浮毛玻璃抽屉，不重排正文。
      overlay = _MobileTabletAsideDrawer(
        key: ValueKey('mobile-aside-$active'),
        title: title,
        eyebrow: detail.item.title,
        settings: _settings,
        onClose: _closeReaderPanel,
        child: panelChild,
      );
    } else {
      overlay = ReaderAdaptivePanelOverlay(
        key: ValueKey(active),
        title: title,
        settings: _settings,
        layout: layout,
        eyebrow: detail.item.title,
        shrinkWrapHeight: active == ReaderPanelType.settings,
        onClose: _closeReaderPanel,
        child: panelChild,
      );
    }
    // 移动端 / 平板端槽位常驻，由 AnimatedSwitcher 承载柔和进退场。
    return [
      Positioned.fill(
        child: AnimatedSwitcher(
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          reverseDuration: MotionToken.reduced(context, MotionToken.fast),
          switchInCurve: MotionToken.curve,
          switchOutCurve: MotionToken.curveIn,
          transitionBuilder:
              (child, animation) => FadeTransition(
                opacity: animation,
                alwaysIncludeSemantics: true,
                child: child,
              ),
          layoutBuilder:
              (currentChild, previousChildren) =>
                  excludeExitingSemanticsStack(currentChild, [
                    for (final child in previousChildren)
                      IgnorePointer(child: child),
                  ], fit: StackFit.expand),
          child: overlay,
        ),
      ),
    ];
  }
}

/// 平板端（>=700dp）悬浮毛玻璃右侧抽屉，对齐原型 `.mr-aside` 规范：
/// 宽 `min(360, 44vw)`，圆角 20，26px 高斯模糊，点击左侧渐变遮罩收起，不重排正文。
class _MobileTabletAsideDrawer extends StatelessWidget {
  const _MobileTabletAsideDrawer({
    required this.title,
    required this.eyebrow,
    required this.settings,
    required this.onClose,
    required this.child,
    super.key,
  });

  final String title;
  final String eyebrow;
  final ReaderViewSettings settings;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final drawerWidth = math.min(360.0, media.size.width * 0.44);
    final pad = media.padding;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child:
                LowPerfScope.isLowPerf(context)
                    ? DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Colors.black.withValues(alpha: 0.08),
                            Colors.black.withValues(alpha: 0.34),
                          ],
                        ),
                      ),
                    )
                    : ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                Colors.black.withValues(alpha: 0.08),
                                Colors.black.withValues(alpha: 0.34),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
          ),
        ),
        Positioned(
          top: 10 + pad.top,
          right: 10 + pad.right,
          bottom: 10 + pad.bottom,
          width: drawerWidth,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: MobileEnvBlur(
              sigma: 26,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  // 实底模式 100% 不透明，杜绝无模糊时下方正文透字叠加；
                  // 玻璃模式在 26px 高斯模糊之上维持高可读半透底。
                  color: settings.surfaceColor.withValues(
                    alpha: LowPerfScope.isSolidSurface(context) ? 1.0 : 0.92,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: settings.onSurfaceColor.withValues(alpha: 0.14),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (eyebrow.isNotEmpty)
                                  Text(
                                    eyebrow,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: settings.onSurfaceVariantColor,
                                      fontSize: AppTypography.labelMicro,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: settings.onSurfaceColor,
                                    fontSize: AppTypography.titleMedium,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: onClose,
                            icon: Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: settings.onSurfaceVariantColor,
                            ),
                            tooltip:
                                MaterialLocalizations.of(
                                  context,
                                ).closeButtonTooltip,
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: settings.onSurfaceColor.withValues(alpha: 0.1),
                    ),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeBottom: true,
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
