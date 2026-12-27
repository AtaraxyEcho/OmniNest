part of 'admin_operations_pages.dart';

/// 桌面存储台按样例的「用量 / 本地位置 / 外部账号」组织真实后端数据。
class AdminDesktopStorageDashboard extends ConsumerWidget {
  const AdminDesktopStorageDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final storage = ref.watch(adminStorageProvider);
    final external = ref.watch(adminExternalStorageProvider);
    final summary = ref.watch(adminConsoleControllerProvider);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManageStorage = permissions.contains('system:config:manage');
    final canManageSources = permissions.contains('media:library:manage');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          title: l10n.adminStorageUsageTitle,
          action: _DesktopRecalculateStorageButton(enabled: canManageStorage),
          child: summary.when(
            data: (value) => _DesktopStorageUsage(value.storage),
            error:
                (error, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      errorReason(error, l10n),
                      style: DesktopType.caption(DesktopSkin.of(context).bad),
                    ),
                    const SizedBox(height: 8),
                    DesktopLink(
                      label: l10n.coreRetry,
                      onPressed:
                          () => ref.invalidate(adminConsoleControllerProvider),
                    ),
                  ],
                ),
            loading: () => const _DesktopStorageUsageSkeleton(),
          ),
        ),
        const SizedBox(height: 16),
        storage.when(
          data:
              (view) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (view.trustedMounts.isNotEmpty) ...[
                    _DesktopTrustedMountsCard(
                      mounts: view.trustedMounts,
                      canManage: canManageStorage && canManageSources,
                    ),
                    const SizedBox(height: 16),
                  ],
                  AdminCard(
                    title: l10n.adminLocalStorageLocations,
                    subtitle: l10n.adminLocalStorageLocationsSubtitle,
                    action: DesktopButton(
                      label: l10n.adminStorageAddAction,
                      icon: DesktopIcons.plus,
                      variant: DesktopButtonVariant.soft,
                      onPressed:
                          canManageStorage
                              ? () => showDesktopDrawer<void>(
                                context,
                                width: 460,
                                builder:
                                    (_) => _DesktopStorageLocationDrawer(
                                      mounts: view.trustedMounts,
                                    ),
                              )
                              : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (view.locations.isEmpty)
                          _DesktopStorageEmpty(l10n.adminStorageEmptyList),
                        for (var i = 0; i < view.locations.length; i++)
                          _DesktopStorageLocationRow(
                            location: view.locations[i],
                            first: i == 0,
                            canManage: canManageStorage,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
          error:
              (error, _) => AdminCard(
                title: l10n.adminLocalStorageLocations,
                child: Text(
                  errorReason(error, l10n),
                  style: DesktopType.caption(DesktopSkin.of(context).bad),
                ),
              ),
          loading:
              () => AdminCard(
                title: l10n.adminLocalStorageLocations,
                child: const AdminListSkeleton(),
              ),
        ),
        const SizedBox(height: 16),
        _DesktopExternalAccountsCard(
          external: external,
          canManage: permissions.contains('system:config:manage'),
          canCreateAccount: permissions.contains('file:write'),
        ),
      ],
    );
  }
}

class _DesktopStorageUsageSkeleton extends StatelessWidget {
  const _DesktopStorageUsageSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DesktopSkeletonBox(width: 180, height: 54, radius: 10),
        const SizedBox(height: 14),
        const DesktopSkeletonBox(height: 14, radius: 7),
        const SizedBox(height: 12),
        Wrap(
          spacing: 24,
          runSpacing: 8,
          children: [
            for (var index = 0; index < 4; index++)
              SizedBox(
                width: 220,
                child: Row(
                  children: [
                    DesktopSkeletonBox(width: 8, height: 8, index: index),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DesktopSkeletonBox(width: 96, index: index + 1),
                    ),
                    const SizedBox(width: 18),
                    DesktopSkeletonBox(width: 52, index: index + 2),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DesktopStorageUsage extends StatefulWidget {
  const _DesktopStorageUsage(this.stats);

  final AdminStorageStats? stats;

  @override
  State<_DesktopStorageUsage> createState() => _DesktopStorageUsageState();
}

class _DesktopStorageUsageState extends State<_DesktopStorageUsage> {
  int? _hoveredIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final value = widget.stats;
    final breakdown =
        value?.categoryBreakdown
            .where((item) => item.usedBytes > 0)
            .toList(growable: false) ??
        const <AdminStorageCategoryMetric>[];
    final breakdownBytes = breakdown.fold<int>(
      0,
      (total, item) => total + item.usedBytes,
    );
    final scale = breakdownBytes <= 0 ? 1 : breakdownBytes;
    final segments = <DesktopChartSegment>[
      for (final item in breakdown)
        DesktopChartSegment(
          flex:
              ((item.usedBytes / scale) * 10000)
                  .round()
                  .clamp(1, 10000)
                  .toInt(),
          color: _categoryColor(item.category),
          label: _categoryLabel(l10n, item.category),
          valueLabel: formatFileSize(item.usedBytes),
          percentLabel: '${(item.usedBytes / scale * 100).toStringAsFixed(1)}%',
        ),
    ];
    final animationsDisabled = MediaQuery.disableAnimationsOf(context);
    final usedParts = formatFileSize(value?.usedBytes ?? 0).split(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              value == null ? '—' : usedParts.first,
              style: DesktopType.adminStatValue(skin.text),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text(
                value == null
                    ? l10n.adminStorageUsageTotal
                    : '${usedParts.skip(1).join(' ')} · ${l10n.adminStorageUsageTotal}',
                style: DesktopType.caption(skin.text3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        DesktopInteractiveSegmentedBar(
          segments: segments,
          trackColor: skin.raise3,
          height: 14,
          borderRadius: 8,
          hoveredIndex: _hoveredIndex,
          onHoverChanged: (index) {
            if (_hoveredIndex != index) {
              setState(() => _hoveredIndex = index);
            }
          },
        ),
        if (breakdown.isEmpty) ...[
          const SizedBox(height: 10),
          Text(
            l10n.desktopStorageNoBreakdown,
            style: DesktopType.caption(skin.text3),
          ),
        ] else ...[
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final cellWidth = (constraints.maxWidth - 24) / 2;
              return Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < breakdown.length; i++)
                    SizedBox(
                      width: cellWidth,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.basic,
                        onEnter: (_) {
                          if (_hoveredIndex != i) {
                            setState(() => _hoveredIndex = i);
                          }
                        },
                        onExit: (_) {
                          if (_hoveredIndex == i) {
                            setState(() => _hoveredIndex = null);
                          }
                        },
                        child: AnimatedOpacity(
                          opacity:
                              _hoveredIndex == null || _hoveredIndex == i
                                  ? 1.0
                                  : 0.4,
                          duration:
                              animationsDisabled
                                  ? Duration.zero
                                  : const Duration(milliseconds: 140),
                          alwaysIncludeSemantics: true,
                          child: _StorageUsageCount(
                            label: _categoryLabel(l10n, breakdown[i].category),
                            amount: formatFileSize(breakdown[i].usedBytes),
                            color: _categoryColor(breakdown[i].category),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Color _categoryColor(String category) => switch (category) {
    'video' => DesktopPalette.storageVideo,
    'photos' => DesktopPalette.storagePhotos,
    'music' => DesktopPalette.storageMusic,
    'docs' => DesktopPalette.storageDocuments,
    _ => DesktopPalette.kindText,
  };

  String _categoryLabel(AppLocalizations l10n, String category) =>
      switch (category) {
        'video' => l10n.desktopStorageVideo,
        'photos' => l10n.desktopStoragePhotos,
        'music' => l10n.desktopStorageMusic,
        'docs' => l10n.desktopStorageDocuments,
        _ => l10n.filesCategoryOther,
      };
}

class _StorageUsageCount extends StatelessWidget {
  const _StorageUsageCount({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: DesktopType.caption(skin.text2))),
        const SizedBox(width: 8),
        Text(amount, style: DesktopType.numeric(skin.text3)),
      ],
    );
  }
}

class _DesktopStorageEmpty extends StatelessWidget {
  const _DesktopStorageEmpty(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(message, style: DesktopType.caption(skin.text3)),
      ),
    );
  }
}

class _DesktopStorageLocationRow extends ConsumerStatefulWidget {
  const _DesktopStorageLocationRow({
    required this.location,
    required this.first,
    required this.canManage,
  });

  final AdminStorageLocation location;
  final bool first;
  final bool canManage;

  @override
  ConsumerState<_DesktopStorageLocationRow> createState() =>
      _DesktopStorageLocationRowState();
}

class _DesktopStorageLocationRowState
    extends ConsumerState<_DesktopStorageLocationRow> {
  bool _probing = false;

  Future<void> _probeLocation() async {
    if (_probing) return;
    setState(() => _probing = true);
    final l10n = AppLocalizations.of(context);
    try {
      final result = await ref
          .read(adminOperationsActionsProvider)
          .probeStorageLocation(widget.location.id);
      if (!mounted) return;
      final feedback =
          result.reachable
              ? l10n.adminStorageProbeReachable(result.latencyMs)
              : l10n.adminStorageProbeUnreachable(
                result.message.isNotEmpty
                    ? result.message
                    : healthStatusLabel(l10n, result.healthStatus),
              );
      showOmniFeedback(
        context,
        feedback,
        severity:
            result.reachable
                ? OmniFeedbackSeverity.success
                : OmniFeedbackSeverity.error,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.adminStorageProbeUnreachable(errorReason(error, l10n)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = widget.location;
    final first = widget.first;
    final canManage = widget.canManage;
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final healthy = _storageHealthy(location);
    return DesktopHover(
      builder:
          (context, hovered) => GestureDetector(
            onTap:
                () => _showStorageLocationDetail(
                  context,
                  ref,
                  l10n,
                  location,
                  canManage: canManage,
                ),
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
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
                      color: skin.raise2,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      location.isRemote
                          ? DesktopIcons.cloud
                          : DesktopIcons.server,
                      size: 15,
                      color: location.isRemote ? skin.accent : skin.text3,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          location.name,
                          style: DesktopType.rowTitle(skin.text),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${location.mountKey}:${location.relativeRoot}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.mono(skin.text3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _DesktopStorageTag(
                    label: providerTypeLabel(l10n, location.providerType),
                    tone: location.isRemote ? skin.accent : skin.text2,
                  ),
                  if (location.isS3External) ...[
                    const SizedBox(width: 6),
                    _DesktopStorageTag(
                      label:
                          location.directAccessible
                              ? l10n.adminStorageDirectPlayTag
                              : l10n.adminStorageProxyPlayTag,
                      tone: location.directAccessible ? skin.ok : skin.text3,
                    ),
                  ],
                  const SizedBox(width: 6),
                  _DesktopStorageTag(
                    label: scopeTypeLabel(l10n, location.scopeType),
                    tone: skin.text2,
                  ),
                  const SizedBox(width: 6),
                  _DesktopStorageTag(
                    label: healthStatusLabel(l10n, location.healthStatus),
                    tone: healthy ? skin.ok : skin.warn,
                  ),
                  if (canManage) ...[
                    const SizedBox(width: 8),
                    DesktopButton(
                      label: l10n.adminStorageProbeAction,
                      icon: DesktopIcons.retry,
                      variant: DesktopButtonVariant.soft,
                      busy: _probing,
                      onPressed:
                          _probing ? null : () => unawaited(_probeLocation()),
                    ),
                    const SizedBox(width: 6),
                    DesktopButton(
                      label:
                          location.enabled
                              ? l10n.adminStorageDisableAction
                              : l10n.adminStorageEnableAction,
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          () => _toggleStorageLocation(
                            context,
                            ref,
                            l10n,
                            location,
                            enabled: !location.enabled,
                          ),
                    ),
                    const SizedBox(width: 4),
                    DesktopIconButton(
                      icon: DesktopIcons.trash,
                      size: 28,
                      iconSize: 14,
                      color: skin.bad,
                      tooltip: l10n.adminStorageDeleteAction,
                      onPressed:
                          () => _deleteStorageLocation(
                            context,
                            ref,
                            l10n,
                            location,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
    );
  }
}

class _DesktopStorageTag extends StatelessWidget {
  const _DesktopStorageTag({required this.label, required this.tone});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.1),
        border: Border.all(color: tone.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
      ),
      child: Text(label, style: DesktopType.chip(skin.text2)),
    );
  }
}

class _DesktopExternalAccountsCard extends ConsumerWidget {
  const _DesktopExternalAccountsCard({
    required this.external,
    required this.canManage,
    required this.canCreateAccount,
  });

  final AsyncValue<AdminExternalStorageView> external;
  final bool canManage;
  final bool canCreateAccount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final apps = ref.watch(adminConnectorOAuthAppsProvider);
    return AdminCard(
      title: l10n.adminExternalStorageIntegration,
      subtitle: l10n.adminOAuthAppsSubtitle,
      action:
          canManage && canCreateAccount
              ? DesktopButton(
                label: l10n.filesAddExternalStorage,
                icon: DesktopIcons.plus,
                variant: DesktopButtonVariant.soft,
                onPressed:
                    () => unawaited(
                      showAdminCreateExternalStorageDialog(
                        context,
                        desktop: true,
                      ),
                    ),
              )
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.adminOAuthAppsTitle,
            style: DesktopType.rowTitle(skin.text),
          ),
          const SizedBox(height: 8),
          apps.when(
            data: (items) {
              return Column(
                children: [
                  for (var i = 0; i < _desktopOAuthProviders.length; i++)
                    _DesktopOAuthProviderRow(
                      connectorCode: _desktopOAuthProviders[i].$1,
                      providerName: _desktopOAuthProviders[i].$2,
                      app:
                          items
                              .where(
                                (item) =>
                                    item.connectorCode ==
                                    _desktopOAuthProviders[i].$1,
                              )
                              .firstOrNull,
                      first: i == 0,
                      canManage: canManage,
                    ),
                ],
              );
            },
            error:
                (error, _) => Text(
                  errorReason(error, l10n),
                  style: DesktopType.caption(skin.bad),
                ),
            loading: () => const AdminListSkeleton(),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.adminConnectionList,
            style: DesktopType.rowTitle(skin.text),
          ),
          const SizedBox(height: 8),
          external.when(
            data: (view) {
              if (view.items.isEmpty) {
                return _DesktopStorageEmpty(l10n.adminNoExternalStorage);
              }
              return Column(
                children: [
                  for (var i = 0; i < view.items.length; i++)
                    _DesktopExternalStorageRow(
                      item: view.items[i],
                      first: i == 0,
                      canManage: canManage,
                    ),
                ],
              );
            },
            error:
                (error, _) => Text(
                  errorReason(error, l10n),
                  style: DesktopType.caption(skin.bad),
                ),
            loading: () => const AdminListSkeleton(),
          ),
        ],
      ),
    );
  }
}

class _DesktopOAuthProviderRow extends ConsumerWidget {
  const _DesktopOAuthProviderRow({
    required this.connectorCode,
    required this.providerName,
    required this.app,
    required this.first,
    required this.canManage,
  });

  final String connectorCode;
  final String providerName;
  final AdminConnectorOAuthApp? app;
  final bool first;
  final bool canManage;

  Future<void> _deleteOAuthApp(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopConfirm(
      context,
      title: l10n.adminOAuthDeleteTitle(providerName),
      message: l10n.adminOAuthDeleteMessage(providerName),
      confirmLabel: l10n.adminStorageDeleteAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .deleteConnectorOAuthApp(connectorCode);
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        l10n.adminOAuthDeleted(providerName),
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!context.mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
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
                    color: skin.raise2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(DesktopIcons.cloud, size: 15, color: skin.text3),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        providerName,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        app?.clientId ?? l10n.adminOAuthNotConfigured,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            app == null
                                ? DesktopType.caption(skin.text3)
                                : DesktopType.mono(skin.text3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _DesktopStorageTag(
                  label:
                      app == null
                          ? l10n.adminOAuthNotConfigured
                          : app?.enabled == true
                          ? l10n.adminEnabled
                          : l10n.adminDisabled,
                  tone: app?.enabled == true ? skin.ok : skin.text3,
                ),
                const SizedBox(width: 8),
                DesktopButton(
                  label: app == null ? l10n.adminConfigure : l10n.adminEdit,
                  variant: DesktopButtonVariant.soft,
                  onPressed:
                      canManage
                          ? () => _showOAuthAppDialog(
                            context,
                            connectorCode: connectorCode,
                            existingApp: app,
                          )
                          : null,
                ),
                if (canManage && app != null) ...[
                  const SizedBox(width: 4),
                  DesktopIconButton(
                    icon: DesktopIcons.trash,
                    size: 28,
                    iconSize: 14,
                    color: skin.bad,
                    tooltip: l10n.adminStorageDeleteAction,
                    onPressed: () => unawaited(_deleteOAuthApp(context, ref)),
                  ),
                ],
              ],
            ),
          ),
    );
  }
}

class _DesktopExternalStorageRow extends ConsumerWidget {
  const _DesktopExternalStorageRow({
    required this.item,
    required this.first,
    required this.canManage,
  });

  final AdminExternalStorageItem item;
  final bool first;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final active = item.status == 'ACTIVE';
    return DesktopHover(
      builder:
          (context, hovered) => Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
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
                    color: skin.raise2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    DesktopIcons.cloud,
                    size: 15,
                    color: active ? skin.ok : skin.text3,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayName,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.provider} · ${item.updatedAt}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _DesktopStorageTag(
                  label: active ? l10n.adminEnabled : l10n.adminDisabled,
                  tone: active ? skin.ok : skin.text3,
                ),
                const SizedBox(width: 8),
                DesktopButton(
                  label: active ? l10n.adminDeactivate : l10n.adminActivate,
                  variant: DesktopButtonVariant.ghost,
                  onPressed:
                      canManage
                          ? () => ref
                              .read(adminOperationsActionsProvider)
                              .updateExternalStorageStatus(
                                item.id,
                                active ? 'DISABLED' : 'ACTIVE',
                              )
                          : null,
                ),
              ],
            ),
          ),
    );
  }
}

/// 桌面端存储页的可信挂载点卡片与用量重算按钮。
///
/// 独立拆出以控制 `admin_operations_storage_desktop.dart` 体积，同时将后端
/// 可信挂载点「启用媒体库 / 自动入库 / 扫描全部」与「重算存储」能力完整接入
/// 桌面静谧视觉系统（零旧版 Workstation 控件）。
class _DesktopRecalculateStorageButton extends ConsumerStatefulWidget {
  const _DesktopRecalculateStorageButton({required this.enabled});

  final bool enabled;

  @override
  ConsumerState<_DesktopRecalculateStorageButton> createState() =>
      _DesktopRecalculateStorageButtonState();
}

class _DesktopRecalculateStorageButtonState
    extends ConsumerState<_DesktopRecalculateStorageButton> {
  bool _running = false;

  Future<void> _run() async {
    if (_running || !widget.enabled) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _running = true);
    try {
      final count =
          await ref.read(adminOperationsActionsProvider).recalculateStorage();
      if (!mounted) return;
      ref.invalidate(adminConsoleControllerProvider);
      showOmniFeedback(
        context,
        l10n.adminRecalculateDone(count),
        severity: OmniFeedbackSeverity.success,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DesktopButton(
      label: l10n.adminRecalculate,
      icon: DesktopIcons.restore,
      variant: DesktopButtonVariant.ghost,
      busy: _running,
      onPressed: widget.enabled && !_running ? _run : null,
    );
  }
}

class _DesktopTrustedMountsCard extends ConsumerStatefulWidget {
  const _DesktopTrustedMountsCard({
    required this.mounts,
    required this.canManage,
  });

  final List<AdminTrustedMount> mounts;
  final bool canManage;

  @override
  ConsumerState<_DesktopTrustedMountsCard> createState() =>
      _DesktopTrustedMountsCardState();
}

class _DesktopTrustedMountsCardState
    extends ConsumerState<_DesktopTrustedMountsCard> {
  String? _busyMountKey;
  String? _scanningMountKey;

  Future<void> _provision(
    AdminTrustedMount mount, {
    required bool enabled,
    required bool autoImport,
  }) async {
    if (_busyMountKey != null) return;
    final l10n = AppLocalizations.of(context);
    final wasEnabled =
        _resolveMountLibraryState(
          mountKey: mount.mountKey,
          locations:
              ref.read(videoStorageLocationsProvider).asData?.value ?? const [],
          sources:
              ref.read(videoLibrarySourcesProvider).asData?.value ?? const [],
        ).enabled;
    setState(() => _busyMountKey = mount.mountKey);
    try {
      await ref
          .read(videoLibrarySourceActionsProvider)
          .provisionMountLibrary(
            mountKey: mount.mountKey,
            enabled: enabled,
            autoImport: autoImport,
          );
      if (!mounted) return;
      ref.read(adminOperationsActionsProvider).scheduleStorageRelatedRefresh();
      if (enabled && !wasEnabled) {
        showOmniFeedback(
          context,
          l10n.adminMountLibraryProvisionSuccess,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        '${l10n.adminMountLibraryProvisionFailed}: '
        '${userFacingErrorText(error, l10n: l10n)}',
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _busyMountKey = null);
    }
  }

  Future<void> _scanAll(
    AdminTrustedMount mount,
    _MountLibraryState state,
  ) async {
    if (_scanningMountKey != null || state.sourceIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _scanningMountKey = mount.mountKey);
    try {
      final result = await ref
          .read(videoLibrarySourceActionsProvider)
          .scanAll(state.sourceIds);
      if (!mounted) return;
      if (result.failed == 0) {
        showOmniFeedback(
          context,
          l10n.adminMountLibraryScanAllSuccess(result.success),
          severity: OmniFeedbackSeverity.success,
        );
      } else {
        final lastError =
            result.lastError == null
                ? ''
                : ' · ${userFacingErrorText(Exception(result.lastError), l10n: l10n)}';
        showOmniFeedback(
          context,
          '${l10n.adminMountLibraryScanAllPartial(result.success, result.failed)}$lastError',
          severity: OmniFeedbackSeverity.warning,
        );
      }
    } finally {
      if (mounted) setState(() => _scanningMountKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locations =
        ref.watch(videoStorageLocationsProvider).asData?.value ??
        const <VideoStorageLocation>[];
    final sources =
        ref.watch(videoLibrarySourcesProvider).asData?.value ??
        const <VideoLibrarySource>[];
    return AdminCard(
      title: l10n.adminTrustedMountsTitle,
      subtitle: l10n.adminTrustedMountsSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.mounts.isEmpty)
            _DesktopStorageEmpty(l10n.adminTrustedMountsEmpty)
          else
            for (var i = 0; i < widget.mounts.length; i++)
              _DesktopTrustedMountRow(
                mount: widget.mounts[i],
                first: i == 0,
                state: _resolveMountLibraryState(
                  mountKey: widget.mounts[i].mountKey,
                  locations: locations,
                  sources: sources,
                ),
                canManage: widget.canManage,
                busy: _busyMountKey == widget.mounts[i].mountKey,
                scanning: _scanningMountKey == widget.mounts[i].mountKey,
                onEnableChanged: (value) {
                  final current = _resolveMountLibraryState(
                    mountKey: widget.mounts[i].mountKey,
                    locations: locations,
                    sources: sources,
                  );
                  _provision(
                    widget.mounts[i],
                    enabled: value,
                    autoImport: current.autoImport,
                  );
                },
                onAutoImportChanged:
                    (value) => _provision(
                      widget.mounts[i],
                      enabled: true,
                      autoImport: value,
                    ),
                onScanAll:
                    () => _scanAll(
                      widget.mounts[i],
                      _resolveMountLibraryState(
                        mountKey: widget.mounts[i].mountKey,
                        locations: locations,
                        sources: sources,
                      ),
                    ),
              ),
        ],
      ),
    );
  }
}

class _DesktopTrustedMountRow extends StatelessWidget {
  const _DesktopTrustedMountRow({
    required this.mount,
    required this.first,
    required this.state,
    required this.canManage,
    required this.busy,
    required this.scanning,
    required this.onEnableChanged,
    required this.onAutoImportChanged,
    required this.onScanAll,
  });

  final AdminTrustedMount mount;
  final bool first;
  final _MountLibraryState state;
  final bool canManage;
  final bool busy;
  final bool scanning;
  final ValueChanged<bool> onEnableChanged;
  final ValueChanged<bool> onAutoImportChanged;
  final VoidCallback onScanAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final canToggle = canManage && mount.available && !busy;
    final statusLabel =
        state.isPartial
            ? l10n.adminMountLibraryStatusPartial
            : state.enabled
            ? l10n.adminMountLibraryStatusOn
            : l10n.adminMountLibraryStatusOff;
    final statusTone =
        state.isPartial
            ? skin.warn
            : state.enabled
            ? skin.ok
            : skin.text3;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: skin.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      mount.available
                          ? skin.ok.withValues(alpha: 0.14)
                          : skin.raise2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  DesktopIcons.server,
                  size: 15,
                  color: mount.available ? skin.ok : skin.text3,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mount.displayName,
                      style: DesktopType.rowTitle(skin.text),
                    ),
                    const SizedBox(height: 2),
                    Text(mount.mountKey, style: DesktopType.mono(skin.text3)),
                  ],
                ),
              ),
              _DesktopStorageTag(
                label: healthStatusLabel(
                  l10n,
                  mount.available ? 'AVAILABLE' : 'UNAVAILABLE',
                ),
                tone: mount.available ? skin.ok : skin.warn,
              ),
              const SizedBox(width: 6),
              _DesktopStorageTag(label: statusLabel, tone: statusTone),
              const SizedBox(width: 10),
              DesktopButton(
                label: l10n.adminMountLibraryScanAll,
                icon: DesktopIcons.search,
                variant: DesktopButtonVariant.ghost,
                busy: scanning,
                onPressed:
                    canManage &&
                            mount.available &&
                            state.provisioned &&
                            state.sourceIds.isNotEmpty &&
                            !busy &&
                            !scanning
                        ? onScanAll
                        : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 44),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final root in _mountCatalogSlots)
                      _DesktopStorageTag(
                        label: '${_mountCatalogLabel(l10n, root)} /$root',
                        tone:
                            state.presentRoots.contains(root)
                                ? skin.accent
                                : skin.text3,
                      ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.adminMountLibraryEnable,
                      style: DesktopType.caption(skin.text2),
                    ),
                    const SizedBox(width: 8),
                    IgnorePointer(
                      ignoring: !canToggle,
                      child: Opacity(
                        opacity: canToggle ? 1.0 : 0.45,
                        alwaysIncludeSemantics: true,
                        child: DesktopToggle(
                          label: l10n.adminMountLibraryEnable,
                          value: state.isPartial ? false : state.enabled,
                          onChanged: onEnableChanged,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.adminMountLibraryAutoImport,
                      style: DesktopType.caption(skin.text2),
                    ),
                    const SizedBox(width: 8),
                    IgnorePointer(
                      ignoring: !(canToggle && state.enabled),
                      child: Opacity(
                        opacity: canToggle && state.enabled ? 1.0 : 0.45,
                        alwaysIncludeSemantics: true,
                        child: DesktopToggle(
                          label: l10n.adminMountLibraryAutoImport,
                          value: state.autoImport,
                          onChanged: onAutoImportChanged,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopStorageLocationDrawer extends ConsumerStatefulWidget {
  const _DesktopStorageLocationDrawer({required this.mounts});

  final List<AdminTrustedMount> mounts;

  @override
  ConsumerState<_DesktopStorageLocationDrawer> createState() =>
      _DesktopStorageLocationDrawerState();
}

class _DesktopStorageLocationDrawerState
    extends ConsumerState<_DesktopStorageLocationDrawer> {
  final _nameController = TextEditingController();
  final _relativeRootController = TextEditingController(text: '.');
  final _presignTtlController = TextEditingController(text: '7200');
  String _providerType = 'LOCAL_FILESYSTEM';
  String? _mountKey;
  String? _externalAccountId;
  bool _directAccessible = true;
  String _scopeType = 'SYSTEM';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onChanged);
    _relativeRootController.addListener(_onChanged);
    _presignTtlController.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _nameController.removeListener(_onChanged);
    _relativeRootController.removeListener(_onChanged);
    _presignTtlController.removeListener(_onChanged);
    _nameController.dispose();
    _relativeRootController.dispose();
    _presignTtlController.dispose();
    super.dispose();
  }

  bool get _isRemote =>
      _providerType == 'S3_EXTERNAL' || _providerType == 'RCLONE_EXTERNAL';

  bool get _isS3External => _providerType == 'S3_EXTERNAL';

  int? _parsedPresignTtl() {
    final parsed = int.tryParse(_presignTtlController.text.trim());
    if (parsed == null || parsed < 300 || parsed > 21600) {
      return null;
    }
    return parsed;
  }

  Future<void> _save({String? mountKey, String? externalAccountId}) async {
    if (_nameController.text.trim().isEmpty) return;
    final scopeId =
        _scopeType == 'USER'
            ? ref.read(authSessionProvider).value?.user?.id
            : null;
    if (_scopeType == 'USER' && scopeId == null) return;
    final relativeRoot =
        _relativeRootController.text.trim().isEmpty
            ? '.'
            : _relativeRootController.text.trim();
    final presignTtl = _isS3External ? (_parsedPresignTtl() ?? 7200) : null;
    setState(() => _saving = true);
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .createStorageLocation(
            name: _nameController.text.trim(),
            mountKey: _isRemote ? '' : (mountKey ?? ''),
            relativeRoot: _isRemote ? relativeRoot : '.',
            scopeType: _scopeType,
            scopeId: scopeId,
            providerType: _providerType,
            externalAccountId: _isRemote ? externalAccountId : null,
            directAccessible: _isS3External ? _directAccessible : null,
            presignTtlSeconds: presignTtl,
          );
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).adminStorageCreated,
        severity: OmniFeedbackSeverity.success,
      );
      closeDesktopModal(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        errorReason(error, AppLocalizations.of(context)),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final availableMounts = widget.mounts
        .where((mount) => mount.available)
        .toList(growable: false);
    final mountKey = _mountKey ?? availableMounts.firstOrNull?.mountKey;
    final sessionUser = ref.watch(authSessionProvider).value?.user;
    final userId = sessionUser?.id;
    final canCreateExternalAccount =
        sessionUser?.permissions.contains('file:write') ?? false;
    final externalAsync = ref.watch(adminExternalStorageProvider);
    final externalItems =
        externalAsync.asData?.value.items ?? const <AdminExternalStorageItem>[];
    final matchingExternalAccounts = externalItems
        .where((item) {
          if (item.status.toUpperCase() != 'ACTIVE') return false;
          if (userId != null && item.ownerUserId != userId) return false;
          final provider = item.provider.trim().toUpperCase();
          final isS3 = provider == 'S3' || provider == 'MINIO';
          return _isS3External ? isS3 : !isS3;
        })
        .toList(growable: false);
    final selectedExternalAccountId =
        matchingExternalAccounts.any((item) => item.id == _externalAccountId)
            ? _externalAccountId
            : matchingExternalAccounts.firstOrNull?.id;
    final hasValidSource =
        _isRemote ? selectedExternalAccountId != null : mountKey != null;
    final ttlValid = !_isS3External || _parsedPresignTtl() != null;

    return DesktopDrawerFrame(
      title: l10n.adminStorageAddLocation,
      eyebrow: l10n.adminStorageSectionLabel,
      footer: Wrap(
        spacing: 8,
        children: [
          DesktopButton(
            label: l10n.coreCancel,
            onPressed: _saving ? null : () => closeDesktopModal(context),
          ),
          DesktopButton(
            label: l10n.adminStorageMountAction,
            variant: DesktopButtonVariant.primary,
            busy: _saving,
            onPressed:
                _saving ||
                        !hasValidSource ||
                        !ttlValid ||
                        _nameController.text.trim().isEmpty ||
                        (_scopeType == 'USER' && userId == null)
                    ? null
                    : () => _save(
                      mountKey: mountKey,
                      externalAccountId: selectedExternalAccountId,
                    ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: skin.raise,
              border: Border.all(color: skin.line),
              borderRadius: BorderRadius.circular(DesktopMetrics.radius),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(DesktopIcons.info, size: 15, color: skin.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.adminStorageAddLocationHint,
                    style: DesktopType.caption(skin.text2),
                  ),
                ),
              ],
            ),
          ),
          Text(
            l10n.adminStorageProviderLabel,
            style: DesktopType.fieldLabel(skin.text2),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DesktopChipButton(
                label: providerTypeLabel(l10n, 'LOCAL_FILESYSTEM'),
                selected: _providerType == 'LOCAL_FILESYSTEM',
                onTap:
                    () => setState(() {
                      _providerType = 'LOCAL_FILESYSTEM';
                      _externalAccountId = null;
                    }),
              ),
              DesktopChipButton(
                label: providerTypeLabel(l10n, 'S3_EXTERNAL'),
                selected: _providerType == 'S3_EXTERNAL',
                onTap:
                    () => setState(() {
                      _providerType = 'S3_EXTERNAL';
                      _externalAccountId = null;
                    }),
              ),
              DesktopChipButton(
                label: providerTypeLabel(l10n, 'RCLONE_EXTERNAL'),
                selected: _providerType == 'RCLONE_EXTERNAL',
                onTap:
                    () => setState(() {
                      _providerType = 'RCLONE_EXTERNAL';
                      _externalAccountId = null;
                    }),
              ),
            ],
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            controller: _nameController,
            label: l10n.adminStorageDisplayName,
            hint: l10n.adminStorageNameHint,
            required: true,
            autofocus: true,
          ),
          const SizedBox(height: 14),
          if (!_isRemote) ...[
            Text(
              l10n.adminStorageColumnMountKey,
              style: DesktopType.fieldLabel(skin.text2),
            ),
            const SizedBox(height: 6),
            if (availableMounts.isEmpty)
              Text(
                l10n.adminTrustedMountsEmpty,
                style: DesktopType.caption(skin.text3),
              )
            else
              DesktopSelect<String>(
                value: mountKey!,
                options: [
                  for (final mount in availableMounts)
                    DesktopSelectOption(
                      value: mount.mountKey,
                      label: mount.displayName,
                      hint: mount.mountKey,
                    ),
                ],
                onChanged: (value) => setState(() => _mountKey = value),
              ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.adminStorageExternalAccount,
                    style: DesktopType.fieldLabel(skin.text2),
                  ),
                ),
                if (canCreateExternalAccount)
                  DesktopLink(
                    label: l10n.filesAddExternalStorage,
                    onPressed: () async {
                      final createdId =
                          await showAdminCreateExternalStorageDialog(
                            context,
                            desktop: true,
                            initialProvider: _isS3External ? 'S3' : 'WEBDAV',
                          );
                      if (!mounted || createdId == null || createdId.isEmpty) {
                        return;
                      }
                      setState(() => _externalAccountId = createdId);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (externalAsync.isLoading && externalAsync.asData == null)
              const DesktopSkeletonBox(height: 40)
            else if (externalAsync.hasError && externalAsync.asData == null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      errorReason(externalAsync.error!, l10n),
                      style: DesktopType.caption(skin.bad),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DesktopLink(
                    label: l10n.coreRetry,
                    onPressed:
                        () => ref.invalidate(adminExternalStorageProvider),
                  ),
                ],
              )
            else if (matchingExternalAccounts.isEmpty)
              Text(
                l10n.adminStorageExternalAccountEmpty,
                style: DesktopType.caption(skin.text3),
              )
            else
              DesktopSelect<String>(
                value: selectedExternalAccountId!,
                options: [
                  for (final account in matchingExternalAccounts)
                    DesktopSelectOption(
                      value: account.id,
                      label: account.displayName,
                      hint: account.provider,
                    ),
                ],
                onChanged:
                    (value) => setState(() => _externalAccountId = value),
              ),
            const SizedBox(height: 14),
            DesktopTextField(
              controller: _relativeRootController,
              label: l10n.adminStorageFieldPath,
              hint: l10n.adminStorageRelativeRootHint,
            ),
          ],
          if (_isS3External) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.adminStorageDirectAccessible,
                    style: DesktopType.fieldLabel(skin.text),
                  ),
                ),
                DesktopToggle(
                  label: l10n.adminStorageDirectAccessible,
                  value: _directAccessible,
                  onChanged:
                      (value) => setState(() => _directAccessible = value),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: skin.raise,
                border: Border.all(color: skin.line),
                borderRadius: BorderRadius.circular(DesktopMetrics.radius),
              ),
              child: Text(
                l10n.adminStorageDirectAccessibleHint,
                style: DesktopType.caption(skin.text3),
              ),
            ),
            const SizedBox(height: 12),
            DesktopTextField(
              controller: _presignTtlController,
              label: l10n.adminStoragePresignTtlSeconds,
              hint: l10n.adminStoragePresignTtlHint,
              keyboardType: TextInputType.number,
              error: ttlValid ? null : l10n.adminStoragePresignTtlHint,
            ),
          ],
          const SizedBox(height: 14),
          Text(
            l10n.adminStorageVisibleTo,
            style: DesktopType.fieldLabel(skin.text2),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DesktopChipButton(
                label: l10n.adminStorageScopeEveryone,
                selected: _scopeType == 'SYSTEM',
                onTap: () => setState(() => _scopeType = 'SYSTEM'),
              ),
              DesktopChipButton(
                label: l10n.adminStorageScopeOneUser,
                selected: _scopeType == 'USER',
                onTap: () => setState(() => _scopeType = 'USER'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
