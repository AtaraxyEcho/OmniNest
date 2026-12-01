part of 'file_browser_page.dart';

String _derivedShareState(FileShareLink share) {
  final status = share.status.toUpperCase();
  if (share.disabledAt != null || status == 'REVOKED' || status == 'DISABLED') {
    return 'REVOKED';
  }
  if (status == 'EXPIRED' ||
      status == 'EXHAUSTED' ||
      (share.expiresAt != null && share.expiresAt!.isBefore(DateTime.now()))) {
    return 'EXPIRED';
  }
  return 'ACTIVE';
}

class _SharedWithMeWorkspace extends ConsumerStatefulWidget {
  const _SharedWithMeWorkspace({required this.state});

  final FileBrowserState state;

  @override
  ConsumerState<_SharedWithMeWorkspace> createState() =>
      _SharedWithMeWorkspaceState();
}

class _SharedWithMeWorkspaceState
    extends ConsumerState<_SharedWithMeWorkspace> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(fileBrowserControllerProvider.notifier).refreshForRealtime();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final meta = widget.state.sharedWithMeMeta;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    return _HostedSharedWithMe(
      state: widget.state,
      // 「已加载」取真实在列条数：续载是追加语义，按页窗推算会虚报。
      loadedCount: widget.state.sharedWithMe.length,
      totalCount: meta.totalElements,
      onLoadNext: () => controller.loadMoreSharedWithMe(),
      onMore:
          (item) =>
              unawaited(_showSharedWithMeActions(context, controller, item)),
    );
  }
}

class _ShareWorkspace extends ConsumerWidget {
  const _ShareWorkspace({required this.shares, required this.state});

  final List<FileShareLink> shares;
  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return _HostedSharesPage(
      l10n: l10n,
      shares: shares,
      loadedCount: shares.length,
      totalCount: state.sharesMeta.totalElements,
      onLoadNext: () {
        final controller = ref.read(fileBrowserControllerProvider.notifier);
        if (state.shareScopeAll) {
          controller.loadMoreShareLinks();
        } else {
          controller.loadMoreMyShares();
        }
      },
      onOpen:
          (share) => ShareLinkSheet.show(
            context,
            existingShare: share,
            file: FileNode(
              id: share.resourceId,
              parentId: null,
              name: share.resourceName,
              isFolder: share.resourceType.toUpperCase() == 'FOLDER',
              nodeType: share.resourceType,
              normalizedPath: share.resourceName,
              sizeBytes: 0,
              updatedAt: share.createdAt,
            ),
          ),
    );
  }
}

/// 与我共享条目操作面板：支持下载文件与转存到我的文件。
Future<void> _showSharedWithMeActions(
  BuildContext context,
  FileBrowserController controller,
  SharedFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final ambience = MobileSheetAmbience.capture(context);
  final file = item.file;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    backgroundColor: context.env.sheetSolid,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    isScrollControlled: true,
    builder:
        (sheetContext) => MobileSheetSemantics(
          child: ambience.wrap(
            SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _MobileSheetHandle(),
                    const SizedBox(height: 8),
                    if (!file.isFolder)
                      _MobileCreateActionRow(
                        icon: Icons.download_rounded,
                        label: l10n.filesDownload,
                        enabled: true,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          unawaited(_downloadFile(context, controller, file));
                        },
                      ),
                    _MobileCreateActionRow(
                      icon: Icons.drive_file_move_outlined,
                      label: l10n.filesSaveToMyFiles,
                      enabled: item.canTransfer,
                      onTap:
                          item.canTransfer
                              ? () {
                                Navigator.of(sheetContext).pop();
                                unawaited(
                                  _transferSharedItem(
                                    context,
                                    controller,
                                    item,
                                  ),
                                );
                              }
                              : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
  );
}

Future<void> _transferSharedItem(
  BuildContext context,
  FileBrowserController controller,
  SharedFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  final targetParentId = await showFilesFolderPickerDialog(context: context);
  if (!context.mounted || targetParentId == null) {
    return;
  }
  try {
    await controller.transferShare(
      item,
      targetParentId: targetParentId.isEmpty ? null : targetParentId,
    );
    if (!context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      l10n.filesSavedToMyFiles,
      severity: OmniFeedbackSeverity.success,
    );
  } on Object catch (error) {
    if (!context.mounted) {
      return;
    }
    showOmniFeedback(
      context,
      failureToast(l10n, l10n.filesSaveToMyFiles, error),
      severity: OmniFeedbackSeverity.error,
    );
  }
}
