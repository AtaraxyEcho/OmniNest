part of 'admin_operations_pages.dart';

/// 样例 `AdminIdentity.tsx:197-201` 与 `polish.css:57-59` 的分组权限编辑卡片（`.perm-group.edit`）：
/// 替代旧版树形选择器，按业务模块分卡展示勾选行与一键全选/清空。
class _DesktopPermissionGroupsEditor extends StatelessWidget {
  const _DesktopPermissionGroupsEditor({
    required this.permissions,
    required this.selected,
    required this.onTogglePermission,
    required this.onToggleModule,
  });

  final List<AdminPermissionDetail> permissions;
  final Set<String> selected;
  final ValueChanged<AdminPermissionDetail> onTogglePermission;
  final ValueChanged<String> onToggleModule;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';

    final groups = <String, List<AdminPermissionDetail>>{};
    for (final permission in permissions) {
      groups.putIfAbsent(permission.module, () => []).add(permission);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in groups.entries) ...[
          _DesktopPermissionGroupCard(
            moduleLabel: adminPermissionModuleLabel(l10n, entry.key),
            items: entry.value,
            selected: selected,
            isZh: isZh,
            onTogglePermission: onTogglePermission,
            onToggleModule: () => onToggleModule(entry.key),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          isZh
              ? '写入、管理类权限会自动包含同域读取访问能力。'
              : 'Write, admin and manage permissions automatically include read access to the same area.',
          style: DesktopType.caption(skin.text3),
        ),
      ],
    );
  }
}

class _DesktopPermissionGroupCard extends StatelessWidget {
  const _DesktopPermissionGroupCard({
    required this.moduleLabel,
    required this.items,
    required this.selected,
    required this.isZh,
    required this.onTogglePermission,
    required this.onToggleModule,
  });

  final String moduleLabel;
  final List<AdminPermissionDetail> items;
  final Set<String> selected;
  final bool isZh;
  final ValueChanged<AdminPermissionDetail> onTogglePermission;
  final VoidCallback onToggleModule;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final enabledItems = items.where((item) => item.enabled).toList();
    final grantedCount =
        enabledItems.where((item) => selected.contains(item.code)).length;
    final allSelected =
        enabledItems.isNotEmpty && grantedCount == enabledItems.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusMd),
        border: Border.all(color: skin.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${moduleLabel.toUpperCase()} · $grantedCount/${items.length}',
                  style: DesktopType.eyebrow(skin.text3),
                ),
              ),
              if (enabledItems.isNotEmpty)
                DesktopLink(
                  label:
                      allSelected
                          ? (isZh ? '清空' : 'Clear')
                          : (isZh ? '全选' : 'Select all'),
                  trailing: false,
                  onPressed: onToggleModule,
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in items)
            _DesktopPermissionCheckRow(
              item: item,
              checked: selected.contains(item.code),
              onTap: item.enabled ? () => onTogglePermission(item) : null,
            ),
        ],
      ),
    );
  }
}

class _DesktopPermissionCheckRow extends StatelessWidget {
  const _DesktopPermissionCheckRow({
    required this.item,
    required this.checked,
    required this.onTap,
  });

  final AdminPermissionDetail item;
  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final enabled = onTap != null;
    return DesktopHover(
      enabled: enabled,
      builder:
          (context, hovered) => MouseRegion(
            cursor:
                enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            child: GestureDetector(
              onTap: onTap,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                margin: const EdgeInsets.only(bottom: 2),
                decoration: BoxDecoration(
                  color:
                      hovered
                          ? skin.raise2
                          : checked
                          ? skin.accentWash(0.08)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: DesktopMotion.of(context, DesktopMotion.fast),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: checked ? skin.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: checked ? skin.accent : skin.line2,
                          width: 1.2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child:
                          checked
                              ? Icon(
                                DesktopIcons.check,
                                size: 11,
                                color: skin.accentInk,
                              )
                              : null,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      item.code,
                      style: DesktopType.mono(
                        checked ? skin.text : skin.text2,
                      ),
                    ),
                    if (item.name.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: DesktopType.caption(skin.text3),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// 桌面端统一配置权限抽屉（样例 `AdminIdentity.tsx` `RoleDrawer` + 共享空间能力切换）：
/// 顶部支持在「业务模块权限」与「共享空间权限」之间切换，底部权限矩阵仅作只读展示。
class _DesktopRolePermissionDrawer extends ConsumerStatefulWidget {
  const _DesktopRolePermissionDrawer({
    required this.role,
    required this.permissions,
    this.initialTab = 0,
  });

  final AdminRoleDetail role;
  final List<AdminPermissionDetail> permissions;
  final int initialTab;

  @override
  ConsumerState<_DesktopRolePermissionDrawer> createState() =>
      _DesktopRolePermissionDrawerState();
}

class _DesktopRolePermissionDrawerState
    extends ConsumerState<_DesktopRolePermissionDrawer> {
  late int _tab = widget.initialTab;
  late final Set<String> _selected = widget.role.permissions.toSet();
  AdminSharedSpacePermission? _sharedOriginal;
  AdminSharedSpacePermission? _sharedDraft;
  bool _submitting = false;
  String? _error;

  void _toggleModule(String module) {
    final codes =
        widget.permissions
            .where((item) => item.module == module && item.enabled)
            .map((item) => item.code)
            .toList();
    final allSelected = codes.every(_selected.contains);
    setState(() {
      if (allSelected) {
        _selected.removeAll(codes);
      } else {
        _selected.addAll(codes);
      }
    });
  }

  List<_SharedSpaceCapability> _sharedCapabilities(AppLocalizations l10n) => [
    (
      label: l10n.adminSharedSpaceCapabilityBrowse,
      read: (p) => p.canBrowse,
      toggle: (p) => p.copyWith(canBrowse: !p.canBrowse),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityUpload,
      read: (p) => p.canUpload,
      toggle: (p) => p.copyWith(canUpload: !p.canUpload),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityDownload,
      read: (p) => p.canDownload,
      toggle: (p) => p.copyWith(canDownload: !p.canDownload),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityDeleteOwn,
      read: (p) => p.canDeleteOwn,
      toggle: (p) => p.copyWith(canDeleteOwn: !p.canDeleteOwn),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityDeleteAny,
      read: (p) => p.canDeleteAny,
      toggle: (p) => p.copyWith(canDeleteAny: !p.canDeleteAny),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityMoveTo,
      read: (p) => p.canMoveTo,
      toggle: (p) => p.copyWith(canMoveTo: !p.canMoveTo),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityMoveFrom,
      read: (p) => p.canMoveFrom,
      toggle: (p) => p.copyWith(canMoveFrom: !p.canMoveFrom),
    ),
    (
      label: l10n.adminSharedSpaceCapabilityCreateFolder,
      read: (p) => p.canCreateFolder,
      toggle: (p) => p.copyWith(canCreateFolder: !p.canCreateFolder),
    ),
  ];

  void _syncSharedDraft(List<AdminSharedSpacePermission> items) {
    if (_sharedDraft != null) return;
    final found =
        items
            .where((item) => item.roleCode == widget.role.code)
            .firstOrNull;
    if (found != null) {
      _sharedOriginal = found;
      _sharedDraft = found;
    }
  }

  bool get _sharedDirty =>
      _sharedDraft != null &&
      _sharedOriginal != null &&
      !_sharedDraft!.sameCapabilities(_sharedOriginal!);

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final actions = ref.read(adminOperationsActionsProvider);
      await actions.updateRolePermissions(widget.role.code, _selected);
      if (_sharedDirty && _sharedDraft != null) {
        await actions.updateSharedSpaceRolePermissions([_sharedDraft!]);
      }
      if (!mounted) return;
      showOmniFeedback(
        context,
        AppLocalizations.of(context).adminRolePermissionsSaved,
        severity: OmniFeedbackSeverity.success,
      );
      closeDesktopModal(context);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = errorReason(error, AppLocalizations.of(context)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final perms =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManageSharedSpace = perms.contains('system:config:manage');
    final enabledPermissions =
        widget.permissions.where((item) => item.enabled).toList();
    final sharedAsync =
        canManageSharedSpace ? ref.watch(sharedSpacePermissionsProvider) : null;
    if (sharedAsync?.asData?.value != null) {
      _syncSharedDraft(sharedAsync!.asData!.value);
    }

    return DesktopDrawerFrame(
      eyebrow: l10n.adminRoles,
      title: l10n.adminConfigureRolePermissions(widget.role.name),
      subtitle: widget.role.code,
      footer: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
          ),
          const SizedBox(width: 8),
          DesktopButton(
            label: l10n.adminSave,
            icon: DesktopIcons.check,
            variant: DesktopButtonVariant.primary,
            busy: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.role.builtIn)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: skin.raise,
                borderRadius: BorderRadius.circular(DesktopMetrics.radius),
                border: Border.all(color: skin.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(DesktopIcons.info, size: 15, color: skin.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isZh
                          ? '内置角色保留原有标识，你可以在此微调其业务模块权限与共享空间能力。'
                          : 'Built-in roles keep their name. You can fine-tune their module permissions and shared space capabilities here.',
                      style: DesktopType.caption(skin.text2),
                    ),
                  ),
                ],
              ),
            ),
          if (canManageSharedSpace) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: DesktopSeg<int>(
                options: const [0, 1],
                value: _tab,
                small: true,
                labelOf:
                    (idx) =>
                        idx == 0
                            ? l10n.adminPermissionMatrixTitle
                            : l10n.adminSharedSpaceMatrixTitle,
                onChanged: (idx) => setState(() => _tab = idx),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_tab == 0 || !canManageSharedSpace) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${l10n.adminRolePermissionsTitle.toUpperCase()} · '
                    '${_selected.length}/${widget.permissions.length}',
                    style: DesktopType.eyebrow(skin.text3),
                  ),
                ),
                DesktopLink(
                  label: l10n.adminPermissionSelectAll,
                  trailing: false,
                  onPressed:
                      () => setState(
                        () => _selected.addAll(
                          enabledPermissions.map((item) => item.code),
                        ),
                      ),
                ),
                const SizedBox(width: 12),
                DesktopLink(
                  label: l10n.adminPermissionClear,
                  trailing: false,
                  onPressed: () => setState(_selected.clear),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _DesktopPermissionGroupsEditor(
              permissions: widget.permissions,
              selected: _selected,
              onTogglePermission:
                  (permission) => setState(() {
                    if (!_selected.remove(permission.code)) {
                      _selected.add(permission.code);
                    }
                  }),
              onToggleModule: _toggleModule,
            ),
          ] else
            _buildSharedSpaceTab(context, l10n, skin, isZh, sharedAsync!),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: DesktopType.caption(skin.bad)),
          ],
        ],
      ),
    );
  }

  Widget _buildSharedSpaceTab(
    BuildContext context,
    AppLocalizations l10n,
    DesktopSkin skin,
    bool isZh,
    AsyncValue<List<AdminSharedSpacePermission>> sharedAsync,
  ) {
    final capabilities = _sharedCapabilities(l10n);
    return sharedAsync.when(
      loading: () => const DesktopSkeletonRows(count: 4),
      error:
          (error, _) => Text(
            describeUserFacingError(error, l10n: l10n).displayMessage,
            style: DesktopType.caption(skin.bad),
          ),
      data: (items) {
        _syncSharedDraft(items);
        final draft = _sharedDraft;
        if (draft == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              l10n.adminSharedSpaceMatrixEmpty,
              style: DesktopType.caption(skin.text3),
            ),
          );
        }
        final enabledCount = capabilities.where((c) => c.read(draft)).length;
        final allEnabled = enabledCount == capabilities.length;
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(
            color: skin.raise,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusMd),
            border: Border.all(color: skin.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l10n.adminSharedSpaceMatrixTitle.toUpperCase()} · '
                      '$enabledCount/${capabilities.length}',
                      style: DesktopType.eyebrow(skin.text3),
                    ),
                  ),
                  DesktopLink(
                    label:
                        allEnabled
                            ? (isZh ? '清空' : 'Clear')
                            : (isZh ? '全选' : 'Select all'),
                    trailing: false,
                    onPressed: () {
                      final next = !allEnabled;
                      setState(() {
                        _sharedDraft = draft.copyWith(
                          canBrowse: next,
                          canUpload: next,
                          canDownload: next,
                          canDeleteOwn: next,
                          canDeleteAny: next,
                          canMoveTo: next,
                          canMoveFrom: next,
                          canCreateFolder: next,
                        );
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cap in capabilities)
                    _DesktopCapabilityPill(
                      label: cap.label,
                      checked: cap.read(draft),
                      dirty:
                          _sharedOriginal != null &&
                          cap.read(draft) != cap.read(_sharedOriginal!),
                      enabled: !_submitting,
                      onTap:
                          () => setState(() {
                            _sharedDraft = cap.toggle(draft);
                          }),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
