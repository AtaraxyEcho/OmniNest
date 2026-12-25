import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart'
    show HorizontalDragGestureRecognizer, LongPressGestureRecognizer;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart'
    show MobileInnerShadow;
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_floating_glass_chrome.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/core/widgets/omni_icons.dart';

part 'mobile_bottom_dock_parts.dart';

/// 移动端底部悬浮光学液态玻璃导航坞（对齐样例 `home_optical_liquid_glass.html`）。
///
/// - 坞体：全圆角胶囊 + 6dp 内边距，单层微模糊背景滤镜 + 胶囊边缘凸面折射，
///   边缘只有一组内倒角与一层内壁细环；
/// - 选中水滴：72dp 宽、通栏高的清透水珠，切页时走关键帧滑移（跨 1 格 420ms、
///   跨 ≥2 格 520ms，幅度更大）并叠一道焦散扫光；长按 220ms 抬升为放大镜，
///   拖拽时磁吸到各舱位中心、镜片随速度向运动方向倾斜并轻微纵向跟随；
/// - 舱位：图标 20dp + 标签 11dp，选中只换墨色与轻微抬升；跨多格时中间舱位
///   被「扫过」，新选中舱位走进入关键帧；
/// - 实底 / 高对比度 / 低性能模式去模糊、停折射并回落不透明表面。
class MobileBottomDock extends StatefulWidget {
  const MobileBottomDock({
    required this.selectedIndex,
    required this.onSelected,
    this.solidChrome = false,
    this.allowLift = true,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool solidChrome;

  /// 对齐 FLUTTER-GLASS.md v2：当上方存在迷你播放器时底栏禁止抬升，避免顶撞播放器边缘。
  final bool allowLift;

  @override
  State<MobileBottomDock> createState() => _MobileBottomDockState();
}

/// 水滴在两次舱位切换之间的静态形态（样例 `is-stretching` / `is-settling`）。
enum _DropletPhase { idle, stretch, settle }

/// 水滴滑移关键帧（样例 `droplet-glide-near`：<进度, scaleX, scaleY>）。
const List<(double, double, double)> _nearGlideFrames = [
  (0.0, 0.92, 0.94),
  (0.32, 1.40, 0.82),
  (0.68, 0.92, 1.09),
  (0.86, 1.03, 0.98),
  (1.0, 1.0, 1.0),
];

/// 跨 ≥2 格的滑移关键帧（样例 `droplet-glide-far`）。
const List<(double, double, double)> _farGlideFrames = [
  (0.0, 0.90, 0.94),
  (0.34, 1.62, 0.76),
  (0.70, 0.90, 1.11),
  (0.88, 1.04, 0.97),
  (1.0, 1.0, 1.0),
];

/// 新选中舱位图标进入关键帧（样例 `tab-icon-enter`：<进度, 纵向位移, 缩放>）。
const List<(double, double, double)> _tabIconEnterFrames = [
  (0.0, 1.0, 0.84),
  (0.55, -3.0, 1.16),
  (1.0, -1.0, 1.05),
];

/// 新选中舱位标签进入关键帧（样例 `tab-label-enter`：<进度, 缩放>）。
const List<(double, double)> _tabLabelEnterFrames = [
  (0.0, 0.94),
  (0.55, 1.04),
  (1.0, 1.0),
];

/// 焦散扫光峰值进度（样例 `droplet-caustic-sweep` 35% 处最亮）。
const double _causticPeak = 0.35;

/// 焦散扫光的横向行程（样例 `translateX(-28%) → 0% → 28%`）。
const double _causticTravel = 0.28;

class _MobileBottomDockState extends State<MobileBottomDock>
    with TickerProviderStateMixin {
  /// 手指按在某个舱位上、尚未进入长按或拖拽（样例 `is-pressing`）。
  bool _pressing = false;
  int _pressedIndex = -1;

  /// 长按抬升为放大镜并跟随手指（样例 `is-long-pressing` + `is-scrubbing`）。
  bool _longPressing = false;
  double _scrubPos = 0.0;
  double _scrubStretch = 0.0;
  double _scrubTilt = 0.0;
  double _scrubDy = 0.0;
  double _lastScrubX = 0.0;
  double _startY = 0.0;

  /// 未长按的横向拖拽：越过滑动阈值后按手指所在舱位实时切页（样例 `is-dragging`）。
  bool _dragging = false;

  /// 坞体抬升档（样例 `.optical-glass.is-dragging` / `.is-long-pressing`）。
  bool _lifted = false;

  int? _hotIndex;
  _DropletPhase _phase = _DropletPhase.idle;
  Timer? _phaseTimer;
  Timer? _velocityTimer;
  Timer? _liftTimer;

  /// 切页滑移与焦散扫光：两个控制器的进度分别驱动形变与高光；
  /// `_gliding` 按样例 `430ms / 530ms` 保持清透滑移材质，撤回时由水滴补间平滑淡回常态。
  late final AnimationController _glideAnim;
  late final AnimationController _causticAnim;
  late final Listenable _glideListenable;
  int _glideDistance = 0;
  bool _gliding = false;
  Timer? _glideHoldTimer;

  /// 新选中舱位的进入动效与被扫过的中间舱位。
  late final AnimationController _enterAnim;
  int? _enteringIndex;
  Timer? _enterTimer;
  final Set<int> _swept = <int>{};
  final Map<int, Timer> _sweptStartTimers = <int, Timer>{};
  final Map<int, Timer> _sweptEndTimers = <int, Timer>{};

  /// 药丸滑移时长：按跨越舱位数分档（样例 `pill.style.transitionDuration`）。
  Duration _pillDuration = MotionToken.opticalPillGlide;

  /// 水滴形态快照与其补间：形态未变时复用同一实例，避免每次重建都重启动画。
  MobileOpticalDropletLook? _dropletLook;
  late _DropletLookTween _dropletTween;

  double _bandWidth = 0.0;
  int _slotCount = 4;

  @override
  void initState() {
    super.initState();
    _glideAnim = AnimationController(vsync: this);
    _causticAnim = AnimationController(
      vsync: this,
      duration: MotionToken.opticalCausticSweep,
    );
    _glideListenable = Listenable.merge(<Listenable>[_glideAnim, _causticAnim]);
    _enterAnim = AnimationController(
      vsync: this,
      duration: MotionToken.opticalTabEnterIcon,
    );
  }

  @override
  void didUpdateWidget(MobileBottomDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) {
      return;
    }
    // 长按预览期间只换墨色，不播滑移与进入动效（样例 hover 分支不走 setActiveTab）。
    if (_longPressing) {
      return;
    }
    _applySelectionMotion(
      previous: oldWidget.selectedIndex,
      next: widget.selectedIndex,
    );
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _glideHoldTimer?.cancel();
    _velocityTimer?.cancel();
    _liftTimer?.cancel();
    _enterTimer?.cancel();
    for (final timer in _sweptStartTimers.values) {
      timer.cancel();
    }
    for (final timer in _sweptEndTimers.values) {
      timer.cancel();
    }
    _glideAnim.dispose();
    _causticAnim.dispose();
    _enterAnim.dispose();
    super.dispose();
  }

  /// 切页动效：药丸时长按距离分档，水滴走滑移关键帧，新舱位进入、中间舱位被扫过。
  void _applySelectionMotion({required int previous, required int next}) {
    final distance = (next - previous).abs();
    _pillDuration =
        distance >= 3
            ? MotionToken.opticalPillGlideFar
            : (distance == 2
                ? MotionToken.opticalPillGlideMid
                : MotionToken.opticalPillGlideNear);
    if (distance == 0 || MotionToken.prefersReduced(context)) {
      return;
    }
    final far = distance >= 2;
    _glideDistance = distance;
    _phaseTimer?.cancel();
    _glideHoldTimer?.cancel();
    _phase = _DropletPhase.idle;
    _gliding = true;
    _glideAnim.duration =
        far ? MotionToken.opticalGlideFar : MotionToken.opticalGlideNear;
    _glideAnim.forward(from: 0.0);
    _causticAnim.forward(from: 0.0);
    _glideHoldTimer = Timer(
      far ? MotionToken.opticalGlideFarHold : MotionToken.opticalGlideNearHold,
      () {
        if (mounted && _gliding) {
          setState(() => _gliding = false);
        }
      },
    );

    _enteringIndex = next;
    _enterTimer?.cancel();
    _enterAnim.forward(from: 0.0);
    _enterTimer = Timer(MotionToken.opticalTabEnterHold, () {
      if (mounted) {
        setState(() => _enteringIndex = null);
      }
    });

    if (distance > 1) {
      final direction = next > previous ? 1 : -1;
      for (var step = 1; step < distance; step++) {
        _scheduleSwept(previous + direction * step, step);
      }
    }
  }

  /// 中间舱位在药丸经过时被「扫过」：逐格延迟 65ms 抬起，保持 160ms 后回落。
  void _scheduleSwept(int index, int step) {
    _sweptStartTimers[index]?.cancel();
    _sweptStartTimers[index] = Timer(
      MotionToken.opticalTabSweptDelay * step,
      () {
        if (!mounted) {
          return;
        }
        _sweptEndTimers[index]?.cancel();
        setState(() => _swept.add(index));
        _sweptEndTimers[index] = Timer(MotionToken.opticalTabSweptHold, () {
          if (mounted) {
            setState(() => _swept.remove(index));
          }
        });
      },
    );
  }

  /// 原地落位回弹（样例 `triggerDropletMotion(0)` → `is-settling` 140ms）。
  void _triggerSettle() {
    _phaseTimer?.cancel();
    if (MotionToken.prefersReduced(context)) {
      setState(() => _phase = _DropletPhase.idle);
      return;
    }
    setState(() => _phase = _DropletPhase.settle);
    _phaseTimer = Timer(MotionToken.opticalSettleHoldTap, () {
      if (mounted) {
        setState(() => _phase = _DropletPhase.idle);
      }
    });
  }

  int _indexAtBandX(double bandX) {
    if (_bandWidth <= 0 || bandX < 0 || bandX > _bandWidth) {
      return -1;
    }
    final colWidth = _bandWidth / _slotCount;
    return (bandX / colWidth).floor().clamp(0, _slotCount - 1);
  }

  void _onPointerDown(PointerDownEvent event) {
    final index = _indexAtBandX(
      event.localPosition.dx - MobileLayoutTokens.bottomDockInnerPadding,
    );
    if (index < 0) {
      return;
    }
    setState(() {
      _pressing = true;
      _pressedIndex = index;
    });
  }

  void _clearPress() {
    if (!_pressing && _pressedIndex < 0) {
      return;
    }
    setState(() {
      _pressing = false;
      _pressedIndex = -1;
    });
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (widget.solidChrome ||
        _pressedIndex < 0 ||
        MotionToken.prefersReduced(context)) {
      return;
    }
    final index = _pressedIndex;
    OmniHaptic.tap();
    _phaseTimer?.cancel();
    _glideHoldTimer?.cancel();
    _glideAnim.stop();
    _causticAnim.stop();
    _lastScrubX = details.localPosition.dx;
    _startY = details.localPosition.dy;
    setState(() {
      _longPressing = true;
      _lifted = true;
      _pressing = false;
      _gliding = false;
      _phase = _DropletPhase.idle;
      _scrubPos = index.toDouble();
      _scrubStretch = 0.0;
      _scrubTilt = 0.0;
      _scrubDy = 0.0;
      _hotIndex = index;
    });
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!_longPressing || _bandWidth <= 0) {
      return;
    }
    final bandX =
        details.localPosition.dx - MobileLayoutTokens.bottomDockInnerPadding;
    final colWidth = _bandWidth / _slotCount;
    final rawPos = (bandX - colWidth / 2) / colWidth;
    // 样例：先夹到首尾舱位中心，再按 |offset|^1.35 向最近舱位磁吸。
    final clampedRaw = rawPos.clamp(0.0, (_slotCount - 1).toDouble());
    final nearest = clampedRaw.round().clamp(0, _slotCount - 1);
    final offset = clampedRaw - nearest;
    final magnetized =
        nearest + offset.sign * math.pow(offset.abs(), 1.35).toDouble();

    final signedVelocity = (details.localPosition.dx - _lastScrubX).clamp(
      -18.0,
      18.0,
    );
    _lastScrubX = details.localPosition.dx;
    // 样例按单帧位移（上限 18dp）给镜片加最多 0.14 的横向拉伸与 2.2dp 的弯月面倾斜，
    // 停手 80ms 后一起回落；纵向按 0.12 系数跟随并夹在 ±2.5dp。
    final stretch = (signedVelocity.abs() / 18.0) * 0.14;
    final tilt = (signedVelocity / 18.0) * 2.2;
    final dy = ((details.localPosition.dy - _startY) * 0.12).clamp(-2.5, 2.5);
    _velocityTimer?.cancel();
    _velocityTimer = Timer(MotionToken.opticalScrubVelocityReset, () {
      if (mounted && _longPressing) {
        setState(() {
          _scrubStretch = 0.0;
          _scrubTilt = 0.0;
        });
      }
    });
    final ratio = (bandX / _bandWidth).clamp(0.0, 0.999);
    final hover = (ratio * _slotCount).floor().clamp(0, _slotCount - 1);
    setState(() {
      _scrubPos = magnetized;
      _scrubStretch = stretch;
      _scrubTilt = tilt;
      _scrubDy = dy;
      if (hover != _hotIndex) {
        _hotIndex = hover;
        OmniHaptic.tap();
      }
    });
  }

  void _onLongPressEnd({required bool cancelled}) {
    if (!_longPressing) {
      return;
    }
    _velocityTimer?.cancel();
    final targetIndex = cancelled ? null : _hotIndex;
    setState(() {
      _longPressing = false;
      _lifted = false;
      _scrubStretch = 0.0;
      _scrubTilt = 0.0;
      _scrubDy = 0.0;
      _hotIndex = null;
      // 样例松手后把药丸过渡时长压回 370ms 再滑回选中舱位。
      _pillDuration = MotionToken.opticalPillGlideNear;
    });
    if (targetIndex != null && targetIndex != widget.selectedIndex) {
      widget.onSelected(targetIndex);
    }
    _triggerSettle();
  }

  void _onDragStart(DragStartDetails details) {
    if (_longPressing) {
      return;
    }
    _glideHoldTimer?.cancel();
    setState(() {
      _dragging = true;
      _lifted = widget.allowLift;
      _pressing = false;
      _gliding = false;
      _hotIndex = widget.selectedIndex;
      _phase = _DropletPhase.stretch;
    });
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging || _longPressing || _bandWidth <= 0) {
      return;
    }
    final bandX =
        details.localPosition.dx - MobileLayoutTokens.bottomDockInnerPadding;
    final ratio = (bandX / _bandWidth).clamp(0.0, 0.999);
    final hover = (ratio * _slotCount).floor().clamp(0, _slotCount - 1);
    if (hover == _hotIndex) {
      return;
    }
    setState(() => _hotIndex = hover);
    OmniHaptic.tap();
  }

  void _onDragEnd({required bool cancelled}) {
    if (!_dragging) {
      return;
    }
    final targetIndex = cancelled ? null : _hotIndex;
    setState(() {
      _dragging = false;
      _hotIndex = null;
    });
    if (targetIndex != null && targetIndex != widget.selectedIndex) {
      widget.onSelected(targetIndex);
    }
    _liftTimer?.cancel();
    _liftTimer = Timer(MotionToken.opticalDragRelease, () {
      if (mounted && !_longPressing) {
        setState(() => _lifted = false);
      }
    });
    if (_phase == _DropletPhase.stretch) {
      _triggerSettle();
    }
  }

  void _handleTabTap(int index) {
    if (_dragging || _longPressing) {
      return;
    }
    if (index == widget.selectedIndex) {
      _triggerSettle();
    }
    widget.onSelected(index);
  }

  MobileOpticalDropletLook _resolveLook(MobileOpticalGlassTokens tokens) {
    if (_longPressing) {
      return tokens.dropletLens;
    }
    if (_gliding) {
      return tokens.dropletGlide;
    }
    if (_pressing) {
      return tokens.dropletPress;
    }
    return switch (_phase) {
      _DropletPhase.stretch => tokens.dropletStretch,
      _DropletPhase.settle => tokens.dropletSettle,
      _DropletPhase.idle => tokens.dropletNormal,
    };
  }

  /// 把长按拖拽时的实时偏移量叠到当前水滴快照上，避免每帧重建水滴主补间。
  MobileOpticalDropletLook _applyScrubDelta(
    MobileOpticalDropletLook base, {
    required double stretch,
    required double tilt,
  }) {
    var result = base;
    if (tilt.abs() > 0.001) {
      final inner = List<MobileInnerShadow>.of(result.inner);
      if (inner.length > 3) {
        inner[2] = MobileInnerShadow(
          inner[2].color,
          inner[2].offset + Offset(tilt, 0),
          inner[2].blur,
          inner[2].spread,
        );
        inner[3] = MobileInnerShadow(
          inner[3].color,
          inner[3].offset + Offset(tilt, 0),
          inner[3].blur,
          inner[3].spread,
        );
      }
      final outer = List<BoxShadow>.of(result.outer);
      if (outer.isNotEmpty) {
        final first = outer[0];
        outer[0] = BoxShadow(
          color: first.color,
          offset: first.offset + Offset(tilt, 0),
          blurRadius: first.blurRadius,
          spreadRadius: first.spreadRadius,
        );
      }
      result = result.copyWithShadows(inner: inner, outer: outer);
    }
    if (stretch.abs() > 0.001) {
      result = result.copyWithScale(
        result.scaleX + stretch,
        result.scaleY - stretch * 0.35,
      );
    }
    return result;
  }

  /// 关键帧插值：每段区间按样例的 `animation-timing-function` 缓动。
  (double, double) _glideScaleAt(double t) {
    final frames = _glideDistance >= 2 ? _farGlideFrames : _nearGlideFrames;
    for (var i = 0; i < frames.length - 1; i++) {
      final a = frames[i];
      final b = frames[i + 1];
      if (t <= b.$1) {
        final span = b.$1 - a.$1;
        final raw = span <= 0 ? 1.0 : ((t - a.$1) / span).clamp(0.0, 1.0);
        final k = MotionToken.opticalGlideCurve.transform(raw);
        return (a.$2 + (b.$2 - a.$2) * k, a.$3 + (b.$3 - a.$3) * k);
      }
    }
    final last = frames.last;
    return (last.$2, last.$3);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final destinations = [
      (icon: OmniIcons.home, label: l10n.mobileNavHome),
      (icon: OmniIcons.library, label: l10n.mobileNavLibrary),
      (icon: OmniIcons.book, label: l10n.mobileNavReader),
      (icon: OmniIcons.folder, label: l10n.mobileNavFiles),
    ];
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // 对齐原型 refglass.css:19：`bottom: calc(max(12px, env(safe-area-inset-bottom)) + 16px)`。
    final bottomPadding =
        math.max(12.0, bottomInset) + MobileLayoutTokens.bottomStackPadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // 竖屏小平板（600–699）收拢到 460dp 居中，手机铺满内容带。
        final tabGroupMaxWidth =
            width >= 600 ? 460.0 : MobileLayoutTokens.chromeMaxWidth;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            MobileLayoutTokens.bottomStackPadding,
            0,
            MobileLayoutTokens.bottomStackPadding,
            bottomPadding,
          ),
          child: Center(
            child: ConstrainedBox(
              key: const ValueKey('omninest.mobile.bottom-nav'),
              constraints: BoxConstraints(maxWidth: tabGroupMaxWidth),
              child: _buildDock(context, destinations),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDock(
    BuildContext context,
    List<({OmniIconsData icon, String label})> destinations,
  ) {
    final env = context.env;
    final opaque =
        widget.solidChrome ||
        LowPerfScope.isLowPerf(context) ||
        MediaQuery.highContrastOf(context);
    final backdrop = BackdropVisualScope.of(context);
    final lightOnDarkBackdrop =
        !opaque &&
        env.brightness == Brightness.light &&
        backdrop.shouldUseLightInkOnBottom(env);
    final tokens = MobileOpticalGlassTokens.resolve(
      env.brightness,
      lightOnDarkBackdrop: lightOnDarkBackdrop,
      solid: widget.solidChrome,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        const innerPadding = MobileLayoutTokens.bottomDockInnerPadding;
        final bandWidth = constraints.maxWidth - innerPadding * 2;
        _bandWidth = bandWidth;
        _slotCount = destinations.length;
        final colWidth = bandWidth / destinations.length;
        final activeIndex =
            (_dragging || _longPressing) && _hotIndex != null
                ? _hotIndex!
                : widget.selectedIndex;
        final pillLeft =
            (_longPressing ? _scrubPos : activeIndex.toDouble()) * colWidth;
        final dropletWidth = math.min(
          MobileLayoutTokens.bottomDockDropletWidth,
          colWidth,
        );
        final look = _resolveLook(tokens);
        if (!identical(_dropletLook, look)) {
          _dropletLook = look;
          _dropletTween = _DropletLookTween(end: look);
        }

        return RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<
              LongPressGestureRecognizer
            >(
              () => LongPressGestureRecognizer(
                duration: MotionToken.opticalLongPressHold,
                debugOwner: this,
              ),
              (instance) {
                instance.onLongPressStart = _onLongPressStart;
                instance.onLongPressMoveUpdate = _onLongPressMoveUpdate;
                instance.onLongPressEnd =
                    (_) => _onLongPressEnd(cancelled: false);
                instance.onLongPressCancel =
                    () => _onLongPressEnd(cancelled: true);
              },
            ),
            HorizontalDragGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  HorizontalDragGestureRecognizer
                >(() => HorizontalDragGestureRecognizer(debugOwner: this), (
                  instance,
                ) {
                  instance.onStart = _onDragStart;
                  instance.onUpdate = _onDragUpdate;
                  instance.onEnd = (_) => _onDragEnd(cancelled: false);
                  instance.onCancel = () => _onDragEnd(cancelled: true);
                }),
          },
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onPointerDown,
            onPointerUp: (_) => _clearPress(),
            onPointerCancel: (_) => _clearPress(),
            child: AnimatedScale(
              scale: (_lifted && widget.allowLift) ? 1.018 : 1.0,
              duration: MotionToken.reduced(
                context,
                MotionToken.opticalDockLift,
              ),
              curve: MotionToken.opticalDockLiftCurve,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: MobileFloatingGlassChrome(
                      borderRadius: 999,
                      solid: widget.solidChrome,
                      lifted: _lifted && widget.allowLift,
                      // 最新版样例明暗两态 `.optical-glass` 统一挂 10dp 窄边缘 SDF 折射。
                      refract: !opaque,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(innerPadding),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedPositioned(
                          key: const ValueKey(
                            'omninest.mobile.bottom-nav-pill',
                          ),
                          duration:
                              _longPressing
                                  ? Duration.zero
                                  : MotionToken.reduced(context, _pillDuration),
                          curve: MotionToken.opticalPillCurve,
                          left: pillLeft,
                          top: 0,
                          bottom: 0,
                          width: colWidth,
                          child: IgnorePointer(
                            child: Center(
                              child: TweenAnimationBuilder<
                                MobileOpticalDropletLook
                              >(
                                tween: _dropletTween,
                                duration: MotionToken.reduced(
                                  context,
                                  _longPressing
                                      ? MotionToken.opticalLensMorph
                                      : MotionToken.opticalDropletMorph,
                                ),
                                curve:
                                    _longPressing
                                        ? MotionToken.opticalLensCurve
                                        : MotionToken.opticalDropletCurve,
                                builder: (context, value, _) {
                                  return TweenAnimationBuilder<
                                    ({double stretch, double tilt, double dy})
                                  >(
                                    tween: _ScrubDeltaTween(
                                      end: (
                                        stretch: _scrubStretch,
                                        tilt: _scrubTilt,
                                        dy: _scrubDy,
                                      ),
                                    ),
                                    duration: MotionToken.reduced(
                                      context,
                                      MotionToken.opticalDockLift,
                                    ),
                                    curve: Curves.easeOut,
                                    builder: (context, scrub, _) {
                                      return AnimatedBuilder(
                                        animation: _glideListenable,
                                        builder: (context, _) {
                                          final gliding =
                                              _glideAnim.isAnimating &&
                                              _glideDistance > 0;
                                          var resolved = value;
                                          if (gliding) {
                                            final scale = _glideScaleAt(
                                              _glideAnim.value,
                                            );
                                            resolved = resolved.copyWithScale(
                                              scale.$1,
                                              scale.$2,
                                            );
                                          } else {
                                            resolved = _applyScrubDelta(
                                              resolved,
                                              stretch: scrub.stretch,
                                              tilt: scrub.tilt,
                                            );
                                          }
                                          return Transform.translate(
                                            offset: Offset(0, scrub.dy),
                                            child: Transform.scale(
                                              scaleX: resolved.scaleX,
                                              scaleY: resolved.scaleY,
                                              child: _OpticalDroplet(
                                                look: resolved,
                                                width: dropletWidth,
                                                opaque: opaque,
                                                fill: tokens.solidDropletFill,
                                                causticT:
                                                    _causticAnim.isAnimating
                                                        ? _causticAnim.value
                                                        : null,
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _enterAnim,
                          builder: (context, _) {
                            return Row(
                              children: [
                                for (
                                  var index = 0;
                                  index < destinations.length;
                                  index++
                                )
                                  Expanded(
                                    child: _DockTab(
                                      icon: destinations[index].icon,
                                      label: destinations[index].label,
                                      tokens: tokens,
                                      selected: activeIndex == index,
                                      pressed:
                                          _pressing && _pressedIndex == index,
                                      longPressing: _longPressing,
                                      swept: _swept.contains(index),
                                      enterT:
                                          _enteringIndex == index
                                              ? _enterAnim.value
                                              : null,
                                      onTap: () => _handleTabTap(index),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DropletLookTween extends Tween<MobileOpticalDropletLook> {
  _DropletLookTween({required MobileOpticalDropletLook end})
    : super(begin: null, end: end);

  @override
  MobileOpticalDropletLook lerp(double t) {
    return MobileOpticalDropletLook.lerp(begin!, end!, t);
  }
}

class _ScrubDeltaTween
    extends Tween<({double stretch, double tilt, double dy})> {
  _ScrubDeltaTween({required ({double stretch, double tilt, double dy}) end})
    : super(begin: null, end: end);

  @override
  ({double stretch, double tilt, double dy}) lerp(double t) {
    final a = begin!;
    final b = end!;
    return (
      stretch: a.stretch + (b.stretch - a.stretch) * t,
      tilt: a.tilt + (b.tilt - a.tilt) * t,
      dy: a.dy + (b.dy - a.dy) * t,
    );
  }
}
