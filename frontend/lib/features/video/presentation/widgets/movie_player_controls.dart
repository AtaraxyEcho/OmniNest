import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

import 'package:omninest/features/video/presentation/widgets/movie_player_icons.dart';

/// 播放器控制层使用的统一图标按钮。
class MoviePlayerIconButton extends StatelessWidget {
  const MoviePlayerIconButton({
    this.icon,
    this.glyph,
    required this.onPressed,
    required this.tooltip,
    this.size,
    this.iconSize = 24,
    this.selected = false,
    this.selectedColor,
    this.filled = false,
    this.glassCircle = false,
    super.key,
  }) : assert(icon != null || glyph != null);

  final IconData? icon;
  final MoviePlayerGlyphKind? glyph;
  final VoidCallback? onPressed;

  /// 图标按钮的可见说明与无障碍标签；调用方必须提供已本地化的文案。
  final String tooltip;
  final double? size;
  final double iconSize;
  final bool selected;
  final Color? selectedColor;
  final bool filled;
  final bool glassCircle;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    final targetSize = size ?? (isMobilePlatform ? 48.0 : 44.0);
    final button = IconButton(
      onPressed: onPressed,
      // 选中态（如已选音轨/字幕）必须进入无障碍语义，仅高亮背景读屏用户无法感知。
      isSelected: selected,
      icon:
          glyph != null
              ? MoviePlayerGlyph(kind: glyph!, size: iconSize)
              : Icon(icon, size: iconSize),
      constraints: BoxConstraints.tightFor(
        width: targetSize,
        height: targetSize,
      ),
      padding: EdgeInsets.zero,
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.playerControlMuted.withValues(alpha: 0.38);
          }
          if (selected) {
            return selectedColor ?? colors.playerControlForeground;
          }
          return colors.playerControlMuted;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colors.playerControlHover.withValues(alpha: 0.90);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused) ||
              selected ||
              filled) {
            return colors.playerControlHover;
          }
          return Colors.transparent;
        }),
        overlayColor: WidgetStatePropertyAll(
          colors.playerControlForeground.withValues(alpha: 0.08),
        ),
        shape: const WidgetStatePropertyAll(CircleBorder()),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: colors.playerFocusRing, width: 1.5);
          }
          return BorderSide.none;
        }),
      ),
    );
    final Widget wrapped =
        glassCircle
            ? ClipOval(
              child: MobileEnvBlur(
                sigma: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withValues(alpha: 0.32),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: button,
                ),
              ),
            )
            : button;
    // 空字符串仍会生成空无障碍标签；保持无标签的视觉按钮但不制造朗读节点。
    if (tooltip.trim().isEmpty) {
      return wrapped;
    }
    return Tooltip(message: tooltip, child: wrapped);
  }
}

class SpeedButton extends StatelessWidget {
  const SpeedButton({required this.speed, required this.onTap, super.key});

  final double speed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    final env = context.env;
    final desktopSkin = DesktopSkin.maybeOf(context);
    final isNonDefault = (speed - 1.0).abs() > 0.01;
    // 对齐原型 media.css:138-140 `.mxp-chip.on`：恒暗视频舞台保持亮强调色。
    final fg =
        isNonDefault
            ? (desktopSkin?.brightAccent ?? env.accent)
            : colors.playerControlForeground;
    final bg = Colors.black.withValues(alpha: 0.32);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Tooltip(
      message: AppLocalizations.of(context).videoPlaybackSpeed,
      child: TextButton(
        onPressed: onTap,
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(48, isTablet ? 42 : 36)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          foregroundColor: WidgetStatePropertyAll(fg),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (isNonDefault) return bg;
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused) ||
                states.contains(WidgetState.pressed)) {
              return colors.playerControlHover;
            }
            return bg;
          }),
          shape: WidgetStatePropertyAll(
            StadiumBorder(
              side: BorderSide(
                color:
                    isNonDefault
                        ? Colors.transparent
                        : Colors.white.withValues(alpha: 0.2),
              ),
            ),
          ),
        ),
        child: Text(
          '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
          style: TextStyle(
            color: fg,
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: TextStyle(
                color: colors.playerControlMuted.withValues(alpha: 0.72),
                fontSize: AppTypography.bodyMedium,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: colors.playerControlForeground,
                fontSize: AppTypography.bodyMedium,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AspectRatioOption {
  const AspectRatioOption({
    required this.label,
    required this.ratio,
    required this.icon,
    this.isFill = false,
  });

  final String label;
  final double? ratio;
  final IconData icon;
  final bool isFill;

  static List<AspectRatioOption> options(BuildContext context) => [
    AspectRatioOption(
      label: AppLocalizations.of(context).videoOriginalAspectRatio,
      ratio: null,
      icon: Icons.aspect_ratio_rounded,
    ),
    const AspectRatioOption(
      label: '16:9',
      ratio: 16 / 9,
      icon: Icons.crop_landscape_rounded,
    ),
    const AspectRatioOption(
      label: '21:9',
      ratio: 21 / 9,
      icon: Icons.crop_free_rounded,
    ),
    const AspectRatioOption(
      label: '4:3',
      ratio: 4 / 3,
      icon: Icons.crop_portrait_rounded,
    ),
    AspectRatioOption(
      label: AppLocalizations.of(context).videoFillScreen,
      ratio: null,
      icon: Icons.fit_screen_rounded,
      isFill: true,
    ),
  ];
}
