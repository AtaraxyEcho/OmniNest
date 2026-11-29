import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/appearance/application/font_scale_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/features/profile/presentation/pages/profile_page.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('移动外观分区切换字体档位并写回共享偏好', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = ProviderContainer.test(
      overrides: [
        authSessionProvider.overrideWith(_AuthedSession.new),
        appEnvironmentProvider.overrideWithValue(
          const AppEnvironment(
            apiBaseUrl: 'http://localhost:8080',
            wsBaseUrl: 'ws://localhost:8080',
          ),
        ),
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
              body: ProfileMobileView(initialSection: 'appearance'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('字号'), findsOneWidget);
    expect(find.text('跟随系统'), findsWidgets);
    await tester.ensureVisible(find.text('舒适'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('舒适'));
    await tester.pumpAndSettle();

    expect(
      container.read(fontScaleControllerProvider),
      FontScalePreset.comfortable,
    );
    expect(tester.takeException(), isNull);
  });
}
