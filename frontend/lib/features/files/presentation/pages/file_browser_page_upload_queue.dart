part of 'file_browser_page.dart';

/// 上传状态统一文案。
String _uploadStatusLabel(AppLocalizations l10n, String status) {
  return switch (status.toUpperCase()) {
    // 上传动作写入的是 UPLOADING/QUEUED，与传输队列的 RUNNING/PENDING 是同一语义。
    'RUNNING' || 'UPLOADING' => l10n.filesStatusRunning,
    'PENDING' || 'QUEUED' => l10n.filesStatusPending,
    'PAUSED' => l10n.filesStatusPaused,
    'COMPLETED' => l10n.filesStatusCompleted,
    'FAILED' => l10n.filesStatusFailed,
    'CONFLICT' => l10n.filesStatusConflict,
    _ => status,
  };
}

class _UploadQueueWorkspace extends ConsumerWidget {
  const _UploadQueueWorkspace({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final localUploadIds =
        state.localUploadTasks
            .map((task) => task.uploadId)
            .whereType<String>()
            .toSet();
    final serverQueue =
        state.uploadQueue
            .where((item) => !localUploadIds.contains(item.uploadId))
            .toList();
    return _HostedUploadQueue(
      l10n: l10n,
      localTasks: state.localUploadTasks,
      serverItems: serverQueue,
      loadedCount: serverQueue.length,
      totalCount: state.uploadQueueMeta.totalElements,
      busy: state.isBusy,
      onLoadNext: () => controller.loadMoreUploadQueue(),
      onPauseLocal: (task) async {
        controller.pauseLocalUploadTask(task.id);
      },
      onResumeLocal: (task) async {
        await controller.resumeLocalUploadTask(task.id);
      },
      onRemoveLocal: (task) async {
        await controller.removeLocalUploadTask(task.id);
      },
      onCancelServer: (item) async {
        await controller.deleteServerUploadSession(item);
      },
      onRebindServer:
          (item) => _pickAndRebindServerUpload(context, item, controller, l10n),
      onRestartServer:
          (item) => _pickAndRestartStaleUpload(context, item, controller, l10n),
    );
  }

  Future<void> _pickAndRebindServerUpload(
    BuildContext context,
    FileUploadQueueItem item,
    FileBrowserController controller,
    AppLocalizations l10n,
  ) async {
    if (_isUploadSessionStale(item)) {
      // 队列渲染后会话可能刚好到期：继续延期只会拿到后端「已过期」，改走新上传。
      await _pickAndRestartStaleUpload(context, item, controller, l10n);
      return;
    }
    final picked = await FilePick.openSingleFile();
    if (picked == null || !context.mounted) {
      return;
    }
    final size = await picked.length();
    if (!context.mounted) {
      return;
    }
    if (size != item.sizeBytes) {
      showOmniFeedback(
        context,
        l10n.filesRebindUploadSizeMismatch,
        severity: OmniFeedbackSeverity.error,
      );
      return;
    }
    if (picked.name != item.fileName) {
      final confirmed = await showFilesConfirmDialog(
        context,
        title: l10n.filesRebindUpload,
        message: l10n.filesRebindUploadNameMismatch,
        confirmLabel: l10n.filesRebindUpload,
      );
      if (!confirmed || !context.mounted) {
        return;
      }
    }
    await _runFileAction(
      context,
      () => controller.rebindServerUploadSession(item, picked),
    );
  }

  /// 会话已过期或已失败：无法续传，用重新选择的文件按原任务的位置开一次新上传。
  Future<void> _pickAndRestartStaleUpload(
    BuildContext context,
    FileUploadQueueItem item,
    FileBrowserController controller,
    AppLocalizations l10n,
  ) async {
    final picked = await FilePick.openSingleFile();
    if (picked == null || !context.mounted) {
      return;
    }
    final size = await picked.length();
    if (!context.mounted) {
      return;
    }
    final isSameFile = picked.name == item.fileName && size == item.sizeBytes;
    final confirmed = await showFilesConfirmDialog(
      context,
      title: l10n.filesRebindUploadRestart,
      message:
          isSameFile
              ? l10n.filesRebindUploadExpired
              : l10n.filesRebindUploadRestartMismatch,
      confirmLabel: l10n.filesRebindUploadRestart,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    final target = _uploadTargetOf(item);
    await _uploadFiles(context, controller, [picked], target: target);
    // 新上传已提交，原会话不必再占着队列：取消失败由控制器错误条回显，
    // 过期回收仍是有界兜底。
    await controller.deleteServerUploadSession(item);
  }
}

/// 重新提交的落点：沿用原会话的目录与空间，而不是用户此刻浏览的目录。
UploadTarget _uploadTargetOf(FileUploadQueueItem item) {
  return UploadTarget(
    parentId: item.parentId,
    spaceType: item.spaceType?.toUpperCase() == 'SHARED' ? 'SHARED' : null,
  );
}

/// 服务端会话是否已无法续传：状态终局，或状态未及更新但到期时间已过。
bool _isUploadSessionStale(FileUploadQueueItem item) {
  final status = item.status.toUpperCase();
  if (status == 'EXPIRED' || status == 'FAILED') {
    return true;
  }
  final expiresAt = item.expiresAt;
  return (status == 'CREATED' || status == 'UPLOADING') &&
      expiresAt != null &&
      expiresAt.isBefore(DateTime.now());
}
