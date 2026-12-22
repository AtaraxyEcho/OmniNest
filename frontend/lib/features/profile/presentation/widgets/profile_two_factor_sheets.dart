part of 'profile_two_factor_card.dart';

class _MobileTwoFactorSheetShell extends StatelessWidget {
  const _MobileTwoFactorSheetShell({
    required this.title,
    required this.body,
    required this.actions,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: env.sheetSolid,
          borderRadius: mobileSheetBorderRadius(context),
          border:
              isMobileTabletModal(context)
                  ? Border.all(color: env.line09)
                  : Border(top: BorderSide(color: env.line09)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MobileSheetDragHandle(topMargin: 0, bottomMargin: 12),
                MobileSheetTitleBar(
                  title: title,
                  padding: const EdgeInsets.fromLTRB(0, 0, 0, 14),
                ),
                body,
                const SizedBox(height: 18),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

ButtonStyle _mobileTwoFactorPrimaryStyle(MobileEnvPalette env) =>
    TextButton.styleFrom(
      backgroundColor: env.accent,
      foregroundColor: env.onAccent,
      minimumSize: const Size.fromHeight(46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    );

ButtonStyle _mobileTwoFactorSecondaryStyle(MobileEnvPalette env) =>
    TextButton.styleFrom(
      foregroundColor: env.ink,
      minimumSize: const Size.fromHeight(44),
      side: BorderSide(color: env.line12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    );

class _TwoFactorDisableDialog extends ConsumerStatefulWidget {
  const _TwoFactorDisableDialog({this.mobileSheet = false});

  final bool mobileSheet;

  @override
  ConsumerState<_TwoFactorDisableDialog> createState() =>
      _TwoFactorDisableDialogState();
}

class _TwoFactorDisableDialogState
    extends ConsumerState<_TwoFactorDisableDialog> {
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (widget.mobileSheet || DesktopSkin.maybeOf(context) == null) {
      Navigator.of(context).pop();
    } else {
      closeDesktopModal(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final desktopSkin =
        widget.mobileSheet ? null : DesktopSkin.maybeOf(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.twoFactorDisableHint,
          style:
              desktopSkin != null ? DesktopType.body(desktopSkin.text2) : null,
        ),
        const SizedBox(height: 14),
        if (desktopSkin != null)
          DesktopTextField(
            key: const Key('profileTwoFactorDisablePasswordField'),
            controller: _passwordController,
            label: l10n.twoFactorEnrollPasswordLabel,
            obscure: _obscurePassword,
            autofocus: true,
            trailing: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: DesktopIconButton(
                icon: _obscurePassword ? DesktopIcons.eye : DesktopIcons.eyeOff,
                size: 28,
                tooltip: l10n.loginShowPassword,
                onPressed:
                    () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          )
        else
          TextFormField(
            key: const Key('profileTwoFactorDisablePasswordField'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.twoFactorEnrollPasswordLabel,
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: l10n.loginShowPassword,
                onPressed:
                    () => setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        if (desktopSkin != null)
          DesktopTextField(
            key: const Key('profileTwoFactorDisableCodeField'),
            controller: _codeController,
            label: l10n.loginTwoFactorCodeLabel,
            hint: l10n.loginTwoFactorCodeHint,
            onSubmitted: (_) => _submitting ? null : _submit(),
          )
        else
          TextFormField(
            key: const Key('profileTwoFactorDisableCodeField'),
            controller: _codeController,
            keyboardType: TextInputType.text,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: l10n.loginTwoFactorCodeLabel,
              hintText: l10n.loginTwoFactorCodeHint,
              helperText: l10n.loginTwoFactorUseBackupHint,
              prefixIcon: const Icon(Icons.pin_outlined),
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style:
                desktopSkin != null
                    ? DesktopType.dense(desktopSkin.bad)
                    : TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
    if (widget.mobileSheet) {
      final env = context.env;
      return _MobileTwoFactorSheetShell(
        title: l10n.profileTwoFactorDisableAction,
        body: body,
        actions: [
          TextButton(
            key: const Key('profileTwoFactorDisableButton'),
            onPressed: _submitting ? null : _submit,
            style: TextButton.styleFrom(
              backgroundColor: env.statusDanger,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            child: Text(l10n.profileTwoFactorDisableConfirm),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _submitting ? null : _dismiss,
            style: _mobileTwoFactorSecondaryStyle(env),
            child: Text(l10n.coreCancel),
          ),
        ],
      );
    }
    if (DesktopSkin.maybeOf(context) != null) {
      return DesktopDialog(
        width: 420,
        title: l10n.profileTwoFactorDisableAction,
        content: body,
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : _dismiss,
          ),
          DesktopButton(
            key: const Key('profileTwoFactorDisableButton'),
            label: l10n.profileTwoFactorDisableConfirm,
            variant: DesktopButtonVariant.danger,
            onPressed: _submitting ? null : _submit,
          ),
        ],
      );
    }
    return WorkstationDialogFrame(
      title: l10n.profileTwoFactorDisableAction,
      headerLabel: l10n.profileGroupSecurity.toUpperCase(),
      body: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: body,
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : _dismiss,
          child: Text(l10n.coreCancel),
        ),
        FilledButton(
          key: const Key('profileTwoFactorDisableButton'),
          onPressed: _submitting ? null : _submit,
          child: Text(l10n.profileTwoFactorDisableConfirm),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(twoFactorControllerProvider)
          .disable(
            password: _passwordController.text,
            code: _codeController.text,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(profileTwoFactorStatusProvider);
      ref.invalidate(profileTwoFactorBackupCodesProvider);
      _dismiss();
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
}
