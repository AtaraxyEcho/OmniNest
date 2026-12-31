import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_favorite_provider.dart';
import 'package:omninest/features/reader/application/reader_notes_exporter.dart';
import 'package:omninest/features/reader/presentation/pages/reader_metadata_edit_page.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_colors.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_actions.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_chapter_section.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_comic_section.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_top_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_cover_image.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_header.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';

part 'book_detail_space_components.dart';

/// 书籍详情页（原型 BookDetail 的移动壳层形态）。
///
/// 结构：书封身份 → 动作排（整行主按钮 + 书架胶囊 + 心形 + 更多）→ 阅读进度
/// → 关于本书 → 信息格 → 笔记 → 系列卷 → 目录折叠 → 相关推荐。
class BookDetailSpace extends ConsumerStatefulWidget {
  const BookDetailSpace({
    required this.itemId,
    required this.onReadChapter,
    required this.onToggleBookshelf,
    required this.bookshelfBusy,
    required this.bookshelfAdded,
    required this.onBack,
    required this.onOpenMore,
    this.comicManifest,
    this.comicParseProgress,
    this.onRetryComicSource,
    this.onDeleteComicSource,
    this.onReadOverride,
    this.onStartFromBeginning,
    this.hasProgressOverride,
    super.key,
  });

  final String itemId;

  /// 打开指定章节（resume=true 走续读恢复）。
  final void Function(String chapterId, {required bool resume, int? charOffset})
  onReadChapter;

  final Future<void> Function() onToggleBookshelf;
  final bool bookshelfBusy;

  /// 当前是否已在书架（决定书架胶囊激活态）。
  final bool bookshelfAdded;

  final VoidCallback onBack;

  /// 打开「更多」面板（动作排在原型里归详情页所有，面板仍由页面承载）。
  final VoidCallback onOpenMore;

  /// 漫画复用本书籍空间：清单由宿主监听并调和，目录与来源仍保留完整能力。
  final ComicManifest? comicManifest;
  final int? comicParseProgress;
  final Future<bool> Function(ComicSource source)? onRetryComicSource;
  final Future<bool> Function(ComicSource source)? onDeleteComicSource;

  /// PDF/漫画没有文本章节，直接进入对应阅读路由。
  final VoidCallback? onReadOverride;

  /// PDF/漫画从头阅读覆写回调（文本书默认跳首章 resume=false）。
  final VoidCallback? onStartFromBeginning;
  final bool? hasProgressOverride;

  @override
  ConsumerState<BookDetailSpace> createState() => _BookDetailSpaceState();
}

class _BookDetailSpaceState extends ConsumerState<BookDetailSpace> {
  /// 追踪顶栏插值区间内的最大滚动偏移，超过后不再重复通知，避免滚深后无谓重绘。
  static const double _maxTrackedOffset = 240;

  bool _aboutExpanded = false;
  bool _favoriteBusy = false;
  ReaderProgressSnapshot? _localSnapshot;
  final ScrollController _scrollController = ScrollController();
  final ScrollController _leftScrollController = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _leftScrollController.addListener(_onScroll);
    _resolveResumeChapter();
  }

  @override
  void didUpdateWidget(covariant BookDetailSpace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) {
      _scrollOffset.value = 0.0;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _leftScrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _leftScrollController.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  void _onScroll() {
    final rightOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final leftOffset =
        _leftScrollController.hasClients ? _leftScrollController.offset : 0.0;
    final next = math
        .max(rightOffset, leftOffset)
        .clamp(0.0, _maxTrackedOffset);
    if ((next - _scrollOffset.value).abs() > 0.5) {
      _scrollOffset.value = next;
    }
  }

  Future<void> _resolveResumeChapter() async {
    if (!ReaderLocalProgress.isInitialized) {
      return;
    }
    final snapshot = ReaderProgressSnapshot.fromLocal(
      await ReaderLocalProgress.loadLatest(widget.itemId),
    );
    if (!mounted) {
      return;
    }
    setState(() => _localSnapshot = snapshot);
  }

  /// 开始/继续阅读：与桌面详情同源，先取服务端清单，再取本地与服务端进度里
  /// 较新的一份定位章节。清单为空（仍在解析或解析失败）时不发起跳转。
  void _startReading(
    List<ReaderChapter> chapters,
    ReaderProgress? serverProgress,
  ) {
    final snapshot = ReaderProgressSnapshot.latest(
      _localSnapshot,
      ReaderProgressSnapshot.fromServer(serverProgress),
    );
    final chapter = ReaderProgressSnapshot.resolveChapter(chapters, snapshot);
    if (chapter == null) {
      return;
    }
    widget.onReadChapter(
      chapter.id,
      resume: snapshot?.hasReadableProgress ?? false,
    );
  }

  Future<void> _toggleFavorite(ReaderItem item) async {
    final fileNodeId = item.fileNodeId;
    if (_favoriteBusy || fileNodeId == null || fileNodeId.isEmpty) {
      return;
    }
    setState(() => _favoriteBusy = true);
    final l10n = AppLocalizations.of(context);
    final next =
        !(ref.read(readerItemFavoriteProvider(item.id)).asData?.value ?? false);
    try {
      await setReaderItemFavorited(
        ref,
        itemId: item.id,
        fileNodeId: fileNodeId,
        favorited: next,
      );
    } on Object catch (error) {
      if (mounted) {
        showReaderSnackBar(
          context,
          describeUserFacingError(error, l10n: l10n).displayMessage,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _favoriteBusy = false);
      }
    }
  }

  /// 章节清单来源：详情响应不含章节（后端不存目录），此前只读 `detail.chapters`
  /// 时清单恒空，"开始阅读"因此静默无响应、目录整块消失。
  static List<ReaderChapter> _chaptersOf(AsyncValue<ParsedBook> bookAsync) {
    final parsed = bookAsync.asData?.value.chapters;
    if (parsed == null) {
      return const <ReaderChapter>[];
    }
    return parsed
        .asMap()
        .entries
        .map((entry) => ReaderChapter.fromParsed(entry.key, entry.value))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(readerItemDetailProvider(widget.itemId));
    // 详情刷新（含「标记已读/未读」后）后本地快照要跟着重取，否则进度卡停在旧值。
    ref.listen(readerItemDetailProvider(widget.itemId), (previous, next) {
      if (next.hasValue) {
        unawaited(_resolveResumeChapter());
      }
    });
    Widget wrapFallback(Widget child) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: ReaderDetailHeader(
              title: AppLocalizations.of(context).bookDetailHeader,
              onBack: widget.onBack,
            ),
          ),
          Expanded(child: child),
        ],
      );
    }

    return detailAsync.when(
      loading:
          () => wrapFallback(
            const Padding(
              padding: EdgeInsets.all(20),
              child: MobileSkeletonBlock(height: 320),
            ),
          ),
      error:
          (error, _) => wrapFallback(
            AppErrorView(
              message: errorReason(error, AppLocalizations.of(context)),
              onRetry:
                  () => ref.invalidate(readerItemDetailProvider(widget.itemId)),
            ),
          ),
      data: (detail) {
        final item = detail.item;
        final progress = ReaderProgressSnapshot.displayBookProgress(
          local: _localSnapshot,
          server: ReaderProgressSnapshot.fromServer(detail.progress),
          itemProgress: item.progressPercent,
        );
        final snapshot = ReaderProgressSnapshot.latest(
          _localSnapshot,
          ReaderProgressSnapshot.fromServer(detail.progress),
        );
        final isComic = item.isComic;
        final isPdf = item.itemType.toUpperCase() == 'PDF';
        final isCompleted = isReaderProgressCompleted(progress);
        final canEditMetadata = ref.watch(mediaWriteCapabilityProvider);
        final viewport = MediaQuery.sizeOf(context);
        final landscape = viewport.width > viewport.height;
        final tablet = ResponsiveBreakpoints.isTabletViewport(viewport);
        final tabletLandscape = tablet && landscape;
        final phoneLandscape = !tablet && landscape;
        final bookAsync =
            isComic || isPdf
                ? const AsyncData<ParsedBook>(ParsedBook(chapters: []))
                : ref.watch(parsedBookProvider(widget.itemId));
        final chapters = _chaptersOf(bookAsync);
        final manifest = widget.comicManifest;
        final centerItems =
            ref.watch(readerCenterControllerProvider).asData?.value.items ??
            const <ReaderItem>[];
        final bookshelfItems =
            ref.watch(readerBookshelfControllerProvider).asData?.value.items ??
            const <ReaderItem>[];
        final pool = <String, ReaderItem>{
          for (final candidate in <ReaderItem>[
            ...centerItems,
            ...bookshelfItems,
          ])
            candidate.id: candidate,
        };
        final seriesName = item.seriesName?.trim();
        final seriesMap = <String, ReaderItem>{...pool, item.id: item};
        final seriesItems =
            seriesName == null || seriesName.isEmpty
                ? const <ReaderItem>[]
                : (seriesMap.values
                    .where((volume) => volume.seriesName?.trim() == seriesName)
                    .toList()
                  ..sort((a, b) {
                    final aVolume = a.volumeNumber;
                    final bVolume = b.volumeNumber;
                    if (aVolume == null && bVolume != null) return 1;
                    if (aVolume != null && bVolume == null) return -1;
                    return (aVolume ?? 0).compareTo(bVolume ?? 0);
                  }));
        final related = _relatedItems(item, pool.values);
        final favorited =
            ref.watch(readerItemFavoriteProvider(item.id)).asData?.value ??
            false;
        final comicPageCount = manifest?.pages.length;
        final pageCount =
            isComic
                ? comicPageCount
                : chapters
                    .map((chapter) => chapter.pageCount ?? 0)
                    .fold<int>(0, (sum, value) => sum + value);

        final identity = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: _BookIdentity(
            item: item,
            chapterCount: chapters.length,
            comicPageCount: comicPageCount,
            pageCount: pageCount,
            volumeCount: seriesItems.length,
            readingDirection: manifest?.readingDirection,
            progress: progress,
            isCompleted: isCompleted,
            centeredHero: !tablet,
            compactLandscape: phoneLandscape,
            tabletLandscape: tabletLandscape,
          ),
        );
        final readingStarted = widget.hasProgressOverride ?? progress > 0;
        // 已读完时主按钮语义为「重读」，必须从头开启而非按 resume=true 落回末页。
        final VoidCallback? primaryReadAction =
            isCompleted
                ? (widget.onStartFromBeginning ??
                    (chapters.isEmpty
                        ? widget.onReadOverride
                        : () => widget.onReadChapter(
                          chapters.first.id,
                          resume: false,
                        )))
                : (widget.onReadOverride ??
                    (chapters.isEmpty
                        ? null
                        : () => _startReading(chapters, detail.progress)));
        final actions = BookDetailActionsBar(
          primaryLabel: _primaryLabel(
            item: item,
            readingStarted: readingStarted,
            isCompleted: isCompleted,
            pageId: detail.progress?.pageId,
          ),
          onRead: primaryReadAction,
          bookshelfAdded: widget.bookshelfAdded,
          bookshelfBusy: widget.bookshelfBusy,
          onToggleBookshelf: () => unawaited(widget.onToggleBookshelf()),
          favorited: favorited,
          favoriteBusy: _favoriteBusy,
          onToggleFavorite: () => unawaited(_toggleFavorite(item)),
          onMore: widget.onOpenMore,
        );
        final parsingStatus =
            isComic && item.isParsing
                ? Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).readerComicParsingMessage,
                        style: TextStyle(
                          color: context.env.inkMuted,
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        minHeight: 2,
                        value:
                            widget.comicParseProgress?.clamp(0, 100) == null
                                ? null
                                : widget.comicParseProgress! / 100,
                        color: context.env.accentInk,
                        backgroundColor: context.env.line13,
                      ),
                    ],
                  ),
                )
                : const SizedBox.shrink();
        final progressBlock =
            progress > 0
                ? _BookProgress(
                  percent: progress,
                  positionLabel: _positionLabel(
                    item: item,
                    snapshot: snapshot,
                    chapters: chapters,
                    pageId: detail.progress?.pageId,
                  ),
                )
                : const SizedBox.shrink();
        final description = item.description?.trim() ?? '';
        final aboutBlock =
            description.isEmpty
                ? const SizedBox.shrink()
                : _BookAbout(
                  description: description,
                  tags: item.genres ?? const <String>[],
                  expanded: _aboutExpanded,
                  tabletEditorial: tablet,
                  onToggle:
                      () => setState(() => _aboutExpanded = !_aboutExpanded),
                );
        final factsBlock = _BookFactsGrid(
          item: item,
          pageCount: pageCount,
          progress: progress,
          isCompleted: isCompleted,
          tabletVerticalCard: tablet,
        );
        final notesBlock =
            isComic
                ? const SizedBox.shrink()
                : _BookNotesPreview(
                  itemId: widget.itemId,
                  item: item,
                  chapters: chapters,
                  tabletCard: tablet,
                  onJump:
                      (chapterId, charOffset) => widget.onReadChapter(
                        chapterId,
                        resume: false,
                        charOffset: charOffset,
                      ),
                );
        final seriesBlock =
            seriesItems.length > 1
                ? _ComicSeriesVolumes(items: seriesItems, currentId: item.id)
                : const SizedBox.shrink();
        final catalogBlock =
            isComic &&
                    manifest != null &&
                    (manifest.catalog.isNotEmpty || manifest.pages.isNotEmpty)
                ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (manifest.pages.isNotEmpty)
                      BookDetailComicPageStrip(
                        manifest: manifest,
                        currentPageId: detail.progress?.pageId,
                      ),
                    if (manifest.sources.isNotEmpty)
                      BookDetailComicSources(
                        sources: manifest.sources,
                        onRetry: widget.onRetryComicSource,
                        onDelete: widget.onDeleteComicSource,
                      ),
                    if (manifest.catalog.isNotEmpty)
                      BookDetailComicCatalog(
                        manifest: manifest,
                        currentPageId: detail.progress?.pageId,
                        eyebrow: _catalogEyebrow(item),
                        heading:
                            isComic
                                ? AppLocalizations.of(
                                  context,
                                ).readerDetailPlates
                                : AppLocalizations.of(
                                  context,
                                ).bookDetailChapters,
                      ),
                  ],
                )
                : const SizedBox.shrink();
        final chaptersBlock =
            isComic || isPdf
                ? const SizedBox.shrink()
                : BookDetailChapterSection(
                  bookAsync: bookAsync,
                  chapters: chapters,
                  progress: progress,
                  nowChapterId: snapshot?.chapterId,
                  onRetry:
                      () => ref.invalidate(parsedBookProvider(widget.itemId)),
                  onOpenChapter:
                      (chapterId) =>
                          widget.onReadChapter(chapterId, resume: false),
                );
        final relatedBlock = _BookRelatedRail(item: item, related: related);

        final splitLayout = tabletLandscape || phoneLandscape;
        final topBar = ValueListenableBuilder<double>(
          valueListenable: _scrollOffset,
          builder: (context, offset, _) {
            final barProgress =
                splitLayout
                    ? MobileScrolledBarChrome.ramp(offset, start: 4, end: 64)
                    : MobileScrolledBarChrome.ramp(offset, start: 12, end: 88);
            final titleProgress =
                splitLayout
                    ? MobileScrolledBarChrome.ramp(offset, start: 44, end: 116)
                    : MobileScrolledBarChrome.ramp(
                      offset,
                      start: 130,
                      end: 210,
                    );
            return BookDetailTopBar(
              title: item.title,
              solid: barProgress > 0.5,
              barProgress: barProgress,
              titleProgress: titleProgress,
              onBack: widget.onBack,
              onEdit:
                  canEditMetadata
                      ? () => showReaderMetadataSheet(context, item.id)
                      : null,
            );
          },
        );

        // 平板 Visual System v2 14B：全幅暖色书籍展示舞台 (.rd-side) +
        // 下方 1.45fr : 320px 开放双栏编辑正文 (.rd-body-grid)。
        if (tablet) {
          final safePad = MediaQuery.paddingOf(context);
          final horizPad = (viewport.width * 0.04).clamp(28.0, 52.0);
          final isWide = viewport.width >= 900;
          final coverWidth = isWide ? 204.0 : 168.0;
          final coverHeight = coverWidth * 1.5;
          final tokens = TabletV2Tokens.of(context);
          final l10n = AppLocalizations.of(context);
          final statusText =
              isCompleted || progress >= 0.90
                  ? l10n.readerStatsCompleted
                  : progress > 0
                  ? l10n.readerStatsInProgress
                  : l10n.desktopFilterUnread;
          final kindText =
              isComic
                  ? (item.readerType == 'MANGA'
                      ? l10n.desktopBookTypeManga
                      : l10n.desktopBookTypeComic)
                  : l10n.desktopBookTypeBook;
          final tabletActions = BookDetailActionsBar(
            primaryLabel: _primaryLabel(
              item: item,
              readingStarted: readingStarted,
              isCompleted: isCompleted,
              pageId: detail.progress?.pageId,
            ),
            onRead: primaryReadAction,
            bookshelfAdded: widget.bookshelfAdded,
            bookshelfBusy: widget.bookshelfBusy,
            onToggleBookshelf: () => unawaited(widget.onToggleBookshelf()),
            favorited: favorited,
            favoriteBusy: _favoriteBusy,
            onToggleFavorite: () => unawaited(_toggleFavorite(item)),
            onMore: widget.onOpenMore,
            inlineTablet: true,
          );
          final tabletProgress =
              progress > 0
                  ? _BookProgress(
                    percent: progress,
                    positionLabel: _positionLabel(
                      item: item,
                      snapshot: snapshot,
                      chapters: chapters,
                      pageId: detail.progress?.pageId,
                    ),
                    borderlessTablet: true,
                  )
                  : const SizedBox.shrink();
          return Stack(
            children: [
              CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: Container(
                      decoration: BoxDecoration(
                        color:
                            tokens.isLight
                                ? TabletV2Tokens.photoWindowInk.withValues(
                                  alpha: 0.78,
                                )
                                : TabletV2Tokens.photoWindowInk.withValues(
                                  alpha: 0.02,
                                ),
                        border: Border(bottom: BorderSide(color: tokens.line)),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: _BookDetailAmbientBackdrop(item: item),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              horizPad + safePad.left,
                              safePad.top + 86,
                              horizPad + safePad.right,
                              40,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1120,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            const BorderRadius.horizontal(
                                              left: Radius.circular(3),
                                              right: Radius.circular(10),
                                            ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: context.env.readerCoverSpine,
                                            offset: const Offset(-5, 0),
                                          ),
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.38,
                                            ),
                                            blurRadius: 32,
                                            offset: const Offset(0, 24),
                                          ),
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.20,
                                            ),
                                            blurRadius: 10,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius:
                                            const BorderRadius.horizontal(
                                              left: Radius.circular(3),
                                              right: Radius.circular(10),
                                            ),
                                        child: SizedBox(
                                          width: coverWidth,
                                          height: coverHeight,
                                          child: ReaderBookCover(
                                            item: item,
                                            size: ReaderCoverSize.large,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: isWide ? 44 : 28),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '$kindText · $statusText'
                                                .toUpperCase(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  AppTypography.labelMicro,
                                              letterSpacing: 1.5,
                                              fontWeight: FontWeight.w700,
                                              color: tokens.accText,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            item.title,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily:
                                                  AppTypography.serifFamily,
                                              fontFamilyFallback:
                                                  AppTypography
                                                      .serifFamilyFallback,
                                              fontSize:
                                                  isWide
                                                      ? AppTypography
                                                          .displayLarge
                                                      : AppTypography
                                                          .displaySmall,
                                              height: 1.02,
                                              fontWeight: FontWeight.w400,
                                              color: tokens.panelInk,
                                            ),
                                          ),
                                          if (item.authorName != null &&
                                              item.authorName!.isNotEmpty)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 8,
                                              ),
                                              child: Text(
                                                item.authorName!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize:
                                                      AppTypography
                                                          .loginTabletInput,
                                                  color: tokens.panelMuted,
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 16),
                                          _BookChips(
                                            item: item,
                                            chapterCount: chapters.length,
                                            comicPageCount: comicPageCount,
                                            pageCount: pageCount,
                                            volumeCount: seriesItems.length,
                                            readingDirection:
                                                manifest?.readingDirection,
                                            progress: progress,
                                            isCompleted: isCompleted,
                                            centered: false,
                                          ),
                                          const SizedBox(height: 22),
                                          tabletActions,
                                          parsingStatus,
                                          tabletProgress,
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      horizPad + safePad.left,
                      36,
                      horizPad + safePad.right,
                      56 + safePad.bottom,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (isWide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 145,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          aboutBlock,
                                          seriesBlock,
                                          chaptersBlock,
                                          catalogBlock,
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 44),
                                    SizedBox(
                                      width: 320,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          factsBlock,
                                          const SizedBox(height: 20),
                                          notesBlock,
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                aboutBlock,
                                factsBlock,
                                seriesBlock,
                                chaptersBlock,
                                catalogBlock,
                                notesBlock,
                              ],
                              const SizedBox(height: 28),
                              relatedBlock,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(top: 0, left: 0, right: 0, child: topBar),
            ],
          );
        }

        if (splitLayout) {
          final sidebarWidth = (viewport.width * 0.30).clamp(200.0, 240.0);
          final rightChildren = <Widget>[
            aboutBlock,
            factsBlock,
            seriesBlock,
            chaptersBlock,
            catalogBlock,
            notesBlock,
            relatedBlock,
          ];
          final safePad = MediaQuery.paddingOf(context);
          final topClearance = safePad.top + 68;
          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 440,
                child: _BookDetailAmbientBackdrop(item: item),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: sidebarWidth + 14.0 + safePad.left,
                    child: SingleChildScrollView(
                      controller: _leftScrollController,
                      padding: EdgeInsets.fromLTRB(
                        14.0 + safePad.left,
                        topClearance,
                        12,
                        24 + safePad.bottom,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          identity,
                          const SizedBox(height: 18),
                          actions,
                          parsingStatus,
                          progressBlock,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: CustomScrollView(
                      controller: _scrollController,
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            4,
                            topClearance,
                            14.0 + safePad.right,
                            36 + safePad.bottom,
                          ),
                          sliver: SliverList(
                            delegate: SliverChildListDelegate(rightChildren),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(top: 0, left: 0, right: 0, child: topBar),
            ],
          );
        }

        final portraitSafe = MediaQuery.paddingOf(context);
        return Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 440,
              child: _BookDetailAmbientBackdrop(item: item),
            ),
            CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    20.0 + portraitSafe.left,
                    portraitSafe.top + 68,
                    20.0 + portraitSafe.right,
                    30 + portraitSafe.bottom,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      identity,
                      const SizedBox(height: 20),
                      actions,
                      parsingStatus,
                      progressBlock,
                      aboutBlock,
                      factsBlock,
                      notesBlock,
                      seriesBlock,
                      chaptersBlock,
                      catalogBlock,
                      relatedBlock,
                    ]),
                  ),
                ),
              ],
            ),
            Positioned(top: 0, left: 0, right: 0, child: topBar),
          ],
        );
      },
    );
  }

  String _primaryLabel({
    required ReaderItem item,
    required bool readingStarted,
    required bool isCompleted,
    required String? pageId,
  }) {
    final l10n = AppLocalizations.of(context);
    final base =
        isCompleted
            ? l10n.readerDetailReadAgain
            : readingStarted
            ? l10n.bookDetailContinue
            : l10n.bookDetailStart;
    if (!item.isComic || !readingStarted || isCompleted) {
      return base;
    }
    // 漫画进行中追加卷号与页码，读者在主按钮上就能看到续读落点。
    final pageIndex = _currentPageNumber(pageId);
    final volume = item.volumeNumber;
    final suffix = <String>[
      if (volume != null) l10n.readerDetailVolumeChip(volume),
      if (pageIndex != null) l10n.readerDetailPageChip(pageIndex),
    ].join(' · ');
    return suffix.isEmpty ? base : '$base · $suffix';
  }

  int? _currentPageNumber(String? pageId) {
    final pages = widget.comicManifest?.pages;
    if (pages == null || pageId == null || pageId.isEmpty) {
      return null;
    }
    final index = pages.indexWhere((page) => page.id == pageId);
    return index < 0 ? null : index + 1;
  }

  String _positionLabel({
    required ReaderItem item,
    required ReaderProgressSnapshot? snapshot,
    required List<ReaderChapter> chapters,
    required String? pageId,
  }) {
    final l10n = AppLocalizations.of(context);
    if (item.isComic) {
      final page = _currentPageNumber(pageId);
      final volume = item.volumeNumber;
      return <String>[
        if (volume != null) l10n.readerDetailVolumeChip(volume),
        if (page != null) l10n.readerDetailPageChip(page),
      ].join(' · ');
    }
    final chapterId = snapshot?.chapterId;
    if (chapterId == null || chapterId.isEmpty) {
      return '';
    }
    final index = chapters.indexWhere((chapter) => chapter.id == chapterId);
    return index < 0 ? '' : l10n.readerDetailChapterNumber(index + 1);
  }

  String _catalogEyebrow(ReaderItem item) {
    final l10n = AppLocalizations.of(context);
    final volume = item.volumeNumber;
    final hasSeries = item.seriesName?.trim().isNotEmpty == true;
    if (volume != null && hasSeries) {
      return l10n.readerDetailVolumeContents(volume);
    }
    return l10n.readerDetailPlates;
  }

  /// 同系列或同作者的其它书；原型在有系列时按「系列与作者」取，否则只按作者。
  List<ReaderItem> _relatedItems(ReaderItem item, Iterable<ReaderItem> pool) {
    final series = item.seriesName?.trim();
    final author = item.authorName?.trim();
    final hasSeries = series != null && series.isNotEmpty;
    final hasAuthor = author != null && author.isNotEmpty;
    if (!hasSeries && !hasAuthor) {
      return const <ReaderItem>[];
    }
    final result = <ReaderItem>[];
    for (final other in pool) {
      if (other.id == item.id) {
        continue;
      }
      final sameSeries = hasSeries && other.seriesName?.trim() == series;
      final sameAuthor = hasAuthor && other.authorName?.trim() == author;
      if (hasSeries ? (sameSeries || sameAuthor) : sameAuthor) {
        result.add(other);
      }
    }
    return result;
  }
}

/// 漫画系列卷（原型 `.rd-block.rd-vols`）：系列名 + 卷卡横排。
class _ComicSeriesVolumes extends StatelessWidget {
  const _ComicSeriesVolumes({required this.items, required this.currentId});

  final List<ReaderItem> items;
  final String currentId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.readerLabelSeries.toUpperCase(),
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items.first.seriesName ?? l10n.readerLabelSeries,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: env.ink,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.sectionHeadingLarge,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                l10n.readerSeriesVolumeCount(items.length),
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final progress = normalizeReaderProgressPercent(
                  item.progressPercent,
                );
                final status =
                    progress >= 90
                        ? l10n.readerStatsCompleted
                        : progress > 0
                        ? '${progress.round()}%'
                        : l10n.desktopFilterUnread;
                final isCurrent = item.id == currentId;
                return Semantics(
                  label: '${item.title}, $status',
                  button: true,
                  child: InkWell(
                    onTap: () => context.push('/reader/items/${item.id}'),
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 84,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isCurrent ? env.accentInk : env.line13,
                                  width: isCurrent ? 2 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: ReaderBookCover(
                                  item: item,
                                  size: ReaderCoverSize.small,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.volumeNumber == null
                                ? item.title
                                : l10n.readerDetailVolumeChip(
                                  item.volumeNumber!,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.labelSmall,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.inkMuted,
                              fontSize: AppTypography.labelMicro,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 相关推荐（原型 `.rd-block.rd-rel`）：同系列或同作者的其它书横排。
class _BookRelatedRail extends StatelessWidget {
  const _BookRelatedRail({required this.item, required this.related});

  final ReaderItem item;
  final List<ReaderItem> related;

  @override
  Widget build(BuildContext context) {
    if (related.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final seriesName = item.seriesName?.trim();
    final hasSeries = seriesName != null && seriesName.isNotEmpty;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  (hasSeries
                          ? l10n.readerDetailRelatedSameSeries
                          : l10n.readerDetailRelatedSameAuthor)
                      .toUpperCase(),
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              if (hasSeries)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: env.accentInk,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                  ),
                  onPressed:
                      () => context.push(
                        '/reader/series/${Uri.encodeComponent(encodeReaderSeriesKey(seriesName))}',
                      ),
                  child: Text(
                    isZh ? '查看完整系列 ›' : 'View series ›',
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            l10n.readerDetailYouMayAlsoLike,
            style: TextStyle(
              color: env.ink,
              fontFamily: AppTypography.serifFamily,
              fontFamilyFallback: AppTypography.serifFamilyFallback,
              fontSize: AppTypography.sectionHeadingLarge,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: related.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final other = related[index];
                final volume = other.volumeNumber;
                final author = other.authorName?.trim();
                final meta = <String>[
                  if (volume != null) l10n.readerDetailVolumeChip(volume),
                  if (author != null && author.isNotEmpty) author,
                ].join(' · ');
                return SizedBox(
                  width: 104,
                  child: MobilePressable(
                    semanticLabel: other.title,
                    onTap: () => context.push('/reader/items/${other.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: ReaderBookCover(
                              item: other,
                              size: ReaderCoverSize.small,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          other.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: env.ink,
                            fontSize: AppTypography.labelSmall,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (meta.isNotEmpty)
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.inkMuted,
                              fontSize: AppTypography.labelMicro,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
