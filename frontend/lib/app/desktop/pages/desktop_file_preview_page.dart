import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/files/application/file_node_providers.dart';
import 'package:omninest/features/files/presentation/pages/file_preview_page.dart';

/// 桌面端按文件 ID 预览页（避免 `/files/preview/:fileId` 落回移动旧页）。
class DesktopFilePreviewPage extends ConsumerWidget {
  const DesktopFilePreviewPage({required this.fileId, super.key});

  final String fileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final nodeAsync = ref.watch(fileNodeByIdProvider(fileId));
    return DesktopPage(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: DesktopLink(
              label: l10n.desktopNavFiles,
              icon: DesktopIcons.left,
              trailing: false,
              onPressed:
                  () => exitDetailRoute(
                    context,
                    fallbackRoute: DesktopRoutes.files,
                  ),
            ),
          ),
        ),
        nodeAsync.when(
          loading:
              () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: Center(child: DesktopSpinner(size: 28)),
              ),
          error:
              (error, _) => DesktopErrorView(
                message: userFacingErrorText(error, l10n: l10n),
                onRetry: () => ref.invalidate(fileNodeByIdProvider(fileId)),
              ),
          data: (file) {
            final viewportHeight = MediaQuery.sizeOf(context).height;
            final previewHeight = (viewportHeight - 280).clamp(420.0, 820.0);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DesktopPageHead(
                  eyebrow: file.mimeType ?? l10n.desktopNavFiles,
                  title: file.name,
                  actions: [DesktopChip(formatFileSize(file.sizeBytes))],
                ),
                DesktopCard(
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusCard,
                    ),
                    child: SizedBox(
                      height: previewHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: skin.panelSolid),
                        child: FilePreviewPage(file: file, embedded: true),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
