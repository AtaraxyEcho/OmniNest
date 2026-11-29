import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/desktop/desktop_shell.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/desktop/desktop_test_harness.dart';
import '../support/golden_fonts.dart';

class _GoldenAppearanceController extends AppearanceController {
  _GoldenAppearanceController(this.mode);

  final ThemeMode mode;

  @override
  ThemeMode build() => mode;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    await loadGoldenFonts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return Directory.systemTemp.path;
        });
  });
  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('桌面统一壳视觉基线 ${brightness.name}', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final router = GoRouter(
        initialLocation: '/portal',
        routes: [
          GoRoute(
            path: '/portal',
            builder:
                (context, state) => const Scaffold(body: Text('route:/portal')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...desktopSeedOverrides(),
            appearanceControllerProvider.overrideWith(
              () => _GoldenAppearanceController(
                brightness == Brightness.light
                    ? ThemeMode.light
                    : ThemeMode.dark,
              ),
            ),
          ],
          child: RepaintBoundary(
            key: const ValueKey<String>('desktop-shell-golden'),
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme:
                  brightness == Brightness.light
                      ? OmniNestTheme.light()
                      : OmniNestTheme.dark(),
              routerConfig: router,
              localizationsDelegates: kOmniNestLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('en'),
              builder:
                  (context, child) => DesktopShellHost(
                    router: router,
                    child: child ?? const SizedBox.shrink(),
                  ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pump(const Duration(milliseconds: 320));

      await expectLater(
        find.byKey(const ValueKey<String>('desktop-shell-golden')),
        matchesGoldenFile('goldens/desktop_shell_${brightness.name}.png'),
      );
    });
  }
}
