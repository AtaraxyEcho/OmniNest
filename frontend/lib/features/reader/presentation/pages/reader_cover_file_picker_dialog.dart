import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

class ReaderCoverFilePickerDialog extends StatelessWidget {
  const ReaderCoverFilePickerDialog({
    required this.files,
    required this.title,
    super.key,
  });

  final List<ReaderCoverCandidate> files;
  final String title;

  @override
  Widget build(BuildContext context) {
    return MobileModalGlassShell(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 12, 0),
              child: Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: AppTypography.titleMedium,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: AppLocalizations.of(context).coreClose,
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.symmetric(vertical: 8),
                itemCount: files.length,
                itemBuilder: (ctx, index) {
                  final file = files[index];
                  final name =
                      file.fileName.isEmpty
                          ? AppLocalizations.of(context).readerUnknownFile
                          : file.fileName;
                  return ListTile(
                    leading: Icon(
                      Icons.image_outlined,
                      color: context.env.inkMuted,
                    ),
                    title: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.ink,
                        fontSize: AppTypography.bodyLarge,
                      ),
                    ),
                    onTap: () => Navigator.pop(context, file),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
