import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

/// 字幕上传语言选择底部玻璃面板（供影片与剧集详情共用）。
Future<String?> showVideoSubtitleLanguageSheet(
  BuildContext context, {
  required String fileName,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      return ambience.wrap(
        MobileSheetSemantics(
          child: _VideoSubtitleLanguageSheet(fileName: fileName),
        ),
      );
    },
  );
}

class _VideoSubtitleLanguageSheet extends StatefulWidget {
  const _VideoSubtitleLanguageSheet({required this.fileName});

  final String fileName;

  @override
  State<_VideoSubtitleLanguageSheet> createState() =>
      _VideoSubtitleLanguageSheetState();
}

class _VideoSubtitleLanguageSheetState
    extends State<_VideoSubtitleLanguageSheet> {
  String _language = 'zh';
  static const _languageCodes = ['zh', 'en', 'ja', 'ko', 'und'];

  String _languageLabel(AppLocalizations l10n, String code) {
    return switch (code) {
      'zh' => l10n.videoSubtitleLangZh,
      'en' => l10n.videoSubtitleLangEn,
      'ja' => l10n.videoSubtitleLangJa,
      'ko' => l10n.videoSubtitleLangKo,
      _ => l10n.videoSubtitleLangUnd,
    };
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          decoration: BoxDecoration(
            color: env.sheetSolid,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: env.line13)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: env.line25,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Text(
                    l10n.videoRedesignLanguage.toUpperCase(),
                    style: TextStyle(
                      fontFamily: AppTypography.monoFamily,
                      fontFamilyFallback: AppTypography.monoFamilyFallback,
                      fontSize: AppTypography.labelNano,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                      color: env.groupLabelInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.fileName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final code in _languageCodes)
                        ChoiceChip(
                          label: Text(_languageLabel(l10n, code)),
                          selected: _language == code,
                          onSelected: (_) => setState(() => _language = code),
                          selectedColor: env.actionFill,
                          backgroundColor: env.surfaceGlass,
                          labelStyle: TextStyle(
                            fontSize: AppTypography.bodySmall,
                            color:
                                _language == code ? env.actionFillInk : env.ink,
                            fontWeight: FontWeight.w600,
                          ),
                          side: BorderSide(color: env.line12),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(_language),
                    style: FilledButton.styleFrom(
                      backgroundColor: env.actionFill,
                      foregroundColor: env.actionFillInk,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(l10n.videoRedesignConfirmUpload),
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
