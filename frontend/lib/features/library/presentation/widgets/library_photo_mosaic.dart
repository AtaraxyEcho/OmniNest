part of 'library_space_widgets.dart';

// 照片马赛克：4 列网格（首格 2×2，第 4 格跨 2 列），外层圆角 20 裁剪；
// 总数超出上限时在最后一格叠加 +N 遮罩。
class LibraryPhotoMosaic extends ConsumerWidget {
  const LibraryPhotoMosaic({
    required this.photos,
    required this.onOpenModule,
    this.totalCount,
    this.maxTiles = _defaultMaxTiles,
    this.source = PhotoBrowseSource.library,
    super.key,
  });

  final List<PhotoItem> photos;

  /// 点击计数瓦片进入照片模块。
  final VoidCallback onOpenModule;

  /// 服务端权威照片总数；缺省时回退到 `photos.length`。
  final int? totalCount;

  /// 最大展示格数（All 5 格、Photos 7 格；单元测试默认 4 格）。
  final int maxTiles;

  /// 打开照片时沿用入口分段来源，详情的上一张/下一张才能留在对应集合。
  final PhotoBrowseSource source;

  static const int _defaultMaxTiles = 4;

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
      return LayoutBuilder(
        builder:
            (tileContext, _) => PhotoTransitionSourceVisibility(
              photoId: photo.id,
              sourceRadius: 10,
              child: MobilePressable(
                semanticLabel: photo.title,
                onTap: () {
                  ref
                      .read(photoBrowseScopeProvider.notifier)
                      .set(photos, source);
                  final cover = photo.coverUrl;
                  if (cover != null && cover.isNotEmpty && !photo.isVideo) {
                    PhotoTransitionRegistry.capture(
                      context: tileContext,
                      photoId: photo.id,
                      imageUrl: cover,
                      cacheKey: photo.coverCacheKey,
                      sourceRadius: 10,
                      memCacheHeight: 560,
                    );
                  }
                  context.push('/library/photo/${photo.id}');
                },
                child: PortalMediaThumbnail(
                  imageUrl: photo.coverUrl ?? '',
                  cacheKey: photo.coverCacheKey,
                  cacheHeight: 560,
                  fit: fit,
                  borderRadius: BorderRadius.zero,
                  fallback: ColoredBox(
                    color: scheme.surfaceContainerHigh,
                    child: Center(
                      child: OmniIcon(
                        icon: OmniIcons.image,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
      );
    }

    Widget wrapClip(Widget child) =>
        ClipRRect(borderRadius: BorderRadius.circular(20), child: child);

    if (total == 1) {
      // 单张铺满两行（原型 button:first-child 为 grid-row: span 2）。
      return wrapClip(
        SizedBox(height: tier.mosaicHeight, child: tile(photos.first)),
      );
    }
    if (total == 2) {
      return wrapClip(
        SizedBox(
          height: tier.mosaicHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 145, child: tile(photos[0])),
              const SizedBox(width: 6),
              Expanded(flex: 100, child: tile(photos[1])),
            ],
          ),
        ),
      );
    }
    if (total == 3) {
      return wrapClip(
        SizedBox(
          height: tier.mosaicHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 145, child: tile(photos[0])),
              const SizedBox(width: 6),
              Expanded(
                flex: 100,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tile(photos[1])),
                    const SizedBox(height: 6),
                    Expanded(child: tile(photos[2])),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final shownCount = total < maxTiles ? total : maxTiles;
    final remaining = (totalCount ?? total) - shownCount;
    Widget tileWithMore(int index, {required bool isLastShown}) {
      if (!isLastShown || remaining <= 0) {
        return tile(photos[index]);
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          tile(photos[index]),
          Positioned.fill(
            child: _MoreTile(count: remaining, onTap: onOpenModule),
          ),
        ],
      );
    }

    const gap = 6.0;
    final topBento = SizedBox(
      height: tier.mosaicHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 2, child: tile(photos.first)),
          const SizedBox(width: gap),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tile(photos[1])),
                      const SizedBox(width: gap),
                      Expanded(child: tile(photos[2])),
                    ],
                  ),
                ),
                const SizedBox(height: gap),
                Expanded(child: tileWithMore(3, isLastShown: shownCount == 4)),
              ],
            ),
          ),
        ],
      ),
    );
    if (shownCount <= 4) {
      return wrapClip(topBento);
    }
    final extraCount = shownCount - 4;
    return wrapClip(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          topBento,
          const SizedBox(height: gap),
          SizedBox(
            height: tier.mosaicRowHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < extraCount; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    // 原型 library.css:15-24：7 格底行比例 1:1:2，最后一张承载 +N 或主景。
                    flex: extraCount == 3 && i == 2 ? 2 : 1,
                    child: tileWithMore(
                      4 + i,
                      isLastShown: i == extraCount - 1,
                    ),
                  ),
                ],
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
        final cover = photo.coverUrl;
        if (cover != null && cover.isNotEmpty && !photo.isVideo) {
          PhotoTransitionRegistry.capture(
            context: context,
            photoId: photo.id,
            imageUrl: cover,
            cacheKey: photo.coverCacheKey,
            sourceRadius: 10,
            memCacheHeight: 280,
          );
        }
        context.push('/library/photo/${photo.id}');
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 118,
          height: 118,
          child: PhotoTransitionSourceVisibility(
            photoId: photo.id,
            sourceRadius: 10,
            child: PortalMediaThumbnail(
              imageUrl: photo.coverUrl ?? '',
              cacheKey: photo.coverCacheKey,
              cacheHeight: 280,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
              fallback: ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: Center(
                  child: OmniIcon(
                    icon: OmniIcons.heart,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
