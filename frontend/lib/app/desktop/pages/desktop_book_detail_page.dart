import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_comic.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_sections.dart';
import 'package:omninest/app/desktop/pages/desktop_book_related_rail.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_collection_dialogs.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 桌面阅读详情页（完整区分漫画 `COMIC`/`MANGA`、PDF 与文本书籍）。
///
/// 漫画走 `comicManifestMonitorProvider` 展示解析状态、真实分镜画页预览、
/// 层级目录树与来源管理；文本书籍走 `parsedBookProvider` 展示目录、可跳转笔记与活动。
class DesktopBookDetailPage extends ConsumerStatefulWidget {
  const DesktopBookDetailPage({required this.itemId, super.key});

  final String itemId;

  @override
  ConsumerState<DesktopBookDetailPage> createState() =>
      _DesktopBookDetailPageState();
}

class _DesktopBookDetailPageState extends ConsumerState<DesktopBookDetailPage> {
  String? _lastSyncedAmbientKey;
  int _selectedTab = 0;
  Timer? _comicReconcileTimer;
  bool _comicReconcileScheduled = false;

  @override
  void didUpdateWidget(covariant DesktopBookDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId != widget.itemId) {
      _lastSyncedAmbientKey = null;
      _selectedTab = 0;
      _comicReconcileTimer?.cancel();
      _comicReconcileScheduled = false;
    }
  }

  @override
  void dispose() {
    _comicReconcileTimer?.cancel();
    super.dispose();
  }

  void _scheduleComicReconcile(String itemId) {
    if (_comicReconcileScheduled) return;
    _comicReconcileScheduled = true;
    _comicReconcileTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      ref.invalidate(readerItemDetailProvider(itemId));
    });
  }

  void _syncAmbientBook(ReaderItem item) {
    final coverUrl = item.coverUrl?.trim();
    final effectiveCover =
        (coverUrl != null && coverUrl.isNotEmpty) ? coverUrl : null;
    final key = '${item.id}|${effectiveCover ?? ''}';
    if (_lastSyncedAmbientKey == key) {
      return;
    }
    _lastSyncedAmbientKey = key;
    final fallbackTone = DesktopPalette.bookToneFor(item.id).tone;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(desktopAmbientHintProvider.notifier)
          .rememberReaderBook(effectiveCover, fallbackTone);
    });
  }

  Future<void> _retryComicSource(String itemId, ComicSource source) async {
    final l10n = AppLocalizations.of(context);
    try {
      final ok = await ref
          .read(readerComicServiceProvider)
          .retrySource(itemId, source.id);
      if (!mounted) return;
      if (ok) {
        ref.invalidate(comicManifestMonitorProvider(itemId));
        showDesktopToast(
          context,
          l10n.desktopBookReparsed,
          kind: DesktopToastKind.success,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    }
  }

  Future<void> _deleteComicSource(String itemId, ComicSource source) async {
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(readerComicServiceProvider)
          .deleteSource(itemId, source.id);
      if (!mounted) return;
      ref.invalidate(comicManifestMonitorProvider(itemId));
      ref.invalidate(readerItemDetailProvider(itemId));
      showDesktopToast(
        context,
        l10n.desktopBookRemoved,
        kind: DesktopToastKind.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final itemId = widget.itemId;
    final detail = ref.watch(readerItemDetailProvider(itemId));
    final canManageSources = ref.watch(mediaWriteCapabilityProvider);
    final pageMaxWidth = DesktopMetrics.bookDetailMaxWidthFor(
      MediaQuery.sizeOf(context).width,
    );

    return detail.when(
      loading:
          () => SingleChildScrollView(
            child: DesktopPage(
              maxWidth: pageMaxWidth,
              topPadding: DesktopMetrics.pageTopPaddingCompact,
              staggerChildren: false,
              children: const [
                SizedBox(height: 6),
                DesktopSkeletonBox(
                  height: 310,
                  radius: DesktopMetrics.radiusHero,
                  index: 0,
                ),
                SizedBox(height: 22),
                DesktopSkeletonBox(height: 82, radius: 18, index: 1),
                SizedBox(height: 22),
                DesktopSkeletonBox(
                  width: 300,
                  height: 38,
                  radius: 10,
                  index: 2,
                ),
                SizedBox(height: 20),
                DesktopSkeletonRows(count: 5, avatar: false),
              ],
            ),
          ),
      error:
          (error, _) => DesktopErrorView(
            message: failureToast(l10n, l10n.readerChapterLoadFailed, error),
            onBack: () => exitDetailRoute(context, fallbackRoute: '/reader'),
            onRetry: () => ref.invalidate(readerItemDetailProvider(itemId)),
          ),
      data: (value) {
        final item = value.item;
        _syncAmbientBook(item);
        final isComic = item.isComic;
        final isPdf = item.itemType.toUpperCase() == 'PDF';
        final progress = value.progress;
        final percent = normalizeReaderProgressPercent(
          progress?.progressPercent ?? item.progressPercent,
        );

        // 仅文本书籍拉取 `/text/manifest`；漫画改走 `comicManifestMonitorProvider`，
        // 彻底避免把漫画误按纯文本电子书解析导致章节与画页恒为空。
        final bookAsync =
            isComic || isPdf ? null : ref.watch(parsedBookProvider(itemId));
        final comicMonitorAsync =
            isComic ? ref.watch(comicManifestMonitorProvider(itemId)) : null;
        final comicManifest = comicMonitorAsync?.asData?.value.manifest;
        final comicError =
            comicMonitorAsync?.hasError == true ||
            (comicManifest == null &&
                comicMonitorAsync?.asData?.value.refreshError != null);
        final comicLoading = isComic && comicManifest == null && !comicError;

        if (isComic && comicManifest != null && item.isParsing) {
          final terminal =
              comicManifest.importStatus != ReaderImportStatus.pending &&
              comicManifest.importStatus != ReaderImportStatus.parsing;
          if (terminal) {
            _scheduleComicReconcile(itemId);
          }
        }

        final parsed = bookAsync?.asData?.value.chapters;
        final chapters =
            value.chapters.isNotEmpty
                ? value.chapters
                : <ReaderChapter>[
                  if (parsed != null)
                    for (var i = 0; i < parsed.length; i++)
                      ReaderChapter.fromParsed(i, parsed[i]),
                ];
        final chaptersLoading =
            !isComic &&
            !isPdf &&
            chapters.isEmpty &&
            (bookAsync?.isLoading ?? false);
        final chaptersError =
            !isComic &&
            !isPdf &&
            chapters.isEmpty &&
            (bookAsync?.hasError ?? false);
        final currentChapterIndex = chapters.indexWhere(
          (chapter) => chapter.id == progress?.chapterId,
        );

        final comicPages = comicManifest?.pages ?? const <ComicPage>[];
        final comicPageCount = comicPages.length;
        final currentComicPageIndex = _resolveComicPageIndex(
          comicPages,
          progress,
        );
        final currentComicPageId =
            currentComicPageIndex >= 0 &&
                    currentComicPageIndex < comicPages.length
                ? comicPages[currentComicPageIndex].id
                : progress?.pageId;
        final comicCatalogCount = _countVisibleCatalogNodes(comicManifest);
        final hasProgress = percent > 0;
        final canOpenReader =
            isComic
                ? (comicPages.isNotEmpty || comicLoading)
                : (isPdf || chapters.isNotEmpty);

        final formatLabel =
            item.isDisplayedAsComic
                ? '${item.readerType == 'MANGA' ? l10n.desktopBookTypeManga : l10n.desktopBookTypeComic} · ${item.itemType}'
                : item.itemType;
        final rawDirection = comicManifest?.readingDirection?.toUpperCase();
        final directionLabel =
            rawDirection == null || rawDirection.isEmpty
                ? null
                : (rawDirection == 'RTL'
                    ? l10n.readerComicDirectionRtl
                    : l10n.readerComicDirectionLtr);
        final progressPosition =
            isComic
                ? (comicPageCount > 0 && currentComicPageIndex >= 0
                    ? l10n.desktopComicPagePosition(
                      currentComicPageIndex + 1,
                      comicPageCount,
                    )
                    : (comicPageCount > 0
                        ? l10n.readerPageCount(comicPageCount)
                        : ''))
                : (chapters.isNotEmpty
                    ? l10n.readerChapterPosition(
                      (currentChapterIndex < 0 ? 0 : currentChapterIndex) + 1,
                      chapters.length,
                    )
                    : '');

        final primaryReadLabel =
            hasProgress
                ? (isComic && currentComicPageIndex >= 0
                    ? '${l10n.readerContinueReading} · ${l10n.readerDetailPageChip(currentComicPageIndex + 1)}'
                    : l10n.readerContinueReading)
                : l10n.readerStartReading;

        final bookTone = DesktopPalette.bookToneFor(item.id).tone;
        final heroCard = DesktopDetailHeroSurface(
          tintColor: bookTone,
          padding: const EdgeInsets.symmetric(horizontal: 38, vertical: 34),
          child: LayoutBuilder(
            builder: (context, heroConstraints) {
              final stacked = heroConstraints.maxWidth < 760;
              return Flex(
                direction: stacked ? Axis.vertical : Axis.horizontal,
                crossAxisAlignment:
                    stacked
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                children: [
                  DesktopBookTilt(child: _BookCover(item: item, large: true)),
                  SizedBox(width: stacked ? 0 : 38, height: stacked ? 24 : 0),
                  Flexible(
                    fit: FlexFit.loose,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            DesktopChip(formatLabel, solid: true),
                            if (item.volumeNumber != null)
                              DesktopChip(
                                l10n.readerDetailVolumeChip(item.volumeNumber!),
                              ),
                            if (directionLabel != null)
                              DesktopChip(directionLabel),
                            if (item.rating != null)
                              DesktopChip(
                                '★ ${item.rating!.toStringAsFixed(1)}',
                              ),
                            if (item.isCompleted || percent >= 90)
                              DesktopChip(
                                item.statusManual
                                    ? '${l10n.readerStatusCompleted} · 已锁定'
                                    : l10n.readerStatusCompleted,
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.displayXl(
                            skin.text,
                            MediaQuery.sizeOf(context).width,
                          ),
                        ),
                        if ((item.authorName ?? '').trim().isNotEmpty ||
                            (item.seriesName ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if ((item.authorName ?? '').trim().isNotEmpty)
                                Text(
                                  item.authorName!.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.medium(skin.text2),
                                ),
                              if ((item.authorName ?? '').trim().isNotEmpty &&
                                  (item.seriesName ?? '').trim().isNotEmpty)
                                Text(
                                  '·',
                                  style: DesktopType.medium(skin.text3),
                                ),
                              if ((item.seriesName ?? '').trim().isNotEmpty)
                                DesktopLink(
                                  label: item.seriesName!.trim(),
                                  icon: DesktopIcons.chevron,
                                  onPressed:
                                      () => desktopPush(
                                        context,
                                        DesktopRoutes.readerSeries(
                                          encodeReaderSeriesKey(
                                            item.seriesName!.trim(),
                                          ),
                                        ),
                                      ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 18),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: _ProgressBar(value: percent / 100),
                        ),
                        const SizedBox(height: 8),
                        _HeroDurationLine(
                          progressLabel:
                              progressPosition.isNotEmpty
                                  ? '${percent.round()}% · $progressPosition'
                                  : l10n.readerProgressPercent(percent.round()),
                          percent: percent,
                          chaptersCount:
                              isComic
                                  ? (comicCatalogCount > 0
                                      ? comicCatalogCount
                                      : (comicPageCount / 18).ceil())
                                  : chapters.length,
                          isComic: isComic,
                        ),
                        const SizedBox(height: 22),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            DesktopButton(
                              label: primaryReadLabel,
                              icon: DesktopIcons.book,
                              variant: DesktopButtonVariant.primary,
                              large: true,
                              onPressed:
                                  !canOpenReader
                                      ? null
                                      : () => _openReading(
                                        context,
                                        item,
                                        itemId,
                                        chapters,
                                        progress,
                                        resume: hasProgress,
                                      ),
                            ),
                            if (hasProgress)
                              DesktopButton(
                                label: l10n.desktopBookFromStart,
                                icon: DesktopIcons.retry,
                                variant: DesktopButtonVariant.soft,
                                large: true,
                                onPressed:
                                    !canOpenReader
                                        ? null
                                        : () => _openReading(
                                          context,
                                          item,
                                          itemId,
                                          chapters,
                                          null,
                                          resume: false,
                                        ),
                              ),
                            _DesktopBookShelfButton(item: item),
                            _DesktopBookReadToggleButton(
                              item: item,
                              isCompleted: item.isCompleted,
                              chapters: chapters,
                            ),
                            _DesktopBookCollectionButton(item: item),
                            if (item.fileNodeId != null &&
                                item.fileNodeId!.isNotEmpty)
                              _DesktopBookFavoriteButton(item: item),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );

        final localizedContentKind =
            item.isDisplayedAsComic
                ? (item.readerType.toUpperCase() == 'MANGA'
                    ? l10n.desktopBookTypeManga
                    : l10n.desktopBookTypeComic)
                : l10n.desktopBookTypeBook;
        final metaCells =
            isComic
                ? <DesktopDetailMetaCell>[
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookProgress,
                    value: '${percent.round()}%',
                    subtext: progressPosition,
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.readerDetailPlates,
                    value: comicPageCount > 0 ? '$comicPageCount' : '—',
                    subtext:
                        comicPageCount > 0
                            ? l10n.readerPageCount(comicPageCount)
                            : '',
                    onTap:
                        comicPages.isNotEmpty
                            ? () => setState(() => _selectedTab = 2)
                            : null,
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookChapters,
                    value: '$comicCatalogCount',
                    subtext:
                        comicCatalogCount > 0
                            ? l10n.readerComicCatalogCount(comicCatalogCount)
                            : '',
                    onTap: () => setState(() => _selectedTab = 1),
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.readerComicDirection,
                    value: rawDirection ?? '—',
                    subtext:
                        rawDirection == null || rawDirection.isEmpty
                            ? ''
                            : (rawDirection == 'RTL'
                                ? l10n.readerDetailDirectionRtl
                                : l10n.readerDetailDirectionLtr),
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookFormat,
                    value: item.itemType,
                    subtext:
                        comicManifest != null &&
                                comicManifest.sources.isNotEmpty
                            ? l10n.readerComicSourceCount(
                              comicManifest.sources.length,
                            )
                            : localizedContentKind,
                    onTap:
                        comicManifest != null
                            ? () => setState(() => _selectedTab = 3)
                            : null,
                  ),
                ]
                : <DesktopDetailMetaCell>[
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookProgress,
                    value: '${percent.round()}%',
                    subtext: progressPosition,
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookChapters,
                    value: '${chapters.length}',
                    subtext:
                        chapters.isNotEmpty
                            ? l10n.bookDetailChapterCount(chapters.length)
                            : '',
                    onTap:
                        chapters.isNotEmpty
                            ? () => setState(() => _selectedTab = 1)
                            : null,
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.videoRating,
                    value: item.rating?.toStringAsFixed(1) ?? '—',
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookAdded,
                    value:
                        item.createdAt == null
                            ? '—'
                            : _shortDate(item.createdAt!),
                  ),
                  DesktopDetailMetaCell(
                    eyebrow: l10n.desktopBookFormat,
                    value: item.itemType,
                    subtext: localizedContentKind,
                  ),
                ];

        return DesktopSliverPage(
          maxWidth: pageMaxWidth,
          topPadding: DesktopMetrics.pageTopPaddingCompact,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopDetailBackBar(
                    label: l10n.desktopReaderLibrary,
                    onBack:
                        () =>
                            exitDetailRoute(context, fallbackRoute: '/reader'),
                  ),
                  heroCard,
                  const SizedBox(height: 20),
                  DesktopDetailMetaStrip(cells: metaCells),
                  const SizedBox(height: 20),
                  if (isComic && comicManifest != null)
                    DesktopComicParseBanner(
                      manifest: comicManifest,
                      onOpenSources: () => setState(() => _selectedTab = 3),
                    ),
                ],
              ),
            ),
            DesktopBookDetailTabs(
              item: item,
              selectedTab: _selectedTab,
              onTabChanged: (next) => setState(() => _selectedTab = next),
              chapters: chapters,
              progress: progress,
              chaptersLoading: chaptersLoading,
              chaptersError: chaptersError,
              onRetryChapters: () => ref.invalidate(parsedBookProvider(itemId)),
              onOpenChapter:
                  (chapter) => _openReading(
                    context,
                    item,
                    itemId,
                    chapters,
                    progress,
                    resume: false,
                    chapter: chapter,
                  ),
              onJumpToOffset:
                  (chapterId, offset) => _openChapterById(
                    context,
                    itemId,
                    chapterId,
                    offset: offset,
                  ),
              comicManifest: comicManifest,
              comicLoading: comicLoading,
              comicError: comicError,
              currentComicPageId: currentComicPageId,
              onRetryComicManifest:
                  () => ref.invalidate(comicManifestMonitorProvider(itemId)),
              onOpenComicNode:
                  (node) => desktopPush(
                    context,
                    comicReaderRoute(itemId, catalogNodeId: node.id),
                  ),
              onOpenComicPage:
                  (page) => desktopPush(
                    context,
                    comicReaderRoute(itemId, pageId: page.id),
                  ),
              onRetryComicSource:
                  canManageSources
                      ? (source) => _retryComicSource(itemId, source)
                      : null,
              onDeleteComicSource:
                  canManageSources
                      ? (source) => _deleteComicSource(itemId, source)
                      : null,
            ),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopReaderSeriesVolumesRail(item: item),
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: DesktopBookRelatedRail(item: item),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  int _resolveComicPageIndex(List<ComicPage> pages, ReaderProgress? progress) {
    if (pages.isEmpty || progress == null) return -1;
    final pageId = progress.pageId;
    if (pageId != null && pageId.isNotEmpty) {
      final matched = pages.indexWhere((page) => page.id == pageId);
      if (matched >= 0) return matched;
    }
    final pageIndex = progress.pageIndex;
    if (pageIndex != null && pageIndex >= 0 && pageIndex < pages.length) {
      return pageIndex;
    }
    return -1;
  }

  int _countVisibleCatalogNodes(ComicManifest? manifest) {
    if (manifest == null || manifest.catalog.isEmpty) return 0;
    final nonRoot = manifest.catalog.where((node) => !node.isRoot).toList();
    if (nonRoot.isEmpty) return 0;
    final leaves = nonRoot.where(
      (node) => !nonRoot.any((child) => child.parentId == node.id),
    );
    return leaves.isEmpty ? nonRoot.length : leaves.length;
  }

  void _openReading(
    BuildContext context,
    ReaderItem item,
    String itemId,
    List<ReaderChapter> chapters,
    ReaderProgress? progress, {
    required bool resume,
    ReaderChapter? chapter,
  }) {
    final encodedId = Uri.encodeComponent(itemId);
    final suffix = resume ? '' : '?fromStart=1';
    if (item.isComic) {
      desktopPush(context, '${comicReaderRoute(itemId)}$suffix');
      return;
    }
    if (item.itemType.toUpperCase() == 'PDF') {
      desktopPush(context, '/reader/pdfs/$encodedId/read$suffix');
      return;
    }
    _openChapter(
      context,
      itemId,
      chapters,
      progress,
      resume: resume,
      chapter: chapter,
    );
  }

  void _openChapter(
    BuildContext context,
    String itemId,
    List<ReaderChapter> chapters,
    ReaderProgress? progress, {
    required bool resume,
    ReaderChapter? chapter,
  }) {
    if (chapters.isEmpty) return;
    final current =
        chapter ??
        chapters
            .where((entry) => entry.id == progress?.chapterId)
            .firstOrNull ??
        chapters.first;
    _openChapterById(
      context,
      itemId,
      current.id,
      offset: resume ? progress?.charOffset : null,
      explicitChapter: !resume,
    );
  }

  void _openChapterById(
    BuildContext context,
    String itemId,
    String chapterId, {
    int? offset,
    bool explicitChapter = false,
  }) {
    final query = <String, String>{};
    if (offset != null && offset > 0) {
      query['entry'] = 'offset';
      query['offset'] = '$offset';
    } else if (explicitChapter) {
      query['entry'] = 'chapter';
    }
    final suffix = query.isEmpty ? '' : '?${Uri(queryParameters: query).query}';
    desktopPush(
      context,
      '/reader/items/${Uri.encodeComponent(itemId)}/chapters/'
      '${Uri.encodeComponent(chapterId)}$suffix',
    );
  }
}

class _BookCover extends StatelessWidget {
  const _BookCover({required this.item, this.large = false});

  final ReaderItem item;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: large ? 200 : 120,
      height: large ? 300 : 180,
      child: DesktopReaderBookCover(
        itemId: item.id,
        title: item.title,
        author: item.authorName ?? '',
        coverUrl: item.coverUrl,
        isComic: item.isDisplayedAsComic,
        readerType: item.readerType,
        volumeNumber: item.volumeNumber,
        large: large,
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: skin.raise3)),
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value.clamp(0.0, 1.0),
                  child: ColoredBox(color: skin.accent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopBookShelfButton extends ConsumerStatefulWidget {
  const _DesktopBookShelfButton({required this.item});

  final ReaderItem item;

  @override
  ConsumerState<_DesktopBookShelfButton> createState() =>
      _DesktopBookShelfButtonState();
}

class _DesktopBookShelfButtonState
    extends ConsumerState<_DesktopBookShelfButton> {
  bool _busy = false;

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    try {
      final result = await ref
          .read(readerCenterControllerProvider.notifier)
          .setBookshelf(
            widget.item.id,
            onBookshelf: !widget.item.addedToBookshelf,
          );
      if (!mounted) return;
      ref.invalidate(readerItemDetailProvider(widget.item.id));
      showDesktopToast(
        context,
        result.addedToBookshelf
            ? l10n.readerAddedToBookshelf
            : l10n.readerRemovedFromBookshelf,
        kind: DesktopToastKind.success,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final added = widget.item.addedToBookshelf;
    return DesktopButton.iconOnly(
      icon: added ? DesktopIcons.bookmarkFilled : DesktopIcons.bookmark,
      variant: DesktopButtonVariant.soft,
      large: true,
      active: added,
      foregroundOverride: added ? DesktopSkin.of(context).accent : null,
      onPressed: _busy ? null : _toggle,
      tooltip:
          added ? l10n.readerRemoveFromBookshelf : l10n.readerAddToBookshelf,
    );
  }
}

String _shortDate(DateTime value) {
  final local = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

class _HeroDurationLine extends StatelessWidget {
  const _HeroDurationLine({
    required this.progressLabel,
    required this.percent,
    required this.chaptersCount,
    required this.isComic,
  });

  final String progressLabel;
  final double percent;
  final int chaptersCount;
  final bool isComic;

  String _formatMinutes(int minutes, AppLocalizations l10n) {
    if (minutes <= 0) return l10n.desktopBookUnderOneMinute;
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (hours == 0) return l10n.desktopBookMinutesOnly(rem);
    if (rem == 0) return l10n.desktopBookHoursOnly(hours);
    return l10n.desktopBookHoursMinutes(hours, rem);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final estimatedTotalMinutes =
        chaptersCount > 0
            ? chaptersCount * (isComic ? 6 : 14)
            : (isComic ? 45 : 120);
    final remainingMinutes =
        (estimatedTotalMinutes * (1.0 - (percent / 100.0).clamp(0.0, 1.0)))
            .round();
    final remainingLabel =
        percent >= 99.5
            ? l10n.desktopBookFinished
            : l10n.desktopBookRemainingTime(
              _formatMinutes(remainingMinutes, l10n),
            );
    // 仅呈现本作进度与预计剩余阅读时间，避免把全书库本周累计时长误导为本作耗时。
    return Text(
      '$progressLabel · $remainingLabel',
      style: DesktopType.caption(skin.text3),
    );
  }
}

class _DesktopBookReadToggleButton extends ConsumerStatefulWidget {
  const _DesktopBookReadToggleButton({
    required this.item,
    required this.isCompleted,
    required this.chapters,
  });

  final ReaderItem item;
  final bool isCompleted;
  final List<ReaderChapter> chapters;

  @override
  ConsumerState<_DesktopBookReadToggleButton> createState() =>
      _DesktopBookReadToggleButtonState();
}

class _DesktopBookReadToggleButtonState
    extends ConsumerState<_DesktopBookReadToggleButton> {
  Future<void> _pickStatus() async {
    final changed = await showReaderStatusPickerDialog(
      context,
      ref,
      item: widget.item,
      chapters: widget.chapters,
    );
    if (changed && mounted) {
      showDesktopToast(
        context,
        '阅读状态已更新',
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.item.effectiveReadingStatus;
    final label = switch (status) {
      ReaderReadingStatus.completed => '已读完',
      ReaderReadingStatus.reading => '在读',
      _ => '未读',
    };
    return DesktopButton(
      label: label,
      icon:
          status == ReaderReadingStatus.completed
              ? DesktopIcons.check
              : DesktopIcons.book,
      variant: DesktopButtonVariant.soft,
      active: status == ReaderReadingStatus.completed,
      large: true,
      onPressed: _pickStatus,
    );
  }
}

class _DesktopBookCollectionButton extends ConsumerWidget {
  const _DesktopBookCollectionButton({required this.item});

  final ReaderItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = item.collectionIds.length;
    return DesktopButton(
      label: count > 0 ? '书单 ($count)' : '书单',
      icon: DesktopIcons.list,
      variant: DesktopButtonVariant.soft,
      active: count > 0,
      large: true,
      onPressed: () async {
        final changed = await showReaderCollectionPickerDialog(
          context,
          ref,
          itemIds: <String>[item.id],
          initialCollectionIds: item.collectionIds.toSet(),
          singleItemToggleMode: true,
        );
        if (changed && context.mounted) {
          showDesktopToast(
            context,
            '书单归类已更新',
            kind: DesktopToastKind.success,
            icon: DesktopIcons.check,
          );
        }
      },
    );
  }
}

class _DesktopBookFavoriteButton extends ConsumerStatefulWidget {
  const _DesktopBookFavoriteButton({required this.item});

  final ReaderItem item;

  @override
  ConsumerState<_DesktopBookFavoriteButton> createState() =>
      _DesktopBookFavoriteButtonState();
}

class _DesktopBookFavoriteButtonState
    extends ConsumerState<_DesktopBookFavoriteButton> {
  bool _busy = false;

  Future<void> _toggle(bool current) async {
    final fileNodeId = widget.item.fileNodeId;
    if (_busy || fileNodeId == null || fileNodeId.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await setReaderItemFavorited(
        ref,
        itemId: widget.item.id,
        fileNodeId: fileNodeId,
        favorited: !current,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final favorited =
        ref.watch(readerItemFavoriteProvider(widget.item.id)).asData?.value ??
        false;
    // 与书架/已读按钮同为 42px 柔和底面，避免孤零零裸图标漂浮在按钮排末端。
    return DesktopButton.iconOnly(
      icon: favorited ? DesktopIcons.heartFilled : DesktopIcons.heart,
      variant: DesktopButtonVariant.soft,
      large: true,
      active: favorited,
      foregroundOverride: favorited ? skin.liked : null,
      tooltip: l10n.filesFavorites,
      onPressed: _busy ? null : () => unawaited(_toggle(favorited)),
    );
  }
}
