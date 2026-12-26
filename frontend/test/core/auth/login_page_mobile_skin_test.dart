import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/auth/login_page.dart';
import 'package:omninest/core/widgets/workbench_panel.dart';
import 'package:omninest/features/backdrop/presentation/bundled_wallpaper_poster.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('窄屏登录使用环境玻璃卡并保留逐字段校验', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/login?redirect=%2Fportal',
      routes: [
        GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
        GoRoute(
          path: '/portal',
          builder: (context, state) => const Scaffold(body: Text('portal')),
        ),
        GoRoute(
          path: '/server-setup',
          builder:
              (context, state) => Scaffold(
                body: Text(
                  "server-setup:${state.uri.queryParameters['switch']}",
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: OmniNestTheme.from(AppThemePalette.dark),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BundledWallpaperPoster), findsOneWidget);
    expect(find.byType(WorkbenchPanel), findsNothing);
    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    expect(find.text(l10n.loginMobileWelcomeHome), findsOneWidget);
    expect(find.text(l10n.loginMobileDescription), findsOneWidget);
    expect(find.text(l10n.loginSelfHostedFooter), findsOneWidget);
    expect(find.text(l10n.loginRedirectHint), findsNothing);
    final description = tester.widget<Text>(
      find.text(l10n.loginMobileDescription),
    );
    expect(
      description.style?.color,
      MobileEnvPalette.dark.ink.withValues(alpha: 0.62),
    );
    final footer = tester.widget<Text>(find.text(l10n.loginSelfHostedFooter));
    expect(
      footer.style?.color,
      MobileEnvPalette.dark.ink.withValues(alpha: 0.38),
    );
    final usernameDecoration =
        tester
            .widget<InputDecorator>(find.byType(InputDecorator).first)
            .decoration;
    expect(
      usernameDecoration.hintStyle?.color,
      MobileEnvPalette.dark.white70.withValues(alpha: 0.6),
    );
    final usernameFieldSize = tester.getSize(find.byType(TextFormField).first);
    expect(usernameFieldSize.height, MobileLayoutTokens.minimumTarget);
    expect(usernameFieldSize.width, lessThanOrEqualTo(298));
    final usernameField = find.byType(TextFormField).first;
    final passwordField = find.byType(TextFormField).last;
    final passwordFieldTop = tester.getTopLeft(passwordField).dy;
    expect(
      passwordFieldTop,
      tester.getTopLeft(usernameField).dy + usernameFieldSize.height + 9,
    );
    final primaryButtonSize = tester.getSize(find.byType(FilledButton));
    expect(primaryButtonSize.height, MobileLayoutTokens.minimumTarget);
    expect(
      tester.getTopLeft(find.byType(FilledButton)).dy,
      passwordFieldTop + tester.getSize(passwordField).height + 21,
    );
    expect(primaryButtonSize.width, usernameFieldSize.width);
    expect(tester.getSize(find.byType(TextButton)).height, 34);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.loginUsernameHint), findsOneWidget);
    expect(find.text(l10n.loginPasswordHint), findsOneWidget);

    await tester.ensureVisible(find.byType(TextButton));
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(find.text('server-setup:1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1280, 800);
    final priorPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = priorPlatform);
    await tester.pumpAndSettle();
    expect(find.byType(BundledWallpaperPoster), findsNothing);
    expect(find.byType(WorkbenchPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板竖屏与横屏使用原型各自的登录布局', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final priorPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = priorPlatform);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1200);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: OmniNestTheme.from(AppThemePalette.dark),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    expect(tester.getSize(find.byType(TextFormField).first).height, 56);
    expect(
      tester
          .widget<Text>(find.text(l10n.loginMobileWelcomeHome))
          .style
          ?.fontSize,
      42,
    );

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    final headline = tester.widget<Text>(
      find.text(l10n.loginMobileWelcomeHome),
    );
    expect(headline.style?.fontSize, 44);
    expect(headline.textAlign, TextAlign.start);
    expect(find.byType(BundledWallpaperPoster), findsOneWidget);
    expect(find.byType(WorkbenchPanel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手机短横屏压缩登录卡并允许纵向滚动', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final priorPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = priorPlatform);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(915, 412);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: OmniNestTheme.from(AppThemePalette.dark),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    expect(tester.getSize(find.byType(TextFormField).first).height, 40);
    expect(
      tester
          .widget<Text>(find.text(l10n.loginMobileWelcomeHome))
          .style
          ?.fontSize,
      26,
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
