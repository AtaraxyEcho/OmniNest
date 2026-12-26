part of 'initial_setup_page.dart';

/// 安装向导的两步验证分区：生成秘钥（QR/手输）、确认码与一次性备份码面板。
///
/// 这些构件只读 `_totpSetup`/`_totpLoading` 等瞬时状态并回写表单控制器，
/// 与账户表单本身的校验流程互不依赖，因此从页面主体拆出。
extension _InitialSetupPageTwoFactor on _InitialSetupPageState {
  List<Widget> _twoFactorSection(
    AppLocalizations l10n, {
    required bool desktop,
    AuthViewportMode mode = AuthViewportMode.phone,
  }) {
    final setup = _totpSetup;
    final metrics = AuthFieldMetrics.of(mode);
    final env = context.env;
    return [
      const SizedBox(height: 6),
      if (desktop)
        _sectionHeader(
          context,
          l10n.setupTwoFactorSection,
          Icons.phonelink_lock_outlined,
        )
      else
        AuthGroupLabel(l10n.setupTwoFactorSection),
      const SizedBox(height: 12),
      if (desktop)
        Text(
          l10n.setupTwoFactorHint,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        )
      else
        Text(
          l10n.setupTwoFactorHint,
          style: TextStyle(
            color: env.inkMuted,
            fontFamily: AppTypography.mobileFontFamily,
            fontSize: AppTypography.bodySmall,
            height: 1.5,
          ),
        ),
      const SizedBox(height: 14),
      if (setup == null)
        if (desktop)
          FilledButton.tonalIcon(
            key: const Key('setupTwoFactorGenerateButton'),
            onPressed: _totpLoading ? null : _fetchTotpSecret,
            icon:
                _totpLoading
                    ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.qr_code_rounded),
            label: Text(l10n.setupTwoFactorGenerate),
          )
        else
          AuthGhostButton(
            buttonKey: const Key('setupTwoFactorGenerateButton'),
            label: l10n.setupTwoFactorGenerate,
            icon: OmniIcons.key,
            busy: _totpLoading,
            onPressed: _fetchTotpSecret,
          )
      else ...[
        Center(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              // 二维码必须落在纯白底上，扫码器才认得；这是功能性底色，不随极性翻。
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: QrImageView(
              key: const Key('setupTwoFactorQr'),
              data: setup.otpauthUri,
              size: 168,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.twoFactorEnrollScanHint,
          textAlign: TextAlign.center,
          style:
              desktop
                  ? Theme.of(context).textTheme.bodySmall
                  : TextStyle(
                    color: env.inkMuted,
                    fontFamily: AppTypography.mobileFontFamily,
                    fontSize: AppTypography.bodySmall,
                    height: 1.5,
                  ),
        ),
        const SizedBox(height: 10),
        if (desktop)
          OutlinedButton.icon(
            onPressed: () async {
              final copied = await copyTextToClipboard(setup.secret);
              if (!mounted) return;
              showOmniFeedback(
                context,
                copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
                severity:
                    copied
                        ? OmniFeedbackSeverity.success
                        : OmniFeedbackSeverity.error,
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(l10n.twoFactorEnrollSecretLabel),
          )
        else
          AuthGhostButton(
            label: l10n.twoFactorEnrollSecretLabel,
            icon: OmniIcons.check,
            onPressed: () async {
              final copied = await copyTextToClipboard(setup.secret);
              if (!mounted) return;
              showOmniFeedback(
                context,
                copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
                severity:
                    copied
                        ? OmniFeedbackSeverity.success
                        : OmniFeedbackSeverity.error,
              );
            },
          ),
        const SizedBox(height: 8),
        if (desktop)
          TextButton.icon(
            onPressed: _totpLoading ? null : _fetchTotpSecret,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(l10n.setupTwoFactorRegenerate),
          )
        else
          AuthTextLinkButton(
            label: l10n.setupTwoFactorRegenerate,
            icon: OmniIcons.refresh,
            onPressed: _totpLoading ? null : _fetchTotpSecret,
          ),
        const SizedBox(height: 10),
        if (desktop)
          TextFormField(
            key: const Key('setupTwoFactorCodeField'),
            controller: _totpCodeController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: l10n.loginTwoFactorCodeLabel,
              hintText: l10n.loginTwoFactorCodeHint,
              prefixIcon: const Icon(Icons.pin_outlined),
            ),
            validator: (value) {
              if (value == null || value.trim().length != 6) {
                return l10n.loginTwoFactorCodeHint;
              }
              return null;
            },
          )
        else
          AuthMobileField(
            fieldKey: const Key('setupTwoFactorCodeField'),
            controller: _totpCodeController,
            metrics: metrics,
            hintText: l10n.loginTwoFactorCodeHint,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (value) {
              if (value == null || value.trim().length != 6) {
                return l10n.loginTwoFactorCodeHint;
              }
              return null;
            },
          ),
      ],
    ];
  }

  /// 备份码确认面板：安装启用两步验证后的一次性备份码展示与保存确认。
  Widget _backupCodesPanel(
    BuildContext context,
    List<String> codes, {
    required AuthViewportMode mode,
  }) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final mobile = mode.isMobileForm;
    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mobile)
          AuthCardTitle(label: l10n.twoFactorEnrollBackupTitle, mode: mode)
        else
          Text(
            l10n.twoFactorEnrollBackupTitle,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        const SizedBox(height: 8),
        if (mobile)
          AuthCardDescription(label: l10n.twoFactorEnrollBackupHint, mode: mode)
        else
          Text(
            l10n.twoFactorEnrollBackupHint,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final code in codes)
              SelectableText(
                code,
                style: TextStyle(
                  color: mobile ? env.ink : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (mobile)
          AuthGhostButton(
            label: l10n.twoFactorCopyCodes,
            icon: OmniIcons.check,
            onPressed: () async {
              final copied = await copyTextToClipboard(codes.join('\n'));
              if (!context.mounted) {
                return;
              }
              showOmniFeedback(
                context,
                copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
                severity:
                    copied
                        ? OmniFeedbackSeverity.success
                        : OmniFeedbackSeverity.error,
              );
            },
          )
        else
          OutlinedButton.icon(
            onPressed: () async {
              final copied = await copyTextToClipboard(codes.join('\n'));
              if (!context.mounted) {
                return;
              }
              showOmniFeedback(
                context,
                copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
                severity:
                    copied
                        ? OmniFeedbackSeverity.success
                        : OmniFeedbackSeverity.error,
              );
            },
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: Text(l10n.twoFactorCopyCodes),
          ),
        const SizedBox(height: 10),
        if (mobile)
          AuthCheckRow(
            rowKey: const Key('setupBackupCodesSavedCheck'),
            value: _codesSaved,
            label: l10n.twoFactorEnrollBackupSavedCheck,
            onChanged: (value) => _updateState(() => _codesSaved = value),
          )
        else
          CheckboxListTile(
            key: const Key('setupBackupCodesSavedCheck'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _codesSaved,
            onChanged:
                (value) => _updateState(() => _codesSaved = value ?? false),
            title: Text(l10n.twoFactorEnrollBackupSavedCheck),
          ),
        const SizedBox(height: 12),
        if (mobile)
          AuthPrimaryButton(
            buttonKey: const Key('setupBackupCodesDoneButton'),
            label: l10n.setupTwoFactorGoLogin,
            onPressed: _codesSaved ? _finishBackupCodes : null,
            mode: mode,
            busy: _submitting,
            icon: OmniIcons.check,
          )
        else
          FilledButton.icon(
            key: const Key('setupBackupCodesDoneButton'),
            onPressed: _codesSaved ? _finishBackupCodes : null,
            icon: const Icon(Icons.login_rounded),
            label: Text(l10n.setupTwoFactorGoLogin),
          ),
      ],
    );
    if (mode.isTabletLandscape) {
      return AuthSplitLayout(
        form: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: AuthCardSurface(mode: mode, child: card),
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child:
              mobile
                  ? AuthCardSurface(mode: mode, child: card)
                  : _SetupFormSurface(compact: false, child: card),
        ),
      ),
    );
  }
}
