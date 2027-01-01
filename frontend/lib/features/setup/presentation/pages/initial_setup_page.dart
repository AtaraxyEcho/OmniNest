import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/locale/application/locale_controller.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/widgets/app_dropdown.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_screen_chrome.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/bundled_wallpaper_poster.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/workbench_panel.dart';
import 'package:omninest/features/setup/application/initial_setup_controller.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';

class InitialSetupPage extends ConsumerStatefulWidget {
  const InitialSetupPage({super.key});

  @override
  ConsumerState<InitialSetupPage> createState() => _InitialSetupPageState();
}

/// 引导表单可选的常用 IANA 时区；时区标识本身与界面语言无关，不做本地化。
const List<String> kCommonSetupTimezones = <String>[
  'UTC',
  'Asia/Shanghai',
  'Asia/Hong_Kong',
  'Asia/Taipei',
  'Asia/Singapore',
  'Asia/Tokyo',
  'Asia/Seoul',
  'Asia/Bangkok',
  'Asia/Jakarta',
  'Asia/Kolkata',
  'Asia/Dubai',
  'Asia/Riyadh',
  'Europe/London',
  'Europe/Paris',
  'Europe/Berlin',
  'Europe/Moscow',
  'America/New_York',
  'America/Toronto',
  'America/Chicago',
  'America/Denver',
  'America/Los_Angeles',
  'America/Sao_Paulo',
  'Australia/Sydney',
  'Pacific/Auckland',
];

class _InitialSetupPageState extends ConsumerState<InitialSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _setupTokenController = TextEditingController();
  final _instanceNameController = TextEditingController(text: 'OmniNest');
  final _usernameController = TextEditingController(text: 'root');
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String _defaultLocale = 'zh-CN';
  String _defaultTimezone = 'Asia/Shanghai';
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorMessage;
  bool _totpLoading = false;
  bool _codesSaved = false;
  TwoFactorSetupData? _totpSetup;
  List<String>? _pendingBackupCodes;
  final _totpCodeController = TextEditingController();

  /// 是否强制两步验证；直接从服务端状态读取，不在 build 内写实例字段。
  bool get _twoFactorRequired =>
      ref.read(initialSetupProvider).value?.twoFactorRequired ?? false;

  @override
  void dispose() {
    _setupTokenController.dispose();
    _instanceNameController.dispose();
    _usernameController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _totpCodeController.dispose();
    super.dispose();
  }

  /// 扩展成员里不能直接调 protected 的 setState，统一经此转接。
  void _updateState(VoidCallback update) => setState(update);

  Future<void> _fetchTotpSecret() async {
    if (_totpLoading) return;
    setState(() {
      _totpLoading = true;
      _errorMessage = null;
    });
    try {
      final setup = await ref
          .read(initialSetupProvider.notifier)
          .newTwoFactorSecret(
            setupToken: _setupTokenController.text.trim(),
            username: _usernameController.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        _totpSetup = setup;
        _totpCodeController.clear();
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _errorMessage = errorReason(error, AppLocalizations.of(context)),
      );
    } finally {
      if (mounted) setState(() => _totpLoading = false);
    }
  }

  /// 用户名或安装口令一改，先前生成的秘钥、二维码与备份码就不再对应本次提交的
  /// 账户（otpauth URI 里写的是旧名，口令也不匹配），必须回到"重新生成"这一步，
  /// 否则扫码器里存下的是一条永远不会被用到的条目。
  void _invalidateTotpSetup() {
    if (_totpSetup == null) {
      return;
    }
    setState(() {
      _totpSetup = null;
      _totpCodeController.clear();
    });
  }

  Future<void> _finishBackupCodes() async {
    setState(() => _submitting = true);
    try {
      await ref.read(initialSetupProvider.notifier).refresh();
      // 两步验证路径无自动登录，路由守卫不会因 auth 变化触发，需显式前往登录页。
      if (mounted) {
        context.go('/login');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    final setupToken = _setupTokenController.text.trim();
    final username = _usernameController.text.trim();
    final displayName = _displayNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final instanceName = _instanceNameController.text.trim();
    final defaultLocale = _defaultLocale;
    final defaultTimezone = _defaultTimezone;
    if (_twoFactorRequired && _totpSetup == null) {
      setState(() => _errorMessage = l10n.setupTwoFactorGenerateFirst);
      return;
    }
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      final backupCodes = await ref
          .read(initialSetupProvider.notifier)
          .createSuperAdmin(
            setupToken: setupToken,
            username: username,
            displayName: displayName,
            email: email,
            password: password,
            instanceName: instanceName,
            defaultLocale: defaultLocale,
            defaultTimezone: defaultTimezone,
            totpSecret: _twoFactorRequired ? _totpSetup!.secret : null,
            totpCode:
                _twoFactorRequired ? _totpCodeController.text.trim() : null,
          );
      if (!mounted) return;
      if (backupCodes != null && backupCodes.isNotEmpty) {
        // 启用两步验证：不自动登录（验证码已被注册消费），确认保存备份码后经登录页进入。
        setState(() => _pendingBackupCodes = backupCodes);
        return;
      }
      try {
        await ref
            .read(authSessionProvider.notifier)
            .signInWithCredentials(username: username, password: password);
        if (!mounted) return;
        await ref.read(initialSetupProvider.notifier).refresh();
      } on Object catch (error) {
        // 超管已经创建成功：必须先刷新 initialSetupProvider 将 setupRequired 翻为 false，
        // 否则跳 /login 会被 auth_gate 重新拦回 /setup 陷入重定向死循环。
        await ref.read(initialSetupProvider.notifier).refresh();
        if (!mounted) return;
        showOmniFeedback(
          context,
          failureToast(l10n, l10n.setupAutoLoginFailed, error),
          severity: OmniFeedbackSeverity.error,
        );
        context.go('/login');
      }
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = errorReason(error, l10n));
      final code = error.code.toUpperCase();
      if (code.contains('ALREADY') || code.contains('CONFLICT')) {
        await ref.read(initialSetupProvider.notifier).refresh();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = errorReason(error, l10n));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(initialSetupProvider);
    final rootTheme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final isDesktopWidth =
            viewport.width >= ResponsiveBreakpoints.desktop &&
            !isMobileOrTouchWeb;
        // 断点统一走认证屏共用解析：平板判据是短边 >= 700，此前这里写死 900。
        final mode = resolveAuthViewportMode(
          viewport,
          desktopShell: isDesktopWidth,
        );

        Widget buildScaffold(BuildContext scaffoldContext) {
          final bodyContent = setup.when(
            loading: () => const AppLoading(),
            error:
                (_, _) => _SetupStatusError(
                  mode: mode,
                  onRetry: ref.read(initialSetupProvider.notifier).refresh,
                ),
            data: (status) {
              // 一次性备份码必须先于「安装不可用」判断：创建管理员后服务端会把
              // setupAvailable 置为 false，状态重算不能把备份码面板顶掉。
              final pendingCodes = _pendingBackupCodes;
              if (pendingCodes != null) {
                return _backupCodesPanel(
                  scaffoldContext,
                  pendingCodes,
                  mode: mode,
                );
              }
              if (!status.setupAvailable) {
                return _SetupUnavailable(
                  mode: mode,
                  onRetry: ref.read(initialSetupProvider.notifier).refresh,
                );
              }
              return _buildForm(scaffoldContext, mode);
            },
          );
          if (mode.isTabletLandscape) {
            // 平板横屏左侧为全出血 AuthArtPane，顶栏以悬浮态叠于右上角避免切掉艺术插画顶缘。
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  bodyContent,
                  const Positioned(
                    top: 0,
                    right: 0,
                    child: SafeArea(bottom: false, child: _SetupTopBar()),
                  ),
                ],
              ),
            );
          }
          return Scaffold(
            backgroundColor: mode.isMobileForm ? Colors.transparent : null,
            body: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [const _SetupTopBar(), Expanded(child: bodyContent)],
              ),
            ),
          );
        }

        if (!mode.isMobileForm) {
          return buildScaffold(context);
        }
        final appearance = ref.watch(desktopAppearanceProvider);
        final palette = mobileEnvPaletteFor(
          rootTheme,
          accent: appearance.accent,
          solidSurface: appearance.mobileChromeSolid,
        );
        // 两极性都要过一遍 resolve：暗态此前直接用根主题，整页落在 Inter 上。
        final shellTheme = MobileAppTheme.resolve(
          rootTheme,
          envPalette: palette,
        ).withEnvPalette(palette);
        return Theme(
          data: shellTheme,
          child: MobileEnvironmentScope(
            child: _SetupPhotoBackdrop(child: Builder(builder: buildScaffold)),
          ),
        );
      },
    );
  }

  Widget _buildForm(BuildContext context, AuthViewportMode mode) {
    final l10n = AppLocalizations.of(context);
    if (mode.isMobileForm) {
      return _buildMobileForm(context, l10n, mode);
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(child: _SetupSummary()),
              const SizedBox(width: 48),
              SizedBox(width: 480, child: _formPanel(l10n, compact: false)),
            ],
          ),
        ),
      ),
    );
  }

  /// 分区标题：引导表单按"实例信息 / 管理员账户"两段组织，降低长表单
  /// 的视觉密度。
  Widget _sectionHeader(BuildContext context, String title, IconData icon) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: colors.onPrimaryContainer),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  /// 桌面态表单面板；移动态走 `.login-card` 体系（见 mobile part）。
  Widget _formPanel(AppLocalizations l10n, {required bool compact}) {
    return _SetupFormSurface(
      compact: compact,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.setupTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.setupSubtitle,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              _sectionHeader(
                context,
                l10n.setupSectionInstance,
                Icons.dns_outlined,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _setupTokenController,
                onChanged: (_) => _invalidateTotpSetup(),
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: l10n.setupToken,
                  hintText: l10n.setupTokenHint,
                  prefixIcon: const Icon(Icons.token_rounded),
                ),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupTokenRequired
                            : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _instanceNameController,
                maxLength: 48,
                decoration: InputDecoration(
                  labelText: l10n.setupInstanceName,
                  prefixIcon: const Icon(Icons.apartment_rounded),
                ),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupInstanceNameRequired
                            : null,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppDropdown<String>(
                      value: _defaultLocale,
                      items: [
                        AppDropdownItem(
                          value: 'zh-CN',
                          label: l10n.settingsLanguageChinese,
                        ),
                        AppDropdownItem(
                          value: 'en-US',
                          label: l10n.settingsLanguageEnglish,
                        ),
                      ],
                      onChanged:
                          (value) => setState(() {
                            if (value != null) _defaultLocale = value;
                          }),
                      label: l10n.setupDefaultLocale,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppDropdown<String>(
                      value: _defaultTimezone,
                      items: [
                        for (final timezone in kCommonSetupTimezones)
                          AppDropdownItem(value: timezone, label: timezone),
                      ],
                      onChanged:
                          (value) => setState(() {
                            if (value != null) _defaultTimezone = value;
                          }),
                      label: l10n.setupDefaultTimezone,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _sectionHeader(
                context,
                l10n.setupSectionAdmin,
                Icons.manage_accounts_outlined,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _usernameController,
                onChanged: (_) => _invalidateTotpSetup(),
                autofillHints: const [AutofillHints.newUsername],
                maxLength: 32,
                textCapitalization: TextCapitalization.none,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: l10n.loginUsername,
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
                validator:
                    (value) =>
                        value == null ||
                                !RegExp(
                                  r'^[a-z][a-z0-9_.-]{2,31}$',
                                ).hasMatch(value.trim())
                            ? l10n.setupUsernameInvalid
                            : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _displayNameController,
                maxLength: 48,
                decoration: InputDecoration(
                  labelText: l10n.setupDisplayName,
                  prefixIcon: const Icon(Icons.badge_outlined),
                ),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupDisplayNameRequired
                            : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: l10n.setupEmail,
                  prefixIcon: const Icon(Icons.mail_outline_rounded),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  return email.isNotEmpty &&
                          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                      ? l10n.setupEmailInvalid
                      : null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                maxLength: 64,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: l10n.loginPassword,
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: Semantics(
                    tooltip:
                        _obscurePassword
                            ? l10n.loginShowPassword
                            : l10n.loginHidePassword,
                    child: IconButton(
                      tooltip: null,
                      onPressed:
                          () => setState(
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
                validator: (value) {
                  if (value == null ||
                      value.length < 8 ||
                      value.length > 64 ||
                      utf8.encode(value).length > 72) {
                    return l10n.setupPasswordLength;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: l10n.setupConfirmPassword,
                  prefixIcon: const Icon(Icons.lock_reset_rounded),
                ),
                validator:
                    (value) =>
                        value != _passwordController.text
                            ? l10n.setupPasswordMismatch
                            : null,
                onFieldSubmitted: (_) => _submitting ? null : _submit(),
              ),
              if (_twoFactorRequired) ..._twoFactorSection(l10n, desktop: true),
              if (_errorMessage != null) ...[
                const SizedBox(height: 14),
                _SetupFormError(message: _errorMessage!, mobile: compact),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon:
                    _submitting
                        ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.rocket_launch_rounded),
                label: Text(l10n.setupCreateAdmin),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_user_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.setupSecureNotice)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SetupFormSurface extends StatelessWidget {
  const _SetupFormSurface({required this.compact, required this.child});

  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!compact) {
      return WorkbenchPanel(padding: const EdgeInsets.all(24), child: child);
    }
    final env = context.env;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: MobileEnvBlur(
        sigma: 24,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: env.surfaceGlass.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: env.line13),
            boxShadow: [BoxShadow(color: env.cardGlow, blurRadius: 35)],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _SetupPhotoBackdrop extends StatelessWidget {
  const _SetupPhotoBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shade = authShadeColor(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: BundledWallpaperPoster()),
        // 原型 `.login-screen` 只叠 `--shade` 的 18%→50% 渐变；此前这里用
        // `stage` 叠 28%→92%，浅态把整张照片压成灰绿雾。
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  shade.withValues(alpha: 0.18),
                  shade.withValues(alpha: 0.50),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _SetupFormError extends StatelessWidget {
  const _SetupFormError({required this.message, this.mobile = false});

  final String message;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    final color =
        mobile ? context.env.statusDanger : Theme.of(context).colorScheme.error;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: color,
                  fontFamily: mobile ? AppTypography.mobileFontFamily : null,
                  fontSize: mobile ? AppTypography.bodySmall : null,
                  height: mobile ? 1.4 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 顶部工具行：右上角界面语言切换器，安装期间无需登录即可切换语言。
class _SetupTopBar extends ConsumerWidget {
  const _SetupTopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Align(alignment: Alignment.centerRight, child: _LanguageSwitch()),
    );
  }
}

/// 紧凑语言切换：文字按钮 + 菜单，体量小于表单字段，避免喧宾夺主。
///
/// 这是**界面语言**（安装期间无需登录即可切换），与表单里的实例默认语言
/// 分段器是两件事；原型 `OwnerSetupScreen` 的 `.segmented` 指的是后者。
class _LanguageSwitch extends ConsumerStatefulWidget {
  const _LanguageSwitch();

  @override
  ConsumerState<_LanguageSwitch> createState() => _LanguageSwitchState();
}

class _LanguageSwitchState extends ConsumerState<_LanguageSwitch> {
  final MenuController _menu = MenuController();

  static const _languageCodes = <String>['zh', 'en'];

  String _languageLabel(AppLocalizations l10n, String code) {
    return code == 'zh'
        ? l10n.settingsLanguageChinese
        : l10n.settingsLanguageEnglish;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(localeControllerProvider);
    final currentLabel = _languageLabel(l10n, language);
    return MenuAnchor(
      controller: _menu,
      useRootOverlay: true,
      alignmentOffset: const Offset(0, 6),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.surfaceContainerHigh),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.outlineVariant),
          ),
        ),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(120, 0)),
      ),
      menuChildren: [
        for (final code in _languageCodes)
          MenuItemButton(
            onPressed: () {
              _menu.close();
              if (code != language) {
                unawaited(
                  ref.read(localeControllerProvider.notifier).setLanguage(code),
                );
              }
            },
            style: ButtonStyle(
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12),
              ),
              minimumSize: WidgetStatePropertyAll(
                Size.fromHeight(AppControlTokens.menuItemHeight),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) =>
                    states.contains(WidgetState.hovered)
                        ? colors.onSurface.withValues(alpha: 0.06)
                        : Colors.transparent,
              ),
              foregroundColor: WidgetStatePropertyAll(colors.onSurface),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _languageLabel(l10n, code),
                  style: TextStyle(
                    color: code == language ? colors.primary : colors.onSurface,
                    fontWeight:
                        code == language ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                if (code == language)
                  Icon(Icons.check_rounded, size: 16, color: colors.primary),
              ],
            ),
          ),
      ],
      builder: (context, controller, child) {
        return TextButton(
          onPressed:
              () => controller.isOpen ? controller.close() : controller.open(),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: Size(0, AppControlTokens.buttonHeight),
            foregroundColor: colors.onSurface,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.language_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                currentLabel,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              AnimatedRotation(
                turns: controller.isOpen ? 0.5 : 0,
                duration: MotionToken.reduced(
                  context,
                  const Duration(milliseconds: 150),
                ),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 概览面板：品牌标识 + 定位描述 + 能力特性摘要。
class _SetupSummary extends StatelessWidget {
  const _SetupSummary();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final features = <(IconData, String)>[
      (Icons.folder_outlined, l10n.setupFeatureFiles),
      (Icons.movie_outlined, l10n.setupFeatureMedia),
      (Icons.auto_stories_outlined, l10n.setupFeatureReader),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandLogo(size: 72, radius: 20),
          const SizedBox(height: 24),
          Text(
            'OmniNest',
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
              fontSize: AppTypography.displayLarge,
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(
              l10n.setupSubtitle,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.55,
              ),
            ),
          ),
          const SizedBox(height: 28),
          for (final (icon, label) in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: scheme.primary),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SetupUnavailable extends StatelessWidget {
  const _SetupUnavailable({required this.mode, required this.onRetry});

  final AuthViewportMode mode;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SetupCenteredMessage(
      mode: mode,
      icon: Icons.key_off_outlined,
      title: l10n.setupUnavailableTitle,
      message: l10n.setupUnavailableMessage,
      actionLabel: l10n.setupRetryStatus,
      onAction: onRetry,
    );
  }
}

class _SetupStatusError extends StatelessWidget {
  const _SetupStatusError({required this.mode, required this.onRetry});

  final AuthViewportMode mode;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SetupCenteredMessage(
      mode: mode,
      icon: Icons.cloud_off_outlined,
      title: l10n.setupStatusFailed,
      message: l10n.loginConnectionError,
      actionLabel: l10n.setupRetryStatus,
      onAction: onRetry,
    );
  }
}

class _SetupCenteredMessage extends StatelessWidget {
  const _SetupCenteredMessage({
    required this.mode,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final AuthViewportMode mode;
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final mobile = mode.isMobileForm;
    final card = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, size: 40, color: mobile ? env.inkMuted : null),
        const SizedBox(height: 18),
        if (mobile)
          AuthCardTitle(label: title, mode: mode)
        else
          Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
        const SizedBox(height: 10),
        if (mobile)
          AuthCardDescription(label: message, mode: mode)
        else
          Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 22),
        if (mobile)
          AuthPrimaryButton(
            label: actionLabel,
            onPressed: onAction,
            mode: mode,
            icon: OmniIcons.check,
          )
        else
          FilledButton.tonal(onPressed: onAction, child: Text(actionLabel)),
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
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child:
              mobile
                  ? AuthCardSurface(mode: mode, child: card)
                  : WorkbenchPanel(
                    padding: const EdgeInsets.all(28),
                    child: card,
                  ),
        ),
      ),
    );
  }
}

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

/// 移动形态的初始化表单承载（对齐原型 `OwnerSetupScreen`, `App.tsx:877-899`）。
///
/// 平板横屏使用 `AuthSplitLayout`（左 `AuthArtPane` + 右 `AuthCardSurface`），
/// 卡片内全部字段改用 `AuthMobileField` / `AuthSegmented` / `AuthGroupLabel` /
/// `AuthPrimaryButton` 体系，消除桌面 Material 控件残留。
extension _InitialSetupMobileForm on _InitialSetupPageState {
  Widget _buildMobileForm(
    BuildContext context,
    AppLocalizations l10n,
    AuthViewportMode mode,
  ) {
    final metrics = AuthFieldMetrics.of(mode);
    final env = context.env;
    final card = AuthCardSurface(
      mode: mode,
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!mode.isTabletLandscape) ...[
                const Align(
                  alignment: Alignment.centerLeft,
                  child: MobileLoginBrandMark(),
                ),
                const SizedBox(height: 14),
              ],
              AuthCardTitle(label: l10n.setupTitle, mode: mode),
              const SizedBox(height: 6),
              AuthCardDescription(label: l10n.setupSubtitle, mode: mode),
              const SizedBox(height: 8),
              AuthGroupLabel(l10n.setupSectionInstance),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _setupTokenController,
                metrics: metrics,
                hintText: l10n.setupToken,
                obscureText: true,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _invalidateTotpSetup(),
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupTokenRequired
                            : null,
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _instanceNameController,
                metrics: metrics,
                hintText: l10n.setupInstanceName,
                maxLength: 48,
                textInputAction: TextInputAction.next,
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupInstanceNameRequired
                            : null,
              ),
              AuthGroupLabel(l10n.setupDefaultLocale),
              AuthSegmented(
                // 对齐原型 App.tsx:883-886：移动首启语言分段顺序为 [简体中文, English]。
                labels: [
                  l10n.settingsLanguageChinese,
                  l10n.settingsLanguageEnglish,
                ],
                selectedIndex: _defaultLocale == 'zh-CN' ? 0 : 1,
                onChanged: (index) {
                  // ignore: invalid_use_of_protected_member
                  setState(() {
                    _defaultLocale = index == 0 ? 'zh-CN' : 'en-US';
                  });
                },
              ),
              AuthGroupLabel(l10n.setupDefaultTimezone),
              const SizedBox(height: 4),
              AppDropdown<String>(
                value: _defaultTimezone,
                items: [
                  for (final timezone in kCommonSetupTimezones)
                    AppDropdownItem(value: timezone, label: timezone),
                ],
                onChanged: (value) {
                  if (value != null) {
                    // ignore: invalid_use_of_protected_member
                    setState(() => _defaultTimezone = value);
                  }
                },
                label: l10n.setupDefaultTimezone,
              ),
              AuthGroupLabel(l10n.setupSectionAdmin),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _usernameController,
                metrics: metrics,
                hintText: l10n.loginUsername,
                maxLength: 32,
                autofillHints: const [AutofillHints.newUsername],
                textInputAction: TextInputAction.next,
                onChanged: (_) => _invalidateTotpSetup(),
                validator:
                    (value) =>
                        value == null ||
                                !RegExp(
                                  r'^[a-z][a-z0-9_.-]{2,31}$',
                                ).hasMatch(value.trim())
                            ? l10n.setupUsernameInvalid
                            : null,
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _displayNameController,
                metrics: metrics,
                hintText: l10n.setupDisplayName,
                maxLength: 48,
                textInputAction: TextInputAction.next,
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? l10n.setupDisplayNameRequired
                            : null,
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _emailController,
                metrics: metrics,
                hintText: l10n.setupEmail,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: (value) {
                  final email = value?.trim() ?? '';
                  return email.isNotEmpty &&
                          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                      ? l10n.setupEmailInvalid
                      : null;
                },
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _passwordController,
                metrics: metrics,
                hintText: l10n.loginPassword,
                maxLength: 64,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                suffix: IconButton(
                  tooltip:
                      _obscurePassword
                          ? l10n.loginShowPassword
                          : l10n.loginHidePassword,
                  onPressed: () {
                    // ignore: invalid_use_of_protected_member
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  icon:
                      _obscurePassword
                          ? OmniIcon(
                            icon: OmniIcons.eye,
                            size: 18,
                            color: env.inkMuted,
                          )
                          : Icon(
                            Icons.visibility_off_outlined,
                            size: 18,
                            color: env.inkMuted,
                          ),
                ),
                validator: (value) {
                  if (value == null ||
                      value.length < 8 ||
                      value.length > 64 ||
                      utf8.encode(value).length > 72) {
                    return l10n.setupPasswordLength;
                  }
                  return null;
                },
              ),
              SizedBox(height: metrics.gap),
              AuthMobileField(
                controller: _confirmPasswordController,
                metrics: metrics,
                hintText: l10n.setupConfirmPassword,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                validator:
                    (value) =>
                        value != _passwordController.text
                            ? l10n.setupPasswordMismatch
                            : null,
                onSubmitted: (_) => _submitting ? null : _submit(),
              ),
              if (_twoFactorRequired)
                ..._twoFactorSection(l10n, desktop: false, mode: mode),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                _SetupFormError(message: _errorMessage!, mobile: true),
              ],
              const SizedBox(height: 16),
              AuthPrimaryButton(
                label: l10n.setupCreateAdmin,
                mode: mode,
                busy: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
              const SizedBox(height: 12),
              AuthCardFootnote(label: l10n.setupSecureNotice, mode: mode),
            ],
          ),
        ),
      ),
    );
    if (mode.isTabletLandscape) {
      // AuthSplitLayout 内部已提供纵向滚动与卡片水平留白，不再额外叠加 horizontal: 20 挤窄表单。
      return AuthSplitLayout(form: card);
    }
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: mode.isTablet ? 28 : 16,
          vertical: mode.isShortLandscape ? 8 : 20,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: card,
        ),
      ),
    );
  }
}
