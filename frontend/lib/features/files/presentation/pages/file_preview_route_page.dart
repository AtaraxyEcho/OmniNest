import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/files/application/file_node_providers.dart';
import 'package:omninest/features/files/presentation/pages/file_preview_page.dart';

/// 按文件 ID 打开预览；搜索命中没有完整节点，需要先按 ID 回源。
class FilePreviewRoutePage extends ConsumerWidget {
  const FilePreviewRoutePage({required this.fileId, super.key});

  final String fileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    Widget wrap(Widget child) =>
        hosted
            ? MobilePageSurface(child: SafeArea(child: child))
            : Scaffold(body: child);
    return ref
        .watch(fileNodeByIdProvider(fileId))
        .when(
          data: (file) => FilePreviewPage(file: file),
          loading: () => wrap(const Center(child: AppLoading())),
          error:
              (error, _) => wrap(
                AppErrorView(
                  message: userFacingErrorText(error, l10n: l10n),
                  onRetry: () => ref.invalidate(fileNodeByIdProvider(fileId)),
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
        );
  }
}
