import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/residual_chrome_colors.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_cover_image.dart';

/// 阅读条目封面：真实封面与纸感回退封面统一叠加书脊阴影（`.mr-spine`）与对角光泽（`.mr-sheen`），
/// 对齐原型 `Reader.tsx:43-47` + `reader.css:54-63`。
enum ReaderCoverSize { grid, small, row, large }

class ReaderBookCover extends StatefulWidget {
  const ReaderBookCover({
    required this.item,
    required this.size,
    this.zoomOnHover = false,
    this.thumbnailWidth,
    super.key,
  });

  final ReaderItem item;
  final ReaderCoverSize size;

  /// 悬停时封面图内容放大（Photos 照片卡同构的裁切缩放）：画幅钉死、
  /// 只放大内部像素；生成封面（无真实封面）不缩放。
  final bool zoomOnHover;

  /// 可选封面缩略图宽度；缺省时大封面用 600，其余网格/列表用 300。
  final int? thumbnailWidth;

  @override
  State<ReaderBookCover> createState() => _ReaderBookCoverState();
}

class _ReaderBookCoverState extends State<ReaderBookCover> {
  bool _hovered = false;

  static const List<(Color, Color)> _palettes =
      ReaderGeneratedCoverColors.palettes;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final size = widget.size;
    final palette = _palettes[item.title.hashCode.abs() % _palettes.length];
    final generated = _GeneratedCoverChrome(
      item: item,
      size: size,
      tone: palette.$1,
      ink: palette.$2,
    );
    if (!item.hasCover) {
      return generated;
    }
    final effectiveThumbnailWidth =
        widget.thumbnailWidth ?? (size == ReaderCoverSize.large ? 600 : 300);
    final image = Stack(
      fit: StackFit.expand,
      children: [
        AuthCoverImage(
          itemId: item.id,
          coverUrl: item.coverUrl,
          thumbnailWidth: effectiveThumbnailWidth,
          fit: BoxFit.cover,
          fallback: generated,
        ),
        const IgnorePointer(child: _BookCoverSpineAndSheen()),
      ],
    );
    if (!widget.zoomOnHover) {
      return image;
    }
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ClipRect(
        child: AnimatedScale(
          scale:
              _hovered && !MediaQuery.disableAnimationsOf(context) ? 1.05 : 1.0,
          duration: MotionToken.normal,
          curve: MotionToken.curve,
          child: image,
        ),
      ),
    );
  }
}

/// 书脊立体阴影（`.mr-spine`）与对角柔和光泽（`.mr-sheen`）。
class _BookCoverSpineAndSheen extends StatelessWidget {
  const _BookCoverSpineAndSheen();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Colors.black.withValues(alpha: 0.34),
                Colors.white.withValues(alpha: 0.16),
                Colors.black.withValues(alpha: 0.10),
                Colors.transparent,
              ],
              stops: const [0.0, 0.03, 0.07, 0.14],
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.20),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.22),
              ],
              stops: const [0.0, 0.38, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

/// 无封面条目的暖纸质编辑封面（对齐原型 `Reader.tsx:45-46`）。
class _GeneratedCoverChrome extends StatelessWidget {
  const _GeneratedCoverChrome({
    required this.item,
    required this.size,
    required this.tone,
    required this.ink,
  });

  final ReaderItem item;
  final ReaderCoverSize size;
  final Color tone;
  final Color ink;

  bool get _showTitle => size != ReaderCoverSize.row;

  @override
  Widget build(BuildContext context) {
    final lightTone = Color.lerp(tone, Colors.white, 0.12) ?? tone;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [lightTone, tone],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(child: _BookCoverSpineAndSheen()),
          if (_showTitle)
            Positioned(
              left: size == ReaderCoverSize.large ? 16 : 11,
              right: size == ReaderCoverSize.large ? 14 : 9,
              bottom: size == ReaderCoverSize.large ? 18 : 11,
              child: Text(
                item.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  color: ink,
                  // ignore: font_size_whitelist
                  fontSize: coverTitleFontSize,
                  height: 1.16,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
        ],
      ),
    );
  }

  double get coverTitleFontSize => switch (size) {
    ReaderCoverSize.large => 20,
    ReaderCoverSize.grid => 15,
    ReaderCoverSize.small => 13,
    ReaderCoverSize.row => 10,
  };
}
