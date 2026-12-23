part of 'reader_view_page.dart';

/// 章节加载失败提示：能确定可执行动作时不用通用文案。
///
/// 未标注原因的失败（例如本地整本超过解析上限）走通用文案，
/// 不猜测成"需要联网"。
String chapterLoadErrorMessage(
  AppLocalizations l10n,
  ReaderChapterFailure? reason,
) {
  return switch (reason) {
    ReaderChapterFailure.needsNetwork => l10n.readerChapterNeedsNetwork,
    ReaderChapterFailure.needsReparse => l10n.readerChapterNeedsReparse,
    ReaderChapterFailure.unsupportedEncoding =>
      l10n.readerChapterUnsupportedEncoding,
    null => l10n.readerChapterLoadFailed,
  };
}

/// [_ReaderViewPageState] 的根构建树：路由退出、详情/章节错误与骨架态。
extension _ReaderViewPageRootBuild on _ReaderViewPageState {
  /// 退出阅读页的唯一入口：顶栏返回、Esc 与系统返回都必须走这里。
  ///
  /// 只调 `safePop()` 的那两条路径会让 `PopScope` 收到 `didPop == true` 后直接 return，
  /// 本次上报与详情页缓存失效一起被跳过——读者退出后进度条还停在进书前的位置，
  /// 刚改过的批注与书签也要等下一次进详情页才出现。
  void handleReaderExit() {
    if (exitRequested) {
      return;
    }
    if (isDesktopPlatform &&
        ref.read(windowChromeControllerProvider).isFullscreen) {
      unawaited(
        ref.read(windowChromeControllerProvider.notifier).toggleFullscreen(),
      );
    } else if (isWebPlatform && fs.isFullscreen) {
      fs.toggleFullscreen();
    }
    clearReaderSelection();
    syncProgressSync();
    // 详情页必须等本次上报落库之后再失效：同一帧立即失效会让详情页重拉到
    // 还没更新的进度，续读指针显示回跳。导航不等上报结果。
    // 失效走容器而不是 ref——本页即将退出，Element 卸载后 ref 不再可用。
    final container = ProviderScope.containerOf(context, listen: false);
    unawaited(
      _syncProgressOnExit().whenComplete(() {
        container.invalidate(readerItemDetailProvider(widget.itemId));
        container.invalidate(readerItemAnnotationsProvider(widget.itemId));
        container.invalidate(readerItemBookmarksProvider(widget.itemId));
      }),
    );
    // 口径与 ReaderSessionRecorder 一致：只算前台活跃分钟，不足 1 分钟按 1 分钟提示。
    final displayMins = math.max(
      1,
      (_activeReadingDuration.inSeconds / 60).round(),
    );
    // 停留时长不是过渡动画，放变量里避免被“动画时长必须过 MotionToken”的行匹配误报。
    const sessionToastDuration = Duration(seconds: 2);
    // 桌面端经 showOmniFeedback 自动桥接新版底部磨砂 DesktopToast，
    // 彻底消除残留的 Material SnackBar。
    showOmniFeedback(
      context,
      AppLocalizations.of(context).readerSessionSaved(displayMins),
      severity: OmniFeedbackSeverity.info,
      duration: sessionToastDuration,
    );
    safePop();
  }

  Widget buildReaderView(BuildContext context) {
    final detailAsync = ref.watch(readerItemDetailProvider(widget.itemId));
    final bookAsync = ref.watch(parsedBookProvider(widget.itemId));
    if (detailAsync.asData?.value.item.isComic == false) {
      ref.watch(cachedBookHandleProvider(widget.itemId));
      ref.watch(epubParserServiceProvider(widget.itemId));
      // TXT 兜底链的整本解码缓存必须随阅读页保活：该服务只被 ref.read 取用，
      // 没有监听就会在每次读取后被回收，导致离线切章反复解码整本书。
      ref.watch(txtParserServiceProvider);
    }

    // 从已解析的书籍中按需加载当前章节内容
    final latestParsedBook = bookAsync.asData?.value;
    final parsedBook = latestParsedBook ?? _parsedBookSnapshot;
    final loadedContent = _cachedContent;
    // 章节列表按 parsedBook 身份缓存，避免每次 build O(章节) 重分配。
    final chapters = _cachedChaptersFor(parsedBook);
    _scheduleReaderBuildWork(
      latestParsedBook: latestParsedBook,
      loadedContent: loadedContent,
      chapters: chapters,
      providerHasError: bookAsync.hasError && parsedBook == null,
    );

    final canvasColor = _settings.readerCanvasColorFor(
      MediaQuery.sizeOf(context),
    );
    final lightCanvas = canvasColor.computeLuminance() > 0.5;
    final overlayStyle =
        lightCanvas ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          handleReaderExit();
        },
        child: Scaffold(
          backgroundColor: canvasColor,
          body: detailAsync.when(
            data: (detail) {
              if (bookAsync.hasError && parsedBook == null) {
                return AppErrorView(
                  message: AppLocalizations.of(context).readerChapterLoadFailed,
                  onBack: handleReaderExit,
                  onRetry: () {
                    ref.invalidate(parsedBookProvider(widget.itemId));
                  },
                );
              }
              final content = loadedContent ?? _cachedContent;

              // 章节正文取到后，排版/分页仍可能失败。这个状态必须优先于正文
              // 构建，否则用户会得到一整页不可交互的纸面而没有恢复路径。
              if (_chapterLoadCoordinator.hasFailed(_currentChapterId)) {
                return AppErrorView(
                  message: chapterLoadErrorMessage(
                    AppLocalizations.of(context),
                    _chapterLoadCoordinator.failureReason,
                  ),
                  onBack: handleReaderExit,
                  onRetry: () {
                    _chapterLoadCoordinator.clearFailure(_currentChapterId);
                    if (content != null && _contentLoader != null) {
                      _updateState(() {});
                      unawaited(loadCurrentChapter(content));
                      return;
                    }
                    _updateState(() {});
                    if (parsedBook != null) {
                      unawaited(loadChapterContentIfNeeded(parsedBook));
                    }
                  },
                );
              }

              if (kDebugMode) {
                readerDebugLog(
                  'ReaderView build: content=${content != null}, _contentLoader=${_contentLoader != null}, _isLoadingChapter=$_isLoadingChapter, chapters=${chapters.length}',
                );
              }
              if (content == null || _contentLoader == null) {
                if (parsedBook != null &&
                    _chapterLoadCoordinator.hasFailed(_currentChapterId)) {
                  return AppErrorView(
                    message: chapterLoadErrorMessage(
                      AppLocalizations.of(context),
                      _chapterLoadCoordinator.failureReason,
                    ),
                    onBack: handleReaderExit,
                    onRetry: () {
                      _chapterLoadCoordinator.clearFailure(_currentChapterId);
                      _updateState(() {});
                      unawaited(loadChapterContentIfNeeded(parsedBook));
                    },
                  );
                }
                if (kDebugMode) {
                  readerDebugLog(
                    'ReaderView: showing skeleton (content=${content != null}, loader=${_contentLoader != null})',
                  );
                }
                if (_isSwitchingChapter && !_showChapterLoadingOverlay) {
                  return ColoredBox(color: canvasColor);
                }
                return _buildReaderSkeleton();
              }

              // Provider 数据更新检测：仅在章节加载完成后检查
              if (!_isLoadingChapter &&
                  _contentLoader!.get(_currentChapterId, _settings) != null) {
                final latestSnapshot = ReaderProgressSnapshot.fromServer(
                  detailAsync.asData?.value.progress,
                );
                final latestTime = latestSnapshot.updatedAt;
                final shouldApply =
                    latestSnapshot.chapterId == _currentChapterId &&
                    latestTime != null &&
                    (_lastAppliedProgressAt == null ||
                        latestTime.isAfter(_lastAppliedProgressAt!)) &&
                    !_isOwnProgressEcho(latestSnapshot);
                if (shouldApply) {
                  scheduleProgressSnapshotApply(latestSnapshot);
                }
              }

              return _buildReader(detail, content);
            },
            error:
                (e, _) => AppErrorView(
                  message:
                      describeUserFacingError(
                        e,
                        l10n: AppLocalizations.of(context),
                      ).displayMessage,
                  onBack: handleReaderExit,
                  onRetry:
                      () => ref.invalidate(
                        readerItemDetailProvider(widget.itemId),
                      ),
                ),
            loading: _buildReaderSkeleton,
          ),
        ),
      ),
    );
  }
}
