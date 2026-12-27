part of 'profile_page.dart';

/// 个人信息：头像上传/移除 + 显示名称/邮箱编辑（含脏检查与重置）。
class _PmAccountSection extends ConsumerStatefulWidget {
  const _PmAccountSection();

  @override
  ConsumerState<_PmAccountSection> createState() => _PmAccountSectionState();
}

class _PmAccountSectionState extends ConsumerState<_PmAccountSection> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late String _initialName;
  late String _initialEmail;
  bool _saving = false;
  bool _removingAvatar = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authSessionProvider).value?.user;
    _initialName = (user?.displayName ?? user?.username ?? '').trim();
    _initialEmail = (user?.email ?? '').trim();
    _name = TextEditingController(text: _initialName)
      ..addListener(_onFormChanged);
    _email = TextEditingController(text: _initialEmail)
      ..addListener(_onFormChanged);
  }

  @override
  void dispose() {
    _name
      ..removeListener(_onFormChanged)
      ..dispose();
    _email
      ..removeListener(_onFormChanged)
      ..dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _name.text.trim() != _initialName || _email.text.trim() != _initialEmail;

  void _onFormChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _reset() {
    _name.text = _initialName;
    _email.text = _initialEmail;
    _formKey.currentState?.reset();
    setState(() {});
  }

  Future<void> _pickAvatar() async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(profileCommandServiceProvider);
    final result = await FilePick.pickImages();
    if (!mounted || result.isEmpty) {
      return;
    }
    final file = result.first;
    // 先看长度再读字节：选到超大图时 readBytes 会先把整份内容读进内存。
    final length = await file.length();
    if (!mounted) {
      return;
    }
    if (length != null && length > FileSizeThresholds.avatarUploadMaxBytes) {
      showOmniFeedback(context, l10n.profileAvatarSizeError);
      return;
    }
    final bytes = await file.readBytes();
    if (!mounted || bytes.isEmpty) {
      return;
    }
    final extension = file.extension;
    if (extension == null ||
        !['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
      showOmniFeedback(context, l10n.profileAvatarFormatError);
      return;
    }
    if (bytes.length > FileSizeThresholds.avatarUploadMaxBytes) {
      showOmniFeedback(context, l10n.profileAvatarSizeError);
      return;
    }
    try {
      await service.uploadAvatar(bytes, file.name);
      if (!mounted) {
        return;
      }
      await ref.read(authSessionProvider.notifier).reloadProfile();
      if (!mounted) {
        return;
      }
      showOmniFeedback(context, l10n.profileAvatarSuccess);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.profileAvatarFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  Future<void> _removeAvatar() async {
    if (_removingAvatar) return;
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final confirmed = await showMobileConfirmSheet(
      context,
      title: l10n.profileRemoveAvatar,
      message:
          isZh
              ? '确认移除当前头像并恢复默认首字母头像？'
              : 'Remove your current avatar and revert to initials?',
      confirmLabel: l10n.profileRemoveAvatar,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _removingAvatar = true);
    try {
      await ref.read(profileCommandServiceProvider).removeAvatar();
      if (!mounted) {
        return;
      }
      await ref.read(authSessionProvider.notifier).reloadProfile();
      if (!mounted) {
        return;
      }
      showOmniFeedback(context, l10n.profileAvatarRemoved);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.profileRemoveAvatar, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _removingAvatar = false);
      }
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    // 空值与非法格式先在框内内联提示，不打后端。
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final nextName = _name.text.trim();
    final nextEmail = _email.text.trim();
    setState(() => _saving = true);
    try {
      await ref
          .read(profileCommandServiceProvider)
          .updateProfile(displayName: nextName, email: nextEmail);
      if (!mounted) {
        return;
      }
      await ref.read(authSessionProvider.notifier).reloadProfile();
      if (!mounted) {
        return;
      }
      setState(() {
        _initialName = nextName;
        _initialEmail = nextEmail;
      });
      showOmniFeedback(context, l10n.profileUpdateSuccess);
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.profileUpdateFailed, error),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(authSessionProvider).value?.user;
    final avatarUrl = user?.avatarUrl;
    final hasAvatar = avatarUrl != null && avatarUrl.isNotEmpty;
    final displayName =
        user?.displayName ?? user?.username ?? l10n.profileUnknownUser;
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final normalizedRole = user?.role.toUpperCase() ?? '';
    final roleLabel = switch (normalizedRole) {
      'SUPER_ADMIN' => l10n.profileRoleSuperAdmin,
      'ADMIN' => l10n.profileRoleAdmin,
      _ => l10n.profileRoleMember,
    };
    final emailText = _email.text.trim();
    final isLight = env.brightness == Brightness.light;
    final heroCardBg =
        (solidSurface || isLight) ? env.surfaceGlass : env.surfaceTint;
    final hPad = _pmSectionHPad(context);
    final isTablet = hPad == 0.0;
    final tb = TabletV2Tokens.of(context);
    return Form(
      key: _formKey,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          hPad,
          8,
          hPad,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          // 对齐原型 Settings.tsx:100-141 & profile.css:3-41：
          // r28 玻璃卡 + 顶部强调色径向光晕 + 104px 头像 + 32px Serif 姓名 + 邮箱 + 角色/在线双胶囊。
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
              color: heroCardBg,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: env.line09),
              gradient: RadialGradient(
                center: const Alignment(0, -1.05),
                radius: 1.15,
                colors: [
                  env.accent.withValues(alpha: solidSurface ? 0.10 : 0.16),
                  heroCardBg,
                ],
              ),
            ),
            child: Column(
              children: [
                Semantics(
                  button: true,
                  label: l10n.profileChangeAvatar,
                  child: GestureDetector(
                    onTap: _removingAvatar ? null : _pickAvatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _ProfileAvatarChip(
                          avatarUrl: avatarUrl,
                          name: displayName,
                          size: 104,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: env.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: env.sheetSolid,
                                width: 2.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.camera_alt_rounded,
                              size: 16,
                              color: env.onAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: 32, // ignore: font_size_whitelist
                    fontWeight: FontWeight.w400,
                    color: env.ink,
                    height: 1.12,
                  ),
                ),
                if (emailText.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    emailText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: env.inkMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: env.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: env.accent.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OmniIcon(
                            icon: OmniIcons.shield,
                            size: 12,
                            color: env.accentInk,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            roleLabel,
                            style: TextStyle(
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: env.accentInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: env.line07,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: env.line10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: env.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isZh ? '已连接' : 'Connected',
                            style: TextStyle(
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w600,
                              color: env.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (hasAvatar) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed:
                        _removingAvatar
                            ? null
                            : () => unawaited(_removeAvatar()),
                    style: TextButton.styleFrom(
                      foregroundColor: env.statusDanger,
                    ),
                    child: Text(
                      l10n.profileRemoveAvatar,
                      style: const TextStyle(
                        fontSize: AppTypography.labelMicro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              color: heroCardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: env.line09),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _PmTextField(
                  label: l10n.profileDisplayNameField,
                  controller: _name,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  maxLength: ProfileEditDialog.displayNameMaxLength,
                  autofocus: false,
                  validator:
                      (value) =>
                          ProfileEditDialog.validateDisplayName(context, value),
                ),
                const SizedBox(height: 14),
                _PmTextField(
                  label: l10n.profileEmailField,
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  maxLength: ProfileEditDialog.emailMaxLength,
                  validator:
                      (value) =>
                          ProfileEditDialog.validateEmail(context, value),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: env.line07),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: env.line07,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: env.inkMuted,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.profileServerAddress,
                            style: TextStyle(
                              fontSize: AppTypography.labelNano,
                              color: env.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ref.watch(appEnvironmentProvider)?.apiBaseUrl ??
                                '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              color: env.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: env.line07),
                const SizedBox(height: 12),
                // 对齐原型 profile.css `.pf-save`：卡片内底栏集成脏状态圆点 + Reset / Save，
                // 360dp + 1.6x 字号下自动换行避免横向溢出。
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _isDirty ? env.statusWarning : env.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            _isDirty
                                ? (isZh ? '有未保存更改' : 'Unsaved changes')
                                : (isZh ? '已保存全部更改' : 'All changes saved'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.labelMicro,
                              color: env.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: _saving || !_isDirty ? null : _reset,
                          style: TextButton.styleFrom(
                            foregroundColor: env.ink,
                            disabledForegroundColor: env.inkMuted.withValues(
                              alpha: 0.48,
                            ),
                          ),
                          child: Text(l10n.profileResetChanges),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed:
                              _saving || !_isDirty
                                  ? null
                                  : () => unawaited(_save()),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                isTablet ? tb.btnAccent : env.accent,
                            foregroundColor:
                                isTablet ? tb.btnAccentInk : env.onAccent,
                            disabledBackgroundColor: (isTablet
                                    ? tb.btnAccent
                                    : env.accent)
                                .withValues(alpha: 0.28),
                            disabledForegroundColor: (isTablet
                                    ? tb.btnAccentInk
                                    : env.onAccent)
                                .withValues(alpha: 0.55),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: Text(l10n.profileSaveChanges),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: isTablet ? Alignment.centerLeft : Alignment.center,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isTablet ? 240 : double.infinity,
              ),
              child: _PmSecondaryButton(
                label: l10n.profileSwitchServer,
                onPressed:
                    () =>
                        unawaited(_confirmAndChangeServer(context, ref, l10n)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
