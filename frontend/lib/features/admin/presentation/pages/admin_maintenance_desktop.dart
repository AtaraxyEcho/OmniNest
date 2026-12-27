part of 'admin_operations_pages.dart';

class _DesktopMaintenancePage extends ConsumerWidget {
  const _DesktopMaintenancePage({this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManageGeo = permissions.contains('photo:admin');
    final canManageMedia = permissions.contains('media:library:manage');
    final canViewShares = permissions.contains('system:user:manage');
    final noPermBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'photo:admin · media:library:manage',
          style: DesktopType.numeric(skin.text3),
        ),
        if (canViewShares) ...[
          const SizedBox(height: 12),
          DesktopLink(
            label: l10n.adminMaintenanceSharesTitle,
            onPressed: () => context.go(AdminOpsView.shareLinks.location),
          ),
        ],
      ],
    );
    return _PageEntrance(
      children: [
        if (!canManageGeo && !canManageMedia)
          embedded
              ? _EmbeddedSection(
                title: l10n.adminNavMaintenance,
                subtitle: l10n.adminMaintenanceNoPermission,
                first: true,
                child: noPermBody,
              )
              : AdminCard(
                title: l10n.adminNavMaintenance,
                subtitle: l10n.adminMaintenanceNoPermission,
                child: noPermBody,
              )
        else ...[
          _DesktopMaintenanceMetrics(embedded: embedded),
          SizedBox(height: embedded ? 18 : 20),
          if (canManageGeo) ...[
            _DesktopGeoPanel(embedded: embedded),
            SizedBox(height: embedded ? 18 : 20),
          ],
          if (canManageMedia) _DesktopUnavailableMediaPanel(embedded: embedded),
        ],
      ],
    );
  }
}

class _EmbeddedSection extends StatelessWidget {
  const _EmbeddedSection({
    required this.title,
    required this.child,
    this.count,
    this.subtitle,
    this.action,
    this.first = false,
  });

  final String title;
  final int? count;
  final String? subtitle;
  final Widget? action;
  final Widget child;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: EdgeInsets.only(top: first ? 0 : 18),
      decoration:
          first
              ? null
              : BoxDecoration(
                border: Border(top: BorderSide(color: skin.line)),
              ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: title,
                    style: DesktopType.cardTitle(skin.text),
                    children: [
                      if (count != null)
                        TextSpan(
                          text: ' · $count',
                          style: DesktopType.caption(skin.text3),
                        ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (action != null) ...[const SizedBox(width: 12), action!],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: DesktopType.body(skin.text2)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _DesktopMaintenanceMetrics extends ConsumerWidget {
  const _DesktopMaintenanceMetrics({this.embedded = false});

  final bool embedded;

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

    Widget buildTile({
      required String label,
      required String value,
      required String hint,
      Color? valueColor,
      Widget? footer,
    }) {
      if (!embedded) {
        return AdminStatCard(
          label: label,
          value: value,
          hint: hint,
          valueColor: valueColor,
          footer: footer,
        );
      }
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: skin.raise,
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusMd),
          border: Border.all(color: skin.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: DesktopType.eyebrow(skin.isDark ? skin.text3 : skin.text2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: DesktopType.adminStatValue(valueColor ?? skin.text),
            ),
            const SizedBox(height: 2),
            Text(
              hint,
              style: DesktopType.secondary(skin.text3),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (footer != null) ...[const SizedBox(height: 6), footer],
          ],
        ),
      );
    }

    final cards = <Widget>[
      buildTile(
        label: l10n.adminMaintenanceUnavailableTitle,
        value: unavailable?.toString() ?? '—',
        hint: l10n.adminMaintenanceUnavailableSubtitle,
        valueColor: (unavailable ?? 0) > 0 ? skin.bad : skin.ok,
      ),
      buildTile(
        label: l10n.adminRunningTasksStat,
        value: running?.toString() ?? '—',
        hint:
            summary == null
                ? l10n.adminNotConfigured
                : '${l10n.adminQueued}: ${summary.tasks.queued}',
        footer: DesktopLink(
          label: l10n.adminMaintenanceViewTask,
          onPressed:
              () => context.go(AdminOpsView.tasksLocation(filter: 'running')),
        ),
      ),
      buildTile(
        label: l10n.adminFailedTasks,
        value: failed?.toString() ?? '—',
        hint:
            summary == null
                ? l10n.adminNotConfigured
                : '${l10n.adminTaskStatusDlq}: ${summary.tasks.dlq}',
        valueColor: (failed ?? 0) > 0 ? skin.bad : null,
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
            constraints.maxWidth >= 820
                ? 3
                : constraints.maxWidth >= 560
                ? 2
                : 1;
        final textScale =
            MediaQuery.textScalerOf(
              context,
            ).scale(1).clamp(1.0, 1.3).toDouble();
        return GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: (embedded ? 152 : 168) * textScale,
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
    _GeoAction.import => DesktopIcons.upload,
    _GeoAction.reload => DesktopIcons.retry,
    _GeoAction.backfill => DesktopIcons.pin,
    _GeoAction.motion => DesktopIcons.sparkle,
  };
}

class _DesktopGeoPanel extends ConsumerStatefulWidget {
  const _DesktopGeoPanel({this.embedded = false});

  final bool embedded;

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
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _GeoAction.values.length; i++)
          Builder(
            builder: (context) {
              final action = _GeoAction.values[i];
              return LayoutBuilder(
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
                  final border =
                      i == 0 ? null : Border(top: BorderSide(color: skin.line));
                  if (constraints.maxWidth < 720) {
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(border: border),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [details, const SizedBox(height: 12), button],
                      ),
                    );
                  }
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(border: border),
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
              );
            },
          ),
      ],
    );
    if (widget.embedded) {
      return _EmbeddedSection(
        title: l10n.adminMaintenancePhotoTitle,
        subtitle: l10n.adminMaintenancePhotoSubtitle,
        child: rows,
      );
    }
    return AdminCard(
      title: l10n.adminMaintenancePhotoTitle,
      subtitle: l10n.adminMaintenancePhotoSubtitle,
      child: rows,
    );
  }
}

class _DesktopUnavailableMediaPanel extends ConsumerStatefulWidget {
  const _DesktopUnavailableMediaPanel({this.embedded = false});

  final bool embedded;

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
    final skin = DesktopSkin.of(context);
    final query = (page: _page, size: _size);
    final pageAsync = ref.watch(adminUnavailableMediaProvider(query));
    final refreshAction = DesktopButton.iconOnly(
      icon: DesktopIcons.retry,
      tooltip: l10n.adminRefresh,
      onPressed: () => ref.invalidate(adminUnavailableMediaProvider(query)),
    );
    final body = pageAsync.when(
      loading: () => const DesktopSkeletonRows(count: 4),
      error:
          (error, _) => DesktopErrorView(
            message: describeUserFacingError(error, l10n: l10n).displayMessage,
            onRetry: () => ref.invalidate(adminUnavailableMediaProvider(query)),
            minHeightFactor: 0.15,
          ),
      data:
          (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.items.isEmpty)
                _DesktopMaintenanceEmpty(
                  message: l10n.adminMaintenanceUnavailableEmpty,
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth =
                        constraints.maxWidth < 680
                            ? 680.0
                            : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableName
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 170,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableSource
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 110,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableStatus
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 140,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableSince
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 84,
                                    child: Text(
                                      l10n.adminMaintenanceUnavailableConfirmations
                                          .toUpperCase(),
                                      textAlign: TextAlign.right,
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (var i = 0; i < page.items.length; i++)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(color: skin.line),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        page.items[i].title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.rowTitle(skin.text),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 170,
                                      child: Text(
                                        page.items[i].librarySourceId,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.mono(skin.text2),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 110,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: DesktopChip(
                                          page.items[i].availabilityStatus,
                                          tone: skin.bad,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 140,
                                      child: Text(
                                        _maintenanceDate(
                                          context,
                                          page.items[i].missingSince,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: DesktopType.numeric(skin.text3),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 84,
                                      child: Text(
                                        '${page.items[i].missingConfirmations}',
                                        textAlign: TextAlign.right,
                                        style: DesktopType.numeric(skin.text2),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                AdminPager(
                  page: page.page,
                  totalPages: page.totalPages,
                  totalItems: page.totalElements,
                  pageSize: page.size,
                  summary: l10n.adminMaintenanceUnavailableTitle,
                  onPageChanged: (value) => setState(() => _page = value),
                ),
              ],
            ],
          ),
    );
    if (widget.embedded) {
      return _EmbeddedSection(
        title: l10n.adminMaintenanceUnavailableTitle,
        subtitle: l10n.adminMaintenanceUnavailableSubtitle,
        count: pageAsync.asData?.value.totalElements,
        action: refreshAction,
        child: body,
      );
    }
    return AdminCard(
      title: l10n.adminMaintenanceUnavailableTitle,
      subtitle: l10n.adminMaintenanceUnavailableSubtitle,
      count: pageAsync.asData?.value.totalElements,
      action: refreshAction,
      child: body,
    );
  }
}

class _DesktopShareAuditPanel extends ConsumerStatefulWidget {
  const _DesktopShareAuditPanel({this.embedded = false});

  final bool embedded;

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
    final skin = DesktopSkin.of(context);
    final query = (page: _page, size: _size);
    final pageAsync = ref.watch(adminShareLinksProvider(query));
    final refreshAction = DesktopButton.iconOnly(
      icon: DesktopIcons.retry,
      tooltip: l10n.adminRefresh,
      onPressed: () => ref.invalidate(adminShareLinksProvider(query)),
    );
    final body = pageAsync.when(
      loading: () => const DesktopSkeletonRows(count: 4),
      error:
          (error, _) => DesktopErrorView(
            message: describeUserFacingError(error, l10n: l10n).displayMessage,
            onRetry: () => ref.invalidate(adminShareLinksProvider(query)),
            minHeightFactor: 0.15,
          ),
      data:
          (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.items.isEmpty)
                _DesktopMaintenanceEmpty(
                  message: l10n.adminMaintenanceSharesEmpty,
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableWidth =
                        constraints.maxWidth < 740
                            ? 740.0
                            : constraints.maxWidth;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: tableWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      l10n.adminMaintenanceSharesResource
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      l10n.adminMaintenanceSharesOwner
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 100,
                                    child: Text(
                                      l10n.adminMaintenanceSharesStatus
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 84,
                                    child: Text(
                                      l10n.adminMaintenanceSharesAccess
                                          .toUpperCase(),
                                      textAlign: TextAlign.right,
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      l10n.adminMaintenanceSharesCreated
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      l10n.adminMaintenanceSharesExpires
                                          .toUpperCase(),
                                      style: DesktopType.eyebrow(skin.text3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            for (var i = 0; i < page.items.length; i++)
                              Builder(
                                builder: (context) {
                                  final item = page.items[i];
                                  final chipTone = switch (item.status) {
                                    'ACTIVE' => skin.ok,
                                    'EXPIRED' => skin.bad,
                                    _ => skin.text3,
                                  };
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        top: BorderSide(color: skin.line),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            item.resourceName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.rowTitle(
                                              skin.text,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            item.ownerUsername,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.caption(
                                              skin.text2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 100,
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: DesktopChip(
                                              _shareStatusLabel(
                                                l10n,
                                                item.status,
                                              ),
                                              tone: chipTone,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 84,
                                          child: Text(
                                            item.maxAccessCount == null
                                                ? '${item.accessCount}'
                                                : '${item.accessCount}/${item.maxAccessCount}',
                                            textAlign: TextAlign.right,
                                            style: DesktopType.numeric(
                                              skin.text2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            _maintenanceDate(
                                              context,
                                              item.createdAt,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.numeric(
                                              skin.text3,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        SizedBox(
                                          width: 130,
                                          child: Text(
                                            _maintenanceDate(
                                              context,
                                              item.expiresAt,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: DesktopType.numeric(
                                              skin.text3,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                AdminPager(
                  page: page.page,
                  totalPages: page.totalPages,
                  totalItems: page.totalElements,
                  pageSize: page.size,
                  summary: l10n.adminMaintenanceSharesTitle,
                  onPageChanged: (value) => setState(() => _page = value),
                ),
              ],
            ],
          ),
    );
    if (widget.embedded) {
      return _EmbeddedSection(
        title: l10n.adminMaintenanceSharesTitle,
        subtitle: l10n.adminMaintenanceSharesSubtitle,
        count: pageAsync.asData?.value.totalElements,
        action: refreshAction,
        first: true,
        child: body,
      );
    }
    return AdminCard(
      title: l10n.adminMaintenanceSharesTitle,
      subtitle: l10n.adminMaintenanceSharesSubtitle,
      count: pageAsync.asData?.value.totalElements,
      action: refreshAction,
      child: body,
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

class _DesktopGeoImportDialog extends StatefulWidget {
  const _DesktopGeoImportDialog();

  @override
  State<_DesktopGeoImportDialog> createState() =>
      _DesktopGeoImportDialogState();
}

class _DesktopGeoImportDialogState extends State<_DesktopGeoImportDialog> {
  final TextEditingController _dumpDate = TextEditingController();
  final TextEditingController _sourceHash = TextEditingController();
  bool _showRequired = false;

  @override
  void dispose() {
    _dumpDate.dispose();
    _sourceHash.dispose();
    super.dispose();
  }

  void _submit() {
    final dumpDate = _dumpDate.text.trim();
    if (dumpDate.isEmpty) {
      setState(() => _showRequired = true);
      return;
    }
    closeDesktopModal(context, (
      dumpDate: dumpDate,
      sourceHash: _sourceHash.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopDialog(
      title: l10n.adminMaintenanceGeoImport,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DesktopTextField(
            controller: _dumpDate,
            autofocus: true,
            label: l10n.adminMaintenanceGeoDumpDate,
            hint: l10n.adminMaintenanceGeoDumpDateHint,
            error:
                _showRequired ? l10n.adminMaintenanceGeoDumpDateRequired : null,
            onChanged: (_) {
              if (_showRequired) setState(() => _showRequired = false);
            },
          ),
          const SizedBox(height: 12),
          DesktopTextField(
            controller: _sourceHash,
            label: l10n.adminMaintenanceGeoSourceHash,
          ),
        ],
      ),
      actions: [
        DesktopButton(
          label: l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: l10n.adminMaintenanceGeoImport,
          variant: DesktopButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
    );
  }
}

class _DesktopGeoBackfillDialog extends StatefulWidget {
  const _DesktopGeoBackfillDialog();

  @override
  State<_DesktopGeoBackfillDialog> createState() =>
      _DesktopGeoBackfillDialogState();
}

class _DesktopGeoBackfillDialogState extends State<_DesktopGeoBackfillDialog> {
  final TextEditingController _batchSize = TextEditingController();

  @override
  void dispose() {
    _batchSize.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _batchSize.text.trim();
    final parsed = raw.isEmpty ? null : int.tryParse(raw);
    closeDesktopModal(context, (batchSize: parsed?.clamp(1, 1000)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopDialog(
      title: l10n.adminMaintenanceGeoBackfill,
      content: DesktopTextField(
        controller: _batchSize,
        autofocus: true,
        label: l10n.adminMaintenanceGeoBatchSize,
        keyboardType: TextInputType.number,
      ),
      actions: [
        DesktopButton(
          label: l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label: l10n.adminMaintenanceGeoBackfill,
          variant: DesktopButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
    );
  }
}
