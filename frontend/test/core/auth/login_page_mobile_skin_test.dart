import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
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
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
        GoRoute(
          path: '/portal',
          builder: (context, state) => const Scaffold(body: Text('portal')),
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
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.loginUsernameHint), findsOneWidget);
    expect(find.text(l10n.loginPasswordHint), findsOneWidget);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byType(BundledWallpaperPoster), findsNothing);
    expect(find.byType(WorkbenchPanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
