part of 'admin_operations_pages.dart';

class AdminRolesPage extends ConsumerWidget {
  const AdminRolesPage({required this.view, super.key});

  final AdminRoleManagementView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final permissions =
        ref.watch(authSessionProvider).value?.user?.permissions ??
        const <String>{};
    final canManageSharedSpace = permissions.contains('system:config:manage');
    final query = ref.watch(adminSearchProvider).toLowerCase();
    final filteredRoles =
        query.isEmpty
            ? view.roles
            : view.roles
                .where(
                  (role) =>
                      role.code.toLowerCase().contains(query) ||
                      role.name.toLowerCase().contains(query) ||
                      role.description.toLowerCase().contains(query),
                )
                .toList();
    final permissionTotal = filteredRoles.fold<int>(
      0,
      (total, role) => total + role.permissions.length,
    );
    // 桌面统一壳已画页头与分区轨：角色分区按样例改画两张卡，
    // 工位的指标条与面板留给移动/平板形态。
    if (DesktopShellScope.isHosted(context)) {
      return _DesktopRolesPanel(view: view);
    }
    return _PageEntrance(
      children: [
        AdminPageHeader(
          title: l10n.adminRoleManagement,
          subtitle: l10n.adminRoleManagementSubtitle,
          trailing: AdminStatusPill(
            label: l10n.adminPermissionCount('${view.permissions.length}'),
          ),
        ),
        const SizedBox(height: 24),
        _MetricGrid(
          children: [
            AdminMetricCard(
              title: l10n.adminRoles,
              value: view.roles.length.toString(),
              detail: l10n.adminSystemRoles,
              icon: Icons.verified_user_outlined,
            ),
            AdminMetricCard(
              title: l10n.adminPermissionBindings,
              value: permissionTotal.toString(),
              detail: l10n.adminRolePermissions,
              icon: Icons.key_outlined,
            ),
            AdminMetricCard(
              title: l10n.adminPermissionModules,
              value:
                  view.permissions
                      .map((item) => item.module)
                      .toSet()
                      .length
                      .toString(),
              detail: l10n.adminBusinessDomains,
              icon: Icons.account_tree_outlined,
            ),
          ],
        ),
        const SizedBox(height: 24),
        // 新增角色工具行：与下方权限面板同宽、按钮右对齐，紧贴操作对象。
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FilledButton.icon(
              onPressed:
                  () => showWorkstationDialog(
                    context: context,
                    builder: (context) => const _CreateRoleDialog(),
                  ),
              icon: const Icon(Icons.add_moderator_outlined),
              label: Text(l10n.adminCreateRole),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AdminInfoPanel(
          title: l10n.adminRolePermissionsTitle,
          subtitle: l10n.adminRolePermissionsSubtitle,
          children:
              filteredRoles.isEmpty
                  ? [
                    _EmptyText(
                      query.isEmpty ? l10n.adminNoRoles : l10n.adminNoMatch,
                    ),
                  ]
                  : [
                    for (final role in filteredRoles)
                      _RoleRow(role: role, permissions: view.permissions),
                  ],
        ),
        const SizedBox(height: 20),
        _PermissionMatrixPreview(permissions: view.permissions),
        if (canManageSharedSpace) ...[
          const SizedBox(height: 20),
          const _SharedSpacePermissionSection(),
        ],
      ],
    );
  }
}

/// 角色行：名称 + 等宽 code 徽标 + 分类与权限统计一行化，描述单独成行。
class _RoleRow extends ConsumerWidget {
  const _RoleRow({required this.role, required this.permissions});

  final AdminRoleDetail role;
  final List<AdminPermissionDetail> permissions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isSuperAdmin = role.code == AdminRoles.superAdmin;
    final moduleCount =
        permissions
            .where((item) => role.permissions.contains(item.code))
            .map((item) => item.module)
            .toSet()
            .length;
    return _InfoRow(
      leading: role.name,
      codeBadge: role.code,
      // 样板形态：分类徽标与权限统计并入标题行，窄屏随 Wrap 折行。
      titleTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MonoCodeBadge(
            role.builtIn ? l10n.adminRoleBuiltinTag : l10n.adminRoleCustomTag,
          ),
          const SizedBox(width: 10),
          Text(
            l10n.adminRolePermissionSummary(
              '${role.permissions.length}',
              '$moduleCount',
            ),
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.labelSmall,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      middle:
          role.description.isEmpty ? l10n.adminSystemRoles : role.description,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isSuperAdmin)
            Tooltip(
              message: l10n.adminRoleSuperAdminLocked,
              child: Icon(
                Icons.lock_outline,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
            )
          else ...[
            if (!role.builtIn)
              IconButton(
                tooltip: l10n.adminRoleDelete,
                icon: Icon(Icons.delete_outline_rounded, size: 18),
                color: scheme.error,
                onPressed: () => _confirmDelete(context, ref),
              ),
            FilledButton.tonalIcon(
              onPressed:
                  () => showWorkstationDialog(
                    context: context,
                    builder:
                        (context) => _RolePermissionDialog(
                          role: role,
                          permissions: permissions,
                        ),
                  ),
              icon: const Icon(Icons.tune_rounded, size: 16),
              label: Text(l10n.adminConfigurePermissions),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showWorkstationConfirmDialog(
      context,
      title: l10n.adminRoleDelete,
      message: l10n.adminRoleDeleteConfirmMessage(role.name, role.code),
      destructive: true,
      confirmLabel: l10n.adminRoleDelete,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    try {
      await ref.read(adminOperationsActionsProvider).deleteRole(role.code);
    } catch (error) {
      if (context.mounted) {
        showOmniFeedback(
          context,
          errorReason(error, AppLocalizations.of(context)),
          severity: OmniFeedbackSeverity.error,
        );
      }
    }
  }
}

/// 业务模块权限矩阵预览：按 module 分组派生，纯前端无额外请求。
class _PermissionMatrixPreview extends StatelessWidget {
  const _PermissionMatrixPreview({required this.permissions});

  final List<AdminPermissionDetail> permissions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final modules = <String, List<AdminPermissionDetail>>{};
    for (final item in permissions) {
      modules.putIfAbsent(item.module, () => []).add(item);
    }
    return AdminInfoPanel(
      title: l10n.adminPermissionMatrixTitle,
      subtitle: l10n.adminPermissionMatrixSubtitle,
      trailing: AdminStatusPill(
        label: '${modules.length} / ${permissions.length}',
      ),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1080 ? 3 : 1;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final entry in modules.entries)
                  SizedBox(
                    width:
                        (constraints.maxWidth - 12 * (columns - 1)) / columns,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  adminPermissionModuleLabel(l10n, entry.key),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              // 卡头右侧：模块 mono 编码徽标 + 权限计数。
                              _MonoCodeBadge(entry.key.toUpperCase()),
                              const SizedBox(width: 6),
                              Text(
                                '${entry.value.length}',
                                style: TextStyle(
                                  fontFamily: AppTypography.monoFamily,
                                  fontFamilyFallback:
                                      AppTypography.monoFamilyFallback,
                                  fontSize: AppTypography.labelSmall,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final permission in entry.value.take(3))
                            Text(
                              '${permission.code} · ${permission.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          if (entry.value.length > 3)
                            Text(
                              '+${entry.value.length - 3}',
                              style: TextStyle(
                                fontFamily: AppTypography.monoFamily,
                                fontFamilyFallback:
                                    AppTypography.monoFamilyFallback,
                                fontSize: AppTypography.labelMicro,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 新建自定义角色弹窗：ROLE_ 前缀校验 + 权限模板克隆。
class _CreateRoleDialog extends ConsumerStatefulWidget {
  const _CreateRoleDialog({this.drawerMode = false});

  final bool drawerMode;

  @override
  ConsumerState<_CreateRoleDialog> createState() => _CreateRoleDialogState();
}

/// 新建自定义角色：表单 + 业务模块父子权限树直接选定。
///
/// 提交两步走：先 createRole(baseTemplate: none) 建角色，勾选了权限则
/// 随即 updateRolePermissions 写入所选集合；两个接口均为既有契约。
class _CreateRoleDialogState extends ConsumerState<_CreateRoleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final Set<String> _selected = <String>{};
  int _selectedColorIndex = 0;
  bool _submitting = false;
  String? _errorMessage;

  static final RegExp _codePattern = RegExp(r'^ROLE_[A-Z0-9_]{2,61}$');

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  List<AdminPermissionDetail> get _permissions =>
      ref.watch(adminRolesProvider).asData?.value.permissions ??
      const <AdminPermissionDetail>[];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (widget.drawerMode) {
      final skin = DesktopSkin.of(context);
      return DesktopDrawerFrame(
        eyebrow: l10n.adminRoles,
        title: l10n.adminCreateRole,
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
              label: l10n.adminCreate,
              icon: DesktopIcons.plus,
              variant: DesktopButtonVariant.primary,
              busy: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DesktopTextField(
              controller: _codeController,
              label: l10n.adminRoleCode,
              required: true,
              hint: 'ROLE_MEDIA_OPERATOR',
              helper: l10n.adminRoleCodeRule,
              maxLength: 66,
              keyName: 'admin-create-role-code',
              onChanged: (value) {
                final normalized = value.toUpperCase();
                if (normalized != value) {
                  _codeController.value = TextEditingValue(
                    text: normalized,
                    selection: TextSelection.collapsed(
                      offset: normalized.length,
                    ),
                  );
                }
                setState(() {});
              },
            ),
            const SizedBox(height: 14),
            DesktopTextField(
              controller: _nameController,
              label: l10n.adminRoleDisplayName,
              required: true,
              maxLength: 120,
              keyName: 'admin-create-role-name',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            DesktopTextField(
              controller: _descriptionController,
              label: l10n.adminRoleDescription,
              maxLength: 500,
              maxLines: 2,
              height: 58,
              keyName: 'admin-create-role-description',
            ),
            const SizedBox(height: 14),
            _DesktopRoleColorRow(
              selectedIndex: _selectedColorIndex,
              onSelect: (index) => setState(() => _selectedColorIndex = index),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.adminRolePermissionsTitle,
                    style: DesktopType.bodyStrong(skin.text),
                  ),
                ),
                Text(
                  l10n.adminPermissionSelectedCount(
                    '${_selected.length}',
                    '${_permissions.length}',
                  ),
                  style: DesktopType.caption(skin.text3),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _DesktopPermissionGroupsEditor(
              permissions: _permissions,
              selected: _selected,
              onTogglePermission:
                  (permission) => setState(() {
                    if (!_selected.remove(permission.code)) {
                      _selected.add(permission.code);
                    }
                  }),
              onToggleModule: _toggleModule,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(_errorMessage!, style: DesktopType.caption(skin.bad)),
            ],
          ],
        ),
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminCreateRole,
      width: 640,
      body: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _codeController,
              decoration: InputDecoration(
                labelText: l10n.adminRoleCode,
                hintText: 'ROLE_MEDIA_OPERATOR',
                helperText: l10n.adminRoleCodeRule,
              ),
              textCapitalization: TextCapitalization.characters,
              validator: (value) {
                final code = value?.trim() ?? '';
                if (code.isEmpty || !_codePattern.hasMatch(code)) {
                  return l10n.adminRoleCodeRule;
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(labelText: l10n.adminRoleDisplayName),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return l10n.adminRoleNameRequired;
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(labelText: l10n.adminRoleDescription),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: WorkstationDialogSectionLabel(
                    l10n.adminRolePermissionsTitle,
                  ),
                ),
                Text(
                  l10n.adminPermissionSelectedCount(
                    '${_selected.length}',
                    '${_permissions.length}',
                  ),
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelSmall,
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: AdminPermissionTreePicker(
                  permissions: _permissions,
                  selected: _selected,
                  onTogglePermission:
                      (permission) => setState(() {
                        if (!_selected.remove(permission.code)) {
                          _selected.add(permission.code);
                        }
                      }),
                  onToggleModule: _toggleModule,
                ),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.adminColors.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: const Icon(Icons.add_moderator_outlined),
          label: Text(_submitting ? l10n.adminCreating : l10n.adminCreate),
        ),
      ],
    );
  }

  /// 组内存在未勾选项时全选，否则清空该组。
  void _toggleModule(String module) {
    final codes =
        _permissions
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

  Future<void> _submit() async {
    if (widget.drawerMode) {
      final l10n = AppLocalizations.of(context);
      if (!_codePattern.hasMatch(_codeController.text.trim())) {
        setState(() => _errorMessage = l10n.adminRoleCodeRule);
        return;
      }
      if (_nameController.text.trim().isEmpty) {
        setState(() => _errorMessage = l10n.adminRoleNameRequired);
        return;
      }
    } else if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    final actions = ref.read(adminOperationsActionsProvider);
    try {
      final code = _codeController.text.trim();
      await actions.createRole(
        AdminCreateRoleInput(
          code: code,
          name: _nameController.text.trim(),
          description: _descriptionController.text.trim(),
          baseTemplate: 'none',
        ),
      );
      if (_selected.isNotEmpty) {
        await actions.updateRolePermissions(code, _selected);
      }
      if (mounted) {
        if (widget.drawerMode) {
          closeDesktopModal(context);
          showOmniFeedback(
            context,
            AppLocalizations.of(context).adminRoleCreated,
            severity: OmniFeedbackSeverity.success,
          );
        } else {
          Navigator.of(context).pop();
        }
      }
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _errorMessage = errorReason(error, AppLocalizations.of(context)),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }
}

class _RolePermissionDialog extends ConsumerStatefulWidget {
  const _RolePermissionDialog({
    required this.role,
    required this.permissions,
    this.drawerMode = false,
    this.initialTab = 0,
  });

  final AdminRoleDetail role;
  final List<AdminPermissionDetail> permissions;
  final bool drawerMode;
  final int initialTab;

  @override
  ConsumerState<_RolePermissionDialog> createState() =>
      _RolePermissionDialogState();
}

class _RolePermissionDialogState extends ConsumerState<_RolePermissionDialog> {
  late final Set<String> _selected = widget.role.permissions.toSet();
  bool _submitting = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    if (widget.drawerMode) {
      return _DesktopRolePermissionDrawer(
        role: widget.role,
        permissions: widget.permissions,
        initialTab: widget.initialTab,
      );
    }
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final enabledPermissions =
        widget.permissions.where((item) => item.enabled).toList();
    final permissionPicker = AdminPermissionTreePicker(
      permissions: widget.permissions,
      selected: _selected,
      onTogglePermission:
          (permission) => setState(() {
            if (!_selected.remove(permission.code)) {
              _selected.add(permission.code);
            }
          }),
      onToggleModule: _toggleModule,
    );
    return WorkstationDialogFrame(
      title: l10n.adminConfigureRolePermissions(widget.role.name),
      headerLabel: widget.role.code,
      width: 720,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Text(
                  l10n.adminPermissionSelectedCount(
                    '${_selected.length}',
                    '${widget.permissions.length}',
                  ),
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.labelSmall,
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed:
                      () => setState(
                        () => _selected.addAll(
                          enabledPermissions.map((item) => item.code),
                        ),
                      ),
                  child: Text(l10n.adminPermissionSelectAll),
                ),
                TextButton(
                  onPressed: () => setState(_selected.clear),
                  child: Text(l10n.adminPermissionClear),
                ),
              ],
            ),
          ),
          // 树形权限选择：模块行三态勾选/计数 + 缩进子权限行，
          // 选择仍落回扁平 code 集合（保存逻辑不变）。
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 440),
              child: SingleChildScrollView(child: permissionPicker),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.adminColors.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: const Icon(Icons.save_outlined),
          label: Text(_submitting ? l10n.adminSaving : l10n.adminSave),
        ),
      ],
    );
  }

  /// 组内存在未勾选项时全选，否则清空该组。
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

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(adminOperationsActionsProvider)
          .updateRolePermissions(widget.role.code, _selected);
      if (mounted) {
        showOmniFeedback(
          context,
          AppLocalizations.of(context).adminRolePermissionsSaved,
          severity: OmniFeedbackSeverity.success,
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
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
}

class AdminConfigPage extends ConsumerStatefulWidget {
  const AdminConfigPage({required this.view, super.key});

  final AdminConfigManagementView view;

  @override
  ConsumerState<AdminConfigPage> createState() => _AdminConfigPageState();
}

class _AdminConfigPageState extends ConsumerState<AdminConfigPage> {
  int _page = 0;
  int _pageSize = 10;
  String _groupFilter = 'ALL';
  AdminListSort? _configSort;
  String? _groupNamesSignature;
  List<String> _sortedGroupNamesCache = const [];

  @override
  void initState() {
    super.initState();
    ref.listenManual<String>(adminSearchProvider, (_, _) {
      if (!mounted) return;
      setState(() => _page = 0);
    });
  }

  /// 分组名按语言排序；结果随分组集合或语言变化才重排，构建期直接复用。
  List<String> _sortedGroupNames(Iterable<String> names) {
    final signature =
        '${Localizations.localeOf(context).languageCode}|${names.join('\u0000')}';
    if (signature == _groupNamesSignature) {
      return _sortedGroupNamesCache;
    }
    _groupNamesSignature = signature;
    _sortedGroupNamesCache = names.toList()..sort();
    return _sortedGroupNamesCache;
  }

  @override
  Widget build(BuildContext context) {
    // 桌面统一壳：配置分区按样例画控制台（分组轨 + 行式编辑 + 浮动保存条）。
    if (DesktopShellScope.isHosted(context)) {
      return _DesktopConfigPanel(view: widget.view);
    }
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(adminSearchProvider).toLowerCase();
    final all =
        widget.view.items
            .where((item) => !_isRemovedConfigKey(item.key))
            .toList();
    // 分组计数必须是全量数据的纯函数：从 widget.view.items 现算，
    // 不得取筛选或搜索后的中间列表，否则选中分组或检索时其余 chip
    // 会显示 0，只有点选后才恢复真实计数。
    final groupCounts = <String, int>{};
    for (final item in all) {
      final group = _configGroup(l10n, item);
      groupCounts[group] = (groupCounts[group] ?? 0) + 1;
    }
    final groupNames = _sortedGroupNames(groupCounts.keys);
    final groupFiltered =
        _groupFilter == 'ALL'
            ? all
            : all
                .where((item) => _configGroup(l10n, item) == _groupFilter)
                .toList();
    final searched =
        query.isEmpty
            ? groupFiltered
            : groupFiltered.where((item) {
              return item.key.toLowerCase().contains(query) ||
                  _configTitle(l10n, item).toLowerCase().contains(query);
            }).toList();
    final sorted = _applySort(searched, l10n);
    final canManageConfigs =
        ref
            .watch(authSessionProvider)
            .asData
            ?.value
            .user
            ?.permissions
            .contains('system:config:manage') ??
        false;
    final totalPages = (sorted.length / _pageSize).ceil();
    final currentPage = totalPages == 0 ? 0 : _page.clamp(0, totalPages - 1);
    final pageItems =
        sorted.skip(currentPage * _pageSize).take(_pageSize).toList();

    return _PageEntrance(
      children: [
        AdminPageHeader(
          title: l10n.adminConfigCenter,
          subtitle: l10n.adminConfigCenterSubtitle,
          trailing: Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminStatusPill(
                label: l10n.adminConfigGroupItemCount(sorted.length),
              ),
              IconButton.filledTonal(
                onPressed: () => ref.invalidate(adminConfigsProvider),
                icon: const Icon(Icons.refresh_rounded),
                tooltip: l10n.adminConfigRefresh,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SizedBox(height: 16),
        AdminTableSection(
          title: l10n.adminConfigItemList,
          subtitle: l10n.adminConfigItemListSubtitle,
          filters: [
            FilterChip(
              selected: _groupFilter == 'ALL',
              label: Text('${l10n.adminAll} (${all.length})'),
              onSelected:
                  (_) => setState(() {
                    _groupFilter = 'ALL';
                    _page = 0;
                  }),
            ),
            for (final name in groupNames)
              FilterChip(
                selected: _groupFilter == name,
                label: Text('$name (${groupCounts[name] ?? 0})'),
                onSelected:
                    (_) => setState(() {
                      _groupFilter = name;
                      _page = 0;
                    }),
              ),
          ],
          children: [
            AdminDataTable(
              showIndex: true,
              indexBase: currentPage * _pageSize,
              minTableWidth: 1040,
              // 两个 48px 图标按钮需 2×48 加余量，默认 168 偏宽。
              actionColumnWidth: 112,
              sort: _configSort,
              onSort:
                  (key, ascending) => setState(() {
                    _configSort = AdminListSort(
                      columnKey: key,
                      ascending: ascending,
                    );
                  }),
              columns: [
                AdminListColumn(
                  key: 'group',
                  label: l10n.adminConfigGroupColumn,
                  // 分组名较短：收窄到 100，把宽度让给配置项列。
                  minWidth: 100,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'name',
                  label: l10n.adminConfigItems,
                  flex: 3,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'description',
                  label: l10n.adminConfigDescription,
                  flex: 3,
                ),
                AdminListColumn(
                  key: 'value',
                  label: l10n.adminConfigValue,
                  flex: 2,
                  sortable: true,
                ),
                AdminListColumn(
                  key: 'updatedAt',
                  label: l10n.adminTaskUpdatedAt,
                  minWidth: 150,
                  sortable: true,
                ),
              ],
              rowCount: pageItems.length,
              emptyState: AdminListEmptyState(
                message:
                    query.isEmpty && _groupFilter == 'ALL'
                        ? l10n.adminNoConfigItems
                        : l10n.adminNoMatch,
              ),
              rowCellsBuilder: (context, index) {
                final item = pageItems[index];
                final summary = _configValueSummary(l10n, item);
                final scheme = Theme.of(context).colorScheme;
                // 配置值属数据：统一 mono；敏感项只展示掩码圆点，
                // 完整语义（已配置/值不回显）悬停提示承载。
                final valueStyle = TextStyle(
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.bodySmall,
                  color: scheme.onSurface,
                );
                final Widget valueCell;
                if (_isSensitiveConfigEntry(item) && item.sensitiveConfigured) {
                  valueCell = AdminCellText(
                    '••••••••',
                    style: valueStyle,
                    tooltipMessage: l10n.adminConfigSecretConfigured,
                  );
                } else {
                  valueCell = AdminCellText(summary, style: valueStyle);
                }
                return [
                  AdminCellText(
                    _configGroup(l10n, item),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  AdminCellText(
                    _configTitle(l10n, item),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  AdminCellText(
                    _configDescription(l10n, item),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  valueCell,
                  AdminCellText(
                    item.updatedAt,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ];
              },
              actionsBuilder: (context, index) {
                final entry = pageItems[index];
                return [
                  AdminRowIconAction(
                    tooltip: l10n.adminConfigHistory,
                    icon: Icons.history_outlined,
                    onTap:
                        () => showWorkstationDialog<void>(
                          context: context,
                          builder:
                              (_) => _ConfigHistoryDialog(
                                configKey: entry.key,
                                configLabel: _configTitle(l10n, entry),
                              ),
                        ),
                  ),
                  AdminRowIconAction(
                    tooltip: l10n.adminEdit,
                    icon: Icons.edit_outlined,
                    onTap:
                        entry.editable && canManageConfigs
                            ? () => showWorkstationDialog<void>(
                              context: context,
                              builder: (_) => _ConfigEditDialog(entry: entry),
                            )
                            : null,
                  ),
                ];
              },
            ),
            const SizedBox(height: 12),
            WorkstationPaginationBar(
              currentPage: currentPage,
              totalPages: totalPages == 0 ? 1 : totalPages,
              totalElements: sorted.length,
              rowsPerPage: _pageSize,
              onPageChanged: (next) => setState(() => _page = next),
              onRowsPerPageChanged: _changePageSize,
            ),
          ],
        ),
      ],
    );
  }

  /// 客户端排序：按列键比较，平局时回退默认的模块与键顺序。
  List<AdminConfigEntry> _applySort(
    List<AdminConfigEntry> items,
    AppLocalizations l10n,
  ) {
    final sort = _configSort;
    if (sort == null) {
      return items;
    }
    int compare(AdminConfigEntry a, AdminConfigEntry b) {
      final int result = switch (sort.columnKey) {
        'group' => _configGroup(l10n, a).compareTo(_configGroup(l10n, b)),
        'name' => _configTitle(l10n, a).compareTo(_configTitle(l10n, b)),
        'value' => _configValueSummary(
          l10n,
          a,
        ).compareTo(_configValueSummary(l10n, b)),
        'updatedAt' => a.updatedAt.compareTo(b.updatedAt),
        _ => 0,
      };
      if (result != 0) {
        return result;
      }
      final groupOrder = adminConfigGroupOrder(
        a,
      ).compareTo(adminConfigGroupOrder(b));
      if (groupOrder != 0) {
        return groupOrder;
      }
      return a.key.compareTo(b.key);
    }

    return items
      ..sort((a, b) => sort.ascending ? compare(a, b) : compare(b, a));
  }

  /// 调整每页条数：重置回第一页。
  void _changePageSize(int size) {
    setState(() {
      _pageSize = size;
      _page = 0;
    });
  }
}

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
            onTogglePermission: onTogglePermission,
            onToggleModule: () => onToggleModule(entry.key),
          ),
          const SizedBox(height: 10),
        ],
        Text(
          l10n.adminRolePermissionAutoReadHint,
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
    required this.onTogglePermission,
    required this.onToggleModule,
  });

  final String moduleLabel;
  final List<AdminPermissionDetail> items;
  final Set<String> selected;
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
                          ? AppLocalizations.of(context).adminPermissionClear
                          : AppLocalizations.of(
                            context,
                          ).adminPermissionSelectAll,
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
                      style: DesktopType.mono(checked ? skin.text : skin.text2),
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
        items.where((item) => item.roleCode == widget.role.code).firstOrNull;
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
                      l10n.adminRoleBuiltinEditHint,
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
            _buildSharedSpaceTab(context, l10n, skin, sharedAsync!),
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
                            ? l10n.adminPermissionClear
                            : l10n.adminPermissionSelectAll,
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
