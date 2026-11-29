part of 'file_browser_page.dart';

/// 导入外部文件，先弹出空间选择器。
Future<void> _importExternalBrowseItem(
  BuildContext context,
  FileBrowserController controller,
  String accountId,
  ExternalFileItem item,
) async {
  final l10n = AppLocalizations.of(context);

  final spaceSelection = await showSpaceSelectorSheet(context);
  if (spaceSelection == null) {
    return;
  }
  if (!context.mounted) {
    return;
  }

  final spaceType =
      spaceSelection == SpaceSelection.shared ? 'SHARED' : 'PERSONAL';

  await _confirmAndRun(
    context,
    title: l10n.filesImportConfirm,
    message:
        '${l10n.filesImportMessage(item.name)}\n'
        '${l10n.filesImportSizeGuardHint}',
    confirmLabel: l10n.filesImport,
    action:
        () => controller.createImportTask(
          accountId,
          item.path,
          sourceKind: item.isDir ? 'DIRECTORY' : 'FILE',
          spaceType: spaceType,
        ),
  );
}

/// OAuth 型外部存储提供商判定。
bool _isOAuthProvider(String provider) {
  final code = provider.toUpperCase();
  return code == 'ONEDRIVE' ||
      code == 'GDRIVE' ||
      code == 'GOOGLE_DRIVE' ||
      code == 'DROPBOX';
}

Future<void> _addExternalStorage({
  required BuildContext context,
  required WidgetRef ref,
  required FileBrowserController controller,
}) async {
  final account = await _showExternalStorageDialog(
    context: context,
    ref: ref,
    onSubmit: controller.createExternalStorage,
  );
  if (account == null || !context.mounted) {
    return;
  }
  if (_isOAuthProvider(account.provider)) {
    await _startOAuthAuthorize(context, ref, controller, account);
  }
}

Future<void> _startOAuthAuthorize(
  BuildContext context,
  WidgetRef ref,
  FileBrowserController controller,
  ExternalStorageAccount account,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final url = await controller.startExternalOAuth(
      connectorCode: account.provider,
      accountId: account.id,
    );
    if (!context.mounted) {
      return;
    }
    // 授权在浏览器里完成，弹窗必须保留到用户确认后再刷新；提前 pop 只会
    // 在授权尚未落库时查一次旧状态，页面长期停在“未授权”。
    await showExternalOAuthAuthorizeDialog(
      context,
      l10n: l10n,
      url: url,
      onOpen:
          (dialogContext) => _openAuthorizationUrl(dialogContext, l10n, url),
      onCopy: (dialogContext) async {
        final copied = await copyTextToClipboard(url);
        if (!dialogContext.mounted) {
          return;
        }
        showOmniFeedback(
          dialogContext,
          copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
          severity:
              copied
                  ? OmniFeedbackSeverity.success
                  : OmniFeedbackSeverity.error,
        );
      },
    );
    if (context.mounted) {
      await controller.showExternalStorage();
    }
  } on Exception catch (error) {
    if (context.mounted) {
      showOmniFeedback(
        context,
        errorReason(error, AppLocalizations.of(context)),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

/// 外部存储 OAuth 授权弹窗。
///
/// 打开/复制后不自动关闭：用户还要在浏览器完成授权，只有“我已完成授权”
/// 才结束弹窗并触发刷新。抽成公开函数便于 Widget 测试锁定关闭时机。
Future<void> showExternalOAuthAuthorizeDialog(
  BuildContext context, {
  required AppLocalizations l10n,
  required String url,
  required Future<void> Function(BuildContext dialogContext) onOpen,
  required Future<void> Function(BuildContext dialogContext) onCopy,
}) {
  return showFilesDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text(l10n.filesAuthorizeAccount),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.filesAuthorizeHint),
              const SizedBox(height: 12),
              SelectableText(url),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.filesCancel),
            ),
            TextButton(
              onPressed: () => onCopy(dialogContext),
              child: Text(l10n.filesCopyLink),
            ),
            FilledButton.tonal(
              onPressed: () => onOpen(dialogContext),
              child: Text(l10n.filesOpen),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.filesOAuthCompleted),
            ),
          ],
        ),
  );
}

/// 打开授权地址：Web 用新标签，原生端拉起系统浏览器；失败后退回复制链接。
Future<void> _openAuthorizationUrl(
  BuildContext context,
  AppLocalizations l10n,
  String url,
) async {
  var opened = false;
  final uri = Uri.tryParse(url);
  // 只允许 http/https：服务端配置被篡改成自定义 scheme 时不交给系统处理。
  final schemeAllowed =
      uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
  if (!schemeAllowed) {
    opened = false;
  } else if (kIsWeb) {
    opened = openDownloadUrl(url);
  } else {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      opened = false;
    }
  }
  if (opened || !context.mounted) {
    return;
  }
  final copied = await copyTextToClipboard(url);
  if (!context.mounted) {
    return;
  }
  showOmniFeedback(
    context,
    copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
    severity:
        copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
  );
}

/// 外部存储 OAuth 回调后的统一反馈：刷新账户列表并提示结果。
///
/// 回调来自后端 `/#/files?oauth=...`，只消费一次，页面重建不会重复弹提示。
void scheduleFileOAuthStatusFeedback({
  required BuildContext context,
  required WidgetRef ref,
  required String? status,
}) {
  if (status == null) {
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    unawaited(
      ref.read(fileBrowserControllerProvider.notifier).showExternalStorage(),
    );
    showOmniFeedback(
      context,
      status == 'success'
          ? l10n.filesExternalOAuthSuccess
          : l10n.filesExternalOAuthFailed,
      severity:
          status == 'success'
              ? OmniFeedbackSeverity.success
              : OmniFeedbackSeverity.error,
    );
  });
}
