part of 'admin_users_page.dart';

/// 用户表单弹窗：批量配额、单人配额、角色编辑、新建用户。
///
/// 独立成 part 一是把用户页留在源码行数棘轮内，二是这四张表单共用
/// `showResponsiveDialog` 的宿主约定（桌面自绘弹层 / 其余工位弹窗）。
class _BatchQuotaDialog extends ConsumerStatefulWidget {
  const _BatchQuotaDialog();

  @override
  ConsumerState<_BatchQuotaDialog> createState() => _BatchQuotaDialogState();
}

class _BatchQuotaDialogState extends ConsumerState<_BatchQuotaDialog> {
  late final TextEditingController _controller;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '10.0');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectedIds =
        ref.watch(adminUserControllerProvider).value?.selectedIds ?? {};
    final desktopSkin = DesktopSkin.maybeOf(context);
    if (desktopSkin != null) {
      return DesktopDialog(
        title: l10n.adminBatchSetStorageQuota('${selectedIds.length}'),
        width: 460,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.adminBatchQuotaHint,
              style: DesktopType.body(desktopSkin.text2),
            ),
            const SizedBox(height: 16),
            DesktopTextField(
              controller: _controller,
              label: l10n.adminQuotaGib,
              hint: l10n.adminQuotaHint,
              autofocus: true,
              error: _errorMessage,
              onSubmitted: (_) => _submitting ? null : _submit(),
            ),
          ],
        ),
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
          ),
          DesktopButton(
            label: _submitting ? l10n.adminSaving : l10n.adminSave,
            icon: DesktopIcons.check,
            variant: DesktopButtonVariant.primary,
            busy: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminBatchSetStorageQuota('${selectedIds.length}'),
      width: 460,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.adminBatchQuotaHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: context.adminColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _adminQuotaInput(
            context,
            controller: _controller,
            label: l10n.adminQuotaGib,
            hint: l10n.adminQuotaHint,
            autofocus: true,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Text(
              _errorMessage!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.adminColors.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => closeDesktopModal(context),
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

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final gibValue = double.tryParse(_controller.text.trim());
    if (gibValue == null || !gibValue.isFinite || gibValue < 0) {
      setState(() => _errorMessage = l10n.adminValidQuotaRequired);
      return;
    }
    final quotaBytes = (gibValue * 1024 * 1024 * 1024).round();
    final selectedIds =
        ref.read(adminUserControllerProvider).value?.selectedIds ?? {};
    if (selectedIds.isEmpty) {
      setState(() => _errorMessage = l10n.adminNoUsersSelected);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    final userController = ref.read(adminUserControllerProvider.notifier);
    try {
      final updated = await userController.batchUpdateQuota(
        selectedIds.toList(),
        quotaBytes,
      );
      userController.clearSelection();
      if (mounted) {
        closeDesktopModal(context);
        showOmniFeedback(
          context,
          l10n.adminUsersQuotaUpdated('$updated'),
          severity: OmniFeedbackSeverity.success,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = userFacingErrorText(error, l10n: l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }
}

class _EditQuotaDialog extends ConsumerStatefulWidget {
  const _EditQuotaDialog({required this.user});

  final AdminUser user;

  @override
  ConsumerState<_EditQuotaDialog> createState() => _EditQuotaDialogState();
}

class _EditQuotaDialogState extends ConsumerState<_EditQuotaDialog> {
  late final TextEditingController _controller;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text:
          widget.user.isQuotaUnlimited
              ? ''
              : _bytesToGiB(widget.user.quotaBytes).toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final usedGiB = _bytesToGiB(widget.user.usedBytes);
    final quotaText =
        widget.user.isQuotaUnlimited
            ? l10n.adminUnlimited
            : '${_bytesToGiB(widget.user.quotaBytes).toStringAsFixed(1)} GiB';
    final desktopSkin = DesktopSkin.maybeOf(context);
    if (desktopSkin != null) {
      return DesktopDialog(
        title: l10n.adminEditQuota(widget.user.title),
        width: 460,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.adminCurrentUsage(
                '${usedGiB.toStringAsFixed(2)} GiB',
                quotaText,
              ),
              style: DesktopType.body(desktopSkin.text2),
            ),
            const SizedBox(height: 16),
            DesktopTextField(
              controller: _controller,
              label: l10n.adminNewQuotaGib,
              hint: l10n.adminQuotaHint,
              autofocus: true,
              error: _errorMessage,
              onSubmitted: (_) => _submitting ? null : _submit(),
            ),
          ],
        ),
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
          ),
          DesktopButton(
            label: _submitting ? l10n.adminSaving : l10n.adminSave,
            icon: DesktopIcons.check,
            variant: DesktopButtonVariant.primary,
            busy: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminEditQuota(widget.user.title),
      width: 460,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.adminCurrentUsage(
              '${usedGiB.toStringAsFixed(2)} GiB',
              quotaText,
            ),
          ),
          const SizedBox(height: 16),
          _adminQuotaInput(
            context,
            controller: _controller,
            label: l10n.adminNewQuotaGib,
            hint: l10n.adminQuotaHint,
            autofocus: true,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Text(
              _errorMessage!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.adminColors.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => closeDesktopModal(context),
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

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final gibValue = double.tryParse(_controller.text.trim());
    if (gibValue == null || !gibValue.isFinite || gibValue < 0) {
      setState(() => _errorMessage = l10n.adminValidQuotaRequired);
      return;
    }
    final quotaBytes = (gibValue * 1024 * 1024 * 1024).round();
    // 后端以 quotaBytes <= 0（如 0）表示无限制，0 不得被当前已用量校验拦截。
    if (quotaBytes > 0 && quotaBytes < widget.user.usedBytes) {
      setState(
        () =>
            _errorMessage = l10n.adminQuotaMinError(
              _bytesToGiB(widget.user.usedBytes).toStringAsFixed(2),
            ),
      );
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .updateUserQuota(widget.user.id, quotaBytes);
      if (mounted) {
        closeDesktopModal(context);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = userFacingErrorText(error, l10n: l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  double _bytesToGiB(int bytes) => bytes / (1024 * 1024 * 1024);
}

class _EditUserRolesDialog extends ConsumerStatefulWidget {
  const _EditUserRolesDialog({required this.user});

  final AdminUser user;

  @override
  ConsumerState<_EditUserRolesDialog> createState() =>
      _EditUserRolesDialogState();
}

class _EditUserRolesDialogState extends ConsumerState<_EditUserRolesDialog> {
  /// 完整保留用户现有角色（含自定义角色）：旧实现先按内置清单过滤，
  /// 保存时会把 FAMILY_MEMBER/AUDITOR 之一静默清空。
  late final Set<String> _roles = {...widget.user.roles};
  bool _submitting = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rolesAsync = ref.watch(adminRolesProvider);
    final roleLabels = <String, String>{};
    for (final role in rolesAsync.asData?.value.roles ?? const []) {
      roleLabels[role.code] = role.name;
    }
    // 角色清单加载中/失败时退回“内置角色 + 用户已有角色”，保证任何情况下都能保存。
    final selectableRoles =
        <String>{
            for (final role in AdminRoles.allRoles)
              if (role != AdminRoles.superAdmin) role,
            ...roleLabels.keys.where((role) => role != AdminRoles.superAdmin),
            ...widget.user.roles.where((role) => role != AdminRoles.superAdmin),
            ..._roles.where((role) => role != AdminRoles.superAdmin),
          }.toList()
          ..sort();
    final desktopSkin = DesktopSkin.maybeOf(context);
    if (desktopSkin != null) {
      return DesktopDialog(
        title: l10n.adminEditRoles(widget.user.title),
        width: 460,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.adminEditRolesHint,
              style: DesktopType.body(desktopSkin.text2),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in selectableRoles)
                  DesktopChipButton(
                    selected: _roles.contains(role),
                    label: roleLabels[role] ?? adminRoleDisplayName(l10n, role),
                    onTap: () {
                      setState(() {
                        if (_roles.contains(role)) {
                          _roles.remove(role);
                        } else {
                          _roles.add(role);
                        }
                      });
                    },
                  ),
              ],
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(_errorMessage!, style: DesktopType.caption(desktopSkin.bad)),
            ],
          ],
        ),
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
          ),
          DesktopButton(
            label: _submitting ? l10n.adminSaving : l10n.adminSave,
            icon: DesktopIcons.check,
            variant: DesktopButtonVariant.primary,
            busy: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      );
    }
    return WorkstationDialogFrame(
      title: l10n.adminEditRoles(widget.user.title),
      width: 460,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.adminEditRolesHint),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final role in selectableRoles)
                FilterChip(
                  selected: _roles.contains(role),
                  label: Text(
                    roleLabels[role] ?? adminRoleDisplayName(l10n, role),
                  ),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _roles.add(role);
                      } else {
                        _roles.remove(role);
                      }
                    });
                  },
                ),
            ],
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 14),
            Text(
              _errorMessage!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.adminColors.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => closeDesktopModal(context),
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

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_roles.isEmpty) {
      setState(() => _errorMessage = l10n.adminSelectAtLeastOneRole);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .updateUserRoles(widget.user.id, _roles);
      if (mounted) {
        closeDesktopModal(context);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = userFacingErrorText(error, l10n: l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }
}

/// 移动管理页沿用全屏宽度的表单对话框；桌面入口使用右侧抽屉。
class _CreateUserDialog extends ConsumerStatefulWidget {
  const _CreateUserDialog();

  @override
  ConsumerState<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends ConsumerState<_CreateUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _role = AdminRoles.member;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return WorkstationDialogFrame(
      title: l10n.adminCreateUser,
      width: 480,
      body: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _username,
              decoration: InputDecoration(labelText: l10n.adminUsername),
              validator:
                  (value) =>
                      value == null || value.trim().isEmpty
                          ? l10n.adminEnterUsername
                          : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _displayName,
              decoration: InputDecoration(labelText: l10n.adminDisplayName),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: l10n.adminEmail),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              decoration: InputDecoration(labelText: l10n.adminInitialPassword),
              obscureText: true,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return l10n.adminEnterInitialPassword;
                }
                if (value.length < 8) return l10n.adminPasswordMinChars;
                if (value.length > 64) return l10n.adminPasswordMaxChars;
                return null;
              },
            ),
            const SizedBox(height: 18),
            WorkstationDialogSectionLabel(l10n.adminRoleLabel),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in AdminRoles.manageableRoles)
                  ChoiceChip(
                    selected: _role == role,
                    label: Text(adminRoleDisplayName(l10n, role)),
                    onSelected: (_) => setState(() => _role = role),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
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
          onPressed: _submitting ? null : () => closeDesktopModal(context),
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: Text(_submitting ? l10n.adminCreating : l10n.adminCreate),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .createUser(
            AdminCreateUserInput(
              username: _username.text.trim(),
              displayName: _nullable(_displayName.text),
              email: _nullable(_email.text),
              password: _password.text,
              roles: {_role},
            ),
          );
      if (mounted) closeDesktopModal(context);
    } catch (error) {
      if (mounted) {
        setState(() => _error = userFacingErrorText(error, l10n: l10n));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String? _nullable(String value) => value.trim().isEmpty ? null : value.trim();
}

/// 桌面用户编辑抽屉中的密码重置确认：新密码只保存在当前表单状态中。
class _ResetUserPasswordDialog extends ConsumerStatefulWidget {
  const _ResetUserPasswordDialog({required this.user});

  final AdminUser user;

  @override
  ConsumerState<_ResetUserPasswordDialog> createState() =>
      _ResetUserPasswordDialogState();
}

class _ResetUserPasswordDialogState
    extends ConsumerState<_ResetUserPasswordDialog> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _requirePasswordChange = true;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final passwordError =
        _errorMessage == l10n.changePasswordEnterNew ||
                _errorMessage == l10n.changePasswordMinLength ||
                _errorMessage == l10n.loginInitialPasswordLength
            ? _errorMessage
            : null;
    final confirmError =
        _errorMessage == l10n.loginInitialPasswordMismatch
            ? _errorMessage
            : null;
    return DesktopDialog(
      title: l10n.adminResetPassword,
      width: 460,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.adminResetPasswordConfirmMessage(widget.user.title),
            style: DesktopType.body(skin.text2).copyWith(height: 1.55),
          ),
          const SizedBox(height: 16),
          DesktopTextField(
            keyName: 'admin-reset-password',
            controller: _passwordController,
            label: l10n.changePasswordNewPassword,
            obscure: _obscurePassword,
            autofocus: true,
            maxLength: 64,
            error: passwordError,
            trailing: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: DesktopIconButton(
                icon: _obscurePassword ? DesktopIcons.eye : DesktopIcons.eyeOff,
                size: 28,
                tooltip:
                    _obscurePassword
                        ? l10n.adminShowPassword
                        : l10n.adminHidePassword,
                onPressed:
                    () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            onChanged: (_) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
            },
          ),
          const SizedBox(height: 14),
          DesktopTextField(
            keyName: 'admin-reset-password-confirm',
            controller: _confirmController,
            label: l10n.changePasswordConfirmNew,
            obscure: _obscurePassword,
            maxLength: 64,
            error: confirmError,
            trailing: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: DesktopIconButton(
                icon: _obscurePassword ? DesktopIcons.eye : DesktopIcons.eyeOff,
                size: 28,
                tooltip:
                    _obscurePassword
                        ? l10n.adminShowPassword
                        : l10n.adminHidePassword,
                onPressed:
                    () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            onChanged: (_) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
            },
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: skin.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.adminRequirePasswordChangeLabel,
                        style: DesktopType.rowTitle(skin.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.adminRequirePasswordChangeHint,
                        style: DesktopType.caption(skin.text3),
                      ),
                    ],
                  ),
                ),
                DesktopToggle(
                  value: _requirePasswordChange,
                  label: l10n.adminRequirePasswordChangeLabel,
                  onChanged: (value) {
                    if (!_submitting) {
                      setState(() => _requirePasswordChange = value);
                    }
                  },
                ),
              ],
            ),
          ),
          if (_errorMessage != null &&
              passwordError == null &&
              confirmError == null) ...[
            const SizedBox(height: 14),
            Text(_errorMessage!, style: DesktopType.caption(skin.bad)),
          ],
        ],
      ),
      actions: [
        DesktopButton(
          label: l10n.coreCancel,
          variant: DesktopButtonVariant.ghost,
          onPressed: _submitting ? null : () => closeDesktopModal(context),
        ),
        DesktopButton(
          key: const Key('adminResetPasswordConfirmButton'),
          label: l10n.adminResetPassword,
          icon: DesktopIcons.key,
          variant: DesktopButtonVariant.danger,
          busy: _submitting,
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _errorMessage = l10n.changePasswordEnterNew);
      return;
    }
    if (password.length < 8) {
      setState(() => _errorMessage = l10n.changePasswordMinLength);
      return;
    }
    if (password.length > 64) {
      setState(() => _errorMessage = l10n.loginInitialPasswordLength);
      return;
    }
    if (_confirmController.text != password) {
      setState(() => _errorMessage = l10n.loginInitialPasswordMismatch);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(adminUserControllerProvider.notifier)
          .resetUserPassword(
            userId: widget.user.id,
            newPassword: password,
            requirePasswordChange: _requirePasswordChange,
          );
      if (!mounted) {
        return;
      }
      _passwordController.clear();
      _confirmController.clear();
      closeDesktopModal(context);
      showOmniFeedback(
        context,
        l10n.adminResetPasswordSuccess(widget.user.title),
        severity: OmniFeedbackSeverity.success,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = userFacingErrorText(error, l10n: l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }
}
