import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';

/// 桌面首页「你的相册」四列区块（对齐原型 `Home.tsx:156-165`）。
class DesktopHomeAlbumsSection extends ConsumerWidget {
  const DesktopHomeAlbumsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(photoAlbumsProvider).asData?.value;
    if (albums == null || albums.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final visible = albums.take(4).toList(growable: false);
    return DesktopSection(
      quiet: true,
      title: l10n.photosTabAlbums,
      actionLabel: l10n.desktopOpenPhotos,
      onAction:
          () => desktopGo(context, '${DesktopRoutes.photos}?section=albums'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth < 720 ? 2 : 4;
          const gap = 18.0;
          final tileWidth =
              (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: 20,
            children: [
              for (final album in visible)
                SizedBox(width: tileWidth, child: _HomeAlbumCard(album: album)),
            ],
          );
        },
      ),
    );
  }
}

class _HomeAlbumCard extends StatelessWidget {
  const _HomeAlbumCard({required this.album});

  final PhotoAlbum album;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final l10n = AppLocalizations.of(context);
    return RepaintBoundary(
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap:
                  () => desktopPush(
                    context,
                    DesktopRoutes.photoAlbumDetail(album.id),
                  ),
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: skin.raise2,
                          border: Border.all(
                            color: hovered ? tone.text3 : tone.hairline,
                          ),
                        ),
                        child: DesktopCover(
                          url: album.coverUrl,
                          kind: DesktopCoverKind.network,
                          fallbackIcon: DesktopIcons.image,
                          cacheKey: 'desktop-home-album-${album.id}',
                          cacheWidth: 480,
                          cacheHeight: 360,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.rowTitle(
                      tone.text,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.desktopStatItems(album.photoCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.caption(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
