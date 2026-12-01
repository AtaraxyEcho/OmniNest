part of 'library_space_widgets.dart';

// 照片马赛克：1 大 + 右侧小瓦片，仅在 total > 4 时于第 4 格叠加 +N 遮罩。
class LibraryPhotoMosaic extends ConsumerWidget {
  const LibraryPhotoMosaic({
    required this.photos,
    required this.onOpenModule,
    super.key,
  });

  final List<PhotoItem> photos;

  /// 点击计数瓦片进入照片模块。
  final VoidCallback onOpenModule;

  static const int _maxTiles = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final total = photos.length;
    if (total == 0) {
      return EnvEmptyState(
        icon: OmniIcons.image,
        title: l10n.libraryEmptyPhotosTitle,
        message: l10n.libraryEmptyPhotosMessage,
        compact: true,
      );
    }
    final tier = LibrarySpaceTier.resolve(context);
    Widget tile(PhotoItem photo, {BoxFit fit = BoxFit.cover}) {
      return MobilePressable(
        semanticLabel: photo.title,
        onTap: () {
          ref
              .read(photoBrowseScopeProvider.notifier)
              .set(photos, PhotoBrowseSource.library);
          context.push('/photos/${photo.id}');
        },
        child: PortalMediaThumbnail(
          imageUrl: photo.coverUrl ?? '',
          cacheKey: photo.coverCacheKey,
          cacheHeight: 560,
          fit: fit,
          borderRadius: BorderRadius.zero,
          fallback: ColoredBox(
            color: scheme.surfaceContainerHigh,
            child: Icon(Icons.image_outlined, color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }

    if (total == 1) {
      // 单张铺满两行（原型 button:first-child 为 grid-row: span 2）。
      return SizedBox(height: tier.mosaicHeight, child: tile(photos.first));
    }
    if (total == 2) {
      return SizedBox(
        height: tier.mosaicHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 145, child: tile(photos[0])),
            const SizedBox(width: 5),
            Expanded(flex: 100, child: tile(photos[1])),
          ],
        ),
      );
    }
    if (total == 3) {
      return SizedBox(
        height: tier.mosaicHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 145, child: tile(photos[0])),
            const SizedBox(width: 5),
            Expanded(
              flex: 100,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: tile(photos[1])),
                  const SizedBox(height: 5),
                  Expanded(child: tile(photos[2])),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final remaining = total - _maxTiles;
    return SizedBox(
      height: tier.mosaicHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 145, child: tile(photos.first)),
          const SizedBox(width: 5),
          Expanded(
            flex: 100,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tile(photos[1])),
                      const SizedBox(width: 5),
                      Expanded(child: tile(photos[2])),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Expanded(
                  child:
                      remaining > 0
                          ? Stack(
                            fit: StackFit.expand,
                            children: [
                              tile(photos[3]),
                              Positioned.fill(
                                child: _MoreTile(
                                  count: remaining,
                                  onTap: onOpenModule,
                                ),
                              ),
                            ],
                          )
                          : tile(photos[3]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 「+N」计数瓦片：深色遮罩铺满所在瓦（圆角由外层裁切承担）。
class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: '+$count',
      onTap: onTap,
      child: ColoredBox(
        color: LibrarySpaceColors.panelScrim,
        child: Center(
          child: Text(
            '+$count',
            style: const TextStyle(
              // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
              color: Colors.white,
              fontSize: AppTypography.titleMedium,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

// 收藏照片横轨瓦片。
class LibraryFavoritePhotoTile extends ConsumerWidget {
  const LibraryFavoritePhotoTile({
    required this.photos,
    required this.index,
    super.key,
  });

  final List<PhotoItem> photos;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final photo = photos[index];
    return MobilePressable(
      semanticLabel: photo.title,
      onTap: () {
        ref
            .read(photoBrowseScopeProvider.notifier)
            .set(photos, PhotoBrowseSource.favorites);
        context.push('/photos/${photo.id}');
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 118,
          height: 118,
          child: PortalMediaThumbnail(
            imageUrl: photo.coverUrl ?? '',
            cacheKey: photo.coverCacheKey,
            cacheHeight: 280,
            fit: BoxFit.cover,
            borderRadius: BorderRadius.zero,
            fallback: ColoredBox(
              color: scheme.surfaceContainerHigh,
              child: Icon(
                Icons.favorite_outline,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
