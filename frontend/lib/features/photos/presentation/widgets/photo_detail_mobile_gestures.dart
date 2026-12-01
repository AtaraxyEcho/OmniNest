import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 照片查看器单页手势舞台：双击 2.5x 缩放、缩放锁页与未缩放态纵向下拉关闭。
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
    this.onLongPressStart,
    this.onLongPressEnd,
    this.onLongPressCancel,
    super.key,
  });

  final Widget child;
  final Color backgroundColor;
  final VoidCallback onTapStage;
  final VoidCallback onDismiss;
  final ValueChanged<bool> onZoomChanged;
  final bool zoomEnabled;
  final int quarterTurns;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressEndCallback? onLongPressEnd;
  final VoidCallback? onLongPressCancel;

  @override
  State<PhotoDetailGestureStage> createState() =>
      _PhotoDetailGestureStageState();
}

class _PhotoDetailGestureStageState extends State<PhotoDetailGestureStage>
    with TickerProviderStateMixin {
  static const double _zoomedThreshold = 1.01;
  static const double _doubleTapScale = 2.5;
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
  Offset? _doubleTapLocalPosition;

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
    final tx = -focal.dx * (_doubleTapScale - 1);
    final ty = -focal.dy * (_doubleTapScale - 1);
    final target =
        Matrix4.identity()
          ..translateByDouble(tx, ty, 0.0, 1.0)
          ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1.0, 1.0);
    _animateTransformTo(target);
  }

  void _handleVerticalDragStart(DragStartDetails details) {
    if (_isZoomed) {
      return;
    }
    _dragResetController.stop();
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    if (_isZoomed) {
      return;
    }
    final next = (_dragOffset + details.delta.dy).clamp(0.0, 480.0);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    if (_isZoomed || _dragOffset <= 0) {
      return;
    }
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffset >= _dismissDistanceThreshold ||
        velocity >= _dismissVelocityThreshold) {
      widget.onDismiss();
      if (mounted) {
        setState(() => _dragOffset = 0);
      }
      return;
    }
    _resetVerticalDrag();
  }

  void _resetVerticalDrag() {
    if (_dragOffset == 0) {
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
    final progress = (_dragOffset / _dragProgressExtent).clamp(0.0, 1.0);
    final bgAlpha = (1.0 - progress * 0.72).clamp(0.0, 1.0);
    final dragScale = 1.0 - progress * 0.18;

    final content =
        widget.zoomEnabled
            ? InteractiveViewer(
              transformationController: _transformController,
              minScale: 1,
              maxScale: 5,
              panEnabled: _isZoomed,
              clipBehavior: Clip.hardEdge,
              child: widget.child,
            )
            : widget.child;

    return Listener(
      onPointerCancel: (_) => _resetVerticalDrag(),
      child: ColoredBox(
        color: widget.backgroundColor.withValues(alpha: bgAlpha),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: widget.onTapStage,
          onDoubleTapDown: widget.zoomEnabled ? _handleDoubleTapDown : null,
          onDoubleTap: widget.zoomEnabled ? _handleDoubleTap : null,
          onLongPressStart: widget.onLongPressStart,
          onLongPressEnd: widget.onLongPressEnd,
          onLongPressCancel: widget.onLongPressCancel,
          onVerticalDragStart: _isZoomed ? null : _handleVerticalDragStart,
          onVerticalDragUpdate: _isZoomed ? null : _handleVerticalDragUpdate,
          onVerticalDragEnd: _isZoomed ? null : _handleVerticalDragEnd,
          onVerticalDragCancel: _resetVerticalDrag,
          child: Transform.translate(
            offset: Offset(0, _dragOffset),
            child: Transform.scale(scale: dragScale, child: content),
          ),
        ),
      ),
    );
  }
}
