import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_screen_chrome.dart';
import 'package:omninest/core/auth/login_page_controller.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/workbench_panel.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

/// 登录页两步验证面板：已启用用户输入验证码/备份码，强制角色未注册走注册引导向导。
class LoginTwoFactorPanel extends ConsumerStatefulWidget {
  const LoginTwoFactorPanel({
    required this.challenge,
    required this.errorMessage,
    required this.onLoginSucceeded,
    required this.onBackToLogin,
    this.mode,
    super.key,
  });

  final AuthChallenge challenge;
  final String? errorMessage;
  final VoidCallback onLoginSucceeded;
  final VoidCallback onBackToLogin;

  /// 视口形态；为空时按认证屏共用判据自解析（桌面登录页走这一支）。
  final AuthViewportMode? mode;

  @override
  ConsumerState<LoginTwoFactorPanel> createState() =>
      _LoginTwoFactorPanelState();
}

enum _EnrollStep { password, scan, codes }

class _LoginTwoFactorPanelState extends ConsumerState<LoginTwoFactorPanel> {
  final _codeController = TextEditingController();
  final _codeFocusNode = FocusNode();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  bool _codesSaved = false;
  bool _useRecoveryCode = false;
  String? _errorMessage;
  _EnrollStep _enrollStep = _EnrollStep.password;
  TwoFactorSetupData? _setupData;
  TwoFactorBootstrapEnableData? _enableData;

  /// 扩展成员里不能直接调 protected 的 setState，统一经此转接。
  void _updateState(VoidCallback update) => setState(update);

  @override
  void dispose() {
    _codeController.dispose();
    _codeFocusNode.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  /// 面板自身的视口形态：调用方传了就用，没传按共用判据解析。
  ///
  /// 断点此前是本文件自写的 920，与登录页的 900、两个配置页的 900 并存，
  /// 同一块屏幕上三页落在不同档位。
  AuthViewportMode get _mode {
    final provided = widget.mode;
    if (provided != null) {
      return provided;
    }
    final viewport = MediaQuery.sizeOf(context);
    return resolveAuthViewportMode(
      viewport,
      desktopShell:
          !isMobileOrTouchWeb &&
          viewport.width >= ResponsiveBreakpoints.desktop,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mode = _mode;
    final mobileForm = mode.isMobileForm;
    final tabletForm = mode.isTablet;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (mobileForm && !mode.isTabletLandscape) ...[
          const Center(child: MobileLoginBrandMark()),
          SizedBox(height: mode.isShortLandscape ? 8 : 18),
        ],
        if (mobileForm)
          AuthCardTitle(
            label:
                widget.challenge.isPasswordChange
                    ? l10n.loginInitialPasswordChangeTitle
                    : widget.challenge.isEnrollment
                    ? l10n.twoFactorEnrollTitle
                    : l10n.loginTwoFactorTitle,
            mode: mode,
          )
        else
          Text(
            widget.challenge.isPasswordChange
                ? l10n.loginInitialPasswordChangeTitle
                : widget.challenge.isEnrollment
                ? l10n.twoFactorEnrollTitle
                : l10n.loginTwoFactorTitle,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
        SizedBox(
          height:
              mode.isShortLandscape
                  ? 4
                  : tabletForm
                  ? 10
                  : 8,
        ),
        if (mobileForm)
          AuthCardDescription(
            label:
                widget.challenge.isPasswordChange
                    ? l10n.loginInitialPasswordChangeSubtitle
                    : widget.challenge.isEnrollment
                    ? l10n.twoFactorEnrollSubtitle
                    : l10n.loginTwoFactorSubtitle,
            mode: mode,
          )
        else
          Text(
            widget.challenge.isPasswordChange
                ? l10n.loginInitialPasswordChangeSubtitle
                : widget.challenge.isEnrollment
                ? l10n.twoFactorEnrollSubtitle
                : l10n.loginTwoFactorSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        SizedBox(
          height:
              mode.isShortLandscape
                  ? 12
                  : tabletForm
                  ? 28
                  : 24,
        ),
        if (widget.challenge.isPasswordChange)
          ..._buildInitialPasswordFields(l10n)
        else if (widget.challenge.isEnrollment)
          switch (_enrollStep) {
            _EnrollStep.password => _buildEnrollPasswordStep(l10n),
            _EnrollStep.scan => _buildEnrollScanStep(l10n),
            _EnrollStep.codes => _buildEnrollCodesStep(l10n),
          }
        else
          ..._buildVerifyFields(l10n),
        if (widget.errorMessage != null || _errorMessage != null) ...[
          SizedBox(height: tabletForm ? 18 : 12),
          _ErrorBanner(
            message: _errorMessage ?? widget.errorMessage!,
            mobile: mobileForm,
          ),
        ],
        SizedBox(
          height:
              mode.isShortLandscape
                  ? 6
                  : tabletForm
                  ? 16
                  : 12,
        ),
        if (mobileForm)
          AuthTextLinkButton(
            label: l10n.loginTwoFactorBackToLogin,
            icon: OmniIcons.arrow,
            onPressed: _submitting ? null : widget.onBackToLogin,
          )
        else
          TextButton.icon(
            onPressed: _submitting ? null : widget.onBackToLogin,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: Text(l10n.loginTwoFactorBackToLogin),
          ),
      ],
    );
    if (!mobileForm) {
      return WorkbenchPanel(
        padding: const EdgeInsets.all(28),
        shadow: true,
        child: body,
      );
    }
    // 分栏形态下原型把卡片改成无底无描边无模糊，其余形态走 `.login-card` 壳体。
    return AuthCardSurface(mode: mode, child: body);
  }

  List<Widget> _buildInitialPasswordFields(AppLocalizations l10n) {
    final mode = _mode;
    final metrics = AuthFieldMetrics.of(mode);
    if (mode.isMobileForm) {
      return [
        AuthMobileField(
          fieldKey: const Key('initialPasswordField'),
          controller: _passwordController,
          metrics: metrics,
          hintText: l10n.loginInitialPasswordLabel,
          obscureText: _obscurePassword,
          autofocus: true,
          textInputAction: TextInputAction.next,
          suffix: _PasswordVisibilityToggle(
            obscured: _obscurePassword,
            onToggle:
                () => setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),
        SizedBox(height: metrics.gap),
        AuthMobileField(
          fieldKey: const Key('initialPasswordConfirmField'),
          controller: _confirmPasswordController,
          metrics: metrics,
          hintText: l10n.loginInitialPasswordConfirmLabel,
          obscureText: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submitInitialPasswordChange(),
        ),
        const SizedBox(height: 20),
        AuthPrimaryButton(
          buttonKey: const Key('initialPasswordChangeButton'),
          label: l10n.loginInitialPasswordChangeAction,
          onPressed: _submitInitialPasswordChange,
          mode: mode,
          busy: _submitting,
          icon: OmniIcons.check,
        ),
      ];
    }
    return [
      TextFormField(
        key: const Key('initialPasswordField'),
        controller: _passwordController,
        autofocus: true,
        obscureText: _obscurePassword,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: l10n.loginInitialPasswordLabel,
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
        key: const Key('initialPasswordConfirmField'),
        controller: _confirmPasswordController,
        obscureText: true,
        autofocus: false,
        textInputAction: TextInputAction.done,
        onFieldSubmitted: (_) => _submitInitialPasswordChange(),
        decoration: InputDecoration(
          labelText: l10n.loginInitialPasswordConfirmLabel,
          prefixIcon: const Icon(Icons.lock_reset_rounded),
        ),
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        key: const Key('initialPasswordChangeButton'),
        onPressed: _submitting ? null : _submitInitialPasswordChange,
        icon:
            _submitting
                ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                : const Icon(Icons.check_rounded),
        label: Text(l10n.loginInitialPasswordChangeAction),
      ),
    ];
  }

  Future<void> _submitInitialPasswordChange() async {
    final password = _passwordController.text;
    final confirmation = _confirmPasswordController.text;
    final l10n = AppLocalizations.of(context);
    if (password.length < 8 || password.length > 64) {
      setState(() => _errorMessage = l10n.loginInitialPasswordLength);
      return;
    }
    if (password != confirmation) {
      setState(() => _errorMessage = l10n.loginInitialPasswordMismatch);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    final completed = await ref
        .read(loginPageControllerProvider.notifier)
        .completeRequiredPasswordChange(
          challengeToken: widget.challenge.challengeToken,
          newPassword: password,
        );
    if (!mounted) {
      return;
    }
    if (completed) {
      widget.onLoginSucceeded();
    } else {
      setState(() => _submitting = false);
    }
  }

  // ── 已启用：验证码登录 ──

  List<Widget> _buildVerifyFields(AppLocalizations l10n) {
    final mode = _mode;
    final mobileForm = mode.isMobileForm;
    final tabletForm = mode.isTablet;
    final metrics = AuthFieldMetrics.of(mode);
    final env = context.env;
    final codeField = TextFormField(
      key: const Key('twoFactorCodeField'),
      controller: _codeController,
      focusNode: _codeFocusNode,
      autofocus: true,
      keyboardType:
          mobileForm && !_useRecoveryCode
              ? TextInputType.number
              : TextInputType.text,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9a-zA-Z\-]')),
      ],
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _submitVerifyCode(),
      onChanged: (value) {
        if (_errorMessage != null) {
          setState(() => _errorMessage = null);
        }
        if (!_useRecoveryCode &&
            !_submitting &&
            RegExp(r'^\d{6}$').hasMatch(value)) {
          _codeFocusNode.unfocus();
          unawaited(_submitVerifyCode());
        }
      },
      style: TextStyle(
        color: mobileForm ? env.ink : null,
        fontFamily: mobileForm ? AppTypography.mobileFontFamily : null,
        fontSize: mobileForm ? metrics.fontSize : null,
      ),
      decoration: InputDecoration(
        labelText: mobileForm ? null : l10n.loginTwoFactorCodeLabel,
        hintText:
            mobileForm
                ? (_useRecoveryCode
                    ? l10n.loginTwoFactorUseBackupHint
                    : l10n.loginTwoFactorCodeHint)
                : null,
        hintStyle:
            mobileForm
                ? TextStyle(color: env.white70.withValues(alpha: 0.6))
                : null,
        prefixIcon: mobileForm ? null : const Icon(Icons.pin_outlined),
        filled: mobileForm,
        fillColor:
            mobileForm
                ? (env.brightness == Brightness.light
                    ? env.surfaceGlass
                    : env.surfaceTint.withValues(alpha: 0.075))
                : null,
        isDense: mobileForm,
        constraints:
            mobileForm ? BoxConstraints(minHeight: metrics.height) : null,
        contentPadding: mobileForm ? metrics.contentPadding : null,
        enabledBorder:
            mobileForm
                ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(metrics.radius),
                  borderSide: BorderSide(color: env.line10),
                )
                : null,
        border:
            mobileForm
                ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(metrics.radius),
                  borderSide: BorderSide(color: env.line10),
                )
                : null,
        focusedBorder:
            mobileForm
                ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(metrics.radius),
                  borderSide: BorderSide(color: env.accentInk),
                )
                : null,
        errorBorder:
            mobileForm
                ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(metrics.radius),
                  borderSide: BorderSide(color: env.statusDanger),
                )
                : null,
        counterText: '',
      ),
      validator: (value) {
        final cleaned = (value ?? '').trim();
        if (cleaned.length < 6) {
          return l10n.loginTwoFactorCodeHint;
        }
        return null;
      },
    );
    return [
      if (mobileForm) ...[
        MobileSegmentedControl<bool>(
          values: const <bool>[false, true],
          selected: _useRecoveryCode,
          expand: true,
          labelBuilder:
              (recovery) =>
                  recovery
                      ? l10n.twoFactorEnrollBackupTitle
                      : l10n.loginTwoFactorCodeLabel,
          onSelected: (recovery) {
            if (recovery == _useRecoveryCode) return;
            setState(() {
              _useRecoveryCode = recovery;
              _errorMessage = null;
              _codeController.clear();
            });
            _codeFocusNode.requestFocus();
          },
        ),
        SizedBox(height: mode.isShortLandscape ? 8 : 12),
      ],
      if (mobileForm && !_useRecoveryCode)
        _MobileOtpPinField(
          controller: _codeController,
          focusNode: _codeFocusNode,
          hiddenField: codeField,
        )
      else
        codeField,
      const SizedBox(height: 10),
      Text(
        l10n.loginTwoFactorUseBackupHint,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color:
              mobileForm
                  ? env.inkMuted
                  : Theme.of(context).colorScheme.onSurfaceVariant,
          fontFamily: mobileForm ? AppTypography.mobileFontFamily : null,
          fontSize:
              tabletForm
                  ? AppTypography.bodySmall
                  : mobileForm
                  ? AppTypography.labelSmall
                  : null,
        ),
        textAlign: mobileForm ? TextAlign.center : TextAlign.start,
      ),
      SizedBox(
        height:
            mode.isShortLandscape
                ? 8
                : tabletForm
                ? 16
                : 12,
      ),
      if (mobileForm)
        AuthPrimaryButton(
          buttonKey: const Key('twoFactorVerifyButton'),
          label: l10n.loginTwoFactorVerifyAndSignIn,
          onPressed: _submitVerifyCode,
          mode: mode,
          busy: _submitting,
          icon: OmniIcons.check,
        )
      else
        FilledButton.icon(
          key: const Key('twoFactorVerifyButton'),
          onPressed: _submitting ? null : _submitVerifyCode,
          icon:
              _submitting
                  ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Icon(Icons.check_rounded),
          label: Text(l10n.loginTwoFactorVerifyAndSignIn),
        ),
    ];
  }

  Future<void> _submitVerifyCode() async {
    if (_submitting) {
      return;
    }
    final code = _codeController.text.trim();
    if (code.length < 6) {
      setState(
        () =>
            _errorMessage = AppLocalizations.of(context).loginTwoFactorCodeHint,
      );
      return;
    }
    await _runWithError(
      () => ref
          .read(authSessionProvider.notifier)
          .signInWithTwoFactor(
            challengeToken: widget.challenge.challengeToken,
            code: code,
          ),
      onDone: widget.onLoginSucceeded,
      onError: () {
        // 6 位动态验证码提交失败后自动清空旧码并重聚焦，免去手动点回并连续退格 6 次。
        if (!_useRecoveryCode) {
          _codeController.clear();
          _codeFocusNode.requestFocus();
        }
      },
    );
  }

  // ── 公共 ──

  Future<void> _run(Future<void> Function() action, [VoidCallback? onDone]) =>
      _runWithError(action, onDone: onDone);

  Future<void> _runWithError(
    Future<void> Function() action, {
    VoidCallback? onDone,
    VoidCallback? onError,
  }) async {
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await action();
      if (onDone != null && mounted) {
        onDone();
      }
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _errorMessage = userFacingErrorText(
                error,
                l10n: AppLocalizations.of(context),
              ),
        );
        onError?.call();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _copyToClipboard(String value, AppLocalizations l10n) async {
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
}

/// 口令可见性切换（移动态输入域的尾随控件，35–45dp 次级热区）。
class _PasswordVisibilityToggle extends StatelessWidget {
  const _PasswordVisibilityToggle({
    required this.obscured,
    required this.onToggle,
  });

  final bool obscured;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: obscured ? l10n.loginShowPassword : l10n.loginHidePassword,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox.square(
          dimension: 40,
          child: Center(
            child: Icon(
              obscured
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 18,
              color: env.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileOtpPinField extends StatelessWidget {
  const _MobileOtpPinField({
    required this.controller,
    required this.focusNode,
    required this.hiddenField,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Widget hiddenField;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final raw = value.text;
        if (raw.length > 6 || raw.contains('-')) {
          return hiddenField;
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final env = context.env;
            final cellGap = MobileLayoutTokens.loginOtpCellGap;
            final availableCellWidth = (constraints.maxWidth - cellGap * 5) / 6;
            final cellWidth =
                availableCellWidth
                    .clamp(32.0, MobileLayoutTokens.loginOtpCellWidth)
                    .toDouble();
            return AnimatedBuilder(
              animation: focusNode,
              builder: (context, _) {
                final focused = focusNode.hasFocus;
                final activeSlot = raw.length.clamp(0, 5);
                final isLight = env.brightness == Brightness.light;
                return Stack(
                  children: [
                    IgnorePointer(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < 6; i++) ...[
                            if (i > 0) SizedBox(width: cellGap),
                            Container(
                              key: ValueKey<String>('twoFactorCodeCell-$i'),
                              width: cellWidth,
                              height: MobileLayoutTokens.loginOtpCellHeight,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color:
                                    isLight
                                        ? env.surfaceGlass
                                        : env.surfaceTint.withValues(
                                          alpha: 0.075,
                                        ),
                                borderRadius: BorderRadius.circular(
                                  MobileLayoutTokens.loginOtpCellRadius,
                                ),
                                border: Border.all(
                                  color:
                                      focused && i == activeSlot
                                          ? env.accentInk
                                          : (i < raw.length
                                              ? env.accentInk
                                              : env.line12),
                                  width: focused && i == activeSlot ? 2 : 1,
                                ),
                              ),
                              child: Text(
                                i < raw.length ? raw[i] : '',
                                style: TextStyle(
                                  color: env.ink,
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  fontSize: AppTypography.loginOtpDigit,
                                  fontWeight: FontWeight.w400,
                                  height: 1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: 0,
                        alwaysIncludeSemantics: true,
                        child: hiddenField,
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, this.mobile = false});

  final String message;

  /// 移动态取环境表的危险角色（两极性各自成值），桌面态沿用工位主题。
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final color =
        mobile ? context.env.statusDanger : Theme.of(context).colorScheme.error;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.34)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OmniIcon(icon: OmniIcons.key, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: color,
                  fontFamily: mobile ? AppTypography.mobileFontFamily : null,
                  fontSize: AppTypography.bodySmall,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
