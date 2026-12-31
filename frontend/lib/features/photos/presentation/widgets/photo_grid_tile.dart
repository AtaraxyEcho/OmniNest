import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';

/// Frame 照片卡片：图片按纵横比自撑高度，悬停/多选/选中时显示遮罩层。
///
/// 遮罩层内含左上选择圆圈（20px，选中陶土色填充 + 白勾）与右上心形
/// （收藏陶土色填充，未收藏白色描边）；底部展示标题（暂代拍摄地点）
/// 与拍摄日期；选中态叠加 2px 陶土色内描边。
class PhotoGridTile extends StatefulWidget {
  const PhotoGridTile({
    required this.photo,
    required this.onTap,
    this.onLongPress,
    this.onToggleSelection,
    this.onToggleFavorite,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.aspectRatio,
    this.enableHero = false,
    super.key,
  });

  final PhotoItem photo;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// 选择圆圈点击：无论是否处于多选模式都切换选中（设计稿 onToggle 语义）。
  final VoidCallback? onToggleSelection;

  /// 心形点击：切换收藏。
  final VoidCallback? onToggleFavorite;
  final bool isSelectionMode;
  final bool isSelected;

  /// 瀑布流布局使用：非空时图格按该纵横比自撑高度。
  final double? aspectRatio;

  /// 从图库进入详情时的共享元素过渡开关。
  final bool enableHero;

  @override
  State<PhotoGridTile> createState() => _PhotoGridTileState();
}

class _PhotoGridTileState extends State<PhotoGridTile> {
  bool _hovering = false;

  void _openPhoto() {
    final photo = widget.photo;
    final imageUrl = photo.coverUrl;
    if (widget.enableHero &&
        !widget.isSelectionMode &&
        !widget.isSelected &&
        !photo.isVideo &&
        imageUrl != null &&
        imageUrl.isNotEmpty) {
      PhotoTransitionRegistry.capture(
        context: context,
        photoId: photo.id,
        imageUrl: imageUrl,
        cacheKey: photo.coverCacheKey,
      );
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.frameColors;
    final photo = widget.photo;
    final overlayVisible =
        _hovering || widget.isSelectionMode || widget.isSelected;
    final animationsEnabled = !MediaQuery.disableAnimationsOf(context);
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : _cachedGridDateFormat(
              Localizations.localeOf(context).toString(),
            ).format(date);

    final body = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 悬停时图内微放大：缩放只作用于图片本体，超出部分由本层
          // ClipRRect 裁剪；遮罩文案与选择控件保持原尺寸，也不影响
          // 瀑布流布局。300ms easeOutCubic 与地点/影集卡的既有悬停
          // 缩放手感一致，过短会显得生硬。
          AnimatedScale(
            scale: _hovering && animationsEnabled ? 1.05 : 1.0,
            duration: MotionToken.normal,
            curve: MotionToken.curve,
            child:
                photo.hasCover
                    ? PhotoThumbImage(
                      imageUrl: photo.coverUrl!,
                      cacheKey: photo.coverCacheKey,
                    )
                    : const _Placeholder(),
          ),

          if (photo.isVideo)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                      border: Border.fromBorderSide(
                        BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 42,
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 26,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // 悬停/多选/选中时的遮罩层
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !overlayVisible,
              child: AnimatedOpacity(
                opacity: overlayVisible ? 1 : 0,
                duration: animationsEnabled ? MotionToken.fast : Duration.zero,
                // 透明度归零会整棵摘掉遮罩语义（含收藏/选择节点），悬停进出再
                // 整棵加回：Windows 辅助功能桥会在仍持有旧节点 id 时更新失败
                // （"will not be in the tree and is not the new root"）。
                // 交互由外层 IgnorePointer 屏蔽，读屏仍可停留在稳定节点上。
                alwaysIncludeSemantics: true,
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.22),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SelectionCircle(
                              selected: widget.isSelected,
                              onTap: widget.onToggleSelection,
                              semanticLabel: l10n.photosToggleSelection,
                            ),
                            _FavoriteHeart(
                              favorite: photo.favorite,
                              onTap: widget.onToggleFavorite,
                              semanticLabel:
                                  photo.favorite
                                      ? l10n.photosUnfavorite
                                      : l10n.photosFavorite,
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              photo.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: AppTypography.bodyLarge,
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                            ),
                            if (dateText != null)
                              Text(
                                dateText,
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.55),
                                  fontSize: AppTypography.bodySmall,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 选中态 2px 陶土色内描边
          if (widget.isSelected)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(Radius.circular(4)),
                    border: Border.fromBorderSide(
                      BorderSide(color: colors.accent, width: 2),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    Widget card = Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: photo.title,
      onTap: _openPhoto,
      onLongPress: widget.onLongPress,
      child: GestureDetector(
        excludeFromSemantics: true,
        onTap: _openPhoto,
        onLongPress: widget.onLongPress,
        child: body,
      ),
    );

    if (widget.aspectRatio != null && widget.aspectRatio! > 0) {
      card = AspectRatio(aspectRatio: widget.aspectRatio!, child: card);
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child:
          widget.enableHero
              ? PhotoTransitionSourceVisibility(
                photoId: photo.id,
                sourceRadius: 4,
                child: card,
              )
              : card,
    );
  }
}

/// 选择圆圈：20px 圆形，未选白色 75% 底 + 白色 50% 边框，选中陶土色底 + 白勾。
class _SelectionCircle extends StatelessWidget {
  const _SelectionCircle({
    required this.selected,
    required this.onTap,
    required this.semanticLabel,
  });

  final bool selected;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.frameColors;
    return Semantics(
      button: onTap != null,
      enabled: onTap != null,
      selected: selected,
      label: semanticLabel,
      onTap: onTap,
      child: GestureDetector(
        excludeFromSemantics: true,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  selected
                      ? colors.accent
                      : Colors.white.withValues(alpha: 0.75),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
            ),
            child:
                selected
                    ? const Icon(
                      Icons.check_rounded,
                      size: 12,
                      color: Colors.white,
                    )
                    : null,
          ),
        ),
      ),
    );
  }
}

/// 收藏心形：收藏陶土色填充，未收藏白色描边。
class _FavoriteHeart extends StatelessWidget {
  const _FavoriteHeart({
    required this.favorite,
    required this.onTap,
    required this.semanticLabel,
  });

  final bool favorite;
  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.frameColors;
    return Semantics(
      button: onTap != null,
      enabled: onTap != null,
      selected: favorite,
      label: semanticLabel,
      onTap: onTap,
      child: GestureDetector(
        excludeFromSemantics: true,
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: IconTheme(
            data: const IconThemeData(size: 16),
            child:
                favorite
                    ? Icon(Icons.favorite, color: colors.accent)
                    : Icon(
                      Icons.favorite_border,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
          ),
        ),
      ),
    );
  }
}

final Map<String, DateFormat> _gridDateFormatCache = <String, DateFormat>{};

DateFormat _cachedGridDateFormat(String locale) {
  return _gridDateFormatCache.putIfAbsent(
    locale,
    () => DateFormat.yMMMMd(locale),
  );
}

/// 无封面时的占位图
class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: context.frameColors.card);
  }
}
