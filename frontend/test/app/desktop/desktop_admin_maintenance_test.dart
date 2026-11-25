import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/data/admin_operations_api.dart';
import 'package:omninest/features/admin/domain/admin_console_summary.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/domain/admin_paging.dart';
import 'package:omninest/features/admin/presentation/pages/admin_operations_pages.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_common_widgets.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_list_components.dart';

import 'desktop_test_harness.dart';

class _MockAdminOperationsApi extends Mock implements AdminOperationsApi {}

class _AdminSession extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'u-1',
      username: 'mira',
      role: 'SUPER_ADMIN',
      permissions: const {
        'system:config:read',
        'system:user:read',
        'system:user:manage',
        'photo:admin',
        'media:library:manage',
      },
    ),
  );
}

class _SummaryController extends AdminConsoleController {
  @override
  Future<AdminConsoleSummary> build() async => const AdminConsoleSummary(
    users: AdminUserStats(total: 4, active: 4, disabled: 0, roleCounts: {}),
    roles: [],
    configs: AdminConfigStats(
      total: 0,
      hot: 0,
      nextTask: 0,
      restartRequired: 0,
    ),
    tasks: AdminTaskStats(
      total: 12,
      queued: 2,
      running: 3,
      completed: 5,
      failed: 1,
      cancelled: 0,
      dlq: 2,
    ),
    storage: AdminStorageStats(
      fileCount: 0,
      folderCount: 0,
      objectCount: 0,
      usedBytes: 0,
      externalAccountCount: 0,
    ),
    health: [],
  );
}

const _unavailablePage = AdminPage<AdminUnavailableMedia>(
  items: [
    AdminUnavailableMedia(
      videoItemId: 'video-1',
      fileNodeId: 'file-1',
      librarySourceId: 'source-1',
      title: 'Missing movie',
      availabilityStatus: 'MISSING',
      missingConfirmations: 3,
    ),
  ],
  page: 0,
  size: 20,
  totalElements: 1,
  totalPages: 1,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GoRouter> pumpMaintenance(
    WidgetTester tester, {
    AdminOperationsApi? api,
    Size viewport = const Size(1600, 1200),
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: '/admin/maintenance',
      routes: [
        GoRoute(
          path: '/admin/maintenance',
          builder:
              (context, state) => DesktopShellScope(
                hosted: true,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: DesktopToastScope(child: AdminMaintenancePage()),
                ),
              ),
        ),
        GoRoute(
          path: '/admin/tasks',
          builder:
              (context, state) => const Scaffold(body: Text('tasks-target')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(session: _AdminSession.new),
          adminConsoleControllerProvider.overrideWith(_SummaryController.new),
          adminUnavailableMediaProvider.overrideWith(
            (ref, query) async => _unavailablePage,
          ),
          if (api != null) adminOperationsApiProvider.overrideWithValue(api),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: DesktopTheme.resolve(isDark: true),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('桌面维护页显示真实状态指标、动作行与不可用源表格', (tester) async {
    await pumpMaintenance(tester);

    final metrics = tester.widgetList<AdminMetricCard>(
      find.byType(AdminMetricCard),
    );
    expect(metrics.map((card) => card.value), ['1', '3', '3']);
    expect(find.text('Missing movie'), findsOneWidget);
    expect(find.text('source-1'), findsOneWidget);
    expect(find.byType(AdminDataTable), findsOneWidget);
    expect(find.text('Site-wide share audit'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄桌面窗口下动作行改为纵向且不产生 flex 异常', (tester) async {
    await pumpMaintenance(tester, viewport: const Size(700, 1200));

    expect(find.text('Import dataset'), findsNWidgets(2));
    expect(find.text('Rescan motion photos'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('地理库重载经桌面确认弹窗执行并显示结果', (tester) async {
    final api = _MockAdminOperationsApi();
    when(() => api.reloadGeoIndex()).thenAnswer((_) async => 'v2026-11');
    await pumpMaintenance(tester, api: api);

    final action = find.text('Reload index').last;
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(find.byType(DesktopDialog), findsOneWidget);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    verify(() => api.reloadGeoIndex()).called(1);
    expect(find.text('Reloaded dataset: v2026-11'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('维护任务提示可深链到运行中任务', (tester) async {
    final api = _MockAdminOperationsApi();
    when(() => api.reanalyzeMotionPhotos()).thenAnswer((_) async => 'task-1');
    final router = await pumpMaintenance(tester, api: api);

    final action = find.text('Rescan motion photos').last;
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    verify(() => api.reanalyzeMotionPhotos()).called(1);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AdminMaintenancePage)),
      listen: false,
    );
    final toast = container.read(desktopToastProvider).single;
    expect(toast.actionLabel, 'View task');
    toast.onAction!();
    await tester.pumpAndSettle();

    expect(
      router.routerDelegate.currentConfiguration.uri.toString(),
      '/admin/tasks?filter=running',
    );
    expect(find.text('tasks-target'), findsOneWidget);
  });
}
