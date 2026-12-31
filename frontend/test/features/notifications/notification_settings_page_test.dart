import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/notifications/application/notification_preferences_controller.dart';
import 'package:omninest/features/notifications/application/notification_type_controller.dart';
import 'package:omninest/features/notifications/domain/notification_preferences.dart';
import 'package:omninest/features/notifications/domain/notification_type.dart';
import 'package:omninest/features/notifications/presentation/widgets/notification_quiet_hours_fields.dart';
import 'package:omninest/features/profile/presentation/pages/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';

/// 偏好控制器假体：记录保存入参，并可由测试从外部推送新值。
class _FakePreferencesNotifier extends NotificationPreferencesController {
  _FakePreferencesNotifier(this._value);

  NotificationPreferences _value;

  final List<NotificationPreferences> saved = <NotificationPreferences>[];
  Object? failure;

  @override
  Future<NotificationPreferences> build() async => _value;

  @override
  Future<void> save(NotificationPreferences preferences) async {
    saved.add(preferences);
    if (failure != null) {
      throw failure!;
    }
    state = AsyncData(preferences);
  }

  /// 模拟远端同步回写。
  void pushFromRemote(NotificationPreferences next) {
    _value = next;
    state = AsyncData(next);
  }
}

class _AuthedSessionNotifier extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(id: 'user-1', username: 'member', role: 'MEMBER'),
  );
}

void main() {
  const seedTypes = <NotificationTypeConfig>[
    NotificationTypeConfig(
      typeCode: 'TASK_COMPLETED',
      label: '任务完成',
      sortOrder: 1,
    ),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // toastification 是全局单例，残留 overlay 会让后续用例的条目不渲染。
    toastification.managers.clear();
  });

  Future<_FakePreferencesNotifier> pumpPage(
    WidgetTester tester,
    NotificationPreferences seed,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fake = _FakePreferencesNotifier(seed);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionProvider.overrideWith(_AuthedSessionNotifier.new),
          notificationPreferencesProvider.overrideWith(() => fake),
          notificationTypesProvider.overrideWith(
            (ref) => Future.value(seedTypes),
          ),
        ],
        child: MaterialApp(
          theme: OmniNestTheme.dark(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const MobileHostedRoute(
            child: Scaffold(
              body: ProfileMobileView(initialSection: 'notifications'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  /// 首行是总开关。
  bool masterValue(WidgetTester tester) =>
      tester.widget<MobileEnvSwitch>(find.byType(MobileEnvSwitch).first).value;

  testWidgets('远端推送会被采纳：页面不再冻结首帧偏好', (tester) async {
    final fake = await pumpPage(
      tester,
      const NotificationPreferences(enabled: false),
    );
    expect(masterValue(tester), isFalse);

    fake.pushFromRemote(const NotificationPreferences(enabled: true));
    await tester.pumpAndSettle();

    expect(masterValue(tester), isTrue);
  });

  testWidgets('总开关把新偏好交给控制器', (tester) async {
    final fake = await pumpPage(
      tester,
      const NotificationPreferences(enabled: false),
    );
    await tester.tap(find.byType(MobileEnvSwitch).first);
    await tester.pumpAndSettle();

    expect(fake.saved, hasLength(1));
    expect(fake.saved.single.enabled, isTrue);
    expect(masterValue(tester), isTrue, reason: '保存成功后的值要留在界面上');
  });

  testWidgets('保存失败给出反馈且不留下未处理异常', (tester) async {
    final fake = await pumpPage(
      tester,
      const NotificationPreferences(enabled: true),
    );
    fake.failure = Exception('网络不可用');

    await tester.tap(find.byType(MobileEnvSwitch).first);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('保存通知偏好失败，请重试'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(masterValue(tester), isTrue, reason: '失败回滚后开关不能被拧走');

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  /// 行内开关要按标题定位：分区里开关数量随类型条数变化，裸索引会错位。
  Finder switchOfRow(String title) {
    final row = find.ancestor(of: find.text(title), matching: find.byType(Row));
    return find.descendant(of: row, matching: find.byType(MobileEnvSwitch));
  }

  testWidgets('横幅开关写回服务端偏好', (tester) async {
    final fake = await pumpPage(tester, const NotificationPreferences());
    final switchFinder = switchOfRow('新通知前台提示');
    await tester.ensureVisible(switchFinder);
    await tester.pumpAndSettle();

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(fake.saved, hasLength(1));
    expect(fake.saved.single.foregroundBanner, isFalse);
  });

  testWidgets('邮件开关写回服务端偏好', (tester) async {
    final fake = await pumpPage(tester, const NotificationPreferences());
    final switchFinder = switchOfRow('邮件通知');
    await tester.ensureVisible(switchFinder);
    await tester.pumpAndSettle();

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(fake.saved, hasLength(1));
    expect(fake.saved.single.emailNotification, isTrue);
  });

  testWidgets('免打扰时段控件展示起止时间并可打开时间选择器', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: NotificationQuietHoursFields(
            start: '22:30',
            end: '07:15',
            enabled: true,
            onChanged: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('22:30'), findsOneWidget);
    expect(find.text('07:15'), findsOneWidget);

    await tester.tap(find.text('22:30'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
  });

  testWidgets('免打扰时段控件关闭时不可选时间', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: NotificationQuietHoursFields(
            start: '22:00',
            end: '07:00',
            enabled: false,
            onChanged: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('22:00'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing);
  });
}
