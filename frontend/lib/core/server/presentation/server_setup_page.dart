import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/server/server_setup_controller.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/brand_logo.dart';
import 'package:omninest/core/widgets/bundled_wallpaper_poster.dart';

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
    final useMobileCard =
        MediaQuery.sizeOf(context).width < 920 || isMobilePlatform;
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

    if (!useMobileCard) {
      return _buildScaffold(
        context,
        state: state,
        l10n: l10n,
        addressError: addressError,
        useMobileCard: false,
        onSubmit: submit,
      );
    }

    final accent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final palette = mobileEnvPaletteFor(rootTheme, accent: accent);
    final shellTheme = (palette.brightness == Brightness.light
            ? MobileAppTheme.resolve(rootTheme, envPalette: palette)
            : rootTheme)
        .withEnvPalette(palette);

    return Theme(
      data: shellTheme,
      child: MobileEnvironmentScope(
        child: _SetupPhotoBackdrop(
          child: Builder(
            builder:
                (themedContext) => _buildScaffold(
                  themedContext,
                  state: state,
                  l10n: l10n,
                  addressError: addressError,
                  useMobileCard: true,
                  onSubmit: submit,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required ServerSetupState state,
    required AppLocalizations l10n,
    required String? addressError,
    required bool useMobileCard,
    required VoidCallback onSubmit,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bodyContent = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: _SetupFormSurface(
            useMobileCard: useMobileCard,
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
                  style:
                      useMobileCard
                          ? FilledButton.styleFrom(
                            minimumSize: Size.fromHeight(
                              AppControlTokens.buttonHeight,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          )
                          : null,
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
    return Scaffold(
      backgroundColor: useMobileCard ? Colors.transparent : scheme.surface,
      body: useMobileCard ? SafeArea(child: bodyContent) : bodyContent,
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

class _SetupFormSurface extends StatelessWidget {
  const _SetupFormSurface({required this.useMobileCard, required this.child});

  final bool useMobileCard;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!useMobileCard) {
      return child;
    }
    final env = context.env;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: env.sheetSolid,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: env.line13),
        boxShadow: [BoxShadow(color: env.cardGlow, blurRadius: 35)],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class _SetupPhotoBackdrop extends StatelessWidget {
  const _SetupPhotoBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(child: BundledWallpaperPoster()),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  env.stage.withValues(alpha: 0.28),
                  env.stage.withValues(alpha: 0.92),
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
