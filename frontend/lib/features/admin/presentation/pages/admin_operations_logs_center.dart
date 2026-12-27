/// 日志中心：操作审计与登录审计列表。
part of 'admin_operations_pages.dart';

class AdminLogsPage extends ConsumerStatefulWidget {
  const AdminLogsPage({
    this.initialTab = 0,
    this.hideDesktopTabSelector = false,
    this.embedded = false,
    this.onViewSelected,
    super.key,
  });

  /// 0=操作审计，1=登录记录，2=分享链接，3=系统日志（仅托管桌面）。
  final int initialTab;
  final bool hideDesktopTabSelector;
  final bool embedded;

  /// 桌面二级分段切换回调：托管态由运维 Hub 传入，把点击写回 URL。
  final ValueChanged<int>? onViewSelected;

  @override
  ConsumerState<AdminLogsPage> createState() => _AdminLogsPageState();
}

class _AdminLogsPageState extends ConsumerState<AdminLogsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  late int _desktopTab;
  Timer? _searchTimer;
  String _query = '';
  final TextEditingController _desktopSearchController =
      TextEditingController();
  String _auditAction = 'ALL';
  String _loginResult = 'ALL';
  int _auditPage = 0;
  int _loginPage = 0;
  int _pageSize = 10;

  /// 最近一次成功加载的审计/登录页数据：刷新期间沿用旧数据避免闪烁。
  AdminPage<AdminAuditLog>? _lastAuditPage;
  AdminPage<AdminLoginAuditItem>? _lastLoginPage;

  /// 隐藏 Tab 沿用的查询键：搜索/页大小变化只作用于当前 Tab，徽章计数保留快照。
  AdminLogPageQuery? _lastActiveAuditQuery;
  AdminLoginAuditPageQuery? _lastActiveLoginQuery;
  AdminListSort _auditSort = const AdminListSort(
    columnKey: 'createdAt',
    ascending: false,
  );
  AdminListSort _loginSort = const AdminListSort(
    columnKey: 'createdAt',
    ascending: false,
  );
  int _retentionDays = 30;

  @override
  void initState() {
    super.initState();
    _query = ref.read(adminSearchProvider);
    _desktopSearchController.text = _query;
    _desktopTab = widget.initialTab.clamp(0, 3);
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    )..addListener(_handleTabChanged);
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
          _auditPage = 0;
          _loginPage = 0;
        });
      });
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _desktopSearchController.dispose();
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminLogsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tabController.index = widget.initialTab.clamp(0, 1);
      _desktopTab = widget.initialTab.clamp(0, 3);
    }
  }

  void _onDesktopSearchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _auditPage = 0;
        _loginPage = 0;
      });
    });
  }

  void _handleTabChanged() {
    if (!_tabController.indexIsChanging && mounted) {
      setState(() {
        // 离开的 Tab 留下当时的查询键：隐藏期间不重发整页请求，徽章保留快照。
        if (_tabController.index == 0) {
          _lastActiveLoginQuery = _buildLoginQuery();
        } else {
          _lastActiveAuditQuery = _buildAuditQuery();
        }
      });
    }
  }

  AdminLogPageQuery _buildAuditQuery() {
    return (
      page: _auditPage,
      size: _pageSize,
      action: _auditAction,
      query: _query,
      sort: _auditSort.columnKey,
      dir: _auditSort.ascending ? 'asc' : 'desc',
    );
  }

  AdminLoginAuditPageQuery _buildLoginQuery() {
    return (
      page: _loginPage,
      size: _pageSize,
      result: _loginResult,
      platform: 'ALL',
      query: _query,
      sort: _loginSort.columnKey,
      dir: _loginSort.ascending ? 'asc' : 'desc',
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = DesktopShellScope.isHosted(context);
    final auditQuery = _buildAuditQuery();
    final loginQuery = _buildLoginQuery();
    final auditActive = desktop ? _desktopTab == 0 : _tabController.index == 0;
    final auditKey =
        auditActive ? auditQuery : (_lastActiveAuditQuery ?? auditQuery);
    final loginKey =
        auditActive ? (_lastActiveLoginQuery ?? loginQuery) : loginQuery;
    final auditAsync = ref.watch(adminLogPageProvider(auditKey));
    final loginAsync = ref.watch(adminLoginAuditPageProvider(loginKey));
    if (auditAsync.hasValue) {
      _lastAuditPage = auditAsync.value;
    }
    if (loginAsync.hasValue) {
      _lastLoginPage = loginAsync.value;
    }
    final auditPage = auditAsync.value ?? _lastAuditPage;
    final loginPage = loginAsync.value ?? _lastLoginPage;
    // 动作选项覆盖库内全部动作：只聚合当前页会让筛选后的动作永远选不到。
    final actionOptions = ref.watch(adminAuditActionOptionsProvider(auditKey));
    final currentOptions = <String>['ALL', ...actionOptions];
    final auditError =
        auditAsync.hasError && auditPage == null
            ? describeUserFacingError(
              auditAsync.error!,
              l10n: AppLocalizations.of(context),
            ).displayMessage
            : null;
    final loginError =
        loginAsync.hasError && loginPage == null
            ? describeUserFacingError(
              loginAsync.error!,
              l10n: AppLocalizations.of(context),
            ).displayMessage
            : null;

    // 桌面统一壳：日志分区按样例画一张卡（分段页签 + 筛选 chips + 行 + 翻页）。
    if (DesktopShellScope.isHosted(context)) {
      final canViewShares = _canViewShareLinks(ref);
      return _DesktopLogsPanel(
        auditPage: auditPage,
        loginPage: loginPage,
        tabIndex: _desktopTab == 2 && !canViewShares ? 0 : _desktopTab,
        canViewShares: canViewShares,
        showTabs: !widget.hideDesktopTabSelector,
        embedded: widget.embedded,
        searchController: _desktopSearchController,
        onSearch: _onDesktopSearchChanged,
        auditFilter: _auditAction,
        loginFilter: _loginResult,
        filterOptions: currentOptions,
        auditError: auditError,
        loginError: loginError,
        onTab: (index) {
          setState(() {
            _desktopTab = index;
            // 同步底层 TabController 索引（0=操作审计, 1=登录日志），确保导出/清理与桌面段一致。
            if (index == 0 || index == 1) {
              _tabController.index = index;
            }
          });
          widget.onViewSelected?.call(index);
        },
        onFilter:
            (value) => setState(() {
              if (_desktopTab == 0) {
                _auditAction = value;
                _auditPage = 0;
              } else {
                _loginResult = value;
                _loginPage = 0;
              }
            }),
        onPage:
            (target) => setState(() {
              if (_desktopTab == 0) {
                _auditPage = target;
              } else {
                _loginPage = target;
              }
            }),
        onAuditDetail: _showAuditDetail,
        onCleanup: _cleanupCurrentLog,
        onExport: _exportCurrentPageAsCsv,
        onRetry: () {
          ref.invalidate(adminLogPageProvider);
          ref.invalidate(adminLoginAuditPageProvider);
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = AppLocalizations.of(context);
        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminPageHeader(
              title: l10n.adminLogCenter,
              subtitle: l10n.adminLogCenterSubtitle,
            ),
            const SizedBox(height: 16),
            _LogTabBar(
              controller: _tabController,
              auditCount: auditPage?.totalElements,
              loginCount: loginPage?.totalElements,
            ),
            const SizedBox(height: 16),
            _LogFilterBar(
              auditMode: _tabController.index == 0,
              value: _tabController.index == 0 ? _auditAction : _loginResult,
              options:
                  _tabController.index == 0
                      ? currentOptions
                      : const <String>['ALL', 'SUCCESS', 'FAILED'],
              onChanged:
                  (value) => setState(() {
                    if (_tabController.index == 0) {
                      _auditAction = value;
                      _auditPage = 0;
                    } else {
                      _loginResult = value;
                      _loginPage = 0;
                    }
                  }),
              retentionDays: _retentionDays,
              onRetentionChanged:
                  (value) => setState(() => _retentionDays = value),
              onCleanup: _cleanupCurrentLog,
              onExport: _exportCurrentPageAsCsv,
            ),
            const SizedBox(height: 16),
            _buildTabView(
              _AuditLogTab(
                page: auditPage,
                busy: auditAsync.isLoading,
                errorMessage: auditError,
                onPageChanged: (page) => setState(() => _auditPage = page),
                pageSize: _pageSize,
                onRowsPerPageChanged: _changePageSize,
                sort: _auditSort,
                onSort: (key, ascending) {
                  setState(() {
                    _auditSort = AdminListSort(
                      columnKey: key,
                      ascending: ascending,
                    );
                    _auditPage = 0;
                  });
                },
                onDetail: _showAuditDetail,
              ),
              _LoginAuditLogTab(
                page: loginPage,
                busy: loginAsync.isLoading,
                errorMessage: loginError,
                onPageChanged: (page) => setState(() => _loginPage = page),
                pageSize: _pageSize,
                onRowsPerPageChanged: _changePageSize,
                sort: _loginSort,
                onSort: (key, ascending) {
                  setState(() {
                    _loginSort = AdminListSort(
                      columnKey: key,
                      ascending: ascending,
                    );
                    _loginPage = 0;
                  });
                },
              ),
              useExpanded: _useExpanded(constraints),
            ),
          ],
        );
        return _useExpanded(constraints)
            ? content
            : SingleChildScrollView(child: content);
      },
    );
  }

  bool _useExpanded(BoxConstraints constraints) {
    return !ResponsiveBreakpoints.isCompact(MediaQuery.sizeOf(context).width) &&
        (!constraints.hasBoundedHeight || constraints.maxHeight >= 620);
  }

  Widget _buildTabView(
    Widget audit,
    Widget login, {
    required bool useExpanded,
  }) {
    final tabView = TabBarView(
      controller: _tabController,
      children: [audit, login],
    );
    return useExpanded
        ? Expanded(child: tabView)
        : SizedBox(height: 520, child: tabView);
  }

  /// 调整每页条数：重置两个 Tab 回第一页。
  void _changePageSize(int size) {
    setState(() {
      _pageSize = size;
      _auditPage = 0;
      _loginPage = 0;
    });
  }

  /// 将当前激活 Tab 的当前页导出为 CSV 文件。
  Future<void> _exportCurrentPageAsCsv() async {
    final l10n = AppLocalizations.of(context);
    final isAudit = _tabController.index == 0;
    final suggestedName =
        isAudit ? 'omninest-audit-logs.csv' : 'omninest-login-audits.csv';
    try {
      final csv = isAudit ? _buildAuditCsv(l10n) : _buildLoginCsv(l10n);
      final savedPath = await saveAdminCsvToDisk(
        suggestedName: suggestedName,
        csv: csv,
      );
      if (!mounted || savedPath == null) return;
      showOmniFeedback(
        context,
        l10n.adminCsvExported,
        severity: OmniFeedbackSeverity.success,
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

  String _buildAuditCsv(AppLocalizations l10n) {
    // 导出与当前可见页一致：直接使用缓存的最近成功页数据。
    final items = _lastAuditPage?.items ?? const <AdminAuditLog>[];
    return adminCsvDocument(
      header: [
        l10n.adminFilterAction,
        l10n.adminLogContent,
        l10n.adminResourceType,
        l10n.adminSessionIp,
        l10n.adminLogTime,
      ],
      rows: [
        for (final item in items)
          [
            item.action,
            item.description.isEmpty ? item.action : item.description,
            item.resourceType,
            item.ipAddress,
            item.createdAt,
          ],
      ],
    );
  }

  String _buildLoginCsv(AppLocalizations l10n) {
    final items = _lastLoginPage?.items ?? const <AdminLoginAuditItem>[];
    return adminCsvDocument(
      header: [
        l10n.adminUsername,
        l10n.adminFilterStatus,
        l10n.adminFilterPlatform,
        l10n.adminSessionIp,
        l10n.adminLoginFailureReason,
        l10n.adminLogTime,
      ],
      rows: [
        for (final item in items)
          [
            item.username,
            adminLoginResultPresentation(l10n, item.loginResult).$1,
            item.clientPlatform,
            item.ipAddress,
            item.failureReason ?? '',
            item.createdAt,
          ],
      ],
    );
  }

  /// 打开操作审计详情弹窗：元数据 + 变更快照 + 原始负载。
  Future<void> _showAuditDetail(AdminAuditLog item) async {
    if (!mounted) return;
    await showResponsiveDialog<void>(
      context: context,
      builder: (dialogContext) => _AuditDetailDialog(item: item),
    );
  }

  /// 清理当前 Tab 对应日志：工位弹窗内异步预估条数，确认后物理删除。
  Future<void> _cleanupCurrentLog() async {
    final l10n = AppLocalizations.of(context);
    final isAudit = _tabController.index == 0;
    final confirmed = await showResponsiveDialog<bool>(
      context: context,
      builder:
          (dialogContext) => _CleanupConfirmDialog(
            targetLabel: isAudit ? l10n.adminTabAudit : l10n.adminTabLoginLog,
            retentionDays: _retentionDays,
            kind:
                isAudit
                    ? AdminCleanupPreviewKind.auditLogs
                    : AdminCleanupPreviewKind.loginAuditLogs,
            showExportHint: true,
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final actions = ref.read(adminOperationsActionsProvider);
      final count =
          isAudit
              ? await actions.cleanupAuditLogs(_retentionDays)
              : await actions.cleanupLoginAuditLogs(_retentionDays);
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminCleanupCompleted('$count'),
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        describeUserFacingError(error, l10n: l10n).displayMessage,
        severity: OmniFeedbackSeverity.error,
      );
    }
  }
}

/// Tab 计数徽章：等宽数字 + 细线描边，未加载时显示 '-'。
class _AuditLogTab extends StatelessWidget {
  const _AuditLogTab({
    required this.page,
    required this.busy,
    required this.errorMessage,
    required this.onPageChanged,
    required this.sort,
    required this.onSort,
    required this.pageSize,
    required this.onRowsPerPageChanged,
    required this.onDetail,
  });

  final AdminPage<AdminAuditLog>? page;
  final bool busy;
  final String? errorMessage;
  final ValueChanged<int> onPageChanged;
  final AdminListSort sort;
  final void Function(String columnKey, bool ascending) onSort;
  final int pageSize;
  final ValueChanged<int> onRowsPerPageChanged;
  final ValueChanged<AdminAuditLog> onDetail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = page;
    if (result == null) {
      final message = errorMessage;
      if (message != null) {
        return Center(child: Text(l10n.adminLoadFailed(message)));
      }
      return const Padding(
        padding: EdgeInsets.all(16),
        child: AdminListSkeleton(),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: AdminTableSection(
        title: l10n.adminRecentAudit,
        subtitle: l10n.adminRecentAuditSubtitle,
        children: [
          AdminDataTable(
            showIndex: true,
            indexBase: result.page * pageSize,
            minTableWidth: 1200,
            actionColumnWidth: 96,
            onRowTap: (index) => onDetail(result.items[index]),
            columns: [
              AdminListColumn(
                key: 'action',
                label: l10n.adminFilterAction,
                minWidth: 118,
                sortable: true,
              ),
              AdminListColumn(
                key: 'actor',
                label: l10n.adminAuditActorColumn,
                minWidth: 120,
              ),
              AdminListColumn(
                key: 'actorId',
                label: l10n.adminAuditActorIdColumn,
                minWidth: 110,
              ),
              AdminListColumn(
                key: 'content',
                label: l10n.adminLogContent,
                flex: 2,
              ),
              AdminListColumn(
                key: 'resourceType',
                label: l10n.adminResourceType,
                minWidth: 110,
              ),
              AdminListColumn(
                key: 'ip',
                label: l10n.adminSessionIp,
                minWidth: 130,
              ),
              AdminListColumn(
                key: 'createdAt',
                label: l10n.adminLogTime,
                minWidth: 150,
                sortable: true,
              ),
            ],
            sort: sort,
            onSort: onSort,
            rowCount: result.items.length,
            emptyState: AdminListEmptyState(message: l10n.adminNoAuditLogs),
            rowCellsBuilder: (context, index) {
              final item = result.items[index];
              return [
                AdminCellText(
                  adminAuditActionLabel(l10n, item.action),
                  tooltipMessage: item.action,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                AdminCellText(
                  (item.actorLabel ?? '').isEmpty ? '-' : item.actorLabel!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                // 操作账号 ID 短码：mono 前 8 位，悬停展示完整 UUID；
                // 便于跨表关联用户与审计日志检索。
                AdminCellText(
                  (item.actorUserId ?? '').isEmpty
                      ? '-'
                      : (item.actorUserId!.length >= 8
                          ? item.actorUserId!.substring(0, 8)
                          : item.actorUserId!),
                  tooltipMessage:
                      (item.actorUserId ?? '').isEmpty
                          ? null
                          : item.actorUserId,
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelSmall,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                AdminCellText(
                  item.description.isEmpty ? item.action : item.description,
                ),
                AdminCellText(item.resourceType),
                AdminCellText(
                  item.ipAddress,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                AdminCellText(
                  item.createdAt,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ];
            },
            actionsBuilder:
                (context, index) => [
                  AdminRowIconAction(
                    tooltip: l10n.adminAuditDetailTitle,
                    icon: Icons.info_outlined,
                    onTap: () => onDetail(result.items[index]),
                  ),
                ],
          ),
          const SizedBox(height: 12),
          WorkstationPaginationBar(
            currentPage: result.page,
            totalPages: result.totalPages,
            totalElements: result.totalElements,
            rowsPerPage: pageSize,
            onPageChanged: onPageChanged,
            onRowsPerPageChanged: onRowsPerPageChanged,
            busy: busy,
          ),
        ],
      ),
    );
  }
}

class _LoginAuditLogTab extends StatelessWidget {
  const _LoginAuditLogTab({
    required this.page,
    required this.busy,
    required this.errorMessage,
    required this.onPageChanged,
    required this.sort,
    required this.onSort,
    required this.pageSize,
    required this.onRowsPerPageChanged,
  });

  final AdminPage<AdminLoginAuditItem>? page;
  final bool busy;
  final String? errorMessage;
  final ValueChanged<int> onPageChanged;
  final AdminListSort sort;
  final void Function(String columnKey, bool ascending) onSort;
  final int pageSize;
  final ValueChanged<int> onRowsPerPageChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = page;
    if (result == null) {
      final message = errorMessage;
      if (message != null) {
        return Center(child: Text(l10n.adminLoadFailed(message)));
      }
      return const Padding(
        padding: EdgeInsets.all(16),
        child: AdminListSkeleton(),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: AdminTableSection(
        title: l10n.adminLoginLog,
        subtitle: l10n.adminLoginLogSubtitle,
        children: [
          AdminDataTable(
            showIndex: true,
            indexBase: result.page * pageSize,
            minTableWidth: 1080,
            columns: [
              AdminListColumn(
                key: 'username',
                label: l10n.adminUsername,
                minWidth: 160,
                sortable: true,
              ),
              AdminListColumn(
                key: 'result',
                label: l10n.adminFilterStatus,
                minWidth: 100,
              ),
              AdminListColumn(
                key: 'platform',
                label: l10n.adminFilterPlatform,
                minWidth: 92,
              ),
              AdminListColumn(
                key: 'client',
                label: l10n.adminLoginClientColumn,
                minWidth: 150,
              ),
              AdminListColumn(
                key: 'ip',
                label: l10n.adminSessionIp,
                minWidth: 130,
              ),
              AdminListColumn(
                key: 'failureReason',
                label: l10n.adminLoginFailureReason,
                flex: 2,
              ),
              AdminListColumn(
                key: 'createdAt',
                label: l10n.adminLogTime,
                minWidth: 150,
                sortable: true,
              ),
            ],
            sort: sort,
            onSort: onSort,
            rowCount: result.items.length,
            emptyState: AdminListEmptyState(message: l10n.adminNoLoginLogs),
            rowCellsBuilder: (context, index) {
              final item = result.items[index];
              final (resultLabel, resultTone) = adminLoginResultPresentation(
                l10n,
                item.loginResult,
              );
              return [
                AdminCellText(
                  item.username,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                AdminStatusTag(label: resultLabel, tone: resultTone),
                AdminCellText(item.clientPlatform),
                AdminCellText(
                  _userAgentSummary(item.userAgent),
                  tooltipMessage: item.userAgent,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                AdminCellText(
                  item.ipAddress,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                AdminCellText(
                  item.failureReason ?? '-',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                AdminCellText(
                  item.createdAt,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ];
            },
          ),
          const SizedBox(height: 12),
          WorkstationPaginationBar(
            currentPage: result.page,
            totalPages: result.totalPages,
            totalElements: result.totalElements,
            rowsPerPage: pageSize,
            onPageChanged: onPageChanged,
            onRowsPerPageChanged: onRowsPerPageChanged,
            busy: busy,
          ),
        ],
      ),
    );
  }
}

/// 登录审计 User-Agent 摘要：识别主流浏览器与操作系统组合（如
/// "Chrome · Windows"），无法识别时回退截断原文；空值回退 "-"。
/// 判定顺序遵循 UA 串优先级惯例：Edg 最具体先判，Safari 依赖 Version/ 兜底。
String _userAgentSummary(String? userAgent) {
  if (userAgent == null || userAgent.isEmpty) {
    return '-';
  }
  String browser;
  if (userAgent.contains('Edg/')) {
    browser = 'Edge';
  } else if (userAgent.contains('Firefox/')) {
    browser = 'Firefox';
  } else if (userAgent.contains('Chrome/')) {
    browser = 'Chrome';
  } else if (userAgent.contains('Safari/') && userAgent.contains('Version/')) {
    browser = 'Safari';
  } else {
    browser = '';
  }
  String os;
  if (userAgent.contains('Windows')) {
    os = 'Windows';
  } else if (userAgent.contains('Android')) {
    os = 'Android';
  } else if (userAgent.contains('iPhone') || userAgent.contains('iPad')) {
    os = 'iOS';
  } else if (userAgent.contains('Mac OS X') ||
      userAgent.contains('Macintosh')) {
    os = 'macOS';
  } else if (userAgent.contains('Linux')) {
    os = 'Linux';
  } else {
    os = '';
  }
  if (browser.isEmpty && os.isEmpty) {
    return userAgent.length > 24 ? userAgent.substring(0, 24) : userAgent;
  }
  if (browser.isEmpty) {
    return os;
  }
  if (os.isEmpty) {
    return browser;
  }
  return '$browser · $os';
}

class _AdminRecordFilterBar extends StatelessWidget {
  const _AdminRecordFilterBar({
    required this.label,
    required this.value,
    required this.options,
    required this.optionLabel,
    required this.onChanged,
    required this.retentionDays,
    required this.onRetentionChanged,
    required this.onCleanup,
    required this.onExport,
    super.key,
  });

  final String label;
  final String value;
  final List<String> options;
  final String Function(String value) optionLabel;
  final ValueChanged<String> onChanged;
  final int retentionDays;
  final ValueChanged<int> onRetentionChanged;
  final VoidCallback onCleanup;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // 样板形态：每个筛选下拉前置等宽小标，下拉本体仅承载取值。
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FilterPrefixLabel(label),
            const SizedBox(width: 8),
            AppDropdown<String>(
              width: AppControlTokens.filterFieldWidth,
              value: value,
              dense: true,
              items: [
                for (final option in options)
                  AppDropdownItem(value: option, label: optionLabel(option)),
              ],
              onChanged: (next) {
                if (next != null) onChanged(next);
              },
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FilterPrefixLabel(l10n.adminFilterRetention),
            const SizedBox(width: 8),
            AppDropdown<int>(
              width: AppControlTokens.filterFieldCompactWidth,
              value: retentionDays,
              dense: true,
              items: [
                for (final days in const <int>[7, 30, 90, 365])
                  AppDropdownItem(
                    value: days,
                    label: l10n.adminRetentionDays('$days'),
                  ),
              ],
              onChanged: (next) {
                if (next != null) onRetentionChanged(next);
              },
            ),
          ],
        ),
        FilledButton.tonalIcon(
          onPressed: onCleanup,
          icon: const Icon(Icons.cleaning_services_outlined),
          label: Text(l10n.adminCleanup),
        ),
        FilledButton.tonalIcon(
          onPressed: onExport,
          icon: const Icon(Icons.file_download_outlined),
          label: Text(l10n.adminListExportCsv),
        ),
      ],
    );
  }
}

/// 审计动作的本地化短标签；未收录的枚举回退原始值（tooltip 保留全名）。
String adminAuditActionLabel(AppLocalizations l10n, String action) {
  final labels = <String, String>{
    'ADMIN_CONFIG_UPDATE': l10n.adminAuditActionConfigUpdate,
    'ADMIN_EXTERNAL_STORAGE_CREATE': l10n.adminAuditActionExternalStorageCreate,
    'ADMIN_EXTERNAL_STORAGE_STATUS_UPDATE':
        l10n.adminAuditActionExternalStorageStatusUpdate,
    'ADMIN_EXTERNAL_STORAGE_DELETE': l10n.adminAuditActionExternalStorageDelete,
    'ADMIN_QUOTA_UPDATE': l10n.adminAuditActionQuotaUpdate,
    'ADMIN_ROLE_PERMISSIONS_UPDATE': l10n.adminAuditActionRolePermissionsUpdate,
    'ADMIN_TASK_RETRY': l10n.adminAuditActionTaskRetry,
    'ADMIN_USER_CREATE': l10n.adminAuditActionUserCreate,
    'ADMIN_USER_ROLES_UPDATE': l10n.adminAuditActionUserRolesUpdate,
    'ADMIN_USER_ROLE_UPDATE': l10n.adminAuditActionUserRoleUpdate,
    'ADMIN_USER_STATUS_UPDATE': l10n.adminAuditActionUserStatusUpdate,
    'ADMIN_USER_DELETE': l10n.adminAuditActionUserDelete,
    'ADMIN_SESSION_REVOKE': l10n.adminAuditActionSessionRevoke,
    'ADMIN_SESSION_CLEANUP': l10n.adminAuditActionSessionCleanup,
    'ADMIN_AUDIT_LOG_CLEANUP': l10n.adminAuditActionAuditLogCleanup,
    'ADMIN_LOGIN_AUDIT_CLEANUP': l10n.adminAuditActionLoginAuditCleanup,
  };
  return labels[action] ?? l10n.adminAuditActionUnknown;
}

/// 操作审计详情弹窗（元数据 + 变更快照 + 原始 payload），
/// 自 admin_operations_logs_center 拆出。

class _AuditDetailDialog extends StatelessWidget {
  const _AuditDetailDialog({required this.item});

  final AdminAuditLog item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.maybeOf(context);
    final hasChangeSnapshot =
        item.payload.containsKey('oldValue') &&
        item.payload.containsKey('newValue');
    if (skin != null) {
      return DesktopDialog(
        title: l10n.adminAuditDetailTitle,
        eyebrow: item.action,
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
              label: l10n.adminAuditFieldAction,
              value: adminAuditActionLabel(l10n, item.action),
            ),
            _DetailKeyValueRow(
              label: l10n.adminAuditFieldTime,
              value: item.createdAt,
              mono: true,
            ),
            _DetailKeyValueRow(
              label: l10n.adminAuditFieldActor,
              value: item.actorUserId ?? '-',
            ),
            _DetailKeyValueRow(
              label: l10n.adminAuditFieldIp,
              value: item.ipAddress,
              mono: true,
            ),
            _DetailKeyValueRow(
              label: l10n.adminResourceType,
              value: item.resourceType,
            ),
            if (hasChangeSnapshot) ...[
              const SizedBox(height: 8),
              Text(
                l10n.adminAuditChangeSnapshot.toUpperCase(),
                style: DesktopType.eyebrow(skin.text3),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _SnapshotValueBlock(
                      label: l10n.adminAuditOldValue,
                      text: _formatPayloadValue(item.payload['oldValue']),
                      tone: _SnapshotTone.oldValue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SnapshotValueBlock(
                      label: l10n.adminAuditNewValue,
                      text: _formatPayloadValue(item.payload['newValue']),
                      tone: _SnapshotTone.newValue,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(
              l10n.adminAuditPayload.toUpperCase(),
              style: DesktopType.eyebrow(skin.text3),
            ),
            const SizedBox(height: 8),
            if (item.payload.isEmpty)
              Text(
                l10n.adminAuditPayloadEmpty,
                style: DesktopType.caption(skin.text3),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: skin.raise,
                  borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                  border: Border.all(color: skin.line),
                ),
                child: SelectableText(
                  _prettyPayloadJson(item.payload),
                  style: DesktopType.mono(skin.text),
                ),
              ),
          ],
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return WorkstationDialogFrame(
      title: l10n.adminAuditDetailTitle,
      headerLabel: item.action,
      width: 620,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DetailKeyValueRow(
            label: l10n.adminAuditFieldAction,
            value: adminAuditActionLabel(l10n, item.action),
          ),
          _DetailKeyValueRow(
            label: l10n.adminAuditFieldTime,
            value: item.createdAt,
            mono: true,
          ),
          _DetailKeyValueRow(
            label: l10n.adminAuditFieldActor,
            value: item.actorUserId ?? '-',
          ),
          _DetailKeyValueRow(
            label: l10n.adminAuditFieldIp,
            value: item.ipAddress,
            mono: true,
          ),
          _DetailKeyValueRow(
            label: l10n.adminResourceType,
            value: item.resourceType,
          ),
          if (hasChangeSnapshot) ...[
            const SizedBox(height: 6),
            WorkstationDialogSectionLabel(l10n.adminAuditChangeSnapshot),
            const SizedBox(height: 10),
            // 弹窗 body 处于无界高度滚动区内，不能用 stretch 拉齐子高，
            // 两侧块以等宽 Expanded 顶对齐即可。
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _SnapshotValueBlock(
                    label: l10n.adminAuditOldValue,
                    text: _formatPayloadValue(item.payload['oldValue']),
                    tone: _SnapshotTone.oldValue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SnapshotValueBlock(
                    label: l10n.adminAuditNewValue,
                    text: _formatPayloadValue(item.payload['newValue']),
                    tone: _SnapshotTone.newValue,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          WorkstationDialogSectionLabel(l10n.adminAuditPayload),
          const SizedBox(height: 10),
          if (item.payload.isEmpty)
            Text(
              l10n.adminAuditPayloadEmpty,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                _prettyPayloadJson(item.payload),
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
