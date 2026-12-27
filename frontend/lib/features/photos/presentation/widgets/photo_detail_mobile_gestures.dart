import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_flight.dart';

/// 退出查看器时手势舞台当前的实时变换与背景透明度快照。
@immutable
class PhotoStageDismissSnapshot {
  const PhotoStageDismissSnapshot({
    this.offset = Offset.zero,
    this.scale = 1.0,
    this.backdropAlpha = 1.0,
  });

  final Offset offset;
  final double scale;
  final double backdropAlpha;
}

/// 照片查看器单页手势舞台：双击 2.4x 缩放、缩放锁页与未缩放态纵向下拉关闭。
///
/// 缩放态（`scale > 1.01`）下开启 `InteractiveViewer` 拖拽并回调 [onZoomChanged]
/// 锁定外层 `PageView` 滚动，彻底消除缩放拖动与左右翻页冲突；
/// 未缩放态（`scale <= 1.01`）下关闭单指平移，放行左右翻页并响应纵向下拉关闭。
class PhotoDetailGestureStage extends StatefulWidget {
  const PhotoDetailGestureStage({
    required this.child,
    required this.backgroundColor,
    required this.onTapStage,
    required this.onDismiss,
    required this.onZoomChanged,
    this.zoomEnabled = true,
    this.quarterTurns = 0,
    this.doubleTapScaleResolver,
    this.backdrop,
    this.onLongPressStart,
    this.onLongPressEnd,
    this.onLongPressCancel,
    super.key,
  });

  final Widget child;
  final Color backgroundColor;
  final VoidCallback onTapStage;
  final ValueChanged<PhotoStageDismissSnapshot> onDismiss;
  final ValueChanged<bool> onZoomChanged;
  final bool zoomEnabled;
  final int quarterTurns;

  /// 按当前舞台与照片比例动态解析双击倍率（如长图/全景图双击铺满短边，标准图 2.4×）。
  final double Function(Size stageSize)? doubleTapScaleResolver;

  /// 可选氛围虚化背景层：下拉关闭与路由转场时同步淡出，消除松手黑闪。
  final Widget? backdrop;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressEndCallback? onLongPressEnd;
  final VoidCallback? onLongPressCancel;

  @override
  State<PhotoDetailGestureStage> createState() =>
      PhotoDetailGestureStageState();
}

class PhotoDetailGestureStageState extends State<PhotoDetailGestureStage>
    with TickerProviderStateMixin {
  static const double _zoomedThreshold = 1.01;
  static const double _doubleTapScale = 2.4;
  static const double _dismissDistanceThreshold = 110;
  static const double _dismissVelocityThreshold = 650;
  static const double _dragProgressExtent = 240;

  late final TransformationController _transformController =
      TransformationController()..addListener(_handleTransformChanged);

  late final AnimationController _zoomAnimController = AnimationController(
    vsync: this,
  );
  Animation<Matrix4>? _zoomAnimation;

  late final AnimationController _dragResetController = AnimationController(
    vsync: this,
  );
  Animation<double>? _dragResetAnimation;

  bool _isZoomed = false;
  double _dragOffset = 0;
  bool _dismissing = false;
  Offset? _doubleTapLocalPosition;

  /// 读取当前照片相对静止中心态的位移、缩放与背景透明度（供点关闭按钮时使用）。
  PhotoStageDismissSnapshot readSnapshot() {
    final progress = (_dragOffset.abs() / _dragProgressExtent).clamp(0.0, 1.0);
    final bgAlpha = (1.0 - progress * 0.72).clamp(0.0, 1.0);
    final dragScale = 1.0 - progress * 0.18;

    final matrix = _transformController.value;
    final zoomScale = matrix.getMaxScaleOnAxis();
    var zoomCenterOffset = Offset.zero;
    if (zoomScale > _zoomedThreshold) {
      final ro = context.findRenderObject();
      if (ro is RenderBox && ro.hasSize) {
        final center = ro.size.center(Offset.zero);
        final transformedCenter = MatrixUtils.transformPoint(matrix, center);
        zoomCenterOffset = transformedCenter - center;
      }
    }
    return PhotoStageDismissSnapshot(
      offset: Offset(zoomCenterOffset.dx, zoomCenterOffset.dy + _dragOffset),
      scale: dragScale * zoomScale,
      backdropAlpha: bgAlpha,
    );
  }

  @override
  void didUpdateWidget(covariant PhotoDetailGestureStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quarterTurns != widget.quarterTurns) {
      _zoomAnimController.stop();
      if (_isZoomed) {
        _isZoomed = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onZoomChanged(false);
          }
        });
      }
      _transformController.value = Matrix4.identity();
    }
  }

  @override
  void dispose() {
    _transformController
      ..removeListener(_handleTransformChanged)
      ..dispose();
    _zoomAnimController.dispose();
    _dragResetController.dispose();
    super.dispose();
  }

  void _handleTransformChanged() {
    final scale = _transformController.value.getMaxScaleOnAxis();
    final zoomed = scale > _zoomedThreshold;
    if (zoomed != _isZoomed) {
      setState(() => _isZoomed = zoomed);
      widget.onZoomChanged(zoomed);
    }
  }

  void _animateTransformTo(Matrix4 target) {
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (duration == Duration.zero) {
      _zoomAnimController.stop();
      _transformController.value = target;
      return;
    }
    _zoomAnimController.duration = duration;
    _zoomAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _zoomAnimController, curve: MotionToken.curve),
    );
    _zoomAnimController
      ..removeListener(_applyZoomAnimation)
      ..addListener(_applyZoomAnimation)
      ..forward(from: 0);
  }

  void _applyZoomAnimation() {
    final value = _zoomAnimation?.value;
    if (value != null) {
      _transformController.value = value;
    }
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _doubleTapLocalPosition = details.localPosition;
  }

  void _handleDoubleTap() {
    if (!widget.zoomEnabled) {
      return;
    }
    if (_isZoomed) {
      _animateTransformTo(Matrix4.identity());
      return;
    }
    final focal = _doubleTapLocalPosition ?? Offset.zero;
    final box = context.findRenderObject() as RenderBox?;
    final stageSize =
        box?.hasSize == true ? box!.size : MediaQuery.sizeOf(context);
    final doubleTapScale = (widget.doubleTapScaleResolver?.call(stageSize) ??
            _doubleTapScale)
        .clamp(1.25, 4.5);
    final minTx = -stageSize.width * (doubleTapScale - 1);
    final minTy = -stageSize.height * (doubleTapScale - 1);
    // 夹紧双击放大后的平移边界，防止双击画面边缘时照片偏出舞台。
    final tx = (-focal.dx * (doubleTapScale - 1)).clamp(minTx, 0.0);
    final ty = (-focal.dy * (doubleTapScale - 1)).clamp(minTy, 0.0);
    final target =
        Matrix4.identity()
          ..translateByDouble(tx, ty, 0.0, 1.0)
          ..scaleByDouble(doubleTapScale, doubleTapScale, 1.0, 1.0);
    _animateTransformTo(target);
  }

  void _handleVerticalDragStart(DragStartDetails details) {
    if (_isZoomed || _dismissing) {
      return;
    }
    _dragResetController.stop();
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    if (_isZoomed || _dismissing) {
      return;
    }
    // 支持上下双向滑动关闭查看器（对齐原型 PhotoViewer.tsx）。
    final next = (_dragOffset + details.delta.dy).clamp(-480.0, 480.0);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    if (_isZoomed || _dragOffset == 0 || _dismissing) {
      return;
    }
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffset.abs() >= _dismissDistanceThreshold ||
        velocity.abs() >= _dismissVelocityThreshold) {
      final snapshot = readSnapshot();
      // 不再重置 _dragOffset 为 0：保持下拉末帧位置直到退场路由接管变换，
      // 彻底消除松手瞬间图片和背景先弹回原位再起飞的跳帧感。
      setState(() => _dismissing = true);
      widget.onDismiss(snapshot);
      return;
    }
    _resetVerticalDrag();
  }

  void _resetVerticalDrag() {
    if (_dragOffset == 0 || _dismissing) {
      return;
    }
    final duration = MotionToken.reduced(context, MotionToken.fast);
    if (duration == Duration.zero) {
      setState(() => _dragOffset = 0);
      return;
    }
    _dragResetController.duration = duration;
    _dragResetAnimation = Tween<double>(begin: _dragOffset, end: 0).animate(
      CurvedAnimation(parent: _dragResetController, curve: MotionToken.curve),
    );
    _dragResetController
      ..removeListener(_applyDragReset)
      ..addListener(_applyDragReset)
      ..forward(from: 0);
  }

  void _applyDragReset() {
    final value = _dragResetAnimation?.value;
    if (value != null && mounted) {
      setState(() => _dragOffset = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = PhotoViewerTransitionScope.maybeOf(context);
    final handedOverToExitFlight =
        scope != null && scope.isReverse && !scope.skipExitFlight;

    // 退场飞行接管后，将手势舞台自身的下拉位移、缩放与 InteractiveViewer 矩阵归零，
    // 由 PhotoFlightTarget 统一从快照起点平滑飞回目标瓦片，避免双重变换。
    if (handedOverToExitFlight &&
        _transformController.value != Matrix4.identity()) {
      _transformController.value = Matrix4.identity();
    }

    final progress = (_dragOffset.abs() / _dragProgressExtent).clamp(0.0, 1.0);
    final gestureBgAlpha =
        handedOverToExitFlight ? 1.0 : (1.0 - progress * 0.72).clamp(0.0, 1.0);
    final effectiveDragOffset = handedOverToExitFlight ? 0.0 : _dragOffset;
    final effectiveDragScale =
        handedOverToExitFlight ? 1.0 : (1.0 - progress * 0.18);

    final content =
        widget.zoomEnabled
            ? InteractiveViewer(
              transformationController: _transformController,
              minScale: 1,
              maxScale: 5,
              panEnabled: _isZoomed && !handedOverToExitFlight,
              clipBehavior: Clip.hardEdge,
              child: widget.child,
            )
            : widget.child;

    final backdropAnim = scope?.backdropOpacity;

    Widget buildBackgroundLayer(double routeBackdropAlpha) {
      final combinedAlpha = (gestureBgAlpha * routeBackdropAlpha).clamp(
        0.0,
        1.0,
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (widget.backdrop != null)
            Positioned.fill(
              child: ExcludeSemantics(
                child: Opacity(opacity: combinedAlpha, child: widget.backdrop),
              ),
            ),
          if (widget.backgroundColor.a > 0)
            Positioned.fill(
              child: ColoredBox(
                color: widget.backgroundColor.withValues(alpha: combinedAlpha),
              ),
            ),
        ],
      );
    }

    return Listener(
      onPointerCancel: (_) => _resetVerticalDrag(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (backdropAnim != null)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: backdropAnim,
                builder:
                    (context, _) => buildBackgroundLayer(
                      backdropAnim.value.clamp(0.0, 1.0),
                    ),
              ),
            )
          else
            Positioned.fill(child: buildBackgroundLayer(1.0)),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: widget.onTapStage,
              onDoubleTapDown: widget.zoomEnabled ? _handleDoubleTapDown : null,
              onDoubleTap: widget.zoomEnabled ? _handleDoubleTap : null,
              onLongPressStart: widget.onLongPressStart,
              onLongPressEnd: widget.onLongPressEnd,
              onLongPressCancel: widget.onLongPressCancel,
              onVerticalDragStart: _isZoomed ? null : _handleVerticalDragStart,
              onVerticalDragUpdate:
                  _isZoomed ? null : _handleVerticalDragUpdate,
              onVerticalDragEnd: _isZoomed ? null : _handleVerticalDragEnd,
              onVerticalDragCancel: _resetVerticalDrag,
              child: Transform.translate(
                offset: Offset(0, effectiveDragOffset),
                child: Transform.scale(
                  scale: effectiveDragScale,
                  child: content,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
