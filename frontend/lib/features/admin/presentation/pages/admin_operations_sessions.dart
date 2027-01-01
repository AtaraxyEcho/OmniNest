part of 'admin_operations_pages.dart';

/// 按客户端平台归类：web=Web、windows/macos/linux/desktop=PC、android/ios=移动端。
({int web, int pc, int mobile}) _countClientPlatforms(
  List<AdminSessionItem> items,
) {
  var web = 0;
  var pc = 0;
  var mobile = 0;
  for (final session in items) {
    switch (session.clientPlatform.toLowerCase()) {
      case 'web':
        web++;
      case 'windows' || 'macos' || 'linux' || 'desktop':
        pc++;
      case 'android' || 'ios':
        mobile++;
      default:
        break;
    }
  }
  return (web: web, pc: pc, mobile: mobile);
}

/// 会话详情弹窗：10 行键值，吊销会话的强制下线原因以绯红块呈现。
class AdminSessionsPage extends ConsumerStatefulWidget {
  const AdminSessionsPage({this.embedded = false, super.key});

  final bool embedded;

  @override
  ConsumerState<AdminSessionsPage> createState() => _AdminSessionsPageState();
}

class _AdminSessionsPageState extends ConsumerState<AdminSessionsPage> {
  int _pageSize = 10;

  /// 最近一次成功加载的会话页数据：翻页/筛选刷新期间沿用旧数据避免闪烁。
  AdminPage<AdminSessionItem>? _lastSessionsPage;
  static const _platforms = <String>[
    'ALL',
    'android',
    'ios',
    'web',
    'windows',
    'macos',
    'linux',
    'desktop',
  ];

  String _status = 'ALL';
  String _platform = 'ALL';
  String _query = '';
  final TextEditingController _desktopSearchController =
      TextEditingController();
  int _page = 0;
  AdminListSort _sessionSort = const AdminListSort(
    columnKey: 'lastActiveAt',
    ascending: false,
  );
  final Set<String> _selectedSessionIds = <String>{};
  int _retentionDays = 30;
  Timer? _searchTimer;

  @override
  void initState() {
    super.initState();
    _query = ref.read(adminSearchProvider);
    _desktopSearchController.text = _query;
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = (
      page: _page,
      size: _pageSize,
      status: _status,
      platform: _platform,
      query: _query,
      sort: _sessionSort.columnKey,
      dir: _sessionSort.ascending ? 'asc' : 'desc',
    );
    final sessionsAsync = ref.watch(adminSessionPageProvider(query));
    if (sessionsAsync.hasValue) {
      _lastSessionsPage = sessionsAsync.value;
    }
    final page = sessionsAsync.value ?? _lastSessionsPage;
    if (page == null) {
      if (sessionsAsync.hasError) {
        final l10n = AppLocalizations.of(context);
        final message = l10n.adminLoadFailed(
          describeUserFacingError(
            sessionsAsync.error!,
            l10n: l10n,
          ).displayMessage,
        );
        return DesktopShellScope.isHosted(context)
            ? DesktopErrorView(
              message: message,
              onRetry: () => ref.invalidate(adminSessionPageProvider(query)),
            )
            : AppErrorView(
              message: message,
              onRetry: () => ref.invalidate(adminSessionPageProvider(query)),
            );
      }
      return const Padding(
        padding: EdgeInsets.all(16),
        child: AdminListSkeleton(),
      );
    }
    return _buildPage(context, page, busy: sessionsAsync.isLoading);
  }

  Widget _buildPage(
    BuildContext context,
    AdminPage<AdminSessionItem> page, {
    required bool busy,
  }) {
    // 桌面统一壳：会话分区按样例画一张卡（筛选 + 行 + 翻页），
    // 工位的指标条与复选批量留给移动/平板形态。
    if (DesktopShellScope.isHosted(context)) {
      String? currentSessionId;
      for (final item in page.items) {
        if (item.current) {
          currentSessionId = item.id;
          break;
        }
      }
      currentSessionId ??=
          ref.watch(adminCurrentSessionIdProvider).asData?.value;
      return _DesktopSessionsPanel(
        page: page,
        embedded: widget.embedded,
        currentSessionId: currentSessionId,
        searchController: _desktopSearchController,
        onSearch: _onDesktopSearchChanged,
        busy: busy,
        status: _status,
        platform: _platform,
        platforms: _platforms,
        retentionDays: _retentionDays,
        onStatus:
            (value) => setState(() {
              _status = value;
              _page = 0;
              _selectedSessionIds.clear();
            }),
        onPlatform:
            (value) => setState(() {
              _platform = value;
              _page = 0;
              _selectedSessionIds.clear();
            }),
        onRetention: (value) => setState(() => _retentionDays = value),
        onCleanup: _cleanupSessions,
        // 仅在权威确认当前会话 ID 后允许“批量注销其他会话”，防止按用户 ID 猜测误踢管理员自身。
        onRevokeOthers:
            currentSessionId == null
                ? null
                : () => _revokeAllOtherSessions(page, currentSessionId),
        onDetail: (session) => _showSessionDetail(context, session),
        onRevoke: _revokeSession,
        onPage:
            (next) => setState(() {
              _page = next;
              _selectedSessionIds.clear();
            }),
      );
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.adminColors;
    final activeCount = page.items.where((session) => session.isActive).length;
    final revokedCount =
        page.items.where((session) => session.isRevoked).length;
    final expiredCount =
        page.items.where((session) => session.isExpired).length;
    final platforms = _countClientPlatforms(page.items);
    final visibleSelection = _visibleSelection(page);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminPageHeader(
          title: l10n.adminSessionManagement,
          subtitle: l10n.adminSessionManagementSubtitle,
          trailing: AdminStatusPill(
            label:
                '${l10n.adminActiveSessions}: $activeCount / ${page.totalElements}',
            color: colors.success,
          ),
        ),
        const SizedBox(height: 16),
        _SessionFilterBar(
          status: _status,
          platform: _platform,
          retentionDays: _retentionDays,
          platforms: _platforms,
          onStatus:
              (value) => setState(() {
                _status = value;
                _page = 0;
                _selectedSessionIds.clear();
              }),
          onPlatform:
              (value) => setState(() {
                _platform = value;
                _page = 0;
                _selectedSessionIds.clear();
              }),
          onRetention: (value) => setState(() => _retentionDays = value),
          onCleanup: _cleanupSessions,
        ),
        const SizedBox(height: 20),
        _MetricGrid(
          maxColumns: 4,
          cardExtent: 132,
          children: [
            AdminMetricCard(
              title: l10n.adminActiveSessions,
              value: activeCount.toString(),
              detail: l10n.adminCurrentPage,
              icon: Icons.online_prediction_outlined,
              accent: colors.success,
            ),
            AdminMetricCard(
              title: l10n.adminSessionMetricRevoked,
              value: revokedCount.toString(),
              detail: l10n.adminCurrentPage,
              icon: Icons.logout_rounded,
              accent: revokedCount == 0 ? colors.success : colors.error,
            ),
            AdminMetricCard(
              title: l10n.adminSessionStatusExpired,
              value: expiredCount.toString(),
              detail: l10n.adminCurrentPage,
              icon: Icons.hourglass_bottom_rounded,
              accent:
                  expiredCount == 0 ? colors.onSurfaceVariant : colors.warning,
            ),
            AdminMetricCard(
              title: l10n.adminSessionClientMix,
              value:
                  (platforms.web + platforms.pc + platforms.mobile).toString(),
              detail: l10n.adminCurrentPage,
              icon: Icons.devices_other_outlined,
              // 三个端型并排铺满 supporting 行，替代松散的折行 chips。
              supporting: [
                Row(
                  children: [
                    Expanded(
                      child: AdminMetricMiniStat(
                        label: l10n.adminSessionPlatformWeb,
                        value: '${platforms.web}',
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: AdminMetricMiniStat(
                        label: l10n.adminSessionPlatformPc,
                        value: '${platforms.pc}',
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: AdminMetricMiniStat(
                        label: l10n.adminSessionPlatformMobile,
                        value: '${platforms.mobile}',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 20),
        AdminTableSection(
          title: l10n.adminSessionList,
          subtitle: l10n.adminSessionListSubtitle,
          children: [
            if (visibleSelection.isNotEmpty) ...[
              _AdminBatchBar(
                count: visibleSelection.length,
                actionLabel: l10n.adminBatchRevokeSessions,
                actionIcon: Icons.logout_rounded,
                onAction: () => _batchRevoke(page),
                onClear: () => setState(() => _selectedSessionIds.clear()),
              ),
              const SizedBox(height: 8),
            ],
            AdminDataTable(
              showIndex: true,
              indexBase: page.page * _pageSize,
              minTableWidth: 1320,
              // 最多两个 48px 图标按钮需 2×48 加余量，默认 168 偏宽。
              actionColumnWidth: 112,
              columns: [
                AdminListColumn(
                  key: 'username',
                  label: l10n.adminUsername,
                  minWidth: 208,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'device',
                  label: l10n.adminSessionDeviceName,
                ),
                AdminListColumn(
                  key: 'deviceId',
                  label: l10n.adminSessionFieldDeviceId,
                  minWidth: 110,
                ),
                AdminListColumn(
                  key: 'platform',
                  label: l10n.adminFilterPlatform,
                  minWidth: 96,
                ),
                AdminListColumn(
                  key: 'ip',
                  label: l10n.adminSessionIp,
                  minWidth: 130,
                ),
                AdminListColumn(
                  key: 'issuedAt',
                  label: l10n.adminSessionLoginTime,
                  minWidth: 150,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'lastActiveAt',
                  label: l10n.adminSessionLastActive,
                  minWidth: 150,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'expiresAt',
                  label: l10n.adminSessionExpiresAt,
                  minWidth: 150,
                ),
                AdminListColumn(
                  key: 'status',
                  label: l10n.adminFilterStatus,
                  minWidth: 100,
                ),
              ],
              sort: _sessionSort,
              onSort: (key, ascending) {
                setState(() {
                  _sessionSort = AdminListSort(
                    columnKey: key,
                    ascending: ascending,
                  );
                  _page = 0;
                  _selectedSessionIds.clear();
                });
              },
              showCheckboxes: true,
              isChecked:
                  (index) =>
                      index >= 0 &&
                      index < page.items.length &&
                      _selectedSessionIds.contains(page.items[index].id),
              isCheckDisabled: (index) => !page.items[index].isActive,
              onRowCheck: (index, value) {
                if (index < 0 || index >= page.items.length) {
                  return;
                }
                final id = page.items[index].id;
                setState(() {
                  value
                      ? _selectedSessionIds.add(id)
                      : _selectedSessionIds.remove(id);
                });
              },
              onCheckAll: (value) {
                setState(() {
                  _selectedSessionIds.clear();
                  if (value) {
                    for (final item in page.items) {
                      if (item.isActive) _selectedSessionIds.add(item.id);
                    }
                  }
                });
              },
              allChecked:
                  page.items.any((item) => item.isActive) &&
                  _selectedSessionIds.containsAll(
                    page.items.where((item) => item.isActive).map((e) => e.id),
                  ),
              someChecked:
                  visibleSelection.isNotEmpty &&
                  visibleSelection.length <
                      page.items.where((item) => item.isActive).length,
              rowCount: page.items.length,
              emptyState: AdminListEmptyState(
                message:
                    _query.isEmpty && _status == 'ALL' && _platform == 'ALL'
                        ? l10n.adminNoSessions
                        : l10n.adminNoMatch,
              ),
              rowCellsBuilder: (context, index) {
                final session = page.items[index];
                return [
                  // 用户名为技术标识：统一 mono 字体；失活行叠删除线。
                  AdminCellText(
                    session.username ?? '-',
                    style: TextStyle(
                      fontFamily: AppTypography.monoFamily,
                      fontFamilyFallback: AppTypography.monoFamilyFallback,
                      fontWeight: FontWeight.w600,
                      decoration:
                          session.isInactive
                              ? TextDecoration.lineThrough
                              : null,
                      color:
                          session.isInactive
                              ? Theme.of(context).colorScheme.onSurfaceVariant
                              : null,
                    ),
                  ),
                  AdminCellText(
                    session.deviceName ??
                        session.deviceId ??
                        session.clientPlatform,
                  ),
                  // 设备 ID 短码：mono 前 8 位，悬停展示完整值便于检索。
                  AdminCellText(
                    (session.deviceId ?? '').isEmpty
                        ? '-'
                        : (session.deviceId!.length >= 8
                            ? session.deviceId!.substring(0, 8)
                            : session.deviceId!),
                    tooltipMessage:
                        (session.deviceId ?? '').isEmpty
                            ? null
                            : session.deviceId,
                    style: TextStyle(
                      fontFamily: AppTypography.monoFamily,
                      fontFamilyFallback: AppTypography.monoFamilyFallback,
                      fontSize: AppTypography.labelSmall,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  AdminCellText(session.clientPlatform),
                  AdminCellText(
                    session.ipAddress,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  AdminCellText(
                    session.issuedAt,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  AdminCellText(
                    session.lastActiveAt,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  AdminCellText(
                    session.expiresAt.isEmpty ? '-' : session.expiresAt,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  _sessionStatusTag(context, session),
                ];
              },
              actionsBuilder: (context, index) {
                final session = page.items[index];
                return [
                  AdminRowIconAction(
                    tooltip: l10n.adminSessionDetailTitle,
                    icon: Icons.info_outlined,
                    onTap: () => _showSessionDetail(context, session),
                  ),
                  if (session.isActive)
                    AdminRowIconAction(
                      tooltip: l10n.adminRevokeSession,
                      icon: Icons.logout_outlined,
                      color: context.adminColors.error,
                      onTap: () => _revokeSession(session),
                    ),
                ];
              },
            ),
            const SizedBox(height: 12),
            WorkstationPaginationBar(
              currentPage: page.page,
              totalPages: page.totalPages,
              totalElements: page.totalElements,
              rowsPerPage: _pageSize,
              busy: busy,
              onPageChanged:
                  (next) => setState(() {
                    _page = next;
                    _selectedSessionIds.clear();
                  }),
              onRowsPerPageChanged: _changePageSize,
            ),
          ],
        ),
      ],
    );
    final useExpanded =
        !ResponsiveBreakpoints.isCompact(MediaQuery.sizeOf(context).width) &&
        MediaQuery.sizeOf(context).height >= 620;
    return useExpanded ? content : SingleChildScrollView(child: content);
  }

  void _onDesktopSearchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _page = 0;
        _selectedSessionIds.clear();
      });
    });
  }

  AdminStatusTag _sessionStatusTag(
    BuildContext context,
    AdminSessionItem session,
  ) {
    final l10n = AppLocalizations.of(context);
    if (session.isRevoked) {
      return AdminStatusTag(
        label: l10n.adminSessionStatusRevoked,
        tone: AdminTagTone.error,
      );
    }
    if (session.isExpired) {
      return AdminStatusTag(
        label: l10n.adminSessionStatusExpired,
        tone: AdminTagTone.neutral,
      );
    }
    return AdminStatusTag(
      label: l10n.adminSessionStatusActive,
      tone: AdminTagTone.success,
    );
  }

  void _showSessionDetail(BuildContext context, AdminSessionItem session) {
    // 托管桌面：自绘 Overlay（全窗遮罩、无 ModalBarrier）；其余走工位弹窗。
    if (DesktopShellScope.isHosted(context)) {
      showDesktopDialog<void>(
        context,
        builder: (_) => _SessionDetailDialog(session: session),
      );
      return;
    }
    showWorkstationDialog<void>(
      context: context,
      builder: (dialogContext) => _SessionDetailDialog(session: session),
    );
  }

  /// 调整每页条数：重置回第一页并清空批量选择。
  void _changePageSize(int size) {
    setState(() {
      _pageSize = size;
      _page = 0;
      _selectedSessionIds.clear();
    });
  }

  /// 当前页仍可见的勾选：数据刷新移除的行自动退出勾选。
  Set<String> _visibleSelection(AdminPage<AdminSessionItem> page) {
    final visibleIds = page.items.map((item) => item.id).toSet();
    return _selectedSessionIds.where(visibleIds.contains).toSet();
  }

  /// 批量强制下线选中的会话：破坏性确认后逐条执行，失败项跳过。
  Future<void> _batchRevoke(AdminPage<AdminSessionItem> page) => _revokeIds([
    for (final item in page.items)
      if (item.isActive && _selectedSessionIds.contains(item.id)) item.id,
  ]);

  Future<void> _revokeAllOtherSessions(
    AdminPage<AdminSessionItem> page,
    String? currentSessionId,
  ) => _revokeIds([
    for (final item in page.items)
      if (item.isActive && item.id != currentSessionId) item.id,
  ]);

  Future<void> _revokeIds(List<String> ids) async {
    final l10n = AppLocalizations.of(context);
    if (ids.isEmpty) {
      setState(_selectedSessionIds.clear);
      return;
    }
    final confirmed = await showDesktopOrWorkstationConfirm(
      context,
      title: l10n.adminBatchConfirmTitle,
      message: l10n.adminBatchConfirmMessage('${ids.length}'),
      confirmLabel: l10n.adminBatchRevokeSessions,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .batchRevokeSessions(ids);
      if (!mounted) return;
      setState(() => _selectedSessionIds.clear());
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

  /// 单个强制下线：破坏性确认文案包含目标设备名。
  Future<void> _revokeSession(AdminSessionItem session) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopOrWorkstationConfirm(
      context,
      title: l10n.adminConfirmKick,
      message: l10n.adminConfirmKickMessage(
        session.deviceName ?? session.clientPlatform,
      ),
      confirmLabel: l10n.adminRevokeSession,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(adminOperationsActionsProvider).revokeSession(session.id);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        describeUserFacingError(error, l10n: l10n).displayMessage,
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  /// 清理会话：弹窗内异步预估条数，确认后清理过期与已吊销会话。
  Future<void> _cleanupSessions() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showResponsiveDialog<bool>(
      context: context,
      builder:
          (dialogContext) => _CleanupConfirmDialog(
            targetLabel: l10n.adminCleanupTargetSessions,
            retentionDays: _retentionDays,
            kind: AdminCleanupPreviewKind.sessions,
            hintText: l10n.adminCleanupSessionsHint,
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final count = await ref
          .read(adminOperationsActionsProvider)
          .cleanupSessions(_retentionDays);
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

/// 会话详情弹窗：桌面皮肤走 `DesktopDialog`（可挂在自绘 Overlay 上），
/// 其余形态保留工位弹窗。独立成 part 只为把会话页留在源码行数棘轮内。
class _SessionDetailDialog extends StatelessWidget {
  const _SessionDetailDialog({required this.session});

  final AdminSessionItem session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final revokeReason = session.revokeReason ?? '';
    final revokedWithReason = session.isRevoked && revokeReason.isNotEmpty;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DetailKeyValueRow(
          label: l10n.adminUsername,
          value: session.username ?? '-',
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionFieldDeviceId,
          value: session.deviceId ?? '-',
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionDeviceName,
          value: session.deviceName ?? '-',
        ),
        _DetailKeyValueRow(
          label: l10n.adminFilterPlatform,
          value: session.clientPlatform,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionIp,
          value: session.ipAddress,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionLoginTime,
          value: session.issuedAt,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionExpiresAt,
          value: session.expiresAt,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionLastActive,
          value: session.lastActiveAt,
          mono: true,
        ),
        _DetailKeyValueRow(
          label: l10n.adminRevokedLabel,
          value: session.revokedAt ?? '-',
        ),
        _DetailKeyValueRow(
          label: l10n.adminSessionRevokeReason,
          child:
              revokedWithReason
                  ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.error.withValues(alpha: 0.08),
                      border: Border.all(
                        color: scheme.error.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      revokeReason,
                      style: TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.bodySmall,
                        height: 16 / 12,
                        color: scheme.onSurface,
                      ),
                    ),
                  )
                  : Text(
                    session.isRevoked ? revokeReason : '-',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
                  ),
        ),
      ],
    );

    // 桌面皮肤：用桌面弹层卡片（可挂在自绘 Overlay 上，无 ModalBarrier）；
    // 其余（移动/平板）保持工位弹窗形态，交给底部面板。
    if (DesktopSkin.maybeOf(context) != null) {
      return DesktopDialog(
        width: 500,
        title: l10n.adminSessionDetailTitle,
        eyebrow: session.clientPlatform,
        content: content,
        actions: [
          DesktopButton(
            label: l10n.coreClose,
            variant: DesktopButtonVariant.ghost,
            onPressed: () => closeDesktopModal(context),
          ),
        ],
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminSessionDetailTitle,
      headerLabel: session.clientPlatform,
      width: 500,
      body: content,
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
