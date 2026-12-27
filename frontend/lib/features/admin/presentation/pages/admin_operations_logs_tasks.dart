part of 'admin_operations_pages.dart';

// 任务状态映射（_taskStatusLabel/_taskStatusTone）与任务详情弹窗
// （_TaskDetailDialog）拆分至 admin_operations_task_dialogs.dart。

class AdminTasksPage extends ConsumerStatefulWidget {
  const AdminTasksPage({
    this.initialTab = 0,
    this.initialStatus = 'ALL',
    this.hideDesktopTabSelector = false,
    this.embedded = false,
    this.onViewSelected,
    super.key,
  });

  final int initialTab;

  /// 初始状态筛选（`ALL` / `RUNNING` / `FAILED`…）。
  ///
  /// 运维区把 `?filter=running` 翻译成它，让「进行中任务」这类深链直接落位；
  /// 页内改选筛选只影响本地状态，不回写 URL。
  final String initialStatus;
  final bool hideDesktopTabSelector;
  final bool embedded;

  /// 桌面二级分段（0=任务，1=死信）写回 URL；独立页面不传，沿用本地状态。
  final ValueChanged<int>? onViewSelected;

  @override
  ConsumerState<AdminTasksPage> createState() => _AdminTasksPageState();
}

class _AdminTasksPageState extends ConsumerState<AdminTasksPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  Timer? _searchTimer;
  String _query = '';
  final TextEditingController _desktopSearchController =
      TextEditingController();
  late String _status;
  String _taskType = 'ALL';
  int _page = 0;
  int _pageSize = 10;

  /// 最近一次成功加载的任务页数据：翻页/筛选刷新期间沿用旧数据避免闪烁。
  AdminPage<AdminTaskRecord>? _lastTaskPage;
  AdminListSort _taskSort = const AdminListSort(
    columnKey: 'updatedAt',
    ascending: false,
  );
  final Set<String> _selectedTaskIds = <String>{};

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _query = ref.read(adminSearchProvider);
    _desktopSearchController.text = _query;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    ref.listenManual<String>(adminSearchProvider, (_, next) {
      _searchTimer?.cancel();
      _searchTimer = Timer(const Duration(milliseconds: 300), () {
        if (!mounted) return;
        setState(() {
          _query = next.trim();
          _desktopSearchController.value = TextEditingValue(
            text: _query,
            selection: TextSelection.collapsed(offset: _query.length),
          );
          _page = 0;
        });
      });
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _desktopSearchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminTasksPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tabController.index = widget.initialTab.clamp(0, 1);
    }
    if (oldWidget.initialStatus != widget.initialStatus) {
      setState(() {
        _status = widget.initialStatus;
        _page = 0;
        _selectedTaskIds.clear();
      });
    }
  }

  void _onDesktopSearchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _page = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = (
      page: _page,
      size: _pageSize,
      status: _status,
      taskType: _taskType,
      query: _query,
      sort: _taskSort.columnKey,
      dir: _taskSort.ascending ? 'asc' : 'desc',
    );
    final taskAsync = ref.watch(adminTaskPageProvider(query));
    final dlqAsync = ref.watch(adminDlqProvider);
    ref.listen<AsyncValue<AdminPage<AdminTaskRecord>>>(
      adminTaskPageProvider(query),
      (previous, next) {
        final value = next.value;
        if (value != null) {
          _lastTaskPage = value;
        }
      },
    );
    final page = taskAsync.value ?? _lastTaskPage;
    if (page == null) {
      if (taskAsync.hasError) {
        final l10n = AppLocalizations.of(context);
        final message = l10n.adminLoadFailed(
          describeUserFacingError(taskAsync.error!, l10n: l10n).displayMessage,
        );
        return DesktopShellScope.isHosted(context)
            ? DesktopErrorView(
              message: message,
              onRetry: () => ref.invalidate(adminTaskPageProvider(query)),
            )
            : AppErrorView(
              message: message,
              onRetry: () => ref.invalidate(adminTaskPageProvider(query)),
            );
      }
      return const Padding(
        padding: EdgeInsets.all(16),
        child: AdminListSkeleton(),
      );
    }
    final taskTypes = ref.watch(adminTaskTypeOptionsProvider(query));
    return _buildPage(
      context,
      page,
      dlqAsync,
      taskTypes: taskTypes,
      busy: taskAsync.isLoading,
    );
  }

  /// 调整每页条数：重置回第一页并清空批量选择。
  void _changePageSize(int size) {
    setState(() {
      _pageSize = size;
      _page = 0;
      _selectedTaskIds.clear();
    });
  }

  /// 批量重试选中的任务：工位确认弹窗后逐条执行，失败项跳过。
  Future<void> _batchRetry(AdminPage<AdminTaskRecord> page) async {
    final l10n = AppLocalizations.of(context);
    // 先按可重试状态收敛，再弹确认：确认框数量必须等于真正会提交的条数，
    // 全是不可重试项时不能向后端发送空数组。
    final ids = <String>[
      for (final item in page.items)
        if (item.canRetry && _selectedTaskIds.contains(item.id)) item.id,
    ];
    if (ids.isEmpty) {
      setState(_selectedTaskIds.clear);
      return;
    }
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminBatchConfirmTitle,
      message: l10n.adminBatchConfirmMessage('${ids.length}'),
      confirmLabel: l10n.coreConfirm,
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .batchRetryTasks(ids);
      if (!mounted) return;
      setState(() => _selectedTaskIds.clear());
      showOmniFeedback(
        context,
        l10n.adminBatchCompleted(result.successCount, result.failedIds.length),
        severity:
            result.failedIds.isEmpty
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.warning,
      );
    } on Object catch (error) {
      if (!mounted) return;
      // 透传后端的具体业务原因，笼统的"操作失败"无法区分该重试还是去改配置。
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 批量取消选中的任务：仅排队/等待重试态生效，失败项跳过。
  Future<void> _batchCancel(AdminPage<AdminTaskRecord> page) async {
    final l10n = AppLocalizations.of(context);
    final targets = <String>[
      for (final item in page.items)
        if (item.canCancel && _selectedTaskIds.contains(item.id)) item.id,
    ];
    if (targets.isEmpty) {
      setState(() => _selectedTaskIds.clear());
      return;
    }
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminBatchCancelTasks,
      message: l10n.adminBatchCancelConfirmMessage('${targets.length}'),
      confirmLabel: l10n.adminTaskCancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .batchCancelTasks(targets);
      if (!mounted) return;
      setState(() => _selectedTaskIds.clear());
      showOmniFeedback(
        context,
        l10n.adminBatchCompleted(result.successCount, result.failedIds.length),
        severity:
            result.failedIds.isEmpty
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.warning,
      );
    } on Object catch (error) {
      if (!mounted) return;
      // 透传后端的具体业务原因，笼统的"操作失败"无法区分该重试还是去改配置。
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Widget _buildPage(
    BuildContext context,
    AdminPage<AdminTaskRecord> page,
    AsyncValue<List<AdminDlqTask>> dlqAsync, {
    required List<String> taskTypes,
    required bool busy,
  }) {
    // 桌面统一壳：任务分区按样例画一张卡（分段页签 + 筛选 chips + 行 + 翻页），
    // 工位指标条与复选批量留给移动/平板形态。
    if (DesktopShellScope.isHosted(context)) {
      return _DesktopTasksPanel(
        page: page,
        dlq: dlqAsync,
        status: _status,
        taskType: _taskType,
        taskTypes: taskTypes,
        query: _query,
        searchController: _desktopSearchController,
        onSearch: _onDesktopSearchChanged,
        tabIndex: _tabController.index,
        showTabs: !widget.hideDesktopTabSelector,
        embedded: widget.embedded,
        busy: busy,
        onFilters:
            (status, taskType) => setState(() {
              _status = status;
              _taskType = taskType;
              _page = 0;
              _selectedTaskIds.clear();
            }),
        onTab: (index) {
          setState(() => _tabController.index = index);
          widget.onViewSelected?.call(index);
        },
        onPage:
            (next) => setState(() {
              _page = next;
              _selectedTaskIds.clear();
            }),
        onRefresh: () {
          ref.invalidate(adminTaskPageProvider);
          ref.invalidate(adminDlqProvider);
        },
        onExport: () => _exportTaskPage(page),
        onDiscardAllDlq: _discardAllDlq,
        onRetry: _retryTask,
        onCancel: _cancelTask,
        onDetail: _showTaskDetail,
        onRetryDlq: _retryDlq,
        onDiscardDlq: _discardDlqTask,
      );
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.adminColors;
    final running = page.items.where((item) => item.status == 'RUNNING').length;
    final queued = page.items.where((item) => item.status == 'QUEUED').length;
    final retryWait =
        page.items.where((item) => item.status == 'RETRY_WAIT').length;
    final failedStatus =
        page.items.where((item) => item.status == 'FAILED').length;
    final dlqOnPage = page.items.where((item) => item.status == 'DLQ').length;
    final dlqCount = dlqAsync.asData?.value.length ?? 0;
    final useExpanded =
        !ResponsiveBreakpoints.isCompact(MediaQuery.sizeOf(context).width) &&
        MediaQuery.sizeOf(context).height >= 620;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminPageHeader(
          title: l10n.adminBackgroundTasks,
          subtitle: l10n.adminBackgroundTasksSubtitle,
          trailing: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminStatusPill(
                label: '${l10n.adminTotalTasks} ${page.totalElements}',
              ),
              IconButton.filledTonal(
                tooltip: l10n.adminRefresh,
                onPressed: () => ref.invalidate(adminTaskPageProvider),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            _TaskFilter(
              label: l10n.adminFilterStatus,
              value: _status,
              options: const [
                'ALL',
                'QUEUED',
                'RETRY_WAIT',
                'RUNNING',
                'COMPLETED',
                'FAILED',
                'CANCELLED',
                'DLQ',
                'DISCARDED',
              ],
              optionLabel: (value) => value == 'ALL' ? l10n.adminAll : value,
              onChanged:
                  (value) => setState(() {
                    _status = value;
                    _page = 0;
                    _selectedTaskIds.clear();
                  }),
            ),
            _TaskFilter(
              label: l10n.adminFilterTaskType,
              value: _taskType,
              options: taskTypes,
              optionLabel: (value) => value == 'ALL' ? l10n.adminAll : value,
              onChanged:
                  (value) => setState(() {
                    _taskType = value;
                    _page = 0;
                    _selectedTaskIds.clear();
                  }),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _TaskMetrics(
          running: running,
          queued: queued,
          retryWait: retryWait,
          failedStatus: failedStatus,
          dlqOnPage: dlqOnPage,
          dlqCount: dlqCount,
        ),
        const SizedBox(height: 20),
        TabBar(
          controller: _tabController,
          labelColor: colors.primary,
          unselectedLabelColor: colors.onSurfaceVariant,
          indicatorColor: colors.primary,
          tabs: [Tab(text: l10n.adminTaskList), Tab(text: l10n.adminDlq)],
        ),
        const SizedBox(height: 12),
        _buildTabView(
          _TaskListTab(
            page: page,
            onPageChanged:
                (value) => setState(() {
                  _page = value;
                  _selectedTaskIds.clear();
                }),
            onRetry: _retryTask,
            onCancel: _cancelTask,
            onDetail: _showTaskDetail,
            pageSize: _pageSize,
            onRowsPerPageChanged: _changePageSize,
            busy: busy,
            sort: _taskSort,
            onSort: (key, ascending) {
              setState(() {
                _taskSort = AdminListSort(columnKey: key, ascending: ascending);
                _page = 0;
                _selectedTaskIds.clear();
              });
            },
            selectedIndexes: <int>{
              for (var i = 0; i < page.items.length; i++)
                if (_selectedTaskIds.contains(page.items[i].id)) i,
            },
            onRowCheck: (index, value) {
              if (index < 0 || index >= page.items.length) {
                return;
              }
              final id = page.items[index].id;
              setState(() {
                value ? _selectedTaskIds.add(id) : _selectedTaskIds.remove(id);
              });
            },
            onCheckAll: (value) {
              setState(() {
                _selectedTaskIds.clear();
                if (value) {
                  for (final item in page.items) {
                    if (item.canRetry || item.canCancel) {
                      _selectedTaskIds.add(item.id);
                    }
                  }
                }
              });
            },
            onBatchRetry: () => _batchRetry(page),
            onBatchCancel: () => _batchCancel(page),
            onClearSelection: () => setState(() => _selectedTaskIds.clear()),
          ),
          _DlqTab(
            query: _query,
            state: dlqAsync,
            onRetry: _retryDlq,
            onDiscard: _discardDlqTask,
          ),
          useExpanded: useExpanded,
        ),
      ],
    );
    return useExpanded ? content : SingleChildScrollView(child: content);
  }

  Future<void> _exportTaskPage(AdminPage<AdminTaskRecord> page) async {
    final l10n = AppLocalizations.of(context);
    try {
      final path = await saveAdminCsvToDisk(
        suggestedName: 'omninest-tasks.csv',
        csv: adminCsvDocument(
          header: const [
            'id',
            'type',
            'description',
            'status',
            'owner',
            'created_at',
            'updated_at',
            'error',
          ],
          rows: [
            for (final task in page.items)
              [
                task.id,
                task.taskType,
                task.description,
                task.status,
                task.ownerLabel ?? '',
                task.createdAt,
                task.updatedAt,
                task.errorSummary ?? '',
              ],
          ],
        ),
      );
      if (!mounted || path == null) return;
      showOmniFeedback(
        context,
        l10n.adminCsvExported,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _discardAllDlq() async {
    final l10n = AppLocalizations.of(context);
    final tasks = ref.read(adminDlqProvider).asData?.value ?? const [];
    final ids = tasks.map((task) => task.id).toList(growable: false);
    if (ids.isEmpty) return;
    final confirmed = await showDesktopOrWorkstationConfirm(
      context,
      title: l10n.adminDlqDiscardAll,
      message: l10n.adminBatchDiscardConfirmMessage('${ids.length}'),
      confirmLabel: l10n.adminDlqDiscardAll,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .batchDiscardDlq(ids);
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminBatchCompleted(result.successCount, result.failedIds.length),
        severity:
            result.failedIds.isEmpty
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.warning,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Widget _buildTabView(Widget tasks, Widget dlq, {required bool useExpanded}) {
    final tabView = TabBarView(
      controller: _tabController,
      children: [tasks, dlq],
    );
    return useExpanded
        ? Expanded(child: tabView)
        : SizedBox(height: 520, child: tabView);
  }

  /// 打开任务详情弹窗。
  Future<void> _showTaskDetail(AdminTaskRecord item) async {
    if (!mounted) return;
    await showResponsiveDialog<void>(
      context: context,
      builder: (dialogContext) => _TaskDetailDialog(item: item),
    );
  }

  void _retryTask(String taskId) {
    unawaited(_retryTaskAsync(taskId));
  }

  Future<void> _retryTaskAsync(String taskId) async {
    try {
      await ref.read(adminOperationsActionsProvider).retryTask(taskId);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 取消排队/等待重试的任务：确认后调用 cancelTask。
  Future<void> _cancelTask(String taskId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopOrWorkstationConfirm(
      context,
      title: l10n.adminTaskCancelConfirmTitle,
      message: l10n.adminTaskCancelConfirmMessage,
      confirmLabel: l10n.adminTaskCancel,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(adminOperationsActionsProvider).cancelTask(taskId);
    } on Object catch (error) {
      if (!mounted) return;
      // 透传后端的具体业务原因，笼统的"操作失败"无法区分该重试还是去改配置。
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 重试死信任务。
  Future<void> _retryDlq(String taskId) async {
    try {
      await ref.read(adminOperationsActionsProvider).retryDlq(taskId);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        describeUserFacingError(
          error,
          l10n: AppLocalizations.of(context),
        ).displayMessage,
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 丢弃死信任务：键入任务 ID 前 8 位短码的破坏性确认。
  Future<void> _discardDlqTask(AdminDlqTask item) async {
    final l10n = AppLocalizations.of(context);
    final phrase = item.id.length >= 8 ? item.id.substring(0, 8) : item.id;
    final confirmed = await showDesktopOrWorkstationDestructiveConfirm(
      context,
      title: l10n.adminTaskDiscardTitle,
      message: l10n.adminTaskDiscardMessage,
      confirmPhrase: phrase,
      confirmLabel: l10n.adminTaskDiscard,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(adminOperationsActionsProvider).discardDlqTask(item.id);
    } on Object catch (error) {
      if (!mounted) return;
      // 透传后端的具体业务原因，笼统的"操作失败"无法区分该重试还是去改配置。
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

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

/// 任务队列页配套弹窗与状态映射：从 admin_operations_logs_tasks.dart
/// 拆出，控制单文件规模（>800 行规划拆分）。
/// 任务状态语义色：DISCARDED 为中性终态，与排队/取消一致不可重试。
AdminTagTone _taskStatusTone(String status) => switch (status) {
  'COMPLETED' => AdminTagTone.success,
  'RUNNING' => AdminTagTone.info,
  'FAILED' || 'DLQ' => AdminTagTone.error,
  'RETRY_WAIT' => AdminTagTone.warning,
  _ => AdminTagTone.neutral,
};

/// 任务状态本地化标签；未知枚举回退原始值。
String _taskStatusLabel(AppLocalizations l10n, String status) =>
    switch (status) {
      'RUNNING' => l10n.adminTaskStatusRunning,
      'COMPLETED' => l10n.adminTaskStatusCompleted,
      'DLQ' => l10n.adminTaskStatusDlq,
      'FAILED' => l10n.statusScanFailed,
      'CANCELLED' => l10n.statusScanCancelled,
      'QUEUED' => l10n.statusScanQueued,
      'RETRY_WAIT' => l10n.adminTaskStatusRetryWait,
      'DISCARDED' => l10n.adminTaskStatusDiscarded,
      _ => status,
    };

/// 任务详情弹窗：处理器、队列、状态、重试轮次与错误摘要。
class _TaskDetailDialog extends StatelessWidget {
  const _TaskDetailDialog({required this.item});

  final AdminTaskRecord item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.maybeOf(context);
    final errorSummary = item.errorSummary ?? '';
    final shortId = item.id.length >= 8 ? item.id.substring(0, 8) : item.id;
    if (skin != null) {
      final statusColor = switch (_taskStatusTone(item.status)) {
        AdminTagTone.success => skin.ok,
        AdminTagTone.info => skin.accent,
        AdminTagTone.error => skin.bad,
        AdminTagTone.warning => skin.warn,
        AdminTagTone.neutral => skin.text3,
      };
      return DesktopDialog(
        title: l10n.adminTaskDetailTitle,
        eyebrow: shortId,
        width: 620,
        actions: [
          DesktopButton(
            label: l10n.coreClose,
            variant: DesktopButtonVariant.soft,
            onPressed: () => closeDesktopModal(context),
          ),
        ],
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailKeyValueRow(
              label: l10n.adminTaskFieldHandler,
              value: item.taskType,
              mono: true,
            ),
            _DetailKeyValueRow(
              label: l10n.adminTaskFieldQueue,
              value: item.routingKey ?? '-',
              mono: true,
            ),
            _DetailKeyValueRow(
              label: l10n.adminTaskExecutionStatus,
              child: DesktopChip(
                _taskStatusLabel(l10n, item.status),
                tone: statusColor,
              ),
            ),
            _DetailKeyValueRow(
              label: l10n.adminTaskFieldRetryCount,
              value: '${item.retryCount} / 3',
              mono: true,
            ),
            _DetailKeyValueRow(
              label: l10n.adminTaskUpdatedAt,
              value: item.updatedAt,
              mono: true,
            ),
            if (errorSummary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                l10n.adminTaskErrorSummary.toUpperCase(),
                style: DesktopType.eyebrow(skin.text3),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: skin.bad.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                  border: Border.all(color: skin.bad.withValues(alpha: 0.38)),
                ),
                child: SelectableText(
                  errorSummary,
                  style: DesktopType.mono(skin.text),
                ),
              ),
            ],
          ],
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return WorkstationDialogFrame(
      title: l10n.adminTaskDetailTitle,
      headerLabel: shortId,
      width: 620,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailKeyValueRow(
            label: l10n.adminTaskFieldHandler,
            value: item.taskType,
            mono: true,
          ),
          _DetailKeyValueRow(
            label: l10n.adminTaskFieldQueue,
            value: item.routingKey ?? '-',
            mono: true,
          ),
          _DetailKeyValueRow(
            label: l10n.adminTaskExecutionStatus,
            child: AdminStatusTag(
              label: _taskStatusLabel(l10n, item.status),
              tone: _taskStatusTone(item.status),
            ),
          ),
          _DetailKeyValueRow(
            label: l10n.adminTaskFieldRetryCount,
            value: '${item.retryCount} / 3',
            mono: true,
          ),
          _DetailKeyValueRow(
            label: l10n.adminTaskUpdatedAt,
            value: item.updatedAt,
            mono: true,
          ),
          if (errorSummary.isNotEmpty) ...[
            const SizedBox(height: 6),
            WorkstationDialogSectionLabel(l10n.adminTaskErrorSummary),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.08),
                border: Border.all(color: scheme.error.withValues(alpha: 0.45)),
              ),
              child: Text(
                errorSummary,
                style: TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.bodySmall,
                  height: 16 / 12,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.coreClose),
        ),
      ],
    );
  }
}

class _TaskFilter extends StatelessWidget {
  const _TaskFilter({
    required this.label,
    required this.value,
    required this.options,
    required this.optionLabel,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final String Function(String) optionLabel;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppDropdown<String>(
      width: AppControlTokens.filterFieldWidth,
      value: value,
      dense: true,
      label: label,
      items: [
        for (final option in options)
          AppDropdownItem(value: option, label: optionLabel(option)),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

class _DlqTab extends ConsumerStatefulWidget {
  const _DlqTab({
    required this.query,
    required this.state,
    required this.onRetry,
    required this.onDiscard,
  });

  final String query;
  final AsyncValue<List<AdminDlqTask>> state;

  /// 重试死信任务。
  final void Function(String taskId) onRetry;

  /// 丢弃死信任务（破坏性确认）。
  final void Function(AdminDlqTask item) onDiscard;

  @override
  ConsumerState<_DlqTab> createState() => _DlqTabState();
}

class _DlqTabState extends ConsumerState<_DlqTab> {
  /// 勾选按业务 ID 保存：列表刷新或单行操作导致下标平移时，勾选仍跟着原来的任务。
  final Set<String> _selectedIds = <String>{};

  int _page = 0;
  int _pageSize = 50;

  @override
  void didUpdateWidget(_DlqTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _page = 0;
      if (_selectedIds.isNotEmpty) {
        setState(_selectedIds.clear);
      }
    }
  }

  /// 当前过滤结果中仍可见的勾选：数据刷新移除的行自动退出勾选。
  Set<String> _visibleSelection(List<AdminDlqTask> filtered) {
    final visibleIds = filtered.map((item) => item.id).toSet();
    return _selectedIds.where(visibleIds.contains).toSet();
  }

  /// 批量重试勾选的死信：确认后逐条执行，失败项跳过。
  Future<void> _batchRetry(List<AdminDlqTask> filtered) async {
    final l10n = AppLocalizations.of(context);
    final ids = _visibleSelection(filtered).toList();
    if (ids.isEmpty) {
      return;
    }
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminBatchRetryTasks,
      message: l10n.adminBatchConfirmMessage('${ids.length}'),
      confirmLabel: l10n.coreConfirm,
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .batchRetryDlq(ids);
      if (!mounted) return;
      setState(_selectedIds.clear);
      showOmniFeedback(
        context,
        l10n.adminBatchCompleted(result.successCount, result.failedIds.length),
        severity:
            result.failedIds.isEmpty
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.warning,
      );
    } on Object catch (error) {
      if (!mounted) return;
      // 透传后端的具体业务原因，笼统的"操作失败"无法区分该重试还是去改配置。
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 批量丢弃勾选的死信（破坏性，终态不可重试）：数量确认兜底，
  /// 单行丢弃的短码口令在批量场景不可行，文案明确不可恢复。
  Future<void> _batchDiscard(List<AdminDlqTask> filtered) async {
    final l10n = AppLocalizations.of(context);
    final ids = _visibleSelection(filtered).toList();
    if (ids.isEmpty) {
      return;
    }
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminTaskDiscard,
      message: l10n.adminBatchDiscardConfirmMessage('${ids.length}'),
      confirmLabel: l10n.adminTaskDiscard,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .batchDiscardDlq(ids);
      if (!mounted) return;
      setState(_selectedIds.clear);
      showOmniFeedback(
        context,
        l10n.adminBatchCompleted(result.successCount, result.failedIds.length),
        severity:
            result.failedIds.isEmpty
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.warning,
      );
    } on Object catch (error) {
      if (!mounted) return;
      // 透传后端的具体业务原因，笼统的"操作失败"无法区分该重试还是去改配置。
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return widget.state.when(
      loading:
          () => const Padding(
            padding: EdgeInsets.all(16),
            child: AdminListSkeleton(),
          ),
      error:
          (error, _) => Center(
            child: Text(
              l10n.adminLoadFailed(
                describeUserFacingError(error, l10n: l10n).displayMessage,
              ),
            ),
          ),
      data: (items) {
        final filtered =
            widget.query.isEmpty
                ? items
                : items.where((item) {
                  return item.taskType.toLowerCase().contains(
                        widget.query.toLowerCase(),
                      ) ||
                      (item.errorSummary?.toLowerCase().contains(
                            widget.query.toLowerCase(),
                          ) ??
                          false);
                }).toList();
        final visibleSelection = _visibleSelection(filtered);
        // 前端分页：死信可能积累数百条，一次性构建全部表格行会拖慢整帧。
        final pageCount = (filtered.length / _pageSize).ceil().clamp(
          1,
          1 << 30,
        );
        final safePage = _page.clamp(0, pageCount - 1);
        final pageItems =
            filtered.skip(safePage * _pageSize).take(_pageSize).toList();
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: AdminTableSection(
            title: l10n.adminDlq,
            subtitle: l10n.adminDlqSubtitle,
            children: [
              if (visibleSelection.isNotEmpty) ...[
                _AdminBatchBar(
                  count: visibleSelection.length,
                  actionLabel: l10n.adminBatchRetryTasks,
                  actionIcon: Icons.replay_rounded,
                  onAction: () => _batchRetry(filtered),
                  secondaryActionLabel: l10n.adminTaskDiscard,
                  secondaryActionIcon: Icons.delete_outline_rounded,
                  onSecondaryAction: () => _batchDiscard(filtered),
                  onClear: () => setState(_selectedIds.clear),
                ),
                const SizedBox(height: 8),
              ],
              AdminDataTable(
                showCheckboxes: true,
                indexBase: safePage * _pageSize,
                isChecked:
                    (index) =>
                        index >= 0 &&
                        index < pageItems.length &&
                        _selectedIds.contains(pageItems[index].id),
                onRowCheck: (index, value) {
                  if (index < 0 || index >= pageItems.length) {
                    return;
                  }
                  final id = pageItems[index].id;
                  setState(() {
                    value ? _selectedIds.add(id) : _selectedIds.remove(id);
                  });
                },
                onCheckAll: (value) {
                  setState(() {
                    _selectedIds.clear();
                    if (value) {
                      _selectedIds.addAll(filtered.map((item) => item.id));
                    }
                  });
                },
                allChecked:
                    filtered.isNotEmpty &&
                    _selectedIds.containsAll(filtered.map((item) => item.id)),
                someChecked:
                    visibleSelection.isNotEmpty &&
                    visibleSelection.length < filtered.length,
                showIndex: true,
                minTableWidth: 980,
                // 两个 48px 图标按钮需 2×48 加余量，默认 168 偏宽。
                actionColumnWidth: 112,
                rowCount: pageItems.length,
                emptyState: AdminListEmptyState(
                  // 无死信属健康态，与“筛选无匹配”区分，避免误读为异常。
                  message:
                      widget.query.isEmpty
                          ? l10n.adminDlqEmptyHealthy
                          : l10n.adminNoMatch,
                ),
                columns: [
                  AdminListColumn(
                    key: 'id',
                    label: l10n.adminTaskIdColumn,
                    minWidth: 120,
                  ),
                  AdminListColumn(
                    key: 'taskType',
                    label: l10n.adminFilterTaskType,
                  ),
                  AdminListColumn(
                    key: 'status',
                    label: l10n.adminTaskExecutionStatus,
                    minWidth: 92,
                  ),
                  AdminListColumn(
                    key: 'progress',
                    label: l10n.adminProgress,
                    minWidth: 76,
                  ),
                  AdminListColumn(
                    key: 'error',
                    label: l10n.adminTaskErrorSummary,
                    flex: 3,
                  ),
                  AdminListColumn(
                    key: 'updatedAt',
                    label: l10n.adminTaskUpdatedAt,
                    minWidth: 150,
                  ),
                ],
                rowCellsBuilder: (context, index) {
                  final item = pageItems[index];
                  // 丢弃确认以任务 ID 前 8 位短码为口令，列表同步展示短码，
                  // 悬停可见完整 ID 便于日志检索。
                  final shortId =
                      item.id.length >= 8 ? item.id.substring(0, 8) : item.id;
                  return [
                    AdminCellText(
                      shortId,
                      tooltipMessage: item.id,
                      style: const TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                      ),
                    ),
                    AdminCellText(
                      item.taskType,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    AdminStatusTag(
                      label: item.status,
                      tone: AdminTagTone.error,
                    ),
                    Text(
                      '${item.progress}%',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    // 错误摘要被截断时悬停展示全文并附带堆栈摘要；
                    // 富文案交给 AdminCellText 统一挂载，避免嵌套双 Tooltip。
                    AdminCellText(
                      item.errorSummary ?? l10n.adminNoErrorSummary,
                      style: Theme.of(context).textTheme.bodySmall,
                      tooltipMessage:
                          (item.errorSummary ?? l10n.adminNoErrorSummary) +
                          ((item.stackSummary == null ||
                                  item.stackSummary!.isEmpty)
                              ? ''
                              : '\n\n${item.stackSummary}'),
                    ),
                    AdminCellText(
                      item.updatedAt,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ];
                },
                actionsBuilder: (context, index) {
                  final item = pageItems[index];
                  return [
                    AdminRowIconAction(
                      tooltip: l10n.adminRetry,
                      icon: Icons.replay_outlined,
                      onTap: () => widget.onRetry(item.id),
                    ),
                    AdminRowIconAction(
                      tooltip: l10n.adminTaskDiscard,
                      icon: Icons.delete_outline,
                      color: context.adminColors.error,
                      onTap: () => widget.onDiscard(item),
                    ),
                  ];
                },
              ),
              if (filtered.length > _pageSize) ...[
                const SizedBox(height: 12),
                WorkstationPaginationBar(
                  currentPage: safePage,
                  totalPages: pageCount,
                  totalElements: filtered.length,
                  rowsPerPage: _pageSize,
                  onPageChanged: (next) => setState(() => _page = next),
                  onRowsPerPageChanged:
                      (next) => setState(() {
                        _pageSize = next;
                        _page = 0;
                      }),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
