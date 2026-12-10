import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/application/photo_batch_task_monitor.dart';
import 'package:omninest/features/photos/platform/photo_batch_web_download.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_dialogs.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_palette.dart';
import 'package:omninest/app/theme/feature/photos_colors.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

/// 批量任务进度对话框（Frame 极简风格）。
class BatchProgressDialog extends ConsumerStatefulWidget {
  const BatchProgressDialog({super.key, required this.taskId});

  final String taskId;
  @override
  ConsumerState<BatchProgressDialog> createState() =>
      _BatchProgressDialogState();
}

class _BatchProgressDialogState extends ConsumerState<BatchProgressDialog> {
  bool _isDownloading = false;
  bool _refreshedAfterTerminal = false;

  Future<void> _downloadArchive() async {
    if (_isDownloading) return;
    setState(() => _isDownloading = true);
    final l10n = AppLocalizations.of(context);
    try {
      final controller = ref.read(photoCenterControllerProvider.notifier);
      final ticket = await controller.getBatchDownloadTicket(widget.taskId);
      if (kIsWeb) {
        await downloadPhotoBatchInBrowser(
          url: ticket.url,
          fileName: ticket.fileName,
        );
        if (mounted) {
          showOmniFeedback(
            context,
            l10n.photosDownloadStarted,
            severity: OmniFeedbackSeverity.success,
          );
        }
        return;
      }
      final exportResult = await controller.saveBatchArchiveToDisk(ticket);
      if (exportResult is PhotoExportCancelled) return;
      if (mounted) {
        final message = switch (exportResult) {
          PhotoExportSaved(:final path) => l10n.photosArchiveSaved(path),
          PhotoExportShared() => l10n.photosExportShared,
          PhotoExportCancelled() => null,
        };
        if (message != null) {
          showOmniFeedback(context, message);
        }
      }
    } on Exception {
      if (mounted) {
        showOmniFeedback(
          context,
          l10n.photosArchiveDownloadFailed,
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 改动型批量任务到达终态后立即刷新照片数据，不依赖 realtime 失效
    // 事件兜底；下载任务只产出压缩包，不改动照片数据，无需刷新。失败
    // 任务也可能已应用部分修改，同样刷新。
    ref.listen<AsyncValue<PhotoBatchTaskMonitorState>>(
      photoBatchTaskMonitorProvider(widget.taskId),
      (previous, next) {
        final task = next.asData?.value.task;
        if (task == null || task.taskType == 'DOWNLOAD') {
          return;
        }
        if (!task.isCompleted && !task.isFailed) {
          return;
        }
        if (_refreshedAfterTerminal) {
          return;
        }
        _refreshedAfterTerminal = true;
        unawaited(ref.read(photoCenterControllerProvider.notifier).refresh());
      },
    );
    final monitor = ref.watch(photoBatchTaskMonitorProvider(widget.taskId));
    final snapshot = monitor.asData?.value;
    final task = snapshot?.task;
    final l10n = AppLocalizations.of(context);
    final colors = context.frameColors;
    final photosColors = context.photosColors;
    final hosted = MobileShellScope.isHosted(context);
    final env = context.env;
    final subColor = hosted ? env.inkMuted : colors.sub;
    final dangerColor = hosted ? env.statusDanger : photosColors.danger;
    final successColor = hosted ? env.accentInk : photosColors.success;
    final progressBg = hosted ? env.line12 : colors.hover;
    final progressColor = hosted ? env.accent : colors.accent;
    Widget primaryAction(String label, VoidCallback? onPressed) {
      if (!hosted) {
        return FrameDialogActionButton(label: label, onPressed: onPressed);
      }
      return TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: env.accent,
          foregroundColor: env.onAccent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label),
      );
    }

    return AlertDialog(
      backgroundColor: hosted ? env.sheetSolid : colors.searchFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(hosted ? 22 : 12),
        side: hosted ? BorderSide(color: env.line12) : BorderSide.none,
      ),
      title: Text(
        task == null ? l10n.photosLoading : _taskTitle(l10n, task.taskType),
        style: TextStyle(
          fontFamily: hosted ? AppTypography.serifFamily : FramePalette.serifFamily,
          fontFamilyFallback:
              hosted
                  ? AppTypography.serifFamilyFallback
                  : FramePalette.serifFallback,
          color: hosted ? env.ink : colors.ink,
          fontSize: AppTypography.titleLarge,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (task == null) ...[
            if (monitor.hasError)
              Text(
                l10n.photosTaskFailed,
                style: TextStyle(color: dangerColor),
              )
            else
              const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ] else if (task.isFailed) ...[
            Icon(Icons.error_outline, color: dangerColor, size: 48),
            const SizedBox(height: 16),
            Text(
              task.errorMessage ??
                  AppLocalizations.of(context).photosTaskFailed,
              style: TextStyle(color: subColor),
              textAlign: TextAlign.center,
            ),
          ] else if (task.isCompleted) ...[
            Icon(
              Icons.check_circle_outline,
              color: successColor,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(
                context,
              ).photosProcessedItems(task.processedItems),
              style: TextStyle(color: subColor),
            ),
          ] else ...[
            LinearProgressIndicator(
              value: task.progress,
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              backgroundColor: progressBg,
              color: progressColor,
            ),
            const SizedBox(height: 12),
            Text(
              '${task.processedItems} / ${task.totalItems}',
              style: TextStyle(
                color: subColor,
                fontSize: AppTypography.bodyMedium,
              ),
            ),
          ],
          if (snapshot?.refreshError != null) ...[
            const SizedBox(height: 12),
            Text(
              switch (snapshot?.issue) {
                PhotoBatchTaskMonitorIssue.notFound => l10n.photosTaskNotFound,
                PhotoBatchTaskMonitorIssue.timedOut =>
                  l10n.photosTaskMonitorTimedOut,
                null => l10n.photosTaskStatusRefreshFailed,
              },
              style: TextStyle(color: dangerColor),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
      actions: [
        if (snapshot?.issue != null || snapshot?.refreshError != null)
          TextButton.icon(
            onPressed:
                () => ref.invalidate(
                  photoBatchTaskMonitorProvider(widget.taskId),
                ),
            style: TextButton.styleFrom(foregroundColor: subColor),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l10n.photosRetryStatus),
          ),
        if (task == null)
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: subColor),
            child: Text(l10n.photosDone),
          )
        else if (task.isCompleted && task.taskType == 'DOWNLOAD') ...[
          TextButton(
            onPressed: _isDownloading ? null : () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: subColor),
            child: Text(AppLocalizations.of(context).photosDone),
          ),
          primaryAction(
            AppLocalizations.of(context).photosSaveZip,
            _isDownloading ? null : _downloadArchive,
          ),
        ] else if (task.isCompleted || task.isFailed)
          primaryAction(
            AppLocalizations.of(context).photosDone,
            () => Navigator.pop(context),
          )
        else
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: subColor),
            child: Text(AppLocalizations.of(context).photosRunInBackground),
          ),
      ],
    );
  }

  String _taskTitle(AppLocalizations l10n, String taskType) {
    return switch (taskType) {
      'TAG' => l10n.photosBatchAddTag,
      'MOVE' => l10n.photosMove,
      'UPDATE_DATE' => l10n.photosUpdateDate,
      'DOWNLOAD' => l10n.photosExportZip,
      _ => l10n.photosLoading,
    };
  }
}
