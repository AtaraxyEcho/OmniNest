import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/domain/admin_console_summary.dart';
import 'package:omninest/features/admin/domain/admin_section.dart';
import 'package:omninest/features/admin/presentation/widgets/admin_shell.dart';

const _contentKey = ValueKey<String>('admin-shell-test-content');
const _railKey = ValueKey<String>('admin-tablet-navigation');

class _AdminSession extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'admin-1',
      username: 'admin',
      role: 'ADMIN',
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

class _AdminSummary extends AdminConsoleController {
  @override
  Future<AdminConsoleSummary> build() async => AdminConsoleSummary(
    users: AdminUserStats(
      total: 2,
      active: 2,
      disabled: 0,
      roleCounts: const {},
    ),
    roles: const [],
    configs: AdminConfigStats(
      total: 0,
      hot: 0,
      nextTask: 0,
      restartRequired: 0,
    ),
    tasks: AdminTaskStats(
      total: 0,
      queued: 0,
      running: 0,
      completed: 0,
      failed: 0,
      cancelled: 0,
      dlq: 0,
    ),
    storage: AdminStorageStats(
      fileCount: 10,
      folderCount: 1,
      objectCount: 11,
      usedBytes: 1024,
      externalAccountCount: 0,
    ),
    health: const [],
  );
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required double width,
  bool light = false,
  double textScale = 1,
  EdgeInsets padding = EdgeInsets.zero,
  ValueChanged<AdminSection>? onSectionChanged,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(
    top: padding.top,
    bottom: padding.bottom,
    left: padding.left,
    right: padding.right,
  );
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(_AdminSession.new),
        adminConsoleControllerProvider.overrideWith(_AdminSummary.new),
      ],
      child: MaterialApp(
        theme: light ? OmniNestTheme.light() : OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
        home: AdminShell(
          section: AdminSection.overview,
          onSectionChanged: onSectionChanged ?? (_) {},
          child: const SizedBox(
            key: _contentKey,
            height: 120,
            child: Text('Admin content'),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [360.0, 600.0, 800.0, 900.0, 1280.0]) {
    testWidgets('管理外壳在 $width 宽度无溢出且保留内容区', (tester) async {
      await _pumpShell(tester, width: width);

      expect(find.byKey(_contentKey), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (width < 600) {
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byKey(_railKey), findsNothing);
      } else if (width < 1024) {
        expect(find.byKey(_railKey), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(AdminSidebar), findsNothing);
      } else {
        expect(find.byType(AdminSidebar), findsOneWidget);
        expect(find.byKey(_railKey), findsNothing);
      }
    });
  }

  testWidgets('平板六分组触控轨按权限展示并派发分区切换', (tester) async {
    AdminSection? selected;
    await _pumpShell(
      tester,
      width: 800,
      onSectionChanged: (section) => selected = section,
    );
    final l10n = AppLocalizations.of(tester.element(find.byKey(_railKey)));

    for (final label in [
      l10n.adminGroupOverview,
      l10n.adminGroupIdentity,
      l10n.adminGroupLibrary,
      l10n.adminGroupOperations,
      l10n.adminGroupConfiguration,
      l10n.adminGroupStorage,
    ]) {
      expect(
        find.descendant(of: find.byKey(_railKey), matching: find.text(label)),
        findsOneWidget,
      );
    }
    final identity = find.byKey(
      const ValueKey<String>('admin-tablet-group-identity'),
    );
    expect(tester.getSize(identity).height, greaterThanOrEqualTo(48));
    await tester.tap(identity);
    expect(selected, AdminSection.users);
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板分区面板具备模态语义并保留六组入口', (tester) async {
    await _pumpShell(tester, width: 800);
    final context = tester.element(
      find.byKey(const ValueKey<String>('admin-tablet-top-bar')),
    );
    final l10n = AppLocalizations.of(context);

    await tester.tap(find.byTooltip(l10n.adminOpenMenu));
    await tester.pumpAndSettle();

    final semantics = find.byType(MobileSheetSemantics);
    expect(semantics, findsOneWidget);
    for (final label in [
      l10n.adminGroupOverview,
      l10n.adminGroupIdentity,
      l10n.adminGroupLibrary,
      l10n.adminGroupOperations,
      l10n.adminGroupConfiguration,
      l10n.adminGroupStorage,
    ]) {
      expect(
        find.descendant(of: semantics, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('浅色平板在安全区与放大字号下无溢出', (tester) async {
    await _pumpShell(
      tester,
      width: 600,
      light: true,
      textScale: 1.3,
      padding: const EdgeInsets.only(top: 24, bottom: 20),
    );

    expect(find.byKey(_railKey), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(_contentKey)).dy,
      greaterThanOrEqualTo(80),
    );
    expect(tester.takeException(), isNull);
  });
}
