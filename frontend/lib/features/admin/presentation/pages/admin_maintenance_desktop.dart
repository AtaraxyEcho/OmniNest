part of 'admin_operations_pages.dart';

class _DesktopMaintenancePage extends ConsumerWidget {
  const _DesktopMaintenancePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManageGeo = permissions.contains('photo:admin');
    final canManageMedia = permissions.contains('media:library:manage');
    final canViewShares = permissions.contains('system:user:manage');
    return _PageEntrance(
      children: [
        if (!canManageGeo && !canManageMedia)
          AdminCard(
            title: l10n.adminNavMaintenance,
            subtitle: l10n.adminMaintenanceNoPermission,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'photo:admin · media:library:manage',
                  style: DesktopType.numeric(DesktopSkin.of(context).text3),
                ),
                if (canViewShares) ...[
                  const SizedBox(height: 12),
                  DesktopLink(
                    label: l10n.adminMaintenanceSharesTitle,
                    onPressed:
                        () => context.go(AdminOpsView.shareLinks.location),
                  ),
                ],
              ],
            ),
          )
        else ...[
          const _DesktopMaintenanceMetrics(),
          const SizedBox(height: 20),
          if (canManageGeo) ...[
            const _DesktopGeoPanel(),
            const SizedBox(height: 20),
          ],
          if (canManageMedia) const _DesktopUnavailableMediaPanel(),
        ],
      ],
    );
  }
}

class _DesktopMaintenanceMetrics extends ConsumerWidget {
  const _DesktopMaintenanceMetrics();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canReadSummary =
        permissions.contains('system:config:read') ||
        permissions.contains('system:user:read');
    final summary =
        canReadSummary
            ? ref.watch(adminConsoleControllerProvider).asData?.value
            : null;
    final canReadUnavailable = permissions.contains('media:library:manage');
    final unavailable =
        canReadUnavailable
            ? ref
                .watch(adminUnavailableMediaProvider((page: 0, size: 1)))
                .asData
                ?.value
                .totalElements
            : null;
    final running = summary?.tasks.running;
    final failed =
        summary == null ? null : summary.tasks.failed + summary.tasks.dlq;
    final cards = <Widget>[
      AdminMetricCard(
        title: l10n.adminMaintenanceUnavailableTitle,
        value: unavailable?.toString() ?? '—',
        detail: l10n.adminMaintenanceUnavailableSubtitle,
        icon: Icons.video_library_outlined,
        accent: (unavailable ?? 0) > 0 ? skin.bad : skin.ok,
      ),
      AdminMetricCard(
        title: l10n.adminRunningTasksStat,
        value: running?.toString() ?? '—',
        detail:
            summary == null
                ? l10n.adminNotConfigured
                : '${l10n.adminQueued}: ${summary.tasks.queued}',
        icon: DesktopIcons.tasks,
        accent: skin.accent,
        footer: DesktopLink(
          label: l10n.adminMaintenanceViewTask,
          onPressed:
              () => context.go(AdminOpsView.tasksLocation(filter: 'running')),
        ),
      ),
      AdminMetricCard(
        title: l10n.adminFailedTasks,
        value: failed?.toString() ?? '—',
        detail:
            summary == null
                ? l10n.adminNotConfigured
                : '${l10n.adminTaskStatusDlq}: ${summary.tasks.dlq}',
        icon: Icons.error_outline_rounded,
        accent: (failed ?? 0) > 0 ? skin.bad : skin.text3,
        footer: DesktopLink(
          label: l10n.adminMaintenanceViewTask,
          onPressed:
              () => context.go(
                AdminOpsView.tasksLocation(
                  filter: (summary?.tasks.dlq ?? 0) > 0 ? 'dlq' : 'failed',
                ),
              ),
        ),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 960
                ? 3
                : constraints.maxWidth >= 600
                ? 2
                : 1;
        final textScale =
            MediaQuery.textScalerOf(
              context,
            ).scale(1).clamp(1.0, 1.3).toDouble();
        return GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 132 * textScale,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: cards,
        );
      },
    );
  }
}

enum _GeoAction { import, reload, backfill, motion }

extension on _GeoAction {
  String title(AppLocalizations l10n) => switch (this) {
    _GeoAction.import => l10n.adminMaintenanceGeoImport,
    _GeoAction.reload => l10n.adminMaintenanceGeoReload,
    _GeoAction.backfill => l10n.adminMaintenanceGeoBackfill,
    _GeoAction.motion => l10n.adminMaintenanceMotionRescan,
  };

  String description(AppLocalizations l10n) => switch (this) {
    _GeoAction.import => l10n.adminMaintenanceGeoImportDescription,
    _GeoAction.reload => l10n.adminMaintenanceGeoReloadDescription,
    _GeoAction.backfill => l10n.adminMaintenanceGeoBackfillDescription,
    _GeoAction.motion => l10n.adminMaintenanceMotionDescription,
  };

  IconData get icon => switch (this) {
    _GeoAction.import => Icons.upload_file_outlined,
    _GeoAction.reload => Icons.sync_outlined,
    _GeoAction.backfill => Icons.place_outlined,
    _GeoAction.motion => Icons.motion_photos_on_outlined,
  };
}

class _DesktopGeoPanel extends ConsumerStatefulWidget {
  const _DesktopGeoPanel();

  @override
  ConsumerState<_DesktopGeoPanel> createState() => _DesktopGeoPanelState();
}

class _DesktopGeoPanelState extends ConsumerState<_DesktopGeoPanel> {
  _GeoAction? _busyAction;
  final Map<_GeoAction, String> _lastResults = {};
  final Map<_GeoAction, String> _lastTaskIds = {};

  Future<bool> _confirm(String title, String message) async {
    final l10n = AppLocalizations.of(context);
    return showDesktopConfirm(
      context,
      title: title,
      message: message,
      confirmLabel: l10n.adminMaintenanceConfirm,
      cancelLabel: l10n.coreCancel,
    );
  }

  Future<void> _importDataset() async {
    final l10n = AppLocalizations.of(context);
    final input =
        await showDesktopDialog<({String dumpDate, String sourceHash})>(
          context,
          builder: (_) => const _DesktopGeoImportDialog(),
        );
    if (input == null || !mounted) return;
    final confirmed = await _confirm(
      l10n.adminMaintenanceGeoImport,
      l10n.adminMaintenanceGeoConfirmImport,
    );
    if (!confirmed || !mounted) return;
    await _run(_GeoAction.import, () async {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .importGeoDataset(
            dumpDate: input.dumpDate,
            sourceHash: input.sourceHash,
          );
      return (
        message: l10n.adminMaintenanceGeoTaskCreated(result.taskId),
        taskId: result.taskId,
      );
    });
  }

  Future<void> _reloadIndex() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      l10n.adminMaintenanceGeoReload,
      l10n.adminMaintenanceGeoConfirmReload,
    );
    if (!confirmed || !mounted) return;
    await _run(_GeoAction.reload, () async {
      final version =
          await ref.read(adminOperationsActionsProvider).reloadGeoIndex();
      return (
        message:
            version == null
                ? l10n.adminMaintenanceGeoReloadedEmpty
                : l10n.adminMaintenanceGeoReloaded(version),
        taskId: null,
      );
    });
  }

  Future<void> _backfill() async {
    final l10n = AppLocalizations.of(context);
    final input = await showDesktopDialog<({int? batchSize})>(
      context,
      builder: (_) => const _DesktopGeoBackfillDialog(),
    );
    if (input == null || !mounted) return;
    final confirmed = await _confirm(
      l10n.adminMaintenanceGeoBackfill,
      l10n.adminMaintenanceGeoConfirmBackfill,
    );
    if (!confirmed || !mounted) return;
    await _run(_GeoAction.backfill, () async {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .backfillGeo(batchSize: input.batchSize);
      return (
        message:
            result.reused
                ? l10n.adminMaintenanceGeoTaskReused(result.taskId)
                : l10n.adminMaintenanceGeoTaskCreated(result.taskId),
        taskId: result.taskId,
      );
    });
  }

  Future<void> _rescanMotion() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await _confirm(
      l10n.adminMaintenanceMotionRescan,
      l10n.adminMaintenanceMotionConfirm,
    );
    if (!confirmed || !mounted) return;
    await _run(_GeoAction.motion, () async {
      final taskId =
          await ref
              .read(adminOperationsActionsProvider)
              .reanalyzeMotionPhotos();
      return (
        message: l10n.adminMaintenanceMotionTaskCreated(taskId),
        taskId: taskId,
      );
    });
  }

  Future<void> _run(
    _GeoAction action,
    Future<({String message, String? taskId})> Function() operation,
  ) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busyAction = action);
    try {
      final result = await operation();
      if (!mounted) return;
      setState(() {
        _lastResults[action] = result.message;
        if (result.taskId != null && result.taskId!.isNotEmpty) {
          _lastTaskIds[action] = result.taskId!;
        }
      });
      showOmniFeedback(
        context,
        result.message,
        severity: OmniFeedbackSeverity.success,
        actionLabel:
            result.taskId == null ? null : l10n.adminMaintenanceViewTask,
        onAction:
            result.taskId == null
                ? null
                : () {
                  if (context.mounted) {
                    context.go(AdminOpsView.tasksLocation(filter: 'running'));
                  }
                },
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        describeUserFacingError(error, l10n: l10n).displayMessage,
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _open(_GeoAction action) async {
    switch (action) {
      case _GeoAction.import:
        await _importDataset();
      case _GeoAction.reload:
        await _reloadIndex();
      case _GeoAction.backfill:
        await _backfill();
      case _GeoAction.motion:
        await _rescanMotion();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return AdminCard(
      title: l10n.adminMaintenancePhotoTitle,
      subtitle: l10n.adminMaintenancePhotoSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final action in _GeoAction.values)
            LayoutBuilder(
              builder: (context, constraints) {
                final details = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.title(l10n),
                      style: DesktopType.rowTitle(skin.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      action.description(l10n),
                      style: DesktopType.caption(skin.text3),
                    ),
                    if (_lastResults[action] != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _lastResults[action]!,
                        style: DesktopType.caption(skin.text2),
                      ),
                    ],
                    if (_lastTaskIds[action] != null) ...[
                      const SizedBox(height: 4),
                      DesktopLink(
                        label: l10n.adminMaintenanceViewTask,
                        onPressed:
                            () => context.go(
                              AdminOpsView.tasksLocation(filter: 'running'),
                            ),
                      ),
                    ],
                  ],
                );
                final button = DesktopButton(
                  label: action.title(l10n),
                  icon: action.icon,
                  variant: DesktopButtonVariant.soft,
                  busy: _busyAction == action,
                  onPressed: _busyAction == null ? () => _open(action) : null,
                );
                if (constraints.maxWidth < 720) {
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: skin.line)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [details, const SizedBox(height: 12), button],
                    ),
                  );
                }
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: skin.line)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 20),
                      button,
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DesktopUnavailableMediaPanel extends ConsumerStatefulWidget {
  const _DesktopUnavailableMediaPanel();

  @override
  ConsumerState<_DesktopUnavailableMediaPanel> createState() =>
      _DesktopUnavailableMediaPanelState();
}

class _DesktopUnavailableMediaPanelState
    extends ConsumerState<_DesktopUnavailableMediaPanel> {
  int _page = 0;
  final int _size = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = (page: _page, size: _size);
    final pageAsync = ref.watch(adminUnavailableMediaProvider(query));
    return AdminCard(
      title: l10n.adminMaintenanceUnavailableTitle,
      subtitle: l10n.adminMaintenanceUnavailableSubtitle,
      count: pageAsync.asData?.value.totalElements,
      action: DesktopButton.iconOnly(
        icon: Icons.refresh_rounded,
        tooltip: l10n.adminRefresh,
        onPressed: () => ref.invalidate(adminUnavailableMediaProvider(query)),
      ),
      child: pageAsync.when(
        loading: () => const AdminListSkeleton(),
        error:
            (error, _) => DesktopErrorView(
              message:
                  describeUserFacingError(error, l10n: l10n).displayMessage,
              onRetry:
                  () => ref.invalidate(adminUnavailableMediaProvider(query)),
              minHeightFactor: 0.15,
            ),
        data:
            (page) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminDataTable(
                  minTableWidth: 820,
                  rowCount: page.items.length,
                  emptyState: _DesktopMaintenanceEmpty(
                    message: l10n.adminMaintenanceUnavailableEmpty,
                  ),
                  columns: [
                    AdminListColumn(
                      key: 'title',
                      label: l10n.adminMaintenanceUnavailableName,
                      flex: 3,
                    ),
                    AdminListColumn(
                      key: 'source',
                      label: l10n.adminMaintenanceUnavailableSource,
                      minWidth: 180,
                    ),
                    AdminListColumn(
                      key: 'status',
                      label: l10n.adminMaintenanceUnavailableStatus,
                      minWidth: 120,
                    ),
                    AdminListColumn(
                      key: 'since',
                      label: l10n.adminMaintenanceUnavailableSince,
                      minWidth: 150,
                    ),
                    AdminListColumn(
                      key: 'confirmations',
                      label: l10n.adminMaintenanceUnavailableConfirmations,
                      minWidth: 130,
                      numeric: true,
                    ),
                  ],
                  rowCellsBuilder: (context, index) {
                    final item = page.items[index];
                    return [
                      AdminCellText(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      AdminCellText(item.librarySourceId),
                      AdminStatusTag(
                        label: item.availabilityStatus,
                        tone: AdminTagTone.error,
                      ),
                      AdminCellText(
                        _maintenanceDate(context, item.missingSince),
                      ),
                      AdminCellText('${item.missingConfirmations}'),
                    ];
                  },
                ),
                if (page.items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AdminPager(
                    page: page.page,
                    totalPages: page.totalPages,
                    summary: l10n.adminMaintenanceUnavailableTitle,
                    onPageChanged: (value) => setState(() => _page = value),
                  ),
                ],
              ],
            ),
      ),
    );
  }
}

class _DesktopShareAuditPanel extends ConsumerStatefulWidget {
  const _DesktopShareAuditPanel();

  @override
  ConsumerState<_DesktopShareAuditPanel> createState() =>
      _DesktopShareAuditPanelState();
}

class _DesktopShareAuditPanelState
    extends ConsumerState<_DesktopShareAuditPanel> {
  int _page = 0;
  final int _size = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = (page: _page, size: _size);
    final pageAsync = ref.watch(adminShareLinksProvider(query));
    return AdminCard(
      title: l10n.adminMaintenanceSharesTitle,
      subtitle: l10n.adminMaintenanceSharesSubtitle,
      count: pageAsync.asData?.value.totalElements,
      action: DesktopButton.iconOnly(
        icon: Icons.refresh_rounded,
        tooltip: l10n.adminRefresh,
        onPressed: () => ref.invalidate(adminShareLinksProvider(query)),
      ),
      child: pageAsync.when(
        loading: () => const AdminListSkeleton(),
        error:
            (error, _) => DesktopErrorView(
              message:
                  describeUserFacingError(error, l10n: l10n).displayMessage,
              onRetry: () => ref.invalidate(adminShareLinksProvider(query)),
              minHeightFactor: 0.15,
            ),
        data:
            (page) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminDataTable(
                  minTableWidth: 1040,
                  rowCount: page.items.length,
                  emptyState: _DesktopMaintenanceEmpty(
                    message: l10n.adminMaintenanceSharesEmpty,
                  ),
                  columns: [
                    AdminListColumn(
                      key: 'resource',
                      label: l10n.adminMaintenanceSharesResource,
                      flex: 3,
                    ),
                    AdminListColumn(
                      key: 'owner',
                      label: l10n.adminMaintenanceSharesOwner,
                      minWidth: 150,
                    ),
                    AdminListColumn(
                      key: 'status',
                      label: l10n.adminMaintenanceSharesStatus,
                      minWidth: 120,
                    ),
                    AdminListColumn(
                      key: 'access',
                      label: l10n.adminMaintenanceSharesAccess,
                      minWidth: 110,
                      numeric: true,
                    ),
                    AdminListColumn(
                      key: 'created',
                      label: l10n.adminMaintenanceSharesCreated,
                      minWidth: 150,
                    ),
                    AdminListColumn(
                      key: 'expires',
                      label: l10n.adminMaintenanceSharesExpires,
                      minWidth: 150,
                    ),
                  ],
                  rowCellsBuilder: (context, index) {
                    final item = page.items[index];
                    final tone = switch (item.status) {
                      'ACTIVE' => AdminTagTone.success,
                      'DISABLED' => AdminTagTone.neutral,
                      'EXPIRED' => AdminTagTone.error,
                      _ => AdminTagTone.neutral,
                    };
                    return [
                      AdminCellText(
                        item.resourceName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      AdminCellText(item.ownerUsername),
                      AdminStatusTag(
                        label: _shareStatusLabel(l10n, item.status),
                        tone: tone,
                      ),
                      AdminCellText(
                        item.maxAccessCount == null
                            ? '${item.accessCount}'
                            : '${item.accessCount}/${item.maxAccessCount}',
                      ),
                      AdminCellText(_maintenanceDate(context, item.createdAt)),
                      AdminCellText(_maintenanceDate(context, item.expiresAt)),
                    ];
                  },
                ),
                if (page.items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AdminPager(
                    page: page.page,
                    totalPages: page.totalPages,
                    summary: l10n.adminMaintenanceSharesTitle,
                    onPageChanged: (value) => setState(() => _page = value),
                  ),
                ],
              ],
            ),
      ),
    );
  }
}

class _DesktopMaintenanceEmpty extends StatelessWidget {
  const _DesktopMaintenanceEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(DesktopIcons.check, size: 22, color: skin.ok),
          const SizedBox(height: 10),
          Text(message, style: DesktopType.caption(skin.text3)),
        ],
      ),
    );
  }
}
