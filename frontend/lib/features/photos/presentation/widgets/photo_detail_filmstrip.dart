import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

/// 查看器底部轻量化缩略胶片条（Filmstrip）。
///
/// 当前张居中高亮，点击任意缩略图快速跳转；按瓦片尺寸降采样解码避免内存膨胀。
class PhotoDetailFilmstrip extends StatefulWidget {
  const PhotoDetailFilmstrip({
    required this.photos,
    required this.currentIndex,
    required this.onSelect,
    super.key,
  });

  final List<PhotoItem> photos;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  State<PhotoDetailFilmstrip> createState() => _PhotoDetailFilmstripState();
}

class _PhotoDetailFilmstripState extends State<PhotoDetailFilmstrip> {
  static const double _tileWidth = 40;
  static const double _tileHeight = 40;
  static const double _tileGap = 6;
  static const double _horizontalPadding = 16;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToCurrent(animate: false),
    );
  }

  @override
  void didUpdateWidget(covariant PhotoDetailFilmstrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrent({bool animate = true}) {
    if (!mounted || !_scrollController.hasClients) {
      return;
    }
    final viewport = _scrollController.position.viewportDimension;
    final itemExtent = _tileWidth + _tileGap;
    final target = (_horizontalPadding +
            widget.currentIndex * itemExtent -
            (viewport - _tileWidth) / 2)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    if (!animate) {
      _scrollController.jumpTo(target);
      return;
    }
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (duration == Duration.zero) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController.animateTo(
      target,
      duration: duration,
      curve: MotionToken.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.photos.length <= 1) {
      return const SizedBox.shrink();
    }
    final env = context.env;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = thumbnailDecodeWidth(_tileWidth, dpr);
    return SizedBox(
      height: 48,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: _horizontalPadding,
          vertical: 4,
        ),
        itemCount: widget.photos.length,
        separatorBuilder: (_, _) => const SizedBox(width: _tileGap),
        itemBuilder: (context, index) {
          final photo = widget.photos[index];
          final selected = index == widget.currentIndex;
          final thumb = photo.coverUrl;
          return Opacity(
            opacity: selected ? 1.0 : 0.55,
            alwaysIncludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onSelect(index),
              child: AnimatedContainer(
                duration: MotionToken.reduced(context, MotionToken.fast),
                width: _tileWidth,
                height: _tileHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected ? env.accent : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child:
                      thumb != null && thumb.isNotEmpty
                          ? CachedNetworkImage(
                            imageUrl: thumb,
                            cacheKey: 'viewer-filmstrip:${photo.id}',
                            memCacheWidth: decodeWidth,
                            fit: BoxFit.cover,
                            fadeInDuration: Duration.zero,
                            errorWidget:
                                (context, url, error) =>
                                    ColoredBox(color: env.surfaceTint),
                          )
                          : ColoredBox(color: env.surfaceTint),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
