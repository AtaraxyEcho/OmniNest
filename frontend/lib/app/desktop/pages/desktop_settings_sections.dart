part of 'desktop_settings_page.dart';

class _ProfileSection extends ConsumerStatefulWidget {
  const _ProfileSection({
    required this.name,
    required this.email,
    required this.role,
    required this.avatarUrl,
    required this.skin,
  });

  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final DesktopSkin skin;

  @override
  ConsumerState<_ProfileSection> createState() => _ProfileSectionState();
}

class _ProfileSectionState extends ConsumerState<_ProfileSection> {
  late final TextEditingController _name = TextEditingController(
    text: widget.name,
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.email,
  );
  final TextEditingController _server = TextEditingController();
  late String _savedName = widget.name;
  late String _savedEmail = widget.email;
  bool _dirty = false;
  bool _saving = false;
  bool _avatarBusy = false;

  @override
  void didUpdateWidget(_ProfileSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dirty &&
        (oldWidget.name != widget.name || oldWidget.email != widget.email)) {
      _savedName = widget.name;
      _savedEmail = widget.email;
      _name.text = widget.name;
      _email.text = widget.email;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _server.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = widget.skin;
    final apiBaseUrl = ref.watch(appEnvironmentProvider)?.apiBaseUrl ?? '';
    final serverText = apiBaseUrl.trim().isEmpty ? '—' : apiBaseUrl.trim();
    if (_server.text != serverText) {
      _server.text = serverText;
    }
    final name = _name.text.trim();
    final email = _email.text.trim();
    final invalidName = name.isEmpty || name.length > 40;
    // 未填邮箱时不视为错误，避免初始空邮箱直接标红报错。
    final invalidEmail =
        email.isNotEmpty &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
    final roleLabel = switch (widget.role.toUpperCase()) {
      'SUPER_ADMIN' => l10n.profileRoleSuperAdmin,
      'ADMIN' => l10n.profileRoleAdmin,
      'MEMBER' => l10n.profileRoleMember,
      'GUEST' => l10n.adminRoleGuest,
      _ => widget.role,
    };
    final subtitleParts = <String>[
      if (email.isNotEmpty) email,
      if (roleLabel.isNotEmpty) roleLabel,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Card(
          child: Wrap(
            spacing: 18,
            runSpacing: 14,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          skin.accent,
                          Color.lerp(skin.accent, skin.bg, 0.35)!,
                        ],
                      ),
                    ),
                    alignment: Alignment.center,
                    child:
                        widget.avatarUrl == null || widget.avatarUrl!.isEmpty
                            ? Text(
                              name.isEmpty
                                  ? '·'
                                  : name.characters.first.toUpperCase(),
                              style: DesktopType.displaySm(skin.accentInk),
                            )
                            : Image.network(
                              widget.avatarUrl!,
                              fit: BoxFit.cover,
                              width: 64,
                              height: 64,
                              cacheWidth: 160,
                              errorBuilder:
                                  (context, error, stack) => Text(
                                    name.isEmpty
                                        ? '·'
                                        : name.characters.first.toUpperCase(),
                                    style: DesktopType.displaySm(
                                      skin.accentInk,
                                    ),
                                  ),
                            ),
                  ),
                  const SizedBox(width: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.isEmpty ? l10n.desktopAccount : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.displaySm(skin.text),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitleParts.isEmpty
                              ? '—'
                              : subtitleParts.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.body(skin.text2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  DesktopButton(
                    label: l10n.profileChangeAvatar,
                    variant: DesktopButtonVariant.soft,
                    busy: _avatarBusy,
                    onPressed: _avatarBusy ? null : _pickAvatar,
                  ),
                  if (widget.avatarUrl?.isNotEmpty == true)
                    DesktopButton(
                      label: l10n.profileRemoveAvatar,
                      variant: DesktopButtonVariant.ghost,
                      busy: _avatarBusy,
                      onPressed: _avatarBusy ? null : _removeAvatar,
                    ),
                ],
              ),
            ],
          ),
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopTextField(
                keyName: 'desktop-profile-display-name',
                controller: _name,
                label: l10n.profileDisplayNameField,
                maxLength: 40,
                error:
                    invalidName ? l10n.desktopProfileDisplayNameInvalid : null,
                onChanged: (_) => setState(() => _dirty = true),
              ),
              const SizedBox(height: 16),
              DesktopTextField(
                keyName: 'desktop-profile-email',
                controller: _email,
                label: l10n.profileEmailField,
                error: invalidEmail ? l10n.profileEmailInvalid : null,
                onChanged: (_) => setState(() => _dirty = true),
              ),
              const SizedBox(height: 16),
              DesktopTextField(
                keyName: 'desktop-profile-server',
                controller: _server,
                label: l10n.desktopServer,
                enabled: false,
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  DesktopButton(
                    label: l10n.profileResetChanges,
                    variant: DesktopButtonVariant.ghost,
                    onPressed: _dirty ? _reset : null,
                  ),
                  const SizedBox(width: 8),
                  DesktopButton(
                    label: l10n.profileSaveChanges,
                    variant: DesktopButtonVariant.primary,
                    busy: _saving,
                    onPressed:
                        !_dirty || _saving || invalidName || invalidEmail
                            ? null
                            : _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _reset() {
    setState(() {
      _name.text = _savedName;
      _email.text = _savedEmail;
      _dirty = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    try {
      await ref
          .read(profileCommandServiceProvider)
          .updateProfile(
            displayName: _name.text.trim(),
            email: _email.text.trim(),
          );
      if (!mounted) return;
      await ref.read(authSessionProvider.notifier).reloadProfile();
      if (!mounted) return;
      setState(() {
        _savedName = _name.text.trim();
        _savedEmail = _email.text.trim();
        _dirty = false;
      });
      showDesktopToast(
        context,
        l10n.profileUpdateSuccess,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.profileSaveChanges, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickAvatar() async {
    final l10n = AppLocalizations.of(context);
    try {
      final selected = await FilePick.pickImages(
        dialogTitle: l10n.profileChangeAvatar,
      );
      if (!mounted || selected.isEmpty) return;
      final file = selected.first;
      final length = await file.length();
      if (!mounted) return;
      if (length != null &&
          length > FileSizeThresholds.desktopAvatarUploadMaxBytes) {
        showDesktopToast(
          context,
          l10n.desktopProfileAvatarSizeError,
          kind: DesktopToastKind.error,
        );
        return;
      }
      final extension = file.extension;
      if (extension == null ||
          !['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        showDesktopToast(
          context,
          l10n.profileAvatarFormatError,
          kind: DesktopToastKind.error,
        );
        return;
      }
      setState(() => _avatarBusy = true);
      final bytes = await file.readBytes();
      if (!mounted) return;
      if (bytes.isEmpty ||
          bytes.length > FileSizeThresholds.desktopAvatarUploadMaxBytes) {
        showDesktopToast(
          context,
          l10n.desktopProfileAvatarSizeError,
          kind: DesktopToastKind.error,
        );
        return;
      }
      await ref
          .read(profileCommandServiceProvider)
          .uploadAvatar(bytes, file.name);
      if (!mounted) return;
      await ref.read(authSessionProvider.notifier).reloadProfile();
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.profileAvatarSuccess,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.profileAvatarFailed, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _removeAvatar() async {
    if (_avatarBusy) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            width: 420,
            eyebrow: l10n.desktopAccount,
            title: l10n.profileRemoveAvatar,
            lead: Icon(
              DesktopIcons.trash,
              size: 20,
              color: DesktopSkin.of(context).bad,
            ),
            content: Text(
              l10n.profileRemoveAvatarConfirmMessage,
              style: DesktopType.dense(DesktopSkin.of(context).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.filesCancel,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label: l10n.profileRemoveAvatar,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _avatarBusy = true);
    try {
      await ref.read(profileCommandServiceProvider).removeAvatar();
      if (!mounted) return;
      await ref.read(authSessionProvider.notifier).reloadProfile();
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.profileAvatarRemoved,
        icon: DesktopIcons.trash,
      );
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.profileRemoveAvatar, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }
}

class _KvRow extends StatelessWidget {
  const _KvRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 160,
            child: Text(label, style: DesktopType.dense(skin.text3)),
          ),
          Expanded(
            child: Text(value, style: DesktopType.denseStrong(skin.text)),
          ),
        ],
      ),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card({required this.child, this.title, this.subtitle});

  final String? title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final compact = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.compact),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCard);
    // 仅对密度内边距做 AnimatedPadding；容器底色直接随 AnimatedTheme 同步插值，避免滞后发灰。
    final box = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: radius,
        ),
        child: AnimatedPadding(
          duration: DesktopMotion.of(context, DesktopMotion.soft),
          curve: DesktopMotion.ease,
          padding:
              compact
                  ? const EdgeInsets.fromLTRB(20, 16, 20, 16)
                  : const EdgeInsets.fromLTRB(24, 22, 24, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null && title!.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title!,
                            style: DesktopType.panelTitle(skin.text),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle!,
                              style: DesktopType.caption(skin.text3),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              child,
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child:
          backdropActive
              ? DesktopGlassSurface(
                borderRadius: radius,
                blur: 24,
                saturation: 1.3,
                child: box,
              )
              : box,
    );
  }
}
