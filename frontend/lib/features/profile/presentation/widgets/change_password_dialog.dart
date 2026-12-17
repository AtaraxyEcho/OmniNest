import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/workstation_controls.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';

/// 修改密码工位窗口 / 移动端底部表单：成功与失败经 OmniFeedback 反馈。
class ChangePasswordDialog extends ConsumerStatefulWidget {
  const ChangePasswordDialog({this.mobileSheet = false, super.key});

  final bool mobileSheet;

  static bool _shouldUseMobileSheet(BuildContext context) {
    return MobileShellScope.isHosted(context) ||
        MediaQuery.sizeOf(context).width < 600;
  }

  /// 桌面走工位弹窗，移动壳层或窄屏走 `showModalBottomSheet` + `MobileSheetSemantics`。
  static Future<void> show(BuildContext context) {
    if (_shouldUseMobileSheet(context)) {
      final ambience = MobileSheetAmbience.capture(context);
      return showMobileModalSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder:
            (_) => ambience.wrap(
              const MobileSheetSemantics(
                child: _ChangePasswordSheetHost(
                  child: ChangePasswordDialog(mobileSheet: true),
                ),
              ),
            ),
      );
    }
    return showWorkstationDialog<void>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
  }

  @override
  ConsumerState<ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordSheetHost extends StatelessWidget {
  const _ChangePasswordSheetHost({required this.child});

  final Widget child;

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
          bottom: !isMobileTabletModal(context),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChangePasswordDialogState extends ConsumerState<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.mobileSheet || MobileShellScope.isHosted(context)) {
      return _buildMobileForm(context, l10n);
    }
    return WorkstationDialogFrame(
      title: l10n.profileChangePassword,
      headerLabel: 'PASSWORD',
      body: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildField(
              controller: _oldController,
              label: l10n.changePasswordOldPassword,
              prefixIcon: Icons.lock_outline_rounded,
              obscure: _obscureOld,
              onToggle: () => setState(() => _obscureOld = !_obscureOld),
            ),
            const SizedBox(height: 14),
            _buildField(
              controller: _newController,
              label: l10n.changePasswordNewPassword,
              prefixIcon: Icons.vpn_key_outlined,
              obscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
              validator: (v) {
                if (v == null || v.isEmpty) return l10n.changePasswordEnterNew;
                if (v.length < 8) return l10n.changePasswordMinLength;
                if (v.length > 64 || utf8.encode(v).length > 72) {
                  return l10n.changePasswordMaxLength;
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            _buildField(
              controller: _confirmController,
              label: l10n.changePasswordConfirmNew,
              prefixIcon: Icons.vpn_key_outlined,
              obscure: _obscureConfirm,
              onToggle:
                  () => setState(() => _obscureConfirm = !_obscureConfirm),
              validator: (v) {
                if (v != _newController.text) {
                  return l10n.changePasswordMismatch;
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.changePasswordCancel),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child:
              _loading
                  ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : Text(l10n.changePasswordConfirm),
        ),
      ],
    );
  }

  /// 托管移动态表单：玻璃底字段 + 酸绿主钮 + 取消按钮（底部 sheet 宿主内）。
  Widget _buildMobileForm(BuildContext context, AppLocalizations l10n) {
    final env = context.env;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.profileGroupSecurity.toUpperCase(),
              style: TextStyle(
                fontSize: AppTypography.labelNano,
                height: 1.45,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: env.groupLabelInk,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              l10n.profileChangePassword,
              style: TextStyle(
                fontSize: AppTypography.headlineSection,
                fontWeight: FontWeight.w500,
                color: env.ink,
              ),
            ),
            const SizedBox(height: 18),
            _buildMobileField(
              controller: _oldController,
              label: l10n.changePasswordOldPassword,
              obscure: _obscureOld,
              onToggle: () => setState(() => _obscureOld = !_obscureOld),
            ),
            const SizedBox(height: 12),
            _buildMobileField(
              controller: _newController,
              label: l10n.changePasswordNewPassword,
              obscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
              validator: (v) {
                if (v == null || v.isEmpty) return l10n.changePasswordEnterNew;
                if (v.length < 8) return l10n.changePasswordMinLength;
                if (v.length > 64 || utf8.encode(v).length > 72) {
                  return l10n.changePasswordMaxLength;
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _newController,
              builder:
                  (context, value, _) =>
                      _PasswordStrengthBar(password: value.text),
            ),
            const SizedBox(height: 12),
            _buildMobileField(
              controller: _confirmController,
              label: l10n.changePasswordConfirmNew,
              obscure: _obscureConfirm,
              onToggle:
                  () => setState(() => _obscureConfirm = !_obscureConfirm),
              validator: (v) {
                if (v != _newController.text) {
                  return l10n.changePasswordMismatch;
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: _loading ? null : _submit,
              style: TextButton.styleFrom(
                backgroundColor: env.accent,
                foregroundColor: env.onAccent,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Text(
                l10n.changePasswordConfirm,
                style: const TextStyle(
                  fontSize: AppTypography.labelMedium,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loading ? null : () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: env.ink,
                minimumSize: const Size.fromHeight(44),
                side: BorderSide(color: env.line12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: Text(
                l10n.changePasswordCancel,
                style: const TextStyle(
                  fontSize: AppTypography.labelSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileField({
    required TextEditingController controller,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    String? Function(String?)? validator,
  }) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppTypography.labelNano,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: env.inkFaint,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          validator:
              validator ??
              (v) {
                if (v == null || v.isEmpty) {
                  return l10n.changePasswordEnterField(label);
                }
                return null;
              },
          textAlignVertical: TextAlignVertical.center,
          style: TextStyle(fontSize: AppTypography.bodyMedium, color: env.ink),
          decoration: InputDecoration(
            isCollapsed: true,
            constraints: const BoxConstraints(),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 12,
            ),
            filled: true,
            fillColor: env.line07,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: env.line09),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: env.line09),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: env.accent, width: 1.5),
            ),
            suffixIcon: IconButton(
              tooltip: obscure ? l10n.coreShowPassword : l10n.coreHidePassword,
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 17,
                color: env.inkMuted,
              ),
              onPressed: onToggle,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    required bool obscure,
    required VoidCallback onToggle,
    String? Function(String?)? validator,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.monoFamily,
            fontFamilyFallback: AppTypography.monoFamilyFallback,
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          validator:
              validator ??
              (v) {
                if (v == null || v.isEmpty) {
                  return l10n.changePasswordEnterField(label);
                }
                return null;
              },
          style: const TextStyle(fontSize: AppTypography.bodyMedium),
          decoration: workstationInputDecoration(
            context,
            prefixIcon: prefixIcon,
          ).copyWith(
            suffixIcon: IconButton(
              tooltip: obscure ? l10n.coreShowPassword : l10n.coreHidePassword,
              icon: Icon(
                obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 16,
              ),
              onPressed: onToggle,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _loading = true);
    try {
      await ref
          .read(profileCommandServiceProvider)
          .changePassword(
            oldPassword: _oldController.text,
            newPassword: _newController.text,
          );
      if (mounted) {
        Navigator.of(context).pop();
        showOmniFeedback(
          context,
          l10n.changePasswordSuccess,
          severity: OmniFeedbackSeverity.success,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        final code = describeUserFacingError(error).code;
        final message =
            code == AppErrorCodes.oldPasswordInvalid
                ? l10n.changePasswordWrongOld
                : failureToast(l10n, l10n.changePasswordFailed, error);
        showOmniFeedback(
          context,
          message,
          severity: OmniFeedbackSeverity.error,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}

/// 密码四级强度条（对齐原型 Security 改密表单：Weak / Fair / Good / Strong）。
class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({required this.password});

  final String password;

  int _score(String value) {
    if (value.isEmpty) return 0;
    var score = 0;
    if (value.length >= 8) score++;
    if (value.length >= 12) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[a-z]').hasMatch(value)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(value) ||
        RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      score++;
    }
    return score.clamp(1, 4);
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final level = _score(password);
    if (level == 0) {
      return const SizedBox.shrink();
    }
    final activeColor = switch (level) {
      1 => env.statusDanger,
      2 => env.statusWarning,
      3 => env.accentInk,
      _ => env.accent,
    };
    return Row(
      children: [
        for (var i = 1; i <= 4; i++) ...[
          if (i > 1) const SizedBox(width: 5),
          Expanded(
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              curve: MotionToken.easeOutMobile,
              height: 4,
              decoration: BoxDecoration(
                color: i <= level ? activeColor : env.line10,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
