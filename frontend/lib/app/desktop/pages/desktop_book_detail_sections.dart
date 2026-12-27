import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_activity.dart';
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

    if (!isComic && tab == 1 && widget.chapters.isNotEmpty) {
      return _bookChaptersSliver(skin, tabBar);
    }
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
                        1 => _chaptersEmptyOrError(l10n),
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
    final genres = item.genres ?? const <String>[];
    final description = (item.description ?? '').trim();
    final canExpandDescription = description.isNotEmpty;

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
          AnimatedSize(
            duration: DesktopMotion.fade,
            curve: DesktopMotion.ease,
            alignment: Alignment.topLeft,
            child: Text(
              description.isEmpty ? l10n.desktopMoviesNoOverview : description,
              key: ValueKey(
                '${_showFullDescription ? 'expanded' : 'collapsed'}:$description',
              ),
              maxLines:
                  canExpandDescription && !_showFullDescription ? 4 : null,
              overflow:
                  canExpandDescription && !_showFullDescription
                      ? TextOverflow.ellipsis
                      : TextOverflow.visible,
              style: DesktopType.detailProse(skin.text2),
            ),
          ),
          if (canExpandDescription) ...[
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
      (l10n.desktopBookContent, item.contentKind),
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
      (
        l10n.desktopBookParsing,
        (item.importStatus ?? '').trim().isEmpty
            ? (item.parseErrorCode ?? l10n.desktopBookReadable)
            : item.importStatus!,
      ),
      (
        l10n.desktopBookAdded,
        item.createdAt == null ? '—' : _shortDate(item.createdAt!),
      ),
    ];

    final specCard = DesktopDetailSpecCard(
      title: l10n.desktopBookDetails,
      rows: specRows,
    );

    return LayoutBuilder(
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
  }

  Widget _chaptersEmptyOrError(AppLocalizations l10n) {
    if (widget.chaptersLoading && widget.chapters.isEmpty) {
      return const DesktopDetailPanel(
        child: DesktopSkeletonRows(count: 6, avatar: false),
      );
    }
    if (widget.chaptersError && widget.chapters.isEmpty) {
      return _errorPanel(
        l10n.readerChapterLoadFailed,
        l10n.coreRetry,
        widget.onRetryChapters,
      );
    }
    return _emptyPanel(l10n.desktopBookNoChapters);
  }

  /// 长篇文本书目录：外层包裹玻璃/实底面板语义，内部采用 `SliverList.builder` 虚拟化。
  Widget _bookChaptersSliver(DesktopSkin skin, Widget tabBar) {
    final currentIndex = widget.chapters.indexWhere(
      (chapter) => chapter.id == widget.progress?.chapterId,
    );
    final completed =
        normalizeReaderProgressPercent(
          widget.progress?.progressPercent ?? widget.item.progressPercent,
        ) >=
        99.5;
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tabBar,
          DesktopDetailPanel(
            padding: EdgeInsets.zero,
            child: ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.chapters.length,
              itemBuilder: (context, index) {
                final chapter = widget.chapters[index];
                final isCurrent = index == currentIndex;
                final isRead =
                    completed || (currentIndex >= 0 && index < currentIndex);
                return RepaintBoundary(
                  child: _ChapterRow(
                    chapter: chapter,
                    index: index,
                    current: isCurrent,
                    read: isRead,
                    first: index == 0,
                    onTap: () => widget.onOpenChapter(chapter),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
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
                  child: Row(
                    children: [
                      Text(
                        l10n.bookDetailNotesTitle,
                        style: DesktopType.panelTitle(skin.text),
                      ),
                      const SizedBox(width: 10),
                      DesktopChip('${marks.length + saved.length}'),
                      const Spacer(),
                      DesktopButton(
                        label: l10n.readerDetailExportNotes,
                        icon: DesktopIcons.download,
                        variant: DesktopButtonVariant.soft,
                        subtle: true,
                        onPressed:
                            () => unawaited(
                              _exportNotes(l10n, marks, saved, chapterTitles),
                            ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: skin.line),
                for (var i = 0; i < marks.length; i++)
                  _NoteRow(
                    quote: marks[i].highlightText ?? '',
                    note: marks[i].note ?? '',
                    meta:
                        '${(marks[i].chapterId != null ? chapterTitles[marks[i].chapterId!] : null) ?? l10n.desktopBookHighlight}'
                        '${marks[i].createdAt == null ? '' : ' · ${_shortDate(marks[i].createdAt!)}'}',
                    color: _parseColor(marks[i].color),
                    first: i == 0,
                    onTap:
                        marks[i].chapterId != null &&
                                widget.onJumpToOffset != null
                            ? () => widget.onJumpToOffset!(
                              marks[i].chapterId!,
                              marks[i].startOffset,
                            )
                            : null,
                  ),
                for (var i = 0; i < saved.length; i++)
                  _NoteRow(
                    quote: saved[i].chapterTitle ?? l10n.desktopBookBookmark,
                    note: saved[i].note ?? '',
                    meta:
                        '${normalizeReaderProgressPercent(saved[i].progressPercent).round()}%'
                        '${saved[i].createdAt == null ? '' : ' · ${_shortDate(saved[i].createdAt!)}'}',
                    color: skin.warm,
                    bookmark: true,
                    first: marks.isEmpty && i == 0,
                    onTap:
                        saved[i].chapterId != null &&
                                widget.onJumpToOffset != null
                            ? () => widget.onJumpToOffset!(
                              saved[i].chapterId!,
                              saved[i].charOffset,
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
    this.onTap,
  });

  final String quote;
  final String note;
  final String meta;
  final Color color;
  final bool first;
  final bool bookmark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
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
                  if (onTap != null) ...[
                    const SizedBox(width: 10),
                    Icon(
                      DesktopIcons.chevron,
                      size: 14,
                      color: hovered ? skin.accent : skin.text3,
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.chapter,
    required this.index,
    required this.current,
    required this.read,
    required this.first,
    required this.onTap,
  });

  final ReaderChapter chapter;
  final int index;
  final bool current;
  final bool read;
  final bool first;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final dimmed = read && !current;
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
                    current
                        ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                        : hovered
                        ? skin.raise
                        : Colors.transparent,
                border:
                    first ? null : Border(top: BorderSide(color: skin.line)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: Text(
                      '${index + 1}',
                      style: DesktopType.numeric(
                        current ? skin.accent : skin.text3,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      chapter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.dense(
                        current
                            ? skin.accent
                            : dimmed
                            ? skin.text3
                            : skin.text,
                      ).copyWith(
                        fontWeight: current ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (current)
                    DesktopChip(l10n.readerContinueReading, solid: true)
                  else if (read)
                    Icon(DesktopIcons.check, size: 14, color: skin.text3)
                  else if (chapter.pageCount != null)
                    Text(
                      '${chapter.pageCount}',
                      style: DesktopType.numeric(skin.text3),
                    ),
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
