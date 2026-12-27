import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/reader/reader_cover_ui.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

/// 漫画解析状态横幅：解析中展示进度条，部分/全部失败时引导重试来源。
class DesktopComicParseBanner extends StatelessWidget {
  const DesktopComicParseBanner({
    required this.manifest,
    this.onOpenSources,
    super.key,
  });

  final ComicManifest manifest;
  final VoidCallback? onOpenSources;

  @override
  Widget build(BuildContext context) {
    final status = manifest.importStatus;
    if (status == ReaderImportStatus.ready) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isParsing =
        status == ReaderImportStatus.pending ||
        status == ReaderImportStatus.parsing;
    final isFailed = status == ReaderImportStatus.failed;
    final tone =
        isParsing
            ? skin.accent
            : (isFailed ? DesktopPalette.danger : DesktopPalette.warn);
    final message = switch (status) {
      ReaderImportStatus.pending ||
      ReaderImportStatus.parsing => l10n.readerComicParsingMessage,
      ReaderImportStatus.partialFailed => l10n.readerComicPartialFailedMessage,
      _ => l10n.readerComicFailedMessage,
    };
    final parseProgress = manifest.parseTask?.progress;

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: DesktopDetailPanel(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isParsing ? DesktopIcons.tasks : DesktopIcons.info,
                    size: 16,
                    color: tone,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.readerComicImportStatusTitle,
                        style: DesktopType.denseStrong(skin.text),
                      ),
                      const SizedBox(height: 2),
                      Text(message, style: DesktopType.caption(skin.text2)),
                    ],
                  ),
                ),
                if (!isParsing && onOpenSources != null) ...[
                  const SizedBox(width: 12),
                  DesktopButton(
                    label: l10n.readerComicSources,
                    icon: DesktopIcons.folder,
                    variant: DesktopButtonVariant.soft,
                    onPressed: onOpenSources,
                  ),
                ],
              ],
            ),
            if (isParsing && parseProgress != null) ...[
              const SizedBox(height: 12),
              DesktopProgress(
                fraction: (parseProgress / 100.0).clamp(0.0, 1.0),
                label: '$parseProgress%',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 漫画详情画页预览横带：首屏直观展示真实漫画分镜缩略图并支持一键跳页。
class DesktopComicPageStrip extends StatelessWidget {
  const DesktopComicPageStrip({
    required this.manifest,
    required this.currentPageId,
    required this.onOpenPage,
    this.onViewAllPages,
    super.key,
  });

  final ComicManifest manifest;
  final String? currentPageId;
  final ValueChanged<ComicPage> onOpenPage;
  final VoidCallback? onViewAllPages;

  @override
  Widget build(BuildContext context) {
    final pages = manifest.pages;
    if (pages.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: DesktopDetailPanel(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  l10n.readerComicPagePreview,
                  style: DesktopType.panelTitle(skin.text),
                ),
                const SizedBox(width: 10),
                DesktopChip(l10n.readerPageCount(pages.length)),
                const Spacer(),
                if (onViewAllPages != null)
                  DesktopLink(
                    label: l10n.readerDetailPlates,
                    icon: DesktopIcons.chevron,
                    onPressed: onViewAllPages!,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            DesktopHorizontalDragScope(
              child: SizedBox(
                height: 164,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: math.min(pages.length, 40),
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final page = pages[index];
                    final isCurrent =
                        currentPageId != null && page.id == currentPageId;
                    return _ComicPageThumbCard(
                      itemId: manifest.itemId,
                      page: page,
                      displayNumber: index + 1,
                      isCurrent: isCurrent,
                      width: 96,
                      onTap: () => onOpenPage(page),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComicPageThumbCard extends StatelessWidget {
  const _ComicPageThumbCard({
    required this.itemId,
    required this.page,
    required this.displayNumber,
    required this.isCurrent,
    required this.onTap,
    this.width,
  });

  final String itemId;
  final ComicPage page;
  final int displayNumber;
  final bool isCurrent;
  final VoidCallback onTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final card = DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.fast),
                    curve: DesktopMotion.ease,
                    transformAlignment: Alignment.center,
                    transform:
                        hovered
                            ? (Matrix4.identity()
                              ..translateByDouble(0.0, -3.0, 0.0, 1.0))
                            : Matrix4.identity(),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            isCurrent
                                ? skin.accent
                                : hovered
                                ? skin.line2
                                : skin.line,
                        width: isCurrent ? 2 : 1,
                      ),
                      boxShadow:
                          hovered
                              ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.22),
                                  blurRadius: 12,
                                  offset: const Offset(0, 6),
                                ),
                              ]
                              : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(isCurrent ? 8 : 9),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ComicPageImage(
                            page: page,
                            itemId: itemId,
                            surfaceColor: skin.raise2,
                            layout: ComicPageImageLayout.paged,
                            fit: BoxFit.cover,
                          ),
                          if (isCurrent)
                            Positioned(
                              left: 6,
                              top: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: skin.accent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  l10n.readerDetailReadingChapter,
                                  style: DesktopType.nano(
                                    skin.accentInk,
                                  ).copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.readerDetailPageChip(displayNumber),
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.caption(
                    isCurrent ? skin.accent : skin.text3,
                  ).copyWith(
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
    );
    if (width != null) {
      return SizedBox(width: width, child: card);
    }
    return card;
  }
}

/// 漫画层级目录树卡片：复用 `ComicCatalogController` 与真实 `manifest.catalog`，
/// 支持分卷/分季折叠、页码区间与一键跳章阅读；若无目录树则无缝承接画页网格。
class DesktopComicCatalogSection extends StatefulWidget {
  const DesktopComicCatalogSection({
    required this.manifest,
    required this.currentPageId,
    required this.onOpenCatalogNode,
    required this.onOpenPage,
    super.key,
  });

  final ComicManifest manifest;
  final String? currentPageId;
  final ValueChanged<ComicCatalogNode> onOpenCatalogNode;
  final ValueChanged<ComicPage> onOpenPage;

  @override
  State<DesktopComicCatalogSection> createState() =>
      _DesktopComicCatalogSectionState();
}

class _DesktopComicCatalogSectionState
    extends State<DesktopComicCatalogSection> {
  late ComicCatalogController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ComicCatalogController(
      nodes: widget.manifest.catalog,
      pages: widget.manifest.pages,
      sources: widget.manifest.sources,
      currentPageId: widget.currentPageId,
    )..addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant DesktopComicCatalogSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.update(
      nodes: widget.manifest.catalog,
      pages: widget.manifest.pages,
      sources: widget.manifest.sources,
      currentPageId: widget.currentPageId,
    );
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final allRows = _controller.flatRows;
    final singleRootHeader =
        widget.manifest.sources.length <= 1 &&
        allRows.length > 1 &&
        allRows.first.depth == 0 &&
        allRows[1].depth > 0;
    final rows = singleRootHeader ? allRows.sublist(1) : allRows;

    if (rows.isEmpty) {
      if (widget.manifest.pages.isEmpty) {
        final pending =
            widget.manifest.importStatus == ReaderImportStatus.pending ||
            widget.manifest.importStatus == ReaderImportStatus.parsing;
        return DesktopDetailPanel(
          padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
          child: DesktopEmpty(
            icon: DesktopIcons.book,
            message:
                pending
                    ? l10n.readerComicCatalogPending
                    : l10n.desktopBookNoChapters,
            actionLabel: null,
          ),
        );
      }
      // 单卷无目录树时直接展示画页缩略图网格，避免把可阅读漫画错误判为「无章节」。
      return DesktopComicPagesGridPanel(
        manifest: widget.manifest,
        currentPageId: widget.currentPageId,
        onOpenPage: widget.onOpenPage,
      );
    }

    final hasNested = rows.any((row) => _controller.hasChildren(row.node));
    final currentNodeId = _controller.resolvedCurrentNodeId;

    return DesktopDetailPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
            child: Row(
              children: [
                Text(
                  l10n.readerComicCatalogPreview,
                  style: DesktopType.panelTitle(skin.text),
                ),
                const SizedBox(width: 10),
                DesktopChip(l10n.readerComicCatalogCount(rows.length)),
                const Spacer(),
                if (hasNested) ...[
                  DesktopButton(
                    label: l10n.readerComicExpandAll,
                    variant: DesktopButtonVariant.ghost,
                    onPressed: _controller.expandAll,
                  ),
                  const SizedBox(width: 4),
                  DesktopButton(
                    label: l10n.readerComicCollapseAll,
                    variant: DesktopButtonVariant.ghost,
                    onPressed: _controller.collapseAll,
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: skin.line),
          for (var i = 0; i < rows.length; i++)
            _DesktopComicCatalogRow(
              row: rows[i],
              index: i,
              hasChildren: _controller.hasChildren(rows[i].node),
              expanded: _controller.isExpanded(rows[i].node.id),
              isCurrent: rows[i].node.id == currentNodeId,
              sourceName:
                  _controller.hasMultipleSources &&
                          rows[i].node.sourceId != null
                      ? _controller.sourceNameOf(rows[i].node.sourceId!)
                      : null,
              onToggle: () => _controller.toggle(rows[i].node.id),
              onOpen: () => widget.onOpenCatalogNode(rows[i].node),
            ),
        ],
      ),
    );
  }
}

class _DesktopComicCatalogRow extends StatelessWidget {
  const _DesktopComicCatalogRow({
    required this.row,
    required this.index,
    required this.hasChildren,
    required this.expanded,
    required this.isCurrent,
    required this.sourceName,
    required this.onToggle,
    required this.onOpen,
  });

  final ComicCatalogFlatRow row;
  final int index;
  final bool hasChildren;
  final bool expanded;
  final bool isCurrent;
  final String? sourceName;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final node = row.node;
    final indent = row.depth * 20.0;
    final startPage = node.pageStartIndex;
    final endPage = node.pageEndIndex;
    final pageRange =
        startPage != null && endPage != null && endPage >= startPage
            ? 'P.${startPage + 1}–${endPage + 1}'
            : null;
    final icon = switch (node.nodeType) {
      'SEASON' || 'VOLUME' => DesktopIcons.folder,
      _ => DesktopIcons.book,
    };

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: hasChildren ? onToggle : onOpen,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: EdgeInsets.fromLTRB(18 + indent, 12, 18, 12),
              decoration: BoxDecoration(
                color:
                    isCurrent
                        ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                        : hovered
                        ? skin.raise
                        : Colors.transparent,
                border:
                    index == 0
                        ? null
                        : Border(top: BorderSide(color: skin.line)),
              ),
              child: Row(
                children: [
                  if (hasChildren)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(
                        expanded ? DesktopIcons.chevDown : DesktopIcons.chevron,
                        size: 14,
                        color: skin.text3,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Icon(
                        icon,
                        size: 15,
                        color: isCurrent ? skin.accent : skin.text3,
                      ),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          node.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.dense(
                            isCurrent ? skin.accent : skin.text,
                          ).copyWith(
                            fontWeight:
                                isCurrent || hasChildren
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                          ),
                        ),
                        if (sourceName != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            sourceName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.nano(skin.text3),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (pageRange != null) ...[
                    const SizedBox(width: 10),
                    Text(pageRange, style: DesktopType.numeric(skin.text3)),
                  ],
                  if (node.pageCount > 0) ...[
                    const SizedBox(width: 10),
                    DesktopChip(l10n.readerPageCount(node.pageCount)),
                  ],
                  if (isCurrent) ...[
                    const SizedBox(width: 10),
                    DesktopChip(l10n.readerDetailReadingChapter, solid: true),
                  ],
                  if (hasChildren) ...[
                    const SizedBox(width: 8),
                    DesktopIconButton(
                      icon: DesktopIcons.play,
                      size: 28,
                      iconSize: 14,
                      tooltip: l10n.readerStartReading,
                      onPressed: onOpen,
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}

/// 漫画完整画页缩略图网格面板：按列自适应排布真实分镜画页，点击直达对应页。
class DesktopComicPagesGridPanel extends StatelessWidget {
  const DesktopComicPagesGridPanel({
    required this.manifest,
    required this.currentPageId,
    required this.onOpenPage,
    super.key,
  });

  final ComicManifest manifest;
  final String? currentPageId;
  final ValueChanged<ComicPage> onOpenPage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final pages = manifest.pages;
    if (pages.isEmpty) {
      final pending =
          manifest.importStatus == ReaderImportStatus.pending ||
          manifest.importStatus == ReaderImportStatus.parsing;
      return DesktopDetailPanel(
        padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
        child: DesktopEmpty(
          icon: DesktopIcons.image,
          message:
              pending
                  ? l10n.readerComicPagesPending
                  : l10n.readerComicEmptyManifest,
          actionLabel: null,
        ),
      );
    }
    return DesktopDetailPanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                l10n.readerComicPagePreview,
                style: DesktopType.panelTitle(skin.text),
              ),
              const SizedBox(width: 10),
              DesktopChip(l10n.readerPageCount(pages.length)),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 14.0;
              final columns = math.max(
                2,
                ((constraints.maxWidth + gap) / 146).floor(),
              );
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: pages.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: gap,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.64,
                ),
                itemBuilder: (context, index) {
                  final page = pages[index];
                  return RepaintBoundary(
                    child: _ComicPageThumbCard(
                      itemId: manifest.itemId,
                      page: page,
                      displayNumber: index + 1,
                      isCurrent:
                          currentPageId != null && page.id == currentPageId,
                      onTap: () => onOpenPage(page),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 漫画来源文件管理面板：列出 CBZ/ZIP/EPUB 来源、页数与解析状态，支持重试与删除。
class DesktopComicSourcesPanel extends StatelessWidget {
  const DesktopComicSourcesPanel({
    required this.sources,
    this.onRetry,
    this.onDelete,
    super.key,
  });

  final List<ComicSource> sources;
  final Future<void> Function(ComicSource source)? onRetry;
  final Future<void> Function(ComicSource source)? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    if (sources.isEmpty) {
      return DesktopDetailPanel(
        padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
        child: DesktopEmpty(
          icon: DesktopIcons.folder,
          message: l10n.readerComicEmptyManifest,
          actionLabel: null,
        ),
      );
    }
    return DesktopDetailPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 18, 12),
            child: Row(
              children: [
                Text(
                  l10n.readerComicSources,
                  style: DesktopType.panelTitle(skin.text),
                ),
                const SizedBox(width: 10),
                DesktopChip(l10n.readerComicSourceCount(sources.length)),
              ],
            ),
          ),
          Divider(height: 1, color: skin.line),
          for (var i = 0; i < sources.length; i++)
            _ComicSourceRow(
              source: sources[i],
              first: i == 0,
              onRetry: onRetry,
              onDelete: onDelete,
            ),
        ],
      ),
    );
  }
}

class _ComicSourceRow extends StatefulWidget {
  const _ComicSourceRow({
    required this.source,
    required this.first,
    this.onRetry,
    this.onDelete,
  });

  final ComicSource source;
  final bool first;
  final Future<void> Function(ComicSource source)? onRetry;
  final Future<void> Function(ComicSource source)? onDelete;

  @override
  State<_ComicSourceRow> createState() => _ComicSourceRowState();
}

class _ComicSourceRowState extends State<_ComicSourceRow> {
  bool _busy = false;

  Future<void> _handleRetry() async {
    final callback = widget.onRetry;
    if (_busy || callback == null) return;
    setState(() => _busy = true);
    try {
      await callback(widget.source);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleDelete() async {
    final callback = widget.onDelete;
    if (_busy || callback == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.readerDeleteSource,
      message: l10n.readerConfirmDeleteSource(widget.source.sourceName),
      confirmLabel: l10n.readerDeleteSource,
      cancelLabel: l10n.coreCancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await callback(widget.source);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final source = widget.source;
    final failed = source.status == ReaderSourceStatus.failed;
    final parsing =
        source.status == ReaderSourceStatus.pending ||
        source.status == ReaderSourceStatus.parsing;
    final statusLabel =
        failed
            ? l10n.readerComicImportFailed
            : parsing
            ? l10n.readerComicImportParsing
            : l10n.readerComicImportReady;
    final statusTone =
        failed
            ? DesktopPalette.danger
            : parsing
            ? DesktopPalette.warn
            : skin.accent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        border: widget.first ? null : Border(top: BorderSide(color: skin.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: skin.raise2,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(DesktopIcons.folder, size: 17, color: skin.text2),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.sourceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.denseStrong(skin.text),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${source.fileFormat} · ${l10n.readerPageCount(source.pageCount)}',
                      style: DesktopType.caption(skin.text3),
                    ),
                    DesktopChip(statusLabel, tone: statusTone),
                  ],
                ),
                if (failed &&
                    (source.errorMessage ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    source.errorMessage!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.caption(DesktopPalette.danger),
                  ),
                ],
              ],
            ),
          ),
          if (failed && widget.onRetry != null) ...[
            const SizedBox(width: 10),
            DesktopButton(
              label: l10n.readerRetry,
              icon: DesktopIcons.retry,
              variant: DesktopButtonVariant.soft,
              busy: _busy,
              onPressed: _busy ? null : () => unawaited(_handleRetry()),
            ),
          ],
          if (widget.onDelete != null) ...[
            const SizedBox(width: 8),
            DesktopIconButton(
              icon: DesktopIcons.trash,
              size: 34,
              tooltip: l10n.readerDeleteSource,
              color: DesktopPalette.danger,
              onPressed: _busy ? null : () => unawaited(_handleDelete()),
            ),
          ],
        ],
      ),
    );
  }
}

/// 同系列多卷漫画/图书横向切换轨：按卷号排序并高亮当前卷，点击直达对应卷详情。
class DesktopReaderSeriesVolumesRail extends ConsumerWidget {
  const DesktopReaderSeriesVolumesRail({required this.item, super.key});

  final ReaderItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seriesName = item.seriesName?.trim() ?? '';
    if (seriesName.isEmpty) {
      return const SizedBox.shrink();
    }
    final centerItems =
        ref.watch(readerCenterControllerProvider).asData?.value.items ??
        const <ReaderItem>[];
    final shelfItems =
        ref.watch(readerBookshelfControllerProvider).asData?.value.items ??
        const <ReaderItem>[];
    final pool = <String, ReaderItem>{
      for (final entry in [...centerItems, ...shelfItems]) entry.id: entry,
    };
    final volumes =
        pool.values
            .where(
              (entry) =>
                  (entry.seriesName?.trim() ?? '') == seriesName &&
                  entry.isDisplayedAsComic == item.isDisplayedAsComic,
            )
            .toList()
          ..sort(
            (a, b) =>
                (a.volumeNumber ?? 999999).compareTo(b.volumeNumber ?? 999999),
          );
    if (volumes.length <= 1) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                l10n.readerDetailRelatedSameSeries,
                style: DesktopType.sectionTitle(
                  tone.text,
                ).copyWith(shadows: tone.textShadows),
              ),
              const SizedBox(width: 10),
              Text(
                seriesName,
                style: DesktopType.caption(
                  tone.text3,
                ).copyWith(shadows: tone.textShadows),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DesktopHorizontalDragScope(
            child: SizedBox(
              height: 232,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                itemCount: volumes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, index) {
                  final volume = volumes[index];
                  final current = volume.id == item.id;
                  return SizedBox(
                    width: 124,
                    child: DesktopHover(
                      builder:
                          (context, hovered) => GestureDetector(
                            onTap:
                                current
                                    ? null
                                    : () => desktopPush(
                                      context,
                                      DesktopRoutes.bookDetail(volume.id),
                                    ),
                            behavior: HitTestBehavior.opaque,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedContainer(
                                  duration: DesktopMotion.of(
                                    context,
                                    DesktopMotion.pane,
                                  ),
                                  curve: DesktopMotion.spring,
                                  transform:
                                      hovered && !current
                                          ? (Matrix4.identity()
                                            ..translateByDouble(
                                              0.0,
                                              -6.0,
                                              0.0,
                                              1.0,
                                            ))
                                          : Matrix4.identity(),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        current
                                            ? Border.all(
                                              color: skin.accent,
                                              width: 2,
                                            )
                                            : null,
                                  ),
                                  child: SizedBox(
                                    width: 124,
                                    height: 176,
                                    child: DesktopReaderBookCover(
                                      itemId: volume.id,
                                      title: volume.title,
                                      author: volume.authorName ?? '',
                                      coverUrl: volume.coverUrl,
                                      isComic: volume.isDisplayedAsComic,
                                      readerType: volume.readerType,
                                      volumeNumber: volume.volumeNumber,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  volume.volumeNumber != null
                                      ? l10n.readerDetailVolumeChip(
                                        volume.volumeNumber!,
                                      )
                                      : volume.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.dense(
                                    current ? tone.accent : tone.text,
                                  ).copyWith(
                                    fontWeight:
                                        current
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                    shadows: tone.textShadows,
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
          ),
        ],
      ),
    );
  }
}
