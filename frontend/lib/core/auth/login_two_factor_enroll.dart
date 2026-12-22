part of 'login_two_factor_panel.dart';

/// 强制角色两步验证注册引导的三个子步骤。
///
/// 改密与 TOTP 绑定此前直接用原生 Material 输入框（浮动标签 + 前缀图标 +
/// 描边），与登录卡本身的 `.login-card label` 体系割裂；移动态统一改走
/// [AuthMobileField]，桌面态保留工位皮的原样控件。
extension _LoginTwoFactorEnroll on _LoginTwoFactorPanelState {
  Widget _buildEnrollPasswordStep(AppLocalizations l10n) {
    final mode = _mode;
    final metrics = AuthFieldMetrics.of(mode);
    if (mode.isMobileForm) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthMobileField(
            fieldKey: const Key('twoFactorEnrollPasswordField'),
            controller: _passwordController,
            metrics: metrics,
            hintText: l10n.twoFactorEnrollPasswordLabel,
            obscureText: _obscurePassword,
            autofocus: true,
            suffix: _PasswordVisibilityToggle(
              obscured: _obscurePassword,
              onToggle:
                  () =>
                      _updateState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          const SizedBox(height: 20),
          AuthPrimaryButton(
            buttonKey: const Key('twoFactorEnrollContinueButton'),
            label: l10n.twoFactorEnrollContinue,
            onPressed: _submitEnrollPassword,
            mode: mode,
            busy: _submitting,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const Key('twoFactorEnrollPasswordField'),
          controller: _passwordController,
          obscureText: _obscurePassword,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.twoFactorEnrollPasswordLabel,
            hintText: l10n.twoFactorEnrollPasswordHint,
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: Semantics(
              tooltip:
                  _obscurePassword
                      ? l10n.loginShowPassword
                      : l10n.loginHidePassword,
              child: IconButton(
                tooltip: null,
                onPressed:
                    () => _updateState(
                      () => _obscurePassword = !_obscurePassword,
                    ),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('twoFactorEnrollContinueButton'),
          onPressed: _submitting ? null : _submitEnrollPassword,
          icon:
              _submitting
                  ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Icon(Icons.qr_code_rounded),
          label: Text(l10n.twoFactorEnrollContinue),
        ),
      ],
    );
  }

  Future<void> _submitEnrollPassword() async {
    final password = _passwordController.text;
    if (password.isEmpty) {
      _updateState(
        () =>
            _errorMessage =
                AppLocalizations.of(context).twoFactorEnrollPasswordHint,
      );
      return;
    }
    await _run(() async {
      _setupData = await ref
          .read(authClientProvider)
          .bootstrapTwoFactorSetup(
            challengeToken: widget.challenge.challengeToken,
            password: password,
          );
      if (!mounted) {
        return;
      }
      _updateState(() => _enrollStep = _EnrollStep.scan);
    });
  }

  Widget _buildEnrollScanStep(AppLocalizations l10n) {
    final setup = _setupData;
    final mode = _mode;
    final mobileForm = mode.isMobileForm;
    final metrics = AuthFieldMetrics.of(mode);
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
              // 二维码必须落在纯白底上，扫码器才认得；这是功能性底色，不随极性翻。
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: QrImageView(
              key: const Key('twoFactorEnrollQr'),
              data: setup.otpauthUri,
              size: 176,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.twoFactorEnrollScanHint,
          textAlign: TextAlign.center,
          style:
              mobileForm
                  ? TextStyle(
                    color: context.env.inkMuted,
                    fontFamily: AppTypography.mobileFontFamily,
                    fontSize: AppTypography.bodySmall,
                    height: 1.5,
                  )
                  : Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
        ),
        const SizedBox(height: 12),
        if (mobileForm)
          AuthGhostButton(
            label: l10n.twoFactorEnrollSecretLabel,
            icon: OmniIcons.check,
            onPressed: () => _copyToClipboard(setup.secret, l10n),
          )
        else
          OutlinedButton.icon(
            onPressed: () => _copyToClipboard(setup.secret, l10n),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(l10n.twoFactorEnrollSecretLabel),
          ),
        const SizedBox(height: 18),
        if (mobileForm)
          AuthMobileField(
            fieldKey: const Key('twoFactorEnrollCodeField'),
            controller: _codeController,
            metrics: metrics,
            hintText: l10n.loginTwoFactorCodeHint,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitEnrollCode(),
          )
        else
          TextFormField(
            key: const Key('twoFactorEnrollCodeField'),
            controller: _codeController,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitEnrollCode(),
            decoration: InputDecoration(
              labelText: l10n.loginTwoFactorCodeLabel,
              hintText: l10n.loginTwoFactorCodeHint,
              prefixIcon: const Icon(Icons.pin_outlined),
            ),
          ),
        const SizedBox(height: 20),
        if (mobileForm)
          AuthPrimaryButton(
            buttonKey: const Key('twoFactorEnrollConfirmButton'),
            label: l10n.twoFactorEnrollConfirmCode,
            onPressed: _submitEnrollCode,
            mode: mode,
            busy: _submitting,
            icon: OmniIcons.check,
          )
        else
          FilledButton.icon(
            key: const Key('twoFactorEnrollConfirmButton'),
            onPressed: _submitting ? null : _submitEnrollCode,
            icon:
                _submitting
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.check_rounded),
            label: Text(l10n.twoFactorEnrollConfirmCode),
          ),
      ],
    );
  }

  Future<void> _submitEnrollCode() async {
    final code = _codeController.text.trim();
    if (code.length != 6) {
      _updateState(
        () =>
            _errorMessage = AppLocalizations.of(context).loginTwoFactorCodeHint,
      );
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
      _updateState(() => _enrollStep = _EnrollStep.codes);
    });
  }

  Widget _buildEnrollCodesStep(AppLocalizations l10n) {
    final enableData = _enableData;
    final mode = _mode;
    final mobileForm = mode.isMobileForm;
    final env = context.env;
    if (enableData == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.twoFactorEnrollBackupTitle,
          style:
              mobileForm
                  ? TextStyle(
                    color: env.ink,
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSection,
                    fontWeight: FontWeight.w400,
                  )
                  : Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          l10n.twoFactorEnrollBackupHint,
          style:
              mobileForm
                  ? TextStyle(
                    color: env.inkMuted,
                    fontFamily: AppTypography.mobileFontFamily,
                    fontSize: AppTypography.bodySmall,
                    height: 1.5,
                  )
                  : Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final code in enableData.backupCodes)
              SelectableText(
                code,
                style: TextStyle(
                  color: mobileForm ? env.ink : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (mobileForm)
          AuthGhostButton(
            label: l10n.twoFactorCopyCodes,
            icon: OmniIcons.check,
            onPressed:
                () => _copyToClipboard(enableData.backupCodes.join('\n'), l10n),
          )
        else
          OutlinedButton.icon(
            onPressed:
                () => _copyToClipboard(enableData.backupCodes.join('\n'), l10n),
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: Text(l10n.twoFactorCopyCodes),
          ),
        const SizedBox(height: 10),
        if (mobileForm)
          AuthCheckRow(
            rowKey: const Key('twoFactorCodesSavedCheck'),
            value: _codesSaved,
            label: l10n.twoFactorEnrollBackupSavedCheck,
            onChanged: (value) => _updateState(() => _codesSaved = value),
          )
        else
          CheckboxListTile(
            key: const Key('twoFactorCodesSavedCheck'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _codesSaved,
            onChanged:
                (value) => _updateState(() => _codesSaved = value ?? false),
            title: Text(l10n.twoFactorEnrollBackupSavedCheck),
          ),
        const SizedBox(height: 8),
        if (mobileForm)
          AuthPrimaryButton(
            buttonKey: const Key('twoFactorEnrollFinishButton'),
            label: l10n.twoFactorEnrollSavedAndFinish,
            onPressed:
                (_submitting || !_codesSaved) ? null : _submitEnrollFinish,
            mode: mode,
            busy: _submitting,
            icon: OmniIcons.check,
          )
        else
          FilledButton.icon(
            key: const Key('twoFactorEnrollFinishButton'),
            onPressed:
                (_submitting || !_codesSaved) ? null : _submitEnrollFinish,
            icon:
                _submitting
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.login_rounded),
            label: Text(l10n.twoFactorEnrollSavedAndFinish),
          ),
      ],
    );
  }

  Future<void> _submitEnrollFinish() async {
    final enableData = _enableData;
    if (enableData == null) {
      return;
    }
    await _run(
      () => ref
          .read(authSessionProvider.notifier)
          .completeTwoFactorEnrollment(finalizeToken: enableData.finalizeToken),
      widget.onLoginSucceeded,
    );
  }
}
