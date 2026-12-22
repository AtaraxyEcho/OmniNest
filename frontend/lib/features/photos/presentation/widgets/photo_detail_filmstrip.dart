import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_thumb_image.dart';

/// 查看器底部轻量化缩略胶片条（Filmstrip）。
///
/// 对齐原型 `photos.css:145-148, 204-206, 239`：数量较少时居中排布，溢出时水平滚动，
/// 复用网格缩略图缓存键避免平板胶片条空框闪烁。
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
  static const double _horizontalPadding = 16;

  final ScrollController _scrollController = ScrollController();

  bool _isTablet(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= 700 && size.height >= 540;
  }

  bool _isPhoneLandscape(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.height <= 480 && size.width > size.height;
  }

  double _tileSizeFor(BuildContext context) {
    if (!MobileShellScope.isHosted(context)) {
      return 40;
    }
    if (_isTablet(context)) {
      return 52;
    }
    if (_isPhoneLandscape(context)) {
      return 36;
    }
    return 44;
  }

  double _outerRadiusFor(BuildContext context) {
    if (!MobileShellScope.isHosted(context)) {
      return 6;
    }
    if (_isTablet(context)) {
      return 12;
    }
    if (_isPhoneLandscape(context)) {
      return 8;
    }
    return 10;
  }

  double _gapFor(BuildContext context) => _isTablet(context) ? 8.0 : 6.0;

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
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) {
      return;
    }
    final tileWidth = _tileSizeFor(context);
    final gap = _gapFor(context);
    final viewport = _scrollController.position.viewportDimension;
    final itemExtent = tileWidth + gap;
    final target = (_horizontalPadding +
            widget.currentIndex * itemExtent -
            (viewport - tileWidth) / 2)
        .clamp(0.0, maxExtent);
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
    final tileSize = _tileSizeFor(context);
    final outerRadius = _outerRadiusFor(context);
    final innerRadius = (outerRadius - 2).clamp(2.0, outerRadius);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth = thumbnailDecodeWidth(tileSize, dpr);
    final isTablet = _isTablet(context);
    final gap = _gapFor(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isTablet ? 640.0 : double.infinity,
        ),
        child: SizedBox(
          height: tileSize + 8,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: _horizontalPadding,
                  vertical: 4,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: (constraints.maxWidth - _horizontalPadding * 2)
                        .clamp(0.0, double.infinity),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (
                        var index = 0;
                        index < widget.photos.length;
                        index++
                      ) ...[
                        if (index > 0) SizedBox(width: gap),
                        _FilmstripTile(
                          photo: widget.photos[index],
                          selected: index == widget.currentIndex,
                          tileSize: tileSize,
                          outerRadius: outerRadius,
                          innerRadius: innerRadius,
                          decodeWidth: decodeWidth,
                          accentColor: env.accent,
                          fallbackColor: env.surfaceTint,
                          onTap: () => widget.onSelect(index),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FilmstripTile extends StatelessWidget {
  const _FilmstripTile({
    required this.photo,
    required this.selected,
    required this.tileSize,
    required this.outerRadius,
    required this.innerRadius,
    required this.decodeWidth,
    required this.accentColor,
    required this.fallbackColor,
    required this.onTap,
  });

  final PhotoItem photo;
  final bool selected;
  final double tileSize;
  final double outerRadius;
  final double innerRadius;
  final int decodeWidth;
  final Color accentColor;
  final Color fallbackColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final thumbUrl =
        photo.coverUrl?.isNotEmpty == true ? photo.coverUrl : photo.sourceUrl;
    final cacheKey =
        photo.coverUrl?.isNotEmpty == true
            ? photo.coverCacheKey
            : photo.sourceCacheKey;
    return Opacity(
      opacity: selected ? 1.0 : 0.55,
      alwaysIncludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          width: tileSize,
          height: tileSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(outerRadius),
            border: Border.all(
              color: selected ? accentColor : Colors.transparent,
              width: 2,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(innerRadius),
            child:
                thumbUrl != null && thumbUrl.isNotEmpty
                    ? PhotoThumbImage(
                      imageUrl: thumbUrl,
                      cacheKey: cacheKey,
                      memCacheWidth: decodeWidth,
                      fit: BoxFit.cover,
                    )
                    : ColoredBox(color: fallbackColor),
          ),
        ),
      ),
    );
  }
}
