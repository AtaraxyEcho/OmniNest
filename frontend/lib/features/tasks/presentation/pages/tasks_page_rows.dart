part of 'tasks_page.dart';

Future<void> _showTaskDetails(BuildContext context, TaskRecord task) {
  final ambience = MobileSheetAmbience.capture(context);
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder:
        (sheetContext) => ambience.wrap(
          MobileSheetSemantics(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).adminTaskDetailTitle,
                      style: TextStyle(
                        fontSize: AppTypography.titleLarge,
                        color: context.env.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _TaskDetailField(
                      label: AppLocalizations.of(context).adminTaskIdColumn,
                      value: task.id,
                    ),
                    _TaskDetailField(
                      label: AppLocalizations.of(context).adminFilterTaskType,
                      value: task.taskType,
                    ),
                    _TaskDetailField(
                      label: AppLocalizations.of(context).adminTaskCreatedAt,
                      value: MaterialLocalizations.of(
                        context,
                      ).formatMediumDate(task.createdAt),
                    ),
                    if (task.phase?.isNotEmpty == true)
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              context,
                            ).videoTaskProgressDialog,
                        value: '${task.phase} · ${task.progress}%',
                      ),
                    if (task.result?.trim().isNotEmpty == true)
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              context,
                            ).desktopTaskStatusCompleted,
                        value: task.result!,
                      ),
                    if (task.errorMessage?.trim().isNotEmpty == true)
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              context,
                            ).desktopTaskStatusFailed,
                        value: userFacingErrorText(task.errorMessage!),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
  );
}

class _TaskDetailField extends StatelessWidget {
  const _TaskDetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: context.env.inkMuted,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            value,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              color: context.env.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class MobileTaskRow extends StatelessWidget {
  const MobileTaskRow({
    required this.task,
    required this.onRetry,
    this.onCancel,
    super.key,
  });

  final TaskRecord task;
  final VoidCallback onRetry;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final tone =
        task.isFailed
            ? env.statusDanger
            : task.isCompleted
            ? env.statusWarning
            : task.isRunning
            ? env.accentInk
            : env.inkMuted;
    final status =
        task.isFailed
            ? l10n.desktopTaskStatusFailed
            : task.isCompleted
            ? l10n.desktopTaskStatusCompleted
            : task.isRunning
            ? l10n.desktopTaskStatusRunning
            : task.isCancelled
            ? l10n.desktopTaskStatusCancelled
            : l10n.desktopTaskStatusQueued;
    final title =
        task.result?.trim().isNotEmpty == true ? task.result! : task.taskType;
    return MobilePressable(
      semanticLabel: title,
      onTap: () => unawaited(_showTaskDetails(context, task)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: env.surfaceTint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: env.line07),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                task.isCompleted
                    ? Icons.check_rounded
                    : task.isFailed
                    ? Icons.info_outline_rounded
                    : Icons.schedule_rounded,
                size: 18,
                color: tone,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w600,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    status,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: tone,
                    ),
                  ),
                  if (task.errorMessage?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    Text(
                      userFacingErrorText(task.errorMessage!),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        color: env.statusDanger,
                      ),
                    ),
                  ],
                  if (task.isRunning) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (task.progress / 100).clamp(0.0, 1.0),
                        minHeight: 4,
                        color: env.accent,
                        backgroundColor: env.line12,
                      ),
                    ),
                  ],
                  if (task.canRetry ||
                      (task.canCancel && onCancel != null)) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (task.canRetry)
                          OutlinedButton(
                            onPressed: onRetry,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: env.ink,
                              side: BorderSide(color: env.line13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(l10n.desktopRetry),
                          ),
                        if (task.canCancel && onCancel != null)
                          OutlinedButton(
                            onPressed: onCancel,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: env.statusDanger,
                              side: BorderSide(
                                color: env.statusDanger.withValues(alpha: 0.42),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(l10n.adminTaskCancel),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MobileMediaImportTaskRow extends StatelessWidget {
  const MobileMediaImportTaskRow({
    required this.task,
    required this.onRetry,
    required this.onCancel,
    super.key,
  });

  final MediaImportQueueTask task;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final status = switch (task.status) {
      MediaImportQueueStatus.queued => l10n.desktopTaskStatusQueued,
      MediaImportQueueStatus.uploading ||
      MediaImportQueueStatus.processing => l10n.desktopTaskStatusRunning,
      MediaImportQueueStatus.completed => l10n.desktopTaskStatusCompleted,
      MediaImportQueueStatus.failed => l10n.desktopTaskStatusFailed,
      MediaImportQueueStatus.cancelled => l10n.desktopTaskStatusCancelled,
    };
    final tone =
        task.isFailed
            ? env.statusDanger
            : task.status == MediaImportQueueStatus.completed
            ? env.statusWarning
            : task.isActive
            ? env.accentInk
            : env.inkMuted;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: env.surfaceTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: env.line07),
      ),
      child: Row(
        children: [
          Icon(Icons.upload_file_outlined, size: 22, color: tone),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  status,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: tone,
                  ),
                ),
                if (task.isActive) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: task.progress,
                      minHeight: 4,
                      color: env.accent,
                      backgroundColor: env.line12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (task.canRetry)
            TextButton(onPressed: onRetry, child: Text(l10n.desktopRetry))
          else if (task.isActive)
            IconButton(
              tooltip: l10n.desktopCancel,
              onPressed: onCancel,
              icon: Icon(Icons.close_rounded, size: 20, color: env.inkMuted),
            ),
        ],
      ),
    );
  }
}
