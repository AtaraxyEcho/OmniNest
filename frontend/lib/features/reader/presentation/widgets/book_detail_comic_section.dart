import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';
import 'package:omninest/features/reader/domain/comic_navigation.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_fold.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_catalog_tree.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_page_image.dart';

/// 漫画详情页面缩略图跳转条（对齐原型 `READER-PLAN.md:59` / `.rd-thumbs`）：
/// 按需虚拟化加载页面缩略图，高亮当前阅读页并支持一键跳页。
class BookDetailComicPageStrip extends StatelessWidget {
  const BookDetailComicPageStrip({
    required this.manifest,
    required this.currentPageId,
    super.key,
  });

  final ComicManifest manifest;
  final String? currentPageId;

  @override
  Widget build(BuildContext context) {
    final pages = manifest.pages;
    if (pages.isEmpty) {
      return const SizedBox.shrink();
    }
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.readerDetailPlates.toUpperCase(),
                  style: TextStyle(
                    color: env.eyebrowInk,
                    fontSize: AppTypography.labelMicro,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              Text(
                l10n.readerPageCount(pages.length),
                style: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: pages.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final page = pages[index];
                final isCurrent =
                    currentPageId != null && page.id == currentPageId;
                return MobilePressable(
                  semanticLabel: '${index + 1}',
                  pressedScale: 0.96,
                  onTap:
                      () => context.push(
                        comicReaderRoute(manifest.itemId, pageId: page.id),
                      ),
                  child: SizedBox(
                    width: 68,
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isCurrent ? env.accent : env.line13,
                                width: isCurrent ? 2 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: ComicPageImage(
                                page: page,
                                itemId: manifest.itemId,
                                surfaceColor: env.surfaceTint,
                                layout: ComicPageImageLayout.paged,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${index + 1}',
                          maxLines: 1,
                          style: TextStyle(
                            color: isCurrent ? env.accent : env.inkMuted,
                            fontSize: AppTypography.labelNano,
                            fontWeight:
                                isCurrent ? FontWeight.w700 : FontWeight.w500,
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

/// 漫画目录折叠块（原型 `.rd-block.rd-toc` 的漫画形态）。
///
/// 目录树仍然按可见行构建：折叠展开后超过一屏时走内层定高滚动，
/// 千章清单不会因为收进一个盒子就被一次性建出来。
class BookDetailComicCatalog extends StatefulWidget {
  const BookDetailComicCatalog({
    required this.manifest,
    required this.currentPageId,
    required this.eyebrow,
    required this.heading,
    super.key,
  });

  final ComicManifest manifest;
  final String? currentPageId;
  final String eyebrow;
  final String heading;

  @override
  State<BookDetailComicCatalog> createState() => _BookDetailComicCatalogState();
}

class _BookDetailComicCatalogState extends State<BookDetailComicCatalog> {
  static const int _collapsedRows = 5;
  static const double _expandedMaxHeight = 340;

  late ComicCatalogController _controller;
  bool _open = true;

  @override
  void initState() {
    super.initState();
    _controller = _newController()..addListener(_onCatalogChanged);
  }

  void _onCatalogChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  ComicCatalogController _newController() => ComicCatalogController(
    nodes: widget.manifest.catalog,
    pages: widget.manifest.pages,
    sources: widget.manifest.sources,
    currentPageId: widget.currentPageId,
  );

  @override
  void didUpdateWidget(covariant BookDetailComicCatalog oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.update(
      nodes: widget.manifest.catalog,
      pages: widget.manifest.pages,
      sources: widget.manifest.sources,
      currentPageId: widget.currentPageId,
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_onCatalogChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final allRows = _controller.flatRows;
    // 单卷/单来源漫画跳过顶层根节点折叠行，避免出现与外层 BookDetailFold 重复的展开收缩箭头。
    final singleRootHeader =
        widget.manifest.sources.length <= 1 &&
        allRows.length > 1 &&
        allRows.first.depth == 0 &&
        allRows[1].depth > 0;
    final displayRows = singleRootHeader ? allRows.sublist(1) : allRows;
    final isScrollable = displayRows.length > _collapsedRows;
    // 展开态直接展示虚拟化完整目录，折叠/展开仅由头部图标控制，移除底部重复按钮。
    final list = ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: displayRows.length,
      shrinkWrap: !isScrollable,
      physics: isScrollable ? null : const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        final row = displayRows[index];
        return Material(
          color: Colors.transparent,
          child: buildComicCatalogRow(
            context,
            row: row,
            controller: _controller,
            onNodeTap:
                (node) => context.push(
                  comicReaderRoute(
                    widget.manifest.itemId,
                    catalogNodeId: node.id,
                  ),
                ),
          ),
        );
      },
    );
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 20),
      child: BookDetailFold(
        eyebrow: widget.eyebrow,
        heading: widget.heading,
        open: _open,
        onToggle: () => setState(() => _open = !_open),
        trailing: Text(
          l10n.readerComicCatalogCount(displayRows.length),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: env.inkMuted,
            fontSize: AppTypography.labelSmall,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child:
              isScrollable
                  ? SizedBox(height: _expandedMaxHeight, child: list)
                  : list,
        ),
      ),
    );
  }
}

/// 托管详情内的来源管理：保留重试/删除，但使用当前空间的极性色。
class BookDetailComicSources extends StatelessWidget {
  const BookDetailComicSources({
    required this.sources,
    required this.onRetry,
    required this.onDelete,
    super.key,
  });

  final List<ComicSource> sources;
  final Future<bool> Function(ComicSource source)? onRetry;
  final Future<bool> Function(ComicSource source)? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.readerComicSources.toUpperCase(),
            style: TextStyle(
              color: context.env.inkMuted,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          for (final source in sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.env.line07,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.env.line13),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            source.sourceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.env.ink,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              source.fileFormat,
                              l10n.readerPageCount(source.pageCount),
                              if (source.status == 'FAILED')
                                l10n.readerComicImportFailed
                              else if (source.status == 'PENDING' ||
                                  source.status == 'PARSING')
                                l10n.readerComicImportParsing,
                            ].join(' · '),
                            style: TextStyle(
                              color: context.env.inkMuted,
                              fontSize: AppTypography.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (source.status == 'FAILED' && onRetry != null)
                      IconButton(
                        tooltip: l10n.readerRetry,
                        onPressed: () => onRetry!(source),
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    if (onDelete != null)
                      IconButton(
                        tooltip: l10n.readerDeleteSource,
                        onPressed: () => _confirmDelete(context, source),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, ComicSource source) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.readerDeleteSource,
      message: l10n.readerConfirmDeleteSource(source.sourceName),
      confirmLabel: l10n.readerDeleteSource,
      destructive: true,
    );
    if (confirmed && context.mounted) {
      await onDelete!(source);
    }
  }
}
