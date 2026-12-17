part of 'admin_operations_pages.dart';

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
