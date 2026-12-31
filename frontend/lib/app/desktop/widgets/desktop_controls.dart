import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;

import 'package:omninest/app/desktop/widgets/desktop_focus_outline.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_presence.dart';
import 'package:omninest/app/desktop/widgets/desktop_press.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

export 'package:omninest/app/desktop/widgets/desktop_chart_tooltip.dart';

// 滑块与开关拆至 part 文件，保持主组件文件控制在预算行数内；public API 仍统一从本文件导出。

/// 悬停态包装：样例几乎所有控件都靠 `:hover` 换底色/抬升，
/// Flutter 侧统一经此拿 hovered，避免每个控件各写一份 MouseRegion。
class DesktopHover extends StatefulWidget {
  const DesktopHover({
    required this.builder,
    this.enabled = true,
    this.cursor = SystemMouseCursors.click,
    super.key,
  });

  final Widget Function(BuildContext context, bool hovered) builder;
  final bool enabled;
  final MouseCursor cursor;

  @override
  State<DesktopHover> createState() => _DesktopHoverState();
}

class _DesktopHoverState extends State<DesktopHover> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled ? widget.cursor : SystemMouseCursors.basic,
      onEnter: (_) {
        if (widget.enabled &&
            !_hovered &&
            !DesktopScrollMotion.isWheelScrolling) {
          setState(() => _hovered = true);
        }
      },
      onHover: (_) {
        if (widget.enabled &&
            !_hovered &&
            !DesktopScrollMotion.isWheelScrolling) {
          setState(() => _hovered = true);
        }
      },
      onExit: (_) {
        if (_hovered) {
          setState(() => _hovered = false);
        }
      },
      child: widget.builder(context, widget.enabled && _hovered),
    );
  }
}

enum DesktopButtonVariant { primary, soft, ghost, glass, danger, dangerGhost }

/// 样例 `.btn`：34/42 两档高度，10/12 圆角，按下轻微缩放。
class DesktopButton extends StatelessWidget {
  const DesktopButton({
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = DesktopButtonVariant.ghost,
    this.large = false,
    this.fullWidth = false,
    this.active = false,
    this.subtle = false,
    this.foregroundOverride,
    this.busy = false,
    this.tooltip,
    this.topZone = false,
    super.key,
  });

  const DesktopButton.iconOnly({
    required IconData this.icon,
    required this.onPressed,
    this.variant = DesktopButtonVariant.soft,
    this.large = false,
    this.active = false,
    this.subtle = false,
    this.foregroundOverride,
    this.tooltip,
    this.topZone = false,
    super.key,
  }) : label = null,
       fullWidth = false,
       busy = false;

  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final DesktopButtonVariant variant;
  final bool large;
  final bool fullWidth;
  final bool active;
  final bool subtle;
  final Color? foregroundOverride;
  final bool busy;
  final String? tooltip;
  final bool topZone;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final controlStyle = DesktopControlSurfaceStyle.resolve(
      context,
      topZone: topZone,
      subtle: subtle,
    );
    final enabled = onPressed != null && !busy;
    final height =
        large ? DesktopMetrics.buttonLargeHeight : DesktopMetrics.buttonHeight;
    final radius =
        large ? DesktopMetrics.radiusButtonLarge : DesktopMetrics.radiusButton;
    final useOpticalGlass =
        controlStyle.useGlassBlur && variant == DesktopButtonVariant.soft;
    final (background, hoverBackground, foreground, border) = switch (variant) {
      DesktopButtonVariant.primary => (
        skin.accent,
        skin.accent,
        skin.accentInk,
        null,
      ),
      DesktopButtonVariant.soft =>
        controlStyle.onWallpaper
            ? (
              active ? controlStyle.hoverFill : controlStyle.fill,
              controlStyle.hoverFill,
              controlStyle.text,
              controlStyle.border,
            )
            : (
              active ? skin.raise3 : controlStyle.fill,
              controlStyle.hoverFill,
              controlStyle.text,
              subtle ? controlStyle.border : null,
            ),
      DesktopButtonVariant.ghost =>
        controlStyle.onWallpaper
            ? (
              active
                  ? controlStyle.fill
                  : controlStyle.fill.withValues(alpha: 0),
              controlStyle.hoverFill,
              controlStyle.text,
              null,
            )
            : (
              active ? skin.raise3 : skin.raise2.withValues(alpha: 0),
              skin.raise2,
              skin.text,
              null,
            ),
      DesktopButtonVariant.glass =>
        LowPerfScope.isSolidSurface(context)
            ? (
              active
                  ? DesktopPalette.solidGlassFillHover
                  : DesktopPalette.solidGlassFill,
              DesktopPalette.solidGlassFillHover,
              active ? skin.brightAccent : DesktopPalette.solidGlassInk,
              active
                  ? skin.brightAccent.withValues(alpha: 0.62)
                  : DesktopPalette.solidGlassEdge,
            )
            : (
              active ? skin.onStageWash(0.28) : skin.onStageWash(0.14),
              active ? skin.onStageWash(0.34) : skin.onStageWash(0.24),
              active ? skin.brightAccent : skin.onStage,
              active
                  ? skin.brightAccent.withValues(alpha: 0.62)
                  : skin.onStageWash(0.22),
            ),
      DesktopButtonVariant.danger => (
        DesktopPalette.danger,
        Color.lerp(DesktopPalette.danger, Colors.white, 0.12)!,
        Colors.white,
        null,
      ),
      DesktopButtonVariant.dangerGhost => (
        DesktopPalette.danger.withValues(alpha: 0),
        DesktopPalette.danger.withValues(alpha: 0.14),
        controlStyle.onWallpaper ? controlStyle.text : skin.text,
        Colors.transparent,
      ),
    };

    Widget content = DesktopHover(
      enabled: enabled,
      builder: (context, hovered) {
        final resolved = hovered ? hoverBackground : background;
        final isDangerGhostHovered =
            hovered && variant == DesktopButtonVariant.dangerGhost;
        final effectiveForeground =
            foregroundOverride ??
            (isDangerGhostHovered ? DesktopPalette.danger : foreground);
        final effectiveBorder =
            isDangerGhostHovered
                ? DesktopPalette.danger.withValues(alpha: 0.45)
                : (hovered &&
                        variant == DesktopButtonVariant.soft &&
                        controlStyle.onWallpaper
                    ? controlStyle.hoverBorder
                    : border);
        final textShadows =
            variant == DesktopButtonVariant.soft ||
                    variant == DesktopButtonVariant.ghost
                ? controlStyle.textShadows
                : null;
        final box = AnimatedContainer(
          duration: DesktopMotion.of(context, DesktopMotion.fast),
          curve: DesktopMotion.ease,
          height: height,
          // 样例 `desktop.css:70-74`：primary hover 抬 1px，按下整体缩到 0.96。
          transform: Matrix4.translationValues(
            0,
            hovered && variant == DesktopButtonVariant.primary ? -1 : 0,
            0,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: label == null ? 0 : (large ? 20 : 14),
          ),
          // 图标按钮保持与当前高度一致的正方形（36×36 / 42×42），与同排大按钮对齐。
          width: label == null ? height : null,
          decoration: BoxDecoration(
            color: resolved,
            borderRadius: BorderRadius.circular(radius),
            border:
                effectiveBorder == null
                    ? null
                    : Border.all(color: effectiveBorder),
            boxShadow:
                variant == DesktopButtonVariant.primary
                    ? [
                      BoxShadow(
                        color: skin.accentWash(hovered ? 0.42 : 0.28),
                        blurRadius: hovered ? 28 : 20,
                        offset: Offset(0, hovered ? 10 : 8),
                        spreadRadius: -8,
                      ),
                    ]
                    : (variant == DesktopButtonVariant.soft
                        ? controlStyle.surfaceShadows
                        : null),
          ),
          child: Row(
            // Wrap/Row 给的是松约束：mainAxisSize.max 会让按钮撑满整行，
            // 只有 fullWidth 才该铺满，其余按内容收宽。
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox(
                  width: DesktopMetrics.iconSmall,
                  height: DesktopMetrics.iconSmall,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: effectiveForeground,
                  ),
                )
              else if (icon != null)
                DesktopConfirmPop(
                  active: active,
                  child: Icon(
                    icon,
                    size:
                        label == null && large
                            ? 17
                            : large
                            ? 16
                            : DesktopMetrics.iconSmall,
                    color: effectiveForeground,
                  ),
                ),
              if (label != null) ...[
                if (icon != null || busy) const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (large
                            ? DesktopType.buttonLarge(effectiveForeground)
                            : DesktopType.button(effectiveForeground))
                        .copyWith(shadows: textShadows),
                  ),
                ),
              ],
            ],
          ),
        );
        if (variant == DesktopButtonVariant.glass) {
          return DesktopGlassSurface(
            borderRadius: BorderRadius.circular(radius),
            blur: 16,
            saturation: 1.0,
            child: box,
          );
        }
        if (useOpticalGlass) {
          return DesktopGlassSurface(
            borderRadius: BorderRadius.circular(radius),
            blur: controlStyle.blur,
            saturation: controlStyle.saturation,
            child: box,
          );
        }
        return box;
      },
    );

    content = Opacity(
      opacity: enabled ? 1 : 0.4,
      alwaysIncludeSemantics: true,
      child: content,
    );
    content = GestureDetector(
      onTap: enabled ? onPressed : null,
      behavior: HitTestBehavior.opaque,
      child: content,
    );
    // 按下反馈：`.btn:active{transform:scale(.96)}`。
    content = DesktopPressScale(enabled: enabled, scale: 0.96, child: content);
    if (fullWidth) {
      content = SizedBox(width: double.infinity, child: content);
    }
    if (tooltip != null) {
      content = Tooltip(message: tooltip!, child: content);
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: label ?? tooltip,
      child: DesktopFocusOutline(
        radius: radius,
        onActivate: enabled ? onPressed : null,
        child: content,
      ),
    );
  }
}

/// 样例 `.tb-btn`：32 方形、9 圆角、激活态染强调色，可挂角标。
class DesktopIconButton extends StatelessWidget {
  const DesktopIconButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.active = false,
    this.size,
    this.iconSize,
    this.badge,
    this.badgeColor,
    this.color,
    this.glyph,
    super.key,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool active;
  final double? size;
  final double? iconSize;
  final int? badge;
  final Color? badgeColor;
  final Color? color;

  /// 自定义图形：需要自带过渡的图标（如主题切换的日/月交接）走这里，
  /// 传了就不再用 [icon]。
  final Widget? glyph;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final tone = onCard ? null : DesktopCanvasTextTone.of(context);
    final side = size ?? DesktopMetrics.iconButtonSize;
    final radius =
        side >= DesktopMetrics.iconButtonBigSize
            ? DesktopMetrics.radiusIconButtonBig
            : DesktopMetrics.radiusIconButton;
    final enabled = onPressed != null;
    final idleColor = tone?.text2 ?? skin.text2;
    final hoverColor = tone?.text ?? skin.text;
    final accentColor = tone?.accent ?? skin.accent;
    final foreground = color ?? (active ? accentColor : idleColor);
    Widget button = DesktopHover(
      enabled: enabled,
      builder:
          (context, hovered) => AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            width: side,
            height: side,
            decoration: BoxDecoration(
              color:
                  active
                      ? skin.accentWash(0.14)
                      : hovered
                      ? (tone != null && tone.onDarkBackdrop
                          ? tone.hoverFill
                          : skin.raise2)
                      : skin.raise2.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(radius),
            ),
            child:
                glyph ??
                DesktopConfirmPop(
                  active: active,
                  child: Icon(
                    icon,
                    size: iconSize ?? DesktopMetrics.iconSmall + 1,
                    color: hovered && !active ? hoverColor : foreground,
                  ),
                ),
          ),
    );
    if (badge != null && badge! > 0) {
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          Positioned(
            top: 2,
            right: 1,
            child: DesktopBadgePop(
              value: badge!,
              child: Container(
                constraints: const BoxConstraints(minWidth: 15),
                height: 15,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: badgeColor ?? skin.accent,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusPill,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  badge! > 99 ? '99+' : '$badge',
                  style: DesktopType.quietSmall(
                    skin.accentInk,
                  ).copyWith(fontWeight: FontWeight.w700, height: 1.0),
                ),
              ),
            ),
          ),
        ],
      );
    }
    button = Opacity(
      opacity: enabled ? 1 : 0.4,
      alwaysIncludeSemantics: true,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: button,
      ),
    );
    // `.tb-btn:active { transform: scale(.88) }`：按下瞬间缩一下，松手回弹。
    button = DesktopPressScale(enabled: enabled, child: button);
    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusIconButton,
        onActivate: enabled ? onPressed : null,
        child: button,
      ),
    );
  }
}

/// 样例 `.chip`：静态标签；`solid` 为强调色实底。
class DesktopChip extends StatelessWidget {
  const DesktopChip(
    this.label, {
    this.icon,
    this.solid = false,
    this.tone,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool solid;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final canvasTone = DesktopCanvasTextTone.of(context);
    final seed = tone ?? canvasTone.text2;
    final background =
        solid
            ? (tone ?? skin.accent)
            : tone == null
            ? canvasTone.hoverFill
            : seed.withValues(alpha: 0.16);
    final foreground =
        solid
            ? (tone == null || tone == skin.accent
                ? skin.accentInk
                : skin.onStage)
            : tone == null
            ? canvasTone.text2
            : seed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        border:
            solid
                ? null
                : Border.all(
                  color:
                      tone == null
                          ? canvasTone.hairline
                          : seed.withValues(alpha: 0.30),
                ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: DesktopType.chip(foreground).copyWith(
              fontWeight: solid ? FontWeight.w600 : FontWeight.w500,
              shadows: solid || tone != null ? null : canvasTone.textShadows,
            ),
          ),
        ],
      ),
    );
  }
}

/// 样例 `.chip-btn`：可点筛选胶囊，选中为强调色实底。
class DesktopChipButton extends StatelessWidget {
  const DesktopChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.dashed = false,
    this.soft = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool dashed;

  /// `false`（默认）：实心 `skin.accent` + `skin.accentInk` + `w600`（`desktop.css:66-67`）；
  /// `true`：`accentWash(0.18)` + `accentWash(0.45)` 边框 + `skin.text`（`more.css:21`，Music Tracks 专用）。
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final controlStyle = DesktopControlSurfaceStyle.resolve(
      context,
      subtle: true,
    );
    final borderColor =
        selected
            ? (soft ? skin.accentWash(0.45) : skin.accent)
            : controlStyle.onWallpaper
            ? controlStyle.border
            : skin.line;
    final idleFill =
        controlStyle.onWallpaper
            ? controlStyle.fill
            : skin.raise2.withValues(alpha: 0);
    final hoverFill =
        controlStyle.onWallpaper ? controlStyle.hoverFill : skin.raise2;
    final pillRadius = BorderRadius.circular(DesktopMetrics.radiusPill);
    return DesktopPressScale(
      enabled: true,
      scale: 0.975,
      child: DesktopHover(
        builder: (context, hovered) {
          final labelColor =
              selected
                  ? (soft
                      ? (controlStyle.onWallpaper
                          ? controlStyle.text
                          : skin.text)
                      : skin.accentInk)
                  : controlStyle.onWallpaper
                  ? (hovered ? controlStyle.text : controlStyle.textMuted)
                  : hovered
                  ? skin.text
                  : skin.text2;
          Widget body = AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            constraints: const BoxConstraints(
              minHeight: DesktopMetrics.chipHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
            decoration: BoxDecoration(
              color:
                  selected
                      ? (soft
                          ? (controlStyle.onWallpaper &&
                                  !controlStyle.solidOverBackdrop
                              ? Color.alphaBlend(
                                skin.accentWash(dashed ? 0.20 : 0.24),
                                controlStyle.fill,
                              )
                              : skin.accentWash(dashed ? 0.14 : 0.18))
                          : skin.accent)
                      : hovered
                      ? hoverFill
                      : idleFill,
              borderRadius: pillRadius,
              border: Border.all(
                color: dashed && !selected ? Colors.transparent : borderColor,
              ),
              boxShadow: !selected || soft ? controlStyle.surfaceShadows : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: DesktopType.chipButton(labelColor).copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    shadows:
                        selected && !soft ? null : controlStyle.textShadows,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: DesktopType.micro(
                      selected && !soft
                          ? skin.accentInk.withValues(alpha: 0.78)
                          : controlStyle.onWallpaper
                          ? controlStyle.textMuted
                          : skin.text3,
                    ),
                  ),
                ],
              ],
            ),
          );
          if (dashed && !selected) {
            body = CustomPaint(
              painter: _DashedPillBorderPainter(
                color:
                    controlStyle.onWallpaper
                        ? controlStyle.border
                        : hovered
                        ? skin.line2
                        : skin.line,
              ),
              child: body,
            );
          }
          if (controlStyle.useGlassBlur && (!selected || soft)) {
            body = DesktopGlassSurface(
              borderRadius: pillRadius,
              blur: controlStyle.blur,
              saturation: controlStyle.saturation,
              child: body,
            );
          }
          return GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: body,
          );
        },
      ),
    );
  }
}

/// 样例 `.slider`：4px 轨道，悬停抬到 6px 并露出白色滑柄。
class DesktopSlider extends StatefulWidget {
  const DesktopSlider({
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 0,
    this.onCommit,
    this.width,
    this.height = 16,
    this.trackColor,
    this.fillColor,
    this.thumbColor,
    this.trackFill = true,
    this.thumbAlwaysVisible = false,
    this.thumbGlow = false,
    this.growTrackOnActive = true,
    this.thumbRadius = 6,
    this.thumbInset = 0,
    this.keyboardStep,
    super.key,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onCommit;
  final double? width;
  final double height;
  final Color? trackColor;
  final Color? fillColor;
  final Color? thumbColor;
  final bool trackFill;
  final bool thumbAlwaysVisible;
  final bool thumbGlow;
  final bool growTrackOnActive;
  final double thumbRadius;
  final double thumbInset;
  final double? keyboardStep;

  @override
  State<DesktopSlider> createState() => _DesktopSliderState();
}

class _DesktopSliderState extends State<DesktopSlider> {
  bool _dragging = false;
  bool _hovered = false;
  bool _focused = false;

  double _valueOf(double dx, double width) {
    if (width <= 0 || widget.max <= widget.min) {
      return widget.min;
    }
    final trackWidth =
        (width - widget.thumbInset * 2).clamp(1.0, width).toDouble();
    return widget.min +
        ((dx - widget.thumbInset) / trackWidth).clamp(0.0, 1.0) *
            (widget.max - widget.min);
  }

  /// 样例 `ui.tsx:51-52`：方向键步进可选范围的二十分之一。
  double get _step =>
      widget.keyboardStep ??
      (widget.max - widget.min).clamp(0.0, double.infinity) / 20;

  void _nudge(double delta) {
    final next = (widget.value + delta).clamp(widget.min, widget.max);
    if (next != widget.value) {
      widget.onChanged(next);
      widget.onCommit?.call(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final active = _dragging || _hovered || _focused;
    final fraction =
        widget.max <= widget.min
            ? 0.0
            : ((widget.value - widget.min) / (widget.max - widget.min)).clamp(
              0.0,
              1.0,
            );
    final fillColor = widget.fillColor ?? skin.accent;
    final thumbColor = widget.thumbColor ?? skin.onStage;
    final thumbSize = widget.thumbRadius * 2;
    final thumbScale = active ? 1.0 : (widget.thumbAlwaysVisible ? 0.85 : 0.0);
    return Focus(
      canRequestFocus: true,
      onFocusChange: (value) => setState(() => _focused = value),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowDown) {
          _nudge(-_step);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.arrowUp) {
          _nudge(_step);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        slider: true,
        value: widget.value.round().toString(),
        increasedValue:
            (widget.value + _step)
                .clamp(widget.min, widget.max)
                .round()
                .toString(),
        decreasedValue:
            (widget.value - _step)
                .clamp(widget.min, widget.max)
                .round()
                .toString(),
        onIncrease: () => _nudge(_step),
        onDecrease: () => _nudge(-_step),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    final next = _valueOf(details.localPosition.dx, width);
                    widget.onChanged(next);
                    widget.onCommit?.call(next);
                  },
                  onHorizontalDragStart: (details) {
                    setState(() => _dragging = true);
                    widget.onChanged(_valueOf(details.localPosition.dx, width));
                  },
                  onHorizontalDragUpdate:
                      (details) => widget.onChanged(
                        _valueOf(details.localPosition.dx, width),
                      ),
                  onHorizontalDragEnd: (_) {
                    setState(() => _dragging = false);
                    widget.onCommit?.call(widget.value);
                  },
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        // 样例 `.slider .track { transition: height .2s }`。
                        duration: MotionToken.reduced(
                          context,
                          DesktopMotion.fast,
                        ),
                        curve: MotionToken.curve,
                        height: widget.growTrackOnActive && active ? 6 : 4,
                        decoration: BoxDecoration(
                          color: widget.trackColor ?? skin.raise3,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child:
                              widget.trackFill
                                  ? FractionallySizedBox(
                                    widthFactor: fraction,
                                    heightFactor: 1.0,
                                    child: SizedBox.expand(
                                      child: ColoredBox(color: fillColor),
                                    ),
                                  )
                                  : const SizedBox.shrink(),
                        ),
                      ),
                      Positioned(
                        left:
                            widget.thumbInset +
                            (width - widget.thumbInset * 2) * fraction -
                            widget.thumbRadius,
                        child: AnimatedScale(
                          duration: MotionToken.reduced(
                            context,
                            DesktopMotion.fast,
                          ),
                          curve: DesktopMotion.spring,
                          scale: thumbScale,
                          child: Container(
                            width: thumbSize,
                            height: thumbSize,
                            decoration: BoxDecoration(
                              color: thumbColor,
                              shape: BoxShape.circle,
                              boxShadow: <BoxShadow>[
                                if (widget.thumbGlow)
                                  BoxShadow(
                                    color: thumbColor.withValues(alpha: 0.22),
                                    spreadRadius: active ? 7 : 4,
                                  )
                                else if (active && widget.thumbAlwaysVisible)
                                  BoxShadow(
                                    color: fillColor.withValues(alpha: 0.30),
                                    blurRadius: 8,
                                    spreadRadius: 2.5,
                                  ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.40),
                                  blurRadius: 6,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedPillBorderPainter extends CustomPainter {
  const _DashedPillBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final path = Path()..addRRect(rrect.deflate(0.5));
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 样例 `.toggle`：38×22 轨道 + 16 圆点。
class DesktopToggle extends StatelessWidget {
  const DesktopToggle({
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Semantics(
      // 样例 `ui.tsx:36`：开关是 `role=switch aria-checked`，不是按钮。
      toggled: value,
      label: label,
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusPill,
        onActivate: () => onChanged(!value),
        child: DesktopHover(
          builder:
              (context, _) => GestureDetector(
                onTap: () => onChanged(!value),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  // 样例 `.toggle { transition: background .25s }`。
                  duration: MotionToken.reduced(
                    context,
                    DesktopMotion.springHover,
                  ),
                  curve: MotionToken.curve,
                  width: 38,
                  height: 22,
                  decoration: BoxDecoration(
                    color: value ? skin.accent : skin.raise3,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusPill,
                    ),
                  ),
                  child: AnimatedAlign(
                    // 样例 `.toggle i { transition: transform .35s var(--spring) }`；
                    // 位移 16px 由 38 - 16 - 3×2 自然推出。
                    duration: MotionToken.reduced(context, DesktopMotion.lift),
                    curve: DesktopMotion.spring,
                    alignment:
                        value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: DesktopSkin.of(context).onStage,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

/// 桌面分段控件（样例 `.seg`）：固定高度（常规 36px / 紧凑 32px），指示块按选中项
/// 实测宽度弹簧滑动，消费全场景 8 态材质（Glass 光学磨砂 / Solid 哑光实底）。
///
/// 支持 `value == null`（如处于次级个人清单视图时主分段无选中态，点击主分段再点亮），
/// 避免主分段与次级按钮同时高亮或点击当前隐式值失效。
class DesktopSeg<T> extends StatefulWidget {
  const DesktopSeg({
    required this.options,
    required this.value,
    required this.onChanged,
    required this.labelOf,
    this.small = false,
    this.subtle = false,
    this.topZone = false,
    super.key,
  });

  final List<T> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;
  final bool small;

  /// 次级筛选分段（如 `全部 / 图书 / 漫画`）开启轻量材质，避免与主导航 Tab 抢视觉重心。
  final bool subtle;
  final bool topZone;

  @override
  State<DesktopSeg<T>> createState() => _DesktopSegState<T>();
}

class _DesktopSegState<T> extends State<DesktopSeg<T>> {
  final Map<T, GlobalKey> _keys = <T, GlobalKey>{};
  final GlobalKey _stackKey = GlobalKey();
  Rect _indicator = Rect.zero;
  bool _animateIndicator = false;

  GlobalKey _keyFor(T option) => _keys.putIfAbsent(option, GlobalKey.new);

  void _measure() {
    final current = widget.value;
    if (current == null || !widget.options.contains(current)) {
      if (_indicator != Rect.zero) {
        setState(() {
          _indicator = Rect.zero;
          _animateIndicator = false;
        });
      }
      return;
    }
    final box =
        _keys[current]?.currentContext?.findRenderObject() as RenderBox?;
    final host = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || host == null || !box.attached || !host.attached) {
      return;
    }
    final origin = box.localToGlobal(Offset.zero, ancestor: host);
    final next = Rect.fromLTWH(
      origin.dx,
      origin.dy,
      box.size.width,
      box.size.height,
    );
    if (next != _indicator) {
      final hadIndicator = _indicator != Rect.zero;
      setState(() {
        _indicator = next;
        _animateIndicator = hadIndicator;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _measure();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _measure();
      }
    });
  }

  @override
  void didUpdateWidget(DesktopSeg<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == null && _indicator != Rect.zero) {
      _indicator = Rect.zero;
      _animateIndicator = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _measure();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final style = DesktopControlSurfaceStyle.resolve(
      context,
      topZone: widget.topZone,
      subtle: widget.subtle,
    );
    final height =
        widget.small ? DesktopMetrics.segSmallHeight : DesktopMetrics.segHeight;
    final horizontal = widget.small ? 11.0 : 14.0;
    final outerRadius = BorderRadius.circular(DesktopMetrics.radiusSeg);
    final innerRadius = BorderRadius.circular(DesktopMetrics.radiusSegThumb);
    final moveDuration =
        _animateIndicator
            ? MotionToken.reduced(context, DesktopMotion.modal)
            : Duration.zero;

    Widget track = Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: style.segTrackFill,
        borderRadius: outerRadius,
        border: Border.all(color: style.border),
        boxShadow: style.surfaceShadows,
      ),
      child: Stack(
        key: _stackKey,
        children: [
          if (_indicator != Rect.zero)
            AnimatedPositioned(
              duration: moveDuration,
              curve: DesktopMotion.spring,
              left: _indicator.left,
              top: _indicator.top,
              width: _indicator.width,
              height: _indicator.height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: style.segThumbFill,
                  borderRadius: innerRadius,
                  border:
                      style.segThumbBorder == null
                          ? null
                          : Border.all(color: style.segThumbBorder!),
                  boxShadow: [
                    BoxShadow(
                      color: style.segThumbShadow,
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in widget.options)
                Semantics(
                  key: _keyFor(option),
                  button: true,
                  selected: widget.value != null && option == widget.value,
                  inMutuallyExclusiveGroup: true,
                  child: DesktopFocusOutline(
                    radius: DesktopMetrics.radiusSegThumb,
                    onActivate: () => widget.onChanged(option),
                    child: DesktopPressScale(
                      enabled: true,
                      scale: 0.975,
                      child: DesktopHover(
                        builder: (context, hovered) {
                          final selected =
                              widget.value != null && option == widget.value;
                          final textColor =
                              selected || hovered
                                  ? style.text
                                  : style.textMuted;
                          return GestureDetector(
                            onTap: () => widget.onChanged(option),
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              alignment: Alignment.center,
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontal,
                              ),
                              child: Text(
                                widget.labelOf(option),
                                maxLines: 1,
                                softWrap: false,
                                style: (widget.small
                                        ? DesktopType.navItem(textColor)
                                        : DesktopType.dense(textColor))
                                    .copyWith(
                                      height: 1.15,
                                      fontWeight:
                                          selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                      shadows: style.textShadows,
                                    ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    if (style.useGlassBlur) {
      track = DesktopGlassSurface(
        borderRadius: outerRadius,
        blur: style.blur,
        saturation: style.saturation,
        child: track,
      );
    }

    return track;
  }
}
