import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';

/// 按 EXIF orientation（5–8 交换宽高）与快捷旋转次数计算照片有效展示宽高比。
///
/// 若已拿到解码后的真实位图宽高比 [decodedAspect]（服务端缩略图已按方向转正），
/// 优先采信真实解码结果，避免元数据缺失或 EXIF 未转正导致飞行中尺寸跳变。
double? effectivePhotoAspectRatio({
  int? width,
  int? height,
  int? orientation,
  int quarterTurns = 0,
  double? decodedAspect,
}) {
  double? baseAspect;
  if (decodedAspect != null && decodedAspect.isFinite && decodedAspect > 0) {
    baseAspect = decodedAspect;
  } else if (width != null && height != null && width > 0 && height > 0) {
    final exifSwapped =
        orientation != null && orientation >= 5 && orientation <= 8;
    baseAspect = exifSwapped ? height / width : width / height;
  }
  if (baseAspect == null || baseAspect <= 0) return null;
  return quarterTurns.isOdd ? 1.0 / baseAspect : baseAspect;
}

/// 舞台图片与飞行几何共用的 contain 目标矩形计算。
Rect photoStageImageRect(Rect stageBounds, double? aspectRatio) {
  if (stageBounds.isEmpty) return stageBounds;
  if (aspectRatio == null || !aspectRatio.isFinite || aspectRatio <= 0) {
    return stageBounds;
  }
  final imageHeight = math.min(
    stageBounds.height,
    stageBounds.width / aspectRatio,
  );
  final imageWidth = imageHeight * aspectRatio;
  final left = stageBounds.left + (stageBounds.width - imageWidth) / 2;
  final top = stageBounds.top + (stageBounds.height - imageHeight) / 2;
  return Rect.fromLTWH(left, top, imageWidth, imageHeight);
}

/// 共享元素原地飞行几何：舞台图片按最终尺寸布局，仅通过 Transform 与 inset 裁切
/// 模拟从来源瓦片平滑生长或退回，不触发逐帧重新布局。
@immutable
class PhotoFlightGeometry {
  const PhotoFlightGeometry({
    required this.source,
    required this.dest,
    this.sourceRadius = 0,
    this.destRadius = 4,
    this.startOffset = Offset.zero,
    this.startScale = 1.0,
  });

  /// 来源/目标瓦片的全局矩形。
  final Rect source;

  /// 舞台图片未变换时的全局矩形（contain 结果）。
  final Rect dest;

  final double sourceRadius;
  final double destRadius;

  /// 退出起飞时图片相对静止态的位移（下拉或缩放平移），进入时恒为 Offset.zero。
  final Offset startOffset;

  /// 退出起飞时图片相对静止态的缩放（下拉缩或放大倍率），进入时恒为 1.0。
  final double startScale;

  /// cover 缩放倍率：保证第 0 帧缩放后短边严丝合缝贴合瓦片，不露空边。
  double get s0 {
    if (dest.width <= 0 || dest.height <= 0) return 1.0;
    final sx = source.width / dest.width;
    final sy = source.height / dest.height;
    final m = math.max(sx, sy);
    return m.isFinite && m > 0 ? m : 1.0;
  }

  /// 瓦片中心与舞台图片中心的偏移差。
  Offset get d0 => source.center - dest.center;

  /// 瓦片裁切所需的内缩量（在缩放前坐标系中计算）。
  EdgeInsets get inset0 {
    final scale = s0;
    final ix = math.max(0.0, (dest.width - source.width / scale) / 2);
    final iy = math.max(0.0, (dest.height - source.height / scale) / 2);
    return EdgeInsets.symmetric(horizontal: ix, vertical: iy);
  }

  /// 计算 [t] ∈ [0, 1] 时的合成矩阵（t=0 位于瓦片，t=1 位于舞台/退出起点）。
  Matrix4 transformAt(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final scale = lerpDouble(s0, startScale, clamped)!;
    final dx = lerpDouble(d0.dx, startOffset.dx, clamped)!;
    final dy = lerpDouble(d0.dy, startOffset.dy, clamped)!;
    return Matrix4.translationValues(dx, dy, 0)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  /// 计算 [t] ∈ [0, 1] 时的裁切内缩量（t=0 裁成瓦片形状，t=1 无裁切）。
  EdgeInsets insetAt(double t) {
    final clamped = t.clamp(0.0, 1.0);
    return EdgeInsets.lerp(inset0, EdgeInsets.zero, clamped)!;
  }

  /// 先裁切再缩放，因此 t=0 的圆角需除以 s0 以在视觉上精确还原瓦片圆角。
  double radiusAt(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final scaledSourceRadius = s0 > 0 ? sourceRadius / s0 : sourceRadius;
    return lerpDouble(scaledSourceRadius, destRadius, clamped)!;
  }

  /// 计算 [t] ∈ [0, 1] 时图片经裁切与变换后在全局坐标系中的可见矩形（供测试校验）。
  Rect visibleRectAt(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final scale = lerpDouble(s0, startScale, clamped)!;
    final dx = lerpDouble(d0.dx, startOffset.dx, clamped)!;
    final dy = lerpDouble(d0.dy, startOffset.dy, clamped)!;
    final inset = insetAt(clamped);
    final clippedWidth = math.max(0.0, dest.width - inset.horizontal) * scale;
    final clippedHeight = math.max(0.0, dest.height - inset.vertical) * scale;
    final center = dest.center + Offset(dx, dy);
    return Rect.fromCenter(
      center: center,
      width: clippedWidth,
      height: clippedHeight,
    );
  }
}

/// 照片查看器原地转场作用域：向查看器内部同步分发单一时钟与三条透明度通道。
class PhotoViewerTransitionScope extends InheritedWidget {
  const PhotoViewerTransitionScope({
    required this.routeAnimation,
    required this.backdropOpacity,
    required this.chromeOpacity,
    required this.flightProgress,
    required this.request,
    required this.isReverse,
    required this.isInFlight,
    required this.skipExitFlight,
    required this.exitSnapshot,
    required super.child,
    super.key,
  });

  final Animation<double> routeAnimation;
  final Animation<double> backdropOpacity;
  final Animation<double> chromeOpacity;
  final Animation<double> flightProgress;
  final PhotoTransitionRequest request;
  final bool isReverse;
  final bool isInFlight;
  final bool skipExitFlight;
  final PhotoExitSnapshot? exitSnapshot;

  static PhotoViewerTransitionScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<PhotoViewerTransitionScope>();
  }

  static bool isInFlightOf(BuildContext context) {
    return maybeOf(context)?.isInFlight ?? false;
  }

  static Animation<double>? backdropOpacityOf(BuildContext context) {
    return maybeOf(context)?.backdropOpacity;
  }

  static Animation<double>? chromeOpacityOf(BuildContext context) {
    return maybeOf(context)?.chromeOpacity;
  }

  @override
  bool updateShouldNotify(covariant PhotoViewerTransitionScope oldWidget) {
    return routeAnimation != oldWidget.routeAnimation ||
        backdropOpacity != oldWidget.backdropOpacity ||
        chromeOpacity != oldWidget.chromeOpacity ||
        flightProgress != oldWidget.flightProgress ||
        request != oldWidget.request ||
        isReverse != oldWidget.isReverse ||
        isInFlight != oldWidget.isInFlight ||
        skipExitFlight != oldWidget.skipExitFlight ||
        exitSnapshot != oldWidget.exitSnapshot;
  }
}

/// 舞台照片原地飞行目标包装：始终保持恒定树深，落地后子 State 不重建。
class PhotoFlightTarget extends StatelessWidget {
  const PhotoFlightTarget({
    required this.photoId,
    required this.destRect,
    required this.destRadius,
    required this.child,
    super.key,
  });

  final String photoId;
  final Rect destRect;
  final double destRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = PhotoViewerTransitionScope.maybeOf(context);
    final activePhotoId =
        scope == null
            ? null
            : (scope.isReverse
                ? (scope.exitSnapshot?.photoId ?? scope.request.photoId)
                : scope.request.photoId);
    final matchesPhoto = scope != null && activePhotoId == photoId;
    final inFlight = matchesPhoto && scope.isInFlight;
    final skipExit = inFlight && scope.isReverse && scope.skipExitFlight;

    final Animation<double> driver =
        !inFlight
            ? kAlwaysCompleteAnimation
            : (skipExit ? scope.routeAnimation : scope.flightProgress);

    final PhotoFlightGeometry? geometry;
    if (inFlight && !skipExit) {
      final snapshot = scope.isReverse ? scope.exitSnapshot : null;
      final tileRect = snapshot?.destinationRect ?? scope.request.sourceRect;
      final tileRadius =
          snapshot?.destinationRadius ?? scope.request.sourceRadius;
      geometry = PhotoFlightGeometry(
        source: tileRect,
        dest: destRect,
        sourceRadius: tileRadius,
        destRadius: destRadius,
        startOffset: snapshot?.startOffset ?? Offset.zero,
        startScale: snapshot?.startScale ?? 1.0,
      );
    } else {
      geometry = null;
    }

    // 所有状态（飞行中、降级退场、静止态）保持完全相同的恒定树结构：
    // AnimatedBuilder -> Opacity -> Transform -> ClipRRect -> RepaintBoundary -> child
    // 保证飞行落地瞬间绝不触发子树卸载与重新解码。
    return AnimatedBuilder(
      animation: driver,
      child: RepaintBoundary(child: child),
      builder: (context, inner) {
        if (!inFlight) {
          return Opacity(
            opacity: 1.0,
            alwaysIncludeSemantics: true,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity(),
              child: ClipRRect(
                clipper: _InsetRRectClipper(
                  inset: EdgeInsets.zero,
                  radius: destRadius,
                ),
                clipBehavior: Clip.antiAlias,
                child: inner,
              ),
            ),
          );
        }

        if (skipExit) {
          final v = driver.value.clamp(0.0, 1.0);
          final scale = 0.92 + 0.08 * v;
          return Opacity(
            opacity: v,
            alwaysIncludeSemantics: true,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(scale, scale, 1.0),
              filterQuality: FilterQuality.medium,
              child: ClipRRect(
                clipper: _InsetRRectClipper(
                  inset: EdgeInsets.zero,
                  radius: destRadius,
                ),
                clipBehavior: Clip.antiAlias,
                child: inner,
              ),
            ),
          );
        }

        final t = driver.value.clamp(0.0, 1.0);
        final geo = geometry!;
        final inset = geo.insetAt(t);
        final radius = geo.radiusAt(t);
        return Opacity(
          opacity: 1.0,
          alwaysIncludeSemantics: true,
          child: Transform(
            alignment: Alignment.center,
            transform: geo.transformAt(t),
            filterQuality: FilterQuality.medium,
            child: ClipRRect(
              clipper: _InsetRRectClipper(inset: inset, radius: radius),
              clipBehavior: Clip.antiAlias,
              child: inner,
            ),
          ),
        );
      },
    );
  }
}

class _InsetRRectClipper extends CustomClipper<RRect> {
  const _InsetRRectClipper({required this.inset, required this.radius});

  final EdgeInsets inset;
  final double radius;

  @override
  RRect getClip(Size size) {
    final rect = inset.deflateRect(Offset.zero & size);
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  @override
  bool shouldReclip(covariant _InsetRRectClipper oldClipper) {
    return inset != oldClipper.inset || radius != oldClipper.radius;
  }
}
