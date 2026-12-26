import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/auth_screen_chrome.dart';
import 'package:omninest/core/server/server_config_controller.dart';
import 'package:omninest/core/server/server_setup_controller.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/bundled_wallpaper_poster.dart';
import 'package:omninest/core/widgets/mobile_login_brand_mark.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 首启服务器引导页：输入地址 → 探活 → 应用配置。
/// 连接成功后由路由门控自动离开本页，页面自身不做导航。
class ServerSetupPage extends ConsumerStatefulWidget {
  const ServerSetupPage({super.key});

  @override
  ConsumerState<ServerSetupPage> createState() => _ServerSetupPageState();
}

class _ServerSetupPageState extends ConsumerState<ServerSetupPage> {
  final _addressController = TextEditingController();
  final _wsController = TextEditingController();
  final _webController = TextEditingController();

  /// 高级项（WebSocket / 分享页地址）的展开态。
  ///
  /// 原型是一枚 `.setup-advanced` 文字钮而不是 `ExpansionTile`；原生
  /// `ExpansionTile` 会带进 Material 的 ListTile 底板、分割线与涟漪，
  /// 在移动态与 `.login-card` 的整套控件不属同一体系。
  bool _advancedExpanded = false;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(serverConfigProvider).asData?.value;
    if (existing != null) {
      _addressController.text = _displayAddress(existing.apiBaseUrl);
      if (existing.wsBaseUrl != null && existing.wsBaseUrl!.isNotEmpty) {
        _wsController.text = existing.wsBaseUrl!;
      }
      if (existing.webBaseUrl != null && existing.webBaseUrl!.isNotEmpty) {
        _webController.text = existing.webBaseUrl!;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _onInputChanged();
        }
      });
    }
  }

  /// 将规范化 API 基址还原为便于用户阅读与微调的展示形式（去除尾随 `/api/v1`）。
  static String _displayAddress(String apiBaseUrl) {
    final trimmed = apiBaseUrl.trim();
    if (trimmed.endsWith('/api/v1')) {
      return trimmed.substring(0, trimmed.length - '/api/v1'.length);
    }
    return trimmed;
  }

  @override
  void dispose() {
    _addressController.dispose();
    _wsController.dispose();
    _webController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    ref
        .read(serverSetupControllerProvider.notifier)
        .updatePreview(
          _addressController.text,
          wsBaseUrl: _wsController.text,
          webBaseUrl: _webController.text,
        );
  }

  Future<void> _connect() {
    return ref
        .read(serverSetupControllerProvider.notifier)
        .connect(
          _addressController.text,
          wsBaseUrl: _wsController.text,
          webBaseUrl: _webController.text,
        )
        .then((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(serverSetupControllerProvider);
    final l10n = AppLocalizations.of(context);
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
        final addressError =
            state.error == ServerSetupError.invalidAddress ||
                    state.error == ServerSetupError.httpsOnly
                ? _errorText(l10n, state.error)
                : null;

        // 回车即探测：三个输入框共用主按钮的同一条动作与同一个门禁，
        // 敲完地址不必再把指针移回按钮。
        void submit() {
          if (state.isProbing) {
            return;
          }
          unawaited(_connect());
        }

        if (!mode.isMobileForm) {
          return _buildDesktopScaffold(
            context,
            state: state,
            l10n: l10n,
            addressError: addressError,
            onSubmit: submit,
          );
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
            child: Builder(
              builder: (themedContext) {
                final card = _buildMobileCard(
                  themedContext,
                  state: state,
                  l10n: l10n,
                  mode: mode,
                  addressError: addressError,
                  onSubmit: submit,
                );
                return Scaffold(
                  backgroundColor: palette.stage,
                  body:
                      mode.isTabletLandscape
                          ? AuthSplitLayout(form: card)
                          : _SetupPhotoBackdrop(
                            child: SafeArea(
                              child: Center(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 16,
                                  ),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          mode.isShortLandscape
                                              ? 420
                                              : mode.isTablet
                                              ? 460
                                              : 360,
                                    ),
                                    child: card,
                                  ),
                                ),
                              ),
                            ),
                          ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileCard(
    BuildContext context, {
    required ServerSetupState state,
    required AppLocalizations l10n,
    required AuthViewportMode mode,
    required String? addressError,
    required VoidCallback onSubmit,
  }) {
    final env = context.env;
    final metrics = AuthFieldMetrics.of(mode);
    return AuthCardSurface(
      mode: mode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 分栏形态下原型把卡片内的品牌标记整体隐藏（左栏已有）。
          if (!mode.isTabletLandscape) ...[
            const Center(child: MobileLoginBrandMark()),
            SizedBox(height: mode.isShortLandscape ? 8 : 18),
          ],
          AuthCardTitle(label: l10n.serverSetupMobileTitle, mode: mode),
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 4
                    : mode.isTablet
                    ? 10
                    : 8,
          ),
          AuthCardDescription(
            label: l10n.serverSetupMobileSubtitle,
            mode: mode,
          ),
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 12
                    : mode.isTablet
                    ? 28
                    : 22,
          ),
          AuthMobileField(
            controller: _addressController,
            metrics: metrics,
            hintText: l10n.serverSetupAddressLabel,
            enabled: !state.isProbing,
            keyboardType: TextInputType.url,
            autofillHints: const [AutofillHints.url],
            textInputAction: TextInputAction.done,
            onChanged: (_) => _onInputChanged(),
            onSubmitted: (_) => onSubmit(),
          ),
          if (addressError != null) ...[
            const SizedBox(height: 6),
            Text(
              addressError,
              style: TextStyle(
                color: env.statusDanger,
                fontFamily: AppTypography.mobileFontFamily,
                fontSize: AppTypography.labelSmall,
                height: 1.4,
              ),
            ),
          ],
          if (state.preview != null) ...[
            const SizedBox(height: 8),
            Text(
              l10n.serverSetupWillConnect(state.preview!.apiBaseUrl),
              style: TextStyle(
                color: env.inkMuted,
                fontFamily: AppTypography.mobileFontFamily,
                fontSize: AppTypography.bodySmall,
                height: 1.4,
              ),
            ),
          ],
          if (state.showsHttpWarning) ...[
            const SizedBox(height: 8),
            AuthNoticeBanner(
              message: l10n.serverSetupHttpWarning,
              warning: true,
            ),
          ],
          const SizedBox(height: 2),
          AuthTextLinkButton(
            label: l10n.serverSetupMobileAdvanced,
            icon: OmniIcons.chevron,
            trailingIcon: true,
            expanded: _advancedExpanded,
            onPressed:
                () => setState(() => _advancedExpanded = !_advancedExpanded),
          ),
          if (_advancedExpanded) ...[
            const SizedBox(height: 10),
            AuthMobileField(
              controller: _wsController,
              metrics: metrics,
              hintText: l10n.serverSetupWsLabel,
              enabled: !state.isProbing,
              textInputAction: TextInputAction.next,
              onChanged: (_) => _onInputChanged(),
              onSubmitted: (_) => onSubmit(),
            ),
            SizedBox(height: metrics.gap),
            AuthMobileField(
              controller: _webController,
              metrics: metrics,
              hintText: l10n.serverSetupWebLabel,
              enabled: !state.isProbing,
              textInputAction: TextInputAction.done,
              onChanged: (_) => _onInputChanged(),
              onSubmitted: (_) => onSubmit(),
            ),
          ],
          if (state.error != null && addressError == null) ...[
            const SizedBox(height: 12),
            AuthNoticeBanner(message: _errorText(l10n, state.error)),
          ],
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 8
                    : mode.isTablet
                    ? 16
                    : 12,
          ),
          AuthPrimaryButton(
            label:
                state.isProbing
                    ? l10n.serverSetupConnecting
                    : l10n.serverSetupConnect,
            onPressed: onSubmit,
            mode: mode,
            busy: state.isProbing,
          ),
          if (_canReturnToSignIn(context)) ...[
            const SizedBox(height: 8),
            AuthTextLinkButton(
              label: l10n.loginTwoFactorBackToLogin,
              onPressed: () {
                final router = GoRouter.maybeOf(context);
                if (router != null && router.canPop()) {
                  router.pop();
                } else {
                  router?.go('/login');
                }
              },
            ),
          ],
          SizedBox(
            height:
                mode.isShortLandscape
                    ? 6
                    : mode.isTablet
                    ? 20
                    : 16,
          ),
          AuthCardFootnote(label: l10n.serverSetupMobileFooter, mode: mode),
        ],
      ),
    );
  }

  bool _canReturnToSignIn(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router == null) return false;
    return router.canPop() ||
        router
                .routerDelegate
                .currentConfiguration
                .uri
                .queryParameters['switch'] ==
            '1';
  }

  Widget _buildDesktopScaffold(
    BuildContext context, {
    required ServerSetupState state,
    required AppLocalizations l10n,
    required String? addressError,
    required VoidCallback onSubmit,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandLogo(size: 56, radius: 16),
                const SizedBox(height: 24),
                Text(
                  l10n.serverSetupTitle,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.serverSetupSubtitle,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: _addressController,
                  onChanged: (_) => _onInputChanged(),
                  onSubmitted: (_) => onSubmit(),
                  enabled: !state.isProbing,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.url],
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: l10n.serverSetupAddressLabel,
                    hintText: l10n.serverSetupAddressHint,
                    errorText: addressError,
                  ),
                ),
                if (state.preview != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.serverSetupWillConnect(state.preview!.apiBaseUrl),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (state.showsHttpWarning) ...[
                  const SizedBox(height: 8),
                  _SetupNotice(
                    message: l10n.serverSetupHttpWarning,
                    warning: true,
                  ),
                ],
                const SizedBox(height: 8),
                _AdvancedFields(
                  wsController: _wsController,
                  webController: _webController,
                  enabled: !state.isProbing,
                  onChanged: _onInputChanged,
                  onSubmit: onSubmit,
                ),
                if (state.error != null && addressError == null) ...[
                  const SizedBox(height: 12),
                  _SetupNotice(message: _errorText(l10n, state.error)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed:
                      state.isProbing ? null : () => unawaited(_connect()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child:
                        state.isProbing
                            ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(l10n.serverSetupConnecting),
                              ],
                            )
                            : Text(l10n.serverSetupConnect),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _errorText(AppLocalizations l10n, ServerSetupError? error) {
    switch (error) {
      case ServerSetupError.invalidAddress:
        return l10n.serverSetupErrorInvalid;
      case ServerSetupError.httpsOnly:
        return l10n.serverSetupErrorHttpsOnly;
      case ServerSetupError.unreachable:
        return l10n.serverSetupErrorUnreachable;
      case ServerSetupError.timeout:
        return l10n.serverSetupErrorTimeout;
      case ServerSetupError.notOmniNest:
        return l10n.serverSetupErrorNotOmniNest;
      case ServerSetupError.rejected:
      case null:
        return l10n.serverSetupErrorRejected;
    }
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

class _SetupNotice extends StatelessWidget {
  const _SetupNotice({required this.message, this.warning = false});

  final String message;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = warning ? scheme.tertiary : scheme.error;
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
            Icon(
              warning
                  ? Icons.info_outline_rounded
                  : Icons.error_outline_rounded,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 桌面态的高级项折叠区；移动态改用 `.setup-advanced` 文字钮。
class _AdvancedFields extends StatelessWidget {
  const _AdvancedFields({
    required this.wsController,
    required this.webController,
    required this.enabled,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController wsController;
  final TextEditingController webController;
  final bool enabled;
  final VoidCallback onChanged;

  /// 回车提交：与主按钮同一条连接动作。
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      title: Text(
        l10n.serverSetupAdvanced,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      children: [
        TextField(
          controller: wsController,
          onChanged: (_) => onChanged(),
          onSubmitted: (_) => onSubmit(),
          enabled: enabled,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: l10n.serverSetupWsLabel,
            hintText: l10n.serverSetupWsHint,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: webController,
          onChanged: (_) => onChanged(),
          onSubmitted: (_) => onSubmit(),
          enabled: enabled,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: l10n.serverSetupWebLabel,
            hintText: l10n.serverSetupWebHint,
          ),
        ),
      ],
    );
  }
}
