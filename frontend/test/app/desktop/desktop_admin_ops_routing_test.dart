import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/admin/application/admin_operations_controller.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/domain/admin_ops_view.dart';
import 'package:omninest/features/admin/domain/admin_paging.dart';
import 'package:omninest/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:omninest/features/admin/presentation/pages/admin_operations_pages.dart';
import 'package:omninest/features/admin/presentation/pages/admin_operations_system_logs.dart';

import 'desktop_test_harness.dart';

/// 运维区所有页签可见所需的全量权限；缺一项都会让页签被过滤掉。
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

class _ConfigOnlySession extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'u-2',
      username: 'operator',
      role: 'OPERATOR',
      permissions: const {'system:config:read'},
    ),
  );
}

AdminPage<T> _emptyPage<T>() => AdminPage<T>(
  items: const [],
  page: 0,
  size: 10,
  totalElements: 0,
  totalPages: 1,
);

const _sharePage = AdminPage<AdminFileShareLink>(
  items: [
    AdminFileShareLink(
      id: 'share-1',
      ownerUserId: 'user-1',
      ownerUsername: 'owner',
      resourceType: 'FOLDER',
      resourceId: 'node-1',
      resourceName: 'Shared folder',
      status: 'ACTIVE',
      accessCount: 2,
    ),
  ],
  page: 0,
  size: 20,
  totalElements: 1,
  totalPages: 1,
);

/// 运维区各页只关心「渲染哪一页」，数据全部给空页，避免测试触网。
List<Override> _opsOverrides({AdminPage<AdminFileShareLink>? sharePage}) => [
  adminTaskPageProvider.overrideWith(
    (ref, query) async => _emptyPage<AdminTaskRecord>(),
  ),
  adminDlqProvider.overrideWith((ref) async => const <AdminDlqTask>[]),
  adminLogPageProvider.overrideWith(
    (ref, query) async => _emptyPage<AdminAuditLog>(),
  ),
  adminAuditActionsProvider.overrideWith((ref) async => const <String>[]),
  adminLoginAuditPageProvider.overrideWith(
    (ref, query) async => _emptyPage<AdminLoginAuditItem>(),
  ),
  adminSystemLogPageProvider.overrideWith(
    (ref, query) async => const AdminSystemLogPage(
      items: [],
      page: 0,
      size: 10,
      totalElements: 0,
      totalPages: 1,
      levelCounts: {},
      sources: [],
    ),
  ),
  adminSessionPageProvider.overrideWith(
    (ref, query) async => _emptyPage<AdminSessionItem>(),
  ),
  adminShareLinksProvider.overrideWith(
    (ref, query) async => sharePage ?? _emptyPage<AdminFileShareLink>(),
  ),
  adminUnavailableMediaProvider.overrideWith(
    (ref, query) async => _emptyPage<AdminUnavailableMedia>(),
  ),
];

/// 还原真实路由结构：`/admin/:section` 是唯一管理台路由，查询参数由页面自解。
GoRouter _router({String initialLocation = '/admin/tasks'}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/admin/:section',
      builder:
          (context, state) => DesktopShellScope(
            hosted: true,
            child: AdminDashboardPage(
              initialSectionSegment: state.pathParameters['section'],
            ),
          ),
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GoRouter> pumpOps(
    WidgetTester tester, {
    String initialLocation = '/admin/tasks',
    AuthSessionNotifier Function()? session,
    AdminPage<AdminFileShareLink>? sharePage,
  }) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _router(initialLocation: initialLocation);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(session: session ?? _AdminSession.new),
          ..._opsOverrides(sharePage: sharePage),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          debugShowCheckedModeBanner: false,
          theme: DesktopTheme.resolve(isDark: true),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          // 真实运行里工作区壳提供 Material；这里补一层，让搜索框等
          // Material 依赖组件不因缺祖先而报错。
          builder:
              (context, child) => Material(
                color: const Color(0xFF141210),
                child: child ?? const SizedBox.shrink(),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    return router;
  }

  String locationOf(GoRouter router) =>
      router.routerDelegate.currentConfiguration.uri.toString();

  /// 一级分段（4 段）用侧栏分区名，限定在 `DesktopSeg<AdminOpsSegment>`
  /// 里定位；卡片内的二级分段（Task List / Dead Letter Queue）另算。
  Finder primarySegment(String label) => find.descendant(
    of: find.byType(DesktopSeg<AdminOpsSegment>),
    matching: find.text(label),
  );

  /// 任务卡/日志卡内的二级分段：按文案前缀定位，审计与登录段带条数后缀。
  Finder innerSegment(String labelPrefix) => find.descendant(
    of: find.byType(DesktopSeg<int>),
    matching: find.textContaining(labelPrefix),
  );

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('一级只有 4 段，死信与系统日志由二级分段承载', (tester) async {
    final router = await pumpOps(tester);

    expect(locationOf(router), '/admin/tasks');
    expect(find.byType(AdminTasksPage), findsOneWidget);
    for (final label in const [
      'Background Tasks',
      'Log Center',
      'Session Management',
      'Maintenance',
    ]) {
      expect(primarySegment(label), findsOneWidget, reason: label);
    }

    // 死信不再是独立一级页签，而是任务卡内的第二段。
    await tap(tester, innerSegment('Dead Letter Queue'));
    expect(locationOf(router), '/admin/tasks?filter=dlq');
    expect(find.byType(AdminTasksPage), findsOneWidget);

    await tap(tester, primarySegment('Log Center'));
    expect(locationOf(router), '/admin/logs?view=audit');
    expect(find.byType(AdminLogsPage), findsOneWidget);

    // 分享审计收进日志卡第三段，系统日志为第四段。
    await tap(tester, innerSegment('Site-wide share audit'));
    expect(locationOf(router), '/admin/logs?view=shares');
    expect(find.byType(AdminLogsPage), findsOneWidget);
    expect(find.byType(AdminSystemLogsPage), findsNothing);

    await tap(tester, innerSegment('System logs'));
    expect(locationOf(router), '/admin/logs?view=system');
    expect(find.byType(AdminLogsPage), findsOneWidget);
    expect(find.byType(AdminSystemLogsPage), findsOneWidget);

    await tap(tester, primarySegment('Session Management'));
    expect(locationOf(router), '/admin/sessions');
    expect(find.byType(AdminSessionsPage), findsOneWidget);

    await tap(tester, primarySegment('Maintenance'));
    expect(locationOf(router), '/admin/maintenance');
    expect(find.byType(AdminMaintenancePage), findsOneWidget);

    await tap(tester, primarySegment('Background Tasks'));
    expect(locationOf(router), '/admin/tasks');
    expect(find.byType(AdminTasksPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('深链 ?view=system 落在日志卡的系统日志段', (tester) async {
    final router = await pumpOps(
      tester,
      initialLocation: '/admin/logs?view=system',
    );

    expect(locationOf(router), '/admin/logs?view=system');
    expect(find.byType(AdminLogsPage), findsOneWidget);
    expect(find.byType(AdminSystemLogsPage), findsOneWidget);
  });

  testWidgets('旧 ?tab=system 深链仍兼容', (tester) async {
    await pumpOps(tester, initialLocation: '/admin/logs?tab=system');

    expect(find.byType(AdminSystemLogsPage), findsOneWidget);
  });

  testWidgets('分享审计深链精确落到日志卡第三段', (tester) async {
    await pumpOps(
      tester,
      initialLocation: '/admin/logs?view=shares',
      sharePage: _sharePage,
    );

    expect(find.byType(AdminLogsPage), findsOneWidget);
    expect(find.byType(AdminSystemLogsPage), findsNothing);
    expect(find.text('Shared folder'), findsOneWidget);
    expect(find.text('owner'), findsOneWidget);
    final seg = tester.widget<DesktopSeg<int>>(find.byType(DesktopSeg<int>));
    expect(seg.value, 2);
    expect(seg.options, contains(2));
  });

  testWidgets('无分享管理权限时不渲染分享段或分享面板', (tester) async {
    await pumpOps(
      tester,
      initialLocation: '/admin/logs?view=shares',
      session: _ConfigOnlySession.new,
    );

    final seg = tester.widget<DesktopSeg<int>>(find.byType(DesktopSeg<int>));
    expect(seg.value, 0);
    expect(seg.options, isNot(contains(2)));
    expect(find.text('Site-wide share audit'), findsNothing);
  });

  testWidgets('同一分区只改查询参数也能切换二级分段', (tester) async {
    final router = await pumpOps(
      tester,
      initialLocation: '/admin/logs?view=signin',
    );
    expect(find.byType(AdminLogsPage), findsOneWidget);
    expect(find.byType(AdminSystemLogsPage), findsNothing);

    router.go('/admin/logs?view=system');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(locationOf(router), '/admin/logs?view=system');
    expect(find.byType(AdminSystemLogsPage), findsOneWidget);
  });

  testWidgets('旧 /admin/dlq 段落到任务卡的死信段', (tester) async {
    final router = await pumpOps(tester, initialLocation: '/admin/dlq');

    expect(locationOf(router), '/admin/dlq');
    expect(find.byType(AdminTasksPage), findsOneWidget);
    final seg = tester.widget<DesktopSeg<int>>(find.byType(DesktopSeg<int>));
    expect(seg.value, 1);
  });
}
