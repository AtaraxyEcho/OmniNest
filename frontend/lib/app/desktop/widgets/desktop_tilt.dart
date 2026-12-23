import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';

/// 向下透传 `DesktopTilt` 悬停态，使内部封面图独立执行 `scale(1.04)` 缓推
/// 而不放大叠加在卡片上的文字、徽标与播放按钮（对齐 `polish.css:495`）。
class DesktopTiltHoverScope extends InheritedWidget {
  const DesktopTiltHoverScope({
    required this.hovered,
    required super.child,
    super.key,
  });

  final bool hovered;

  static bool? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<DesktopTiltHoverScope>()
        ?.hovered;
  }

  static bool of(BuildContext context) => maybeOf(context) ?? false;

  @override
  bool updateShouldNotify(DesktopTiltHoverScope oldWidget) =>
      oldWidget.hovered != hovered;
}

/// 样例 `.tilt`（`polish.css:489-496` + `ui.tsx:96-110`）：
/// 指针透视倾斜（`±maxDegrees/2`，900px 视距）、悬停上移 4px、1.5px 强调色内环与主题自适应投影。
class DesktopTilt extends StatefulWidget {
  const DesktopTilt({
    required this.child,
    this.onTap,
    this.onSecondaryTap,
    this.onSecondaryTapDown,
    this.onHoverChanged,
    this.maxDegrees = 6,
    this.radius = 16,
    this.lift = 4,
    this.showAccentRing = true,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;
  final GestureTapDownCallback? onSecondaryTapDown;
  final ValueChanged<bool>? onHoverChanged;
  final double maxDegrees;
  final double radius;
  final double lift;
  final bool showAccentRing;

  @override
  State<DesktopTilt> createState() => _DesktopTiltState();
}

class _DesktopTiltState extends State<DesktopTilt> {
  final ValueNotifier<Offset> _fraction = ValueNotifier<Offset>(
    const Offset(0.5, 0.5),
  );
  bool _hovered = false;

  @override
  void dispose() {
    _fraction.dispose();
    super.dispose();
  }

  void _update(Offset local, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final next = Offset(
      (local.dx / size.width).clamp(0.0, 1.0),
      (local.dy / size.height).clamp(0.0, 1.0),
    );
    if ((_fraction.value - next).distanceSquared < 1e-4) {
      return;
    }
    _fraction.value = next;
  }

  void _setHovered(bool value) {
    if (_hovered == value) {
      return;
    }
    setState(() {
      _hovered = value;
      if (!value) {
        _fraction.value = const Offset(0.5, 0.5);
      }
    });
    widget.onHoverChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final maxRadians = widget.maxDegrees * 3.1415926535 / 180;
    final duration = DesktopMotion.of(context, DesktopMotion.lift);
    final radius = BorderRadius.circular(widget.radius);

    final liftedBody = AnimatedContainer(
      duration: duration,
      curve: DesktopMotion.ease,
      transform: Matrix4.translationValues(
        0,
        _hovered && !reduced ? -widget.lift : 0,
        0,
      ),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow:
            _hovered
                ? [
                  BoxShadow(
                    color:
                        skin.isDark
                            ? Colors.black.withValues(alpha: 0.55)
                            : const Color(0x66283730),
                    blurRadius: skin.isDark ? 34 : 30,
                    offset: Offset(0, skin.isDark ? 18 : 16),
                    spreadRadius: skin.isDark ? -18 : -16,
                  ),
                ]
                : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            DesktopTiltHoverScope(
              hovered: _hovered && !reduced,
              child: widget.child,
            ),
            if (widget.showAccentRing)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedContainer(
                    duration: DesktopMotion.of(context, DesktopMotion.soft),
                    curve: DesktopMotion.ease,
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color:
                            _hovered
                                ? skin.accentWash(0.70)
                                : Colors.transparent,
                        width: DesktopMetrics.hairlineStrong,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHovered(true),
      onExit: (_) => _setHovered(false),
      onHover: (event) {
        if (!_hovered || reduced) {
          return;
        }
        final box = context.findRenderObject();
        if (box is RenderBox) {
          _update(event.localPosition, box.size);
        }
      },
      child: GestureDetector(
        onTap: widget.onTap,
        onSecondaryTap: widget.onSecondaryTap,
        onSecondaryTapDown: widget.onSecondaryTapDown,
        child: RepaintBoundary(
          // 鼠标微移仅更新 ValueNotifier 驱动的 3D 矩阵，避免重建整张卡片与图片子树。
          child: ValueListenableBuilder<Offset>(
            valueListenable: _fraction,
            builder: (context, fraction, child) {
              final px = fraction.dx - 0.5;
              final py = fraction.dy - 0.5;
              final targetTilt =
                  _hovered && !reduced
                      ? Offset(-py * maxRadians, px * maxRadians)
                      : Offset.zero;
              return TweenAnimationBuilder<Offset>(
                tween: Tween<Offset>(end: targetTilt),
                duration: duration,
                curve: DesktopMotion.ease,
                builder: (context, tilt, inner) {
                  final matrix =
                      Matrix4.identity()
                        ..setEntry(3, 2, 1 / 900)
                        ..rotateX(tilt.dx)
                        ..rotateY(tilt.dy);
                  return Transform(
                    alignment: Alignment.center,
                    transform: matrix,
                    child: inner,
                  );
                },
                child: child,
              );
            },
            child: liftedBody,
          ),
        ),
      ),
    );
  }
}
