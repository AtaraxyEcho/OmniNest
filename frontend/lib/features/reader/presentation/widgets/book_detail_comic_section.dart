import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';
import 'package:omninest/features/reader/domain/comic_navigation.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_catalog_tree.dart';

/// 漫画目录作为独立 sliver 渲染，千章清单仍只构建可见行。
class BookDetailComicCatalog extends StatefulWidget {
  const BookDetailComicCatalog({
    required this.manifest,
    required this.currentPageId,
    super.key,
  });

  final ComicManifest manifest;
  final String? currentPageId;

  @override
  State<BookDetailComicCatalog> createState() => _BookDetailComicCatalogState();
}

class _BookDetailComicCatalogState extends State<BookDetailComicCatalog> {
  late ComicCatalogController _controller;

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
    return SliverList.builder(
      itemCount: _controller.flatRows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.bookDetailContents.toUpperCase(),
                    style: TextStyle(
                      color: context.env.inkMuted,
                      fontSize: AppTypography.labelMicro,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.readerComicExpandAll,
                  onPressed: _controller.expandAll,
                  icon: const Icon(Icons.unfold_more_rounded),
                ),
                IconButton(
                  tooltip: l10n.readerComicCollapseAll,
                  onPressed: _controller.collapseAll,
                  icon: const Icon(Icons.unfold_less_rounded),
                ),
              ],
            ),
          );
        }
        final row = _controller.flatRows[index - 1];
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(l10n.readerDeleteSource),
            content: Text(l10n.readerConfirmDeleteSource(source.sourceName)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l10n.coreCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l10n.readerDeleteSource),
              ),
            ],
          ),
    );
    if (confirmed == true && context.mounted) {
      await onDelete!(source);
    }
  }
}
