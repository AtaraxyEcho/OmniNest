import 'dart:async';

import 'package:omninest/app/theme/app_typography.dart';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart'
    show GestureBinding, PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/font_scale_scope.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/lenient_uri_decode.dart';
import 'package:omninest/features/reader/application/reader_chapter_load_coordinator.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_view_page.dart';
import 'package:omninest/features/reader/presentation/widgets/block_clipper.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_loader.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_navigation.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_end_card.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_cover_page.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_html_parser.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_locator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_pagination_engine.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_position_tracker.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_return_to_progress_control.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_selection_key_actions.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_mixin.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_viewport_metrics.dart';
import 'package:omninest/features/reader/presentation/widgets/scroll_restore.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

part 'reader_view_page_builders_return.dart';

/// reader_view_page.dart 的构建方法 mixin。
///
/// 通过 getter/setter 访问 State 字段，避免私有成员访问限制。
mixin ReaderViewPageBuilders on ConsumerState<ReaderViewPage> {
  /// 扩展方法使用的状态更新入口：mounted 检查后调用 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }

  bool _readerRebuildScheduled = false;
  bool _viewportUpdateScheduled = false;
  Size? _pendingViewportSize;
  bool _pageNavigatorWarmupScheduled = false;
  String? _pageCountWarmupChapterId;
  bool _scrollRestoreScheduled = false;
  bool _pageRestoreScheduled = false;
  ReaderProgressSnapshot? _pendingProgressSnapshot;
  bool _progressSnapshotApplyScheduled = false;
  DateTime? _lastDeskWheelAt;

  // ── State 字段访问器（由 State 实现） ──
  ReaderContentLoader? get contentLoader;
  ReaderPositionTracker get positionTracker;
  ScrollController get scrollController;
  ScrollRestore get restore;
  ReaderViewSettings get settings;
  String get currentChapterId;

  /// 搜索面板当前查询词（空串表示未搜索），正文按它实时叠加命中高亮。
  String get activeSearchQuery;
  bool get isPageMode;
  int get pageModePage;
  set pageModePage(int value);

  /// 当前页是否已加书签（由 library actions mixin 维护），页角缎带用它。
  bool get isBookmarked;
  ValueNotifier<int> get pageCountNotifier;
  bool get isRestoringProgress;
  set isRestoringProgress(bool value);
  DateTime get restoreSilenceUntil;
  set restoreSilenceUntil(DateTime value);
  double get scrollProgress;
  set scrollProgress(double value);

  /// 全书进度（0..1），未知时为 null；章末卡片用它写位次行。
  double? get lastKnownBookProgress;
  double? get pendingChapterProgress;
  set pendingChapterProgress(double? value);
  int? get pendingRestoreCharOffset;
  set pendingRestoreCharOffset(int? value);
  DateTime get lastPointerDownTime;
  set lastPointerDownTime(DateTime value);
  Size? get pageViewportSize;
  set pageViewportSize(Size? value);
  ReaderViewportMetrics? get lastViewportMetrics;
  set lastViewportMetrics(ReaderViewportMetrics? value);
  EdgeInsets get lastSafePadding;
  bool get showReturnControl;
  bool get showControls;
  bool get showRemoteProgressCue;
  ReaderProgressSnapshot? get remoteProgressCandidate;
  bool get modeSwitchInProgress;
  set modeSwitchInProgress(bool value);
  int? get modeSwitchAnchor;
  set modeSwitchAnchor(int? value);
  int get restoreTargetCharOffset;
  set restoreTargetCharOffset(int value);
  bool get isSwitchingChapter;
  bool get isLoadingChapter;
  bool get selectionActive;

  /// 翻页前清掉正文选区（由 ReaderViewPageMixin 实现），避免选字后热区卡死。
  void clearReaderSelection();
  void registerReaderSelectionKeyActions(ReaderSelectionKeyActions? actions);
  ReaderChapterLoadCoordinator get chapterLoadCoordinator;
  ReaderPageLocator get pageLocator;
  dynamic get annotationHandler;
  String get itemId;
  ReaderPageTurnController get pageTurnController;

  // ── 跨 mixin 方法（由 State 实现） ──
  void dismissReturnSnackBar();
  void updateProgressFromPage();
  void tryNavigateChapter(int offset);
  void toggleControls();
  void returnToOriginalProgress();
  void jumpToRemoteProgress();
  void ensureScrollMetricsFresh();
  void onViewportChanged(Size newSize);
  Future<int?> findPageByCharOffset(ChapterData chapterData, int charOffset);
  Future<void> switchToChapter(
    String chapterId, {
    required ReaderChapterNavigationIntent intent,
  });
  void scheduleLocalProgressSave({
    required double chapterProgress,
    required int charOffset,
    required String mode,
  });
  void onReaderSelectionActive(bool active);
  DateTime? get lastAppliedProgressAt;
  void applyProgressSnapshot(ReaderProgressSnapshot snapshot, {bool force});
  void prefetchNextChapterAtBoundary(int pageIndex);

  /// 反向章界回退：用户在窗口顶部继续上滚时回退到上一章末尾，
  /// 由 ReaderViewPageInteractionMixin 实现并在滚动内容越界时调用。
  void handleBackwardChapterOverscroll();

  // ── 页面尺寸（单一几何事实源，dispose 期安全读缓存） ──

  ReaderViewportMetrics resolveViewportMetrics({
    Size? viewportOverride,
    double? textScaleOverride,
    EdgeInsets? safePaddingOverride,
  }) {
    final cached = lastViewportMetrics;
    final viewport =
        viewportOverride ??
        pageViewportSize ??
        cached?.viewportSize ??
        (mounted ? MediaQuery.sizeOf(context) : const Size(1280, 800));
    final textScale =
        textScaleOverride ??
        cached?.textScale ??
        (mounted ? FontScaleScope.systemScalerOf(context).scale(1.0) : 1.0);
    final safePadding =
        safePaddingOverride ??
        (mounted ? MediaQuery.viewPaddingOf(context) : lastSafePadding);
    final metrics = ReaderViewportMetrics.resolve(
      viewportSize: viewport,
      settings: settings,
      textScale: textScale,
      safePadding: safePadding,
    );
    lastViewportMetrics = metrics;
    return metrics;
  }

  double computePageWidth() => resolveViewportMetrics().pageWidth;

  double computePageHeight() => resolveViewportMetrics().pageHeight;

  double get viewportAnchorY {
    final metrics = resolveViewportMetrics();
    return metrics.viewportSize.height * 0.25;
  }

  int computePageCharOffset(int pageIndex) {
    final pageWidth = computePageWidth();
    final pageHeight = computePageHeight();
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final slice = contentLoader?.computePage(
      chapterId: currentChapterId,
      settings: settings,
      pageWidth: pageWidth,
      pageHeight: pageHeight,
      pageIndex: pageIndex,
      textScale: textScale,
    );
    if (slice != null) return slice.startCharOffset;
    // 章末收页没有正文切片，它的位置就是本章末尾。退回 0 会让读者在章末合上书、
    // 再开时从章首读起——判据收在 readerPageCharOffset，进度与恢复共用同一条。
    final data = contentLoader?.get(currentChapterId, settings);
    if (data == null) return 0;
    final navigator = data.getOrCreatePageNavigator(
      pageWidth,
      pageHeight,
      settings,
      textScale: textScale,
    );
    return readerPageCharOffset(
      slice: slice,
      pageIndex: pageIndex,
      contentPages: navigator.readablePageCount,
      fullyPaginated: navigator.isFullyPaginated,
      totalChars: data.totalChars,
    );
  }

  PageTurnMode parsePageTurnMode(String mode) {
    return switch (mode) {
      'cover' => PageTurnMode.cover,
      'fade' => PageTurnMode.fade,
      _ => PageTurnMode.slide,
    };
  }

  int? resolveAnchorCharOffset(String chapterId, String? anchor) {
    if (anchor == null || anchor.isEmpty) {
      return 0;
    }
    final data = contentLoader?.getByChapterId(chapterId);
    final htmlContent = data?.content.content;
    if (htmlContent == null || htmlContent.isEmpty) {
      return null;
    }
    // 首选解析期记下的锚点位置：与块偏移、页区间同一个字符域。
    final recorded = data!.anchors[anchor];
    if (recorded != null) {
      return recorded.clamp(0, data.totalChars);
    }
    final anchorOffset = _findAnchorHtmlOffset(htmlContent, anchor);
    if (anchorOffset == null) {
      return null;
    }
    // 兜底：锚点挂在解析期没有落到的位置（例如被跳过的非正文子树里）时，
    // 只能按纯文本前缀反推。这一份与字符域不同口径（实体、`<title>`、标签空白
    // 都不在块的字符计数里），所以只在查不到记录时才用。
    final prefix = htmlContent.substring(0, anchorOffset);
    final plainPrefix = stripHtml(prefix);
    return plainPrefix.length.clamp(0, data.totalChars).toInt();
  }

  int? _findAnchorHtmlOffset(String html, String anchor) {
    final escaped = RegExp.escape(anchor);
    final pattern = RegExp(
      '\\s(?:id|name)\\s*=\\s*["\\\']$escaped["\\\']',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(html);
    return match?.start;
  }
}

/// 本次物理页回调是否只是模式切换落地的回声。
///
/// 落地页的页首偏移比冻结锚点更浅，按它记账会把刚切完模式的位置凭空退回
/// 页首；换到别的页面才说明用户真实翻过页。单击只切换工具栏可见性，不再
/// 参与该判定。
bool isModeSwitchLandingEcho({
  required bool anchorActive,
  required int changedPageIndex,
  required int landedPageIndex,
}) {
  return anchorActive && changedPageIndex == landedPageIndex;
}

/// 重建与视口/分页预热的调度方法。
extension ReaderViewPageBuildersSchedule on ReaderViewPageBuilders {
  void _requestReaderRebuild() {
    if (!mounted) {
      return;
    }
    if (_readerRebuildScheduled) {
      return;
    }
    _readerRebuildScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readerRebuildScheduled = false;
      if (mounted) {
        _updateState(() {});
      }
    });
  }

  void scheduleProgressSnapshotApply(ReaderProgressSnapshot snapshot) {
    final updatedAt = snapshot.updatedAt;
    if (updatedAt == null) {
      return;
    }
    final appliedAt = lastAppliedProgressAt;
    if (appliedAt != null && !updatedAt.isAfter(appliedAt)) {
      return;
    }
    final pendingAt = _pendingProgressSnapshot?.updatedAt;
    if (pendingAt != null && !updatedAt.isAfter(pendingAt)) {
      return;
    }
    _pendingProgressSnapshot = snapshot;
    if (_progressSnapshotApplyScheduled) {
      return;
    }
    _progressSnapshotApplyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _progressSnapshotApplyScheduled = false;
      final nextSnapshot = _pendingProgressSnapshot;
      _pendingProgressSnapshot = null;
      if (!mounted || nextSnapshot == null) {
        return;
      }
      final nextUpdatedAt = nextSnapshot.updatedAt;
      final currentAppliedAt = lastAppliedProgressAt;
      if (nextUpdatedAt == null ||
          (currentAppliedAt != null &&
              !nextUpdatedAt.isAfter(currentAppliedAt))) {
        return;
      }
      applyProgressSnapshot(nextSnapshot);
    });
  }

  void _scheduleViewportUpdate(Size viewportSize) {
    _pendingViewportSize = viewportSize;
    if (_viewportUpdateScheduled) {
      return;
    }
    _viewportUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportUpdateScheduled = false;
      final nextSize = _pendingViewportSize;
      _pendingViewportSize = null;
      if (!mounted || nextSize == null || pageViewportSize == nextSize) {
        return;
      }
      pageViewportSize = nextSize;
      onViewportChanged(nextSize);
    });
  }

  void _schedulePageNavigatorWarmup(
    PageNavigator navigator,
    int pageIndex,
    String chapterId,
  ) {
    if (_pageNavigatorWarmupScheduled) {
      return;
    }
    _pageNavigatorWarmupScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pageNavigatorWarmupScheduled = false;
      if (!mounted || currentChapterId != chapterId) {
        return;
      }
      // 换章后重置就绪页数，避免旧章页数造成边界误判。
      if (_pageCountWarmupChapterId != chapterId) {
        _pageCountWarmupChapterId = chapterId;
        pageCountNotifier.value = 0;
      }
      navigator.ensurePage(pageIndex);
      if (settings.usesBookDesk) {
        navigator.ensurePage(pageIndex + 1);
      }
      final initialDisplay = readerDisplayPageCount(
        contentPages: navigator.displayTotalPages,
        fullyPaginated: true,
      );
      if (pageCountNotifier.value != initialDisplay) {
        pageCountNotifier.value = initialDisplay;
      }
      navigator.scheduleFullPagination(
        isCancelled: () => !mounted || currentChapterId != chapterId,
        onCompleted: () {
          if (!mounted || currentChapterId != chapterId) return;
          final exact = readerDisplayPageCount(
            contentPages:
                navigator.confirmedTotalPages ?? navigator.readablePageCount,
            fullyPaginated: true,
          );
          if (pageCountNotifier.value != exact) {
            pageCountNotifier.value = exact;
          }
        },
      );
    });
  }
}

const Duration _deskWheelThrottle = Duration(milliseconds: 320);

/// 翻页/滚动模式的页面内容构建方法。
extension ReaderViewPageBuildersContent on ReaderViewPageBuilders {
  void _handlePageModeDeskPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) {
      return;
    }
    lastPointerDownTime = DateTime.now();
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return;
    }
    final dx = event.scrollDelta.dx;
    final dy = event.scrollDelta.dy;
    final primaryDelta = dy.abs() >= dx.abs() ? dy : dx;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!mounted || !isPageMode) {
        return;
      }
      if (primaryDelta.abs() < 24) {
        return;
      }
      final now = DateTime.now();
      final last = _lastDeskWheelAt;
      if (last != null && now.difference(last) < _deskWheelThrottle) {
        return;
      }
      _lastDeskWheelAt = now;
      if (selectionActive) clearReaderSelection();
      if (primaryDelta > 0) {
        pageTurnController.next();
      } else {
        pageTurnController.previous();
      }
    });
  }
  // ── 翻页模式 ──

  Widget buildPageModeContent(
    ReaderChapterContent content,
    ReaderItemDetail detail,
  ) {
    final chapters = contentLoader?.allChapters ?? [];
    final chapterIdx = chapters.indexWhere((c) => c.id == currentChapterId);
    final currentChapter = chapterIdx >= 0 ? chapters[chapterIdx] : null;
    final chapterTitle =
        content.title.isNotEmpty
            ? content.title
            : (currentChapter?.title ?? '');

    return LayoutBuilder(
      builder: (context, constraints) {
        final fallbackSize = MediaQuery.sizeOf(context);
        final viewportSize = Size(
          constraints.maxWidth.isFinite && constraints.maxWidth > 0
              ? constraints.maxWidth
              : fallbackSize.width,
          constraints.maxHeight.isFinite && constraints.maxHeight > 0
              ? constraints.maxHeight
              : fallbackSize.height,
        );
        final viewportChanged = pageViewportSize != viewportSize;
        if (viewportSize.width.isFinite &&
            viewportSize.height.isFinite &&
            viewportChanged) {
          _scheduleViewportUpdate(viewportSize);
        }
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final pageLayout = ReaderControlLayout.resolve(
          viewport: viewportSize,
          fontSize: settings.fontSize,
          textScale: textScale,
        );
        final chromeLayout = ReaderChromeLayout.resolve(
          immersiveMode: settings.immersiveMode,
          isPageMode: true,
        );
        // 单一几何事实源：测量、分页、恢复与渲染全部从此处取值，根除缓存乒乓。
        final metrics = resolveViewportMetrics(
          viewportOverride: viewportSize,
          textScaleOverride: textScale,
          safePaddingOverride: MediaQuery.viewPaddingOf(context),
        );
        final spread = metrics.isSpread;
        final frame = metrics.frameSize;
        final halfWidth = metrics.halfWidth;
        final pageInsets = metrics.pageInsets;
        final pageWidth = metrics.pageWidth;
        final pageHeight = metrics.pageHeight;
        final folioBottom = metrics.folioBottom;
        final alignedPageIndex = metrics.alignPageIndex(pageModePage);
        final data = contentLoader?.get(currentChapterId, settings);
        final navigator = data?.getOrCreatePageNavigator(
          pageWidth,
          pageHeight,
          settings,
          textScale: textScale,
        );
        final contentPages = navigator?.readablePageCount ?? 0;
        final hasMore = !(navigator?.isFullyPaginated ?? false);
        // 章末收页挂在正文之后。稿子的 `.chapter-end` 在滚动模式里跟着最后一句走，
        // 而翻页模式一屏就是一页：末页剩余空间实测有约两成不足一张卡片（168px），
        // 钉在页底就会挤掉正文最后几行——翻页内容层不可滚，被挤掉的是看不见的字。
        final pageCount = readerDisplayPageCount(
          contentPages: contentPages,
          fullyPaginated: !hasMore,
        );
        if (navigator != null && data != null) {
          _schedulePageNavigatorWarmup(navigator, pageModePage, data.chapterId);
        }

        if (pendingRestoreCharOffset != null && data != null) {
          _schedulePendingPageCharOffsetRestore(data);
        }

        final pageView = ReaderPageView(
          key: ValueKey(
            'reader-page-$currentChapterId-'
            '${settings.pageTurnMode}-${spread ? 'spread' : 'single'}',
          ),
          spread: spread,
          paperEdgeColor: settings.paperEdgeColor,
          deskColor:
              settings.usesBookDeskFor(viewportSize)
                  ? settings.bookDeskColor
                  : null,
          bookmarked: isBookmarked,
          // 仅对真正影响书页排版的字段求 hash，拖动外层亮度/暖色滑块不再误触发 Book 快照重抓。
          contentRevision: Object.hash(
            settings.themeIndex,
            settings.fontSize,
            settings.lineHeight,
            settings.fontFamily,
            settings.justify,
            settings.marginPreset,
            settings.followBookTypesetting,
            annotationHandler?.chapterAnnotations.length ?? 0,
            activeSearchQuery,
          ),
          crossChapterSnapshotBuilder: (delta) {
            final targetChapterIdx = chapterIdx + delta;
            if (targetChapterIdx < 0 || targetChapterIdx >= chapters.length) {
              return null;
            }
            return ColoredBox(
              color: settings.surfaceColor,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    chapters[targetChapterIdx].title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: settings.onSurfaceVariantColor,
                      fontSize: AppTypography.titleMedium,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          },
          controller: pageTurnController,
          pageCountNotifier: pageCountNotifier,
          state: PagedState(
            chapterId: currentChapterId,
            pageIndex: alignedPageIndex,
            pageCount: pageCount,
            hasMore: hasMore,
            hasPreviousChapter: chapterIdx > 0,
            hasNextChapter: chapterIdx < chapters.length - 1,
            isPaginating:
                isSwitchingChapter ||
                isLoadingChapter ||
                chapterLoadCoordinator.isLoading ||
                pageLocator.isLocating ||
                isRestoringProgress,
          ),
          selectionActive: selectionActive,
          onClearSelection: clearReaderSelection,
          snapshotPageBuilder: (index) {
            if (index < 0) return null;
            final slice = contentLoader?.computePage(
              chapterId: currentChapterId,
              settings: settings,
              pageWidth: pageWidth,
              pageHeight: pageHeight,
              pageIndex: index,
              textScale: textScale,
            );
            if (slice == null) {
              final confirmed = navigator?.confirmedTotalPages ?? contentPages;
              return index == confirmed
                  ? _buildChapterEndPage(detail, pageLayout, chromeLayout)
                  : null;
            }
            final pageData = contentLoader?.get(currentChapterId, settings);
            if (pageData == null) return null;
            // 补齐封面章首页快照分支，杜绝封面页点击翻页瞬间变成普通正文模板。
            if (index == 0 && isDedicatedCoverPage(blocks: pageData.blocks)) {
              return ReaderCoverPage(
                title:
                    pageData.content.title.isNotEmpty
                        ? pageData.content.title
                        : chapterTitle,
                settings: settings,
                visibleBlocks: _sliceVisibleBlocks(pageData, slice),
                itemId: itemId,
              );
            }
            return _PageWithFolio(
              number: index + 1,
              folioBottom: folioBottom,
              folioColor: settings.onSurfaceColor.withValues(alpha: 0.56),
              bookmarked: false,
              ribbonRight: (spread ? halfWidth : frame.width) * 0.08,
              child: buildPageContent(
                pageData,
                slice,
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: pageInsets,
                pageContentWidth: pageWidth,
                selectionDisabled: true,
              ),
            );
          },
          pageBuilder: (index) {
            if (index < 0) return null;
            // A2 修复：不再用 index >= contentPages 硬截断，直接按需推进 getSlice，
            // 杜绝后台全章分页期间快速翻页出现白页。
            final slice = contentLoader?.computePage(
              chapterId: currentChapterId,
              settings: settings,
              pageWidth: pageWidth,
              pageHeight: pageHeight,
              pageIndex: index,
              textScale: textScale,
            );
            if (slice == null) {
              final totalContentPages =
                  navigator?.confirmedTotalPages ??
                  navigator?.readablePageCount ??
                  contentPages;
              return isReaderChapterEndPage(
                    pageIndex: index,
                    contentPages: totalContentPages,
                    fullyPaginated: navigator?.isFullyPaginated ?? !hasMore,
                  )
                  ? _buildChapterEndPage(detail, pageLayout, chromeLayout)
                  : null;
            }
            final pageData = contentLoader?.get(currentChapterId, settings);
            if (pageData == null) return null;
            // 封面章首页：整页封面渲染（严格结构判定，非图块即否决）。
            if (index == 0 && isDedicatedCoverPage(blocks: pageData.blocks)) {
              return ReaderCoverPage(
                title:
                    pageData.content.title.isNotEmpty
                        ? pageData.content.title
                        : chapterTitle,
                settings: settings,
                visibleBlocks: _sliceVisibleBlocks(pageData, slice),
                itemId: itemId,
              );
            }
            return _PageWithFolio(
              number: index + 1,
              folioBottom: folioBottom,
              folioColor: settings.onSurfaceColor.withValues(alpha: 0.56),
              // 样例缎带只挂在「当前这一页」；相邻预构建页不能一起挂。
              bookmarked: !spread && isBookmarked && index == alignedPageIndex,
              ribbonRight: (spread ? halfWidth : frame.width) * 0.08,
              child: buildPageContent(
                pageData,
                slice,
                scrollPhysics: const NeverScrollableScrollPhysics(),
                // 原型 PageFace 只在章节第一页显示章头；把章节标题传给每个
                // 切片会让 Swipe/Book 每翻一页重复一遍章头，并额外吃掉页高。
                chapterTitle: index == 0 ? chapterTitle : null,
                pageInsets: pageInsets,
                pageContentWidth: pageWidth,
              ),
            );
          },
          callbacks: PageTurnCallbacksImpl(
            onPageChangedFn: (index) {
              dismissReturnSnackBar();
              // 物理页回调先过闸门再回写：恢复/模式切换动画的中间页
              // 一旦写入 pageModePage 并触发重建，_syncPageView 会把
              // PageView 拉回中间页，恢复目标永远无法到达。
              if (modeSwitchInProgress) {
                modeSwitchInProgress = false;
                return;
              }
              if (isRestoringProgress || isSwitchingChapter) return;
              if (DateTime.now().isBefore(restoreSilenceUntil)) return;
              final landingEcho = isModeSwitchLandingEcho(
                anchorActive: modeSwitchAnchor != null,
                changedPageIndex: index,
                landedPageIndex: pageModePage,
              );
              final normalizedIndex = metrics.alignPageIndex(index);
              if (pageModePage != normalizedIndex) {
                pageModePage = normalizedIndex;
                _requestReaderRebuild();
              }
              if (landingEcho) {
                // 切换落地的那一页：位置以精确锚点显示，不写 tracker 与
                // SQLite，否则刚切完模式就把位置退回页首。
                final data = contentLoader?.get(currentChapterId, settings);
                final anchor = modeSwitchAnchor;
                if (data != null && anchor != null && data.totalChars > 0) {
                  scrollProgress = (anchor / data.totalChars).clamp(0.0, 1.0);
                }
                return;
              }
              if (modeSwitchAnchor != null) {
                // 真实翻页：锚点使命结束，之后按页首记账。
                modeSwitchAnchor = null;
              }
              updateProgressFromPage();
              final charOffset = computePageCharOffset(index);
              scheduleLocalProgressSave(
                chapterProgress: scrollProgress,
                mode: 'page',
                charOffset: charOffset,
              );
              prefetchNextChapterAtBoundary(index);
            },
            onPreviousChapterFn: () => tryNavigateChapter(-1),
            onNextChapterFn: () => tryNavigateChapter(1),
            onToggleControlsFn: toggleControls,
          ),
          surfaceColor: settings.surfaceColor,
          // 以短边识别手机，横屏手机也保持 Swipe 翻页。
          turnMode:
              viewportSize.shortestSide < 600 &&
                      parsePageTurnMode(settings.pageTurnMode) ==
                          PageTurnMode.cover
                  ? PageTurnMode.slide
                  : parsePageTurnMode(settings.pageTurnMode),
        );
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => lastPointerDownTime = DateTime.now(),
          onPointerSignal: _handlePageModeDeskPointerSignal,
          child:
              spread
                  ? Center(child: _SpreadFrame(size: frame, child: pageView))
                  : pageView,
        );
      },
    );
  }

  // ── 单页内容 ──

  /// 按切片取可见块：规则收在 `BlockClipper.clipBlocksByPageRange`，
  /// 渲染侧与语料 walker 共用同一条，不再各写一份零宽块的归属判断。
  List<ContentBlock> _sliceVisibleBlocks(ChapterData data, PageSlice slice) =>
      BlockClipper.clipBlocksByPageRange(data.blocks, slice);

  Widget buildPageContent(
    ChapterData data,
    PageSlice slice, {
    ScrollPhysics? scrollPhysics,
    String? chapterTitle,
    EdgeInsets? pageInsets,
    double? pageContentWidth,
    bool selectionDisabled = false,
  }) {
    final blocks = _sliceVisibleBlocks(data, slice);

    bool isFirstBlockContinuation = false;
    if (blocks.isNotEmpty && slice.startCharOffset > 0) {
      var blockStart = 0;
      for (final block in data.blocks) {
        final blockEnd = blockStart + BlockClipper.blockCharCount(block);
        if (blockEnd > slice.startCharOffset) {
          if (blockStart < slice.startCharOffset &&
              (block is ParagraphBlock || block is BlockquoteBlock)) {
            isFirstBlockContinuation = true;
          }
          break;
        }
        blockStart = blockEnd;
      }
    }

    final content = ReaderViewContent(
      htmlContent: data.content.content,
      stylesheetCss: data.content.stylesheetCss,
      settings: settings,
      itemId: itemId,
      chapterId: data.chapterId,
      annotations: annotationHandler?.chapterAnnotations ?? [],
      searchQuery: activeSearchQuery,
      visibleBlocks: blocks,
      rawBlocks: data.blocks,
      scrollPhysics: scrollPhysics,
      isFirstBlockContinuation: isFirstBlockContinuation,
      pageInsets: pageInsets,
      pageContentWidth: pageContentWidth,
      selectionDisabled: selectionDisabled,
      onHighlight: (text, start, end) {
        if (!mounted) return;
        annotationHandler?.highlight(text, start, end, context);
      },
      onHighlightColor: (text, start, end, color) {
        if (!mounted) return;
        annotationHandler?.highlight(text, start, end, context, color: color);
      },
      onUpdateAnnotationColor: (annotation, color) {
        if (!mounted) return;
        annotationHandler?.updateColor(annotation, color, context);
      },
      onAnnotate: (text, start, end) {
        if (!mounted) return;
        annotationHandler?.annotate(text, start, end, context);
      },
      onAnnotateInline: (text, start, end, note) {
        if (!mounted) return;
        annotationHandler?.annotateInline(
          selectedText: text,
          startOffset: start,
          endOffset: end,
          note: note,
          context: context,
        );
      },
      onRemoveHighlight: (a) {
        if (!mounted) return;
        annotationHandler?.delete(a, context);
      },
      onRemoveAnnotation: (a) {
        if (!mounted) return;
        annotationHandler?.delete(a, context);
      },
      onLinkTap: handleReaderLinkTap,
      onSelectionActive: onReaderSelectionActive,
      onRegisterSelectionKeyActions: registerReaderSelectionKeyActions,
      // 翻页模式的点击热区由 ReaderPageView 顶层交互层统一分发，
      // 内容层再响应会与顶层各触发一次 toggleControls，两次取反导致
      // 点击中间无法弹出控制栏。
      onTap: null,
    );

    // 章首标题统一由正文首块 HeadingBlock 参与分页测高与绘制，不再在正文外层
    // 追加独立 Column 章头，彻底消除第 0 页底部 54px 裁字。
    return content;
  }

  Widget buildChapterHeader(String chapterTitle) {
    // 尺寸与颜色取自稿子 `.chapter-kicker`，且不再跟着屏宽浮动：微型标签的层级
    // 靠字重与字距维持，放大只会把它推成正文一档。
    return Text(
      chapterTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: settings.chapterKickerStyle(),
    );
  }

  // ── 滚动模式 ──

  /// 稿子的章末两块：发丝线行写真实的章节位次与全书进度（原型那行
  /// "还剩约 7 分钟"是假数据），末章只留分隔行，不摆点了没反应的卡。
  Widget _buildChapterEndCard(
    ReaderItemDetail detail, {
    bool withNextChapter = true,
  }) {
    final l10n = AppLocalizations.of(context);
    final chapters = _chapterList(detail);
    final index = chapters.indexWhere(
      (chapter) => chapter.id == currentChapterId,
    );
    // 仿真 Book 只保留发丝线行：章末页摆一张"下一章"卡会露出交互控件，
    // 破坏整本书连续纸面的仿真感（卡片的跳转能力在书末翻页手势里已有）。
    final next = withNextChapter ? _nextChapterOf(detail) : null;
    final percent = ((lastKnownBookProgress ?? 0) * 100).round();
    return ReaderChapterEndCard(
      settings: settings,
      chapterLabel:
          index >= 0
              ? l10n.readerBookChapterPosition(
                index + 1,
                chapters.length,
                percent,
              )
              : '',
      nextChapterTitle: next?.title,
      onNextChapter: next == null ? null : () => tryNavigateChapter(1),
    );
  }

  /// 章末收页：整页只有稿子那两块，贴在页底。
  ///
  /// 收页不进正文块列表，因此不参与字符域：它没有自己的字符区间，位置记账归到本章
  /// 末尾（见 `computePageCharOffset`），进度与恢复都不会把读者退回章首。
  Widget _buildChapterEndPage(
    ReaderItemDetail detail,
    ReaderControlLayout pageLayout,
    ReaderChromeLayout chromeLayout,
  ) {
    return Container(
      color: settings.surfaceColor,
      width: double.infinity,
      // 左右与正文列同一份内缩，否则卡片与上一句的首字对不齐。
      padding: chromeLayout.contentPadding.copyWith(
        left: pageLayout.horizontalPadding,
        right: pageLayout.horizontalPadding,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _buildChapterEndCard(
            detail,
            withNextChapter: readerChapterEndShowsNextChapter(
              settings.pageTurnMode,
            ),
          ),
        ],
      ),
    );
  }

  ReaderChapter? _nextChapterOf(ReaderItemDetail detail) {
    final chapters = _chapterList(detail);
    final index = chapters.indexWhere(
      (chapter) => chapter.id == currentChapterId,
    );
    if (index < 0 || index + 1 >= chapters.length) {
      return null;
    }
    return chapters[index + 1];
  }

  List<ReaderChapter> _chapterList(ReaderItemDetail detail) {
    final loaded = contentLoader?.allChapters;
    if (loaded != null && loaded.isNotEmpty) {
      return loaded;
    }
    return detail.chapters;
  }

  Widget buildScrollModeContent(
    ReaderChapterContent content,
    ReaderItemDetail detail,
  ) {
    _schedulePendingScrollRestore();

    final chapterData = contentLoader?.get(currentChapterId, settings);
    // 滚动模式没有视口变化的触发点，这里顺带核对高度表是否仍属于当前排版；
    // 方法内部只在过期时安排一次帧末重算，尺寸未变时直接返回。
    ensureScrollMetricsFresh();
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        lastPointerDownTime = DateTime.now();
        // 滚动模式的锚点兜底是像素实时读数，释放后仍然准确，触摸即可消耗；
        // 翻页模式不能照搬，见上方 LandingEcho 分支。
        if (modeSwitchAnchor != null) modeSwitchAnchor = null;
      },
      onPointerMove: (event) {
        // 按住拖动阅读时持续刷新进度窗口起点；buttons==0 的悬停移动
        // 不刷新，保留"非指针驱动滚动不写进度"的守卫语义
        if (event.buttons != 0) {
          lastPointerDownTime = DateTime.now();
        }
      },
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          lastPointerDownTime = DateTime.now();
        }
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          // 章首向上越界 = 用户在本章顶部继续上滚，回退到上一章末尾。
          if (notification is OverscrollNotification &&
              notification.overscroll < 0 &&
              notification.depth == 0) {
            // layout/overscroll 回调中禁止同步切章，延迟到帧末。
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              handleBackwardChapterOverscroll();
            });
          }
          return false;
        },
        child: ReaderViewContent(
          htmlContent: content.content,
          stylesheetCss: content.stylesheetCss,
          settings: settings,
          itemId: itemId,
          chapterId: currentChapterId,
          annotations: annotationHandler?.chapterAnnotations ?? [],
          searchQuery: activeSearchQuery,
          rawBlocks: chapterData?.blocks,
          blockExtents: chapterData?.blockExtents,
          scrollController: scrollController,
          scrollColumnMaxWidth: resolveViewportMetrics().scrollColumnMaxWidth,
          scrollHorizontalPadding:
              resolveViewportMetrics().scrollHorizontalPadding,
          onBackwardChapterRequest: handleBackwardChapterOverscroll,
          footer: _buildChapterEndCard(detail),
          // 章末两块的高度随文字缩放同步放大：卡内文本吃缩放，高度不跟就会在紧约束下
          // 溢出。取卡片实际所在内容层的缩放（已剔除应用字体档位），页面环境值在档位
          // 低于标准时比渲染矮整整一行。
          footerExtent: ReaderChapterEndCard.heightFor(
            hasNextChapter: _nextChapterOf(detail) != null,
            scaler: FontScaleScope.systemScalerOf(context),
          ),
          onHighlight: (text, start, end) {
            if (!mounted) return;
            annotationHandler?.highlight(text, start, end, context);
          },
          onHighlightColor: (text, start, end, color) {
            if (!mounted) return;
            annotationHandler?.highlight(
              text,
              start,
              end,
              context,
              color: color,
            );
          },
          onUpdateAnnotationColor: (annotation, color) {
            if (!mounted) return;
            annotationHandler?.updateColor(annotation, color, context);
          },
          onAnnotate: (text, start, end) {
            if (!mounted) return;
            annotationHandler?.annotate(text, start, end, context);
          },
          onAnnotateInline: (text, start, end, note) {
            if (!mounted) return;
            annotationHandler?.annotateInline(
              selectedText: text,
              startOffset: start,
              endOffset: end,
              note: note,
              context: context,
            );
          },
          onRemoveHighlight: (a) {
            if (!mounted) return;
            annotationHandler?.delete(a, context);
          },
          onRemoveAnnotation: (a) {
            if (!mounted) return;
            annotationHandler?.delete(a, context);
          },
          onLinkTap: handleReaderLinkTap,
          onSelectionActive: onReaderSelectionActive,
          onRegisterSelectionKeyActions: registerReaderSelectionKeyActions,
          onTap: toggleControls,
        ),
      ),
    );
  }
}

/// 跨页外框：`more.css:98` 的 `.spread { transform: none !important }` 覆盖
/// 掉 `desktop.css:429` 的 rotateX(6deg)，终值没有 3D 倾斜与 hover 抬平。
/// 保留 6px 圆角，换成 more.css 给出的双层投影。
/// 跨页外框：不裁切外挂纸叠，阴影与圆角统一由 ReaderPageSpread 承担。
class _SpreadFrame extends StatelessWidget {
  const _SpreadFrame({required this.size, required this.child});

  final Size size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: size.width, height: size.height, child: child);
  }
}

/// 书签缎带（样例 `.ribbon`；extra.css 覆盖成 16×40、right 8%、燕尾）。
class _BookmarkRibbon extends StatelessWidget {
  const _BookmarkRibbon();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: -40, end: 0),
      duration: MotionToken.resolve(context, MotionToken.normal),
      curve: Curves.easeOutCubic,
      builder:
          (context, dy, child) =>
              Transform.translate(offset: Offset(0, dy), child: child),
      child: ClipPath(
        clipper: const _RibbonClipper(),
        child: Container(
          width: 16,
          height: 40,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _RibbonClipper extends CustomClipper<Path> {
  const _RibbonClipper();

  @override
  Path getClip(Size size) =>
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width / 2, size.height * 0.8)
        ..lineTo(0, size.height)
        ..close();

  @override
  bool shouldReclip(_RibbonClipper oldClipper) => false;
}

/// 页脚页码（样例 `.folio`：11px、距底 4.5%、按纸面墨色保证明暗对比）。
class _PageWithFolio extends StatelessWidget {
  const _PageWithFolio({
    required this.number,
    required this.child,
    required this.folioBottom,
    required this.folioColor,
    required this.bookmarked,
    required this.ribbonRight,
  });

  final int number;
  final Widget child;

  /// 样例 `.folio { bottom: 4.5% }`（跨页）；单页被 reader.css 覆盖为 22px。
  final double folioBottom;
  final Color folioColor;
  final bool bookmarked;
  final double ribbonRight;

  @override
  Widget build(BuildContext context) {
    // 直接使用阅读器纸面墨色，避免系统暗色主题下浅色/暖黄纸张上页码继承白色而发白看不清。
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: folioColor,
      letterSpacing: 0.06,
      fontWeight: FontWeight.w500,
    );
    return Stack(
      children: [
        Positioned.fill(child: child),
        if (bookmarked)
          Positioned(
            right: ribbonRight,
            top: 0,
            child: IgnorePointer(child: _BookmarkRibbon()),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: folioBottom,
          child: IgnorePointer(
            child: Center(child: Text('$number', style: style)),
          ),
        ),
      ],
    );
  }
}

/// 正文内链接点击与锚点定位。
extension ReaderViewPageBuildersLinks on ReaderViewPageBuilders {
  void handleReaderLinkTap(String href) {
    final link = href.trim();
    if (link.isEmpty) {
      return;
    }
    if (_isExternalReaderHref(link)) {
      _showUnsupportedLinkSnackBar();
      return;
    }
    final target = _findLinkedTarget(link);
    if (target != null) {
      if (target.chapterId == currentChapterId) {
        _restoreAnchorInCurrentChapter(target.anchor);
      } else {
        unawaited(
          switchToChapter(
            target.chapterId,
            intent: ReaderChapterNavigationIntent.anchor(
              target.anchor,
              offerReturn: true,
            ),
          ),
        );
      }
      return;
    }
    _showUnsupportedLinkSnackBar();
  }

  void _showUnsupportedLinkSnackBar() {
    final message = AppLocalizations.of(context).readerUnsupportedLink;
    showReaderSnackBar(context, message);
  }

  _ReaderLinkTarget? _findLinkedTarget(String href) {
    final chapters = contentLoader?.allChapters ?? [];
    if (chapters.isEmpty) {
      return null;
    }
    final anchor = _extractReaderAnchor(href);
    final normalizedHref = _resolveReaderHref(href);
    if (normalizedHref.isEmpty) {
      return _ReaderLinkTarget(currentChapterId, anchor);
    }
    for (final chapter in chapters) {
      final contentPath = chapter.contentPath;
      if (contentPath == null || contentPath.isEmpty) {
        continue;
      }
      final normalizedPath = _normalizeReaderHref(contentPath);
      if (normalizedPath == normalizedHref ||
          normalizedPath.endsWith('/$normalizedHref') ||
          normalizedHref.endsWith('/$normalizedPath')) {
        return _ReaderLinkTarget(chapter.id, anchor);
      }
    }
    return null;
  }

  /// 解析正文链接：相对路径以当前章节目录为基准消解 `.` 与 `..`。
  ///
  /// EPUB 正文常用 `../Text/chapter02.xhtml#fn1` 这类跨目录写法，只剥前导
  /// `./` 会让它永远匹配不到章节 contentPath，被误判为不支持的链接。
  String _resolveReaderHref(String href) {
    final normalized = _normalizeReaderHref(href);
    if (normalized.isEmpty || normalized.startsWith('/')) {
      return _removeDotSegments(normalized);
    }
    final currentPath = _currentChapterContentPath();
    if (currentPath == null || currentPath.isEmpty) {
      return _removeDotSegments(normalized);
    }
    final normalizedCurrent = _normalizeReaderHref(currentPath);
    final slashIndex = normalizedCurrent.lastIndexOf('/');
    final baseDir =
        slashIndex >= 0 ? normalizedCurrent.substring(0, slashIndex + 1) : '';
    return _removeDotSegments('$baseDir$normalized');
  }

  String? _currentChapterContentPath() {
    for (final chapter in contentLoader?.allChapters ?? const []) {
      if (chapter.id == currentChapterId) {
        return chapter.contentPath;
      }
    }
    return null;
  }

  String _removeDotSegments(String path) {
    final segments = <String>[];
    final parts = path.split('/');
    for (var index = 0; index < parts.length; index++) {
      final part = parts[index];
      if (part.isEmpty || part == '.') {
        if (index == 0 && part.isEmpty) {
          segments.add('');
        }
        continue;
      }
      if (part == '..') {
        if (segments.isNotEmpty &&
            segments.last != '' &&
            segments.last != '..') {
          segments.removeLast();
        }
        continue;
      }
      segments.add(part);
    }
    return segments.join('/');
  }

  String _normalizeReaderHref(String href) {
    var value = lenientDecodeComponent(href.trim());
    final hashIndex = value.indexOf('#');
    if (hashIndex >= 0) {
      value = value.substring(0, hashIndex);
    }
    final queryIndex = value.indexOf('?');
    if (queryIndex >= 0) {
      value = value.substring(0, queryIndex);
    }
    value = value.replaceAll('\\', '/');
    while (value.startsWith('./')) {
      value = value.substring(2);
    }
    return value;
  }

  bool _isExternalReaderHref(String href) {
    final uri = Uri.tryParse(href);
    if (uri == null) {
      return false;
    }
    // 所有带 scheme 的地址（含 file:）都不是章节内相对路径，不能进入匹配循环。
    return uri.hasScheme;
  }

  String? _extractReaderAnchor(String href) {
    final hashIndex = href.indexOf('#');
    if (hashIndex < 0 || hashIndex == href.length - 1) {
      return null;
    }
    return lenientDecodeComponent(href.substring(hashIndex + 1));
  }

  void _restoreAnchorInCurrentChapter(String? anchor) {
    final charOffset = resolveAnchorCharOffset(currentChapterId, anchor);
    if (charOffset == null) {
      return;
    }
    isRestoringProgress = true;
    pendingRestoreCharOffset = charOffset;
    if (mounted) {
      _updateState(() {});
    }
  }
}

/// 字符偏移/滚动/页码进度恢复流程。
extension ReaderViewPageBuildersRestore on ReaderViewPageBuilders {
  void _handlePendingCharOffsetRestore() {
    final restoreCharOffset = pendingRestoreCharOffset;
    pendingRestoreCharOffset = null;
    if (restoreCharOffset == null) {
      isRestoringProgress = false;
      modeSwitchInProgress = false;
      return;
    }
    final chapterData = contentLoader?.get(currentChapterId, settings);
    if (chapterData == null || chapterData.totalChars <= 0) {
      // 数据未就绪，重新排队等待下次 build 重试
      pendingRestoreCharOffset = restoreCharOffset;
      return;
    }

    if (restoreCharOffset <= 0) {
      scrollProgress = 0;
      positionTracker.setCharOffset(0, currentChapterId);
      isRestoringProgress = false;
      modeSwitchInProgress = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (scrollController.hasClients) {
          scrollController.jumpTo(0);
        }
      });
      return;
    }

    final progress = (restoreCharOffset / chapterData.totalChars).clamp(
      0.0,
      1.0,
    );
    scrollProgress = progress;
    final capturedCharOffset = restoreCharOffset;
    final capturedPageWidth = computePageWidth();
    final capturedSettings = settings;
    final capturedTextScale = MediaQuery.textScalerOf(context).scale(1.0);
    final capturedAnchorY = viewportAnchorY;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final restoreScheduledAt = DateTime.now();
      // 目标内容坐标只依赖冻结输入：恢复 tick 逐帧调用本构造器，
      // 缓存避免每帧全章线性扫描 + TextPainter 测量。精测收敛
      // （hasPreciseHeights 翻转）时重算一次，估算落点随精测自愈。
      double? cachedRestoreContentY;
      bool cachedRestorePrecise = false;
      restore.start(
        scrollController: scrollController,
        targetOffsetBuilder: () {
          if (!scrollController.hasClients) return 0;
          final max = scrollController.position.maxScrollExtent;
          if (max <= 0) return 0;
          final precise =
              contentLoader
                  ?.get(currentChapterId, settings)
                  ?.hasPreciseHeights ??
              false;
          if (!precise) {
            // 高度未精测：估算图对章尾低估可达数十个百分点，此时落位
            // 会停在半途。触发精测并原地保持（返回 null 不 settle），
            // 待收敛后由本 builder 给出真实目标。
            // 逐帧调用共享同一个在途任务并从上次中断处续测，
            // 不再各起一轮互相杀死（loader 侧单飞保证）。
            unawaited(
              contentLoader?.ensurePreciseHeights(
                    chapterId: currentChapterId,
                    pageWidth: capturedPageWidth,
                    settings: capturedSettings,
                    textScale: capturedTextScale,
                  ) ??
                  Future<void>.value(),
            );
            return null;
          }
          if (cachedRestoreContentY == null ||
              cachedRestorePrecise != precise) {
            cachedRestoreContentY = contentLoader?.charOffsetToPixelOffset(
              currentChapterId,
              capturedCharOffset,
              pageWidth: capturedPageWidth,
              settings: capturedSettings,
              textScale: capturedTextScale,
            );
            cachedRestorePrecise = precise;
          }
          final contentY = cachedRestoreContentY;
          if (contentY == null || contentY <= 0) return 0;
          return (contentY - capturedAnchorY).clamp(0.0, max);
        },
        isUserScrolling: () => lastPointerDownTime.isAfter(restoreScheduledAt),
        onSettled: (completed) {
          if (completed) {
            positionTracker.setCharOffset(capturedCharOffset, currentChapterId);
          } else {
            // 被用户滚动中断或超时：当前真实位置即事实，恢复静默窗口
            // 让进度写入立即恢复，追踪由下一次滚动回调修正
            restoreSilenceUntil = DateTime.fromMillisecondsSinceEpoch(0);
          }
          // 恢复目标只在恢复流程期间起作用；settle 后仍挂着会让本章节
          // 此后所有深度回读被当成偏离丢弃。
          restoreTargetCharOffset = 0;
          isRestoringProgress = false;
          if (mounted) _updateState(() {});
        },
      );
    });
  }

  void _schedulePendingScrollRestore() {
    if (pendingRestoreCharOffset == null && pendingChapterProgress == null) {
      return;
    }
    if (_scrollRestoreScheduled) {
      return;
    }
    _scrollRestoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollRestoreScheduled = false;
      if (!mounted) {
        return;
      }
      if (pendingRestoreCharOffset != null) {
        _handlePendingCharOffsetRestore();
      } else if (pendingChapterProgress != null) {
        _handlePendingProgressRestore();
      }
    });
  }

  void _schedulePendingPageCharOffsetRestore(ChapterData chapterData) {
    if (_pageRestoreScheduled) {
      return;
    }
    _pageRestoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pageRestoreScheduled = false;
      if (!mounted) {
        return;
      }
      final restoreCharOffset = pendingRestoreCharOffset;
      pendingRestoreCharOffset = null;
      if (restoreCharOffset == null) {
        isRestoringProgress = false;
        modeSwitchInProgress = false;
        return;
      }
      unawaited(_restorePageCharOffset(chapterData, restoreCharOffset));
    });
  }

  Future<void> _restorePageCharOffset(
    ChapterData chapterData,
    int restoreCharOffset,
  ) async {
    final requestedChapterId = currentChapterId;
    try {
      final targetPage = await findPageByCharOffset(
        chapterData,
        restoreCharOffset,
      );
      if (!mounted) {
        return;
      }
      if (kDebugMode) {
        readerDebugLog(
          'PageRestore: charOffset=$restoreCharOffset → '
          'targetPage=$targetPage (chapter=$requestedChapterId)',
        );
      }
      if (targetPage == null || requestedChapterId != currentChapterId) {
        // 定位被取消或章节已切换：当前章节请求结束时必须退出恢复态，避免遮罩滞留
        if (requestedChapterId == currentChapterId) {
          _updateState(() {
            isRestoringProgress = false;
            modeSwitchInProgress = false;
          });
        }
        return;
      }
      final totalChars = chapterData.totalChars;
      final capturedProgress =
          totalChars <= 0
              ? 0.0
              : (restoreCharOffset / totalChars).clamp(0.0, 1.0).toDouble();
      scrollProgress = capturedProgress;
      positionTracker.setCharOffset(restoreCharOffset, currentChapterId);
      // locate 按需算出目标页后，页数通知器可能仍停留在预热进度；先同步到
      // 导航器实际页数，避免恢复跳转因 PageView item 数不足被钳制到半途页。
      final metrics = resolveViewportMetrics();
      final alignedTargetPage = metrics.alignPageIndex(targetPage);
      final navigator = chapterData.getOrCreatePageNavigator(
        metrics.pageWidth,
        metrics.pageHeight,
        settings,
        textScale: metrics.textScale,
      );
      if (pageCountNotifier.value < alignedTargetPage + 1) {
        pageCountNotifier.value = readerDisplayPageCount(
          contentPages: navigator.readablePageCount,
          fullyPaginated: navigator.isFullyPaginated,
        );
      }
      // 落位对齐（_syncPageView jumpToPage）会派发一次 onPageChanged 回声，
      // 静默窗内的提交按闸门丢弃；窗长与其余恢复入口共用同一常量。
      restoreSilenceUntil = DateTime.now().add(
        const Duration(milliseconds: ReaderViewPageMixin.restoreSilenceMs),
      );
      _updateState(() {
        pageModePage = alignedTargetPage;
        modeSwitchInProgress = false;
        isRestoringProgress = false;
      });
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog(
          'PageRestore: locate failed charOffset=$restoreCharOffset '
          '(chapter=$requestedChapterId): $e',
        );
      }
      if (mounted && requestedChapterId == currentChapterId) {
        _updateState(() {
          isRestoringProgress = false;
          modeSwitchInProgress = false;
        });
      }
    }
  }

  void _handlePendingProgressRestore() {
    final progressRatio = pendingChapterProgress!.clamp(0.0, 1.0);
    pendingChapterProgress = null;
    scrollProgress = progressRatio;
    final capturedRatio = progressRatio;
    final capturedPageWidth = computePageWidth();
    final capturedTextScale = MediaQuery.textScalerOf(context).scale(1.0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final restoreScheduledAt = DateTime.now();
      restore.start(
        scrollController: scrollController,
        targetOffsetBuilder: () {
          if (!scrollController.hasClients) return 0;
          final max = scrollController.position.maxScrollExtent;
          return capturedRatio * max;
        },
        isUserScrolling: () => lastPointerDownTime.isAfter(restoreScheduledAt),
        onSettled: (completed) {
          if (completed && scrollController.hasClients) {
            final max = scrollController.position.maxScrollExtent;
            final data = contentLoader?.get(currentChapterId, settings);
            if (data != null && max > 0) {
              final settledContentY = scrollController.offset + viewportAnchorY;
              final settledCharOffset =
                  contentLoader?.contentYToCharOffset(
                    currentChapterId,
                    settledContentY,
                    pageWidth: capturedPageWidth,
                    settings: settings,
                    textScale: capturedTextScale,
                  ) ??
                  0;
              positionTracker.updateFromScroll(
                offset: scrollController.offset,
                maxExtent: max,
                totalChars: data.totalChars,
                chapterId: currentChapterId,
                charOffset: settledCharOffset,
              );
            }
          } else if (!completed) {
            restoreSilenceUntil = DateTime.fromMillisecondsSinceEpoch(0);
          }
          restoreTargetCharOffset = 0;
          isRestoringProgress = false;
          if (mounted) _updateState(() {});
        },
      );
    });
  }
}

class _ReaderLinkTarget {
  const _ReaderLinkTarget(this.chapterId, this.anchor);

  final String chapterId;
  final String? anchor;
}

/// 页面切换回调实现。
class PageTurnCallbacksImpl implements PageTurnCallbacks {
  PageTurnCallbacksImpl({
    required void Function(int) onPageChangedFn,
    required VoidCallback onPreviousChapterFn,
    required VoidCallback onNextChapterFn,
    required VoidCallback onToggleControlsFn,
  }) : _onPageChangedFn = onPageChangedFn,
       _onPreviousChapterFn = onPreviousChapterFn,
       _onNextChapterFn = onNextChapterFn,
       _onToggleControlsFn = onToggleControlsFn;

  final void Function(int) _onPageChangedFn;
  final VoidCallback _onPreviousChapterFn;
  final VoidCallback _onNextChapterFn;
  final VoidCallback _onToggleControlsFn;

  @override
  void onPageChanged(int pageIndex) => _onPageChangedFn(pageIndex);

  @override
  void onPreviousChapter() => _onPreviousChapterFn();

  @override
  void onNextChapter() => _onNextChapterFn();

  @override
  void onToggleControls() => _onToggleControlsFn();
}
