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
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Center(
            child: Column(
              children: [
                Semantics(
                  button: true,
                  label: l10n.profileChangeAvatar,
                  child: GestureDetector(
                    onTap: _pickAvatar,
                    child: _ProfileAvatarChip(
                      avatarUrl: avatarUrl,
                      name: displayName,
                      size: 76,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _removingAvatar ? null : _pickAvatar,
                      child: Text(
                        l10n.profileChangeAvatar,
                        style: TextStyle(
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w600,
                          color: context.env.accentInk,
                        ),
                      ),
                    ),
                    if (hasAvatar)
                      TextButton(
                        onPressed:
                            _removingAvatar
                                ? null
                                : () => unawaited(_removeAvatar()),
                        style: TextButton.styleFrom(
                          foregroundColor: context.env.statusDanger,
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
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _PmTextField(
            label: l10n.profileDisplayNameField,
            controller: _name,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.next,
            maxLength: ProfileEditDialog.displayNameMaxLength,
            // 分区进入不自动聚焦：该视图还承担头像更换，软键盘会遮住首屏。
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
                (value) => ProfileEditDialog.validateEmail(context, value),
          ),
          const SizedBox(height: 22),
          _PmPrimaryButton(
            label: l10n.profileSaveChanges,
            onPressed: _saving || !_isDirty ? null : () => unawaited(_save()),
          ),
          const SizedBox(height: 8),
          _PmSecondaryButton(
            label: l10n.profileResetChanges,
            onPressed: _saving || !_isDirty ? null : _reset,
          ),
        ],
      ),
    );
  }
}
