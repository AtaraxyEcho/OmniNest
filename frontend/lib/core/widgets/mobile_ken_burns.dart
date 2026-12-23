import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 移动端 Hero 慢速 Ken Burns 平移与微放大容器（对齐原型 40s 周期 `1.0 -> 1.12`）。
///
/// 在系统开启减少动态效果、低性能模式或显式暂停时保持静止首帧，避免后台帧耗时。
class MobileKenBurns extends StatefulWidget {
  const MobileKenBurns({
    required this.child,
    this.paused = false,
    this.maxScale = 1.12,
    super.key,
  });

  /// 仅测试用开关：覆盖测试绑定下的持续循环抑制，便于单独验证帧插值。
  @visibleForTesting
  static bool forceEnableForTest = false;

  final Widget child;
  final bool paused;
  final double maxScale;

  @override
  State<MobileKenBurns> createState() => _MobileKenBurnsState();
}

class _MobileKenBurnsState extends State<MobileKenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _suppressedInTest =>
      WidgetsBinding.instance is! WidgetsFlutterBinding &&
      !MobileKenBurns.forceEnableForTest;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: MotionToken.kenBurns,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant MobileKenBurns oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paused != widget.paused) {
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    final disabled =
        _suppressedInTest ||
        widget.paused ||
        MotionToken.prefersReduced(context) ||
        LowPerfScope.isLowPerf(context);
    if (disabled) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      return;
    }
    if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_suppressedInTest ||
        MotionToken.prefersReduced(context) ||
        LowPerfScope.isLowPerf(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = Curves.easeInOut.transform(_controller.value);
            final scale = 1.0 + (widget.maxScale - 1.0) * t;
            final dx = -6.0 * t;
            final dy = -4.0 * t;
            return Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.scale(scale: scale, child: child),
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}
