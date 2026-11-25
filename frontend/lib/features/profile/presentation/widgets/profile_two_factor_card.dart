import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/profile/application/two_factor_controller.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_two_factor_backup_codes_dialog.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';

final profileTwoFactorStatusProvider =
    FutureProvider.autoDispose<TwoFactorStatusData>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(twoFactorControllerProvider).status();
    });

/// 个人资料安全分区的两步验证管理行：状态展示、自助开启向导、密码复核关闭。
class ProfileTwoFactorCard extends ConsumerWidget {
  const ProfileTwoFactorCard({
    this.framed = true,
    this.showTitle = true,
    super.key,
  });

  /// 桌面分区内由凭证卡提供表面；移动端底部弹层补一层内边距。
  final bool framed;
  final bool showTitle;

  Widget _wrap({required Widget child}) {
    if (!framed) {
      return Padding(padding: const EdgeInsets.all(12), child: child);
    }
    return child;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = ref.watch(profileTwoFactorStatusProvider);
    return _wrap(
      child: status.when(
        loading:
            () => SizedBox(
              // 行内子块等自己的 provider 时用静态占位：整屏动画指示至多
              // 一处，此前这里与会话面板各画一条进度，同屏两个动画。
              height: 44,
              child: Center(
                child: Container(
                  width: 160,
                  height: 10,
                  color: scheme.surfaceContainerHighest,
                ),
              ),
            ),
        error:
            (_, _) => Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.profileTwoFactorLoadFailed)),
                WorkstationIconButton(
                  tooltip: l10n.coreRetry,
                  icon: Icons.refresh_rounded,
                  onPressed:
                      () => ref.invalidate(profileTwoFactorStatusProvider),
                ),
              ],
            ),
        data: (value) {
          final subtitle =
              value.enabled
                  ? l10n.profileTwoFactorEnabled
                  : (value.required
                      ? l10n.profileTwoFactorRequiredBadge
                      : l10n.profileTwoFactorDisabled);
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showTitle)
                      Text(
                        l10n.profileTwoFactorTitle,
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurface,
                        ),
                      ),
                    if (showTitle) const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              if (DesktopShellScope.isHosted(context))
                DesktopButton(
                  label:
                      value.enabled
                          ? l10n.profileTwoFactorManageAction
                          : l10n.profileTwoFactorEnableAction,
                  variant:
                      value.enabled
                          ? DesktopButtonVariant.soft
                          : DesktopButtonVariant.primary,
                  onPressed:
                      value.enabled
                          ? () => _showManageDialog(context)
                          : () => _showEnableDialog(context, ref),
                )
              else
                WorkstationActionButton(
                  label:
                      value.enabled
                          ? l10n.profileTwoFactorManageAction
                          : l10n.profileTwoFactorEnableAction,
                  onPressed:
                      value.enabled
                          ? () => _showDisableDialog(context, ref)
                          : () => _showEnableDialog(context, ref),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showEnableDialog(BuildContext context, WidgetRef ref) {
    return showEnableWizard(context);
  }

  Future<void> _showDisableDialog(BuildContext context, WidgetRef ref) {
    return showDisableWizard(context);
  }

  Future<void> _showManageDialog(BuildContext context) async {
    final disableRequested = await showTwoFactorBackupCodesDialog(context);
    if (!context.mounted || disableRequested != true) {
      return;
    }
    await showDisableWizard(context);
  }

  /// 开启向导（密码复核 → 扫码 → 备份码）：供移动行开关等外部入口复用。
  static Future<void> showEnableWizard(BuildContext context) {
    if (DesktopSkin.maybeOf(context) != null) {
      return showDesktopDialog<void>(
        context,
        dismissible: false,
        builder: (_) => const _TwoFactorEnableDialog(),
      );
    }
    return showWorkstationDialog<void>(
      context: context,
      dismissible: false,
      builder: (_) => const _TwoFactorEnableDialog(),
    );
  }

  /// 关闭流程（密码与验证码双重复核）：供移动行开关复用。
  static Future<void> showDisableWizard(BuildContext context) {
    if (DesktopSkin.maybeOf(context) != null) {
      return showDesktopDialog<void>(
        context,
        builder: (_) => const _TwoFactorDisableDialog(),
      );
    }
    return showWorkstationDialog<void>(
      context: context,
      builder: (_) => const _TwoFactorDisableDialog(),
    );
  }
}

enum _EnableStep { password, scan, codes }

class _TwoFactorEnableDialog extends ConsumerStatefulWidget {
  const _TwoFactorEnableDialog();

  @override
  ConsumerState<_TwoFactorEnableDialog> createState() =>
      _TwoFactorEnableDialogState();
}

class _TwoFactorEnableDialogState
    extends ConsumerState<_TwoFactorEnableDialog> {
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  _EnableStep _step = _EnableStep.password;
  bool _obscurePassword = true;
  bool _submitting = false;
  bool _codesSaved = false;
  String? _error;
  TwoFactorSetupData? _setup;
  List<String> _codes = const [];

  @override
  void dispose() {
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null) ...[
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 12),
          ],
          switch (_step) {
            _EnableStep.password => TextFormField(
              key: const Key('profileTwoFactorPasswordField'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.twoFactorEnrollPasswordLabel,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: l10n.loginShowPassword,
                  onPressed:
                      () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            _EnableStep.scan => _buildScanStep(l10n),
            _EnableStep.codes => _buildCodesStep(l10n),
          },
        ],
      ),
    );
    if (DesktopSkin.maybeOf(context) != null) {
      return DesktopDialog(
        width: 440,
        title: l10n.profileTwoFactorTitle,
        content: body,
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
          ),
          if (_step == _EnableStep.password)
            DesktopButton(
              key: const Key('profileTwoFactorNextButton'),
              label: l10n.twoFactorEnrollContinue,
              variant: DesktopButtonVariant.primary,
              onPressed: _submitting ? null : _submitPassword,
            ),
          if (_step == _EnableStep.scan)
            DesktopButton(
              key: const Key('profileTwoFactorEnableButton'),
              label: l10n.twoFactorEnrollConfirmCode,
              variant: DesktopButtonVariant.primary,
              onPressed: _submitting ? null : _submitCode,
            ),
          if (_step == _EnableStep.codes)
            DesktopButton(
              key: const Key('profileTwoFactorDoneButton'),
              label: l10n.twoFactorEnrollSavedAndFinish,
              variant: DesktopButtonVariant.primary,
              onPressed: (_submitting || !_codesSaved) ? null : _finish,
            ),
        ],
      );
    }
    return AlertDialog(
      title: Text(l10n.profileTwoFactorTitle),
      content: ConstrainedBox(
        // 手机宽度下 AlertDialog 可用宽小于 380，固定宽会溢出。
        constraints: const BoxConstraints(maxWidth: 380),
        child: body,
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.coreCancel),
        ),
        if (_step == _EnableStep.password)
          FilledButton(
            key: const Key('profileTwoFactorNextButton'),
            onPressed: _submitting ? null : _submitPassword,
            child: Text(l10n.twoFactorEnrollContinue),
          ),
        if (_step == _EnableStep.scan)
          FilledButton(
            key: const Key('profileTwoFactorEnableButton'),
            onPressed: _submitting ? null : _submitCode,
            child: Text(l10n.twoFactorEnrollConfirmCode),
          ),
        if (_step == _EnableStep.codes)
          FilledButton(
            key: const Key('profileTwoFactorDoneButton'),
            onPressed: (_submitting || !_codesSaved) ? null : _finish,
            child: Text(l10n.twoFactorEnrollSavedAndFinish),
          ),
      ],
    );
  }

  Widget _buildScanStep(AppLocalizations l10n) {
    final setup = _setup;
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
            child: QrImageView(data: setup.otpauthUri, size: 168),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.twoFactorEnrollScanHint,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _copy(setup.secret, l10n),
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(l10n.twoFactorEnrollSecretLabel),
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('profileTwoFactorCodeField'),
          controller: _codeController,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: l10n.loginTwoFactorCodeLabel,
            hintText: l10n.loginTwoFactorCodeHint,
            prefixIcon: const Icon(Icons.pin_outlined),
          ),
        ),
      ],
    );
  }

  Widget _buildCodesStep(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.twoFactorEnrollBackupTitle),
        const SizedBox(height: 6),
        Text(l10n.twoFactorEnrollBackupHint),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final code in _codes) SelectableText(code)],
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _copy(_codes.join('\n'), l10n),
          icon: const Icon(Icons.copy_all_rounded, size: 18),
          label: Text(l10n.twoFactorCopyCodes),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _codesSaved,
          onChanged: (value) => setState(() => _codesSaved = value ?? false),
          title: Text(l10n.twoFactorEnrollBackupSavedCheck),
        ),
      ],
    );
  }

  Future<void> _submitPassword() async {
    await _run(() async {
      _setup = await ref
          .read(twoFactorControllerProvider)
          .setup(password: _passwordController.text);
      if (!mounted) {
        return;
      }
      setState(() => _step = _EnableStep.scan);
    });
  }

  Future<void> _submitCode() async {
    await _run(() async {
      _codes = await ref
          .read(twoFactorControllerProvider)
          .enable(code: _codeController.text.trim());
      if (!mounted) {
        return;
      }
      setState(() => _step = _EnableStep.codes);
    });
  }

  Future<void> _finish() async {
    ref.invalidate(profileTwoFactorStatusProvider);
    if (mounted) {
      closeDesktopModal(context);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    // await 之前取本地化实例，catch 里只在 mounted 分支使用。
    final l10n = AppLocalizations.of(context);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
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
    if (mounted) {
      showOmniFeedback(
        context,
        copied ? l10n.twoFactorCopied : l10n.clipboardCopyFailed,
        severity:
            copied ? OmniFeedbackSeverity.success : OmniFeedbackSeverity.error,
      );
    }
  }
}

class _TwoFactorDisableDialog extends ConsumerStatefulWidget {
  const _TwoFactorDisableDialog();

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.twoFactorDisableHint),
        const SizedBox(height: 14),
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
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
    if (DesktopSkin.maybeOf(context) != null) {
      return DesktopDialog(
        width: 420,
        title: l10n.profileTwoFactorDisableAction,
        content: body,
        actions: [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: _submitting ? null : () => closeDesktopModal(context),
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
    return AlertDialog(
      title: Text(l10n.profileTwoFactorDisableAction),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: body,
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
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
      closeDesktopModal(context);
    } catch (error) {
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
