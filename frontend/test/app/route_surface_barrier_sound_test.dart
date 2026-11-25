import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_shell.dart';
import 'package:omninest/app/desktop/pages/desktop_settings_page.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/route/app_route_surface.dart';
import 'package:omninest/app/route/route_surface.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:omninest/features/notifications/application/notification_preferences_controller.dart';
import 'package:omninest/features/notifications/domain/notification_preferences.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/profile/domain/user_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop/desktop_test_harness.dart';

class _AdminSession extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'u-1',
      username: 'mira',
      displayName: 'Mira Han',
      role: 'SUPER_ADMIN',
      roles: const {'SUPER_ADMIN'},
      permissions: const {
        'system:config:read',
        'system:user:read',
        'system:user:manage',
        'task:admin',
        'photo:admin',
        'media:library:manage',
      },
    ),
  );
}

class _SeededNotificationPreferences extends NotificationPreferencesController {
  @override
  Future<NotificationPreferences> build() async =>
      const NotificationPreferences();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> alerts;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    alerts = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemSound.play' &&
              '${call.arguments}' == 'SystemSoundType.alert') {
            alerts.add('${call.arguments}');
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<GoRouter> pumpDesktopShellRouter(
    WidgetTester tester, {
    required String initialLocation,
    required List<GoRoute> shellRoutes,
    Size viewport = kDesktopViewport,
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        ShellRoute(
          pageBuilder:
              (context, state, child) => NoTransitionPage<void>(
                key: state.pageKey,
                child: DesktopWorkspaceShell(
                  path: state.uri.toString(),
                  child: child,
                ),
              ),
          routes: shellRoutes,
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(session: _AdminSession.new),
          notificationPreferencesProvider.overrideWith(
            _SeededNotificationPreferences.new,
          ),
          userSessionsProvider.overrideWith(
            (ref) async => const <UserSession>[],
          ),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => MediaQuery(
                data: MediaQueryData(size: viewport, devicePixelRatio: 1),
                child: DesktopShellHost(
                  router: router,
                  workspaceManagedByRouter: true,
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    expect(alerts, isEmpty);
    return router;
  }

  testWidgets('对照组：未包裹 routeSurface 的透明局部页面点空白仍会穿透到 ModalBarrier 响铃', (
    tester,
  ) async {
    await pumpDesktopShellRouter(
      tester,
      initialLocation: '/bare',
      shellRoutes: [
        GoRoute(
          path: '/bare',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: const Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(width: 80, height: 40, child: Text('bare')),
                ),
              ),
        ),
      ],
    );

    final bareBox = tester.getRect(find.text('bare'));
    await tester.tapAt(Offset(bareBox.right + 200, bareBox.bottom + 200));
    await tester.pump();

    expect(alerts, ['SystemSoundType.alert']);
  });

  testWidgets('routeSurface 对环境面（过渡落位后）与壳层自持路径均拦截空白命中', (tester) async {
    await pumpDesktopShellRouter(
      tester,
      initialLocation: '/env-under',
      shellRoutes: [
        GoRoute(
          path: '/env-under',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: routeSurface(
                  '/portal',
                  const Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 80,
                      height: 40,
                      child: Text('portal-box'),
                    ),
                  ),
                ),
              ),
        ),
        GoRoute(
          path: '/pushed-env',
          pageBuilder:
              (context, state) => MaterialPage<void>(
                key: state.pageKey,
                child: routeSurface(
                  '/profile',
                  const Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: 80,
                      height: 40,
                      child: Text('pushed-box'),
                    ),
                  ),
                ),
              ),
        ),
      ],
    );

    // 壳层自持路径（/portal 等跳过 AppRouteSurface 的路由）：空白区点击不响铃。
    final portalBox = tester.getRect(find.text('portal-box'));
    await tester.tapAt(Offset(portalBox.right + 240, portalBox.bottom + 240));
    await tester.pump();
    expect(alerts, isEmpty);

    // 推入环境可见路由并等动画完全落位（cover == 0），空白区点击依然不响铃。
    final router = GoRouter.of(tester.element(find.text('portal-box')));
    router.push<void>('/pushed-env');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RouteEnvironmentSurface), findsOneWidget);
    final pushedBox = tester.getRect(find.text('pushed-box'));
    await tester.tapAt(Offset(pushedBox.right + 240, pushedBox.bottom + 240));
    await tester.pump();
    expect(alerts, isEmpty);
  });

  testWidgets('DesktopShell + Settings(/profile) 点击页边距、双栏间隙与侧栏下方空白不响铃且可正常切换', (
    tester,
  ) async {
    await pumpDesktopShellRouter(
      tester,
      initialLocation: '/profile',
      shellRoutes: [
        GoRoute(
          path: '/profile',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: routeSurface('/profile', const DesktopSettingsPage()),
              ),
        ),
      ],
    );

    final pageRect = tester.getRect(find.byType(DesktopSettingsPage));
    final navRailRect = tester.getRect(
      find
          .descendant(
            of: find.byType(DesktopSettingsPage),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
    );
    expect(find.text('About OmniNest'), findsOneWidget);

    // 左右外边距（超出 1120 内容限宽）、两栏之间的 40px 间隙、左侧导航下方空白。
    await tester.tapAt(Offset(pageRect.left + 8, pageRect.center.dy));
    await tester.tapAt(Offset(pageRect.right - 8, pageRect.center.dy));
    await tester.tapAt(Offset(navRailRect.right + 20, navRailRect.top + 16));
    await tester.tapAt(Offset(navRailRect.center.dx, navRailRect.bottom + 120));
    await tester.pump();

    expect(alerts, isEmpty);

    // 确认页内交互与根部无全屏可点语义节点。
    await tester.tap(find.text('Appearance').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Dark'), findsOneWidget);
    expect(alerts, isEmpty);

    final settingsSemantics =
        tester
            .getSemantics(find.byType(DesktopSettingsPage))
            .getSemanticsData();
    expect(settingsSemantics.hasAction(SemanticsAction.tap), isFalse);
  });

  testWidgets('DesktopShell + Admin(/admin/:section) 点击空白与右缘均不响铃，且右缘可滚轮滚动', (
    tester,
  ) async {
    await pumpDesktopShellRouter(
      tester,
      initialLocation: '/admin/overview',
      viewport: const Size(1600, 720),
      shellRoutes: [
        GoRoute(
          path: '/admin/:section',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: routeSurface(
                  '/admin/:section',
                  AdminDashboardPage(
                    initialSectionSegment: state.pathParameters['section'],
                  ),
                ),
              ),
        ),
      ],
    );

    final adminRect = tester.getRect(find.byType(AdminDashboardPage));
    final configRect = tester.getRect(find.text('System Config').first);

    // 点击右缘留白、页头边缘及左侧分组竖轨下方空白区域。
    await tester.tapAt(Offset(adminRect.right - 8, adminRect.center.dy));
    await tester.tapAt(Offset(adminRect.left + 8, adminRect.top + 12));
    await tester.tapAt(Offset(configRect.center.dx, configRect.bottom + 80));
    await tester.pump();
    expect(alerts, isEmpty);

    // 右侧边距已并入 _AdminShellBody 滚动视图内边距：在最右缘使用鼠标滚轮也应带动正文滚动。
    final bodyScrollableFinder = find.descendant(
      of: find.byType(AdminDashboardPage),
      matching: find.byType(Scrollable),
    );
    final bodyScrollState = tester.state<ScrollableState>(
      bodyScrollableFinder.last,
    );
    expect(bodyScrollState.position.pixels, 0);
    expect(bodyScrollState.position.maxScrollExtent, greaterThan(0));

    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      mouse.hover(Offset(adminRect.right - 8, adminRect.center.dy)),
    );
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 180)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(bodyScrollState.position.pixels, greaterThan(0));
    expect(alerts, isEmpty);
  });

  testWidgets('未经过 routeSurface 独立挂载在 NoTransitionPage 中的设置页与管理台也不穿透响铃', (
    tester,
  ) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/standalone-settings',
      routes: [
        GoRoute(
          path: '/standalone-settings',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                // 用 transparency 材质仅提供 Material 祖先，不遮挡页面自身的命中测试穿透校验。
                child: const Material(
                  type: MaterialType.transparency,
                  child: DesktopSettingsPage(),
                ),
              ),
        ),
        GoRoute(
          path: '/standalone-admin',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: const DesktopShellScope(
                  hosted: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: AdminDashboardPage(),
                  ),
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(session: _AdminSession.new),
          notificationPreferencesProvider.overrideWith(
            _SeededNotificationPreferences.new,
          ),
          userSessionsProvider.overrideWith(
            (ref) async => const <UserSession>[],
          ),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          theme: DesktopTheme.resolve(isDark: true),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final settingsRect = tester.getRect(find.byType(DesktopSettingsPage));
    await tester.tapAt(Offset(settingsRect.left + 8, settingsRect.center.dy));
    await tester.tapAt(Offset(settingsRect.right - 8, settingsRect.center.dy));
    await tester.pump();
    expect(alerts, isEmpty);

    router.go('/standalone-admin');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final adminRect = tester.getRect(find.byType(AdminDashboardPage));
    await tester.tapAt(Offset(adminRect.right - 8, adminRect.center.dy));
    await tester.pump();
    expect(alerts, isEmpty);
  });

  testWidgets('DesktopPage 外边距与下方留白在非滚动宿主页下同样吸收命中', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/desktop-page',
      routes: [
        GoRoute(
          path: '/desktop-page',
          pageBuilder:
              (context, state) => NoTransitionPage<void>(
                key: state.pageKey,
                child: DesktopShellScope(
                  hosted: true,
                  child: routeSurface(
                    '/files',
                    const DesktopPage(
                      staggerChildren: false,
                      children: [SizedBox(height: 120, child: Text('card'))],
                    ),
                  ),
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: DesktopTheme.resolve(isDark: true),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
      ),
    );
    await tester.pump();

    final pageRect = tester.getRect(find.byType(DesktopPage));
    await tester.tapAt(Offset(pageRect.left + 8, pageRect.center.dy));
    await tester.tapAt(Offset(pageRect.right - 8, pageRect.bottom - 24));
    await tester.pump();

    expect(alerts, isEmpty);
  });
}
