import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/appearance/application/font_scale_controller.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/pages/desktop_settings_page.dart';
import 'package:omninest/core/window/desktop_close_action.dart';
import 'package:omninest/core/window/desktop_close_behavior_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/desktop/desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<ProviderContainer> pumpAppearance(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer.test(overrides: desktopSeedOverrides());
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: wrapDesktop(
          const DesktopSettingsPage(initialSection: 'appearance'),
          viewport: const Size(900, 780),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
    return container;
  }

  testWidgets('新版桌面设置承接主题、语言与字号偏好', (tester) async {
    final container = await pumpAppearance(tester);

    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);
    expect(find.text('Language & text'), findsOneWidget);

    await tester.tap(find.text('Light'));
    await tester.pump();
    expect(container.read(appearanceControllerProvider), ThemeMode.light);

    await tester.ensureVisible(find.text('Comfortable'));
    await tester.pumpAndSettle();
    final comfortable = find.ancestor(
      of: find.text('Comfortable'),
      matching: find.byType(DesktopSeg<int>),
    );
    tester.widget<DesktopSeg<int>>(comfortable).onChanged(110);
    await tester.pump();
    expect(
      container.read(fontScaleControllerProvider),
      FontScalePreset.scale110,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑桌面窗口可经新版导航切换安全设置', (tester) async {
    await pumpAppearance(tester);

    await tester.tap(find.text('Security & sessions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Current Password'), findsOneWidget);
    expect(find.text('New Password'), findsOneWidget);
    expect(find.text('Active Sessions'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面外观设置保留关闭窗口行为并写回偏好', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final container = await pumpAppearance(tester);

    expect(find.text('Window close behavior'), findsOneWidget);
    await tester.ensureVisible(find.text('Minimize to tray'));
    await tester.tap(find.text('Minimize to tray'));
    await tester.pumpAndSettle();

    expect(
      container.read(desktopCloseBehaviorProvider).asData?.value,
      DesktopCloseAction.minimizeToTray,
    );
    await tester.tap(find.text('Exit directly'));
    await tester.pumpAndSettle();
    expect(
      container.read(desktopCloseBehaviorProvider).asData?.value,
      DesktopCloseAction.exitApp,
    );
    expect(tester.takeException(), isNull);
  });
}
