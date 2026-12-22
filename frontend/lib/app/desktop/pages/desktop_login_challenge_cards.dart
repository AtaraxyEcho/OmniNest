part of 'desktop_login_page.dart';

enum _DesktopEnrollStep { password, scan, codes }

/// 桌面端强制修改初始密码与强制 2FA 注册卡片，完全采用桌面设计语言。
class _DesktopChallengeCard extends ConsumerStatefulWidget {
  const _DesktopChallengeCard({
    required this.challenge,
    required this.errorMessage,
    required this.onSucceeded,
    required this.onBack,
    super.key,
  });

  final AuthChallenge challenge;
  final String? errorMessage;
  final VoidCallback onSucceeded;
  final VoidCallback onBack;

  @override
  ConsumerState<_DesktopChallengeCard> createState() =>
      _DesktopChallengeCardState();
}

class _DesktopChallengeCardState extends ConsumerState<_DesktopChallengeCard> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirmPassword = TextEditingController();
  final TextEditingController _code = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  bool _codesSaved = false;
  String? _error;
  _DesktopEnrollStep _step = _DesktopEnrollStep.password;
  TwoFactorSetupData? _setupData;
  TwoFactorBootstrapEnableData? _enableData;

  @override
  void dispose() {
    _password.dispose();
    _confirmPassword.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submitInitialPassword() async {
    final l10n = AppLocalizations.of(context);
    final pwd = _password.text;
    if (pwd.length < 8 || pwd.length > 64) {
      setState(() => _error = l10n.loginInitialPasswordLength);
      return;
    }
    if (pwd != _confirmPassword.text) {
      setState(() => _error = l10n.loginInitialPasswordMismatch);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final ok = await ref
        .read(loginPageControllerProvider.notifier)
        .completeRequiredPasswordChange(
          challengeToken: widget.challenge.challengeToken,
          newPassword: pwd,
        );
    if (!mounted) {
      return;
    }
    if (ok) {
      widget.onSucceeded();
    } else {
      setState(() => _submitting = false);
    }
  }

  Future<void> _submitEnrollPassword() async {
    final l10n = AppLocalizations.of(context);
    final pwd = _password.text;
    if (pwd.isEmpty) {
      setState(() => _error = l10n.twoFactorEnrollPasswordHint);
      return;
    }
    await _run(() async {
      _setupData = await ref
          .read(authClientProvider)
          .bootstrapTwoFactorSetup(
            challengeToken: widget.challenge.challengeToken,
            password: pwd,
          );
      if (!mounted) {
        return;
      }
      setState(() => _step = _DesktopEnrollStep.scan);
    });
  }

  Future<void> _submitEnrollCode() async {
    final l10n = AppLocalizations.of(context);
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = l10n.loginTwoFactorCodeHint);
      return;
    }
    await _run(() async {
      _enableData = await ref
          .read(authClientProvider)
          .bootstrapTwoFactorEnable(
            challengeToken: widget.challenge.challengeToken,
            code: code,
          );
      if (!mounted) {
        return;
      }
      setState(() => _step = _DesktopEnrollStep.codes);
    });
  }

  Future<void> _submitEnrollFinish() async {
    final data = _enableData;
    if (data == null) {
      return;
    }
    await _run(() async {
      await ref
          .read(authSessionProvider.notifier)
          .completeTwoFactorEnrollment(finalizeToken: data.finalizeToken);
      if (mounted) {
        widget.onSucceeded();
      }
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await action();
    } on Object catch (error) {
      if (mounted) {
        setState(() => _error = errorReason(error, l10n));
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _copy(String value, AppLocalizations l10n) async {
    final copied = await copyTextToClipboard(value);
    if (!mounted) {
      return;
    }
    showOmniFeedback(
      context,
      copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
      severity:
          copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final isPwd = widget.challenge.isPasswordChange;
    final error = _error ?? widget.errorMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DesktopEyebrow(
          isPwd ? l10n.profileChangePassword : l10n.profileTwoFactorTitle,
        ),
        const SizedBox(height: 8),
        Text(
          isPwd
              ? l10n.loginInitialPasswordChangeTitle
              : l10n.twoFactorEnrollTitle,
          style: DesktopType.authTitle(skin.text),
        ),
        const SizedBox(height: 8),
        Text(
          isPwd
              ? l10n.loginInitialPasswordChangeSubtitle
              : l10n.twoFactorEnrollSubtitle,
          style: DesktopType.body(skin.text2),
        ),
        const SizedBox(height: 24),
        if (isPwd)
          ..._buildPasswordChangeBody(l10n)
        else
          switch (_step) {
            _DesktopEnrollStep.password => _buildEnrollPassword(l10n),
            _DesktopEnrollStep.scan => _buildEnrollScan(l10n, skin),
            _DesktopEnrollStep.codes => _buildEnrollCodes(l10n, skin),
          },
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error, style: DesktopType.dense(skin.bad)),
        ],
        const SizedBox(height: 18),
        Center(
          child: DesktopLink(
            label: l10n.desktopBackToSignIn,
            trailing: false,
            onPressed: _submitting ? null : widget.onBack,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildPasswordChangeBody(AppLocalizations l10n) {
    return [
      DesktopTextField(
        key: const Key('initialPasswordField'),
        controller: _password,
        label: l10n.loginInitialPasswordLabel,
        obscure: _obscure,
        autofocus: true,
        enabled: !_submitting,
        trailing: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: DesktopIconButton(
            icon: _obscure ? DesktopIcons.eye : DesktopIcons.eyeOff,
            size: 28,
            tooltip: _obscure ? l10n.loginShowPassword : l10n.loginHidePassword,
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ),
      ),
      const SizedBox(height: 14),
      DesktopTextField(
        key: const Key('initialPasswordConfirmField'),
        controller: _confirmPassword,
        label: l10n.loginInitialPasswordConfirmLabel,
        obscure: _obscure,
        enabled: !_submitting,
        onSubmitted: (_) => _submitting ? null : _submitInitialPassword(),
      ),
      const SizedBox(height: 20),
      DesktopButton(
        key: const Key('initialPasswordChangeButton'),
        label: l10n.loginInitialPasswordChangeAction,
        icon: DesktopIcons.check,
        variant: DesktopButtonVariant.primary,
        large: true,
        fullWidth: true,
        busy: _submitting,
        onPressed: _submitting ? null : _submitInitialPassword,
      ),
    ];
  }

  Widget _buildEnrollPassword(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopTextField(
          key: const Key('twoFactorEnrollPasswordField'),
          controller: _password,
          label: l10n.twoFactorEnrollPasswordLabel,
          hint: l10n.twoFactorEnrollPasswordHint,
          obscure: _obscure,
          autofocus: true,
          enabled: !_submitting,
          onSubmitted: (_) => _submitting ? null : _submitEnrollPassword(),
          trailing: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: DesktopIconButton(
              icon: _obscure ? DesktopIcons.eye : DesktopIcons.eyeOff,
              size: 28,
              tooltip:
                  _obscure ? l10n.loginShowPassword : l10n.loginHidePassword,
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 20),
        DesktopButton(
          key: const Key('twoFactorEnrollContinueButton'),
          label: l10n.twoFactorEnrollContinue,
          variant: DesktopButtonVariant.primary,
          large: true,
          fullWidth: true,
          busy: _submitting,
          onPressed: _submitting ? null : _submitEnrollPassword,
        ),
      ],
    );
  }

  Widget _buildEnrollScan(AppLocalizations l10n, DesktopSkin skin) {
    final setup = _setupData;
    if (setup == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: QrImageView(
              key: const Key('twoFactorEnrollQr'),
              data: setup.otpauthUri,
              size: 168,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.twoFactorEnrollScanHint,
          textAlign: TextAlign.center,
          style: DesktopType.caption(skin.text2),
        ),
        const SizedBox(height: 12),
        DesktopButton(
          label: l10n.twoFactorEnrollSecretLabel,
          icon: DesktopIcons.copy,
          variant: DesktopButtonVariant.soft,
          fullWidth: true,
          onPressed: () => _copy(setup.secret, l10n),
        ),
        const SizedBox(height: 14),
        DesktopTextField(
          key: const Key('twoFactorEnrollCodeField'),
          controller: _code,
          label: l10n.loginTwoFactorCodeLabel,
          hint: l10n.loginTwoFactorCodeHint,
          autofocus: true,
          enabled: !_submitting,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onSubmitted: (_) => _submitting ? null : _submitEnrollCode(),
        ),
        const SizedBox(height: 18),
        DesktopButton(
          key: const Key('twoFactorEnrollConfirmButton'),
          label: l10n.twoFactorEnrollConfirmCode,
          icon: DesktopIcons.check,
          variant: DesktopButtonVariant.primary,
          large: true,
          fullWidth: true,
          busy: _submitting,
          onPressed: _submitting ? null : _submitEnrollCode,
        ),
      ],
    );
  }

  Widget _buildEnrollCodes(AppLocalizations l10n, DesktopSkin skin) {
    final data = _enableData;
    if (data == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.twoFactorEnrollBackupTitle,
          style: DesktopType.cardTitle(skin.text),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.twoFactorEnrollBackupHint,
          style: DesktopType.caption(skin.text2),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: skin.raise,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusButton),
            border: Border.all(color: skin.line),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final code in data.backupCodes)
                SelectableText(code, style: DesktopType.mono(skin.text)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        DesktopButton(
          label: l10n.twoFactorCopyCodes,
          icon: DesktopIcons.copy,
          variant: DesktopButtonVariant.soft,
          fullWidth: true,
          onPressed: () => _copy(data.backupCodes.join('\n'), l10n),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.twoFactorEnrollBackupSavedCheck,
                style: DesktopType.dense(skin.text2),
              ),
            ),
            const SizedBox(width: 12),
            DesktopToggle(
              key: const Key('twoFactorCodesSavedCheck'),
              value: _codesSaved,
              label: l10n.twoFactorEnrollBackupSavedCheck,
              onChanged: (value) => setState(() => _codesSaved = value),
            ),
          ],
        ),
        const SizedBox(height: 18),
        DesktopButton(
          key: const Key('twoFactorEnrollFinishButton'),
          label: l10n.twoFactorEnrollSavedAndFinish,
          icon: DesktopIcons.check,
          variant: DesktopButtonVariant.primary,
          large: true,
          fullWidth: true,
          busy: _submitting,
          onPressed: (_submitting || !_codesSaved) ? null : _submitEnrollFinish,
        ),
      ],
    );
  }
}
