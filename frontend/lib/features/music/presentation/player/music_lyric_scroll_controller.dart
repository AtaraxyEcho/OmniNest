import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// 歌词滚动专用控制器：提供速度连续的物理弹簧跟随与桌面端平滑滚轮阻尼。
///
/// 相比 `ScrollController.animateTo`（重定位时丢弃速度且与用户拖拽存在标志位竞态），
/// 通过自定义 [ScrollPosition] 启动 `shouldIgnorePointer: false` 的
/// [BallisticScrollActivity]：
/// - 连续换句或快进时继承当前实时滚动速度平滑重定向，无顿挫停顿；
/// - 动画进行中仍完整响应点击与拖拽，用户手指/触控板/滚轮介入立即中断自动跟随；
/// - 桌面端启用 [smoothWheelScroll] 时，离散鼠标滚轮自动转为高速阻尼弹簧推进，
///   消除 Windows/Linux 滚轮一格一跳的生硬感。
class LyricScrollController extends ScrollController {
  LyricScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
    this.onUserScrollInterrupt,
    this.smoothWheelScroll = false,
  });

  /// 用户拖拽、触控板、滚轮或滚动条主动介入时回调。
  final VoidCallback? onUserScrollInterrupt;

  /// 是否对离散鼠标滚轮（|delta| >= 15px）启用平滑弹簧阻尼。
  final bool smoothWheelScroll;

  /// 歌词换句临界阻尼弹簧（自然收束约 350–450ms，无过冲晃动）。
  static const SpringDescription followSpring = SpringDescription(
    mass: 1.0,
    stiffness: 185.0,
    damping: 27.2,
  );

  /// 桌面端鼠标滚轮平滑阻尼弹簧（更跟手，收束约 180–220ms）。
  static const SpringDescription wheelSpring = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 35.8,
  );

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _LyricScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
      onUserScrollInterrupt: onUserScrollInterrupt,
      smoothWheelScroll: smoothWheelScroll,
    );
  }

  _LyricScrollPosition? get _lyricPosition {
    if (!hasClients) {
      return null;
    }
    final pos = position;
    return pos is _LyricScrollPosition ? pos : null;
  }

  /// 当前是否正处于程序化歌词跟随弹簧动画中。
  bool get isProgrammaticFollowing =>
      _lyricPosition?._isProgrammaticSpring ?? false;

  /// 以速度连续的物理弹簧滚向 [target]；减弱动效或 [animate] 为 false 时直接落位。
  void scrollToTarget(
    double target, {
    required bool animate,
    SpringDescription spring = followSpring,
  }) {
    final pos = _lyricPosition;
    if (pos == null) {
      return;
    }
    pos.scrollToTarget(target, animate: animate, spring: spring);
  }

  /// 桌面端离散滚轮平滑增量滚动：累加目标偏移并以高速阻尼弹簧平滑推进。
  void scrollBySmoothWheel(double delta, {required bool reduceMotion}) {
    final pos = _lyricPosition;
    if (pos == null || delta == 0) {
      return;
    }
    pos.scrollBySmoothWheel(delta, reduceMotion: reduceMotion);
  }

  /// 清除累积的滚轮目标（例如切歌或点击「回到当前」时）。
  void resetWheelTarget() {
    _lyricPosition?.resetWheelTarget();
  }
}

class _LyricScrollPosition extends ScrollPositionWithSingleContext {
  _LyricScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
    this.onUserScrollInterrupt,
    required this.smoothWheelScroll,
  });

  final VoidCallback? onUserScrollInterrupt;
  final bool smoothWheelScroll;

  bool _isProgrammaticSpring = false;
  bool _startingInternalActivity = false;
  double? _wheelTarget;

  void scrollToTarget(
    double target, {
    required bool animate,
    required SpringDescription spring,
  }) {
    if (!hasContentDimensions) {
      return;
    }
    _wheelTarget = null;
    final clamped = target.clamp(minScrollExtent, maxScrollExtent).toDouble();
    final currentVelocity = activity?.velocity ?? 0.0;
    if ((pixels - clamped).abs() < 0.5 && currentVelocity.abs() < 1.0) {
      return;
    }
    if (!animate) {
      _runInternalActivity(() {
        _isProgrammaticSpring = false;
        jumpTo(clamped);
      });
      return;
    }
    final simulation = SpringSimulation(
      spring,
      pixels,
      clamped,
      currentVelocity,
      tolerance: const Tolerance(distance: 0.5, velocity: 1.0),
    );
    _runInternalActivity(() {
      _isProgrammaticSpring = true;
      beginActivity(
        _SpringLyricScrollActivity(this, simulation, context.vsync, false),
      );
    });
  }

  void scrollBySmoothWheel(double delta, {required bool reduceMotion}) {
    if (!hasContentDimensions) {
      return;
    }
    final base = _wheelTarget ?? pixels;
    final clamped =
        (base + delta).clamp(minScrollExtent, maxScrollExtent).toDouble();
    _wheelTarget = clamped;
    if ((pixels - clamped).abs() < 0.5) {
      _wheelTarget = null;
      return;
    }
    if (reduceMotion) {
      _wheelTarget = null;
      jumpTo(clamped);
      return;
    }
    final currentVelocity = activity?.velocity ?? 0.0;
    final simulation = SpringSimulation(
      LyricScrollController.wheelSpring,
      pixels,
      clamped,
      currentVelocity,
      tolerance: const Tolerance(distance: 0.5, velocity: 1.0),
    );
    _runInternalActivity(() {
      _isProgrammaticSpring = false;
      beginActivity(
        _SpringLyricScrollActivity(this, simulation, context.vsync, false),
      );
    });
  }

  void resetWheelTarget() {
    _wheelTarget = null;
  }

  void _runInternalActivity(VoidCallback action) {
    _startingInternalActivity = true;
    try {
      action();
    } finally {
      _startingInternalActivity = false;
    }
  }

  @override
  void pointerScroll(double delta) {
    if (delta == 0) {
      return;
    }
    _isProgrammaticSpring = false;
    onUserScrollInterrupt?.call();
    // 桌面端离散鼠标滚轮（典型步长 >= 15px）改由平滑阻尼弹簧推进；
    // macOS 触控板微增量（< 15px）保留 1:1 原生跟手。
    final notificationCtx = context.notificationContext;
    final reduceMotion =
        notificationCtx != null &&
        (MediaQuery.maybeDisableAnimationsOf(notificationCtx) ?? false);
    if (smoothWheelScroll && delta.abs() >= 15.0 && !reduceMotion) {
      scrollBySmoothWheel(delta, reduceMotion: false);
      return;
    }
    _wheelTarget = null;
    super.pointerScroll(delta);
  }

  @override
  void beginActivity(ScrollActivity? newActivity) {
    final wasProgrammatic = _isProgrammaticSpring;
    if (!_startingInternalActivity) {
      _isProgrammaticSpring = false;
      if (newActivity is! BallisticScrollActivity) {
        _wheelTarget = null;
      }
      // 非内部切换且切到用户拖拽/驻留活动时，通知宿主立即暂停自动跟随。
      if (wasProgrammatic &&
          (newActivity is DragScrollActivity ||
              newActivity is HoldScrollActivity)) {
        onUserScrollInterrupt?.call();
      }
    }
    super.beginActivity(newActivity);
  }
}

/// 专用于歌词弹簧跟随与平滑滚轮的滚动活动：
/// 变高 `ListView.builder` 滚动期间新行进入视口会微调 `maxScrollExtent`，
/// 覆写 [applyNewDimensions] 避免父类默认 `delegate.goBallistic(velocity)`
/// 在初速度为 0 时把弹簧动画直接掐停。
class _SpringLyricScrollActivity extends BallisticScrollActivity {
  _SpringLyricScrollActivity(
    super.delegate,
    super.simulation,
    super.vsync,
    super.shouldIgnorePointer,
  );

  @override
  void applyNewDimensions() {}
}
