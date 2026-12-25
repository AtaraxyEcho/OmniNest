import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/router.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 全屏播控页跟手下拉收起手势控制器。
///
/// 对接 `MobileNowPlayingTransitionScope.maybeControllerOf(context)`：
/// - 拖拽过程实时驱动路由 `controller.value`；
/// - 松手时若 `value < 0.78` 或下拉速度 `velocity > 480` 触发 `onClose()` 平滑收尾；
/// - 否则按 `MotionToken.reduced(context, MotionToken.pageSwitch)` 弹回 `1.0`；
/// - 歌词页仅头部拖拽区或歌词列表滚至顶时响应，不与歌词纵向滚动冲突。
class MusicMobileNowPlayingPullController {
  MusicMobileNowPlayingPullController({required this.onClose});

  static const double dismissValueThreshold = 0.78;
  static const double dismissVelocityThreshold = 480;
  static const double fallbackFlingVelocity = 240;

  final VoidCallback onClose;

  bool _dragging = false;

  void handleDragStart({
    required BuildContext context,
    required bool allowDrag,
  }) {
    if (!allowDrag) {
      _dragging = false;
      return;
    }
    final controller = MobileNowPlayingTransitionScope.maybeControllerOf(
      context,
    );
    if (controller == null) {
      return;
    }
    if (controller.isAnimating) {
      controller.stop();
    }
    _dragging = true;
  }

  void handleDragUpdate({
    required BuildContext context,
    required DragUpdateDetails details,
    required bool allowDrag,
  }) {
    final delta = details.primaryDelta ?? 0;
    final controller = MobileNowPlayingTransitionScope.maybeControllerOf(
      context,
    );
    if (!_dragging) {
      if (!allowDrag || delta <= 0 || controller == null) {
        return;
      }
      if (controller.isAnimating) {
        controller.stop();
      }
      _dragging = true;
    }
    if (controller == null) {
      return;
    }
    final height = MediaQuery.sizeOf(context).height;
    if (height <= 0) {
      return;
    }
    final nextValue = (controller.value - delta / height).clamp(0.0, 1.0);
    controller.value = nextValue;
  }

  void handleDragEnd({
    required BuildContext context,
    required DragEndDetails details,
    required bool allowDrag,
  }) {
    final velocity = details.primaryVelocity ?? 0;
    final controller = MobileNowPlayingTransitionScope.maybeControllerOf(
      context,
    );
    if (controller == null) {
      _dragging = false;
      if (allowDrag && velocity > fallbackFlingVelocity) {
        onClose();
      }
      return;
    }
    if (!_dragging) {
      if (allowDrag && velocity > dismissVelocityThreshold) {
        onClose();
      }
      return;
    }
    _dragging = false;
    if (controller.value < dismissValueThreshold ||
        velocity > dismissVelocityThreshold) {
      onClose();
      return;
    }
    _snapBack(context, controller);
  }

  void handleDragCancel(BuildContext context) {
    if (!_dragging) {
      return;
    }
    _dragging = false;
    final controller = MobileNowPlayingTransitionScope.maybeControllerOf(
      context,
    );
    if (controller != null && controller.value < 1.0) {
      _snapBack(context, controller);
    }
  }

  void _snapBack(BuildContext context, AnimationController controller) {
    final duration = MotionToken.reduced(context, MotionToken.pageSwitch);
    if (duration == Duration.zero) {
      controller.value = 1.0;
      return;
    }
    unawaited(
      controller.animateTo(1.0, duration: duration, curve: MotionToken.curve),
    );
  }
}

/// 包装全屏播控区域的跟手下拉收起手势容器。
class MusicMobileNowPlayingPullDetector extends StatelessWidget {
  const MusicMobileNowPlayingPullDetector({
    required this.pullController,
    required this.allowDrag,
    required this.child,
    super.key,
  });

  final MusicMobileNowPlayingPullController pullController;
  final bool allowDrag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // allowDrag 为 false 时不注册垂直拖拽回调，避免空转 VerticalDragGestureRecognizer
    // 在手势竞技场抢夺斜向 PageView 翻页手势。
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart:
          allowDrag
              ? (_) => pullController.handleDragStart(
                context: context,
                allowDrag: allowDrag,
              )
              : null,
      onVerticalDragUpdate:
          allowDrag
              ? (details) => pullController.handleDragUpdate(
                context: context,
                details: details,
                allowDrag: allowDrag,
              )
              : null,
      onVerticalDragEnd:
          allowDrag
              ? (details) => pullController.handleDragEnd(
                context: context,
                details: details,
                allowDrag: allowDrag,
              )
              : null,
      onVerticalDragCancel:
          allowDrag ? () => pullController.handleDragCancel(context) : null,
      child: child,
    );
  }
}
