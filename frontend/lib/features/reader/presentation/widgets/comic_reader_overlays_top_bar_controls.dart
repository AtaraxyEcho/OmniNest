part of 'comic_reader_overlays.dart';

/// 统一三模式滑动胶囊（Book / Swipe / Scroll）。
class _ComicModeCapsule extends StatelessWidget {
  const _ComicModeCapsule({
    required this.mode,
    required this.foreground,
    required this.bookMode,
    required this.iconOnly,
    required this.onSelected,
  });

  final String mode;
  final Color foreground;
  final bool bookMode;
  final bool iconOnly;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final background =
        bookMode
            ? Colors.white.withValues(alpha: 0.08)
            : foreground.withValues(alpha: 0.08);
    final line =
        bookMode
            ? Colors.white.withValues(alpha: 0.12)
            : foreground.withValues(alpha: 0.12);
    final activeBg =
        bookMode
            ? Colors.white.withValues(alpha: 0.20)
            : foreground.withValues(alpha: 0.14);
    final options = [
      ('book', l10n.readerModeBook, Icons.auto_stories_outlined),
      ('page', l10n.readerModeSwipe, Icons.swap_horiz_rounded),
      ('scroll', l10n.readerModeScroll, Icons.view_stream_outlined),
    ];
    final activeIndex = mode == 'scroll' ? 2 : (mode == 'page' ? 1 : 0);
    final tabWidth = iconOnly ? 34.0 : 72.0;
    final slideDur = MotionToken.reduced(
      context,
      const Duration(milliseconds: 220),
    );

    return AnimatedContainer(
      duration: slideDur,
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(11),
      ),
      child: SizedBox(
        width: tabWidth * options.length,
        height: 28,
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: slideDur,
              curve: const Cubic(0.22, 1.0, 0.36, 1.0),
              left: activeIndex * tabWidth,
              top: 0,
              bottom: 0,
              width: tabWidth,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: activeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            Row(
              children: [
                for (final (id, label, icon) in options)
                  SizedBox(
                    width: tabWidth,
                    child: Tooltip(
                      message: label,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () => onSelected(id),
                          behavior: HitTestBehavior.opaque,
                          child: SizedBox(
                            height: 28,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icon,
                                  size: 14,
                                  color:
                                      mode == id
                                          ? foreground
                                          : foreground.withValues(alpha: 0.65),
                                ),
                                if (!iconOnly) ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    label,
                                    style: TextStyle(
                                      color:
                                          mode == id
                                              ? foreground
                                              : foreground.withValues(
                                                alpha: 0.65,
                                              ),
                                      fontSize:
                                          12.5, // ignore: font_size_whitelist
                                      fontWeight:
                                          mode == id
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComicDesktopIconButton extends StatefulWidget {
  const _ComicDesktopIconButton({
    required this.icon,
    required this.tooltip,
    required this.foreground,
    required this.accent,
    required this.bookMode,
    required this.onPressed,
    this.selected = false,
    this.large = false,
  });

  final IconData icon;
  final String tooltip;
  final Color foreground;
  final Color accent;
  final bool bookMode;
  final VoidCallback? onPressed;
  final bool selected;
  final bool large;

  @override
  State<_ComicDesktopIconButton> createState() =>
      _ComicDesktopIconButtonState();
}

class _ComicDesktopIconButtonState extends State<_ComicDesktopIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final hoverBg =
        widget.bookMode
            ? Colors.white.withValues(alpha: 0.12)
            : widget.foreground.withValues(alpha: 0.10);
    final selectedBg =
        widget.bookMode
            ? widget.accent.withValues(alpha: 0.18)
            : widget.accent.withValues(alpha: 0.14);
    final bg =
        !enabled
            ? Colors.transparent
            : widget.selected
            ? selectedBg
            : _hovered
            ? hoverBg
            : Colors.transparent;
    final fg =
        !enabled
            ? widget.foreground.withValues(alpha: 0.35)
            : widget.selected
            ? widget.accent
            : _hovered
            ? widget.foreground
            : widget.foreground.withValues(alpha: 0.84);
    final side = widget.large ? 40.0 : 34.0;
    final radius = widget.large ? 12.0 : 9.0;

    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: MotionToken.resolve(context, MotionToken.fast),
              width: side,
              height: side,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: Center(
                child: _buildComicButtonGlyph(
                  context,
                  icon: widget.icon,
                  size: widget.large ? 22 : 18,
                  color: fg,
                  filled: widget.selected,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
