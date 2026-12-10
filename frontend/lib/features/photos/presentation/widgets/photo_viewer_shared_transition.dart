import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_flight.dart';

/// 移动端照片查看器原地共享元素转场壳。
///
/// 对照原型 `PhotoViewer.tsx` 的 `fly()` 与 `photos.css`：
/// - 单一时钟：照片、背景与顶底栏共用路由动画 `widget.animation`，无双时钟漂移；
/// - 三条通道：背景（进 220ms / 退 340ms）、顶底栏（进 220ms / 退 150ms）、
///   照片几何（进 460ms / 退 360ms，`MotionToken.easeSmooth`）；
/// - 原地飞行：不再另画浮层副本，直接驱动查看器舞台上的真实图片，落地零换图。
class PhotoViewerSharedTransition extends StatefulWidget {
  const PhotoViewerSharedTransition({
    required this.animation,
    required this.request,
    required this.child,
    super.key,
  });

  final Animation<double> animation;
  final PhotoTransitionRequest request;
  final Widget child;

  @override
  State<PhotoViewerSharedTransition> createState() =>
      _PhotoViewerSharedTransitionState();
}

class _PhotoViewerSharedTransitionState
    extends State<PhotoViewerSharedTransition> {
  /// 进入 460ms 下背景与顶底栏 220ms 淡入区间。
  static const double _enterFadeEnd = 220 / 460;

  /// 退出 360ms 下背景 340ms 淡出、顶底栏 150ms 淡出起点（路由值从 1 降到 0）。
  static const double _exitBackdropStart = 1 - 340 / 360;
  static const double _exitChromeStart = 1 - 150 / 360;

  late CurvedAnimation _backdropBase;
  late CurvedAnimation _chromeBase;
  late CurvedAnimation _flightBase;

  /// 若进入中途被打断直接反向，记录打断时的路由动画值，避免曲线跳变。
  double? _interruptedReverseStart;

  @override
  void initState() {
    super.initState();
    _bindAnimations(widget.animation);
    widget.animation.addStatusListener(_handleAnimationStatus);
  }

  @override
  void didUpdateWidget(covariant PhotoViewerSharedTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_handleAnimationStatus);
      _disposeAnimations();
      _bindAnimations(widget.animation);
      widget.animation.addStatusListener(_handleAnimationStatus);
    }
  }

  void _bindAnimations(Animation<double> parent) {
    _backdropBase = CurvedAnimation(
      parent: parent,
      curve: const Interval(0, _enterFadeEnd, curve: Curves.ease),
      reverseCurve: const Interval(_exitBackdropStart, 1, curve: Curves.ease),
    );
    _chromeBase = CurvedAnimation(
      parent: parent,
      curve: const Interval(0, _enterFadeEnd, curve: Curves.ease),
      reverseCurve: const Interval(_exitChromeStart, 1, curve: Curves.ease),
    );
    _flightBase = CurvedAnimation(
      parent: parent,
      curve: MotionToken.easeSmooth,
      reverseCurve: MotionToken.easeSmooth.flipped,
    );
  }

  void _disposeAnimations() {
    _backdropBase.dispose();
    _chromeBase.dispose();
    _flightBase.dispose();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      final currentVal = widget.animation.value;
      _interruptedReverseStart =
          currentVal > 0.001 && currentVal < 0.999 ? currentVal : null;
      // 系统返回键未走 _closeViewer 时同步兜底，确保目标瓦片已测量并隐藏。
      PhotoTransitionRegistry.ensureExitPreparedSync(widget.request);
      if (mounted) setState(() {});
    } else if (status == AnimationStatus.dismissed) {
      _interruptedReverseStart = null;
      PhotoTransitionRegistry.setSourceHidden(widget.request, false);
      if (mounted) setState(() {});
    } else if (status == AnimationStatus.completed) {
      _interruptedReverseStart = null;
      if (mounted) setState(() {});
    } else if (status == AnimationStatus.forward) {
      _interruptedReverseStart = null;
      PhotoTransitionRegistry.setSourceHidden(widget.request, true);
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_handleAnimationStatus);
    _disposeAnimations();
    PhotoTransitionRegistry.complete(widget.request);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.animation.status;
    final isReverse =
        status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed;
    final isInFlight = status != AnimationStatus.completed;
    final snapshot = isReverse ? PhotoTransitionRegistry.exitSnapshot : null;
    final skipExitFlight = isReverse && (snapshot?.skipFlight ?? false);

    final startAlpha =
        isReverse ? (snapshot?.startBackdropAlpha ?? 1.0).clamp(0.0, 1.0) : 1.0;
    final Animation<double> effectiveBackdrop =
        startAlpha < 0.999
            ? _ScaledAnimation(_backdropBase, startAlpha)
            : _backdropBase;

    final interruptedStart = _interruptedReverseStart;
    final Animation<double> effectiveFlight =
        isReverse && interruptedStart != null
            ? _InterruptedReverseFlightAnimation(
              parent: widget.animation,
              startRouteValue: interruptedStart,
            )
            : _flightBase;

    // 禁用该路由内的隐式 Hero 匹配，杜绝与原地飞行双轨叠加。
    return HeroMode(
      enabled: false,
      child: PhotoViewerTransitionScope(
        routeAnimation: widget.animation,
        backdropOpacity: effectiveBackdrop,
        chromeOpacity: _chromeBase,
        flightProgress: effectiveFlight,
        request: widget.request,
        isReverse: isReverse,
        isInFlight: isInFlight,
        skipExitFlight: skipExitFlight,
        exitSnapshot: snapshot,
        child: IgnorePointer(
          ignoring: isInFlight,
          child: ExcludeSemantics(excluding: isInFlight, child: widget.child),
        ),
      ),
    );
  }
}

class _ScaledAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ScaledAnimation(this.parent, this.factor);

  @override
  final Animation<double> parent;

  final double factor;

  @override
  double get value => (parent.value * factor).clamp(0.0, 1.0);
}

/// 进入中途被打断直接退出时，按中断时的路由值归一化剩余退场进度，防止曲线突变。
class _InterruptedReverseFlightAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _InterruptedReverseFlightAnimation({
    required this.parent,
    required this.startRouteValue,
  });

  @override
  final Animation<double> parent;

  final double startRouteValue;

  @override
  double get value {
    if (startRouteValue <= 0) return 0;
    final startFlight = MotionToken.easeSmooth.transform(
      startRouteValue.clamp(0.0, 1.0),
    );
    final normalized = (parent.value / startRouteValue).clamp(0.0, 1.0);
    final curved = 1.0 - MotionToken.easeSmooth.transform(1.0 - normalized);
    return (startFlight * curved).clamp(0.0, 1.0);
  }
}
