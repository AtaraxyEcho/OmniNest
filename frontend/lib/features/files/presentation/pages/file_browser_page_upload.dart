part of 'file_browser_page.dart';

class _InlineUploadQueueCard extends StatefulWidget {
  const _InlineUploadQueueCard({
    required this.tasks,
    required this.onOpenQueue,
  });

  final List<FileUploadClientTask> tasks;
  final VoidCallback onOpenQueue;

  @override
  State<_InlineUploadQueueCard> createState() => _InlineUploadQueueCardState();
}

class _InlineUploadQueueCardState extends State<_InlineUploadQueueCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tasks = widget.tasks;
    if (tasks.isEmpty) {
      return const SizedBox.shrink();
    }
    final progress = _uploadTasksProgress(tasks);
    final percentText = '${(progress * 100).round()}%';
    final visibleTasks = tasks.take(4).toList();
    final hiddenCount = tasks.length - visibleTasks.length;
    final colors = context.filesColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Icon(
                    Icons.cloud_upload_outlined,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.filesUploadQueue,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.filesUploadProcessing(tasks.length, percentText),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.labelMedium?.copyWith(
                          color: context.filesColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                TextButton.icon(
                  onPressed: widget.onOpenQueue,
                  icon: Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(l10n.filesViewAll),
                ),
                IconButton(
                  tooltip:
                      _expanded
                          ? l10n.filesCollapseQueue
                          : l10n.filesExpandQueue,
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: MotionToken.reduced(
                      context,
                      MotionToken.pageSwitch,
                    ),
                    curve: MotionToken.curve,
                    child: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                ),
              ],
            ),
            // 展开区域用高度过渡而不是瞬间增删行：队列最多四行，
            // 硬切换会把下方文件列表向下顶约 180px。
            AnimatedSize(
              duration: MotionToken.reduced(context, MotionToken.pageSwitch),
              curve: MotionToken.curve,
              alignment: Alignment.topCenter,
              child:
                  _expanded
                      ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 14),
                          for (final task in visibleTasks) ...[
                            _InlineUploadTaskRow(task: task),
                            if (task != visibleTasks.last)
                              const SizedBox(height: 10),
                          ],
                          if (hiddenCount > 0) ...[
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                l10n.filesMoreInQueue(hiddenCount),
                                style: Theme.of(
                                  context,
                                ).textTheme.labelSmall?.copyWith(
                                  color: context.filesColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      )
                      : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineUploadTaskRow extends StatefulWidget {
  const _InlineUploadTaskRow({required this.task});

  final FileUploadClientTask task;

  @override
  State<_InlineUploadTaskRow> createState() => _InlineUploadTaskRowState();
}

class _InlineUploadTaskRowState extends State<_InlineUploadTaskRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = widget.task.status.toUpperCase();
    final failed = status == 'FAILED';
    final paused = status == 'PAUSED';
    final colors = context.filesColors;
    final accent =
        failed
            ? colors.error
            : paused
            ? colors.warning
            : colors.success;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: MotionToken.fast,
        decoration: BoxDecoration(
          color:
              _hovering
                  ? colors.surfaceContainerHigh
                  : colors.surfaceContainerLow,
          border: Border.all(
            color:
                _hovering
                    ? accent.withValues(alpha: 0.5)
                    : colors.outlineVariant,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(_uploadTaskIcon(status), color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.task.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${(widget.task.progress * 100).round()}%',
                          style: Theme.of(
                            context,
                          ).textTheme.labelSmall?.copyWith(
                            color: context.filesColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value: widget.task.progress,
                      minHeight: 2,
                      color: accent,
                      backgroundColor: colors.outlineVariant,
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${_uploadTaskStatusLabel(status, l10n)} · '
                      '${formatFileSize(widget.task.uploadedBytes)} / ${formatFileSize(widget.task.sizeBytes)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

double _uploadTasksProgress(List<FileUploadClientTask> tasks) {
  final totalBytes = tasks.fold<int>(
    0,
    (total, task) => total + task.sizeBytes,
  );
  if (totalBytes <= 0) {
    return 0;
  }
  final uploadedBytes = tasks.fold<int>(
    0,
    (total, task) => total + task.uploadedBytes,
  );
  return (uploadedBytes / totalBytes).clamp(0, 1);
}

IconData _uploadTaskIcon(String status) {
  return switch (status) {
    'FAILED' => Icons.error_outline_rounded,
    'PAUSED' => Icons.pause_circle_outline_rounded,
    'QUEUED' => Icons.schedule_rounded,
    _ => Icons.cloud_upload_outlined,
  };
}

String _uploadTaskStatusLabel(String status, AppLocalizations l10n) {
  return switch (status) {
    'QUEUED' => l10n.filesStatusQueued,
    'UPLOADING' => l10n.filesStatusUploading,
    'PAUSED' => l10n.filesStatusPaused,
    'FAILED' => l10n.filesStatusFailed,
    'CONFLICT' => l10n.filesStatusConflict,
    'CREATED' => l10n.filesStatusCreated,
    _ => status,
  };
}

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

/// 托管态上传队列：原型 `.transfer-page`——三格摘要 + 进度行。
///
/// 本地分片任务与服务端上传会话合并展示，两者都提供真实字节与进度；摘要
/// 不预估剩余时间等取不到的数据。宿主分区体自带纵向滚动（下发无界高约束），
/// 因此这里只出内容：不套滚动体、不用 Expanded，横排也不取 stretch。
class _HostedUploadQueue extends StatelessWidget {
  const _HostedUploadQueue({
    required this.l10n,
    required this.localTasks,
    required this.serverItems,
    required this.loadedCount,
    required this.totalCount,
    required this.busy,
    required this.onLoadNext,
    this.onPauseLocal,
    this.onResumeLocal,
    this.onRemoveLocal,
    this.onCancelServer,
    this.onRebindServer,
    this.onRestartServer,
  });

  final AppLocalizations l10n;
  final List<FileUploadClientTask> localTasks;
  final List<FileUploadQueueItem> serverItems;
  final int loadedCount;
  final int totalCount;
  final bool busy;
  final VoidCallback onLoadNext;
  final Future<void> Function(FileUploadClientTask task)? onPauseLocal;
  final Future<void> Function(FileUploadClientTask task)? onResumeLocal;
  final Future<void> Function(FileUploadClientTask task)? onRemoveLocal;
  final Future<void> Function(FileUploadQueueItem item)? onCancelServer;
  final Future<void> Function(FileUploadQueueItem item)? onRebindServer;
  final Future<void> Function(FileUploadQueueItem item)? onRestartServer;

  static MobileStatusTone _toneOf(String status) {
    return switch (status.toUpperCase()) {
      'FAILED' ||
      'ERROR' ||
      'CANCELED' ||
      'CANCELLED' => MobileStatusTone.danger,
      'PAUSED' || 'PENDING' || 'EXPIRED' => MobileStatusTone.warning,
      _ => MobileStatusTone.calm,
    };
  }

  int get _activeCount {
    return localTasks
            .where(
              (task) => !FileBrowserState.isTerminalUploadStatus(task.status),
            )
            .length +
        serverItems
            .where(
              (item) => !FileBrowserState.isTerminalUploadStatus(item.status),
            )
            .length;
  }

  Widget? _localActions(BuildContext context, FileUploadClientTask task) {
    final status = task.status.toUpperCase();
    final actions = <Widget>[];
    if (status == 'QUEUED' ||
        status == 'UPLOADING' ||
        status == 'PENDING' ||
        status == 'RUNNING') {
      actions.add(
        MobileTransferAction(
          icon: Icons.pause_rounded,
          tooltip: l10n.filesPauseUpload,
          onTap:
              busy || onPauseLocal == null ? null : () => onPauseLocal!(task),
        ),
      );
    } else if (status == 'PAUSED' || status == 'FAILED') {
      actions.add(
        MobileTransferAction(
          icon: Icons.play_arrow_rounded,
          tooltip: l10n.filesResumeUpload,
          onTap:
              busy || onResumeLocal == null ? null : () => onResumeLocal!(task),
        ),
      );
    }
    actions.add(
      status == 'COMPLETED'
          ? MobileTransferAction(
            icon: Icons.delete_outline_rounded,
            tooltip: l10n.filesDeleteTask,
            onTap:
                busy || onRemoveLocal == null
                    ? null
                    : () => onRemoveLocal!(task),
          )
          : MobileTransferAction(
            icon: Icons.close_rounded,
            tooltip: l10n.filesCancel,
            destructive: true,
            onTap:
                busy || onRemoveLocal == null
                    ? null
                    : () => _confirmAndRemoveLocal(context, task),
          ),
    );
    return Row(mainAxisSize: MainAxisSize.min, children: actions);
  }

  Future<void> _confirmAndRemoveLocal(
    BuildContext context,
    FileUploadClientTask task,
  ) async {
    final confirmed = await showFilesConfirmDialog(
      context,
      title: l10n.filesDeleteUploadTask,
      message: l10n.filesDeleteUploadTaskMessage,
      confirmLabel: l10n.filesDeleteTask,
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    await onRemoveLocal?.call(task);
  }

  Widget? _serverActions(BuildContext context, FileUploadQueueItem item) {
    final status = item.status.toUpperCase();
    final isStale = _isUploadSessionStale(item);
    final actions = <Widget>[
      if (item.totalParts > 1 &&
          !isStale &&
          (status == 'CREATED' || status == 'UPLOADING') &&
          onRebindServer != null)
        MobileTransferAction(
          icon: Icons.file_open_outlined,
          tooltip: l10n.filesRebindUpload,
          onTap: busy ? null : () => onRebindServer!(item),
        ),
      if (isStale && onRestartServer != null)
        MobileTransferAction(
          icon: Icons.upload_file_outlined,
          tooltip: l10n.filesRebindUploadRestart,
          onTap: busy ? null : () => onRestartServer!(item),
        ),
      if (!FileBrowserState.isTerminalUploadStatus(item.status) &&
          onCancelServer != null)
        MobileTransferAction(
          icon: Icons.close_rounded,
          tooltip: l10n.filesCancel,
          destructive: true,
          onTap: busy ? null : () => _confirmAndCancelServer(context, item),
        ),
    ];
    return actions.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, children: actions);
  }

  Future<void> _confirmAndCancelServer(
    BuildContext context,
    FileUploadQueueItem item,
  ) async {
    final confirmed = await showFilesConfirmDialog(
      context,
      title: l10n.filesCancelUploadSessionTitle,
      message: l10n.filesCancelUploadSessionMessage,
      confirmLabel: l10n.filesCancel,
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    await onCancelServer?.call(item);
  }

  int _countByStatus(String status) {
    final upper = status.toUpperCase();
    return localTasks
            .where((task) => task.status.toUpperCase() == upper)
            .length +
        serverItems.where((item) => item.status.toUpperCase() == upper).length;
  }

  @override
  Widget build(BuildContext context) {
    final hasMore = loadedCount < totalCount;
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HostedSectionMetaRow(
            text: l10n.filesUploadQueueDesc,
            action:
                hasMore
                    ? _HostedPillAction(
                      icon: Icons.expand_more_rounded,
                      label: l10n.filesUploadQueueLoadMore(
                        '$loadedCount',
                        '$totalCount',
                      ),
                      onTap: onLoadNext,
                    )
                    : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MobileTransferSummary(
                  entries: [
                    MobileTransferSummaryEntry(
                      value: '$_activeCount',
                      label: l10n.filesUploadQueueSummaryActive,
                    ),
                    MobileTransferSummaryEntry(
                      value: '${_countByStatus('COMPLETED')}',
                      label: l10n.filesUploadQueueSummaryCompleted,
                    ),
                    MobileTransferSummaryEntry(
                      value: '${_countByStatus('FAILED')}',
                      label: l10n.filesUploadQueueSummaryFailed,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (localTasks.isEmpty && serverItems.isEmpty)
                  EnvEmptyState(
                    icon: OmniIcons.queue,
                    title: l10n.filesUploadQueueEmptyTitle,
                    message: l10n.filesUploadQueueEmptyMessage,
                  )
                else ...[
                  for (final task in localTasks)
                    MobileTransferRow(
                      icon: OmniIcons.queue,
                      title: task.fileName,
                      detail:
                          '${formatFileSize(task.uploadedBytes)} / '
                          '${formatFileSize(task.sizeBytes)}',
                      progress: task.progress,
                      statusLabel: _uploadStatusLabel(l10n, task.status),
                      tone: _toneOf(task.status),
                      trailingActions: _localActions(context, task),
                    ),
                  for (final item in serverItems)
                    MobileTransferRow(
                      icon: OmniIcons.queue,
                      title: item.fileName,
                      detail:
                          '${formatFileSize((item.sizeBytes * item.progress).round())} / '
                          '${formatFileSize(item.sizeBytes)}',
                      progress: item.progress,
                      statusLabel: _uploadStatusLabel(l10n, item.status),
                      tone: _toneOf(item.status),
                      trailingActions: _serverActions(context, item),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
