import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/profile/application/two_factor_controller.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';

final profileTwoFactorBackupCodesProvider =
    FutureProvider.autoDispose<TwoFactorBackupCodesData>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(twoFactorControllerProvider).backupCodesStatus();
    });

/// 2FA 备份码管理入口；返回 true 表示用户选择继续关闭两步验证。
///
/// 桌面走 `DesktopDialog`，移动端或窄屏走 `showModalBottomSheet` + `MobileSheetSemantics`。
Future<bool?> showTwoFactorBackupCodesDialog(BuildContext context) {
  if (DesktopSkin.maybeOf(context) != null) {
    return showDesktopDialog<bool>(
      context,
      builder: (_) => const _TwoFactorBackupCodesDialog(),
    );
  }
  final ambience = MobileSheetAmbience.capture(context);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder:
        (_) => ambience.wrap(
          const MobileSheetSemantics(
            child: _TwoFactorBackupCodesDialog(mobileSheet: true),
          ),
        ),
  );
}

enum _BackupCodesStep { overview, verify, codes }

class _TwoFactorBackupCodesDialog extends ConsumerStatefulWidget {
  const _TwoFactorBackupCodesDialog({this.mobileSheet = false});

  final bool mobileSheet;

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

  void _close([bool? result]) {
    if (widget.mobileSheet || DesktopSkin.maybeOf(context) == null) {
      Navigator.of(context).pop(result);
    } else {
      closeDesktopModal(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.mobileSheet || DesktopSkin.maybeOf(context) == null) {
      return _buildMobileSheet(context, l10n);
    }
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
            onPressed: () => _close(),
          ),
          DesktopButton(
            label: l10n.profileTwoFactorDisableAction,
            variant: DesktopButtonVariant.danger,
            onPressed: () => _close(true),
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
            onPressed: _codesSaved ? () => _close() : null,
          ),
        ],
      },
    );
  }

  Widget _buildMobileSheet(BuildContext context, AppLocalizations l10n) {
    final env = context.env;
    final title =
        _step == _BackupCodesStep.codes
            ? l10n.twoFactorEnrollBackupTitle
            : l10n.profileTwoFactorManageAction;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: env.sheetSolid,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: env.line09)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: env.line15,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: AppTypography.headlineSection,
                    fontWeight: FontWeight.w500,
                    color: env.ink,
                  ),
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      fontSize: AppTypography.labelSmall,
                      color: env.statusDanger,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                switch (_step) {
                  _BackupCodesStep.overview => _buildMobileOverview(env, l10n),
                  _BackupCodesStep.verify => _buildMobileVerify(env, l10n),
                  _BackupCodesStep.codes => _buildMobileCodes(env, l10n),
                },
                const SizedBox(height: 18),
                ..._buildMobileActions(env, l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileOverview(MobileEnvPalette env, AppLocalizations l10n) {
    final status = ref.watch(profileTwoFactorBackupCodesProvider);
    return status.when(
      loading: () => const MobileSkeletonBlock(height: 54),
      error:
          (_, _) => Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 18,
                color: env.statusDanger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.profileTwoFactorLoadFailed,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.inkMuted,
                  ),
                ),
              ),
              TextButton(
                onPressed:
                    () => ref.invalidate(profileTwoFactorBackupCodesProvider),
                child: Text(l10n.coreRetry),
              ),
            ],
          ),
      data:
          (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.twoFactorEnrollBackupTitle,
                style: TextStyle(
                  fontSize: AppTypography.titleSmall,
                  fontWeight: FontWeight.w600,
                  color: env.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.profileTwoFactorBackupRemaining(
                  '${value.remainingCount}',
                  '${value.totalCount}',
                ),
                style: TextStyle(
                  fontSize: AppTypography.bodyMedium,
                  color: env.accentInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.twoFactorEnrollBackupHint,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  color: env.inkMuted,
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildMobileVerify(MobileEnvPalette env, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.profileTwoFactorRegenerateHint,
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            color: env.inkMuted,
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('profileTwoFactorBackupPasswordField'),
          controller: _passwordController,
          obscureText: _obscurePassword,
          autofocus: true,
          maxLength: 64,
          style: TextStyle(fontSize: AppTypography.bodyMedium, color: env.ink),
          decoration: InputDecoration(
            counterText: '',
            labelText: l10n.twoFactorEnrollPasswordLabel,
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip:
                  _obscurePassword
                      ? l10n.loginShowPassword
                      : l10n.loginHidePassword,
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
          key: const Key('profileTwoFactorBackupCodeField'),
          controller: _codeController,
          maxLength: 32,
          style: TextStyle(fontSize: AppTypography.bodyMedium, color: env.ink),
          decoration: InputDecoration(
            counterText: '',
            labelText: l10n.loginTwoFactorCodeLabel,
            hintText: l10n.loginTwoFactorCodeHint,
            helperText: l10n.loginTwoFactorUseBackupHint,
            prefixIcon: const Icon(Icons.pin_outlined),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileCodes(MobileEnvPalette env, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.profileTwoFactorRegenerateHint,
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            color: env.inkMuted,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: env.line07,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: env.line09),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              for (final code in _codes)
                SelectableText(
                  code,
                  style: TextStyle(
                    fontFamily: AppTypography.monoFamily,
                    fontFamilyFallback: AppTypography.monoFamilyFallback,
                    fontSize: AppTypography.bodyMedium,
                    color: env.ink,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _copy(_codes.join('\n'), l10n),
          icon: const Icon(Icons.content_copy_outlined, size: 18),
          label: Text(l10n.twoFactorCopyCodes),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          key: const Key('profileTwoFactorBackupCodesSavedCheck'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _codesSaved,
          onChanged: (value) => setState(() => _codesSaved = value ?? false),
          title: Text(
            l10n.twoFactorEnrollBackupSavedCheck,
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              color: env.ink,
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildMobileActions(
    MobileEnvPalette env,
    AppLocalizations l10n,
  ) {
    ButtonStyle primaryStyle() => TextButton.styleFrom(
      backgroundColor: env.accent,
      foregroundColor: env.onAccent,
      minimumSize: const Size.fromHeight(46),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    );
    ButtonStyle secondaryStyle({Color? foreground}) => TextButton.styleFrom(
      foregroundColor: foreground ?? env.ink,
      minimumSize: const Size.fromHeight(44),
      side: BorderSide(
        color:
            foreground != null ? foreground.withValues(alpha: 0.3) : env.line12,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    );

    return switch (_step) {
      _BackupCodesStep.overview => [
        TextButton(
          onPressed:
              () => setState(() {
                _step = _BackupCodesStep.verify;
                _error = null;
              }),
          style: primaryStyle(),
          child: Text(l10n.profileTwoFactorRegenerateAction),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _close(true),
          style: secondaryStyle(foreground: env.statusDanger),
          child: Text(l10n.profileTwoFactorDisableAction),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _close(),
          style: secondaryStyle(),
          child: Text(l10n.coreCancel),
        ),
      ],
      _BackupCodesStep.verify => [
        TextButton(
          key: const Key('profileTwoFactorRegenerateButton'),
          onPressed: _submitting ? null : _regenerate,
          style: primaryStyle(),
          child: Text(l10n.profileTwoFactorRegenerateAction),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed:
              _submitting
                  ? null
                  : () => setState(() {
                    _step = _BackupCodesStep.overview;
                    _error = null;
                  }),
          style: secondaryStyle(),
          child: Text(l10n.coreCancel),
        ),
      ],
      _BackupCodesStep.codes => [
        TextButton(
          key: const Key('profileTwoFactorBackupCodesDoneButton'),
          onPressed: _codesSaved ? () => _close() : null,
          style: primaryStyle(),
          child: Text(l10n.twoFactorEnrollSavedAndFinish),
        ),
      ],
    };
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
