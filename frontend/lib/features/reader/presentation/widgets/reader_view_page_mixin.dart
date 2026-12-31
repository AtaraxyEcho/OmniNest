import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/font_scale_scope.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/reader/application/reader_chapter_load_coordinator.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';
import 'package:omninest/features/reader/application/reader_progress_save_coordinator.dart';
import 'package:omninest/features/reader/application/reader_progress_sync_service.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_navigation.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_loader.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_position_tracker.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_locator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_progress_helper.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_viewport_metrics.dart';
import 'package:omninest/features/reader/presentation/pages/reader_view_page.dart';
import 'package:omninest/features/reader/presentation/widgets/scroll_restore.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// reader_view_page.dart 的业务逻辑 mixin。
///
/// 提取所有非 build、非 lifecycle 方法，降低主文件行数。
/// 通过抽象 getter/setter 访问 State 字段，与 ReaderViewPageBuilders 分离。
mixin ReaderViewPageMixin on ConsumerState<ReaderViewPage> {
  /// 扩展方法使用的状态更新入口：mounted 检查后调用 setState。
  void _updateState(VoidCallback update) {
    if (mounted) {
      setState(update);
    }
  }
  // ── 由 State 提供的抽象成员（字段访问） ──

  ReaderPositionTracker get positionTracker;
  ReaderContentLoader? get contentLoader;
  set contentLoader(ReaderContentLoader? value);
  ScrollController get scrollController;
  ScrollRestore get restore;
  ReaderViewSettings get settings;
  set settings(ReaderViewSettings value);
  String get currentChapterId;
  set currentChapterId(String value);
  ReaderChapterContent? get cachedContent;
  set cachedContent(ReaderChapterContent? value);
  ReaderAnnotationHandler? get annotationHandler;
  ReaderViewportMetrics? get lastViewportMetrics;
  ReaderViewportMetrics resolveViewportMetrics({
    Size? viewportOverride,
    double? textScaleOverride,
    EdgeInsets? safePaddingOverride,
  });

  // ── 渲染状态 ──

  int get pageModePage;
  set pageModePage(int value);

  // ── 进度 ──

  double get scrollProgress;
  set scrollProgress(double value);
  DateTime? get lastAppliedProgressAt;
  set lastAppliedProgressAt(DateTime? value);

  /// 记录本机推送的进度快照，供 provider 回灌时判定自身回声。
  void noteOwnProgressSave(ReaderProgressSnapshot snapshot);

  /// 本机最近一次推送的进度快照，供同章方向性守卫比较。
  ReaderProgressSnapshot? get lastOwnProgressSave;

  /// 当前章节清单版本，写入进度时随行落库。
  ///
  /// 服务端重解析会改变章节边界，版本号是唯一能证明旧偏移仍可比对的信号。
  int? get currentManifestVersion;

  /// 不依赖 ref 的清单版本缓存，dispose 路径构造快照时使用。
  int? get lastKnownManifestVersion;

  /// 章节加载/切换完成后立即重算全书进度一次（切章期间防抖重算被挂起）。
  void refreshBookProgressNow();

  /// 作废全书进度的去重输入。
  ///
  /// 两章章首的章内读数同为 0，防抖重算会因"输入没变"短路，读数停在上一章；
  /// 切章入口必须先作废它。
  void resetBookProgressInput();
  double? get pendingChapterProgress;
  set pendingChapterProgress(double? value);
  int? get pendingRestoreCharOffset;
  set pendingRestoreCharOffset(int? value);
  ReaderChapterNavigationIntent get chapterNavigationIntent;
  set chapterNavigationIntent(ReaderChapterNavigationIntent value);
  bool get isRestoringProgress;
  set isRestoringProgress(bool value);
  bool get modeSwitchInProgress;
  set modeSwitchInProgress(bool value);

  /// 模式切换时冻结的 charOffset；真实翻页或切章前保留，单击不消耗。
  int? get modeSwitchAnchor;
  set modeSwitchAnchor(int? value);
  int get restoreTargetCharOffset;
  set restoreTargetCharOffset(int value);
  DateTime get restoreSilenceUntil;
  set restoreSilenceUntil(DateTime value);
  DateTime get lastPointerDownTime;

  // ── 章节切换 ──

  ReaderProgressSnapshot? get returnToProgressSnapshot;
  set returnToProgressSnapshot(ReaderProgressSnapshot? value);
  bool get showReturnControl;
  set showReturnControl(bool value);
  Timer? get returnControlTimer;
  set returnControlTimer(Timer? value);
  Timer? get dismissReturnTimer;
  set dismissReturnTimer(Timer? value);

  // ── 跨设备进度跳转提示 ──

  /// 被方向性守卫丢弃的同章远端进度，等待用户决定是否跳转。
  ReaderProgressSnapshot? get remoteProgressCandidate;
  set remoteProgressCandidate(ReaderProgressSnapshot? value);
  bool get showRemoteProgressCue;
  set showRemoteProgressCue(bool value);
  Timer? get remoteProgressTimer;
  set remoteProgressTimer(Timer? value);

  /// 已挂出过提示的候选进度时间戳，避免详情 provider 重建反复弹回。
  DateTime? get remoteProgressCueOfferedAt;
  set remoteProgressCueOfferedAt(DateTime? value);

  /// 判断回灌快照是否是本机刚写入进度的回声。
  bool isOwnProgressEcho(ReaderProgressSnapshot snapshot);

  // ── 并发控制 ──

  bool get isSwitchingChapter;
  set isSwitchingChapter(bool value);
  bool get isLoadingChapter;
  set isLoadingChapter(bool value);
  bool get showChapterLoadingOverlay;
  set showChapterLoadingOverlay(bool value);
  Timer? get chapterLoadingTimer;
  set chapterLoadingTimer(Timer? value);
  int get loadGeneration;
  set loadGeneration(int value);

  // ── UI 状态 ──

  bool get showControls;
  set showControls(bool value);
  bool get showTts;
  set showTts(bool value);
  bool get isHoveringControls;
  set isHoveringControls(bool value);
  bool get isBookmarked;
  set isBookmarked(bool value);
  bool get isInBookshelf;
  set isInBookshelf(bool value);
  bool get bookmarkBusy;
  set bookmarkBusy(bool value);
  bool get bookshelfBusy;
  set bookshelfBusy(bool value);

  Timer? get hideTimer;
  set hideTimer(Timer? value);
  Timer? get persistTimer;
  set persistTimer(Timer? value);
  Timer? get repaginateTimer;
  set repaginateTimer(Timer? value);
  ReaderProgressSaveCoordinator get progressSaveCoordinator;
  int get syncProgressGeneration;
  set syncProgressGeneration(int value);
  String? get cachedPlainText;
  set cachedPlainText(String? value);
  String? get cachedContentSource;
  set cachedContentSource(String? value);
  Size? get lastViewportSize;
  set lastViewportSize(Size? value);

  // ── 阅读会话 ──

  DateTime get sessionStart;
  static const hideDelay = Duration(seconds: 3);

  /// 恢复或切换落位后吞掉程序驱动回调的静默窗，各入口共用此值。
  static const restoreSilenceMs = 400;

  // ── 按需加载章节内容 ──

  ReaderChapterLoadCoordinator get chapterLoadCoordinator;
  ReaderPageLocator get pageLocator;
  String? get lastLoadedChapterId;
  set lastLoadedChapterId(String? value);

  // ── 计算属性 ──

  bool get isPageMode;

  String get currentChapterTitle;

  /// 全书进度；null 表示清单或本章字符数尚不可用。
  double? get bookProgress;

  /// 最近一次已算出的全书进度，读取不依赖 ref。
  ///
  /// dispose 之后仍需要构造进度快照时使用：`bookProgress` 需要读
  /// parsedBookProvider，Element 已卸载时不可用。
  double? get lastKnownBookProgress;

  Size? get pageViewportSize;
  set pageViewportSize(Size? value);

  // ── Widget 访问 ──

  String get itemId;

  // ── 跨 mixin 方法（由 ReaderViewPageBuilders 实现） ──

  double computePageWidth();
  double computePageHeight();
  double get viewportAnchorY;
  int computePageCharOffset(int pageIndex);
  int? resolveAnchorCharOffset(String chapterId, String? anchor);
  void applyImmersiveMode(bool immersive);
  void persistSettings(ReaderViewSettings settings);
  Future<void> checkBookmarkState();
  void startHideTimer();

  // ── 由 State 实现的抽象方法 ──

  void clearReaderSelection();

  /// 将音量键翻页开关同步到平台层。
  void syncVolumeKeyPaging();

  // ── 进度同步节流字段 ──

  DateTime? _lastServerSyncAt;
  double? _lastSyncedProgress;
  String? _lastSyncedChapterId;
  int? _lastSyncedCharOffset;

  /// 服务端同步最小间隔；期间仅在位置显著变化时才上报。
  static const _serverSyncMinInterval = Duration(seconds: 20);

  /// 返回指定章节在段间夹批模式下需要参与分页高度预算的带想法批注列表。
  List<ReaderAnnotation> interlinearAnnotationsForChapter(
    String chapterId, {
    bool? useInterlinear,
  }) {
    final active = useInterlinear ?? settings.isInterlinearAnnotationMode;
    if (!active) return const [];
    final all = annotationHandler?.annotations;
    if (all == null || all.isEmpty) return const [];
    return [
      for (final a in all)
        if (a.chapterId == chapterId && a.hasNote) a,
    ];
  }

  /// 翻页模式接近章末时预取下章前几页。
  ///
  /// 章末切换走 switchToChapter，下章冷启动需逐页 TextPainter 测量；
  /// 提前把下章前 3 页算入 PageNavigator，切换后首帧即可渲染。
  void prefetchNextChapterAtBoundary(int pageIndex) {
    final loader = contentLoader;
    if (!isPageMode || loader == null || !mounted) return;
    final textScale = FontScaleScope.systemScalerOf(context).scale(1.0);
    final pageWidth = computePageWidth();
    final pageHeight = computePageHeight();
    final useInterlinear =
        lastViewportMetrics?.usesInterlinearAnnotations(settings) ??
        settings.isInterlinearAnnotationMode;
    final data = loader.get(currentChapterId, settings);
    if (data == null) return;
    final navigator = data.getOrCreatePageNavigator(
      pageWidth,
      pageHeight,
      settings,
      textScale: textScale,
      annotations: interlinearAnnotationsForChapter(
        currentChapterId,
        useInterlinear: useInterlinear,
      ),
      useInterlinear: useInterlinear,
    );
    // 未分页完成时总数未知，宁早勿晚；完成后限末 3 页触发。
    if (navigator.isFullyPaginated &&
        pageIndex < navigator.readablePageCount - 3) {
      return;
    }
    final chapters = loader.allChapters;
    final idx = chapters.indexWhere((c) => c.id == currentChapterId);
    if (idx < 0 || idx + 1 >= chapters.length) return;
    final nextId = chapters[idx + 1].id;
    unawaited(() async {
      if (contentLoader?.get(nextId, settings) == null) {
        await prefetchChapter(nextId);
        if (!mounted || contentLoader == null) return;
      }
      for (var page = 0; page < 3; page++) {
        contentLoader!.computePage(
          chapterId: nextId,
          settings: settings,
          pageWidth: pageWidth,
          pageHeight: pageHeight,
          pageIndex: page,
          textScale: textScale,
          annotations: interlinearAnnotationsForChapter(
            nextId,
            useInterlinear: useInterlinear,
          ),
          useInterlinear: useInterlinear,
        );
      }
    }());
  }

  /// 应用进度快照到当前阅读位置。
  ///
  /// [force] 用于用户显式点按跳转提示：跳过回声与同章方向性守卫，
  /// 其余校验（章节归属、清单版本、数据就绪）仍然生效。
  void applyProgressSnapshot(
    ReaderProgressSnapshot snapshot, {
    bool force = false,
  }) {
    if (snapshot.chapterId.isNotEmpty &&
        snapshot.chapterId != currentChapterId) {
      if (kDebugMode) {
        readerDebugLog(
          'ProgressRestore SKIP: chapter mismatch '
          '(snapshot=${snapshot.chapterId}, current=$currentChapterId)',
        );
      }
      return;
    }
    final chapterData = contentLoader?.get(currentChapterId, settings);
    if (chapterData == null) {
      if (kDebugMode) {
        readerDebugLog('ProgressRestore SKIP: chapterData is null');
      }
      return;
    }

    // 清单版本变化说明服务端重解析过章节：旧字符偏移落在新文本上是另一个
    // 位置，直接定位会跳到无关段落。降级为章首恢复，章节归属仍然有效。
    if (isProgressOffsetVersionMismatch(
      snapshotVersion: snapshot.manifestVersion,
      currentVersion: currentManifestVersion,
    )) {
      if (kDebugMode) {
        readerDebugLog(
          'ProgressRestore DEGRADE: manifest version '
          '${snapshot.manifestVersion} -> $currentManifestVersion, '
          'restore chapter start only',
        );
      }
      snapshot = snapshot.degradeToChapterStart();
    }

    // 同章方向性守卫：本机刚保存的进度经 provider 回灌会再次自动应用，
    // 恢复编排把用户拉回保存点（实机日志 charOffset=1011 被 767 拉回）。
    // 只丢弃不超前于本机已知位置的快照；跨设备更靠前的同章进度必须放行，
    // 否则续读只能靠章切换生效。
    final ownSaved = lastOwnProgressSave;
    if (!force &&
        isStaleSameChapterSnapshot(
          snapshotChapterId: snapshot.chapterId,
          snapshotCharOffset: snapshot.charOffset,
          trackedChapterId: positionTracker.chapterId,
          trackedCharOffset: positionTracker.charOffset,
          ownSavedChapterId: ownSaved?.chapterId,
          ownSavedCharOffset: ownSaved?.charOffset ?? 0,
        )) {
      // 丢弃是保守一侧，手动通道补回来：非自身回声且确实带位置的，
      // 给一次点按跳转的提示，由用户决定是否让本机回退。
      if (shouldOfferProgressJumpCue(
        isOwnEcho: isOwnProgressEcho(snapshot),
        snapshotCharOffset: snapshot.charOffset,
      )) {
        offerProgressJumpCue(snapshot);
      }
      if (kDebugMode) {
        readerDebugLog(
          'ProgressRestore SKIP: same-chapter stale snapshot '
          '(tracked=${positionTracker.charOffset}, '
          'saved=${ownSaved?.charOffset ?? 0}, '
          'snapshot=${snapshot.charOffset})',
        );
      }
      return;
    }

    double chapterProgress = snapshot.chapterProgress;
    if (chapterProgress <= 0 &&
        snapshot.charOffset > 0 &&
        chapterData.totalChars > 0) {
      chapterProgress = (snapshot.charOffset / chapterData.totalChars).clamp(
        0.0,
        1.0,
      );
    }
    lastAppliedProgressAt = snapshot.updatedAt ?? DateTime.now();

    if (kDebugMode) {
      readerDebugLog(
        'ProgressRestore APPLY: chapter=${snapshot.chapterId}, '
        'progress=$chapterProgress, charOffset=${snapshot.charOffset}, '
        'currentScrollProgress=$scrollProgress, '
        'mode=${isPageMode ? "page" : "scroll"}',
      );
    }

    if (isPageMode) {
      scrollProgress = chapterProgress;
      isRestoringProgress = true;
      pendingRestoreCharOffset = snapshot.charOffset;
      positionTracker.setCharOffset(snapshot.charOffset, snapshot.chapterId);
      if (mounted) setState(() {});
      return;
    }

    {
      positionTracker.setCharOffset(snapshot.charOffset, snapshot.chapterId);
      if (kDebugMode) {
        readerDebugLog(
          'ProgressRestore DEBUG: charOffset=${snapshot.charOffset}, '
          'chapterProgress=$chapterProgress, '
          'totalChars=${chapterData.totalChars}',
        );
      }
      isRestoringProgress = true;
      restoreTargetCharOffset = snapshot.charOffset;
      restoreSilenceUntil = DateTime.now().add(
        const Duration(milliseconds: restoreSilenceMs),
      );
      scrollProgress = chapterProgress;
      if (snapshot.charOffset > 0) {
        pendingChapterProgress = null;
        pendingRestoreCharOffset = snapshot.charOffset;
      } else {
        pendingRestoreCharOffset = null;
        pendingChapterProgress = chapterProgress;
      }
      if (mounted) {
        setState(() {});
      }
    }
  }

  /// 根据字符偏移定位对应页码。
  Future<int?> findPageByCharOffset(
    ChapterData chapterData,
    int charOffset,
  ) async {
    if (charOffset <= 0 || chapterData.blocks.isEmpty) return 0;

    final textScale = FontScaleScope.systemScalerOf(context).scale(1.0);
    final useInterlinear =
        lastViewportMetrics?.usesInterlinearAnnotations(settings) ??
        settings.isInterlinearAnnotationMode;
    final navigator = chapterData.getOrCreatePageNavigator(
      computePageWidth(),
      computePageHeight(),
      settings,
      textScale: textScale,
      annotations: interlinearAnnotationsForChapter(
        chapterData.chapterId,
        useInterlinear: useInterlinear,
      ),
      useInterlinear: useInterlinear,
    );

    return pageLocator.locate(navigator, charOffset);
  }

  /// 构建当前阅读进度快照。
  ReaderProgressSnapshot? buildProgressSnapshot({
    double? progressOverride,
    String? chapterId,
    int? charOffset,
  }) {
    final snapshotChapterId = chapterId ?? currentChapterId;
    final snapshotChapterTitle = cachedContent?.title ?? '';

    int effectiveCharOffset;
    if (charOffset != null) {
      effectiveCharOffset = charOffset;
    } else if (modeSwitchAnchor != null) {
      // 模式切换期间：使用冻结的精确锚点，不用页首
      effectiveCharOffset = modeSwitchAnchor!;
    } else if (isPageMode) {
      effectiveCharOffset = computePageCharOffset(pageModePage);
    } else if (!isRestoringProgress &&
        chapterId == null &&
        scrollController.hasClients &&
        scrollController.position.maxScrollExtent > 0) {
      effectiveCharOffset =
          contentLoader?.contentYToCharOffset(
            snapshotChapterId,
            scrollController.offset + viewportAnchorY,
            pageWidth: computePageWidth(),
            settings: settings,
            textScale: FontScaleScope.systemScalerOf(context).scale(1.0),
          ) ??
          positionTracker.charOffset;
    } else {
      effectiveCharOffset = positionTracker.charOffset;
    }

    final snapshotTotalChars =
        contentLoader?.getByChapterId(snapshotChapterId)?.totalChars ?? 0;
    final double chapterProgress;
    if (progressOverride != null) {
      chapterProgress = progressOverride.clamp(0.0, 1.0);
    } else if (snapshotTotalChars > 0) {
      chapterProgress = (effectiveCharOffset / snapshotTotalChars).clamp(
        0.0,
        1.0,
      );
    } else {
      chapterProgress = scrollProgress.clamp(0.0, 1.0);
    }

    if (kDebugMode) {
      readerDebugLog(
        'ProgressSnapshot SAVE: chapter=$snapshotChapterId, '
        'chapterProgress=$chapterProgress, charOffset=$effectiveCharOffset, '
        'override=$progressOverride, '
        'scrollProgress=$scrollProgress, '
        'hasClients=${scrollController.hasClients}',
      );
    }

    return ReaderProgressSnapshot(
      chapterId: snapshotChapterId,
      charOffset: effectiveCharOffset,
      bookProgress: bookProgress,
      chapterProgress: chapterProgress,
      mode: isPageMode ? 'page' : 'scroll',
      chapterTitle: snapshotChapterTitle,
      manifestVersion: currentManifestVersion,
      updatedAt: DateTime.now(),
    );
  }

  /// 合并保存本地阅读进度，避免连续翻页或滚动触发并发写入。
  void scheduleLocalProgressSave({
    required double chapterProgress,
    required int charOffset,
    required String mode,
  }) {
    final snapshot = ReaderProgressSnapshot(
      chapterId: currentChapterId,
      charOffset: charOffset,
      bookProgress: bookProgress,
      chapterProgress: chapterProgress,
      chapterTitle: cachedContent?.title ?? '',
      mode: mode,
      manifestVersion: currentManifestVersion,
      updatedAt: DateTime.now(),
    );
    progressSaveCoordinator.schedule(snapshot);
    noteOwnProgressSave(snapshot);
  }

  /// 从当前页面更新阅读进度。
  void updateProgressFromPage() {
    if (isPageMode) {
      final data = contentLoader?.get(currentChapterId, settings);
      if (data == null) return;
      // 位置只经由 computePageCharOffset 取：那里认得章末收页（它没有正文切片），
      // 这里再抄一份 slice ?? 0 就会把"读到章末"记成"章首"。
      final charOffset = computePageCharOffset(pageModePage);
      scrollProgress =
          data.totalChars > 0
              ? (charOffset / data.totalChars).clamp(0.0, 1.0)
              : 0.0;
      // 模式切换期间不覆盖 tracker — 保留冻结的精确锚点
      if (modeSwitchAnchor == null) {
        final chapterIdx =
            contentLoader?.allChapters.indexWhere(
              (c) => c.id == currentChapterId,
            ) ??
            0;
        positionTracker.updateFromPage(
          // 懒分页不预知总页数：字符偏移口径与滚动模式一致
          //（此前调用方被要求传占位值 10000，进度恒等于 0）。
          charOffset: charOffset,
          chapterId: currentChapterId,
          totalChars: data.totalChars,
          totalChapters: contentLoader?.allChapters.length ?? 0,
          currentChapterIndex: chapterIdx,
        );
      }
      return;
    }
  }

  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // 章节切换
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// 尝试按偏移量切换章节，返回是否实际发起了章节切换（首/末章边界返回 false）。
  bool tryNavigateChapter(int offset) {
    final chapters = contentLoader?.allChapters ?? [];
    final idx = chapters.indexWhere((c) => c.id == currentChapterId) + offset;
    if (idx < 0 || idx >= chapters.length) {
      final l10n = AppLocalizations.of(context);
      final msg =
          offset < 0
              ? l10n.readerAlreadyFirstChapter
              : l10n.readerAlreadyLastChapter;
      showReaderSnackBar(context, msg);
      return false;
    }
    // 回退整章是跳转行为，提供"回到原进度"浮层；顺序前进保持干净
    final intent =
        offset < 0
            ? const ReaderChapterNavigationIntent.end(offerReturn: true)
            : const ReaderChapterNavigationIntent.start();
    unawaited(switchToChapter(chapters[idx].id, intent: intent));
    return true;
  }

  /// 使用明确的进入位置切换章节。
  Future<void> switchToChapter(
    String chapterId, {
    ReaderChapterNavigationIntent intent =
        const ReaderChapterNavigationIntent.start(),
  }) async {
    if (isSwitchingChapter) return;

    final currentSnapshot = buildProgressSnapshot();
    if (intent.offerReturn && currentSnapshot != null) {
      returnToProgressSnapshot = currentSnapshot;
    }

    if (chapterId == currentChapterId) {
      final chapterData = contentLoader?.get(currentChapterId, settings);
      if (chapterData == null ||
          intent.entryPoint == ReaderChapterEntryPoint.resume) {
        return;
      }
      _applyChapterNavigationIntent(intent, currentChapterId, chapterData);
      if (mounted) setState(() {});
      return;
    }

    // 先锁定状态，再进行任何异步持久化，避免连点创建并发切换。
    isSwitchingChapter = true;
    // 两章章首的章内读数同为 0，不去重的话切章后仍沿用上一章的全书比例上报。
    resetBookProgressInput();
    clearReaderSelection();
    isLoadingChapter = false;
    loadGeneration++;
    chapterLoadCoordinator.cancel();
    pageLocator.cancel();
    chapterNavigationIntent = intent;
    // 跳转提示只对候选快照所属章节有效，切章后点按会跳错位置。
    hideProgressJumpCue();

    if (currentSnapshot != null) {
      final syncGeneration = ++syncProgressGeneration;
      unawaited(
        syncProgressAsync(
          progressOverride: currentSnapshot.chapterProgress,
          chapterId: currentSnapshot.chapterId,
          charOffset: currentSnapshot.charOffset,
          generation: syncGeneration,
          force: true,
        ),
      );
    }

    final prefetchedContent = contentLoader?.contentFor(chapterId);
    currentChapterId = chapterId;
    cachedContent = prefetchedContent;
    lastLoadedChapterId = prefetchedContent == null ? null : chapterId;
    pendingChapterProgress = null;
    pendingRestoreCharOffset = null;
    // 旧章的恢复目标与模式切换锚点不得泄漏进新章：
    // restoreTargetCharOffset 残留会让新章前段的进度写入被防回退
    // 守卫静默吞掉；modeSwitchAnchor 残留会把旧章偏移记进新章快照。
    restoreTargetCharOffset = 0;
    modeSwitchAnchor = null;
    modeSwitchInProgress = false;
    pageModePage = 0;
    // 旧章记账必须随章节切换失效：tracker 残留旧章偏移会把模式切换
    // 锚点、进度快照回退指到新章错误位置，且恢复落定会把失效值记入新章。
    positionTracker.setCharOffset(0, chapterId);
    contentLoader?.setActive(chapterId);
    restore.cancel();
    isRestoringProgress = false;
    chapterLoadingTimer?.cancel();
    showChapterLoadingOverlay = false;
    if (prefetchedContent == null) {
      chapterLoadingTimer = Timer(const Duration(milliseconds: 180), () {
        if (!mounted || !isSwitchingChapter) return;
        setState(() => showChapterLoadingOverlay = true);
      });
    }
    // 不在此处重置 scrollProgress：进度值由导航意图/进度快照在加载完成后
    // 一次写入，避免先闪 0 再跳目标的中间态。
    setState(() {
      isBookmarked = false;
    });
    checkBookmarkState();
  }

  /// 翻页/滚动时提前隐藏"返回原进度"控件。
  void dismissReturnSnackBar() {
    if (!showReturnControl) return;
    returnControlTimer?.cancel();
    returnControlTimer = null;
    dismissReturnTimer?.cancel();
    dismissReturnTimer = Timer(const Duration(seconds: 1), () {
      dismissReturnTimer = null;
      hideReturnControl();
    });
  }

  /// 返回切换章节前的原阅读位置。
  void returnToOriginalProgress() {
    final snapshot = returnToProgressSnapshot;
    if (snapshot == null) return;
    returnToProgressSnapshot = null;
    hideReturnControl();
    unawaited(
      switchToChapter(
        snapshot.chapterId,
        intent: ReaderChapterNavigationIntent.offset(snapshot.charOffset),
      ),
    );
  }

  /// 挂出"其他设备停在本章 X%"的一次性跳转提示。
  ///
  /// 方向性守卫只会丢弃靠后的同章进度，其中非本机回声的部分确实来自
  /// 其它设备；不静默回跳，但也不能让用户无路可走。
  void offerProgressJumpCue(ReaderProgressSnapshot snapshot) {
    if (!mounted) return;
    if (showReturnControl) {
      // 两个控件共用同一条底部轨道，返回原进度优先占位。
      return;
    }
    final offeredAt = snapshot.updatedAt;
    if (offeredAt != null && offeredAt == remoteProgressCueOfferedAt) {
      // 同一份回灌在超时收起后不再挂出：详情 provider 每次重建都会重新
      // 走到这里，否则切换书架或刷新详情都会让提示重新出现。
      return;
    }
    remoteProgressTimer?.cancel();
    _updateState(() {
      remoteProgressCandidate = snapshot;
      showRemoteProgressCue = true;
      remoteProgressCueOfferedAt = offeredAt;
    });
    remoteProgressTimer = Timer(const Duration(seconds: 8), () {
      hideProgressJumpCue();
    });
  }

  /// 收起跳转提示。候选快照保留到点按或切章，避免同一份回灌反复挂出。
  void hideProgressJumpCue() {
    remoteProgressTimer?.cancel();
    remoteProgressTimer = null;
    if (!mounted) return;
    if (showRemoteProgressCue) {
      _updateState(() => showRemoteProgressCue = false);
    }
  }

  /// 用户点按提示：把被守卫丢弃的远端进度强制施加到本机。
  void jumpToRemoteProgress() {
    final candidate = remoteProgressCandidate;
    remoteProgressCandidate = null;
    hideProgressJumpCue();
    if (candidate == null) return;
    applyProgressSnapshot(candidate, force: true);
  }
}

/// 判定同章进度回灌是否为自身回声或旧副本。
///
/// 回声容差：服务端落库后回灌的 charOffset 与本机写入值一致或极接近，
/// 位置差在 64 字符内视为同一点。
const int progressEchoCharTolerance = 64;

/// 同章进度快照是否不超前于本机已知位置（因而应丢弃）。
///
/// 已知位置取「当前章的追踪值」与「本机最近写入的同章值」的较大者；
/// 两者都不属于快照所在章节时视为无记账，首载进度照常施加。
bool isStaleSameChapterSnapshot({
  required String snapshotChapterId,
  required int snapshotCharOffset,
  required String trackedChapterId,
  required int trackedCharOffset,
  required String? ownSavedChapterId,
  required int ownSavedCharOffset,
}) {
  var knownFloor = 0;
  if (trackedChapterId == snapshotChapterId && trackedCharOffset > knownFloor) {
    knownFloor = trackedCharOffset;
  }
  if (ownSavedChapterId == snapshotChapterId &&
      ownSavedCharOffset > knownFloor) {
    knownFloor = ownSavedCharOffset;
  }
  if (knownFloor <= 0) {
    return false;
  }
  return snapshotCharOffset <= knownFloor + progressEchoCharTolerance;
}

/// 进度快照的字符偏移是否已因清单重解析而失去口径。
///
/// 任一版本未知时不降级：历史进度行没有版本列，把 null 当成不一致会让
/// 全部老用户的精确定位一次性失效，只剩章首恢复。
bool isProgressOffsetVersionMismatch({
  required int? snapshotVersion,
  required int? currentVersion,
}) {
  if (snapshotVersion == null || currentVersion == null) {
    return false;
  }
  return snapshotVersion != currentVersion;
}

/// 同章靠后进度被丢弃后，是否挂出手动跳转提示。
///
/// 自身回声不能提示：那是本机刚写入的位置，文案会谎称其他设备，且每轮
/// 滚动都可能重新弹出。章首降级副本没有可跳转的偏移，同样不提示。
bool shouldOfferProgressJumpCue({
  required bool isOwnEcho,
  required int snapshotCharOffset,
}) {
  return !isOwnEcho && snapshotCharOffset > 0;
}

/// 章节内容加载、预取与导航意图应用。
extension ReaderViewPageMixinLoad on ReaderViewPageMixin {
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // 内容加载
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// 初始化内容加载器（仅首次）。
  void initContentLoader(List<ReaderChapter> chapters) {
    if (contentLoader != null) return;
    contentLoader = ReaderContentLoader(allChapters: chapters);
  }

  /// 加载当前章节内容并恢复阅读进度。
  Future<void> loadCurrentChapter(ReaderChapterContent content) async {
    if (kDebugMode) {
      readerDebugLog(
        'ReaderView: loadCurrentChapter called, contentLoader=${contentLoader != null}, isLoadingChapter=$isLoadingChapter',
      );
    }
    if (contentLoader == null || isLoadingChapter) return;
    if (!mounted) {
      if (kDebugMode) {
        readerDebugLog('ReaderView: loadCurrentChapter aborted - not mounted');
      }
      return;
    }
    final requestedChapterId = currentChapterId;
    final generation = loadGeneration;
    final navigationIntent = chapterNavigationIntent;
    isLoadingChapter = true;
    contentLoader!.setActive(requestedChapterId);
    // 正文已经取到后仍可能在排版、测高或分页阶段失败。把这一段也纳入
    // 同一个协调器，根构建树才能从“正文已取到但画面空白”切换到可重试的
    // 错误反馈，而不是把失败吞在异步任务里。
    final layoutRequestGeneration = chapterLoadCoordinator.begin(
      requestedChapterId,
    );
    final textScale = FontScaleScope.systemScalerOf(context).scale(1.0);

    try {
      if (kDebugMode) {
        readerDebugLog(
          'ReaderView: loadChapter starting for $requestedChapterId, content length=${content.content.length}',
        );
      }

      final progressFuture =
          navigationIntent.entryPoint == ReaderChapterEntryPoint.resume
              ? loadLocalProgress(requestedChapterId)
              : Future<ReaderProgressSnapshot?>.value();
      final chapterData = await contentLoader!.loadChapter(
        chapterId: requestedChapterId,
        content: content,
        pageWidth: computePageWidth(),
        pageHeight: isPageMode ? computePageHeight() : 0.0,
        settings: settings,
        textScale: textScale,
        prepareScrollLayout: !isPageMode,
      );
      if (kDebugMode) {
        readerDebugLog(
          'ReaderView: loadChapter completed for $requestedChapterId',
        );
      }

      if (!_isCurrentChapterRequest(requestedChapterId, generation)) {
        if (kDebugMode) {
          readerDebugLog(
            'ReaderView: loadCurrentChapter aborted after load - mounted=$mounted, generation=$generation, loadGeneration=$loadGeneration',
          );
        }
        return;
      }

      preloadAdjacent();

      final snapshot = await progressFuture;
      if (!_isCurrentChapterRequest(requestedChapterId, generation)) return;

      if (navigationIntent.entryPoint == ReaderChapterEntryPoint.resume &&
          snapshot != null) {
        applyProgressSnapshot(snapshot);
      } else {
        _applyChapterNavigationIntent(
          navigationIntent,
          requestedChapterId,
          chapterData,
        );
      }

      chapterLoadCoordinator.succeed(
        layoutRequestGeneration,
        requestedChapterId,
      );

      chapterNavigationIntent = const ReaderChapterNavigationIntent.resume();
      chapterLoadingTimer?.cancel();
      showChapterLoadingOverlay = false;
      isSwitchingChapter = false;
      isLoadingChapter = false;
      refreshBookProgressNow();
      if (mounted) _updateState(() {});
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderView: loadCurrentChapter failed: $e');
      }
      if (_isCurrentChapterRequest(requestedChapterId, generation)) {
        chapterLoadCoordinator.fail(
          layoutRequestGeneration,
          requestedChapterId,
          reason: e is TxtChapterTextException ? e.reason : null,
        );
        isRestoringProgress = false;
        restore.cancel();
      }
    } finally {
      if (_isCurrentChapterRequest(requestedChapterId, generation)) {
        chapterLoadingTimer?.cancel();
        showChapterLoadingOverlay = false;
        isSwitchingChapter = false;
        isLoadingChapter = false;
        refreshBookProgressNow();
        if (mounted) _updateState(() {});
      }
    }
  }

  bool _isCurrentChapterRequest(String chapterId, int generation) {
    return mounted &&
        generation == loadGeneration &&
        chapterId == currentChapterId;
  }

  void _applyChapterNavigationIntent(
    ReaderChapterNavigationIntent intent,
    String chapterId,
    ChapterData chapterData,
  ) {
    final charOffset = switch (intent.entryPoint) {
      ReaderChapterEntryPoint.resume => 0,
      ReaderChapterEntryPoint.start => 0,
      ReaderChapterEntryPoint.end => math.max(0, chapterData.totalChars - 1),
      ReaderChapterEntryPoint.offset => (intent.charOffset ?? 0).clamp(
        0,
        chapterData.totalChars,
      ),
      // 比例只在落位这一侧换算：目标章的 painted 字符数到这里才拿到。
      ReaderChapterEntryPoint.proportion =>
        ((intent.chapterRatio ?? 0.0).clamp(0.0, 1.0) * chapterData.totalChars)
            .round(),
      ReaderChapterEntryPoint.anchor =>
        resolveAnchorCharOffset(chapterId, intent.anchorHref) ?? 0,
    };
    pendingChapterProgress = null;
    // 目录跳章等显式导航：先展示"返回原阅读进度"胶囊（3s 自动隐藏，
    // 点按回跳），再处理章首/章尾的落位分支——start 意图 charOffset=0
    // 会走下方早退，展示逻辑必须在早退之前。
    if (intent.offerReturn && returnToProgressSnapshot != null) {
      showReturnToProgressSnackBar();
    }
    if (charOffset <= 0) {
      pendingRestoreCharOffset = null;
      isRestoringProgress = false;
      pageModePage = 0;
      scrollProgress = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && scrollController.hasClients) {
          scrollController.jumpTo(0);
        }
      });
      return;
    }
    pendingRestoreCharOffset = charOffset;
    isRestoringProgress = true;
  }

  /// 预加载相邻章节。
  void preloadAdjacent() {
    if (contentLoader == null) return;
    final needFetch = contentLoader!.setActive(currentChapterId);
    for (final chapterId in needFetch) {
      unawaited(prefetchChapter(chapterId));
    }
  }

  /// 预加载指定章节内容。
  Future<void> prefetchChapter(String chapterId) async {
    if (!mounted) return;
    try {
      final book = await ref.read(parsedBookProvider(itemId).future);
      if (!mounted) return;
      final content = await getChapterContent(ref, itemId, book, chapterId);
      if (!mounted || contentLoader == null || content == null) return;
      final textScale = FontScaleScope.systemScalerOf(context).scale(1.0);
      await contentLoader!.loadChapter(
        chapterId: chapterId,
        content: content,
        pageWidth: computePageWidth(),
        pageHeight: 0.0,
        settings: settings,
        textScale: textScale,
        // 预取期完成 phase-one 测高：切章帧零测量，消除落点顶走内容。
        prepareScrollLayout: true,
      );
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderView: prefetch $chapterId failed: $e');
      }
    }
  }

  /// 按需加载当前章节内容（仅当缓存内容不匹配时）。
  Future<void> loadChapterContentIfNeeded(ParsedBook parsedBook) async {
    if (!mounted) {
      return;
    }
    final requestedChapterId = canonicalReaderChapterId(
      parsedBook,
      currentChapterId,
    );
    if (requestedChapterId != currentChapterId) {
      currentChapterId = requestedChapterId;
    }
    if (cachedContent != null && requestedChapterId == lastLoadedChapterId) {
      return;
    }
    if (chapterLoadCoordinator.hasFailed(requestedChapterId)) {
      return;
    }
    if (chapterLoadCoordinator.isLoading &&
        chapterLoadCoordinator.loadingChapterId == requestedChapterId) {
      return;
    }

    final requestGeneration = chapterLoadCoordinator.begin(requestedChapterId);
    try {
      if (kDebugMode) {
        readerDebugLog(
          'ReaderView: loading chapter content for $requestedChapterId',
        );
      }
      final content = await getChapterContent(
        ref,
        itemId,
        parsedBook,
        requestedChapterId,
      );
      if (kDebugMode) {
        readerDebugLog(
          'ReaderView: chapter content loaded: ${content != null ? "${content.title} (${content.content.length} chars)" : "null"}',
        );
      }
      if (mounted &&
          content != null &&
          chapterLoadCoordinator.isCurrent(
            requestGeneration,
            requestedChapterId,
          ) &&
          requestedChapterId == currentChapterId) {
        chapterLoadCoordinator.succeed(requestGeneration, requestedChapterId);
        _updateState(() {
          cachedContent = content;
          lastLoadedChapterId = requestedChapterId;
        });
      } else if (mounted &&
          content == null &&
          chapterLoadCoordinator.isCurrent(
            requestGeneration,
            requestedChapterId,
          ) &&
          requestedChapterId == currentChapterId) {
        chapterLoadCoordinator.fail(requestGeneration, requestedChapterId);
        isSwitchingChapter = false;
        isRestoringProgress = false;
        _updateState(() {});
      }
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog('ReaderView: chapter content load failed: $e');
      }
      if (mounted &&
          chapterLoadCoordinator.isCurrent(
            requestGeneration,
            requestedChapterId,
          ) &&
          requestedChapterId == currentChapterId) {
        chapterLoadCoordinator.fail(
          requestGeneration,
          requestedChapterId,
          reason: e is TxtChapterTextException ? e.reason : null,
        );
        isSwitchingChapter = false;
        isRestoringProgress = false;
        _updateState(() {});
      }
    }
  }
}

/// 进度快照读取与本地/服务端同步。
extension ReaderViewPageMixinProgress on ReaderViewPageMixin {
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  // 进度恢复与保存
  // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  /// 加载本地+服务端+路由进度，返回最新的快照。
  Future<ReaderProgressSnapshot?> loadLocalProgress(String chapterId) async {
    final localSnapshot = await ReaderProgressHelper.loadLocalProgress(
      itemId: itemId,
      chapterId: chapterId,
    );
    if (!mounted) return null;
    final progressDetail = ref.read(readerItemDetailProvider(itemId)).value;
    final serverSnapshot = ReaderProgressSnapshot.fromServer(
      progressDetail?.progress,
    );
    final result = latestProgressForCurrentChapter([
      localSnapshot,
      serverSnapshot,
    ]);
    if (kDebugMode) {
      readerDebugLog(
        'ProgressLoad RESULT: ${result != null ? "chapterId=${result.chapterId}, chapterProgress=${result.chapterProgress}, charOffset=${result.charOffset}" : "null"}',
      );
    }
    return result;
  }

  /// 从候选快照中选取当前章节最新的进度。
  ReaderProgressSnapshot? latestProgressForCurrentChapter(
    List<ReaderProgressSnapshot?> snapshots,
  ) {
    final all = snapshots.whereType<ReaderProgressSnapshot>().toList();
    ReaderProgressSnapshot? chapterMatch;
    for (final s in all) {
      if (s.chapterId == currentChapterId) {
        chapterMatch = ReaderProgressSnapshot.latest(chapterMatch, s);
      }
    }
    if (chapterMatch != null) return chapterMatch;
    // chapterId 为空的 generic 快照无法证明属于当前章节，施加会把
    // 服务端旧数据错映射到任意打开的章节；只记录观测日志不再回退。
    if (all.any((s) => s.chapterId.isEmpty) && kDebugMode) {
      readerDebugLog(
        'ProgressLoad: generic snapshot ignored for $currentChapterId',
      );
    }
    return null;
  }

  /// dispose 后构建简单快照（不依赖 ref）。
  ///
  /// 全程不得触碰 Provider：Element 卸载后 `ref.read` 会抛
  /// "Cannot use ref after disposed"，因此全书进度取通知器里的最近值。
  ReaderProgressSnapshot? buildSimpleSnapshot(double? progressOverride) {
    final chapterProg = (progressOverride ?? scrollProgress).clamp(0.0, 1.0);
    return ReaderProgressSnapshot(
      chapterId: currentChapterId,
      bookProgress: lastKnownBookProgress,
      chapterProgress: chapterProg,
      chapterTitle: currentChapterTitle,
      mode: isPageMode ? 'page' : 'scroll',
      manifestVersion: lastKnownManifestVersion,
      updatedAt: DateTime.now(),
    );
  }

  /// 计算当前阅读进度。
  double computeProgress() {
    return scrollProgress;
  }

  /// 异步同步进度到本地和服务端。
  ///
  /// 服务端采用主流阅读器的节流策略：本地写入保持连续（协调器合并），
  /// 上报仅在「距上次超过最小间隔且位置确有变化」或 force 时执行，
  /// 避免滚动/点击逐次产生请求；章节切换等强一致场景传 force。
  Future<void> syncProgressAsync({
    double? progressOverride,
    bool force = false,
    String? chapterId,
    int? charOffset,
    int? generation,
  }) async {
    if (generation != null && generation != syncProgressGeneration) {
      return;
    }
    if (isLoadingChapter && !force) {
      if (kDebugMode) {
        readerDebugLog(
          'ProgressSync SKIP: isLoadingChapter=true, force=$force',
        );
      }
      return;
    }
    final snapshot =
        mounted
            ? buildProgressSnapshot(
              progressOverride: progressOverride,
              chapterId: chapterId,
              charOffset: charOffset,
            )
            : buildSimpleSnapshot(progressOverride);
    if (snapshot == null) {
      if (kDebugMode) {
        readerDebugLog('ProgressSync SKIP: snapshot is null');
      }
      return;
    }
    if (kDebugMode) {
      readerDebugLog(
        'ProgressSync START: chapter=${snapshot.chapterId}, '
        'progress=${snapshot.bookProgress}, mode=${snapshot.mode}',
      );
    }

    progressSaveCoordinator.schedule(snapshot);
    noteOwnProgressSave(snapshot);
    await progressSaveCoordinator.flush();
    if (!mounted ||
        (generation != null && generation != syncProgressGeneration)) {
      return;
    }

    final bookProgress = snapshot.bookProgress;
    if (bookProgress == null) {
      // 全书口径未知（清单或本章字符数尚未就绪）：本地记账已落盘，
      // 上报会写成误导性的百分比，跳过而不是拿章内比例顶替。
      if (kDebugMode) {
        readerDebugLog('ProgressSync SKIP: book progress unknown');
      }
      return;
    }

    // 节流判定：未跨过最小间隔且位置变化不显著时不上报
    final now = DateTime.now();
    final lastAt = _lastServerSyncAt;
    final movedEnough =
        snapshot.chapterId != _lastSyncedChapterId ||
        (snapshot.charOffset - (_lastSyncedCharOffset ?? -1)).abs() >= 64 ||
        (bookProgress - (_lastSyncedProgress ?? -1)).abs() >= 0.002;
    if (!force &&
        (now.difference(lastAt ?? DateTime.fromMillisecondsSinceEpoch(0)) <
                ReaderViewPageMixin._serverSyncMinInterval ||
            !movedEnough)) {
      return;
    }
    // 先占位以保持节流对并发调用的去重能力；上报失败时整组回退，
    // 否则一次失败会静默阻塞后续最小间隔内的同一位置重试。
    // 远端网络失败已在同步服务内转为离线入队，走到这里的只剩
    // 入队本身失败或 Error。
    final previousSyncAt = _lastServerSyncAt;
    final previousProgress = _lastSyncedProgress;
    final previousChapterId = _lastSyncedChapterId;
    final previousCharOffset = _lastSyncedCharOffset;
    _lastServerSyncAt = now;
    _lastSyncedProgress = bookProgress;
    _lastSyncedChapterId = snapshot.chapterId;
    _lastSyncedCharOffset = snapshot.charOffset;
    try {
      await ref
          .read(readerProgressSyncServiceProvider)
          .sync(
            itemId: itemId,
            charOffset: snapshot.charOffset,
            progressPercent: bookProgress,
            readingMode: snapshot.mode,
            chapterId: snapshot.chapterId,
            manifestVersion: snapshot.manifestVersion,
            clientUpdatedAt: snapshot.updatedAt,
          );
    } catch (error) {
      // 只有仍代表当前状态的调用才有权回退节流戳：generation 已被新
      // 上报推进的过期调用回退，会抹掉新调用刚占位的时间，最小间隔失效。
      if (generation == null || generation == syncProgressGeneration) {
        _lastServerSyncAt = previousSyncAt;
        _lastSyncedProgress = previousProgress;
        _lastSyncedChapterId = previousChapterId;
        _lastSyncedCharOffset = previousCharOffset;
      }
      if (error is Exception) {
        // 远端失败已在同步服务内离线入队；走到这里说明连入队也失败，
        // 本地进度已落盘。记日志而不是把异常抛给无人 await 的调用点。
        if (kDebugMode) {
          readerDebugLog('ProgressSync FAILED: $error');
        }
        return;
      }
      rethrow;
    }
  }

  /// 同步保存进度到本地（不阻塞、不依赖 mounted 状态）。
  void syncProgressSync() {
    if (restore.shouldSuppressWrites) return;
    final snapshot = buildProgressSnapshot();
    if (snapshot == null) return;
    if (kDebugMode) {
      readerDebugLog(
        'ProgressSyncSync: chapter=${snapshot.chapterId}, '
        'progress=${snapshot.bookProgress}, offset=${snapshot.charOffset}',
      );
    }
    progressSaveCoordinator.schedule(snapshot);
    noteOwnProgressSave(snapshot);
    unawaited(progressSaveCoordinator.flush());
  }
}

/// 「返回原进度」浮动控件的显示与隐藏。
extension ReaderViewPageMixinReturn on ReaderViewPageMixin {
  /// 显示"返回原进度"浮动控件。
  void showReturnToProgressSnackBar() {
    if (!mounted) return;
    // 两个控件共用同一条底部轨道，后者覆盖前者而不是叠放。
    hideProgressJumpCue();
    returnControlTimer?.cancel();
    _updateState(() => showReturnControl = true);

    returnControlTimer = Timer(const Duration(seconds: 3), () {
      hideReturnControl();
    });
  }

  /// 隐藏"返回原进度"控件。
  void hideReturnControl() {
    if (!mounted) return;
    if (showReturnControl) {
      _updateState(() => showReturnControl = false);
    }
  }
}
