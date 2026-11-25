import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/features/profile/application/two_factor_controller.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';

final profileTwoFactorBackupCodesProvider =
    FutureProvider.autoDispose<TwoFactorBackupCodesData>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(twoFactorControllerProvider).backupCodesStatus();
    });

/// 桌面管理入口；返回 true 表示用户选择继续关闭两步验证。
Future<bool?> showTwoFactorBackupCodesDialog(BuildContext context) {
  return showDesktopDialog<bool>(
    context,
    builder: (_) => const _TwoFactorBackupCodesDialog(),
  );
}

enum _BackupCodesStep { overview, verify, codes }

class _TwoFactorBackupCodesDialog extends ConsumerStatefulWidget {
  const _TwoFactorBackupCodesDialog();

  @override
  ConsumerState<_TwoFactorBackupCodesDialog> createState() =>
      _TwoFactorBackupCodesDialogState();
}

class _TwoFactorBackupCodesDialogState
    extends ConsumerState<_TwoFactorBackupCodesDialog> {
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();
  _BackupCodesStep _step = _BackupCodesStep.overview;
  bool _obscurePassword = true;
  bool _submitting = false;
  bool _codesSaved = false;
  String? _error;
  List<String> _codes = const [];

  @override
  void dispose() {
    _passwordController.dispose();
    _codeController.dispose();
    _codes = const [];
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_error != null) ...[
          Text(
            _error!,
            style: DesktopType.caption(DesktopSkin.of(context).bad),
          ),
          const SizedBox(height: 12),
        ],
        switch (_step) {
          _BackupCodesStep.overview => _buildOverview(l10n),
          _BackupCodesStep.verify => _buildVerify(l10n),
          _BackupCodesStep.codes => _buildCodes(l10n),
        },
      ],
    );
    return DesktopDialog(
      width: 480,
      title:
          _step == _BackupCodesStep.codes
              ? l10n.twoFactorEnrollBackupTitle
              : l10n.profileTwoFactorManageAction,
      content: body,
      actions: switch (_step) {
        _BackupCodesStep.overview => [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed: () => closeDesktopModal(context),
          ),
          DesktopButton(
            label: l10n.profileTwoFactorDisableAction,
            variant: DesktopButtonVariant.danger,
            onPressed: () => closeDesktopModal(context, true),
          ),
          DesktopButton(
            label: l10n.profileTwoFactorRegenerateAction,
            variant: DesktopButtonVariant.primary,
            onPressed:
                () => setState(() {
                  _step = _BackupCodesStep.verify;
                  _error = null;
                }),
          ),
        ],
        _BackupCodesStep.verify => [
          DesktopButton(
            label: l10n.coreCancel,
            variant: DesktopButtonVariant.ghost,
            onPressed:
                _submitting
                    ? null
                    : () => setState(() {
                      _step = _BackupCodesStep.overview;
                      _error = null;
                    }),
          ),
          DesktopButton(
            key: const Key('profileTwoFactorRegenerateButton'),
            label: l10n.profileTwoFactorRegenerateAction,
            variant: DesktopButtonVariant.primary,
            busy: _submitting,
            onPressed: _submitting ? null : _regenerate,
          ),
        ],
        _BackupCodesStep.codes => [
          DesktopButton(
            key: const Key('profileTwoFactorBackupCodesDoneButton'),
            label: l10n.twoFactorEnrollSavedAndFinish,
            variant: DesktopButtonVariant.primary,
            onPressed: _codesSaved ? () => closeDesktopModal(context) : null,
          ),
        ],
      },
    );
  }

  Widget _buildOverview(AppLocalizations l10n) {
    final skin = DesktopSkin.of(context);
    final status = ref.watch(profileTwoFactorBackupCodesProvider);
    return status.when(
      loading:
          () => SizedBox(
            height: 54,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 220,
                height: 10,
                decoration: BoxDecoration(
                  color: skin.raise3,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          ),
      error:
          (_, _) => Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 18, color: skin.bad),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.profileTwoFactorLoadFailed,
                  style: DesktopType.caption(skin.text2),
                ),
              ),
              DesktopIconButton(
                icon: Icons.refresh_rounded,
                size: 28,
                tooltip: l10n.coreRetry,
                onPressed:
                    () => ref.invalidate(profileTwoFactorBackupCodesProvider),
              ),
            ],
          ),
      data:
          (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.twoFactorEnrollBackupTitle,
                style: DesktopType.bodyStrong(skin.text),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.profileTwoFactorBackupRemaining(
                  '${value.remainingCount}',
                  '${value.totalCount}',
                ),
                style: DesktopType.body(skin.text2),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.twoFactorEnrollBackupHint,
                style: DesktopType.caption(skin.text3),
              ),
            ],
          ),
    );
  }

  Widget _buildVerify(AppLocalizations l10n) {
    final skin = DesktopSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.profileTwoFactorRegenerateHint,
          style: DesktopType.body(skin.text2).copyWith(height: 1.55),
        ),
        const SizedBox(height: 16),
        DesktopTextField(
          keyName: 'profileTwoFactorBackupPasswordField',
          controller: _passwordController,
          label: l10n.twoFactorEnrollPasswordLabel,
          obscure: _obscurePassword,
          autofocus: true,
          maxLength: 64,
          trailing: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: DesktopIconButton(
              icon:
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
              size: 28,
              tooltip:
                  _obscurePassword
                      ? l10n.loginShowPassword
                      : l10n.loginHidePassword,
              onPressed:
                  () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 14),
        DesktopTextField(
          keyName: 'profileTwoFactorBackupCodeField',
          controller: _codeController,
          label: l10n.loginTwoFactorCodeLabel,
          hint: l10n.loginTwoFactorCodeHint,
          helper: l10n.loginTwoFactorUseBackupHint,
          maxLength: 32,
        ),
      ],
    );
  }

  Widget _buildCodes(AppLocalizations l10n) {
    final skin = DesktopSkin.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.profileTwoFactorRegenerateHint,
          style: DesktopType.body(skin.text2).copyWith(height: 1.55),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final code in _codes)
              SelectableText(code, style: DesktopType.field(skin.text)),
          ],
        ),
        const SizedBox(height: 14),
        DesktopButton(
          label: l10n.twoFactorCopyCodes,
          icon: Icons.content_copy_outlined,
          variant: DesktopButtonVariant.soft,
          fullWidth: true,
          onPressed: () => _copy(_codes.join('\n'), l10n),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Checkbox(
              key: const Key('profileTwoFactorBackupCodesSavedCheck'),
              value: _codesSaved,
              onChanged:
                  (value) => setState(() => _codesSaved = value ?? false),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.twoFactorEnrollBackupSavedCheck,
                style: DesktopType.body(skin.text2),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _regenerate() async {
    final l10n = AppLocalizations.of(context);
    if (_passwordController.text.isEmpty) {
      setState(
        () =>
            _error = l10n.changePasswordEnterField(
              l10n.twoFactorEnrollPasswordLabel,
            ),
      );
      return;
    }
    if (_codeController.text.trim().isEmpty) {
      setState(
        () =>
            _error = l10n.changePasswordEnterField(
              l10n.loginTwoFactorCodeLabel,
            ),
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final codes = await ref
          .read(twoFactorControllerProvider)
          .regenerateBackupCodes(
            password: _passwordController.text,
            code: _codeController.text.trim(),
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(profileTwoFactorBackupCodesProvider);
      _passwordController.clear();
      _codeController.clear();
      setState(() {
        _codes = codes;
        _codesSaved = false;
        _step = _BackupCodesStep.codes;
      });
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
