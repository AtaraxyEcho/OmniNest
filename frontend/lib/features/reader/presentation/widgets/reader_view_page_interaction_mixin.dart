import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/font_scale_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_view_page.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_loader.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_page_mixin.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 阅读页面的滚动交互、设置应用与重新分页逻辑。
mixin ReaderViewPageInteractionMixin
    on ConsumerState<ReaderViewPage>, ReaderViewPageMixin {
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // 滚动模式交互
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// 滚动事件处理。
  void onScroll() {
    if (!scrollController.hasClients) return;
    if (isLoadingChapter) return;
    dismissReturnSnackBar();
    final max = scrollController.position.maxScrollExtent;
    if (max <= 0) return;

    // 主动恢复期（落点还在被 jumpTo 搬动）读数整体不可信；监控期与静默窗只是
    // "此刻的写入不可靠"，位置追踪、邻章预取与章末续读必须照常——否则用户在这
    // 5 秒里的回读既不进 tracker 也不推进度，退出时只能落在更早的读数上。
    if (restore.isActive || isRestoringProgress || isSwitchingChapter) {
      return;
    }
    final persistAllowed =
        !restore.shouldSuppressWrites &&
        !DateTime.now().isBefore(restoreSilenceUntil);

    // 指针驱动的滚动才写进度：长按住滚动、惯性滚动与程序滚动不代表用户
    // 停留在该位置。此判据只限制持久化，不得跳过位置追踪、邻章预取与
    // 章末自动续读——超过 2 秒的纯惯性滚动曾因此整体失联。
    final pointerDriven =
        DateTime.now().difference(lastPointerDownTime).inMilliseconds <= 2000;

    if (modeSwitchInProgress) {
      modeSwitchInProgress = false;
      modeSwitchAnchor = null;
      restoreTargetCharOffset = 0;
    }

    final chapterData = contentLoader?.get(currentChapterId, settings);

    final contentY = scrollController.offset + viewportAnchorY;
    final charOffset =
        contentLoader?.contentYToCharOffset(
          currentChapterId,
          contentY,
          pageWidth: computePageWidth(),
          settings: settings,
          textScale: FontScaleScope.systemScalerOf(context).scale(1.0),
        ) ??
        0;

    final totalChars = chapterData?.totalChars ?? 0;
    final newProgress =
        totalChars > 0 ? (charOffset / totalChars).clamp(0.0, 1.0) : 0.0;

    final savedCharOffset = positionTracker.charOffset;
    if (shouldDeferScrollProgress(
      charOffset: charOffset,
      savedCharOffset: savedCharOffset,
      restoreTargetCharOffset: restoreTargetCharOffset,
      pointerDriven: pointerDriven,
    )) {
      if (kDebugMode) {
        readerDebugLog(
          'onScroll SKIP: untrusted reading '
          '(saved=$savedCharOffset, restoreTarget=$restoreTargetCharOffset, '
          'reading=$charOffset)',
        );
      }
      return;
    }

    if (chapterData != null) {
      positionTracker.updateFromScroll(
        offset: scrollController.offset,
        maxExtent: max,
        totalChars: chapterData.totalChars,
        chapterId: currentChapterId,
        charOffset: charOffset,
      );
    }
    if ((newProgress - scrollProgress).abs() > 0.001) {
      // 热路径：只更新通知器（UI 消费者局部重建），不再 setState 整页。
      scrollProgress = newProgress;
      if (persistAllowed && pointerDriven) {
        if (kDebugMode) {
          readerDebugLog(
            'onScroll SAVE: $scrollProgress -> $newProgress, '
            'charOffset=$charOffset (totalChars=${chapterData?.totalChars ?? 0})',
          );
        }
        final saveAt = DateTime.now();
        if (saveAt.isAfter(_lastScrollSaveAt)) {
          _lastScrollSaveAt = saveAt.add(const Duration(milliseconds: 200));
          scheduleLocalProgressSave(
            chapterProgress: newProgress,
            mode: 'scroll',
            charOffset: charOffset,
          );
        }
      }
    }
    // 提前到过半即预取：邻章解析与测高需要数百毫秒，
    // 20% 余量在快速滚动下来不及就绪。
    if (max - scrollController.offset < max * 0.5) {
      preloadAdjacent();
    }

    // 边界自动续读：滚动到达章末时自动进入下一章，等效于无缝衔接。
    // 仅向前自动续读；向上回退保留点击热区操作（回弹/恢复事件会与
    // 章首判断互相触发，且回退已有"回到原进度"浮层兜底）。
    final maxStable = _lastObservedMax == max;
    _lastObservedMax = max;
    if (scrollController.offset >= max - 2 &&
        maxStable &&
        (_programmaticScrollSettleUntil == null ||
            DateTime.now().isAfter(_programmaticScrollSettleUntil!)) &&
        DateTime.now().isAfter(_lastAutoAdvanceAt) &&
        contentLoader != null &&
        contentLoader!.allChapters.indexWhere((c) => c.id == currentChapterId) +
                1 <
            contentLoader!.allChapters.length) {
      _lastAutoAdvanceAt = DateTime.now().add(const Duration(seconds: 1));
      tryNavigateChapter(1);
    }
  }

  /// 反向章界回退：用户在窗口顶部继续上滚且仍有上一章时，自动回退到
  /// 上一章末尾，与 onScroll 的正向章界自动续读对称。
  ///
  /// 由滚动内容的 ScrollOverscrollNotification（向上越界）驱动：普通
  /// 上滚在章内移动不会越界，只有抵达章首仍继续上滚才触发。切章与
  /// 恢复落位停在章首不产生越界通知；程序化滚动由 settle 守卫与冷却
  /// 窗区分，回退沿用 tryNavigateChapter(-1) 的"回到原进度"浮层兜底。
  void handleBackwardChapterOverscroll() {
    if (!mounted || contentLoader == null) return;
    if (isLoadingChapter || isSwitchingChapter || isRestoringProgress) return;
    // 只在落点仍在被搬动时让位；监控期用户的越界意图是真实操作，不该被吞掉。
    if (restore.isActive) return;
    if (DateTime.now().isBefore(restoreSilenceUntil)) return;
    if (_programmaticScrollSettleUntil != null &&
        DateTime.now().isBefore(_programmaticScrollSettleUntil!)) {
      return;
    }
    if (DateTime.now().isBefore(_lastAutoAdvanceAt)) return;
    if (!scrollController.hasClients || scrollController.offset > 2) return;
    final chapterIndex = contentLoader!.allChapters.indexWhere(
      (c) => c.id == currentChapterId,
    );
    if (chapterIndex <= 0) return;
    _lastAutoAdvanceAt = DateTime.now().add(const Duration(seconds: 1));
    tryNavigateChapter(-1);
  }

  /// 正向章界推进：用户在章底（含封面页等整章落于一屏内 `maxScrollExtent == 0`
  /// 的短章）继续下滚或向下越界拖动时，平滑推进到下一章。
  void handleForwardChapterOverscroll() {
    if (!mounted || contentLoader == null) return;
    if (isLoadingChapter || isSwitchingChapter || isRestoringProgress) return;
    if (restore.isActive) return;
    if (DateTime.now().isBefore(restoreSilenceUntil)) return;
    if (_programmaticScrollSettleUntil != null &&
        DateTime.now().isBefore(_programmaticScrollSettleUntil!)) {
      return;
    }
    if (DateTime.now().isBefore(_lastAutoAdvanceAt)) return;
    if (!scrollController.hasClients) return;
    final max = scrollController.position.maxScrollExtent;
    if (scrollController.offset < max - 2) return;
    final chapterIndex = contentLoader!.allChapters.indexWhere(
      (c) => c.id == currentChapterId,
    );
    if (chapterIndex < 0 ||
        chapterIndex + 1 >= contentLoader!.allChapters.length) {
      return;
    }
    _lastAutoAdvanceAt = DateTime.now().add(const Duration(seconds: 1));
    tryNavigateChapter(1);
  }

  /// 用户主动滚动前终止进行中的进度恢复。
  ///
  /// ScrollRestore 在恢复期与监控期都会 jumpTo 锚点，会与本次滚动对抗，
  /// 导致滚动位移归零被误判为章末并触发跳章；同时清掉恢复遮罩。
  void _cancelOngoingRestoreForUserScroll() {
    if (!restore.shouldSuppressWrites && !isRestoringProgress) {
      return;
    }
    restore.cancel();
    isRestoringProgress = false;
    pendingChapterProgress = null;
    pendingRestoreCharOffset = null;
    // cancel() 不触发 onSettled，而 onSettled 是另一处唯一清零点；残留目标会让
    // 之后的非指针读数被按"旧目标的一半"当成偏离丢弃。
    restoreTargetCharOffset = 0;
    if (mounted) {
      setState(() {});
    }
  }

  /// 连续拖动字号/行距/段距滑块期间锁定的初始字符锚点，避免连续调节导致阅读位置漂移。
  int? _sliderDragAnchorCharOffset;

  /// 上一次边界自动续读时间；加 1 秒冷却防止连续触发
  DateTime _lastAutoAdvanceAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 上一次滚动事件观察到的 maxScrollExtent，用于稳定门控
  double _lastObservedMax = -1;

  /// 滚动保存节流：进度快照构造含 O(章节) 全书进度计算，高频滚动下
  /// 与 0.001 阈值叠加会逐帧执行，限频 200ms；停止/退出由 scrollBy
  /// 尾部与 dispose 兜底保存。
  DateTime _lastScrollSaveAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 程序化滚动（侧边点按/键盘 scrollBy）的静默截止时间。
  ///
  /// 期间不触发章末自动续读：把视口带到章底属视口移动而非用户
  /// 拖动到章末，是否跨章由下一次点按（scrollBy 返回 false）显式
  /// 决定；时长覆盖动画 250ms 与落定事件。
  DateTime? _programmaticScrollSettleUntil;

  /// 侧边点击处理。
  Future<void> handleSideTap(
    ReaderItemDetail detail, {
    required bool forward,
  }) async {
    if (isSwitchingChapter || isLoadingChapter) return;
    _cancelOngoingRestoreForUserScroll();
    final didScroll = await scrollBy(
      (forward ? 1 : -1) * MediaQuery.sizeOf(context).height * 0.8,
    );
    if (!mounted) return;
    if (!didScroll) {
      tryNavigateChapter(forward ? 1 : -1);
    }
  }

  /// 滚动指定距离。返回 true 表示实际执行了滚动。
  Future<bool> scrollBy(double delta) async {
    if (!scrollController.hasClients) return false;
    final startedChapterId = currentChapterId;
    final currentOffset = scrollController.offset;
    final max = scrollController.position.maxScrollExtent;
    final target = (currentOffset + delta).clamp(0.0, max);
    if ((target - currentOffset).abs() < 1.0) return false;
    _programmaticScrollSettleUntil = DateTime.now().add(
      const Duration(milliseconds: 700),
    );
    await scrollController.animateTo(
      target,
      duration: MotionToken.reduced(context, const Duration(milliseconds: 250)),
      curve: Curves.easeOutCubic,
    );
    if (!mounted || !scrollController.hasClients) return true;
    // 动画期间可能已切章或开始恢复：旧章的像素偏移不能拿去解释新章内容，
    // 否则会用新章 ID 写入一个属于别处的进度值。
    if (currentChapterId != startedChapterId ||
        isSwitchingChapter ||
        isLoadingChapter ||
        restore.shouldSuppressWrites ||
        isRestoringProgress) {
      return true;
    }
    final latestMax = scrollController.position.maxScrollExtent;
    if (latestMax > 0) {
      final contentY = scrollController.offset + viewportAnchorY;
      final charOffset =
          contentLoader?.contentYToCharOffset(
            currentChapterId,
            contentY,
            pageWidth: computePageWidth(),
            settings: settings,
            textScale: FontScaleScope.systemScalerOf(context).scale(1.0),
          ) ??
          0;
      final totalChars =
          contentLoader?.getByChapterId(currentChapterId)?.totalChars ?? 0;
      final latestProgress =
          totalChars > 0
              ? (charOffset / totalChars).clamp(0.0, 1.0)
              : scrollProgress;
      if ((latestProgress - scrollProgress).abs() > 0.001) {
        setState(() => scrollProgress = latestProgress);
      }
    }
    unawaited(syncProgressAsync());
    return true;
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // 设置变更
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// 设置变更回调。
  void onSettingsChanged(ReaderViewSettings newSettings) {
    if (showControls) startHideTimer();
    applySettings(newSettings);
  }

  /// 应用阅读设置变更。
  void applySettings(ReaderViewSettings newSettings, {bool persist = true}) {
    if (!supportsPageMode && newSettings.readingMode != 'scroll') {
      newSettings = newSettings.copyWith(readingMode: 'scroll');
    }

    final currentMetrics = resolveViewportMetrics();
    final prevUsesInterlinear = currentMetrics.usesInterlinearAnnotations(
      settings,
    );
    final nextUsesInterlinear = currentMetrics.usesInterlinearAnnotations(
      newSettings,
    );
    final effectiveInterlinearChanged =
        prevUsesInterlinear != nextUsesInterlinear;
    final sliderTypographyOnly =
        (newSettings.fontSize != settings.fontSize ||
            newSettings.lineHeight != settings.lineHeight ||
            newSettings.paragraphSpacing != settings.paragraphSpacing) &&
        newSettings.fontFamily == settings.fontFamily &&
        newSettings.readingMode == settings.readingMode &&
        newSettings.pageTurnMode == settings.pageTurnMode &&
        newSettings.immersiveMode == settings.immersiveMode &&
        newSettings.justify == settings.justify &&
        newSettings.marginPreset == settings.marginPreset &&
        newSettings.columnMode == settings.columnMode &&
        newSettings.followBookTypesetting == settings.followBookTypesetting &&
        !effectiveInterlinearChanged;
    final interlinearModeOnly =
        effectiveInterlinearChanged &&
        newSettings.fontSize == settings.fontSize &&
        newSettings.lineHeight == settings.lineHeight &&
        newSettings.paragraphSpacing == settings.paragraphSpacing &&
        newSettings.fontFamily == settings.fontFamily &&
        newSettings.readingMode == settings.readingMode &&
        newSettings.pageTurnMode == settings.pageTurnMode &&
        newSettings.immersiveMode == settings.immersiveMode &&
        newSettings.justify == settings.justify &&
        newSettings.marginPreset == settings.marginPreset &&
        newSettings.columnMode == settings.columnMode &&
        newSettings.followBookTypesetting == settings.followBookTypesetting;
    final fontChanged =
        newSettings.fontSize != settings.fontSize ||
        newSettings.lineHeight != settings.lineHeight ||
        newSettings.paragraphSpacing != settings.paragraphSpacing ||
        newSettings.fontFamily != settings.fontFamily ||
        newSettings.justify != settings.justify ||
        newSettings.marginPreset != settings.marginPreset ||
        newSettings.columnMode != settings.columnMode ||
        newSettings.followBookTypesetting != settings.followBookTypesetting ||
        // 切入或切出实际段间夹批态会改变每页垂直高度，纳入排版重算以锁定当前阅读锚点并完整容纳夹批。
        effectiveInterlinearChanged;
    final modeChanged = newSettings.readingMode != settings.readingMode;
    final turnModeChanged = newSettings.pageTurnMode != settings.pageTurnMode;
    final immersiveChanged =
        newSettings.immersiveMode != settings.immersiveMode;
    final layoutChanged =
        fontChanged || modeChanged || turnModeChanged || immersiveChanged;
    final textScale = FontScaleScope.systemScalerOf(context).scale(1.0);

    // 冻结当前阅读锚点：优先从滚动位置计算（比 tracker 更精确），
    // 因为翻页模式的 onPageChanged 可能已将 tracker 更新为页首。
    int savedCharOffset = 0;
    if (layoutChanged) {
      if (sliderTypographyOnly && _sliderDragAnchorCharOffset != null) {
        savedCharOffset = _sliderDragAnchorCharOffset!;
      } else if (isRestoringProgress &&
          (pendingRestoreCharOffset != null || restoreTargetCharOffset > 0)) {
        // 冷启动恢复尚未落位时优先沿用目标锚点，防止未就绪的 offset=0 覆盖已保存位置。
        savedCharOffset = pendingRestoreCharOffset ?? restoreTargetCharOffset;
      } else if (!isPageMode &&
          scrollController.hasClients &&
          scrollController.position.maxScrollExtent > 0) {
        // 滚动模式：从实际滚动位置计算精确锚点
        final contentY = scrollController.offset + viewportAnchorY;
        savedCharOffset =
            contentLoader?.contentYToCharOffset(
              currentChapterId,
              contentY,
              pageWidth: computePageWidth(),
              settings: settings,
              textScale: textScale,
            ) ??
            positionTracker.charOffset;
      } else {
        // 记账章节身份与当前章不一致时偏移已失效，回退章首，
        // 防止旧章偏移被当作锚点恢复进新章。
        savedCharOffset =
            positionTracker.chapterId == currentChapterId
                ? positionTracker.charOffset
                : 0;
      }
      if (sliderTypographyOnly) {
        _sliderDragAnchorCharOffset ??= savedCharOffset;
      } else {
        _sliderDragAnchorCharOffset = null;
      }
    }

    if (immersiveChanged) {
      applyImmersiveMode(newSettings.immersiveMode);
      if (newSettings.immersiveMode) {
        hideTimer?.cancel();
        showControls = false;
      }
    }
    settings = newSettings;
    if (persist) {
      persistSettings(newSettings);
    }
    syncVolumeKeyPaging();

    if (layoutChanged) {
      clearReaderSelection();
      if (modeChanged || turnModeChanged) {
        modeSwitchInProgress = true;
        // 冻结锚点，防止 onPageChanged 用页首覆盖
        modeSwitchAnchor = savedCharOffset;
        // 滚动恢复的 tick 在控制器脱管后进入挂起等待，会以僵尸
        // onSettled 提前清掉翻页定位的恢复相位，必须显式取消。
        restore.cancel();
      }

      if (kDebugMode) {
        readerDebugLog(
          'ApplySettings: modeChanged=$modeChanged, '
          'turnModeChanged=$turnModeChanged, fontChanged=$fontChanged, '
          'immersiveChanged=$immersiveChanged, '
          'savedCharOffset=$savedCharOffset, isPageMode=$isPageMode',
        );
      }

      if (isPageMode) {
        if (sliderTypographyOnly) {
          // 同步迁移缓存键并清除旧分页器：首帧即渲染新字号/行距，彻底杜绝
          // 120ms 缓存未命中白屏与重复解析；45ms 合并静默定位且不闪压暗遮罩。
          contentLoader?.rekeyWithoutRemeasure(currentChapterId, settings);
          repaginateTimer?.cancel();
          final targetAnchor = savedCharOffset;
          repaginateTimer = Timer(const Duration(milliseconds: 45), () {
            _sliderDragAnchorCharOffset = null;
            if (!mounted || !isPageMode) return;
            repaginateCurrentChapter(
              restoreCharOffset: targetAnchor,
              showRestoreOverlay: false,
            );
          });
        } else if (interlinearModeOnly) {
          // 切换段间夹批走原位静默重排：不归零 pageModePage、不闪压暗遮罩，丝滑衔接抽屉滑移胶囊。
          repaginateTimer?.cancel();
          contentLoader?.rekeyWithoutRemeasure(currentChapterId, settings);
          repaginateCurrentChapter(
            restoreCharOffset: savedCharOffset,
            showRestoreOverlay: false,
          );
        } else {
          repaginateTimer?.cancel();
          contentLoader?.rekeyAndRecomputeHeights(
            currentChapterId,
            computePageWidth(),
            settings,
            textScale,
            prepareScrollLayout: false,
          );
          pageModePage = 0;
          repaginateCurrentChapter(restoreCharOffset: savedCharOffset);
        }
      } else if (sliderTypographyOnly) {
        // 滚动模式滑块拖动：立即可见地切换缓存键渲染新样式，90ms 后静默重算高度表与锚点。
        contentLoader?.rekeyWithoutRemeasure(
          currentChapterId,
          settings,
          invalidateNavigator: false,
        );
        repaginateTimer?.cancel();
        final targetAnchor = savedCharOffset;
        repaginateTimer = Timer(const Duration(milliseconds: 90), () {
          _sliderDragAnchorCharOffset = null;
          if (!mounted || isPageMode) return;
          contentLoader?.rekeyAndRecomputeHeights(
            currentChapterId,
            computePageWidth(),
            settings,
            FontScaleScope.systemScalerOf(context).scale(1.0),
          );
          restoreScrollPositionFromOffset(
            targetAnchor,
            showRestoreOverlay: false,
          );
          setState(() {});
        });
      } else {
        repaginateTimer?.cancel();
        contentLoader?.rekeyAndRecomputeHeights(
          currentChapterId,
          computePageWidth(),
          settings,
          textScale,
        );
        restoreScrollPositionFromOffset(savedCharOffset);
      }
    }

    setState(() {});
  }

  /// 重新分页当前章节。
  ///
  /// [showRestoreOverlay] 为 false 时静默重定位（字号/行距滑块实时调节专用），
  /// 不触发半透明恢复遮罩闪烁。
  void repaginateCurrentChapter({
    required int restoreCharOffset,
    bool showRestoreOverlay = true,
  }) {
    final chapterData = contentLoader?.get(currentChapterId, settings);
    if (chapterData == null) {
      // 数据缺席时不能只 return：调用方已经置好切换相位，页模式下没有别的入口
      // 会再安排一次落位，挂着不放的标志会持续吞掉后续回调。
      modeSwitchInProgress = false;
      modeSwitchAnchor = null;
      isRestoringProgress = false;
      pendingRestoreCharOffset = null;
      return;
    }

    if (isPageMode) {
      chapterData.invalidatePageNavigator();
      pageLocator.cancel();
      isRestoringProgress = showRestoreOverlay;
      pendingRestoreCharOffset = restoreCharOffset;
      setState(() {});
      return;
    }

    final textScale = FontScaleScope.systemScalerOf(context).scale(1.0);
    contentLoader?.rekeyAndRecomputeHeights(
      currentChapterId,
      computePageWidth(),
      settings,
      textScale,
    );
    restoreScrollPosition();
  }

  /// 恢复滚动位置（累积高度已由调用方重算）。
  void restoreScrollPosition() {
    restoreScrollPositionFromOffset(positionTracker.charOffset);
  }

  /// 视口变化时保持当前阅读锚点并重新分页。
  ///
  /// 滚动模式同样要重算：高度表按列宽测得，视口变化后不重算就会让条目实际
  /// 高度与表脱节，而该表现在还直接决定滚动范围。
  void repaginateForViewportChange(Size newSize) {
    final previousSize = lastViewportSize;
    if (previousSize == newSize) return;
    lastViewportSize = newSize;
    pageViewportSize = newSize;
    if (contentLoader == null) return;
    repaginateTimer?.cancel();
    repaginateTimer = Timer(const Duration(milliseconds: 80), () {
      if (!mounted) return;
      final trackedAnchor = modeSwitchAnchor ?? positionTracker.charOffset;
      final anchor =
          trackedAnchor > 0
              ? trackedAnchor
              : (isPageMode ? computePageCharOffset(pageModePage) : 0);
      repaginateCurrentChapter(restoreCharOffset: anchor);
    });
  }

  /// 滚动模式下发现高度表不属于当前排版参数时，重算并回到当前锚点。
  ///
  /// 页模式有 LayoutBuilder 触发点，滚动模式没有：视口变化后表会长期按旧列宽
  /// 使用，而该表既决定字符↔像素映射，也决定滚动范围。
  void ensureScrollMetricsFresh() {
    if (isPageMode || contentLoader == null) return;
    final data = contentLoader?.getByChapterId(currentChapterId);
    if (data == null) return;
    if (!scrollMetricsStale(
      tablePageWidth: data.scrollLayoutPageWidth,
      tableTextScale: data.scrollLayoutTextScale,
      pageWidth: computePageWidth(),
      textScale: FontScaleScope.systemScalerOf(context).scale(1.0),
    )) {
      return;
    }
    repaginateTimer?.cancel();
    repaginateTimer = Timer(const Duration(milliseconds: 80), () {
      if (!mounted || isPageMode) return;
      repaginateCurrentChapter(restoreCharOffset: positionTracker.charOffset);
    });
  }

  /// 用指定 charOffset 恢复滚动位置（模式切换专用）。
  void restoreScrollPositionFromOffset(
    int charOffset, {
    bool showRestoreOverlay = true,
  }) {
    if (charOffset <= 0) return;
    isRestoringProgress = showRestoreOverlay;
    restoreTargetCharOffset = charOffset;
    restoreSilenceUntil = DateTime.now().add(
      const Duration(milliseconds: ReaderViewPageMixin.restoreSilenceMs),
    );
    pendingChapterProgress = null;
    pendingRestoreCharOffset = charOffset;
  }
}

/// 判定本次滚动读数是否不可信、应整体跳过位置追踪与持久化。
///
/// 闸门针对的是布局未收敛时的读数：块高精测过程中同一像素位置会解出
/// 远小于已记录位置的字符偏移，写入会把 tracker 钉在假位置上。指针驱动
/// 的滚动不存在这种歧义——用户确实回到了那里，此前实现无条件丢弃深度
/// 回退，导致往回读超过一半时进度条冻结、退出上报停在最远处，重开跳过
/// 用户回读的位置。
bool shouldDeferScrollProgress({
  required int charOffset,
  required int savedCharOffset,
  required int restoreTargetCharOffset,
  required bool pointerDriven,
}) {
  if (pointerDriven) {
    return false;
  }
  if (restoreTargetCharOffset > 100 &&
      charOffset < restoreTargetCharOffset * 0.5) {
    return true;
  }
  return charOffset > 0 &&
      savedCharOffset > 100 &&
      charOffset < savedCharOffset * 0.5;
}
