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
