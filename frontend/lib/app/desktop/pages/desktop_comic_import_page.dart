import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/navigation/navigation_extensions.dart';
import 'package:omninest/features/reader/application/reader_comic_image_provider.dart';
import 'package:omninest/features/reader/application/reader_comic_service.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_catalog_tree.dart';

/// 桌面端漫画导入解析状态页（对齐 `/reader/items/:itemId/import-status`）。
class DesktopComicImportPage extends ConsumerStatefulWidget {
  const DesktopComicImportPage({
    required this.itemId,
    required this.manifest,
    required this.fileName,
    super.key,
  });

  final String itemId;
  final ComicManifest manifest;
  final String fileName;

  @override
  ConsumerState<DesktopComicImportPage> createState() =>
      _DesktopComicImportPageState();
}

class _DesktopComicImportPageState
    extends ConsumerState<DesktopComicImportPage> {
  bool _isRefreshing = false;
  late ComicManifest _manifest;

  @override
  void initState() {
    super.initState();
    _manifest = widget.manifest;
  }

  Future<void> _refreshManifest() async {
    setState(() => _isRefreshing = true);
    try {
      final refreshed = await ref
          .read(readerComicServiceProvider)
          .loadManifest(widget.itemId);
      if (!mounted) return;
      setState(() => _manifest = refreshed);
    } on Object {
      if (mounted) {
        showDesktopToast(
          context,
          AppLocalizations.of(context).readerRefreshFailed,
          kind: DesktopToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  String _localizedImportStatus(AppLocalizations l10n, String status) {
    return switch (status.toUpperCase()) {
      'PENDING' => l10n.readerComicImportPending,
      'PARSING' => l10n.readerComicImportParsing,
      'PARTIAL_FAILED' => l10n.readerComicImportPartialFailed,
      'FAILED' => l10n.readerComicImportFailed,
      _ => l10n.readerComicImportReady,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    ref.listen(comicManifestMonitorProvider(widget.itemId), (_, next) {
      final manifest = next.asData?.value.manifest;
      if (manifest == null || identical(manifest, _manifest)) return;
      setState(() => _manifest = manifest);
    });
    final previewPages = _manifest.pages.take(6).toList();

    return DesktopScrollTopFade(
      child: SingleChildScrollView(
        child: DesktopPage(
          maxWidth: 960,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DesktopLink(
                  label: l10n.desktopNavReader,
                  icon: DesktopIcons.left,
                  trailing: false,
                  onPressed:
                      () => context.popOrGo('/reader/items/${widget.itemId}'),
                ),
              ),
            ),
            DesktopPageHead(
              eyebrow: l10n.desktopNavReader,
              title: l10n.readerComicImportStatusTitle,
              subtitle: widget.fileName.isNotEmpty ? widget.fileName : null,
              actions: [
                DesktopButton(
                  label: l10n.readerRefresh,
                  icon: DesktopIcons.retry,
                  variant: DesktopButtonVariant.soft,
                  busy: _isRefreshing,
                  onPressed: _isRefreshing ? null : _refreshManifest,
                ),
                DesktopButton(
                  label: l10n.readerDone,
                  variant: DesktopButtonVariant.primary,
                  onPressed:
                      () => context.popOrGo('/reader/items/${widget.itemId}'),
                ),
              ],
            ),
            DesktopCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      DesktopChip(
                        l10n.readerComicSourceCount(_manifest.sources.length),
                      ),
                      DesktopChip(
                        l10n.readerComicCatalogCount(_manifest.catalog.length),
                      ),
                      DesktopChip(l10n.readerPageCount(_manifest.totalPages)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.readerComicImportStatusValue(
                      _localizedImportStatus(l10n, _manifest.importStatus),
                    ),
                    style: DesktopType.body(skin.text2),
                  ),
                  if (_manifest.parseTask case final task?) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: SizedBox(
                              height: 6,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(color: skin.line),
                                  FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: (task.progress / 100).clamp(
                                      0.0,
                                      1.0,
                                    ),
                                    child: ColoredBox(color: skin.accent),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${task.progress}%',
                          style: DesktopType.mono(skin.text2),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            DesktopCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DesktopEyebrow(l10n.readerComicCatalogPreview),
                  const SizedBox(height: 12),
                  if (_manifest.catalog.isEmpty)
                    Text(
                      l10n.readerComicCatalogPending,
                      style: DesktopType.dense(skin.text3),
                    )
                  else
                    ComicCatalogTree(
                      nodes: _manifest.catalog,
                      pages: _manifest.pages,
                      sources: _manifest.sources,
                      shrinkWrap: true,
                    ),
                ],
              ),
            ),
            DesktopCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DesktopEyebrow(l10n.readerComicPagePreview),
                  const SizedBox(height: 12),
                  if (previewPages.isEmpty)
                    Text(
                      l10n.readerComicPagesPending,
                      style: DesktopType.dense(skin.text3),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            childAspectRatio: 0.72,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                      itemCount: previewPages.length,
                      itemBuilder: (context, index) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _DesktopComicPageThumb(
                            itemId: widget.itemId,
                            page: previewPages[index],
                          ),
                        );
                      },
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

class _DesktopComicPageThumb extends ConsumerWidget {
  const _DesktopComicPageThumb({required this.itemId, required this.page});

  final String itemId;
  final ComicPage page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return FutureBuilder(
      future: ref
          .read(comicImageLoaderProvider)
          .getImage(itemId, page.sourcePath, pageId: page.id),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null || bytes.isEmpty) {
          return ColoredBox(
            color: skin.raise2,
            child: Center(
              child: Text(
                l10n.readerPageNumber(page.pageIndex + 1),
                style: DesktopType.caption(skin.text3),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          cacheWidth: 320,
        );
      },
    );
  }
}
