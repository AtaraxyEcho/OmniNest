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
                    Text(
                      mount.mountKey,
                      style: DesktopType.mono(skin.text3),
                    ),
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
  String? _mountKey;
  String _scopeType = 'SYSTEM';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onChanged);
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _nameController.removeListener(_onChanged);
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save(String mountKey) async {
    if (_nameController.text.trim().isEmpty) return;
    final scopeId =
        _scopeType == 'USER'
            ? ref.read(authSessionProvider).value?.user?.id
            : null;
    if (_scopeType == 'USER' && scopeId == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .createStorageLocation(
            name: _nameController.text.trim(),
            mountKey: mountKey,
            relativeRoot: '.',
            scopeType: _scopeType,
            scopeId: scopeId,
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
    final userId = ref.watch(authSessionProvider).value?.user?.id;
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
                        mountKey == null ||
                        _nameController.text.trim().isEmpty ||
                        (_scopeType == 'USER' && userId == null)
                    ? null
                    : () => _save(mountKey),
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
          DesktopTextField(
            controller: _nameController,
            label: l10n.adminStorageDisplayName,
            hint: l10n.adminStorageNameHint,
            required: true,
            autofocus: true,
          ),
          const SizedBox(height: 14),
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
