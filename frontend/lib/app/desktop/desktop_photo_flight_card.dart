part of 'desktop_photo_transition.dart';

/// 飞行图层与圆角裁剪器。
///
/// 复用主库的运动曲线、锚点快照与封面组件，独立成 part 只为把
/// desktop_photo_transition.dart 压回源码行数棘轮以内。

/// 样例 `Photos.tsx:278` `clipPath: inset(vy vx round r)` 的硬件加速圆角矩形裁剪器：
/// 使用 `CustomClipper<RRect>` + `ClipRRect` 走 Skia/Impeller 快速路径，
/// 飞行图固定按目标尺寸布局一次，逐帧仅更新 GPU 矩阵与圆角裁剪，零重排零路径光栅化。
class _FlipInsetClipper extends CustomClipper<RRect> {
  const _FlipInsetClipper({
    required this.vx,
    required this.vy,
    required this.radius,
  });

  final double vx;
  final double vy;
  final double radius;

  @override
  RRect getClip(Size size) {
    final left = vx.clamp(0.0, size.width / 2);
    final top = vy.clamp(0.0, size.height / 2);
    final rect = Rect.fromLTRB(
      left,
      top,
      math.max(left, size.width - left),
      math.max(top, size.height - top),
    );
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  @override
  bool shouldReclip(_FlipInsetClipper oldClipper) =>
      oldClipper.vx != vx || oldClipper.vy != vy || oldClipper.radius != radius;
}

/// 独立飞行层：仅包裹单张照片的 GPU `Transform` + `ClipRRect`，
/// `RepaintBoundary(child: DesktopCover)` 经 `AnimatedBuilder.child` 缓存，
/// 全程零子树重建、零二次解码、零离屏全屏合成。
class _PhotoFlightCard extends StatelessWidget {
  const _PhotoFlightCard({
    required this.animation,
    required this.isReverse,
    required this.source,
    required this.target,
    required this.photoId,
    required this.coverUrl,
    required this.cacheWidth,
    this.fallbackCacheWidth,
  });

  final Animation<double> animation;
  final bool isReverse;
  final DesktopPhotoAnchorSnapshot source;
  final Rect target;
  final String photoId;
  final String coverUrl;

  /// 与舞台共用的终态解码宽度：起飞即按终态清晰度渲染，落地不换像素。
  final int? cacheWidth;

  /// 终态位图就绪前的兜底：网格里已经解码好的位图，命中 ImageCache 零等待。
  final int? fallbackCacheWidth;

  @override
  Widget build(BuildContext context) {
    // 样例 Photos.tsx:273-286 精确 FLIP 参数（只需在起飞前算一次）。
    final coverScale = math.max(
      source.rect.width / math.max(1.0, target.width),
      source.rect.height / math.max(1.0, target.height),
    );
    final startVx = math.max(
      0.0,
      (target.width - source.rect.width / coverScale) / 2.0,
    );
    final startVy = math.max(
      0.0,
      (target.height - source.rect.height / coverScale) / 2.0,
    );
    final startTx = source.rect.center.dx - target.center.dx;
    final startTy = source.rect.center.dy - target.center.dy;
    final startRadius = source.borderRadius / math.max(0.05, coverScale);
    const double endRadius = 4.0;

    const blank = ColoredBox(color: DesktopPalette.stageBlack);
    // 兜底层就是网格那张已解码位图：第一帧与卡片像素一致，不会再出现
    // 「黑色卡壳 → 图片突然出现」的起跳；终态位图随后在同一框内无缝替换。
    final warm =
        fallbackCacheWidth == null
            ? blank
            : DesktopCover(
              url: coverUrl,
              kind: DesktopCoverKind.network,
              fit: BoxFit.cover,
              fallback: blank,
              fallbackIcon: DesktopIcons.image,
              cacheKey: 'desktop-photo-$photoId',
              cacheWidth: fallbackCacheWidth,
            );
    final staticPhoto = RepaintBoundary(
      key: const ValueKey<String>('desktop-photo-flight-card'),
      child: DesktopCover(
        url: coverUrl,
        kind: DesktopCoverKind.network,
        fit: BoxFit.cover,
        fallback: warm,
        fallbackIcon: DesktopIcons.image,
        cacheKey: 'desktop-photo-$photoId',
        cacheWidth: cacheWidth,
      ),
    );

    return Positioned.fromRect(
      rect: target,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: animation,
            child: staticPhoto,
            builder: (context, child) {
              final rawT = animation.value.clamp(0.0, 1.0);
              // 样例 Photos.tsx:286,301：入场 cubic-bezier(.22,.8,.24,1)，
              // 退场 cubic-bezier(.4,0,.2,1) 柔和收束回网格卡片。
              final curvedT =
                  isReverse
                      ? (1.0 -
                              DesktopMotion.skeletonCurve.transform(1.0 - rawT))
                          .clamp(0.0, 1.0)
                      : DesktopMotion.ease.transform(rawT).clamp(0.0, 1.0);
              final curTx = ui.lerpDouble(startTx, 0.0, curvedT)!;
              final curTy = ui.lerpDouble(startTy, 0.0, curvedT)!;
              final curScale = ui.lerpDouble(coverScale, 1.0, curvedT)!;
              final curVx = ui.lerpDouble(startVx, 0.0, curvedT)!;
              final curVy = ui.lerpDouble(startVy, 0.0, curvedT)!;
              final curRadius = ui.lerpDouble(startRadius, endRadius, curvedT)!;
              final matrix = Matrix4.translationValues(curTx, curTy, 0.0)
                ..scaleByDouble(curScale, curScale, 1.0, 1.0);

              return Transform(
                alignment: Alignment.center,
                filterQuality: FilterQuality.medium,
                transform: matrix,
                child: ClipRRect(
                  clipper: _FlipInsetClipper(
                    vx: curVx,
                    vy: curVy,
                    radius: curRadius,
                  ),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
