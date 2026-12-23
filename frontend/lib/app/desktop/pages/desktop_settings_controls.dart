part of 'desktop_settings_page.dart';

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.liveDot = false,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final bool liveDot;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final chrome = DesktopChromeGlassStyle.resolve(
      context,
      solidSurface: solidSurface,
      backdropActive: backdropActive,
    );
    final useLens = active && chrome.activeItemGradient != null;
    final fg =
        active
            ? chrome.activeItemForeground
            : (backdropActive && !solidSurface ? tone.text2 : chrome.text2);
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
                        useLens
                            ? null
                            : active
                            ? chrome.raise2
                            : hovered
                            ? (backdropActive && !solidSurface
                                ? tone.hoverFill
                                : chrome.raise)
                            : chrome.raise.withValues(alpha: 0),
                    gradient: useLens ? chrome.activeItemGradient : null,
                    border: Border.all(
                      color:
                          useLens && chrome.activeItemBorder != null
                              ? chrome.activeItemBorder!
                              : Colors.transparent,
                    ),
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusButton,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 16,
                        color: active ? (useLens ? fg : chrome.accent) : fg,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.bodyStrong(
                            active ? (useLens ? fg : chrome.text) : fg,
                          ),
                        ),
                      ),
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
