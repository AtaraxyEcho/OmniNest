import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/auth/auth_screen_chrome.dart';
import 'package:omninest/core/errors/error_code_l10n.dart';
import 'package:omninest/core/auth/login_page_controller.dart';
import 'package:omninest/core/auth/redirect_target.dart';
import 'package:omninest/core/auth/login_two_factor_panel.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/workbench_panel.dart';
import 'package:omninest/core/widgets/bundled_wallpaper_poster.dart';

/// 登录入参长度上界：与后端建号/注册/改密校验一致（用户名 80、口令
/// 8-64 个字符）。超界口令永远无法通过认证，在输入源头即截断。
const int _loginUsernameMaxLength = 80;
const int _loginPasswordMaxLength = 64;

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final completed = await ref
        .read(loginPageControllerProvider.notifier)
        .submit(
          username: _usernameController.text.trim(),
          password: _passwordController.text,
        );
    if (!mounted || !completed) {
      return;
    }
    context.go(_redirectLocation() ?? '/portal');
  }

  void _onTwoFactorLoginSucceeded() {
    if (!mounted) {
      return;
    }
    context.go(_redirectLocation() ?? '/portal');
  }

  String? _errorText(LoginPageError? error, AppLocalizations l10n) {
    return switch (error) {
      null => null,
      LoginPageMessage(:final text, :final code) =>
        (code != null && code.isNotEmpty)
            ? l10n.messageForErrorCode(code, fallback: text)
            : text,
      LoginPageConnectionError() => l10n.loginConnectionError,
      LoginPageRequestError() => l10n.loginRequestFailed,
      LoginPageGenericError() => l10n.loginFailed,
    };
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        final isDesktopWidth =
            viewport.width >= ResponsiveBreakpoints.desktop &&
            !isMobileOrTouchWeb;
        // 断点统一走认证屏共用解析：平板判据是短边 >= 700（`layoutSpecFor`），
        // 不再各页自写 900/920，否则同一块屏幕上三页会落在不同档位。
        final mode = resolveAuthViewportMode(
          viewport,
          desktopShell: isDesktopWidth,
        );
        final mobileForm = mode.isMobileForm;
        // 登录页挂在根 Navigator 上，取不到壳层的极性注册：不自己按外观设置
        // 解析一档，浅态下整页会停在暗底，样例的登录卡在浅态是纸面玻璃。
        final rootTheme = Theme.of(context);
        final appearance = ref.watch(desktopAppearanceProvider);
        final palette = mobileEnvPaletteFor(
          rootTheme,
          accent: appearance.accent,
          solidSurface: appearance.mobileChromeSolid,
        );
        // 两极性都要过一遍 resolve：暗态此前直接用根主题，整页落在 Inter 上，
        // 与原型的 DM Sans 排版体系不一致。
        final shellTheme = MobileAppTheme.resolve(
          rootTheme,
          envPalette: palette,
        ).withEnvPalette(palette);
        final Widget content;
        if (mode.isTabletLandscape) {
          content = AuthSplitLayout(form: _buildAuthCard(mode));
        } else {
          content = SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: mode == AuthViewportMode.desktop ? 56 : 24,
                  vertical: mode == AuthViewportMode.desktop ? 28 : 16,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child:
                      mode == AuthViewportMode.desktop
                          ? Row(
                            children: [
                              const Expanded(child: _BrandPanel()),
                              const SizedBox(width: 48),
                              SizedBox(width: 420, child: _buildAuthCard(mode)),
                            ],
                          )
                          : ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  mode.isShortLandscape
                                      ? MobileLayoutTokens
                                          .loginShortLandscapeCardWidth
                                      : mode.isTablet
                                      ? MobileLayoutTokens.loginTabletCardWidth
                                      : MobileLayoutTokens.loginPhoneCardWidth,
                            ),
                            child: _buildAuthCard(mode),
                          ),
                ),
              ),
            ),
          );
        }
        final scaffold = Scaffold(
          backgroundColor:
              mobileForm ? palette.stage : rootTheme.scaffoldBackgroundColor,
          body:
              mobileForm
                  ? mode.isTabletLandscape
                      ? content
                      : _LoginPhotoBackdrop(child: content)
                  : content,
        );
        if (mobileForm) {
          // Theme 与 MobileEnvironmentScope 必须包在 _LoginPhotoBackdrop 外层，
          // 否则浅色模式下 authShadeColor 读不到浅色 MobileEnvPalette 而回退深色遮罩。
          return Theme(
            data: shellTheme,
            child: MobileEnvironmentScope(child: scaffold),
          );
        }
        return scaffold;
      },
    );
  }

  Widget _buildAuthCard(AuthViewportMode mode) {
    final loginState = ref.watch(loginPageControllerProvider);
    final challenge = loginState.challenge;
    if (challenge != null) {
      return LoginTwoFactorPanel(
        key: ValueKey<String>(challenge.challengeToken),
        challenge: challenge,
        mode: mode,
        errorMessage: _errorText(
          loginState.error,
          AppLocalizations.of(context),
        ),
        onLoginSucceeded: _onTwoFactorLoginSucceeded,
        onBackToLogin:
            () =>
                ref.read(loginPageControllerProvider.notifier).exitChallenge(),
      );
    }
    final environment = ref.watch(appEnvironmentProvider);
    final serverHostLabel = _formatServerHostLabel(environment?.apiBaseUrl);
    return _LoginFormCard(
      mode: mode,
      formKey: _formKey,
      usernameController: _usernameController,
      passwordController: _passwordController,
      obscurePassword: _obscurePassword,
      submitting: loginState.submitting,
      errorMessage: _errorText(loginState.error, AppLocalizations.of(context)),
      hasRedirect: _redirectLocation() != null,
      serverHostLabel: serverHostLabel,
      onTogglePassword: _togglePassword,
      onSubmit: _submit,
    );
  }

  static String? _formatServerHostLabel(String? apiBaseUrl) {
    if (apiBaseUrl == null || apiBaseUrl.trim().isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(apiBaseUrl.trim());
    if (uri == null || uri.host.isEmpty) {
      return null;
    }
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  void _togglePassword() {
    setState(() => _obscurePassword = !_obscurePassword);
  }

  String? _redirectLocation() {
    // 与路由守卫共用同一判据：反斜杠、控制字符与内部状态页一律拒绝。
    return safeRedirectTarget(
      GoRouterState.of(context).uri.queryParameters['redirect'],
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const BrandLogo(size: 56, radius: 16),
        const SizedBox(height: 32),
        Text(
          'OmniNest',
          style: Theme.of(context).textTheme.displayLarge?.copyWith(height: 1),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            l10n.loginSubtitle,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.55,
            ),
          ),
        ),
        const SizedBox(height: 36),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _FeaturePill(
              icon: Icons.movie_creation_outlined,
              label: l10n.loginFeatureMedia,
            ),
            _FeaturePill(
              icon: Icons.menu_book_outlined,
              label: l10n.loginFeatureReader,
            ),
            _FeaturePill(
              icon: Icons.folder_outlined,
              label: l10n.loginFeatureFiles,
            ),
            _FeaturePill(
              icon: Icons.admin_panel_settings_outlined,
              label: l10n.loginFeatureAdmin,
            ),
          ],
        ),
      ],
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.surfaceContainer.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _LoginFormCard extends StatelessWidget {
  const _LoginFormCard({
    required this.mode,
    required this.formKey,
    required this.usernameController,
    required this.passwordController,
    required this.obscurePassword,
    required this.submitting,
    required this.errorMessage,
    required this.hasRedirect,
    required this.onTogglePassword,
    required this.onSubmit,
    this.serverHostLabel,
  });

  final AuthViewportMode mode;
  final GlobalKey<FormState> formKey;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final bool submitting;
  final String? errorMessage;
  final bool hasRedirect;
  final String? serverHostLabel;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mobileForm = mode.isMobileForm;
    final metrics = AuthFieldMetrics.of(mode);

    final Widget usernameField;
    final Widget passwordField;
    if (mobileForm) {
      // 移动态输入域走原型 `.login-card label`：浅态是 90% 纯白底，
      // 聚焦态是容器描边换墨 + 外扩 3px 光环。
      usernameField = AuthMobileField(
        controller: usernameController,
        metrics: metrics,
        hintText: l10n.loginUsername,
        keyboardType: TextInputType.text,
        // 用户名区分大小写，禁用移动端自动首字母大写与联想替换。
        textInputAction: TextInputAction.next,
        maxLength: _loginUsernameMaxLength,
        autofillHints: const [AutofillHints.username],
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return l10n.loginUsernameHint;
          }
          return null;
        },
      );
      passwordField = AuthMobileField(
        controller: passwordController,
        metrics: metrics,
        hintText: l10n.loginPassword,
        obscureText: obscurePassword,
        textInputAction: TextInputAction.done,
        maxLength: _loginPasswordMaxLength,
        autofillHints: const [AutofillHints.password],
        onSubmitted: (_) => onSubmit(),
        suffix: IconButton(
          tooltip:
              obscurePassword ? l10n.loginShowPassword : l10n.loginHidePassword,
          onPressed: onTogglePassword,
          icon: Icon(
            obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 18,
            color: context.env.inkMuted,
          ),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return l10n.loginPasswordHint;
          }
          return null;
        },
      );
    } else {
      usernameField = TextFormField(
        controller: usernameController,
        keyboardType: TextInputType.text,
        textCapitalization: TextCapitalization.none,
        enableSuggestions: false,
        textInputAction: TextInputAction.next,
        maxLength: _loginUsernameMaxLength,
        autofillHints: const [AutofillHints.username],
        decoration: InputDecoration(
          labelText: l10n.loginUsername,
          prefixIcon: const Icon(Icons.person_outline_rounded),
          counterText: '',
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return l10n.loginUsernameHint;
          }
          return null;
        },
      );
      passwordField = TextFormField(
        controller: passwordController,
        obscureText: obscurePassword,
        textInputAction: TextInputAction.done,
        maxLength: _loginPasswordMaxLength,
        autofillHints: const [AutofillHints.password],
        onFieldSubmitted: (_) => onSubmit(),
        decoration: InputDecoration(
          labelText: l10n.loginPassword,
          prefixIcon: const Icon(Icons.lock_outline_rounded),
          counterText: '',
          suffixIcon: Semantics(
            tooltip:
                obscurePassword
                    ? l10n.loginShowPassword
                    : l10n.loginHidePassword,
            child: IconButton(
              tooltip: null,
              onPressed: onTogglePassword,
              icon: Icon(
                obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        validator: (value) {
          if (value == null || value.isEmpty) {
            return l10n.loginPasswordHint;
          }
          return null;
        },
      );
    }

    final cardChild = Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mobileForm && !mode.isTabletLandscape) ...[
            const Center(child: MobileLoginBrandMark()),
            SizedBox(height: mode.isShortLandscape ? 8 : 18),
          ],
          if (mobileForm)
            AuthCardTitle(label: l10n.loginMobileWelcomeHome, mode: mode)
          else
            Text(
              l10n.loginWelcome,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 4
                    : mode.isTablet
                    ? 10
                    : 8,
          ),
          if (mobileForm)
            AuthCardDescription(label: l10n.loginMobileDescription, mode: mode)
          else
            Text(
              l10n.loginDescription,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          if (hasRedirect && !mobileForm) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.subdirectory_arrow_right_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.loginRedirectHint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 12
                    : mode.isTablet
                    ? 28
                    : mobileForm
                    ? 22
                    : 28,
          ),
          // 与安装向导同策略：两个字段编入同一自动填充组，系统与浏览器
          // 按“用户名 + 口令”成对填充，不单独提示口令。
          AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                usernameField,
                SizedBox(height: metrics.gap),
                passwordField,
              ],
            ),
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 18),
            _ErrorBanner(message: errorMessage!),
          ],
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 15
                    : mode.isTablet
                    ? 28
                    : mobileForm
                    ? 21
                    : 24,
          ),
          if (mobileForm)
            AuthPrimaryButton(
              label: l10n.loginMobileEnter,
              onPressed: onSubmit,
              mode: mode,
              busy: submitting,
            )
          else
            FilledButton(
              onPressed: submitting ? null : onSubmit,
              child:
                  submitting
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.login_rounded),
                          const SizedBox(width: 8),
                          Text(l10n.loginSignIn),
                        ],
                      ),
            ),
          // 首启/换服入口：仅原生端（/server-setup 在 Web 同源推导下不可达）。
          if (isMobilePlatform) ...[
            SizedBox(
              height:
                  mode.isShortLandscape
                      ? 6
                      : mode.isTablet
                      ? 18
                      : 14,
            ),
            if (serverHostLabel != null) ...[
              Text(
                serverHostLabel!,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.inkMuted,
                  fontFamily: AppTypography.monoFamily,
                  fontFamilyFallback: AppTypography.monoFamilyFallback,
                  fontSize: AppTypography.labelSmall,
                ),
              ),
              const SizedBox(height: 6),
            ],
            AuthTextLinkButton(
              label: l10n.loginSetupNewServer,
              icon: OmniIcons.chevron,
              trailingIcon: true,
              fontSize:
                  mode.isTablet
                      ? AppTypography.loginSetupLabel
                      : AppTypography.labelSmall,
              onPressed: () => context.push('/server-setup?switch=1'),
            ),
          ],
          if (mobileForm) ...[
            SizedBox(
              height:
                  mode.isShortLandscape
                      ? 6
                      : mode.isTablet
                      ? 20
                      : 16,
            ),
            AuthCardFootnote(label: l10n.loginSelfHostedFooter, mode: mode),
          ],
        ],
      ),
    );
    if (!mobileForm) {
      return WorkbenchPanel(
        padding: const EdgeInsets.all(28),
        shadow: true,
        child: cardChild,
      );
    }
    return AuthCardSurface(mode: mode, child: cardChild);
  }
}

class _LoginPhotoBackdrop extends StatelessWidget {
  const _LoginPhotoBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shade = authShadeColor(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: BundledWallpaperPoster()),
        // 原型 `.login-screen` 只叠一层 `--shade` 的 18%→50% 渐变，影像本身
        // 不模糊（卡片自己带 28px backdrop-filter）。此前这里统一用 `stage`
        // 叠 52%，浅态把整张照片压成灰绿雾。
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

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.error.withValues(alpha: 0.34),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: Theme.of(context).colorScheme.error,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
