import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 阅读器快捷键说明列表。
class ReaderShortcutPanel extends StatelessWidget {
  const ReaderShortcutPanel({
    required this.settings,
    required this.isComic,
    this.isPdf = false,
    super.key,
  });

  final ReaderViewSettings settings;
  final bool isComic;
  final bool isPdf;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ReaderPanelColors.resolve(context, settings.palette);
    final entries = <(String, String)>[
      ('Space / PageDown', l10n.readerShortcutTurnPage),
      ('Shift + Space / PageUp', l10n.readerShortcutTurnPage),
      ('T', l10n.readerShortcutContents),
      if (!isComic) ('B', l10n.readerShortcutBookmark),
      if (!isComic) ('Ctrl / Cmd + F', l10n.readerShortcutSearch),
      if (!isComic)
        (
          'N',
          isPdf ? l10n.readerShortcutBookmark : l10n.readerShortcutAnnotations,
        ),
      if (!isComic && !isPdf)
        ('1–5 / N', l10n.readerShortcutSelectionHighlight),
      (isPdf ? 'F / M' : 'F', l10n.readerShortcutImmersive),
      if (!isPdf) ('F11', l10n.readerShortcutFullscreen),
      if (!isComic)
        (
          '+ / - / 0',
          isPdf ? l10n.readerPdfResetZoom : l10n.readerShortcutTypography,
        ),
      if (isComic) ('M', l10n.readerShortcutMode),
      ('Esc', l10n.readerShortcutClose),
      ('?', l10n.readerShortcutsTitle),
      // 触控：与 reader_side_tap_zone / 内容拖动一致，不描述未实现手势。
      (l10n.readerShortcutsTouchTitle, ''),
      ('Tap', l10n.readerShortcutTapSides),
      ('Drag', l10n.readerShortcutDragScroll),
    ];

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: entries.length,
      separatorBuilder:
          (_, _) =>
              Divider(height: 1, indent: 20, endIndent: 20, color: colors.line),
      itemBuilder: (context, index) {
        final entry = entries[index];
        // 分组标题行（触控手势）。
        if (entry.$2.isEmpty) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              entry.$1,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 112),
                child: Text(
                  entry.$1,
                  style: TextStyle(
                    color: colors.accent,
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  entry.$2,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: AppTypography.bodyMedium,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
