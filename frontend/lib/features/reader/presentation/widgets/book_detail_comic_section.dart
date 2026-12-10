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
  bool _showAll = false;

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
    final displayRows =
        singleRootHeader ? allRows.sublist(1) : allRows;
    final visibleCount =
        _showAll
            ? displayRows.length
            : displayRows.length.clamp(0, _collapsedRows).toInt();
    final isScrollable = _showAll && displayRows.length > _collapsedRows;
    final list = ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: visibleCount,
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
      padding: const EdgeInsets.only(top: 22),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 6),
            if (isScrollable)
              SizedBox(height: _expandedMaxHeight, child: list)
            else
              list,
            if (displayRows.length > _collapsedRows) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => setState(() => _showAll = !_showAll),
                style: OutlinedButton.styleFrom(
                  foregroundColor: env.ink,
                  backgroundColor: env.surfaceTint,
                  side: BorderSide(color: env.line09),
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(
                  _showAll
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: env.inkMuted,
                ),
                label: Text(
                  _showAll
                      ? l10n.readerDetailShowFewerChapters
                      : l10n.readerDetailShowAllChapters,
                  style: TextStyle(
                    color: env.ink,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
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
