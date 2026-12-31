import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 桌面滚轮平滑插值活跃态共享标记：
/// 滚轮高速滚过长列表/照片墙时，静止光标下方每秒会扫过数十行/卡片，
/// 供悬停控件在活跃滚动期间跳过无意义的 `onEnter` 悬停重绘与阴影动画，
/// 同时向滚动物理与离屏羽化层暴露真实瞬时速度与活跃滚动通知。
abstract final class DesktopScrollMotion {
  static int _activeWheelScopes = 0;
  static double _wheelVelocityPxPerSec = 0.0;
  static final ValueNotifier<bool> _wheelScrollingNotifier =
      ValueNotifier<bool>(false);

  static bool get isWheelScrolling => _activeWheelScopes > 0;

  static ValueListenable<bool> get wheelScrollingListenable =>
      _wheelScrollingNotifier;

  /// 平滑滚轮当前瞬时速度（px/s）；用于弥补 `DragScrollActivity.velocity == 0`
  /// 导致的 `ScrollAwareImageProvider` 延迟解码失效问题。
  static double get wheelVelocityPxPerSec => _wheelVelocityPxPerSec;

  static void _enter() {
    _activeWheelScopes += 1;
    if (_activeWheelScopes == 1 && !_wheelScrollingNotifier.value) {
      _wheelScrollingNotifier.value = true;
    }
  }

  static void _exit() {
    if (_activeWheelScopes > 0) {
      _activeWheelScopes -= 1;
    }
    if (_activeWheelScopes == 0) {
      _wheelVelocityPxPerSec = 0.0;
      if (_wheelScrollingNotifier.value) {
        _wheelScrollingNotifier.value = false;
      }
    }
  }

  static void _updateVelocity(double pxPerSec) {
    _wheelVelocityPxPerSec = pxPerSec.isFinite && pxPerSec > 0 ? pxPerSec : 0.0;
  }
}

/// 桌面平滑滚轮配套物理：在高速滚轮滑行阶段恢复 Flutter 内置图片延迟加载门控，
/// 避免办公模式核显在快速翻页时被一闪而过的缩略图解码与 D3D11 纹理上传打满。
class DesktopDeferringScrollPhysics extends ScrollPhysics {
  const DesktopDeferringScrollPhysics({super.parent});

  /// 超过该瞬时滚动速度时推迟新入屏图片解码，待减速落稳后立即补齐。
  static const double deferVelocityThresholdPxPerSec = 1100.0;

  @override
  DesktopDeferringScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return DesktopDeferringScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  bool recommendDeferredLoading(
    double velocity,
    ScrollMetrics metrics,
    BuildContext context,
  ) {
    if (DesktopScrollMotion.wheelVelocityPxPerSec >
        deferVelocityThresholdPxPerSec) {
      return true;
    }
    return super.recommendDeferredLoading(velocity, metrics, context);
  }
}

/// 桌面端鼠标滚轮平滑滚动包装器（对标 Chrome / macOS 平滑滚轮手感）。
///
/// 仅对 `PointerDeviceKind.mouse` 的离散滚轮生效，采用目标偏移累加器 + 帧率无关的
/// 指数阻尼插值（60/120/144Hz 表现一致）；精准触控板、滚动条拖拽、键盘翻页、
/// `Ctrl/Meta/Alt + 滚轮` 缩放与 `PageView` 均原样直通，零冲突。
class DesktopSmoothWheelScope extends StatefulWidget {
  const DesktopSmoothWheelScope({required this.child, super.key});

  final Widget child;

  @override
  State<DesktopSmoothWheelScope> createState() =>
      _DesktopSmoothWheelScopeState();
}

class _DesktopSmoothWheelScopeState extends State<DesktopSmoothWheelScope>
    with SingleTickerProviderStateMixin {
  /// 帧率无关的指数平滑系数：首帧即推进约 20%，约 180~220ms 丝滑落稳，跟手不发飘。
  static const double _smoothRate = 14.0;
  static const double _settleEpsilon = 0.5;

  late final Ticker _ticker;
  ScrollPosition? _activePosition;
  Drag? _activeDrag;
  double? _targetPixels;
  Duration? _lastTickElapsed;
  bool _pendingMouseWheel = false;
  bool _applyingTick = false;
  bool _wheelActiveRegistered = false;
  bool _scrollActiveRegistered = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _setWheelActive(false);
    _setScrollActive(false);
    _ticker.dispose();
    super.dispose();
  }

  void _setWheelActive(bool active) {
    if (_wheelActiveRegistered == active) {
      return;
    }
    _wheelActiveRegistered = active;
    if (active) {
      DesktopScrollMotion._enter();
    } else {
      DesktopScrollMotion._exit();
    }
  }

  void _setScrollActive(bool active) {
    if (_scrollActiveRegistered == active) {
      return;
    }
    _scrollActiveRegistered = active;
    if (active) {
      DesktopScrollMotion._enter();
    } else {
      DesktopScrollMotion._exit();
    }
  }

  bool get _hasBlockingModifier {
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    return keys.contains(LogicalKeyboardKey.controlLeft) ||
        keys.contains(LogicalKeyboardKey.controlRight) ||
        keys.contains(LogicalKeyboardKey.metaLeft) ||
        keys.contains(LogicalKeyboardKey.metaRight) ||
        keys.contains(LogicalKeyboardKey.altLeft) ||
        keys.contains(LogicalKeyboardKey.altRight);
  }

  bool _isUnsupportedPhysics(ScrollPhysics physics) {
    return physics is NeverScrollableScrollPhysics ||
        physics is PageScrollPhysics ||
        physics is FixedExtentScrollPhysics;
  }

  void _onPointerDown(PointerDownEvent event) {
    // 滚轮惯性滑行期间任意按下（点击条目、拖滚动条或触屏）立即收尾当前滚动活动，确保首击即响应。
    if (_ticker.isActive || _activeDrag != null) {
      _cancelSmooth();
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        event.kind != PointerDeviceKind.mouse ||
        _hasBlockingModifier ||
        MotionToken.prefersReduced(context)) {
      return;
    }
    _pendingMouseWheel = true;
    scheduleMicrotask(() {
      _pendingMouseWheel = false;
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      // 无论滚轮、触控板还是拖拽滚动条，活跃滚动期间统一抑制卡片悬停风暴。
      _setScrollActive(true);
      if (!_applyingTick && notification.dragDetails != null) {
        _cancelSmooth();
      }
      return false;
    }
    if (notification is ScrollEndNotification) {
      _setScrollActive(false);
      return false;
    }
    if (_applyingTick) {
      return false;
    }
    if (notification is! ScrollUpdateNotification) {
      return false;
    }
    final delta = notification.scrollDelta;
    if (delta == null || delta == 0.0) {
      return false;
    }
    if (!_pendingMouseWheel || notification.dragDetails != null) {
      _cancelSmooth();
      return false;
    }
    _pendingMouseWheel = false;
    final scrollableContext = notification.context;
    final position =
        scrollableContext == null
            ? null
            : Scrollable.maybeOf(scrollableContext)?.position;
    if (position == null ||
        !position.hasPixels ||
        !position.hasContentDimensions ||
        _isUnsupportedPhysics(position.physics)) {
      _cancelSmooth();
      return false;
    }

    final minExtent = position.minScrollExtent;
    final maxExtent = position.maxScrollExtent;
    if (maxExtent <= minExtent) {
      _cancelSmooth();
      return false;
    }

    final prePixels = (position.pixels - delta).clamp(minExtent, maxExtent);
    // 在绘制前同步回退硬跳偏移，改由 Ticker 逐帧平滑推向累加后的目标位。
    position.correctPixels(prePixels);

    final sameTargetPosition = identical(_activePosition, position);
    if (!sameTargetPosition && _activePosition != null) {
      // 跨滚动区切换目标前必须先结束旧 ScrollPosition 的 DragScrollActivity，
      // 避免把新滚动区的偏移量错误喂给旧拖拽手柄并造成状态泄漏。
      _cancelSmooth();
    }
    final hasResidualTarget = sameTargetPosition && _targetPixels != null;
    // 滚动中途反向拨动滚轮时，立即丢弃旧方向残余目标并从当前像素起算，防止画面继续沿反方向滑行。
    final residualDelta = hasResidualTarget ? _targetPixels! - prePixels : 0.0;
    final reversing = residualDelta != 0.0 && residualDelta.sign != delta.sign;
    final baseTarget =
        hasResidualTarget && !reversing ? _targetPixels! : prePixels;
    _activePosition = position;
    _targetPixels = (baseTarget + delta).clamp(minExtent, maxExtent);
    _ensureSmoothDrag(position);

    if (!_ticker.isActive) {
      _lastTickElapsed = null;
      _setWheelActive(true);
      _ticker.start();
    }
    return false;
  }

  void _ensureSmoothDrag(ScrollPosition position) {
    if (_activeDrag != null && identical(_activePosition, position)) {
      return;
    }
    _applyingTick = true;
    try {
      // 启动单一持续的 DragScrollActivity，使后续每帧 `setPixels` 保持 `isScrolling == true`，
      // 彻底消除每帧调用 `jumpTo` 引发的 goIdle/Start/End/goBallistic 通知风暴。
      _activeDrag = position.drag(DragStartDetails(), () {
        _activeDrag = null;
      });
    } finally {
      _applyingTick = false;
    }
  }

  void _onTick(Duration elapsed) {
    final position = _activePosition;
    final rawTarget = _targetPixels;
    if (!mounted ||
        position == null ||
        rawTarget == null ||
        !position.hasPixels ||
        !position.hasContentDimensions) {
      _cancelSmooth();
      return;
    }

    final previousElapsed = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    final dt =
        previousElapsed == null
            ? (1.0 / 60.0)
            : ((elapsed - previousElapsed).inMicroseconds / 1000000.0).clamp(
              0.001,
              0.05,
            );

    final target = rawTarget.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _targetPixels = target;

    final current = position.pixels;
    final diff = target - current;
    if (diff.abs() <= _settleEpsilon) {
      DesktopScrollMotion._updateVelocity(0.0);
      _applyPosition(position, target);
      _cancelSmooth();
      return;
    }

    DesktopScrollMotion._updateVelocity(diff.abs() * _smoothRate);
    final alpha = 1.0 - math.exp(-_smoothRate * dt);
    final next = (current + diff * alpha).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _applyPosition(position, next);
  }

  void _applyPosition(ScrollPosition position, double value) {
    _ensureSmoothDrag(position);
    final drag = _activeDrag;
    if (drag == null) return;
    final step = value - position.pixels;
    if (step == 0.0) return;
    final reversed =
        position.axisDirection == AxisDirection.up ||
        position.axisDirection == AxisDirection.left;
    final primaryDelta = reversed ? step : -step;
    final delta =
        position.axis == Axis.vertical
            ? Offset(0, primaryDelta)
            : Offset(primaryDelta, 0);
    _applyingTick = true;
    try {
      // 通过持续 DragScrollActivity.update 推进像素，仅派发单次 ScrollUpdateNotification，
      // 彻底消除每帧 `jumpTo` 引发的 goIdle/Start/End/goBallistic 通知风暴。
      drag.update(
        DragUpdateDetails(
          globalPosition: Offset.zero,
          delta: delta,
          primaryDelta: primaryDelta,
        ),
      );
    } finally {
      _applyingTick = false;
    }
  }

  void _cancelSmooth() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    DesktopScrollMotion._updateVelocity(0.0);
    _setWheelActive(false);
    final drag = _activeDrag;
    _activeDrag = null;
    if (drag != null) {
      _applyingTick = true;
      try {
        drag.end(DragEndDetails(primaryVelocity: 0.0));
      } finally {
        _applyingTick = false;
      }
    }
    _targetPixels = null;
    _lastTickElapsed = null;
    _activePosition = null;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerSignal: _onPointerSignal,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: widget.child,
      ),
    );
  }
}

/// 桌面端横向卡片栏局部启用鼠标拖拽（不污染垂直页面的文本框选能力）。
class DesktopHorizontalDragScope extends StatelessWidget {
  const DesktopHorizontalDragScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = ScrollConfiguration.of(context);
    if (base.dragDevices.contains(PointerDeviceKind.mouse)) {
      return child;
    }
    return ScrollConfiguration(
      behavior: base.copyWith(
        dragDevices: <PointerDeviceKind>{
          ...base.dragDevices,
          PointerDeviceKind.mouse,
        },
      ),
      child: child,
    );
  }
}
