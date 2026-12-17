import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('背景默认值仅桌面提升暗化，移动端保持冻结', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(usesDesktopBackdropDefaults, isTrue);
    expect(AppBackdropSettings.desktopDefaults.dimAmount, 0.35);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(usesDesktopBackdropDefaults, isFalse);
    expect(const AppBackdropSettings().dimAmount, 0.08);
  });

  test('dim 与壁纸作用域使用真默认并保留已保存作用域', () async {
    expect(const AppBackdropSettings().dimAmount, 0.08);
    expect(AppBackdropSettings.desktopDefaults.dimAmount, 0.35);

    SharedPreferences.setMockInitialValues({});
    final defaults = ProviderContainer();
    addTearDown(defaults.dispose);
    expect(
      defaults.read(desktopBackdropScopeProvider),
      DesktopBackdropScope.everywhere,
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      defaults.read(desktopBackdropScopeProvider),
      DesktopBackdropScope.everywhere,
    );

    SharedPreferences.setMockInitialValues({
      'desktop.backdrop.scope': DesktopBackdropScope.homeMusic.name,
    });
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    expect(
      restored.read(desktopBackdropScopeProvider),
      DesktopBackdropScope.everywhere,
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      restored.read(desktopBackdropScopeProvider),
      DesktopBackdropScope.homeMusic,
    );

    SharedPreferences.setMockInitialValues({
      'desktop.backdrop.scope': DesktopBackdropScope.homeOnly.name,
    });
    final homeOnly = ProviderContainer();
    addTearDown(homeOnly.dispose);
    expect(
      homeOnly.read(desktopBackdropScopeProvider),
      DesktopBackdropScope.everywhere,
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      homeOnly.read(desktopBackdropScopeProvider),
      DesktopBackdropScope.homeOnly,
    );
  });
}
