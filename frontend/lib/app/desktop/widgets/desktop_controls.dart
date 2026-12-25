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
part 'desktop_controls_slider.dart';
part 'desktop_controls_toggle.dart';
part 'desktop_controls_seg.dart';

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
  final Color? foregroundOverride;
  final bool busy;
  final String? tooltip;
  final bool topZone;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final solid = LowPerfScope.isSolidSurface(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final backdropActive =
        !onCard && DesktopShellScope.isBackdropActive(context);
    final overDarkBd =
        !solid &&
        backdropActive &&
        DesktopShellScope.isLightOnDarkBackdrop(
          context,
          isDarkTheme: skin.isDark,
          topZone: topZone,
        );
    final darkOnDarkBd =
        !solid &&
        backdropActive &&
        skin.isDark &&
        DesktopShellScope.resolvedBackdropInkIsLight(
          context,
          isDarkTheme: true,
          topZone: topZone,
        );
    final overBrightBd =
        !solid &&
        backdropActive &&
        !DesktopShellScope.resolvedBackdropInkIsLight(
          context,
          isDarkTheme: skin.isDark,
          topZone: topZone,
        );
    final solidOverBd = solid && backdropActive;
    final enabled = onPressed != null && !busy;
    final height =
        large ? DesktopMetrics.buttonLargeHeight : DesktopMetrics.buttonHeight;
    final radius =
        large ? DesktopMetrics.radiusButtonLarge : DesktopMetrics.radiusButton;
    final (background, hoverBackground, foreground, border) = switch (variant) {
      DesktopButtonVariant.primary => (
        skin.accent,
        skin.accent,
        skin.accentInk,
        null,
      ),
      DesktopButtonVariant.soft =>
        overDarkBd
            ? (
              DesktopPalette.wallpaperControlGlassTop,
              DesktopPalette.wallpaperControlGlassHover,
              DesktopPalette.wallpaperControlInk,
              DesktopPalette.wallpaperControlBorder,
            )
            : darkOnDarkBd
            ? (
              DesktopPalette.wallpaperControlSolidFill,
              DesktopPalette.wallpaperControlSolidHover,
              DesktopPalette.wallpaperControlInk,
              DesktopPalette.wallpaperControlBorder,
            )
            : overBrightBd
            ? (
              DesktopPalette.brightWallpaperControlGlass,
              DesktopPalette.brightWallpaperControlHover,
              DesktopPalette.canvasDarkText,
              DesktopPalette.brightWallpaperControlBorder,
            )
            : solidOverBd
            ? (
              active ? skin.raise3 : skin.panelSolid,
              skin.raise2,
              skin.text,
              skin.line,
            )
            : (
              active ? skin.raise3 : skin.raise2,
              skin.raise3,
              skin.text,
              null,
            ),
      DesktopButtonVariant.ghost =>
        overDarkBd
            ? (
              active
                  ? DesktopPalette.wallpaperControlGlassHover
                  : DesktopPalette.wallpaperControlGlassBottom.withValues(
                    alpha: 0,
                  ),
              DesktopPalette.wallpaperControlGlassTop,
              DesktopPalette.wallpaperControlInk,
              null,
            )
            : overBrightBd
            ? (
              active
                  ? DesktopPalette.brightWallpaperControlGlass
                  : DesktopPalette.brightWallpaperControlGlass.withValues(
                    alpha: 0,
                  ),
              DesktopPalette.brightWallpaperControlGlass,
              DesktopPalette.canvasDarkText,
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
              active ? skin.accent : DesktopPalette.solidGlassInk,
              active ? skin.accentWash(0.55) : DesktopPalette.solidGlassEdge,
            )
            : (
              active ? skin.onStageWash(0.28) : skin.onStageWash(0.14),
              active ? skin.onStageWash(0.34) : skin.onStageWash(0.24),
              active ? skin.accent : skin.onStage,
              active ? skin.accentWash(0.55) : skin.onStageWash(0.22),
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
        overDarkBd
            ? DesktopPalette.wallpaperControlInk
            : overBrightBd
            ? DesktopPalette.canvasDarkText
            : skin.text,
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
                : border;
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
          // 图标按钮保持与当前高度一致的正方形（34×34 / 42×42），与同排大按钮对齐。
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
                    : null,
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
                    style:
                        large
                            ? DesktopType.buttonLarge(effectiveForeground)
                            : DesktopType.button(effectiveForeground),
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
            saturation: 1.4,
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
    final solid = LowPerfScope.isSolidSurface(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final backdropActive =
        !onCard && DesktopShellScope.isBackdropActive(context);
    final overDarkBd =
        !solid &&
        backdropActive &&
        DesktopShellScope.isLightOnDarkBackdrop(
          context,
          isDarkTheme: skin.isDark,
        );
    final darkOnDarkBd =
        !solid &&
        backdropActive &&
        skin.isDark &&
        DesktopShellScope.resolvedBackdropInkIsLight(
          context,
          isDarkTheme: true,
        );
    final overBrightBd =
        !solid &&
        backdropActive &&
        !DesktopShellScope.resolvedBackdropInkIsLight(
          context,
          isDarkTheme: skin.isDark,
        );
    final solidOverBd = solid && backdropActive;
    final borderColor =
        selected
            ? (soft ? skin.accentWash(0.45) : skin.accent)
            : overDarkBd || darkOnDarkBd
            ? DesktopPalette.wallpaperControlBorder
            : overBrightBd
            ? DesktopPalette.brightWallpaperControlBorder
            : skin.line;
    final idleFill =
        overDarkBd
            ? DesktopPalette.wallpaperControlGlassBottom
            : darkOnDarkBd
            ? DesktopPalette.wallpaperControlSolidFill
            : overBrightBd
            ? DesktopPalette.brightWallpaperControlGlass
            : solidOverBd
            ? skin.panelSolid
            : skin.raise2.withValues(alpha: 0);
    final hoverFill =
        overDarkBd
            ? DesktopPalette.wallpaperControlGlassHover
            : darkOnDarkBd
            ? DesktopPalette.wallpaperControlSolidHover
            : overBrightBd
            ? DesktopPalette.brightWallpaperControlHover
            : skin.raise2;
    return DesktopPressScale(
      enabled: true,
      scale: 0.975,
      child: DesktopHover(
        builder: (context, hovered) {
          final labelColor =
              selected
                  ? (soft
                      ? (overDarkBd
                          ? DesktopPalette.wallpaperControlInk
                          : overBrightBd
                          ? DesktopPalette.canvasDarkText
                          : skin.text)
                      : skin.accentInk)
                  : overDarkBd
                  ? DesktopPalette.wallpaperControlInk
                  : overBrightBd
                  ? DesktopPalette.canvasDarkText
                  : hovered
                  ? skin.text
                  : skin.text2;
          Widget body = AnimatedContainer(
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color:
                  selected
                      ? (soft
                          ? skin.accentWash(dashed ? 0.14 : 0.18)
                          : skin.accent)
                      : hovered
                      ? hoverFill
                      : idleFill,
              borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
              border: Border.all(
                color: dashed && !selected ? Colors.transparent : borderColor,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: DesktopType.chipButton(labelColor).copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: DesktopType.micro(
                      selected && !soft
                          ? skin.accentInk.withValues(alpha: 0.78)
                          : overDarkBd
                          ? DesktopPalette.wallpaperControlInkMuted
                          : overBrightBd
                          ? DesktopPalette.canvasDarkText2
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
                    overDarkBd
                        ? DesktopPalette.wallpaperControlBorder
                        : hovered
                        ? skin.line2
                        : skin.line,
              ),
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
