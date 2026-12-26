part of 'tasks_page.dart';

Future<void> _showTaskDetails(BuildContext context, TaskRecord task) {
  final ambience = MobileSheetAmbience.capture(context);
  final env = context.env;
  return showMobileModalSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    sheetSize: MobileSheetSize.standard,
    backgroundColor: Colors.transparent,
    barrierColor: env.modalScrim,
    builder: (sheetContext) {
      final isTablet = isMobileTabletModal(sheetContext);
      return BackdropVisualScope(
        data: BackdropVisualData.inactive,
        child: ambience.wrap(
          MobileSheetSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: env.sheetSolid,
                borderRadius: mobileSheetBorderRadius(sheetContext),
                border:
                    isTablet
                        ? Border.all(color: env.line13)
                        : Border(top: BorderSide(color: env.line13)),
                boxShadow: [
                  BoxShadow(
                    color: env.sheetGlow,
                    blurRadius: 48,
                    offset: Offset(0, isTablet ? 20 : -16),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                bottom: !isTablet,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    22,
                    isTablet ? 20 : 10,
                    22,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isTablet)
                        const MobileSheetDragHandle(
                          topMargin: 0,
                          bottomMargin: 12,
                        ),
                      MobileSheetTitleBar(
                        title:
                            AppLocalizations.of(
                              sheetContext,
                            ).adminTaskDetailTitle,
                        padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                        onClose: () => Navigator.of(sheetContext).pop(),
                      ),
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(sheetContext).adminTaskIdColumn,
                        value: task.id,
                      ),
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              sheetContext,
                            ).adminFilterTaskType,
                        value: MobileTaskRow._formatTaskTitle(
                          task,
                          Localizations.localeOf(sheetContext).languageCode ==
                              'zh',
                        ),
                      ),
                      _TaskDetailField(
                        label:
                            AppLocalizations.of(
                              sheetContext,
                            ).adminTaskCreatedAt,
                        value: MaterialLocalizations.of(
                          sheetContext,
                        ).formatMediumDate(task.createdAt),
                      ),
                      if (task.phase?.isNotEmpty == true)
                        _TaskDetailField(
                          label:
                              AppLocalizations.of(
                                sheetContext,
                              ).videoTaskProgressDialog,
                          value: '${task.phase} · ${task.progress}%',
                        ),
                      if (task.result?.trim().isNotEmpty == true)
                        _TaskDetailField(
                          label:
                              AppLocalizations.of(
                                sheetContext,
                              ).desktopTaskStatusCompleted,
                          value: task.result!,
                        ),
                      if (task.errorMessage?.trim().isNotEmpty == true)
                        _TaskDetailField(
                          label:
                              AppLocalizations.of(
                                sheetContext,
                              ).desktopTaskStatusFailed,
                          value: userFacingErrorText(
                            task.errorMessage!,
                            l10n: AppLocalizations.of(sheetContext),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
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
    this.onDismiss,
    this.grouped = false,
    this.showBottomDivider = false,
    super.key,
  });

  final TaskRecord task;
  final VoidCallback onRetry;
  final VoidCallback? onCancel;
  final VoidCallback? onDismiss;

  /// 是否位于原型 `.mt-list` 分组卡片内；为 true 时不自绘外框，只渲染内部发丝底线。
  final bool grouped;
  final bool showBottomDivider;

  static String _formatTaskTitle(TaskRecord task, bool isZh) {
    final type = task.taskType.trim().toUpperCase();
    final localized = switch (type) {
      'PHOTO_AI_ANALYSIS' => isZh ? '照片 AI 分析' : 'Photo AI Analysis',
      'THUMBNAIL' => isZh ? '缩略图生成' : 'Thumbnail Generation',
      'MEDIA_AUTO_IMPORT' => isZh ? '媒体自动导入' : 'Media Auto Import',
      'FILE_SECURITY_SCAN' => isZh ? '文件安全扫描' : 'File Security Scan',
      'BACKDROP_SECURITY_SCAN' => isZh ? '背景安全扫描' : 'Backdrop Security Scan',
      'COMIC_PARSE' => isZh ? '漫画解析' : 'Comic Parse',
      'MUSIC_SCAN' => isZh ? '音乐库扫描' : 'Music Library Scan',
      'VIDEO_SCAN' => isZh ? '影视库扫描' : 'Video Library Scan',
      'VIDEO_TRANSCODE' => isZh ? '视频转码' : 'Video Transcode',
      'BOOK_PARSE' => isZh ? '电子书解析' : 'Book Parse',
      'STORAGE_RECALCULATE' => isZh ? '存储用量重算' : 'Storage Recalculation',
      _ =>
        type.isEmpty
            ? (isZh ? '后台任务' : 'Background Task')
            : type
                .toLowerCase()
                .split('_')
                .where((s) => s.isNotEmpty)
                .map((s) => '${s[0].toUpperCase()}${s.substring(1)}')
                .join(' '),
    };
    final raw = task.result?.trim() ?? '';
    // 后端任务结果常为 JSON 负载，绝不把原始 JSON 串直接当作任务标题展示。
    if (raw.isNotEmpty && !raw.startsWith('{') && !raw.startsWith('[')) {
      return raw;
    }
    return localized;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final isRetryWaiting = task.status == 'RETRY_WAIT';
    final tone =
        task.isFailed
            ? env.statusDanger
            : isRetryWaiting
            ? env.statusWarning
            : task.isCompleted
            ? env.accentInk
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
            : isRetryWaiting
            ? l10n.adminTaskStatusRetryWait
            : task.isCancelled
            ? l10n.desktopTaskStatusCancelled
            : l10n.desktopTaskStatusQueued;
    final title = _formatTaskTitle(task, isZh);
    final createdLabel = MaterialLocalizations.of(
      context,
    ).formatShortDate(task.createdAt);
    final subtitleText =
        task.errorMessage?.trim().isNotEmpty == true
            ? userFacingErrorText(task.errorMessage!, l10n: l10n)
            : task.isRunning && task.progress > 0
            ? '${task.progress}% · $createdLabel'
            : createdLabel;
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final tb = TabletV2Tokens.of(context);
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: grouped && isTablet ? 0 : 14,
        vertical: 13,
      ),
      decoration:
          grouped
              ? BoxDecoration(
                border:
                    showBottomDivider
                        ? Border(bottom: BorderSide(color: env.line09))
                        : null,
              )
              : BoxDecoration(
                color: env.surfaceTint,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: env.line09),
              ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: OmniIcon(
                icon:
                    task.isRunning
                        ? OmniIcons.refresh
                        : task.isCompleted
                        ? OmniIcons.check
                        : task.isFailed
                        ? OmniIcons.info
                        : OmniIcons.clock,
                size: 17,
                color: tone,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 3),
                // 对齐原型 Tasks.tsx:22-27：状态胶囊下放至次行，避免窄屏大字号下与重试/关闭钮争抢标题宽度。
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tone.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: AppTypography.labelNano,
                          fontWeight: FontWeight.w700,
                          color: tone,
                        ),
                      ),
                    ),
                    Text(
                      subtitleText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color:
                            task.errorMessage?.trim().isNotEmpty == true
                                ? env.statusDanger
                                : env.inkMuted,
                      ),
                    ),
                  ],
                ),
                if (task.isRunning) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (task.progress / 100).clamp(0.0, 1.0),
                            minHeight: 3,
                            color: env.accent,
                            backgroundColor: env.line12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${task.progress.clamp(0, 100)}%',
                        style: TextStyle(
                          fontSize: AppTypography.labelNano,
                          fontWeight: FontWeight.w700,
                          color: env.accentInk,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (task.canRetry) ...[
            const SizedBox(width: 6),
            MobilePressable(
              semanticLabel: l10n.desktopRetry,
              onTap: onRetry,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isTablet ? tb.btnAccent : env.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  l10n.desktopRetry,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w700,
                    color: isTablet ? tb.btnAccentInk : env.onAccent,
                  ),
                ),
              ),
            ),
          ],
          if (task.canCancel && onCancel != null) ...[
            const SizedBox(width: 6),
            MobilePressable(
              semanticLabel: l10n.adminTaskCancel,
              onTap: onCancel,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: TabletV2Tokens.of(context).line,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: TabletV2Tokens.of(context).line2),
                ),
                child: Text(
                  l10n.adminTaskCancel,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w700,
                    color: TabletV2Tokens.of(context).panelInk,
                  ),
                ),
              ),
            ),
          ],
          if (onDismiss != null) ...[
            const SizedBox(width: 6),
            MobilePressable(
              semanticLabel:
                  Localizations.localeOf(context).languageCode == 'zh'
                      ? '忽略'
                      : 'Dismiss',
              onTap: onDismiss,
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: env.line09,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: OmniIcon(
                  icon: OmniIcons.close,
                  size: 14,
                  color: env.inkMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final pressable = MobilePressable(
      semanticLabel: title,
      onTap: () => unawaited(_showTaskDetails(context, task)),
      child: content,
    );
    if (grouped) {
      return pressable;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: pressable,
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
            ? env.accentInk
            : task.isActive
            ? env.accentInk
            : env.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: env.line07)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: OmniIcon(
                icon:
                    task.status == MediaImportQueueStatus.completed
                        ? OmniIcons.check
                        : task.isFailed
                        ? OmniIcons.info
                        : OmniIcons.upload,
                size: 17,
                color: tone,
              ),
            ),
          ),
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
              icon: OmniIcon(
                icon: OmniIcons.close,
                size: 18,
                color: env.inkMuted,
              ),
            ),
        ],
      ),
    );
  }
}
