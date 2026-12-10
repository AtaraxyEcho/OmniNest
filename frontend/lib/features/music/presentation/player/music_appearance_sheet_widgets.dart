part of 'music_appearance_sheet.dart';

class _PresetStrip extends StatelessWidget {
  const _PresetStrip({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final presets = <(String, String)>[
      ('auto', l10n.musicNpPresetAuto),
      ('sunset', l10n.musicNpPresetSunset),
      ('ocean', l10n.musicNpPresetOcean),
      ('forest', l10n.musicNpPresetForest),
      ('rose', l10n.musicNpPresetRose),
      ('mono', l10n.musicNpPresetMono),
    ];
    return SizedBox(
      height: 82,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: presets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final (name, label) = presets[index];
          final colors = kMusicBackdropPresetColors[name]!;
          return GestureDetector(
            onTap: () => onSelected(name),
            child: SizedBox(
              width: 60,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected == name ? env.accent : env.line12,
                        width: selected == name ? 2 : 1,
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(colors.$1), Color(colors.$2)],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.labelFloor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PillSeg<T> extends StatelessWidget {
  const _PillSeg({
    required this.title,
    required this.options,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final List<T> options;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            color: env.inkMuted,
            fontSize: AppTypography.bodyLarge,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        // 对齐原型 NowPlaying.tsx:77 + polish.css:56-58：独立可换行胶囊，选中态 `--accent` + 深墨字，避免 5 项挤单行截断。
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (index, option) in options.indexed)
              Semantics(
                button: true,
                selected: option == selected,
                label: labels[index],
                excludeSemantics: true,
                child: Material(
                  color:
                      option == selected
                          ? env.accent
                          : env.ink.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onSelected(option),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Text(
                        labels[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: option == selected ? env.onAccent : env.ink,
                          fontSize: AppTypography.labelMedium,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              title!,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: env.surfaceTint,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: env.line09),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: env.ink,
                  fontSize: AppTypography.bodyMedium,
                ),
              ),
            ),
            MobilePillSwitch(
              value: value,
              onChanged: onChanged,
              trackOn: env.accent,
              trackOff: env.line25,
              knobOn: env.onAccent,
              knobOff: env.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.max,
    required this.unit,
    required this.onChanged,
    this.min = 0,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final String unit;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: env.inkMuted,
                    fontSize: AppTypography.bodyLarge,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$value$unit',
                style: TextStyle(
                  color: env.ink,
                  fontSize: AppTypography.bodyMedium,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          // 原型 `.m-range`：连续无刻度点轨道 + 26px 白色圆滑块，避免 Material divisions 画出密集白点。
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 13,
                elevation: 2,
              ),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
              thumbColor: Colors.white,
              activeTrackColor: env.accent,
              inactiveTrackColor: env.line25,
              tickMarkShape: SliderTickMarkShape.noTickMark,
            ),
            child: AppSlider(
              value: value.clamp(min, max).toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              semanticLabel: label,
              activeColor: env.accent,
              inactiveColor: env.line25,
              onChanged: (next) => onChanged(next.round()),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColourRow extends StatelessWidget {
  const _ColourRow({
    required this.label,
    required this.selected,
    required this.defaultValue,
    required this.onSelected,
  });

  final String label;
  final LyricPaint selected;
  final LyricPaint defaultValue;
  final ValueChanged<LyricPaint> onSelected;

  @override
  Widget build(BuildContext context) {
    return MusicVisualPaintField(
      palette: musicVisualEditorDarkPalette,
      label: label,
      value: selected,
      defaultValue: defaultValue,
      onChanged: onSelected,
    );
  }
}

class _GradientColorRow extends StatelessWidget {
  const _GradientColorRow({
    required this.label,
    required this.selectedColor,
    required this.onSelected,
  });

  final String label;
  final int selectedColor;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final swatch in kMusicGradientSwatches)
                GestureDetector(
                  onTap: () {
                    OmniHaptic.tap();
                    onSelected(swatch);
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(swatch),
                      border: Border.all(
                        color:
                            swatch == selectedColor ? env.accent : env.line25,
                        width: swatch == selectedColor ? 2.5 : 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppearanceTabButton extends StatelessWidget {
  const _AppearanceTabButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? env.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? env.ink : env.inkMuted,
            fontSize: AppTypography.bodyLarge,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
