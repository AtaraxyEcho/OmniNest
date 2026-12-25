import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:omninest/app/desktop/desktop_brand.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/server/server_setup_controller.dart';

/// 桌面端首启服务器引导页：与 `DesktopLoginPage` 共用 Quiet Space 画幅与控件体系，
/// 彻底替换旧版原生 Material Scaffold / FilledButton 表单。
class DesktopServerSetupPage extends ConsumerStatefulWidget {
  const DesktopServerSetupPage({super.key});

  @override
  ConsumerState<DesktopServerSetupPage> createState() =>
      _DesktopServerSetupPageState();
}

class _DesktopServerSetupPageState
    extends ConsumerState<DesktopServerSetupPage> {
  final _addressController = TextEditingController();
  final _wsController = TextEditingController();
  final _webController = TextEditingController();
  bool _advancedExpanded = false;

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

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(serverSetupControllerProvider);
    final addressError =
        state.error == ServerSetupError.invalidAddress ||
                state.error == ServerSetupError.httpsOnly
            ? _errorText(l10n, state.error)
            : null;
    final bannerError =
        state.error != null && addressError == null
            ? _errorText(l10n, state.error)
            : null;

    void submit() {
      if (state.isProbing) return;
      unawaited(_connect());
    }

    final routerState = GoRouter.maybeOf(context)?.state;
    final canReturnToLogin =
        routerState?.uri.queryParameters['switch'] == '1' ||
        (GoRouter.maybeOf(context)?.canPop() ?? false);
    final background = BoxDecoration(
      color: skin.bg,
      gradient:
          skin.isDark
              ? RadialGradient(
                center: const Alignment(0.6, -0.6),
                radius: 1.15,
                colors: [DesktopPalette.authGlowDark, skin.bg],
                stops: const [0.0, 0.6],
              )
              : null,
    );

    return DecoratedBox(
      decoration: background,
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: DesktopRise(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(32, 32, 32, 28),
                  decoration: BoxDecoration(
                    color: skin.panelSolid,
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusDialog,
                    ),
                    border: Border.all(color: skin.line2),
                    boxShadow: skin.shadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: DesktopBrandLockup(color: skin.text),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        l10n.serverSetupTitle,
                        style: DesktopType.display(skin.text),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.serverSetupSubtitle,
                        style: DesktopType.body(
                          skin.text2,
                        ).copyWith(height: 1.5),
                      ),
                      const SizedBox(height: 24),
                      DesktopTextField(
                        keyName: 'desktop-server-setup-address',
                        controller: _addressController,
                        label: l10n.serverSetupAddressLabel,
                        hint: l10n.serverSetupAddressHint,
                        error: addressError,
                        enabled: !state.isProbing,
                        height: 42,
                        onChanged: (_) => _onInputChanged(),
                        onSubmitted: (_) => submit(),
                      ),
                      if (state.preview != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          l10n.serverSetupWillConnect(
                            state.preview!.apiBaseUrl,
                          ),
                          style: DesktopType.caption(skin.text3),
                        ),
                      ],
                      if (state.showsHttpWarning) ...[
                        const SizedBox(height: 10),
                        _SetupBanner(
                          message: l10n.serverSetupHttpWarning,
                          color: skin.warn,
                          icon: DesktopIcons.info,
                        ),
                      ],
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: DesktopLink(
                          label: l10n.serverSetupAdvanced,
                          icon:
                              _advancedExpanded
                                  ? DesktopIcons.chevUp
                                  : DesktopIcons.chevDown,
                          trailing: false,
                          onPressed:
                              () => setState(
                                () => _advancedExpanded = !_advancedExpanded,
                              ),
                        ),
                      ),
                      if (_advancedExpanded) ...[
                        const SizedBox(height: 12),
                        DesktopTextField(
                          keyName: 'desktop-server-setup-ws',
                          controller: _wsController,
                          label: l10n.serverSetupWsLabel,
                          hint: l10n.serverSetupWsHint,
                          enabled: !state.isProbing,
                          height: 40,
                          onChanged: (_) => _onInputChanged(),
                          onSubmitted: (_) => submit(),
                        ),
                        const SizedBox(height: 12),
                        DesktopTextField(
                          keyName: 'desktop-server-setup-web',
                          controller: _webController,
                          label: l10n.serverSetupWebLabel,
                          hint: l10n.serverSetupWebHint,
                          enabled: !state.isProbing,
                          height: 40,
                          onChanged: (_) => _onInputChanged(),
                          onSubmitted: (_) => submit(),
                        ),
                      ],
                      if (bannerError != null) ...[
                        const SizedBox(height: 12),
                        _SetupBanner(
                          message: bannerError,
                          color: skin.bad,
                          icon: DesktopIcons.info,
                        ),
                      ],
                      const SizedBox(height: 22),
                      DesktopButton(
                        key: const ValueKey('desktop-server-setup-connect'),
                        label:
                            state.isProbing
                                ? l10n.serverSetupConnecting
                                : l10n.serverSetupConnect,
                        icon: DesktopIcons.east,
                        variant: DesktopButtonVariant.primary,
                        large: true,
                        fullWidth: true,
                        busy: state.isProbing,
                        onPressed: state.isProbing ? null : submit,
                      ),
                      if (canReturnToLogin) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: DesktopLink(
                            label: l10n.desktopBackToSignIn,
                            trailing: false,
                            onPressed:
                                state.isProbing
                                    ? null
                                    : () {
                                      if (context.canPop()) {
                                        context.pop();
                                      } else {
                                        context.go('/login');
                                      }
                                    },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SetupBanner extends StatelessWidget {
  const _SetupBanner({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusButton),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: DesktopType.caption(color))),
        ],
      ),
    );
  }
}
