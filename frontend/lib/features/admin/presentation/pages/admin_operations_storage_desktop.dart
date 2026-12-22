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
