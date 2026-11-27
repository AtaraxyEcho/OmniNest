part of 'desktop_files_page.dart';

/// 文件页的多选批量动作与上传异常收敛层。
///
/// `FileBrowserController._runAction` 与 `uploadFiles` 均会向调用方 `rethrow`：
/// 桌面端按钮回调经 `unawaited(...)` 触发时必须在页面动作层统一捕获并弹错，
/// 避免未捕获异步异常逃逸到 Zone 且让后续 `lastActionError` 分支不可达。
extension _FilesPageBatchActions on _DesktopFilesPageState {
  void _toastActionFailure(Object error) {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    showDesktopToast(
      context,
      errorReason(error, l10n),
      kind: DesktopToastKind.warn,
      icon: DesktopIcons.info,
    );
  }

  Future<void> _pickAndUpload(
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    try {
      final files = await FilePick.openMultipleFiles();
      if (files.isNotEmpty) {
        await _upload(files, controller, state);
      }
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _upload(
    List<XFile> files,
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    if (state == null) return;
    try {
      final result = await controller.uploadFiles(
        files,
        target: UploadTarget.of(state),
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        l10n.desktopFilesUploadDone(result.completed, result.total),
        kind:
            result.failed > 0
                ? DesktopToastKind.warn
                : DesktopToastKind.success,
        icon: result.failed > 0 ? DesktopIcons.info : DesktopIcons.upload,
      );
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _deleteSelected(
    FileBrowserController controller,
    FileBrowserState state,
  ) async {
    if (state.section == FileManagerSection.recycleBin) {
      return;
    }
    final shared =
        state.spaceType == 'SHARED' ||
        state.section == FileManagerSection.sharedSpace;
    final nodes = _selectedNodes(state);
    if (nodes.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            eyebrow: l10n.filesFileActions,
            title:
                shared
                    ? l10n.filesRemoveSharedConfirmTitle
                    : l10n.filesDeleteConfirmTitle(nodes.first.name),
            lead: Icon(DesktopIcons.trash, size: 20, color: DesktopPalette.bad),
            content: Text(
              shared
                  ? l10n.filesRemoveSharedConfirmMessage
                  : l10n.filesDeleteConfirmMessage(nodes.first.name),
              style: DesktopType.dense(DesktopSkin.of(context).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.filesCancel,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label:
                    shared
                        ? l10n.filesRemoveSharedConfirmAction
                        : l10n.filesMoveToRecycleBin,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true) {
      return;
    }
    // 删除前留一份 id 快照：批量接口会清空选中集，Undo 拿不到原节点。
    final deletedIds = nodes.map((node) => node.id).toList();
    Object? firstError;
    var succeeded = 0;
    if (shared) {
      // 共享空间没有批量删除接口：逐项移出并累计成败，单项失败不中断其余项。
      for (final node in nodes) {
        try {
          await controller.deleteSharedFile(node);
          succeeded++;
        } on Object catch (error) {
          firstError ??= error;
        }
      }
    } else {
      try {
        await controller.batchDeleteFiles();
        succeeded = deletedIds.length;
      } on Object catch (error) {
        firstError = error;
      }
    }
    if (!mounted) {
      return;
    }
    if (firstError != null && succeeded == 0) {
      _toastActionFailure(firstError);
      return;
    }
    if (ref.read(fileBrowserControllerProvider).asData?.value.lastActionError !=
            null &&
        succeeded == 0) {
      return;
    }
    ref.read(desktopShellProvider.notifier).clearDetail();
    if (firstError != null) {
      _toastActionFailure(firstError);
      return;
    }
    showDesktopToast(
      context,
      shared
          ? l10n.desktopFilesRemovedFromSharedSpace
          : l10n.desktopFilesMovedToRecycle,
      icon: DesktopIcons.trash,
      // 移出共享空间不进回收站，没有可还原的对象，别给假 Undo。
      actionLabel: shared ? null : l10n.desktopUndo,
      onAction:
          shared
              ? null
              : () => unawaited(_undoDeleteSafely(controller, deletedIds)),
    );
  }

  Future<void> _undoDeleteSafely(
    FileBrowserController controller,
    List<String> deletedIds,
  ) async {
    try {
      await controller.undoDelete(deletedIds);
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _restoreSelected(FileBrowserController controller) async {
    final messenger = AppLocalizations.of(context);
    try {
      await controller.batchRestoreFiles();
    } on Object catch (error) {
      _toastActionFailure(error);
      return;
    }
    if (!mounted) {
      return;
    }
    if (ref.read(fileBrowserControllerProvider).asData?.value.lastActionError !=
        null) {
      return;
    }
    ref.read(desktopShellProvider.notifier).clearDetail();
    showDesktopToast(
      context,
      messenger.desktopFilesRestored,
      icon: DesktopIcons.undo,
    );
  }

  Future<void> _favoriteSelected(
    FileBrowserState state,
    FileBrowserController controller,
  ) async {
    final nodes = _selectedNodes(state);
    if (nodes.isEmpty) {
      return;
    }
    final allFavorited = nodes.every((node) => node.favorited);
    try {
      if (allFavorited) {
        await controller.batchRemoveFavorites();
      } else {
        await controller.batchAddFavorites();
      }
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _moveSelectedToSpace(
    FileBrowserController controller,
    FileBrowserState state, {
    required bool toShared,
  }) async {
    final nodes = _selectedNodes(state);
    if (nodes.isEmpty) {
      return;
    }
    Object? firstError;
    var succeeded = 0;
    for (final node in nodes) {
      try {
        if (toShared) {
          await controller.moveToSharedSpace(node);
        } else {
          await controller.moveToPersonalSpace(node);
        }
        succeeded++;
      } on Object catch (error) {
        firstError ??= error;
      }
    }
    if (!mounted) {
      return;
    }
    if (firstError != null && succeeded == 0) {
      _toastActionFailure(firstError);
      return;
    }
    if (firstError != null) {
      _toastActionFailure(firstError);
      return;
    }
    final l10n = AppLocalizations.of(context);
    showDesktopToast(
      context,
      toShared
          ? l10n.filesMoveToSharedSuccess
          : l10n.filesMoveToPersonalSuccess,
      icon: DesktopIcons.moveRight,
    );
  }
}
