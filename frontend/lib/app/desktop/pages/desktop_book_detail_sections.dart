import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_activity.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_chapters.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_comic.dart';
import 'package:omninest/app/desktop/pages/desktop_book_metadata_dialog.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_tab_transition.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 阅读详情多页签区：
/// - 漫画分支：简介 / 章节目录 / 画页预览 / 来源管理 / 活动
/// - 书籍分支：简介 / 章节 / 笔记与书签（支持点击跳转与导出）/ 活动
class DesktopBookDetailTabs extends ConsumerStatefulWidget {
  const DesktopBookDetailTabs({
    required this.item,
    required this.selectedTab,
    required this.onTabChanged,
    required this.chapters,
    required this.progress,
    required this.onOpenChapter,
    required this.onRetryChapters,
    this.onJumpToOffset,
    this.chaptersLoading = false,
    this.chaptersError = false,
    this.comicManifest,
    this.comicLoading = false,
    this.comicError = false,
    this.currentComicPageId,
    this.onRetryComicManifest,
    this.onOpenComicNode,
    this.onOpenComicPage,
    this.onRetryComicSource,
    this.onDeleteComicSource,
    super.key,
  });

  final ReaderItem item;
  final int selectedTab;
  final ValueChanged<int> onTabChanged;
  final List<ReaderChapter> chapters;
  final ReaderProgress? progress;
  final ValueChanged<ReaderChapter> onOpenChapter;
  final void Function(String chapterId, int? offset)? onJumpToOffset;
  final bool chaptersLoading;
  final bool chaptersError;
  final VoidCallback onRetryChapters;

  final ComicManifest? comicManifest;
  final bool comicLoading;
  final bool comicError;
  final String? currentComicPageId;
  final VoidCallback? onRetryComicManifest;
  final ValueChanged<ComicCatalogNode>? onOpenComicNode;
  final ValueChanged<ComicPage>? onOpenComicPage;
  final Future<void> Function(ComicSource source)? onRetryComicSource;
  final Future<void> Function(ComicSource source)? onDeleteComicSource;

  @override
  ConsumerState<DesktopBookDetailTabs> createState() =>
      _DesktopBookDetailTabsState();
}

class _DesktopBookDetailTabsState extends ConsumerState<DesktopBookDetailTabs> {
  bool _busy = false;
  bool _showFullDescription = false;
  // 笔记筛选：0 = 全部，1 = 批注，2 = 书签。
  int _notesFilter = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isComic = widget.item.isComic;
    final options = isComic ? const [0, 1, 2, 3, 4] : const [0, 1, 2, 3];
    final tab =
        options.contains(widget.selectedTab)
            ? widget.selectedTab
            : options.first;

    final tabBar = Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DesktopSeg<int>(
          options: options,
          value: tab,
          labelOf:
              (value) =>
                  isComic
                      ? switch (value) {
                        0 => l10n.readerDetailInfo,
                        1 => l10n.readerDetailChapters,
                        2 => l10n.readerDetailPlates,
                        3 => l10n.readerComicSources,
                        _ => l10n.desktopBookActivity,
                      }
                      : switch (value) {
                        0 => l10n.readerDetailInfo,
                        1 => l10n.readerDetailChapters,
                        2 => l10n.readerNavNotes,
                        _ => l10n.desktopBookActivity,
                      },
          onChanged: widget.onTabChanged,
        ),
      ),
    );

    if (!isComic && tab == 2) {
      return _notesSliver(l10n, skin, tabBar);
    }

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tabBar,
          DesktopTabTransition(
            tabIndex: tab,
            child: KeyedSubtree(
              key: ValueKey<String>('${isComic ? 'comic' : 'book'}-$tab'),
              child:
                  isComic
                      ? switch (tab) {
                        0 => _overview(l10n, skin),
                        1 => _comicCatalogBody(l10n),
                        2 => _comicPagesBody(l10n),
                        3 => _comicSourcesBody(l10n),
                        _ => _activity(),
                      }
                      : switch (tab) {
                        0 => _overview(l10n, skin),
                        1 => _bookChaptersBody(l10n),
                        _ => _activity(),
                      },
            ),
          ),
        ],
      ),
    );
  }

  Widget _comicCatalogBody(AppLocalizations l10n) {
    final manifest = widget.comicManifest;
    if (manifest == null) {
      if (widget.comicLoading) {
        return const DesktopDetailPanel(
          child: DesktopSkeletonRows(count: 6, avatar: false),
        );
      }
      if (widget.comicError) {
        return _errorPanel(
          l10n.readerComicManifestLoadFailed,
          l10n.coreRetry,
          widget.onRetryComicManifest,
        );
      }
      return _emptyPanel(l10n.desktopBookNoChapters);
    }
    return DesktopComicCatalogSection(
      manifest: manifest,
      currentPageId: widget.currentComicPageId,
      onOpenCatalogNode: widget.onOpenComicNode ?? (_) {},
      onOpenPage: widget.onOpenComicPage ?? (_) {},
    );
  }

  Widget _comicPagesBody(AppLocalizations l10n) {
    final manifest = widget.comicManifest;
    if (manifest == null) {
      if (widget.comicLoading) {
        return const DesktopDetailPanel(
          child: DesktopSkeletonRows(count: 4, avatar: false),
        );
      }
      if (widget.comicError) {
        return _errorPanel(
          l10n.readerComicManifestLoadFailed,
          l10n.coreRetry,
          widget.onRetryComicManifest,
        );
      }
      return _emptyPanel(l10n.readerComicEmptyManifest);
    }
    return DesktopComicPagesGridPanel(
      manifest: manifest,
      currentPageId: widget.currentComicPageId,
      onOpenPage: widget.onOpenComicPage ?? (_) {},
    );
  }

  Widget _comicSourcesBody(AppLocalizations l10n) {
    final manifest = widget.comicManifest;
    if (manifest == null) {
      if (widget.comicLoading) {
        return const DesktopDetailPanel(
          child: DesktopSkeletonRows(count: 3, avatar: false),
        );
      }
      if (widget.comicError) {
        return _errorPanel(
          l10n.readerComicManifestLoadFailed,
          l10n.coreRetry,
          widget.onRetryComicManifest,
        );
      }
      return _emptyPanel(l10n.readerComicEmptyManifest);
    }
    return DesktopComicSourcesPanel(
      sources: manifest.sources,
      onRetry: widget.onRetryComicSource,
      onDelete: widget.onDeleteComicSource,
    );
  }

  Widget _overview(AppLocalizations l10n, DesktopSkin skin) {
    final item = widget.item;
    final isComic = item.isComic;
    final genres = item.genres ?? const <String>[];
    final description = (item.description ?? '').trim();
    final percent = normalizeReaderProgressPercent(
      widget.progress?.progressPercent ?? item.progressPercent,
    );
    final readingSummary = _overviewReadingSummary(l10n, skin, percent);

    final aboutCard = DesktopDetailPanel(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.bookDetailAbout.toUpperCase(),
            style: DesktopType.eyebrow(skin.text3),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final proseStyle = DesktopType.detailProse(skin.text2);
              var exceeds = false;
              if (description.isNotEmpty) {
                final painter = TextPainter(
                  text: TextSpan(text: description, style: proseStyle),
                  maxLines: 7,
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout(maxWidth: constraints.maxWidth);
                exceeds = painter.didExceedMaxLines;
                painter.dispose();
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSize(
                    duration: DesktopMotion.fade,
                    curve: DesktopMotion.ease,
                    alignment: Alignment.topLeft,
                    child: Text(
                      description.isEmpty
                          ? l10n.desktopMoviesNoOverview
                          : description,
                      key: ValueKey(
                        '${_showFullDescription ? 'expanded' : 'collapsed'}:$description',
                      ),
                      maxLines:
                          description.isNotEmpty && !_showFullDescription
                              ? 7
                              : null,
                      overflow:
                          description.isNotEmpty && !_showFullDescription
                              ? TextOverflow.ellipsis
                              : TextOverflow.visible,
                      style: proseStyle,
                    ),
                  ),
                  if (exceeds || _showFullDescription) ...[
                    const SizedBox(height: 6),
                    DesktopLink(
                      label:
                          _showFullDescription
                              ? l10n.desktopMoviesShowLess
                              : l10n.desktopMoviesReadMore,
                      trailing: false,
                      onPressed:
                          () => setState(
                            () => _showFullDescription = !_showFullDescription,
                          ),
                    ),
                  ],
                ],
              );
            },
          ),
          if (readingSummary != null) ...[
            const SizedBox(height: 16),
            readingSummary,
          ],
          if (genres.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final genre in genres) DesktopChip(genre)],
            ),
          ],
          const SizedBox(height: 20),
          Divider(height: 1, color: skin.line),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DesktopButton(
                label: l10n.desktopBookEditMetadata,
                icon: DesktopIcons.edit,
                variant: DesktopButtonVariant.soft,
                onPressed: _busy ? null : _editMetadata,
              ),
              DesktopButton(
                label: l10n.desktopBookReparse,
                icon: DesktopIcons.restore,
                variant: DesktopButtonVariant.soft,
                busy: _busy,
                onPressed: _busy ? null : _reparse,
              ),
              DesktopButton(
                label: l10n.desktopBookRemove,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.dangerGhost,
                onPressed: _busy ? null : _remove,
              ),
            ],
          ),
        ],
      ),
    );

    final specRows = <(String, String)>[
      (l10n.desktopBookFormat, item.itemType),
      (l10n.desktopBookContent, _localizeContentKind(l10n, item)),
      if ((item.seriesName ?? '').trim().isNotEmpty)
        (
          l10n.desktopBookSeries,
          item.volumeNumber != null
              ? '${item.seriesName!.trim()} · ${l10n.readerDetailVolumeChip(item.volumeNumber!)}'
              : item.seriesName!.trim(),
        ),
      (
        l10n.desktopBookPublisher,
        (item.publisher ?? '').trim().isEmpty ? '—' : item.publisher!.trim(),
      ),
      (
        l10n.desktopBookLanguage,
        (item.language ?? '').trim().isEmpty ? '—' : item.language!.trim(),
      ),
      (l10n.desktopBookParsing, _localizeImportStatus(l10n, item)),
      (
        l10n.desktopBookAdded,
        item.createdAt == null ? '—' : _shortDate(item.createdAt!),
      ),
    ];

    final specCard = DesktopDetailSpecCard(
      title: l10n.desktopBookDetails,
      rows: specRows,
    );

    final twoColumns = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 740) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [aboutCard, const SizedBox(height: 16), specCard],
          );
        }
        final specWidth = math.max(300.0, (constraints.maxWidth - 20) * 0.36);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: aboutCard),
            const SizedBox(width: 20),
            SizedBox(width: specWidth, child: specCard),
          ],
        );
      },
    );

    // 漫画画页预览横带归属「简介」页签：切至「章节 / 图版 / 来源 / 活动」时自动让位，
    // 避免与「图版」页签重复展示画页缩略图。
    final manifest = widget.comicManifest;
    if (isComic && manifest != null && manifest.pages.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopComicPageStrip(
            manifest: manifest,
            currentPageId: widget.currentComicPageId,
            onOpenPage: widget.onOpenComicPage ?? (_) {},
            onViewAllPages: () => widget.onTabChanged(2),
          ),
          twoColumns,
        ],
      );
    }
    return twoColumns;
  }

  /// 简介卡内的精简阅读位置与快捷跳章条，填补本地书无简介时的视觉留白并提升直达效率。
  Widget? _overviewReadingSummary(
    AppLocalizations l10n,
    DesktopSkin skin,
    double percent,
  ) {
    final isComic = widget.item.isComic;
    String? positionTitle;
    String? metaText;
    VoidCallback? onOpenCurrent;

    if (isComic) {
      final pages = widget.comicManifest?.pages ?? const <ComicPage>[];
      if (pages.isEmpty) return null;
      final pageIdx =
          widget.currentComicPageId != null
              ? pages.indexWhere((p) => p.id == widget.currentComicPageId)
              : (widget.progress?.pageIndex ?? -1);
      final validIdx =
          pageIdx >= 0 && pageIdx < pages.length
              ? pageIdx
              : (percent > 0 ? 0 : -1);
      if (validIdx < 0) return null;
      positionTitle = l10n.desktopComicPagePosition(validIdx + 1, pages.length);
      metaText = '${percent.round()}%';
      onOpenCurrent =
          widget.onOpenComicPage != null
              ? () => widget.onOpenComicPage!(pages[validIdx])
              : null;
    } else {
      if (widget.chapters.isEmpty) return null;
      final chapterIdx = widget.chapters.indexWhere(
        (c) => c.id == widget.progress?.chapterId,
      );
      if (chapterIdx < 0 && percent <= 0) return null;
      final chapter =
          chapterIdx >= 0 ? widget.chapters[chapterIdx] : widget.chapters.first;
      positionTitle = chapter.title;
      metaText =
          '${l10n.readerChapterPosition((chapterIdx < 0 ? 0 : chapterIdx) + 1, widget.chapters.length)} · ${percent.round()}%';
      onOpenCurrent = () => widget.onOpenChapter(chapter);
    }

    final resolvedTitle = positionTitle;
    final resolvedMeta = metaText;
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onOpenCurrent,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color:
                    onOpenCurrent != null && hovered ? skin.raise2 : skin.raise,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      onOpenCurrent != null && hovered ? skin.line2 : skin.line,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              l10n.desktopBookActivityCurrentPosition,
                              style: DesktopType.caption(skin.text3),
                            ),
                            Text(
                              resolvedMeta,
                              style: DesktopType.numeric(skin.accent),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          resolvedTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.denseStrong(skin.text),
                        ),
                        const SizedBox(height: 8),
                        DesktopProgress(
                          fraction: (percent / 100.0).clamp(0.0, 1.0),
                        ),
                      ],
                    ),
                  ),
                  if (onOpenCurrent != null) ...[
                    const SizedBox(width: 12),
                    Icon(
                      DesktopIcons.chevron,
                      size: 16,
                      color: hovered ? skin.accent : skin.text3,
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }

  String _localizeContentKind(AppLocalizations l10n, ReaderItem item) {
    if (item.isDisplayedAsComic) {
      return item.readerType.toUpperCase() == 'MANGA'
          ? l10n.desktopBookTypeManga
          : l10n.desktopBookTypeComic;
    }
    return l10n.desktopBookTypeBook;
  }

  String _localizeImportStatus(AppLocalizations l10n, ReaderItem item) {
    final raw = (item.importStatus ?? '').trim().toUpperCase();
    return switch (raw) {
      'READY' => l10n.readerComicImportReady,
      'PARSING' => l10n.readerComicImportParsing,
      'PENDING' => l10n.readerComicImportPending,
      'PARTIAL_FAILED' => l10n.readerComicImportPartialFailed,
      'FAILED' => l10n.readerComicImportFailed,
      _ =>
        (item.parseErrorCode ?? '').trim().isNotEmpty
            ? l10n.readerComicImportFailed
            : l10n.desktopBookReadable,
    };
  }

  Widget _bookChaptersBody(AppLocalizations l10n) {
    if (widget.chapters.isNotEmpty) {
      return DesktopBookChaptersSection(
        chapters: widget.chapters,
        currentChapterId: widget.progress?.chapterId,
        progressPercent:
            widget.progress?.progressPercent ??
            widget.item.progressPercent ??
            0.0,
        onOpenChapter: widget.onOpenChapter,
      );
    }
    if (widget.chaptersLoading) {
      return const DesktopDetailPanel(
        child: DesktopSkeletonRows(count: 6, avatar: false),
      );
    }
    if (widget.chaptersError) {
      return _errorPanel(
        l10n.readerChapterLoadFailed,
        l10n.coreRetry,
        widget.onRetryChapters,
      );
    }
    return _emptyPanel(l10n.desktopBookNoChapters);
  }

  Widget _notesSliver(AppLocalizations l10n, DesktopSkin skin, Widget tabBar) {
    final annotations = ref.watch(
      readerItemAnnotationsProvider(widget.item.id),
    );
    final bookmarks = ref.watch(readerItemBookmarksProvider(widget.item.id));
    final loading =
        annotations.isLoading && !annotations.hasValue ||
        bookmarks.isLoading && !bookmarks.hasValue;
    if (loading) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tabBar,
            const DesktopDetailPanel(
              child: DesktopSkeletonRows(count: 3, avatar: false),
            ),
          ],
        ),
      );
    }
    final marks = annotations.asData?.value ?? const <ReaderAnnotation>[];
    final saved = bookmarks.asData?.value ?? const <ReaderBookmark>[];
    if (marks.isEmpty && saved.isEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [tabBar, _emptyPanel(l10n.desktopBookNoNotes)],
        ),
      );
    }
    final chapterTitles = <String, String>{
      for (final chapter in widget.chapters) chapter.id: chapter.title,
    };
    final showFilter = marks.isNotEmpty && saved.isNotEmpty;
    final activeFilter = showFilter ? _notesFilter : 0;
    final visibleMarks = activeFilter == 2 ? const <ReaderAnnotation>[] : marks;
    final visibleSaved = activeFilter == 1 ? const <ReaderBookmark>[] : saved;

    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tabBar,
          DesktopDetailPanel(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.bookDetailNotesTitle,
                            style: DesktopType.panelTitle(skin.text),
                          ),
                          const SizedBox(width: 10),
                          DesktopChip('${marks.length + saved.length}'),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (showFilter)
                            DesktopSeg<int>(
                              options: const [0, 1, 2],
                              value: activeFilter,
                              small: true,
                              labelOf:
                                  (v) => switch (v) {
                                    1 =>
                                      '${l10n.readerDetailAnnotations} ${marks.length}',
                                    2 =>
                                      '${l10n.readerDetailBookmarks} ${saved.length}',
                                    _ => l10n.readerSegmentAll,
                                  },
                              onChanged:
                                  (next) => setState(() => _notesFilter = next),
                            ),
                          DesktopButton(
                            label: l10n.readerDetailExportNotes,
                            icon: DesktopIcons.download,
                            variant: DesktopButtonVariant.soft,
                            subtle: true,
                            onPressed:
                                () => unawaited(
                                  _exportNotes(
                                    l10n,
                                    marks,
                                    saved,
                                    chapterTitles,
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: skin.line),
                for (var i = 0; i < visibleMarks.length; i++)
                  _NoteRow(
                    quote: visibleMarks[i].highlightText ?? '',
                    note: visibleMarks[i].note ?? '',
                    meta:
                        '${(visibleMarks[i].chapterId != null ? chapterTitles[visibleMarks[i].chapterId!] : null) ?? l10n.desktopBookHighlight}'
                        '${visibleMarks[i].createdAt == null ? '' : ' · ${_shortDate(visibleMarks[i].createdAt!)}'}',
                    color: _parseColor(visibleMarks[i].color),
                    first: i == 0,
                    onCopy:
                        () => unawaited(
                          _copyExcerpt(
                            l10n,
                            visibleMarks[i].highlightText ?? '',
                            visibleMarks[i].note ?? '',
                          ),
                        ),
                    onTap:
                        visibleMarks[i].chapterId != null &&
                                widget.onJumpToOffset != null
                            ? () => widget.onJumpToOffset!(
                              visibleMarks[i].chapterId!,
                              visibleMarks[i].startOffset,
                            )
                            : null,
                  ),
                for (var i = 0; i < visibleSaved.length; i++)
                  _NoteRow(
                    quote:
                        visibleSaved[i].chapterTitle ??
                        l10n.desktopBookBookmark,
                    note: visibleSaved[i].note ?? '',
                    meta:
                        '${normalizeReaderProgressPercent(visibleSaved[i].progressPercent).round()}%'
                        '${visibleSaved[i].createdAt == null ? '' : ' · ${_shortDate(visibleSaved[i].createdAt!)}'}',
                    color: skin.warm,
                    bookmark: true,
                    first: visibleMarks.isEmpty && i == 0,
                    onCopy:
                        () => unawaited(
                          _copyExcerpt(
                            l10n,
                            visibleSaved[i].chapterTitle ??
                                l10n.desktopBookBookmark,
                            visibleSaved[i].note ?? '',
                          ),
                        ),
                    onTap:
                        visibleSaved[i].chapterId != null &&
                                widget.onJumpToOffset != null
                            ? () => widget.onJumpToOffset!(
                              visibleSaved[i].chapterId!,
                              visibleSaved[i].charOffset,
                            )
                            : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyExcerpt(
    AppLocalizations l10n,
    String quote,
    String note,
  ) async {
    final parts = <String>[
      if (quote.trim().isNotEmpty) quote.trim(),
      if (note.trim().isNotEmpty) note.trim(),
    ];
    if (parts.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: parts.join('\n')));
    if (!mounted) return;
    showDesktopToast(
      context,
      l10n.readerDetailCopied,
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  }

  Future<void> _exportNotes(
    AppLocalizations l10n,
    List<ReaderAnnotation> marks,
    List<ReaderBookmark> saved,
    Map<String, String> chapterTitles,
  ) async {
    final buffer =
        StringBuffer()
          ..writeln('# ${widget.item.title}')
          ..writeln();
    for (final mark in marks) {
      final chapter =
          mark.chapterId != null ? chapterTitles[mark.chapterId!] : null;
      if (chapter != null && chapter.isNotEmpty) {
        buffer.writeln('## $chapter');
      }
      if ((mark.highlightText ?? '').trim().isNotEmpty) {
        buffer.writeln('> ${mark.highlightText!.trim()}');
      }
      if ((mark.note ?? '').trim().isNotEmpty) {
        buffer.writeln(mark.note!.trim());
      }
      buffer.writeln();
    }
    for (final bm in saved) {
      buffer.writeln(
        '- ${bm.chapterTitle ?? l10n.desktopBookBookmark} (${normalizeReaderProgressPercent(bm.progressPercent).round()}%)',
      );
      if ((bm.note ?? '').trim().isNotEmpty) {
        buffer.writeln('  ${bm.note!.trim()}');
      }
    }
    try {
      final path = await saveReaderNotesText(
        suggestedName: '${widget.item.title}-notes.md',
        content: buffer.toString(),
      );
      if (!mounted || path == null) return;
      showDesktopToast(
        context,
        l10n.readerDetailExportNotes,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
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

  Widget _activity() {
    return DesktopBookDetailActivitySection(
      item: widget.item,
      chapters: widget.chapters,
      progress: widget.progress,
      comicManifest: widget.comicManifest,
      currentComicPageId: widget.currentComicPageId,
      onSwitchTab: widget.onTabChanged,
    );
  }

  Widget _emptyPanel(String message) {
    return DesktopDetailPanel(
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
      child: DesktopEmpty(
        icon: DesktopIcons.book,
        message: message,
        actionLabel: null,
      ),
    );
  }

  Widget _errorPanel(String message, String retryLabel, VoidCallback? onRetry) {
    return DesktopDetailPanel(
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
      child: DesktopEmpty(
        icon: DesktopIcons.info,
        message: message,
        actionLabel: onRetry != null ? retryLabel : null,
        onAction: onRetry,
      ),
    );
  }

  Future<void> _editMetadata() async {
    final saved = await showDesktopDrawer<bool>(
      context,
      width: 480,
      builder: (_) => DesktopBookMetadataDrawer(item: widget.item),
    );
    if (saved == true && mounted) {
      ref.invalidate(readerItemDetailProvider(widget.item.id));
    }
  }

  Future<void> _reparse() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.desktopBookReparse,
      message: l10n.desktopBookReparseConfirm,
      confirmLabel: l10n.desktopBookReparse,
      cancelLabel: l10n.coreCancel,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .reparseItem(widget.item.id);
      if (!mounted) return;
      ref.invalidate(readerItemDetailProvider(widget.item.id));
      if (widget.item.isComic) {
        ref.invalidate(comicManifestMonitorProvider(widget.item.id));
      } else {
        ref.invalidate(parsedBookProvider(widget.item.id));
      }
      ref.invalidate(readerDashboardProvider);
      showDesktopToast(
        context,
        l10n.desktopBookReparsed,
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

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final phrase = widget.item.title;
    final confirmed =
        await showDesktopDialog<bool>(
          context,
          builder:
              (dialogContext) => _DesktopPhraseConfirmDialog(
                title: l10n.desktopBookRemove,
                message: l10n.desktopBookRemoveMessage,
                confirmPhrase: phrase,
                confirmLabel: l10n.desktopBookRemove,
                cancelLabel: l10n.desktopCancel,
              ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .deleteItem(widget.item.id, cascade: false);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.desktopBookRemoved,
        kind: DesktopToastKind.success,
      );
      exitDetailRoute(context, fallbackRoute: DesktopRoutes.reader);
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
}

/// 笔记与书签行：取消生硬 3px 侧边色条，改用圆点/书签徽标与发丝线列表，支持点击直达阅读位置。
class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.quote,
    required this.note,
    required this.meta,
    required this.color,
    required this.first,
    this.bookmark = false,
    this.onCopy,
    this.onTap,
  });

  final String quote;
  final String note;
  final String meta;
  final Color color;
  final bool first;
  final bool bookmark;
  final VoidCallback? onCopy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color:
                    onTap != null && hovered ? skin.raise : Colors.transparent,
                border:
                    first ? null : Border(top: BorderSide(color: skin.line)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child:
                        bookmark
                            ? Icon(
                              DesktopIcons.bookmark,
                              size: 14,
                              color: color,
                            )
                            : Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          quote,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.body(skin.text),
                        ),
                        if (note.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(note, style: DesktopType.dense(skin.text2)),
                        ],
                        const SizedBox(height: 6),
                        Text(meta, style: DesktopType.caption(skin.text3)),
                      ],
                    ),
                  ),
                  if (onCopy != null) ...[
                    const SizedBox(width: 8),
                    Opacity(
                      opacity: hovered ? 1.0 : 0.45,
                      alwaysIncludeSemantics: true,
                      child: DesktopIconButton(
                        icon: DesktopIcons.copy,
                        size: 28,
                        iconSize: 14,
                        tooltip: l10n.readerCopy,
                        onPressed: onCopy,
                      ),
                    ),
                  ],
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Icon(
                        DesktopIcons.chevron,
                        size: 14,
                        color: hovered ? skin.accent : skin.text3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}

Color _parseColor(String value) {
  final hex = value.replaceFirst('#', '');
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return Colors.amber;
  return Color(hex.length <= 6 ? 0xFF000000 | parsed : parsed);
}

String _shortDate(DateTime value) {
  final local = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

class _DesktopPhraseConfirmDialog extends StatefulWidget {
  const _DesktopPhraseConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmPhrase,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String message;
  final String confirmPhrase;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_DesktopPhraseConfirmDialog> createState() =>
      _DesktopPhraseConfirmDialogState();
}

class _DesktopPhraseConfirmDialogState
    extends State<_DesktopPhraseConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final matched = _controller.text.trim() == widget.confirmPhrase.trim();
    return DesktopDialog(
      title: widget.title,
      width: 440,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.message,
            style: DesktopType.body(skin.text2).copyWith(height: 1.55),
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _controller,
            hint: widget.confirmPhrase,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        DesktopButton(
          label: widget.cancelLabel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context, false),
        ),
        DesktopButton(
          label: widget.confirmLabel,
          variant: DesktopButtonVariant.danger,
          onPressed: matched ? () => closeDesktopModal(context, true) : null,
        ),
      ],
    );
  }
}
