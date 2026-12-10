import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/server/server_config.dart';
import 'package:omninest/core/server/server_config_controller.dart';
import 'package:omninest/core/server/server_config_store_base.dart';
import 'package:omninest/features/profile/presentation/pages/profile_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AuthedSession extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'u1',
      username: 'alex',
      displayName: 'Alex',
      email: 'alex@example.test',
      role: 'MEMBER',
    ),
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );

  @override
  Future<void> clearSession() async {
    state = const AsyncData(AuthSessionState.unauthenticated());
  }
}

Future<GoRouter> _openProfile(
  WidgetTester tester, {
  required MemoryServerConfigStore store,
  AppEnvironment? preset,
}) async {
  final router = GoRouter(
    initialLocation: '/profile?section=server',
    routes: [
      GoRoute(
        path: '/profile',
        builder:
            (context, state) => MobileHostedRoute(
              child: ProfileMobileView(
                initialSection: state.uri.queryParameters['section'],
              ),
            ),
      ),
      GoRoute(
        path: '/server-setup',
        builder: (_, _) => const Scaffold(key: Key('server-setup-marker')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        serverConfigStoreProvider.overrideWithValue(store),
        presetAppEnvironmentProvider.overrideWithValue(preset),
        authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
        authSessionProvider.overrideWith(_AuthedSession.new),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('移动服务器分区展示自定义地址与更换入口', (tester) async {
    final store = MemoryServerConfigStore();
    await store.write(ServerConfig.tryParse('https://custom.example.com')!);
    await _openProfile(tester, store: store, preset: null);
    await tester.scrollUntilVisible(
      find.text('更换服务器'),
      200,
      scrollable:
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
    );
    await tester.pumpAndSettle();

    expect(find.text('https://custom.example.com/api/v1'), findsOneWidget);
    expect(find.text('更换服务器'), findsOneWidget);
  });

  testWidgets('移动服务器分区仅预置时展示预置地址', (tester) async {
    await _openProfile(
      tester,
      store: MemoryServerConfigStore(),
      preset: const AppEnvironment(
        apiBaseUrl: 'https://preset.example.com/api/v1',
        wsBaseUrl: 'wss://preset.example.com/ws',
      ),
    );
    await tester.scrollUntilVisible(
      find.text('https://preset.example.com/api/v1'),
      200,
      scrollable:
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
    );
    await tester.pumpAndSettle();

    expect(find.text('https://preset.example.com/api/v1'), findsOneWidget);
  });

  testWidgets('确认更改后清除配置并进入引导页', (tester) async {
    final store = MemoryServerConfigStore();
    await store.write(ServerConfig.tryParse('https://custom.example.com')!);
    final router = await _openProfile(tester, store: store, preset: null);
    await tester.scrollUntilVisible(
      find.text('更换服务器'),
      200,
      scrollable:
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('更换服务器'));
    await tester.pumpAndSettle();
    expect(find.text('更改服务器？'), findsOneWidget);

    await tester.tap(find.text('退出并更改'));
    await tester.pumpAndSettle();

    expect(await store.read(), isNull);
    expect(find.byKey(const Key('server-setup-marker')), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/server-setup');
  });

  testWidgets('取消更改不触碰配置', (tester) async {
    final store = MemoryServerConfigStore();
    final config = ServerConfig.tryParse('https://custom.example.com')!;
    await store.write(config);
    final router = await _openProfile(tester, store: store, preset: null);
    await tester.scrollUntilVisible(
      find.text('更换服务器'),
      200,
      scrollable:
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('更换服务器'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect((await store.read())?.apiBaseUrl, config.apiBaseUrl);
    expect(find.byKey(const Key('server-setup-marker')), findsNothing);
    expect(router.routeInformationProvider.value.uri.path, '/profile');
  });
}
