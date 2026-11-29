part of 'file_browser_page.dart';

class _ExternalStorageWorkspace extends ConsumerWidget {
  const _ExternalStorageWorkspace({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final browsing = state.externalBrowseAccountId != null;
    if (!browsing) {
      return _HostedExternalStorage(
        state: state,
        onAdd:
            () => unawaited(
              _addExternalStorage(
                context: context,
                ref: ref,
                controller: controller,
              ),
            ),
        onOpenAccount:
            (accountId) => unawaited(
              _runFileAction(
                context,
                () => controller.browseExternalStorage(accountId),
              ),
            ),
      );
    }
    final accountId = state.externalBrowseAccountId!;
    final browsePath = state.externalBrowsePath ?? '/';
    final segments = browsePath
        .split('/')
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    return _HostedExternalBrowse(
      state: state,
      space: state.externalSpace,
      segments: segments,
      onEnterDirectory:
          (path) => unawaited(
            _runFileAction(
              context,
              () => controller.browseExternalSubdirectory(accountId, path),
            ),
          ),
      onGoUp:
          () => unawaited(
            _runFileAction(
              context,
              () => controller.browseExternalSubdirectory(
                accountId,
                segments.length <= 1
                    ? '/'
                    : '/${segments.take(segments.length - 1).join('/')}',
              ),
            ),
          ),
      onClose: controller.closeExternalBrowse,
      onImport:
          (item) => unawaited(
            _importExternalBrowseItem(context, controller, accountId, item),
          ),
      onLoadNext: () => unawaited(controller.loadMoreExternalBrowse()),
      onRetry:
          () => unawaited(
            _runFileAction(
              context,
              () =>
                  controller.browseExternalStorage(accountId, path: browsePath),
            ),
          ),
    );
  }
}

class _ImportTasksWorkspace extends ConsumerWidget {
  const _ImportTasksWorkspace({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meta = state.importMeta;
    return _HostedImportTasks(
      state: state,
      // 「已加载」取真实在列条数：续载是追加语义，按页窗推算会虚报。
      loadedCount: state.importTasks.length,
      totalCount: meta.totalElements,
      onLoadNext:
          () => unawaited(
            ref
                .read(fileBrowserControllerProvider.notifier)
                .loadMoreImportTasks(),
          ),
    );
  }
}
