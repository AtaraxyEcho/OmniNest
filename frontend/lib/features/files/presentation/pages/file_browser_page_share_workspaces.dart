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
    return _HostedSharedWithMe(
      state: widget.state,
      // 「已加载」取真实在列条数：续载是追加语义，按页窗推算会虚报。
      loadedCount: widget.state.sharedWithMe.length,
      totalCount: meta.totalElements,
      onLoadNext:
          () =>
              ref
                  .read(fileBrowserControllerProvider.notifier)
                  .loadMoreSharedWithMe(),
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
