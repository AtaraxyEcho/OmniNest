part of 'desktop_settings_page.dart';

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.liveDot = false,
    this.compactPill = false,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final bool liveDot;
  final bool compactPill;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final solidOverBd = solidSurface && backdropActive;
    final glassOverBd = !solidSurface && backdropActive;
    final overDarkBd = glassOverBd && tone.onDarkBackdrop;
    final overBrightBd = glassOverBd && !tone.onDarkBackdrop;
    final fg =
        solidOverBd
            ? (active ? skin.text : skin.text2)
            : glassOverBd
            ? (active ? tone.text : tone.text2)
            : (active ? skin.text : skin.text2);
    final iconColor =
        active
            ? (solidOverBd
                ? skin.accent
                : glassOverBd
                ? tone.accent
                : skin.accent)
            : fg;
    final shadows = glassOverBd ? tone.textShadows : null;
    final labelText = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DesktopType.bodyStrong(fg).copyWith(shadows: shadows),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: DesktopFocusOutline(
        radius: DesktopMetrics.radiusButton,
        onActivate: onTap,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color:
                        solidOverBd
                            ? (active
                                ? skin.panelSolid
                                : hovered
                                ? skin.panelSolid.withValues(alpha: 0.92)
                                : skin.panelSolid.withValues(alpha: 0.78))
                            : overDarkBd
                            ? (active
                                ? DesktopPalette.wallpaperControlGlassTop
                                : hovered
                                ? DesktopPalette.wallpaperControlGlassBottom
                                : Colors.transparent)
                            : overBrightBd
                            ? (active
                                ? DesktopPalette.brightWallpaperControlGlass
                                : hovered
                                ? tone.hoverFill
                                : Colors.transparent)
                            : (active
                                ? skin.raise2
                                : hovered
                                ? skin.raise
                                : skin.raise.withValues(alpha: 0)),
                    border: Border.all(
                      color:
                          solidOverBd
                              ? (active ? skin.line2 : skin.line)
                              : overDarkBd && active
                              ? DesktopPalette.wallpaperControlBorder
                              : overBrightBd && active
                              ? DesktopPalette.brightWallpaperControlBorder
                              : Colors.transparent,
                    ),
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusButton,
                    ),
                  ),
                  child: Row(
                    mainAxisSize:
                        compactPill ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      Icon(icon, size: 16, color: iconColor),
                      const SizedBox(width: 10),
                      if (compactPill)
                        Flexible(child: labelText)
                      else
                        Expanded(child: labelText),
                      if (liveDot) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: skin.ok,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.accent,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final DesktopAccent accent;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: DesktopFocusOutline(
        radius: 14,
        onActivate: onTap,
        child: DesktopHover(
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  transform: Matrix4.translationValues(0, hovered ? -2 : 0, 0),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color:
                        selected
                            ? skin.raise2
                            : hovered
                            ? skin.raise
                            : skin.raise.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color:
                          selected
                              ? skin.line2
                              : hovered
                              ? skin.line
                              : skin.line.withValues(alpha: 0),
                      width: DesktopMetrics.hairlineStrong,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedScale(
                        scale: selected ? 1.12 : 1.0,
                        duration: DesktopMotion.of(context, DesktopMotion.fast),
                        curve: DesktopMotion.ease,
                        child: AnimatedContainer(
                          duration: DesktopMotion.of(
                            context,
                            DesktopMotion.fast,
                          ),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: DesktopSkin.resolveAccent(
                              accent,
                              isDark: skin.isDark,
                            ),
                            shape: BoxShape.circle,
                            boxShadow:
                                selected
                                    ? [
                                      BoxShadow(
                                        color: skin.bg,
                                        blurRadius: 0,
                                        spreadRadius: 3,
                                      ),
                                      BoxShadow(
                                        color: skin.text2,
                                        blurRadius: 0,
                                        spreadRadius: 5,
                                      ),
                                    ]
                                    : null,
                          ),
                          alignment: Alignment.center,
                          child:
                              selected
                                  ? Icon(
                                    DesktopIcons.check,
                                    size: 13,
                                    color: skin.accentInk,
                                  )
                                  : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        style: DesktopType.caption(
                          selected ? skin.text : skin.text2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
