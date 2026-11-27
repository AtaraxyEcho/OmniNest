part of 'desktop_files_page.dart';

extension _DesktopFileCopyActions on _DesktopFilesPageState {
  List<DesktopDetailAction> _copyDetailActions(
    AppLocalizations l10n,
    FileNode node,
    FileBrowserController controller, {
    required bool recycle,
    required bool isShared,
  }) => [
    if (!recycle)
      DesktopDetailAction(
        label: l10n.filesSaveToMyFiles,
        icon: DesktopIcons.copy,
        onPressed: (_, _) => unawaited(_saveCopyToMyFiles(controller, node)),
      ),
    if (!recycle && !isShared && !node.isFolder)
      DesktopDetailAction(
        label: l10n.filesOpImportMedia,
        icon: DesktopIcons.retry,
        onPressed: (_, _) => unawaited(_reprocessNode(controller, node)),
      ),
  ];

  Future<void> _saveCopyToMyFiles(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await controller.copyFile(node, null, spaceType: 'PERSONAL');
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.filesSavedToMyFiles,
        icon: DesktopIcons.copy,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesSaveToMyFiles, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _reprocessNode(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await controller.reprocessFile(node);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.desktopMediaImportQueued(1),
        icon: DesktopIcons.retry,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesOpImportMedia, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _openDownload(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final messenger = AppLocalizations.of(context);
    try {
      final url = await controller.downloadUrl(node);
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      if (!opened) {
        await copyTextToClipboard(url);
        if (!mounted) return;
        showDesktopToast(
          context,
          messenger.desktopFilesLinkCopied,
          icon: DesktopIcons.copy,
        );
      }
    } on Object {
      if (!mounted) return;
      showDesktopToast(
        context,
        messenger.filesLoadFailed(messenger.filesDownload),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }
}

Future<void> _saveSharedItemToMyFiles(
  BuildContext context,
  FileBrowserController controller,
  SharedFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    await controller.transferShare(item);
    if (!context.mounted) return;
    showDesktopToast(
      context,
      l10n.filesSavedToMyFiles,
      kind: DesktopToastKind.success,
      icon: DesktopIcons.copy,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.filesSaveToMyFiles, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _saveSharedItemsToMyFiles(
  BuildContext context,
  FileBrowserController controller,
  List<SharedFileItem> items,
) async {
  if (items.isEmpty) return;
  final l10n = AppLocalizations.of(context);
  try {
    final result = await controller.transferShares(items);
    if (!context.mounted) return;
    showDesktopToast(
      context,
      result.hasFailures
          ? '${l10n.filesMetricCompleted}: ${result.completed} · ${l10n.filesMetricFailed}: ${result.failed}'
          : l10n.filesSavedToMyFiles,
      kind:
          result.hasFailures ? DesktopToastKind.warn : DesktopToastKind.success,
      icon: DesktopIcons.copy,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.filesSaveToMyFiles, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

void _openInitialFolderById({
  required bool Function() mountedCheck,
  required WidgetRef ref,
  required String folderId,
  String? folderName,
}) {
  final trimmed = folderName?.trim();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mountedCheck()) return;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final node = FileNode(
      id: folderId,
      parentId: null,
      name: (trimmed == null || trimmed.isEmpty) ? folderId : trimmed,
      isFolder: true,
      nodeType: 'FOLDER',
      normalizedPath: '/$folderId',
      sizeBytes: 0,
      updatedAt: null,
    );
    unawaited(controller.openFolder(node, breadcrumbs: [node]));
  });
}
