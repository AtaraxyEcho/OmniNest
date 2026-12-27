part of 'admin_operations_pages.dart';

/// 任务分区的桌面排版与工位指标条。

/// 任务指标条（移动/平板口径）：从任务页抽到本 part，页面只保留一行调用，
/// 让页面在 800 行闸门下仍有空间加桌面分支。
class _TaskMetrics extends StatelessWidget {
  const _TaskMetrics({
    required this.running,
    required this.queued,
    required this.retryWait,
    required this.failedStatus,
    required this.dlqOnPage,
    required this.dlqCount,
  });

  final int running;
  final int queued;
  final int retryWait;
  final int failedStatus;
  final int dlqOnPage;
  final int dlqCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.adminColors;
    final queuedReady = queued + retryWait;
    final failed = failedStatus + dlqOnPage;
    return _MetricGrid(
      maxColumns: 4,
      cardExtent: 132,
      children: [
        // 执行中卡不引入 Worker 活跃文案：该口径需要独立后端数据，
        // 此处仅用既有分页数据补齐其余卡片的 supporting 行。
        AdminMetricCard(
          title: l10n.adminRunningTasks,
          value: running.toString(),
          detail: l10n.adminCurrentPage,
          icon: Icons.play_circle_outline_rounded,
          accent: colors.info,
        ),
        AdminMetricCard(
          title: l10n.adminMetricQueuedReady,
          value: queuedReady.toString(),
          detail: l10n.adminCurrentPage,
          icon: Icons.schedule_rounded,
          accent: colors.warning,
          supporting: [
            AdminMetricMiniStat(
              label: l10n.statusScanQueued,
              value: queued.toString(),
            ),
            AdminMetricMiniStat(
              label: l10n.adminTaskStatusRetryWait,
              value: retryWait.toString(),
            ),
          ],
        ),
        AdminMetricCard(
          title: l10n.adminMetricDlq,
          value: dlqCount.toString(),
          detail: l10n.adminDlqMetricHint,
          icon: Icons.report_outlined,
          accent: dlqCount == 0 ? colors.success : colors.error,
        ),
        AdminMetricCard(
          title: l10n.adminFailedTasks,
          value: failed.toString(),
          detail: l10n.adminCurrentPage,
          icon: Icons.error_outline_rounded,
          accent: failed == 0 ? colors.success : colors.error,
          supporting: [
            AdminMetricMiniStat(
              label: l10n.adminFailedTasks,
              value: failedStatus.toString(),
            ),
            AdminMetricMiniStat(
              label: l10n.adminTaskStatusDlq,
              value: dlqOnPage.toString(),
            ),
          ],
        ),
      ],
    );
  }
}

/// 任务分区的桌面排版（样例 `Admin.tsx` 的 Tasks / Dead letters）：
/// 一张卡里是分段页签、状态/类型 chips 与任务行，底部翻页条。
class _DesktopTasksPanel extends StatelessWidget {
  const _DesktopTasksPanel({
    required this.page,
    required this.dlq,
    required this.status,
    required this.taskType,
    required this.taskTypes,
    required this.query,
    required this.searchController,
    required this.onSearch,
    required this.tabIndex,
    this.showTabs = true,
    this.embedded = false,
    required this.busy,
    required this.onFilters,
    required this.onTab,
    required this.onPage,
    required this.onRefresh,
    required this.onExport,
    required this.onDiscardAllDlq,
    required this.onRetry,
    required this.onCancel,
    required this.onDetail,
    required this.onRetryDlq,
    required this.onDiscardDlq,
  });

  final AdminPage<AdminTaskRecord> page;
  final AsyncValue<List<AdminDlqTask>> dlq;
  final String status;
  final String taskType;
  final List<String> taskTypes;
  final String query;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final int tabIndex;
  final bool showTabs;
  final bool embedded;
  final bool busy;
  final void Function(String status, String taskType) onFilters;
  final ValueChanged<int> onTab;
  final ValueChanged<int> onPage;
  final VoidCallback onRefresh;
  final VoidCallback onExport;
  final VoidCallback onDiscardAllDlq;
  final ValueChanged<String> onRetry;
  final ValueChanged<String> onCancel;
  final ValueChanged<AdminTaskRecord> onDetail;
  final ValueChanged<String> onRetryDlq;
  final ValueChanged<AdminDlqTask> onDiscardDlq;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final allDlqItems = dlq.value ?? const <AdminDlqTask>[];
    final normalizedQuery = query.toLowerCase();
    final dlqItems = allDlqItems
        .where((task) {
          return normalizedQuery.isEmpty ||
              task.taskType.toLowerCase().contains(normalizedQuery) ||
              (task.errorSummary ?? '').toLowerCase().contains(
                normalizedQuery,
              ) ||
              task.id.toLowerCase().contains(normalizedQuery);
        })
        .toList(growable: false);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTabs || embedded)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (showTabs)
                DesktopSeg<int>(
                  options: const [0, 1],
                  value: tabIndex,
                  subtle: true,
                  labelOf:
                      (value) =>
                          value == 0 ? l10n.adminTaskList : l10n.adminDlq,
                  onChanged: onTab,
                ),
              const Spacer(),
              if (embedded && tabIndex == 0) ...[
                DesktopButton(
                  label: l10n.adminListExportCsv,
                  icon: DesktopIcons.download,
                  variant: DesktopButtonVariant.soft,
                  subtle: true,
                  onPressed: onExport,
                ),
                const SizedBox(width: 6),
                DesktopIconButton(
                  icon: DesktopIcons.restore,
                  size: 36,
                  tooltip: l10n.adminRefresh,
                  onPressed: busy ? null : onRefresh,
                ),
              ] else if (embedded && tabIndex == 1) ...[
                if (allDlqItems.isNotEmpty) ...[
                  DesktopButton(
                    label: l10n.adminDlqDiscardAll,
                    icon: DesktopIcons.trash,
                    variant: DesktopButtonVariant.dangerGhost,
                    onPressed: onDiscardAllDlq,
                  ),
                  const SizedBox(width: 6),
                ],
                DesktopIconButton(
                  icon: DesktopIcons.restore,
                  size: 36,
                  tooltip: l10n.adminRefresh,
                  onPressed: busy ? null : onRefresh,
                ),
              ],
            ],
          ),
        if (tabIndex == 0) ...[
          if (showTabs || embedded) const SizedBox(height: 12),
          // 统一工具栏 36px 基准：搜索框 + 状态胶囊 + 类型下拉。
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: DesktopTextField(
                  controller: searchController,
                  hint: l10n.adminTaskSearchHint,
                  prefixIcon: DesktopIcons.search,
                  height: DesktopMetrics.searchBoxHeight,
                  clearable: true,
                  onChanged: onSearch,
                ),
              ),
              for (final value in const [
                'ALL',
                'ACTIVE',
                'SUCCEEDED',
                'FAILED',
                'CANCELLED',
              ])
                DesktopChipButton(
                  label: switch (value) {
                    'ALL' => l10n.adminAll,
                    'ACTIVE' => l10n.adminActive,
                    'SUCCEEDED' => l10n.adminTaskFilterSucceeded,
                    'FAILED' => l10n.adminFailedTasks,
                    _ => l10n.filesStatusCancelled,
                  },
                  selected:
                      status == value ||
                      (value == 'ACTIVE' &&
                          (status == 'RUNNING' ||
                              status == 'QUEUED' ||
                              status == 'RETRY_WAIT')),
                  onTap: () => onFilters(value, taskType),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.adminFilterTaskType,
                    style: DesktopType.caption(skin.text3),
                  ),
                  const SizedBox(width: 8),
                  DesktopSelect<String>(
                    value: taskType,
                    variant: DesktopSelectVariant.small,
                    height: DesktopMetrics.searchBoxHeight,
                    options: [
                      for (final value in taskTypes)
                        DesktopSelectOption(
                          value: value,
                          label: value == 'ALL' ? l10n.adminAll : value,
                        ),
                    ],
                    onChanged: (value) => onFilters(status, value),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (page.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(DesktopIcons.search, size: 20, color: skin.text3),
                  const SizedBox(height: 8),
                  Text(
                    l10n.adminNoMatch,
                    style: DesktopType.caption(skin.text3),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < page.items.length; i++)
              _DesktopTaskRow(
                task: page.items[i],
                first: i == 0,
                onRetry: () => onRetry(page.items[i].id),
                onCancel: () => onCancel(page.items[i].id),
                onDetail: () => onDetail(page.items[i]),
              ),
          AdminPager(
            page: page.page,
            totalPages: page.totalPages,
            totalItems: page.totalElements,
            pageSize: page.size,
            summary: l10n.adminTotalTasks,
            onPageChanged: onPage,
          ),
        ] else ...[
          if (showTabs || embedded) const SizedBox(height: 12),
          if (dlq.isLoading && !dlq.hasValue)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: DesktopSkeletonRows(count: 4, avatar: false),
            )
          else if (dlq.hasError && !dlq.hasValue)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    describeUserFacingError(
                      dlq.error!,
                      l10n: l10n,
                    ).displayMessage,
                    style: DesktopType.caption(skin.bad),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  DesktopLink(label: l10n.coreRetry, onPressed: onRefresh),
                ],
              ),
            )
          else if (allDlqItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(DesktopIcons.check, size: 22, color: skin.ok),
                  const SizedBox(height: 8),
                  Text(
                    l10n.adminDlqEmptyHealthy,
                    style: DesktopType.caption(skin.text3),
                  ),
                ],
              ),
            )
          else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 280,
                child: DesktopTextField(
                  controller: searchController,
                  hint: l10n.adminDlqSearchHint,
                  prefixIcon: DesktopIcons.search,
                  height: DesktopMetrics.searchBoxHeight,
                  clearable: true,
                  onChanged: onSearch,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (dlqItems.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(DesktopIcons.search, size: 20, color: skin.text3),
                    const SizedBox(height: 8),
                    Text(
                      l10n.adminNoMatch,
                      style: DesktopType.caption(skin.text3),
                    ),
                  ],
                ),
              )
            else
              for (var i = 0; i < dlqItems.length; i++)
                _DesktopDlqRow(
                  task: dlqItems[i],
                  first: i == 0,
                  onRetry: () => onRetryDlq(dlqItems[i].id),
                  onDiscard: () => onDiscardDlq(dlqItems[i]),
                ),
          ],
        ],
      ],
    );
    if (embedded) return content;
    return AdminCard(
      title: l10n.adminBackgroundTasks,
      count: page.totalElements,
      subtitle: l10n.adminBackgroundTasksSubtitle,
      action: DesktopIconButton(
        icon: DesktopIcons.restore,
        tooltip: l10n.adminRefresh,
        onPressed: busy ? null : onRefresh,
      ),
      childGap: 14,
      child: content,
    );
  }
}

class _DesktopTaskRow extends StatelessWidget {
  const _DesktopTaskRow({
    required this.task,
    required this.first,
    required this.onRetry,
    required this.onCancel,
    required this.onDetail,
  });

  final AdminTaskRecord task;
  final bool first;
  final VoidCallback onRetry;
  final VoidCallback onCancel;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final status = task.status.toUpperCase();
    final statusLabel = switch (status) {
      'RUNNING' => l10n.adminTaskStatusRunning,
      'COMPLETED' => l10n.adminTaskFilterSucceeded,
      'FAILED' => l10n.adminFailedTasks,
      'CANCELLED' => l10n.filesStatusCancelled,
      'QUEUED' => l10n.adminQueued,
      'RETRY_WAIT' => l10n.adminTaskStatusRetryWait,
      'DLQ' => l10n.adminTaskStatusDlq,
      _ => status,
    };
    final tone =
        status == 'FAILED' || status == 'DLQ'
            ? skin.bad
            : status == 'COMPLETED'
            ? skin.ok
            : status == 'RUNNING'
            ? skin.accent
            : status == 'RETRY_WAIT'
            ? skin.warm
            : skin.text3;
    final meta = <String>[
      task.taskType,
      if (task.ownerLabel != null && task.ownerLabel!.isNotEmpty)
        '@${task.ownerLabel}',
      _shortDateTime(task.updatedAt),
    ].join(' · ');

    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap: onDetail,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                color: hovered ? skin.raise2 : null,
                border:
                    first ? null : Border(top: BorderSide(color: skin.line)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      status == 'COMPLETED'
                          ? DesktopIcons.check
                          : status == 'FAILED' || status == 'DLQ'
                          ? DesktopIcons.info
                          : status == 'RUNNING'
                          ? DesktopIcons.retry
                          : DesktopIcons.clock,
                      size: 15,
                      color: tone,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.description.isEmpty
                              ? task.taskType
                              : task.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.rowTitle(skin.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          task.errorSummary?.trim().isNotEmpty == true
                              ? _sanitizeAdminTaskError(
                                task.errorSummary!,
                                l10n,
                              )
                              : meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(
                            task.errorSummary?.trim().isNotEmpty == true
                                ? skin.bad
                                : skin.text3,
                          ),
                        ),
                        if (status == 'RUNNING') ...[
                          const SizedBox(height: 6),
                          _DesktopProgress(value: task.progress / 100),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _DesktopPill(label: statusLabel, tone: tone),
                  const SizedBox(width: 12),
                  Text(
                    _shortDateTime(task.updatedAt),
                    style: DesktopType.numeric(skin.text3),
                  ),
                  if (task.canRetry) ...[
                    const SizedBox(width: 10),
                    DesktopButton(
                      label: l10n.adminRetry,
                      variant: DesktopButtonVariant.ghost,
                      onPressed: onRetry,
                    ),
                  ],
                  if (task.canCancel) ...[
                    const SizedBox(width: 6),
                    DesktopButton(
                      label: l10n.adminTaskCancel,
                      variant: DesktopButtonVariant.ghost,
                      onPressed: onCancel,
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}

class _DesktopDlqRow extends StatelessWidget {
  const _DesktopDlqRow({
    required this.task,
    required this.first,
    required this.onRetry,
    required this.onDiscard,
  });

  final AdminDlqTask task;
  final bool first;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: hovered ? skin.raise2 : null,
              border: first ? null : Border(top: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: skin.bad.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(DesktopIcons.info, size: 15, color: skin.bad),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _adminTaskTypeLabel(task.taskType, context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${task.errorSummary?.trim().isNotEmpty == true ? _sanitizeAdminTaskError(task.errorSummary!, l10n) : l10n.errorOperationFailed} · ${_shortDateTime(task.updatedAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                DesktopButton(
                  label: l10n.adminRetry,
                  variant: DesktopButtonVariant.soft,
                  onPressed: onRetry,
                ),
                const SizedBox(width: 6),
                DesktopButton(
                  label: l10n.adminTaskDiscard,
                  variant: DesktopButtonVariant.ghost,
                  onPressed: onDiscard,
                ),
              ],
            ),
          ),
    );
  }
}

/// 过滤后端任务摘要里裸露的 Java/Dart 异常类名或 JSON 负载，避免管理台直接暴露技术实现。
String _sanitizeAdminTaskError(String raw, AppLocalizations l10n) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed.startsWith('{') ||
      trimmed.startsWith('[') ||
      RegExp(
        r'^(?:[\w.]+\.)?[A-Z][A-Za-z0-9]*(?:Exception|Error)\b',
      ).hasMatch(trimmed)) {
    return l10n.errorOperationFailed;
  }
  return userFacingErrorText(trimmed, l10n: l10n);
}

/// 死信队列标题本地化常见任务枚举，避免行首直接露出 `PHOTO_AI_ANALYSIS` 等裸代码。
String _adminTaskTypeLabel(String rawType, BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final type = rawType.trim().toUpperCase();
  return switch (type) {
    'PHOTO_AI_ANALYSIS' => l10n.taskTypePhotoAiAnalysis,
    'THUMBNAIL' => l10n.taskTypeThumbnail,
    'MEDIA_AUTO_IMPORT' => l10n.taskTypeMediaAutoImport,
    'FILE_SECURITY_SCAN' => l10n.taskTypeFileSecurityScan,
    'COMIC_PARSE' => l10n.taskTypeComicParse,
    'MUSIC_SCAN' => l10n.taskTypeMusicScan,
    'VIDEO_SCAN' => l10n.taskTypeVideoScan,
    'VIDEO_TRANSCODE' => l10n.taskTypeVideoTranscode,
    'BOOK_PARSE' => l10n.taskTypeBookParse,
    'STORAGE_RECALCULATE' => l10n.taskTypeStorageRecalculate,
    _ => rawType,
  };
}
