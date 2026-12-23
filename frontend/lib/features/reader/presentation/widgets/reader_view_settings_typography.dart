part of 'reader_view_settings.dart';

/// 顶部实时排版预览卡片：固定高度防跳动，直接反映当前纸面色、字族、字号、行距与对齐。
class _TypographyPreviewCard extends StatelessWidget {
  const _TypographyPreviewCard({
    required this.settings,
    required this.fontLabel,
    required this.canReset,
    required this.onReset,
    this.previewText,
  });

  final ReaderViewSettings settings;
  final String fontLabel;
  final bool canReset;
  final VoidCallback onReset;
  final String? previewText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final sample =
        (previewText != null && previewText!.trim().isNotEmpty)
            ? previewText!.trim()
            : l10n.readerTypographyPreviewSample;
    final horizontalPad = switch (settings.marginPreset) {
      'narrow' => 12.0,
      'wide' => 24.0,
      _ => 18.0,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              l10n.readerTypographyPreview,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$fontLabel · ${settings.fontSize.round()}px · ${settings.lineHeight.toStringAsFixed(2)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: AppTypography.labelMicro,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            if (canReset)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onReset,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.refresh_rounded,
                        size: 13,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        l10n.readerTypographyReset,
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.curve,
          height: 88,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: settings.surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: settings.lineColor),
          ),
          child: ClipRect(
            child: Align(
              alignment: Alignment.topLeft,
              child: Text(
                sample,
                maxLines: 3,
                overflow: TextOverflow.fade,
                textAlign:
                    settings.justify ? TextAlign.justify : TextAlign.start,
                style: settings.bodyStyle,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 参照原型 `.mr-fonts.five` 的 5 档矩形样字卡片网格：宋体 / 黑体 / 书刊 / 楷体 / 等宽。
class _FontCardPicker extends StatelessWidget {
  const _FontCardPicker({required this.settings, required this.onSelected});

  final ReaderViewSettings settings;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final items = <(String, String, String)>[
      ('serif', isZh ? '永' : 'Aa', l10n.readerFontSerif),
      ('sans', isZh ? '永' : 'Aa', l10n.readerFontSans),
      ('book', isZh ? '书' : 'Aa', l10n.readerFontBook),
      ('kai', isZh ? '永' : 'Aa', l10n.readerFontKai),
      ('mono', 'Aa', l10n.readerFontMono),
    ];
    final activeKey =
        items.any((e) => e.$1 == settings.fontFamily)
            ? settings.fontFamily
            : 'sans';

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _FontCardOption(
              fontKey: items[i].$1,
              sample: items[i].$2,
              label: items[i].$3,
              selected: activeKey == items[i].$1,
              colors: colors,
              onTap: () => onSelected(items[i].$1),
            ),
          ),
        ],
      ],
    );
  }
}

class _FontCardOption extends StatelessWidget {
  const _FontCardOption({
    required this.fontKey,
    required this.sample,
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String fontKey;
  final String sample;
  final String label;
  final bool selected;
  final ReaderPanelColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: MotionToken.reduced(
            context,
            const Duration(milliseconds: 180),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? colors.controlActiveFill : colors.cardSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.accent : colors.line,
              width: selected ? 1.8 : 1,
            ),
            boxShadow:
                selected
                    ? [BoxShadow(color: colors.accentSoft, spreadRadius: 2)]
                    : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sample,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: ReaderViewSettings.fontFamilyForKey(fontKey),
                  fontFamilyFallback:
                      ReaderViewSettings.fontFamilyFallbackForKey(fontKey),
                  fontSize: 18, // ignore: font_size_whitelist
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                  color: selected ? colors.accent : colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? colors.accent : colors.onSurfaceVariant,
                  fontSize: AppTypography.labelNano,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
