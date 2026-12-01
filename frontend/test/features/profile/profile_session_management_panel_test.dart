import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/features/profile/application/profile_controller.dart';
import 'package:omninest/features/profile/domain/user_session.dart';
import 'package:omninest/features/profile/presentation/pages/profile_page.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_two_factor_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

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
}

class _RecordingProfileCommands implements ProfileCommandService {
  final revokedIds = <String>[];

  @override
  Future<void> revokeSession(String sessionId) async {
    revokedIds.add(sessionId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  List<UserSession> seedSessions() {
    final now = DateTime.now();
    String iso(DateTime time) => time.toIso8601String();
    return [
      UserSession(
        id: 'session-current',
        clientPlatform: 'WEB',
        ipAddress: '192.168.1.50',
        issuedAt: iso(now.subtract(const Duration(hours: 2))),
        expiresAt: iso(now.add(const Duration(days: 29))),
        lastActiveAt: iso(now),
        createdAt: iso(now.subtract(const Duration(days: 1))),
        deviceName: 'Chrome · Windows',
        current: true,
      ),
      UserSession(
        id: 'session-other',
        clientPlatform: 'ANDROID',
        ipAddress: '10.0.0.8',
        issuedAt: iso(now.subtract(const Duration(days: 5))),
        expiresAt: iso(now.add(const Duration(days: 25))),
        lastActiveAt: iso(now.subtract(const Duration(hours: 8))),
        createdAt: iso(now.subtract(const Duration(days: 5))),
        deviceName: 'Pixel 8',
      ),
    ];
  }

  Future<ProviderContainer> pumpSecurity(
    WidgetTester tester, {
    required Size surface,
    _RecordingProfileCommands? commands,
  }) async {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(_AuthedSession.new),
        userSessionsProvider.overrideWith((ref) async => seedSessions()),
        profileTwoFactorStatusProvider.overrideWith(
          (ref) async =>
              const TwoFactorStatusData(enabled: false, required: false),
        ),
        if (commands != null)
          profileCommandServiceProvider.overrideWithValue(commands),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: OmniNestTheme.light(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const MobileHostedRoute(
            child: Scaffold(
              body: ProfileMobileView(initialSection: 'security'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('移动会话列表保留当前设备标识且仅其他设备可下线', (tester) async {
    await pumpSecurity(tester, surface: const Size(390, 844));

    expect(find.text('Chrome · Windows'), findsOneWidget);
    expect(find.text('Pixel 8'), findsOneWidget);
    expect(find.text('当前设备'), findsOneWidget);
    expect(find.text('下线'), findsOneWidget);
    expect(find.text('设备 / 浏览器'), findsNothing, reason: '移动端不再渲染桌面表头');
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板宽度下列卡流仍可撤销指定会话', (tester) async {
    final commands = _RecordingProfileCommands();
    await pumpSecurity(
      tester,
      surface: const Size(700, 900),
      commands: commands,
    );

    await tester.ensureVisible(find.text('下线'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下线'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('下线').last);
    await tester.pumpAndSettle();

    expect(commands.revokedIds, ['session-other']);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
