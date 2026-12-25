part of 'desktop_photos_page.dart';

/// 按行 Sliver 虚拟化的 Justified 照片流，供按日分组、收藏、地点与相册详情统一消费。
class _SliverJustifiedPhotos extends StatefulWidget {
  const _SliverJustifiedPhotos({
    super.key,
    required this.photos,
    required this.targetHeight,
    required this.selection,
    required this.onActivate,
    required this.onToggleSelect,
    this.onToggleFavorite,
    this.onSecondaryTap,
    this.onInspect,
    this.selectionMode = false,
    this.orderContext,
    this.onOrderChanged,
    this.showCaption = true,
    this.showFavorite = true,
    this.showSelectionControls = true,
    this.header,
    this.footer,
    this.onRowHoverEnter,
    this.onRowHoverExit,
  });

  final List<PhotoItem> photos;
  final double targetHeight;
  final Set<String> selection;
  final void Function(PhotoItem photo, List<PhotoItem> photos) onActivate;
  final ValueChanged<PhotoItem> onToggleSelect;
  final ValueChanged<PhotoItem>? onToggleFavorite;
  final void Function(
    PhotoItem photo,
    List<PhotoItem> photos,
    Offset globalPosition,
  )?
  onSecondaryTap;
  final void Function(PhotoItem photo, List<PhotoItem> photos)? onInspect;
  final bool selectionMode;
  final String? orderContext;
  final _PhotoOrderChanged? onOrderChanged;
  final bool showCaption;
  final bool showFavorite;
  final bool showSelectionControls;
  final Widget? header;
  final Widget? footer;
  final VoidCallback? onRowHoverEnter;
  final VoidCallback? onRowHoverExit;

  @override
  State<_SliverJustifiedPhotos> createState() => _SliverJustifiedPhotosState();
}
