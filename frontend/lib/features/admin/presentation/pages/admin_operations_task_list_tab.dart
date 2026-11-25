part of 'admin_operations_pages.dart';

/// 任务列表页签：桌面表格 + 行内重试/取消。
///
/// 任务页本身还有筛选、批量条与死信页签，拆开后两头都留在行数棘轮下限内。

class _TaskListTab extends StatelessWidget {
  const _TaskListTab({
    required this.page,
    required this.onPageChanged,
    required this.onRetry,
    required this.onCancel,
    required this.onDetail,
    required this.pageSize,
    required this.onRowsPerPageChanged,
    required this.busy,
    required this.sort,
    required this.onSort,
    required this.selectedIndexes,
    required this.onRowCheck,
    required this.onCheckAll,
    required this.onBatchRetry,
    required this.onBatchCancel,
    required this.onClearSelection,
  });

  final AdminPage<AdminTaskRecord> page;
  final ValueChanged<int> onPageChanged;
  final void Function(String taskId) onRetry;

  /// 取消排队/等待重试任务。
  final void Function(String taskId) onCancel;

  /// 打开任务详情弹窗。
  final ValueChanged<AdminTaskRecord> onDetail;
  final int pageSize;
  final ValueChanged<int> onRowsPerPageChanged;
  final bool busy;
  final AdminListSort sort;
  final void Function(String columnKey, bool ascending) onSort;
  final Set<int> selectedIndexes;
  final void Function(int index, bool value) onRowCheck;
  final void Function(bool value) onCheckAll;
  final VoidCallback onBatchRetry;
  final VoidCallback onBatchCancel;
  final VoidCallback onClearSelection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 可勾选 = 可重试或可取消：勾选同时服务批量重试与批量取消两个动作。
    final selectableCount =
        page.items.where((item) => item.canRetry || item.canCancel).length;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: AdminTableSection(
        title: l10n.adminTaskList,
        subtitle: l10n.adminTaskListSubtitle,
        children: [
          if (selectedIndexes.isNotEmpty) ...[
            _AdminBatchBar(
              count: selectedIndexes.length,
              actionLabel: l10n.adminBatchRetryTasks,
              actionIcon: Icons.replay_rounded,
              onAction: onBatchRetry,
              secondaryActionLabel: l10n.adminBatchCancelTasks,
              secondaryActionIcon: Icons.close_rounded,
              onSecondaryAction: onBatchCancel,
              onClear: onClearSelection,
            ),
            const SizedBox(height: 8),
          ],
          if (page.items.isEmpty)
            AdminListEmptyState(message: l10n.adminNoBackgroundTasks)
          else
            AdminDataTable(
              showCheckboxes: true,
              isChecked: (index) => selectedIndexes.contains(index),
              isCheckDisabled:
                  (index) =>
                      !page.items[index].canRetry &&
                      !page.items[index].canCancel,
              onRowCheck: onRowCheck,
              onCheckAll: onCheckAll,
              allChecked:
                  selectableCount > 0 &&
                  selectedIndexes.length == selectableCount,
              someChecked:
                  selectedIndexes.isNotEmpty &&
                  selectedIndexes.length < selectableCount,
              showIndex: true,
              indexBase: page.page * pageSize,
              minTableWidth: 1480,
              columns: [
                AdminListColumn(
                  key: 'taskType',
                  label: l10n.adminFilterTaskType,
                  minWidth: 128,
                  sortable: true,
                ),
                AdminListColumn(key: 'description', label: l10n.adminTaskName),
                AdminListColumn(key: 'owner', label: l10n.adminTaskOwner),
                AdminListColumn(
                  key: 'progress',
                  label: l10n.adminProgress,
                  minWidth: 130,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'status',
                  label: l10n.adminTaskExecutionStatus,
                  minWidth: 100,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'retryCount',
                  label: l10n.adminTaskRetryCount,
                  minWidth: 88,
                  numeric: true,
                ),
                AdminListColumn(
                  key: 'error',
                  label: l10n.adminTaskErrorSummary,
                ),
                AdminListColumn(
                  key: 'createdAt',
                  label: l10n.adminTaskCreatedAt,
                  minWidth: 150,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'updatedAt',
                  label: l10n.adminTaskUpdatedAt,
                  minWidth: 150,
                  sortable: true,
                ),
              ],
              sort: sort,
              onSort: onSort,
              rowCount: page.items.length,
              emptyState: AdminListEmptyState(
                message: l10n.adminNoBackgroundTasks,
              ),
              rowCellsBuilder: (context, index) {
                final item = page.items[index];
                return [
                  AdminCellText(item.taskType),
                  AdminCellText(
                    item.description.isEmpty ? item.id : item.description,
                  ),
                  AdminCellText(
                    item.ownerLabel?.isNotEmpty == true
                        ? item.ownerLabel!
                        : '-',
                  ),
                  // 直角 1px 细槽进度：与用户页配额槽同一形态，去除圆角残留。
                  SizedBox(
                    width: 110,
                    child: Row(
                      children: [
                        Expanded(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(context).colorScheme.outlineVariant,
                            ),
                            child: FractionallySizedBox(
                              widthFactor: (item.progress / 100).clamp(
                                0.0,
                                1.0,
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                child: const SizedBox(height: 3),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${item.progress}%',
                          style: TextStyle(
                            fontFamily: AppTypography.monoFamily,
                            fontFamilyFallback:
                                AppTypography.monoFamilyFallback,
                            fontSize: AppTypography.labelSmall,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AdminStatusTag(
                    label: _taskStatusLabel(l10n, item.status),
                    tone: _taskStatusTone(item.status),
                  ),
                  // 重试轮次：mono 短码 x/3（任务默认最多重试 3 次）。
                  Text(
                    '${item.retryCount}/3',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTypography.monoFamily,
                      fontFamilyFallback: AppTypography.monoFamilyFallback,
                      fontSize: AppTypography.labelSmall,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  AdminCellText(
                    item.errorSummary ?? '-',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    item.createdAt,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    item.updatedAt,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ];
              },
              actionsBuilder: (context, index) {
                final item = page.items[index];
                return [
                  AdminRowIconAction(
                    tooltip: l10n.adminTaskDetailTitle,
                    icon: Icons.info_outlined,
                    onTap: () => onDetail(item),
                  ),
                  if (item.canRetry)
                    AdminRowIconAction(
                      tooltip: l10n.adminRetry,
                      icon: Icons.replay_outlined,
                      onTap: () => onRetry(item.id),
                    ),
                  if (item.canCancel)
                    AdminRowIconAction(
                      tooltip: l10n.adminTaskCancel,
                      icon: Icons.block_outlined,
                      color: context.adminColors.error,
                      onTap: () => onCancel(item.id),
                    ),
                ];
              },
            ),
          const SizedBox(height: 12),
          WorkstationPaginationBar(
            currentPage: page.page,
            totalPages: page.totalPages,
            totalElements: page.totalElements,
            rowsPerPage: pageSize,
            onRowsPerPageChanged: onRowsPerPageChanged,
            busy: busy,
            onPageChanged: onPageChanged,
          ),
        ],
      ),
    );
  }
}
