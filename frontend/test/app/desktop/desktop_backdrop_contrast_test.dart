import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_backdrop_contrast.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/theme/backdrop_scrim_colors.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('亮壁纸与浅色前景派生深色 veil 并提升对比度', () {
    final sample =
        DesktopBackdropLuminanceSample.fromRgba(
          _solid(Colors.white),
          width: 4,
          height: 4,
        )!;
    final style = DesktopBackdropContrastStyle.resolve(
      foreground: Colors.white,
      secondaryForeground: const Color(0xFF85877E),
      sample: sample,
    );

    expect(style.polarity, DesktopBackdropForegroundPolarity.light);
    expect(style.veil, DesktopPalette.veilDark);
    expect(style.contrastBoost, greaterThan(1));
    expect(style.bottom.a, greaterThan(BackdropScrimColors.contentBottom.a));
  });

  test('暗壁纸与浅色前景保留基础内容遮罩而不继续压暗', () {
    final sample =
        DesktopBackdropLuminanceSample.fromRgba(
          _solid(Colors.black),
          width: 4,
          height: 4,
        )!;
    final style = DesktopBackdropContrastStyle.resolve(
      foreground: Colors.white,
      secondaryForeground: const Color(0xFF85877E),
      sample: sample,
    );

    expect(style.contrastBoost, 1);
    expect(
      style.bottom.a,
      closeTo(BackdropScrimColors.contentBottom.a, 0.0001),
    );
  });

  test('暗壁纸与深色前景切换浅色极性并提升对比度', () {
    final sample =
        DesktopBackdropLuminanceSample.fromRgba(
          _solid(Colors.black),
          width: 4,
          height: 4,
        )!;
    final style = DesktopBackdropContrastStyle.resolve(
      foreground: const Color(0xFF272B23),
      secondaryForeground: const Color(0xFF6A6F61),
      sample: sample,
    );

    expect(style.polarity, DesktopBackdropForegroundPolarity.dark);
    expect(style.veil, DesktopPalette.veilLight);
    expect(style.contrastBoost, greaterThan(1));
  });

  test('亮壁纸与深色前景不增加遮罩强度', () {
    final sample =
        DesktopBackdropLuminanceSample.fromRgba(
          _solid(Colors.white),
          width: 4,
          height: 4,
        )!;
    final style = DesktopBackdropContrastStyle.resolve(
      foreground: const Color(0xFF272B23),
      secondaryForeground: const Color(0xFF6A6F61),
      sample: sample,
    );

    expect(style.polarity, DesktopBackdropForegroundPolarity.dark);
    expect(style.contrastBoost, 1);
  });

  test('像素采样拒绝缺失缓冲区', () {
    expect(
      DesktopBackdropLuminanceSample.fromRgba(
        Uint8List(12),
        width: 4,
        height: 4,
      ),
      isNull,
    );
  });

  test('桌面自适应对比度默认开启并恢复用户关闭值', () async {
    SharedPreferences.setMockInitialValues({});
    final defaults = ProviderContainer();
    addTearDown(defaults.dispose);
    expect(defaults.read(desktopBackdropAdaptiveContrastProvider), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(defaults.read(desktopBackdropAdaptiveContrastProvider), isTrue);

    SharedPreferences.setMockInitialValues({
      'desktop.backdrop.adaptiveContrast': false,
    });
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    expect(restored.read(desktopBackdropAdaptiveContrastProvider), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(restored.read(desktopBackdropAdaptiveContrastProvider), isFalse);
  });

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
  });

  test('深色场景下带局部高亮的壁纸受封顶保护不过度压暗', () {
    final sample =
        DesktopBackdropLuminanceSample.fromRgba(
          _mixedSample(
            highlight: Colors.white,
            base: const Color(0xFF101612),
            highlightPixels: 3,
            totalPixels: 20,
          ),
          width: 5,
          height: 4,
        )!;
    final style = DesktopBackdropContrastStyle.resolve(
      foreground: DesktopPalette.textDark,
      secondaryForeground: DesktopPalette.text3Dark,
      sample: sample,
    );

    expect(style.polarity, DesktopBackdropForegroundPolarity.light);
    expect(style.bottom.a, greaterThan(BackdropScrimColors.contentBottom.a));
    expect(style.contrastBoost, lessThanOrEqualTo(2.2));
    expect(style.top.a, lessThanOrEqualTo(0.48));
    expect(style.mid.a, lessThanOrEqualTo(0.24));
    expect(style.bottom.a, lessThanOrEqualTo(0.56));
  });
}

Uint8List _mixedSample({
  required Color highlight,
  required Color base,
  required int highlightPixels,
  required int totalPixels,
}) {
  final bytes = Uint8List(totalPixels * 4);
  for (var i = 0; i < totalPixels; i++) {
    final color = i < highlightPixels ? highlight : base;
    final offset = i * 4;
    bytes[offset] = (color.r * 255).round();
    bytes[offset + 1] = (color.g * 255).round();
    bytes[offset + 2] = (color.b * 255).round();
    bytes[offset + 3] = 255;
  }
  return bytes;
}

Uint8List _solid(Color color) {
  final bytes = Uint8List(4 * 4 * 4);
  final red = (color.r * 255).round();
  final green = (color.g * 255).round();
  final blue = (color.b * 255).round();
  for (var offset = 0; offset < bytes.length; offset += 4) {
    bytes[offset] = red;
    bytes[offset + 1] = green;
    bytes[offset + 2] = blue;
    bytes[offset + 3] = 255;
  }
  return bytes;
}
