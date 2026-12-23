part of 'comic_reader_settings_panel.dart';

/// 漫画画布外观 3 格视觉预览卡（跟随应用 / 浅色纸底 / 深色影院）。
class _CanvasThemePicker extends StatelessWidget {
  const _CanvasThemePicker({
    required this.selectedId,
    required this.colors,
    required this.onSelected,
  });

  final String selectedId;
  final ReaderPanelColors colors;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = <(String, String)>[
      ('auto', l10n.readerComicThemeAuto),
      ('light', l10n.readerComicThemeLight),
      ('dark', l10n.readerComicThemeDark),
    ];
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _CanvasThemeCard(
              id: options[i].$1,
              label: options[i].$2,
              selected: selectedId == options[i].$1,
              colors: colors,
              onTap: () => onSelected(options[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _CanvasThemeCard extends StatelessWidget {
  const _CanvasThemeCard({
    required this.id,
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String id;
  final String label;
  final bool selected;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lightBg = ReaderReadingPalette.comicLight.surface;
    final lightInk = ReaderReadingPalette.comicLight.onSurface;
    final darkBg = ReaderReadingPalette.dark.surface;
    final darkInk = ReaderReadingPalette.dark.onSurface;

    Widget buildPreview() {
      if (id == 'auto') {
        return ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Row(
            children: [
              Expanded(
                child: ColoredBox(
                  color: lightBg,
                  child: Center(
                    child: _MiniMangaPanelGlyph(
                      frameColor: lightInk.withValues(alpha: 0.22),
                      fillColor: lightInk.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: darkBg,
                  child: Center(
                    child: _MiniMangaPanelGlyph(
                      frameColor: darkInk.withValues(alpha: 0.28),
                      fillColor: darkInk.withValues(alpha: 0.10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      final isLight = id == 'light';
      final bg = isLight ? lightBg : darkBg;
      final ink = isLight ? lightInk : darkInk;
      return ColoredBox(
        color: bg,
        child: Center(
          child: _MiniMangaPanelGlyph(
            frameColor: ink.withValues(alpha: isLight ? 0.24 : 0.30),
            fillColor: ink.withValues(alpha: isLight ? 0.07 : 0.10),
            doublePanel: true,
          ),
        ),
      );
    }

    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: selected ? colors.accent : colors.line,
                  width: selected ? 2 : 1,
                ),
                boxShadow:
                    selected
                        ? [
                          BoxShadow(
                            color: colors.accentSoft,
                            spreadRadius: 2.5,
                          ),
                        ]
                        : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: buildPreview(),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? colors.accent : colors.onSurfaceVariant,
                fontSize: AppTypography.labelSmall,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 漫画分格小缩略图徽章，用于在外观预览卡中直观区分漫画纸底与深色影院。
class _MiniMangaPanelGlyph extends StatelessWidget {
  const _MiniMangaPanelGlyph({
    required this.frameColor,
    required this.fillColor,
    this.doublePanel = false,
  });

  final Color frameColor;
  final Color fillColor;
  final bool doublePanel;

  @override
  Widget build(BuildContext context) {
    final width = doublePanel ? 34.0 : 18.0;
    return Container(
      width: width,
      height: 24,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: frameColor, width: 1),
      ),
      child: Column(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: frameColor, width: 0.8),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                if (doublePanel) ...[
                  const SizedBox(width: 2),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: frameColor, width: 0.8),
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            flex: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: frameColor, width: 0.8),
                borderRadius: BorderRadius.circular(1.5),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}
