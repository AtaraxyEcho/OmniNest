import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';

/// 样例 `ui.tsx:331` `<Presence>` + `motion.css:70-76`：
/// 在 `show` 转为 `false` 时保留子树播放 220ms 退场动画，结束后再真正卸载。
class DesktopPresence extends StatefulWidget {
  const DesktopPresence({
    required this.show,
    required this.child,
    this.pop = false,
    this.alignment = Alignment.center,
    super.key,
  });

  final bool show;
  final Widget child;

  /// `true` 时使用 `pres-pop-out`（上移 6px + 缩至 0.95 + 淡出）；
  /// `false` 时使用 `pres-out`（纯淡出）。
  final bool pop;
  final Alignment alignment;

  @override
  State<DesktopPresence> createState() => _DesktopPresenceState();
}

class _DesktopPresenceState extends State<DesktopPresence>
    with SingleTickerProviderStateMixin {
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: DesktopMotion.presenceOut,
  );
  bool _mounted = false;
  Widget? _lastChild;

  @override
  void initState() {
    super.initState();
    _mounted = widget.show;
    if (widget.show) {
      _lastChild = widget.child;
    }
    _exit.addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !widget.show && mounted) {
      setState(() {
        _mounted = false;
        _lastChild = null;
      });
    }
  }

  @override
  void didUpdateWidget(DesktopPresence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.show) {
      _lastChild = widget.child;
      if (!_mounted || _exit.value != 0) {
        _exit.stop();
        _exit.value = 0;
        setState(() => _mounted = true);
      }
    } else if (oldWidget.show && _mounted) {
      final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (reduced) {
        _exit.value = 0;
        setState(() {
          _mounted = false;
          _lastChild = null;
        });
      } else {
        _exit.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _exit.removeStatusListener(_onStatus);
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_mounted) {
      return const SizedBox.shrink();
    }
    final activeChild =
        widget.show ? widget.child : (_lastChild ?? widget.child);
    return IgnorePointer(
      ignoring: !widget.show,
      child: ExcludeSemantics(
        excluding: !widget.show,
        child: AnimatedBuilder(
          animation: _exit,
          builder: (context, child) {
            final t = DesktopMotion.ease.transform(_exit.value).clamp(0.0, 1.0);
            if (t <= 0.001) {
              return child!;
            }
            Widget out = Opacity(
              opacity: (1 - t).clamp(0.0, 1.0),
              alwaysIncludeSemantics: true,
              child: child,
            );
            if (widget.pop) {
              out = Transform.translate(
                offset: Offset(0, -6 * t),
                child: Transform.scale(
                  scale: 1 - 0.05 * t,
                  alignment: widget.alignment,
                  child: out,
                ),
              );
            }
            return out;
          },
          child: activeChild,
        ),
      ),
    );
  }
}

/// 样例 `motion.css:21-22` `@keyframes confirm`（0.7 → 1.28 → 1.0，500ms spring）：
/// 收藏/想看等状态由未激活切到激活时触发一次弹性确认反馈。
class DesktopConfirmPop extends StatefulWidget {
  const DesktopConfirmPop({
    required this.active,
    required this.child,
    super.key,
  });

  final bool active;
  final Widget child;

  @override
  State<DesktopConfirmPop> createState() => _DesktopConfirmPopState();
}

class _DesktopConfirmPopState extends State<DesktopConfirmPop>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  AnimationController _ensureController() {
    return _controller ??= AnimationController(
      vsync: this,
      duration: DesktopMotion.confirmPop,
      value: 1,
    );
  }

  @override
  void didUpdateWidget(DesktopConfirmPop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) {
      final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (!reduced) {
        _ensureController().forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final v = controller.value;
        final double scale;
        if (v >= 1) {
          scale = 1;
        } else if (v < 0.55) {
          final t = DesktopMotion.spring.transform((v / 0.55).clamp(0.0, 1.0));
          scale = 0.7 + (1.28 - 0.7) * t;
        } else {
          final t = DesktopMotion.ease.transform(
            ((v - 0.55) / 0.45).clamp(0.0, 1.0),
          );
          scale = 1.28 - (1.28 - 1.0) * t;
        }
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}

/// 样例 `desktop.css:60` `<kbd>` 键帽标签：双底边厚度模拟实体按键轮廓。
class DesktopKbd extends StatelessWidget {
  const DesktopKbd(
    this.label, {
    this.compact = false,
    this.textColor,
    this.backgroundColor,
    this.borderColor,
    super.key,
  });

  final String label;
  final bool compact;
  final Color? textColor;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final line = borderColor ?? skin.line2;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: backgroundColor ?? skin.raise,
        borderRadius: BorderRadius.circular(5),
        border: Border(
          top: BorderSide(color: line),
          left: BorderSide(color: line),
          right: BorderSide(color: line),
          bottom: BorderSide(color: line, width: 2),
        ),
      ),
      child: Text(
        label,
        style:
            compact
                ? DesktopType.kbdSmall(textColor ?? skin.text2)
                : DesktopType.kbd(textColor ?? skin.text2),
      ),
    );
  }
}

/// 将空格分隔的组合键（如 `Ctrl K`、`Alt ← →`）拆分为并排键帽。
class DesktopKbdRow extends StatelessWidget {
  const DesktopKbdRow(this.shortcut, {this.gap = 4, super.key});

  final String shortcut;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final parts =
        shortcut
            .trim()
            .split(RegExp(r'\s+'))
            .where((part) => part.isNotEmpty)
            .toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          DesktopKbd(parts[i]),
        ],
      ],
    );
  }
}
