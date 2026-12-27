import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_chapters.dart';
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

/// 漫画详情画页预览横带：置于「简介」页签顶部，直观展示真实漫画分镜缩略图，
/// 支持鼠标拖拽、边缘羽化淡出与悬停左右翻页箭头，点击直达对应页。
class DesktopComicPageStrip extends StatefulWidget {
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
  State<DesktopComicPageStrip> createState() => _DesktopComicPageStripState();
}

class _DesktopComicPageStripState extends State<DesktopComicPageStrip> {
  final ScrollController _controller = ScrollController();
  bool _hovered = false;
  bool _canScrollLeft = false;
  bool _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncExtent);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncExtent());
  }

  @override
  void didUpdateWidget(covariant DesktopComicPageStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.manifest.pages.length != widget.manifest.pages.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncExtent());
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_syncExtent)
      ..dispose();
    super.dispose();
  }

  void _syncExtent() {
    if (!mounted || !_controller.hasClients) return;
    final pos = _controller.position;
    final left = pos.pixels > 2;
    final right = pos.pixels < pos.maxScrollExtent - 2;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _nudge(double delta) {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    final target = (pos.pixels + delta).clamp(0.0, pos.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: DesktopMotion.of(context, DesktopMotion.soft),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.manifest.pages;
    if (pages.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final previewCount = math.min(pages.length, 40);

    Widget stripList = NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _syncExtent();
        return false;
      },
      child: DesktopHorizontalDragScope(
        child: SizedBox(
          height: 172,
          child: ListView.separated(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(2, 6, 2, 2),
            itemCount: previewCount,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final page = pages[index];
              final isCurrent =
                  widget.currentPageId != null &&
                  page.id == widget.currentPageId;
              return _ComicPageThumbCard(
                itemId: widget.manifest.itemId,
                page: page,
                displayNumber: index + 1,
                isCurrent: isCurrent,
                width: 96,
                onTap: () => widget.onOpenPage(page),
              );
            },
          ),
        ),
      ),
    );

    if (_canScrollLeft || _canScrollRight) {
      stripList = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) {
          final w = rect.width > 0 ? rect.width : 1.0;
          final fade = (24.0 / w).clamp(0.0, 0.14);
          return LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            stops: [
              0.0,
              _canScrollLeft ? fade : 0.0,
              _canScrollRight ? 1.0 - fade : 1.0,
              1.0,
            ],
            colors: [
              _canScrollLeft ? Colors.transparent : Colors.black,
              Colors.black,
              Colors.black,
              _canScrollRight ? Colors.transparent : Colors.black,
            ],
          ).createShader(rect);
        },
        child: stripList,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DesktopDetailPanel(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
                if (widget.onViewAllPages != null)
                  DesktopLink(
                    label: l10n.readerDetailPlates,
                    onPressed: widget.onViewAllPages!,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            MouseRegion(
              onEnter: (_) {
                _syncExtent();
                if (!_hovered) setState(() => _hovered = true);
              },
              onExit: (_) {
                if (_hovered) setState(() => _hovered = false);
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  stripList,
                  if (_canScrollLeft)
                    Positioned(
                      left: 4,
                      top: 56,
                      child: _StripNavArrow(
                        icon: DesktopIcons.left,
                        visible: _hovered,
                        onTap: () => _nudge(-360),
                      ),
                    ),
                  if (_canScrollRight)
                    Positioned(
                      right: 4,
                      top: 56,
                      child: _StripNavArrow(
                        icon: DesktopIcons.chevron,
                        visible: _hovered,
                        onTap: () => _nudge(360),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StripNavArrow extends StatelessWidget {
  const _StripNavArrow({
    required this.icon,
    required this.visible,
    required this.onTap,
  });

  final IconData icon;
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        alwaysIncludeSemantics: true,
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        hovered ? skin.pop : skin.pop.withValues(alpha: 0.88),
                    shape: BoxShape.circle,
                    border: Border.all(color: hovered ? skin.line2 : skin.line),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.24),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: hovered ? skin.accent : skin.text,
                  ),
                ),
              ),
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
    final radius = BorderRadius.circular(10);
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
                      borderRadius: radius,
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
                    // 边框放 foregroundDecoration，杜绝内层满幅画页与圆角描边错位或裁切。
                    foregroundDecoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color:
                            isCurrent
                                ? skin.accent
                                : hovered
                                ? skin.line2
                                : skin.line,
                        width: isCurrent ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: radius,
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

enum _ComicCatalogViewMode { tree, cards }

/// 漫画目录树节点：补齐子树聚合页码区间、首画页缩略图与阅读进度状态，
/// 供目录树视图与按卷分组卡片视图共用。
class _ComicTreeNode {
  _ComicTreeNode({required this.node, required this.depth});

  final ComicCatalogNode node;
  final int depth;
  final List<_ComicTreeNode> children = <_ComicTreeNode>[];

  bool get hasChildren => children.isNotEmpty;

  int descendantCount = 0;
  int? effectiveStartPage;
  int? effectiveEndPage;
  int effectivePageCount = 0;
  ComicPage? coverPage;
}

class _ComicTreeFlatRow {
  const _ComicTreeFlatRow({
    required this.entry,
    required this.ancestorContinuations,
    required this.isLastSibling,
    required this.isExpanded,
  });

  final _ComicTreeNode entry;
  final List<bool> ancestorContinuations;
  final bool isLastSibling;
  final bool isExpanded;
}

class _ComicCatalogTreeModel {
  _ComicCatalogTreeModel._({
    required this.roots,
    required this.parentIds,
    required this.ancestorsById,
    required this.totalVisibleNodes,
    required this.leafCount,
    required this.currentPageIndex,
    required this.resolvedCurrentNodeId,
    required this.sourceNames,
  });

  final List<_ComicTreeNode> roots;
  final Set<String> parentIds;
  final Map<String, List<String>> ancestorsById;
  final int totalVisibleNodes;
  final int leafCount;
  final int currentPageIndex;
  final String? resolvedCurrentNodeId;
  final Map<String, String> sourceNames;

  bool get hasHierarchy => parentIds.isNotEmpty;
  bool get hasMultipleSources => sourceNames.length > 1;

  factory _ComicCatalogTreeModel.build(
    ComicManifest manifest, {
    required String? currentPageId,
  }) {
    final nodes = manifest.catalog;
    final pages = manifest.pages;
    final sourceNames = <String, String>{
      for (final source in manifest.sources) source.id: source.sourceName,
    };

    var currentPageIndex = -1;
    String? resolvedCurrentNodeId;
    if (currentPageId != null && currentPageId.isNotEmpty) {
      for (var i = 0; i < pages.length; i++) {
        if (pages[i].id == currentPageId) {
          currentPageIndex = i;
          resolvedCurrentNodeId = pages[i].catalogNodeId;
          break;
        }
      }
    }

    final firstPageByNodeId = <String, ComicPage>{};
    for (final page in pages) {
      final nodeId = page.catalogNodeId;
      if (nodeId != null && !firstPageByNodeId.containsKey(nodeId)) {
        firstPageByNodeId[nodeId] = page;
      }
    }

    final childrenByParent = <String?, List<ComicCatalogNode>>{};
    for (final node in nodes) {
      childrenByParent.putIfAbsent(node.parentId, () => []).add(node);
    }
    for (final list in childrenByParent.values) {
      list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    }

    final rootNode = nodes.where((n) => n.isRoot).firstOrNull;
    var topRaw =
        rootNode == null
            ? List<ComicCatalogNode>.of(childrenByParent[null] ?? const [])
            : List<ComicCatalogNode>.of(
              childrenByParent[rootNode.id] ?? const [],
            );

    // 单来源且顶层仅有一个包装根节点时直接剥离该层，避免整棵树白白多缩进一级。
    if (manifest.sources.length <= 1 &&
        topRaw.length == 1 &&
        (childrenByParent[topRaw.first.id]?.isNotEmpty ?? false)) {
      topRaw = List<ComicCatalogNode>.of(childrenByParent[topRaw.first.id]!);
    }

    final parentIds = <String>{};
    final ancestorsById = <String, List<String>>{};
    var totalVisibleNodes = 0;
    var leafCount = 0;

    _ComicTreeNode buildNode(
      ComicCatalogNode raw,
      int depth,
      List<String> ancestors,
    ) {
      totalVisibleNodes += 1;
      final entry = _ComicTreeNode(node: raw, depth: depth);
      ancestorsById[raw.id] = ancestors;
      final rawChildren = childrenByParent[raw.id] ?? const [];
      if (rawChildren.isNotEmpty) {
        parentIds.add(raw.id);
        final nextAncestors = <String>[...ancestors, raw.id];
        for (final child in rawChildren) {
          entry.children.add(buildNode(child, depth + 1, nextAncestors));
        }
      } else {
        leafCount += 1;
      }

      var descendants = 0;
      var minStart = raw.pageStartIndex;
      var maxEnd = raw.pageEndIndex;
      var summedPages = 0;
      ComicPage? cover;
      if (raw.pageStartIndex != null &&
          raw.pageStartIndex! >= 0 &&
          raw.pageStartIndex! < pages.length) {
        cover = pages[raw.pageStartIndex!];
      }
      cover ??= firstPageByNodeId[raw.id];

      for (final child in entry.children) {
        descendants += 1 + child.descendantCount;
        summedPages += child.effectivePageCount;
        if (child.effectiveStartPage != null) {
          minStart =
              minStart == null
                  ? child.effectiveStartPage
                  : math.min(minStart, child.effectiveStartPage!);
        }
        if (child.effectiveEndPage != null) {
          maxEnd =
              maxEnd == null
                  ? child.effectiveEndPage
                  : math.max(maxEnd, child.effectiveEndPage!);
        }
        cover ??= child.coverPage;
      }

      final rangeCount =
          minStart != null && maxEnd != null && maxEnd >= minStart
              ? (maxEnd - minStart + 1)
              : 0;
      entry
        ..descendantCount = descendants
        ..effectiveStartPage = minStart
        ..effectiveEndPage = maxEnd
        ..effectivePageCount =
            raw.pageCount > 0
                ? raw.pageCount
                : (summedPages > 0 ? summedPages : rangeCount)
        ..coverPage = cover;
      return entry;
    }

    final roots = [
      for (final raw in topRaw) buildNode(raw, 0, const <String>[]),
    ];

    // 若页面未携带 catalogNodeId，则按当前页码落点匹配最深目录节点。
    if (resolvedCurrentNodeId == null && currentPageIndex >= 0) {
      String? findDeepest(_ComicTreeNode entry) {
        for (final child in entry.children) {
          final hit = findDeepest(child);
          if (hit != null) return hit;
        }
        final start = entry.effectiveStartPage;
        final end = entry.effectiveEndPage;
        if (start != null &&
            end != null &&
            currentPageIndex >= start &&
            currentPageIndex <= end) {
          return entry.node.id;
        }
        return null;
      }

      for (final root in roots) {
        final hit = findDeepest(root);
        if (hit != null) {
          resolvedCurrentNodeId = hit;
          break;
        }
      }
    }

    return _ComicCatalogTreeModel._(
      roots: roots,
      parentIds: parentIds,
      ancestorsById: ancestorsById,
      totalVisibleNodes: totalVisibleNodes,
      leafCount: leafCount,
      currentPageIndex: currentPageIndex,
      resolvedCurrentNodeId: resolvedCurrentNodeId,
      sourceNames: sourceNames,
    );
  }

  ({bool isRead, bool isCurrent, bool containsCurrent, double progress})
  statusOf(_ComicTreeNode entry) {
    final isExactCurrent = entry.node.id == resolvedCurrentNodeId;
    var containsCurrent = isExactCurrent;
    if (!containsCurrent && resolvedCurrentNodeId != null) {
      final currentAncestors = ancestorsById[resolvedCurrentNodeId!];
      if (currentAncestors != null &&
          currentAncestors.contains(entry.node.id)) {
        containsCurrent = true;
      }
    }

    final start = entry.effectiveStartPage;
    final end = entry.effectiveEndPage;
    if (currentPageIndex >= 0 && start != null && end != null && end >= start) {
      if (currentPageIndex > end) {
        return (
          isRead: true,
          isCurrent: false,
          containsCurrent: containsCurrent,
          progress: 1.0,
        );
      }
      if (currentPageIndex >= start) {
        final total = end - start + 1;
        final prog = ((currentPageIndex - start + 1) / total).clamp(0.0, 1.0);
        return (
          isRead: false,
          isCurrent: !entry.hasChildren || isExactCurrent,
          containsCurrent: true,
          progress: prog,
        );
      }
      return (
        isRead: false,
        isCurrent: isExactCurrent,
        containsCurrent: containsCurrent,
        progress: 0.0,
      );
    }

    return (
      isRead: false,
      isCurrent: isExactCurrent,
      containsCurrent: containsCurrent,
      progress: isExactCurrent ? 0.05 : 0.0,
    );
  }

  int countReadLeaves() {
    var count = 0;
    void visit(_ComicTreeNode entry) {
      if (entry.hasChildren) {
        for (final child in entry.children) {
          visit(child);
        }
      } else if (statusOf(entry).isRead) {
        count += 1;
      }
    }

    for (final root in roots) {
      visit(root);
    }
    return count;
  }

  List<_ComicTreeFlatRow> flatten({
    required Set<String> collapsedIds,
    required bool descending,
    required String query,
  }) {
    final trimmed = query.trim().toLowerCase();
    final searching = trimmed.isNotEmpty;

    bool matchesSubtree(_ComicTreeNode entry) {
      if (!searching) return true;
      if (entry.node.title.toLowerCase().contains(trimmed)) {
        return true;
      }
      final src =
          entry.node.sourceId != null
              ? sourceNames[entry.node.sourceId!]
              : null;
      if (src != null && src.toLowerCase().contains(trimmed)) {
        return true;
      }
      for (final child in entry.children) {
        if (matchesSubtree(child)) {
          return true;
        }
      }
      return false;
    }

    final rows = <_ComicTreeFlatRow>[];
    void walk(List<_ComicTreeNode> siblings, List<bool> ancestorContinuations) {
      final filtered =
          searching
              ? siblings.where(matchesSubtree).toList(growable: false)
              : siblings;
      final ordered =
          descending ? filtered.reversed.toList(growable: false) : filtered;
      for (var i = 0; i < ordered.length; i++) {
        final entry = ordered[i];
        final isLast = i == ordered.length - 1;
        final expanded =
            entry.hasChildren &&
            (searching || !collapsedIds.contains(entry.node.id));
        rows.add(
          _ComicTreeFlatRow(
            entry: entry,
            ancestorContinuations: ancestorContinuations,
            isLastSibling: isLast,
            isExpanded: expanded,
          ),
        );
        if (expanded) {
          final nextContinuations =
              entry.depth == 0
                  ? const <bool>[]
                  : <bool>[...ancestorContinuations, !isLast];
          walk(entry.children, nextContinuations);
        }
      }
    }

    walk(roots, const <bool>[]);
    return rows;
  }

  /// 收集指定分支下的所有叶话（按正/倒序排列），用于卡片网格模式下按卷/季分组展示。
  List<_ComicTreeNode> collectLeaves(
    _ComicTreeNode parent, {
    required bool descending,
    required String query,
  }) {
    final trimmed = query.trim().toLowerCase();
    final searching = trimmed.isNotEmpty;
    final parentMatched =
        searching && parent.node.title.toLowerCase().contains(trimmed);
    final result = <_ComicTreeNode>[];

    void visit(_ComicTreeNode node) {
      final ordered =
          descending
              ? node.children.reversed.toList(growable: false)
              : node.children;
      for (final child in ordered) {
        if (child.hasChildren) {
          visit(child);
        } else {
          if (!searching ||
              parentMatched ||
              child.node.title.toLowerCase().contains(trimmed)) {
            result.add(child);
          }
        }
      }
    }

    visit(parent);
    return result;
  }
}

/// 漫画层级目录卡片：支持树形父子结构（季/卷/合集/话/番外）与按卷分组卡片双视图，
/// 提供真实首画页缩略图、层级引导线、搜索过滤、保层级正倒序与阅读进度回显。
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
  static const int _initialVisibleCap = 120;
  static const int _visibleStep = 120;

  late _ComicCatalogTreeModel _model;
  final Set<String> _collapsedIds = <String>{};
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _currentNodeKey = GlobalKey();
  String _query = '';
  bool _descending = false;
  _ComicCatalogViewMode _viewMode = _ComicCatalogViewMode.tree;
  int _visibleLimit = _initialVisibleCap;

  @override
  void initState() {
    super.initState();
    _rebuildModel(resetCollapse: true);
  }

  @override
  void didUpdateWidget(covariant DesktopComicCatalogSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.manifest, widget.manifest) ||
        oldWidget.currentPageId != widget.currentPageId) {
      _rebuildModel(resetCollapse: oldWidget.manifest.catalog.isEmpty);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _rebuildModel({required bool resetCollapse}) {
    _model = _ComicCatalogTreeModel.build(
      widget.manifest,
      currentPageId: widget.currentPageId,
    );
    if (resetCollapse) {
      _collapsedIds.clear();
      if (_model.hasHierarchy &&
          _model.totalVisibleNodes > 60 &&
          _model.parentIds.length > 5) {
        _collapsedIds.addAll(_model.parentIds);
        if (_model.resolvedCurrentNodeId != null) {
          _expandAncestorsOf(_model.resolvedCurrentNodeId);
        } else if (_model.roots.isNotEmpty) {
          _collapsedIds.remove(_model.roots.first.node.id);
        }
      }
    } else {
      _collapsedIds.removeWhere((id) => !_model.parentIds.contains(id));
      _expandAncestorsOf(_model.resolvedCurrentNodeId);
    }
  }

  void _expandAncestorsOf(String? nodeId) {
    if (nodeId == null || nodeId.isEmpty) return;
    final ancestors = _model.ancestorsById[nodeId];
    if (ancestors != null) {
      _collapsedIds.removeAll(ancestors);
    }
  }

  void _toggleCollapse(String nodeId) {
    setState(() {
      if (!_collapsedIds.remove(nodeId)) {
        _collapsedIds.add(nodeId);
      }
    });
  }

  void _jumpToCurrent() {
    final currentId = _model.resolvedCurrentNodeId;
    if (currentId == null) return;
    setState(() {
      if (_query.isNotEmpty) {
        _query = '';
        _searchController.clear();
      }
      _expandAncestorsOf(currentId);
      if (_viewMode == _ComicCatalogViewMode.tree) {
        final refreshed = _model.flatten(
          collapsedIds: _collapsedIds,
          descending: _descending,
          query: '',
        );
        final idx = refreshed.indexWhere((r) => r.entry.node.id == currentId);
        if (idx >= 0 && idx + 12 > _visibleLimit) {
          _visibleLimit = idx + 30;
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentNodeKey.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.35,
          duration: DesktopMotion.of(context, DesktopMotion.soft),
          curve: DesktopMotion.ease,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);

    if (_model.roots.isEmpty) {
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

    final totalPages = widget.manifest.pages.length;
    final overallProgress =
        totalPages > 0 && _model.currentPageIndex >= 0
            ? (_model.currentPageIndex + 1) / totalPages
            : null;
    final readLeaves = _model.countReadLeaves();
    final allExpanded = _collapsedIds.isEmpty;

    final viewSwitcher = DesktopSeg<_ComicCatalogViewMode>(
      options: const [_ComicCatalogViewMode.tree, _ComicCatalogViewMode.cards],
      value: _viewMode,
      small: true,
      labelOf:
          (mode) =>
              mode == _ComicCatalogViewMode.tree
                  ? l10n.desktopComicCatalogViewTree
                  : l10n.desktopComicCatalogViewCards,
      onChanged: (mode) => setState(() => _viewMode = mode),
    );

    return DesktopDetailPanel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopChapterToolbar(
            title: l10n.readerDetailChapters,
            countLabel: l10n.readerComicCatalogCount(_model.totalVisibleNodes),
            summaryLabel:
                readLeaves > 0
                    ? l10n.desktopBookChaptersReadSummary(
                      readLeaves,
                      _model.leafCount,
                    )
                    : (totalPages > 0
                        ? l10n.readerPageCount(totalPages)
                        : null),
            progressFraction: overallProgress,
            searchController: _searchController,
            searchQuery: _query,
            showSearch: _model.totalVisibleNodes >= 6 || _query.isNotEmpty,
            onSearchChanged:
                (value) => setState(() {
                  _query = value;
                  _visibleLimit = _initialVisibleCap;
                }),
            descending: _descending,
            onToggleSort: () => setState(() => _descending = !_descending),
            hasHierarchy: _model.hasHierarchy,
            allExpanded: allExpanded,
            onExpandAll: () => setState(_collapsedIds.clear),
            onCollapseAll:
                () => setState(() {
                  _collapsedIds
                    ..clear()
                    ..addAll(_model.parentIds);
                }),
            onJumpToCurrent:
                _model.resolvedCurrentNodeId != null ? _jumpToCurrent : null,
            trailingControl: viewSwitcher,
          ),
          if (_viewMode == _ComicCatalogViewMode.tree)
            _buildTreeView(l10n, skin)
          else
            _buildCardsView(l10n, skin),
        ],
      ),
    );
  }

  Widget _buildTreeView(AppLocalizations l10n, DesktopSkin skin) {
    final trimmed = _query.trim().toLowerCase();
    final searching = trimmed.isNotEmpty;

    if (_model.hasHierarchy) {
      final branches = _buildComicTreeBranches(
        siblings: _model.roots,
        ancestorContinuations: const <bool>[],
        searching: searching,
        trimmedQuery: trimmed,
        isTopLevel: true,
      );
      if (branches.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
          child: DesktopEmpty(
            icon: DesktopIcons.search,
            message: l10n.desktopBookChaptersNoMatches,
            actionLabel: null,
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: branches,
      );
    }

    final allRows = _model.flatten(
      collapsedIds: _collapsedIds,
      descending: _descending,
      query: _query,
    );
    if (allRows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
        child: DesktopEmpty(
          icon: DesktopIcons.search,
          message: l10n.desktopBookChaptersNoMatches,
          actionLabel: null,
        ),
      );
    }

    final visibleRows =
        allRows.length > _visibleLimit
            ? allRows.sublist(0, _visibleLimit)
            : allRows;
    final remaining = allRows.length - visibleRows.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < visibleRows.length; i++)
          _buildTreeRow(visibleRows[i], i),
        if (remaining > 0) ...[
          Divider(height: 1, color: skin.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                DesktopButton(
                  label: l10n.desktopBookChaptersShowMore(remaining),
                  icon: DesktopIcons.chevDown,
                  variant: DesktopButtonVariant.soft,
                  onPressed:
                      () => setState(() {
                        _visibleLimit = math.min(
                          allRows.length,
                          _visibleLimit + _visibleStep,
                        );
                      }),
                ),
                if (remaining > _visibleStep) ...[
                  const SizedBox(width: 10),
                  DesktopButton(
                    label: l10n.readerDetailShowAllChapters,
                    variant: DesktopButtonVariant.ghost,
                    onPressed:
                        () => setState(() {
                          _visibleLimit = allRows.length;
                        }),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  bool _matchesComicSubtree(_ComicTreeNode entry, String trimmedQuery) {
    if (trimmedQuery.isEmpty) return true;
    if (entry.node.title.toLowerCase().contains(trimmedQuery)) {
      return true;
    }
    final src =
        entry.node.sourceId != null
            ? _model.sourceNames[entry.node.sourceId!]
            : null;
    if (src != null && src.toLowerCase().contains(trimmedQuery)) {
      return true;
    }
    for (final child in entry.children) {
      if (_matchesComicSubtree(child, trimmedQuery)) {
        return true;
      }
    }
    return false;
  }

  List<Widget> _buildComicTreeBranches({
    required List<_ComicTreeNode> siblings,
    required List<bool> ancestorContinuations,
    required bool searching,
    required String trimmedQuery,
    required bool isTopLevel,
  }) {
    final filtered =
        searching
            ? siblings
                .where((entry) => _matchesComicSubtree(entry, trimmedQuery))
                .toList(growable: false)
            : siblings;
    final ordered =
        _descending ? filtered.reversed.toList(growable: false) : filtered;
    final widgets = <Widget>[];
    for (var i = 0; i < ordered.length; i++) {
      final entry = ordered[i];
      final node = entry.node;
      final isLast = i == ordered.length - 1;
      final isExpanded =
          entry.hasChildren && (searching || !_collapsedIds.contains(node.id));
      final row = _ComicTreeFlatRow(
        entry: entry,
        ancestorContinuations: ancestorContinuations,
        isLastSibling: isLast,
        isExpanded: isExpanded,
      );
      final isFirst = isTopLevel && i == 0;
      if (!entry.hasChildren) {
        widgets.add(_buildTreeRow(row, isFirst ? 0 : 1));
      } else {
        final nextContinuations =
            entry.depth == 0
                ? const <bool>[]
                : <bool>[...ancestorContinuations, !isLast];
        final childWidgets = _buildComicTreeBranches(
          siblings: entry.children,
          ancestorContinuations: nextContinuations,
          searching: searching,
          trimmedQuery: trimmedQuery,
          isTopLevel: false,
        );
        widgets.add(
          Column(
            key: ValueKey('comic-branch-${node.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTreeRow(row, isFirst ? 0 : 1),
              DesktopSmoothCollapsible(
                expanded: isExpanded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: childWidgets,
                ),
              ),
            ],
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildTreeRow(_ComicTreeFlatRow row, int index) {
    final entry = row.entry;
    final node = entry.node;
    final status = _model.statusOf(entry);
    final sourceName =
        _model.hasMultipleSources && node.sourceId != null
            ? _model.sourceNames[node.sourceId!]
            : null;
    final isKeyTarget = node.id == _model.resolvedCurrentNodeId;

    return RepaintBoundary(
      child: KeyedSubtree(
        key: isKeyTarget ? _currentNodeKey : ValueKey('comic-row-${node.id}'),
        child:
            entry.hasChildren
                ? _DesktopComicParentRow(
                  itemId: widget.manifest.itemId,
                  row: row,
                  first: index == 0,
                  isRead: status.isRead,
                  isCurrent: status.isCurrent,
                  containsCurrent: status.containsCurrent,
                  progress: status.progress,
                  sourceName: sourceName,
                  onToggle: () => _toggleCollapse(node.id),
                  onOpen: () => widget.onOpenCatalogNode(node),
                )
                : _DesktopComicLeafRow(
                  itemId: widget.manifest.itemId,
                  row: row,
                  first: index == 0,
                  isRead: status.isRead,
                  isCurrent: status.isCurrent,
                  progress: status.progress,
                  sourceName: sourceName,
                  onOpen: () => widget.onOpenCatalogNode(node),
                ),
      ),
    );
  }

  Widget _buildCardsView(AppLocalizations l10n, DesktopSkin skin) {
    final trimmed = _query.trim().toLowerCase();
    final searching = trimmed.isNotEmpty;
    final orderedRoots =
        _descending
            ? _model.roots.reversed.toList(growable: false)
            : _model.roots;

    if (!_model.hasHierarchy) {
      final leaves =
          searching
              ? orderedRoots
                  .where((e) => e.node.title.toLowerCase().contains(trimmed))
                  .toList(growable: false)
              : orderedRoots;
      if (leaves.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
          child: DesktopEmpty(
            icon: DesktopIcons.search,
            message: l10n.desktopBookChaptersNoMatches,
            actionLabel: null,
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.all(18),
        child: _buildEpisodeCardGrid(leaves),
      );
    }

    // 有父子结构时按顶层卷/季分组，每组可折叠，下方以 2-3 列网格展示其子话。
    final sections = <Widget>[];
    final standaloneLeaves = <_ComicTreeNode>[];

    for (final root in orderedRoots) {
      if (!root.hasChildren) {
        if (!searching || root.node.title.toLowerCase().contains(trimmed)) {
          standaloneLeaves.add(root);
        }
        continue;
      }
      final leaves = _model.collectLeaves(
        root,
        descending: _descending,
        query: _query,
      );
      if (searching && leaves.isEmpty) {
        continue;
      }
      final expanded = searching || !_collapsedIds.contains(root.node.id);
      final status = _model.statusOf(root);
      final sourceName =
          _model.hasMultipleSources && root.node.sourceId != null
              ? _model.sourceNames[root.node.sourceId!]
              : null;

      sections.add(
        Column(
          key: ValueKey('comic-card-group-${root.node.id}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _DesktopComicParentRow(
              itemId: widget.manifest.itemId,
              row: _ComicTreeFlatRow(
                entry: root,
                ancestorContinuations: const <bool>[],
                isLastSibling: false,
                isExpanded: expanded,
              ),
              first: sections.isEmpty && standaloneLeaves.isEmpty,
              isRead: status.isRead,
              isCurrent: status.isCurrent,
              containsCurrent: status.containsCurrent,
              progress: status.progress,
              sourceName: sourceName,
              onToggle: () => _toggleCollapse(root.node.id),
              onOpen: () => widget.onOpenCatalogNode(root.node),
            ),
            if (leaves.isNotEmpty)
              DesktopSmoothCollapsible(
                expanded: expanded,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                  child: _buildEpisodeCardGrid(leaves),
                ),
              ),
          ],
        ),
      );
    }

    if (standaloneLeaves.isNotEmpty) {
      sections.insert(
        0,
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: _buildEpisodeCardGrid(standaloneLeaves),
        ),
      );
    }

    if (sections.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 24),
        child: DesktopEmpty(
          icon: DesktopIcons.search,
          message: l10n.desktopBookChaptersNoMatches,
          actionLabel: null,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }

  Widget _buildEpisodeCardGrid(List<_ComicTreeNode> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = math.max(
          1,
          math.min(3, ((constraints.maxWidth + gap) / 290).floor()),
        );
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final entry in items)
              SizedBox(width: cardWidth, child: _buildEpisodeCard(entry)),
          ],
        );
      },
    );
  }

  Widget _buildEpisodeCard(_ComicTreeNode entry) {
    final node = entry.node;
    final status = _model.statusOf(entry);
    final isKeyTarget = node.id == _model.resolvedCurrentNodeId;
    return RepaintBoundary(
      child: KeyedSubtree(
        key: isKeyTarget ? _currentNodeKey : ValueKey('comic-card-${node.id}'),
        child: _DesktopComicEpisodeCard(
          itemId: widget.manifest.itemId,
          entry: entry,
          isRead: status.isRead,
          isCurrent: status.isCurrent,
          progress: status.progress,
          onOpen: () => widget.onOpenCatalogNode(node),
        ),
      ),
    );
  }
}

String? _comicNodeTypeLabel(AppLocalizations l10n, String nodeType) {
  return switch (nodeType.toUpperCase()) {
    'SEASON' => l10n.desktopComicNodeSeason,
    'VOLUME' => l10n.desktopComicNodeVolume,
    'COLLECTION' => l10n.desktopComicNodeCollection,
    'EXTRA' => l10n.desktopComicNodeExtra,
    'CHAPTER' => l10n.desktopComicNodeChapter,
    _ => null,
  };
}

String? _comicPageRangeLabel(_ComicTreeNode entry) {
  final start = entry.effectiveStartPage;
  final end = entry.effectiveEndPage;
  if (start == null || end == null || end < start) {
    return null;
  }
  return start == end ? 'P.${start + 1}' : 'P.${start + 1}–${end + 1}';
}

/// 漫画目录节点缩略图：有首画页时渲染真实分镜小图，无画页时优雅回落到轻底图标框。
class _ComicNodeMiniThumb extends StatelessWidget {
  const _ComicNodeMiniThumb({
    required this.itemId,
    required this.coverPage,
    required this.isGroup,
    required this.isCurrent,
    this.width = 36,
    this.height = 48,
    this.radius = 6,
  });

  final String itemId;
  final ComicPage? coverPage;
  final bool isGroup;
  final bool isCurrent;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final borderRadius = BorderRadius.circular(radius);
    return Container(
      width: width,
      height: height,
      foregroundDecoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(
          color: isCurrent ? skin.accent : skin.line2.withValues(alpha: 0.7),
          width: isCurrent ? 1.5 : 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child:
            coverPage != null
                ? ComicPageImage(
                  page: coverPage!,
                  itemId: itemId,
                  surfaceColor: skin.raise2,
                  layout: ComicPageImageLayout.paged,
                  fit: BoxFit.cover,
                )
                : ColoredBox(
                  color: skin.raise2,
                  child: Center(
                    child: Icon(
                      isGroup ? DesktopIcons.folder : DesktopIcons.book,
                      size: 16,
                      color: isCurrent ? skin.accent : skin.text3,
                    ),
                  ),
                ),
      ),
    );
  }
}

/// 漫画父级目录行（季 / 卷 / 合集）：带卷首画页缩略图、类型徽标、子项计数、
/// 聚合页码区间、整体阅读进度条与一键从卷首开读按钮。
class _DesktopComicParentRow extends StatelessWidget {
  const _DesktopComicParentRow({
    required this.itemId,
    required this.row,
    required this.first,
    required this.isRead,
    required this.isCurrent,
    required this.containsCurrent,
    required this.progress,
    required this.sourceName,
    required this.onToggle,
    required this.onOpen,
  });

  final String itemId;
  final _ComicTreeFlatRow row;
  final bool first;
  final bool isRead;
  final bool isCurrent;
  final bool containsCurrent;
  final double progress;
  final String? sourceName;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final entry = row.entry;
    final node = entry.node;
    final isTopGroup = entry.depth == 0;
    final showCollapsedCue = !row.isExpanded && containsCurrent;
    final typeLabel = _comicNodeTypeLabel(l10n, node.nodeType);
    final pageRange = _comicPageRangeLabel(entry);

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onToggle,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              decoration: BoxDecoration(
                // 父级卷/季保持透明中性样式，不铺底色、不抢占在读章的强调色高亮。
                color:
                    isCurrent
                        ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                        : hovered
                        ? skin.raise
                        : Colors.transparent,
                border:
                    first
                        ? null
                        : Border(
                          top: BorderSide(
                            color:
                                isTopGroup
                                    ? skin.line2.withValues(
                                      alpha: skin.isDark ? 0.50 : 0.60,
                                    )
                                    : skin.line,
                          ),
                        ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: DesktopChapterTreeGuides(
                  depth: entry.depth,
                  ancestorContinuations: row.ancestorContinuations,
                  isLastSibling: row.isLastSibling,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: isTopGroup ? 12 : 10,
                    ),
                    child: Row(
                      children: [
                        DesktopTreeDisclosureBadge(
                          expanded: row.isExpanded,
                          active: isCurrent,
                          hovered: hovered,
                        ),
                        const SizedBox(width: 10),
                        _ComicNodeMiniThumb(
                          itemId: itemId,
                          coverPage: entry.coverPage,
                          isGroup: true,
                          isCurrent: isCurrent,
                          width: 32,
                          height: 44,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  if (typeLabel != null) ...[
                                    DesktopChip(typeLabel),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: Text(
                                      node.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: (isTopGroup
                                              ? DesktopType.bodyStrong(
                                                isCurrent
                                                    ? skin.accent
                                                    : skin.text,
                                              )
                                              : DesktopType.denseStrong(
                                                isCurrent
                                                    ? skin.accent
                                                    : skin.text,
                                              ))
                                          .copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              if (sourceName != null || pageRange != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    l10n.readerComicCatalogItems(
                                      entry.descendantCount,
                                    ),
                                    if (pageRange != null) pageRange,
                                    if (sourceName != null) sourceName!,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.caption(skin.text3),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (progress > 0 && !isRead) ...[
                          const SizedBox(width: 10),
                          DesktopChapterProgressBar(
                            fraction: progress,
                            width: 48,
                          ),
                        ],
                        if (entry.effectivePageCount > 0) ...[
                          const SizedBox(width: 10),
                          Text(
                            l10n.readerPageCount(entry.effectivePageCount),
                            style: DesktopType.numeric(skin.text3),
                          ),
                        ],
                        if (isCurrent) ...[
                          const SizedBox(width: 10),
                          DesktopChip(
                            l10n.readerDetailReadingChapter,
                            solid: true,
                          ),
                        ] else if (showCollapsedCue) ...[
                          const SizedBox(width: 10),
                          DesktopChip(l10n.readerDetailReadingChapter),
                        ] else if (isRead) ...[
                          const SizedBox(width: 10),
                          Icon(DesktopIcons.check, size: 14, color: skin.text3),
                        ],
                        const SizedBox(width: 8),
                        AnimatedOpacity(
                          opacity: hovered || isCurrent ? 1.0 : 0.0,
                          alwaysIncludeSemantics: true,
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.fast,
                          ),
                          child: DesktopIconButton(
                            icon: DesktopIcons.play,
                            size: 28,
                            iconSize: 14,
                            tooltip: l10n.desktopBookChaptersStartHere,
                            onPressed: onOpen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
    );
  }
}

/// 漫画叶话行（话 / 番外 / 单卷）：带真实首画页缩略图、树形连接引导线、
/// 页码范围、当前阅读进度的实时微进度条与已读弱化反馈。
class _DesktopComicLeafRow extends StatelessWidget {
  const _DesktopComicLeafRow({
    required this.itemId,
    required this.row,
    required this.first,
    required this.isRead,
    required this.isCurrent,
    required this.progress,
    required this.sourceName,
    required this.onOpen,
  });

  final String itemId;
  final _ComicTreeFlatRow row;
  final bool first;
  final bool isRead;
  final bool isCurrent;
  final double progress;
  final String? sourceName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final entry = row.entry;
    final node = entry.node;
    final dimmed = isRead && !isCurrent;
    final pageRange = _comicPageRangeLabel(entry);
    final showTypeChip =
        node.nodeType == 'EXTRA' ||
        node.nodeType == 'COLLECTION' ||
        node.nodeType == 'VOLUME';
    final typeLabel =
        showTypeChip ? _comicNodeTypeLabel(l10n, node.nodeType) : null;

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onOpen,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              decoration: BoxDecoration(
                color:
                    isCurrent
                        ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                        : hovered
                        ? skin.raise
                        : Colors.transparent,
                border:
                    first || entry.depth > 0
                        ? null
                        : Border(top: BorderSide(color: skin.line)),
              ),
              child: Stack(
                children: [
                  if (entry.depth > 0 && !first)
                    Positioned(
                      left: 18 + entry.depth * 22.0,
                      right: 18,
                      top: 0,
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: skin.line.withValues(alpha: 0.65),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: DesktopChapterTreeGuides(
                      depth: entry.depth,
                      ancestorContinuations: row.ancestorContinuations,
                      isLastSibling: row.isLastSibling,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Opacity(
                              opacity: dimmed ? 0.72 : 1.0,
                              alwaysIncludeSemantics: true,
                              child: _ComicNodeMiniThumb(
                                itemId: itemId,
                                coverPage: entry.coverPage,
                                isGroup: false,
                                isCurrent: isCurrent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      if (typeLabel != null) ...[
                                        DesktopChip(typeLabel),
                                        const SizedBox(width: 8),
                                      ],
                                      Expanded(
                                        child: Text(
                                          node.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: DesktopType.dense(
                                            isCurrent
                                                ? skin.accent
                                                : dimmed
                                                ? skin.text3
                                                : skin.text,
                                          ).copyWith(
                                            fontWeight:
                                                isCurrent
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (sourceName != null ||
                                      pageRange != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      [
                                        if (pageRange != null) pageRange,
                                        if (sourceName != null) sourceName!,
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: DesktopType.caption(skin.text3),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (isCurrent && progress > 0) ...[
                              const SizedBox(width: 10),
                              DesktopChapterProgressBar(
                                fraction: progress,
                                width: 48,
                              ),
                            ],
                            if (entry.effectivePageCount > 0) ...[
                              const SizedBox(width: 10),
                              Text(
                                l10n.readerPageCount(entry.effectivePageCount),
                                style: DesktopType.numeric(skin.text3),
                              ),
                            ],
                            const SizedBox(width: 10),
                            if (isCurrent)
                              DesktopChip(
                                l10n.readerDetailReadingChapter,
                                solid: true,
                              )
                            else if (isRead)
                              Icon(
                                DesktopIcons.check,
                                size: 14,
                                color: skin.text3,
                              ),
                            if (hovered && !isCurrent) ...[
                              const SizedBox(width: 8),
                              Icon(
                                DesktopIcons.chevron,
                                size: 14,
                                color: skin.accent,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

/// 漫画分话视觉卡片：用于卡片网格模式，左侧大幅首画页缩略图，右侧标题、页码与阅读进度条。
class _DesktopComicEpisodeCard extends StatelessWidget {
  const _DesktopComicEpisodeCard({
    required this.itemId,
    required this.entry,
    required this.isRead,
    required this.isCurrent,
    required this.progress,
    required this.onOpen,
  });

  final String itemId;
  final _ComicTreeNode entry;
  final bool isRead;
  final bool isCurrent;
  final double progress;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final node = entry.node;
    final dimmed = isRead && !isCurrent;
    final pageRange = _comicPageRangeLabel(entry);
    final typeLabel = _comicNodeTypeLabel(l10n, node.nodeType);
    final radius = BorderRadius.circular(12);

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onOpen,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color:
                    isCurrent
                        ? skin.accentWash(skin.isDark ? 0.14 : 0.10)
                        : hovered
                        ? skin.raise2
                        : skin.raise,
                borderRadius: radius,
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color:
                      isCurrent
                          ? skin.accent
                          : hovered
                          ? skin.line2
                          : skin.line,
                  width: isCurrent ? 1.5 : 1.0,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Opacity(
                    opacity: dimmed ? 0.72 : 1.0,
                    alwaysIncludeSemantics: true,
                    child: _ComicNodeMiniThumb(
                      itemId: itemId,
                      coverPage: entry.coverPage,
                      isGroup: entry.hasChildren,
                      isCurrent: isCurrent,
                      width: 54,
                      height: 74,
                      radius: 8,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            if (typeLabel != null)
                              Text(
                                typeLabel.toUpperCase(),
                                style: DesktopType.eyebrow(
                                  isCurrent ? skin.accent : skin.text3,
                                ),
                              ),
                            if (pageRange != null) ...[
                              if (typeLabel != null) const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  pageRange,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.numeric(skin.text3),
                                ),
                              ),
                            ] else
                              const Spacer(),
                            if (isCurrent)
                              DesktopChip(
                                l10n.readerDetailReadingChapter,
                                solid: true,
                              )
                            else if (isRead)
                              Icon(
                                DesktopIcons.check,
                                size: 13,
                                color: skin.text3,
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          node.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.denseStrong(
                            isCurrent
                                ? skin.accent
                                : dimmed
                                ? skin.text3
                                : skin.text,
                          ).copyWith(height: 1.3),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (entry.effectivePageCount > 0)
                              Text(
                                l10n.readerPageCount(entry.effectivePageCount),
                                style: DesktopType.caption(skin.text3),
                              ),
                            const Spacer(),
                            if (progress > 0)
                              DesktopChapterProgressBar(
                                fraction: progress,
                                width: 46,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

/// 漫画完整画页缩略图网格面板：按列自适应排布真实分镜画页，
/// 支持按顶层卷/章节筛选与每批 48 页分段加载，避免长篇漫画一次性渲染上百张图导致卡顿。
class DesktopComicPagesGridPanel extends StatefulWidget {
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
  State<DesktopComicPagesGridPanel> createState() =>
      _DesktopComicPagesGridPanelState();
}

class _DesktopComicPagesGridPanelState
    extends State<DesktopComicPagesGridPanel> {
  static const int _pageBatch = 48;

  late _ComicCatalogTreeModel _treeModel;
  String? _selectedGroupId;
  int _visibleLimit = _pageBatch;

  @override
  void initState() {
    super.initState();
    _treeModel = _ComicCatalogTreeModel.build(
      widget.manifest,
      currentPageId: widget.currentPageId,
    );
  }

  @override
  void didUpdateWidget(covariant DesktopComicPagesGridPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.manifest, widget.manifest) ||
        oldWidget.currentPageId != widget.currentPageId) {
      _treeModel = _ComicCatalogTreeModel.build(
        widget.manifest,
        currentPageId: widget.currentPageId,
      );
      if (_selectedGroupId != null &&
          !_treeModel.roots.any((r) => r.node.id == _selectedGroupId)) {
        _selectedGroupId = null;
        _visibleLimit = _pageBatch;
      }
    }
  }

  List<({ComicPage page, int displayIndex})> _filteredPages() {
    final allPages = widget.manifest.pages;
    if (_selectedGroupId == null) {
      return [
        for (var i = 0; i < allPages.length; i++)
          (page: allPages[i], displayIndex: i + 1),
      ];
    }
    final group =
        _treeModel.roots
            .where((r) => r.node.id == _selectedGroupId)
            .firstOrNull;
    if (group == null) {
      return [
        for (var i = 0; i < allPages.length; i++)
          (page: allPages[i], displayIndex: i + 1),
      ];
    }
    final start = group.effectiveStartPage;
    final end = group.effectiveEndPage;
    if (start != null && end != null && end >= start) {
      final safeStart = start.clamp(0, allPages.length);
      final safeEnd = math.min(end + 1, allPages.length);
      return [
        for (var i = safeStart; i < safeEnd; i++)
          (page: allPages[i], displayIndex: i + 1),
      ];
    }
    final descendantIds = <String>{group.node.id};
    void collect(_ComicTreeNode node) {
      for (final child in node.children) {
        descendantIds.add(child.node.id);
        collect(child);
      }
    }

    collect(group);
    return [
      for (var i = 0; i < allPages.length; i++)
        if (allPages[i].catalogNodeId != null &&
            descendantIds.contains(allPages[i].catalogNodeId))
          (page: allPages[i], displayIndex: i + 1),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final allPages = widget.manifest.pages;
    if (allPages.isEmpty) {
      final pending =
          widget.manifest.importStatus == ReaderImportStatus.pending ||
          widget.manifest.importStatus == ReaderImportStatus.parsing;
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

    final filterGroups =
        _treeModel.roots.length > 1
            ? _treeModel.roots
            : const <_ComicTreeNode>[];
    final entries = _filteredPages();
    final visibleCount = math.min(entries.length, _visibleLimit);
    final remaining = entries.length - visibleCount;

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
              DesktopChip(l10n.readerPageCount(entries.length)),
            ],
          ),
          if (filterGroups.isNotEmpty) ...[
            const SizedBox(height: 12),
            DesktopHorizontalDragScope(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    DesktopChipButton(
                      label: l10n.readerSegmentAll,
                      selected: _selectedGroupId == null,
                      onTap:
                          () => setState(() {
                            _selectedGroupId = null;
                            _visibleLimit = _pageBatch;
                          }),
                    ),
                    for (final group in filterGroups) ...[
                      const SizedBox(width: 8),
                      DesktopChipButton(
                        label: group.node.title,
                        selected: _selectedGroupId == group.node.id,
                        onTap:
                            () => setState(() {
                              _selectedGroupId = group.node.id;
                              _visibleLimit = _pageBatch;
                            }),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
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
                padding: const EdgeInsets.only(top: 6),
                itemCount: visibleCount,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: gap,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.64,
                ),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return RepaintBoundary(
                    child: _ComicPageThumbCard(
                      itemId: widget.manifest.itemId,
                      page: entry.page,
                      displayNumber: entry.displayIndex,
                      isCurrent:
                          widget.currentPageId != null &&
                          entry.page.id == widget.currentPageId,
                      onTap: () => widget.onOpenPage(entry.page),
                    ),
                  );
                },
              );
            },
          ),
          if (remaining > 0) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                DesktopButton(
                  label: l10n.desktopBookChaptersShowMore(remaining),
                  icon: DesktopIcons.chevDown,
                  variant: DesktopButtonVariant.soft,
                  onPressed:
                      () => setState(() {
                        _visibleLimit = math.min(
                          entries.length,
                          _visibleLimit + _pageBatch,
                        );
                      }),
                ),
                if (remaining > _pageBatch) ...[
                  const SizedBox(width: 10),
                  DesktopButton(
                    label: l10n.desktopPhotosShowMore,
                    variant: DesktopButtonVariant.ghost,
                    onPressed:
                        () => setState(() => _visibleLimit = entries.length),
                  ),
                ],
              ],
            ),
          ],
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
                                  foregroundDecoration:
                                      current
                                          ? BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: skin.accent,
                                              width: 2,
                                            ),
                                          )
                                          : null,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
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
