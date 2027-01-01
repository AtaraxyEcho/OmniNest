// 移动端四空间壁纸清晰可见、轻护底与三档作用域守卫：
// - 全站作用域下 Home / Library / Reader / Files 明暗两态均保持 100% 清晰可见；
// - 仅保留极轻边缘护底，不再叠加 70%~91% 浓重白雾或黑幕，且暗化滑块固定走纯黑压暗；
// - 切换为「仅首页」时仅门户生效，音乐/媒体库/阅读/文件平滑退场至纯色环境底。
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/backdrop_scrim_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_scene_controller.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_tone_sampler.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop_policy.dart';
import 'package:omninest/features/backdrop/presentation/app_backdrop_host.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _owner = 'route:/library';

AppBackdropState _wallpaper() {
  final asset = AppBackdropAsset(
    id: 'server-wallpaper',
    path: 'https://example.com/wallpaper.jpg',
    title: 'OmniNest',
    mediaType: AppBackdropMediaType.image,
    sourceType: AppBackdropSourceType.server,
    fileSize: 0,
    modifiedAt: DateTime(2026),
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
  return AppBackdropState(
    backdrops: <AppBackdropAsset>[asset],
    settings: AppBackdropSettings(
      enabled: true,
      selectedBackdropId: asset.id,
      blurAmount: 0,
    ),
  );
}

class _StubBackdropController extends AppBackdropController {
  _StubBackdropController(this._state);

  final AppBackdropState _state;

  @override
  Future<AppBackdropState> build() async => _state;

  @override
  Future<void> ensureFreshServerUrls({bool force = false}) async {}
}

Future<ProviderContainer> _pumpShellBackdrop(
  WidgetTester tester, {
  required Brightness brightness,
  required AppBackdropPolicy policy,
  String owner = _owner,
  DesktopBackdropScope scope = DesktopBackdropScope.everywhere,
  BackdropVisualTone tone = BackdropVisualTone.darkDefault,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'desktop.backdrop.scope': scope.name,
  });
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final container = ProviderContainer(
    overrides: [
      appBackdropControllerProvider.overrideWith(
        () => _StubBackdropController(_wallpaper()),
      ),
      appBackdropToneProvider.overrideWith((ref) async => tone),
    ],
  );
  addTearDown(container.dispose);

  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  try {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme:
              brightness == Brightness.light
                  ? OmniNestTheme.light()
                  : OmniNestTheme.dark(),
          home: AppBackdropHost(child: const SizedBox.shrink()),
        ),
      ),
    );
    await container.read(desktopBackdropScopeProvider.notifier).select(scope);
    container
        .read(appBackdropSceneControllerProvider.notifier)
        .request(owner, policy);
    await tester.pumpAndSettle();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
  return container;
}

double _surfaceOpacity(WidgetTester tester) {
  final opacity = tester.widget<AnimatedOpacity>(
    find.descendant(
      of: find.byKey(const ValueKey<String>('omninest.backdrop.surface')),
      matching: find.byType(AnimatedOpacity),
    ),
  );
  return opacity.opacity;
}

Color? _stageFill(WidgetTester tester) {
  final match = find.descendant(
    of: find.byKey(const ValueKey<String>('omninest.backdrop.default')),
    matching: find.byType(ColoredBox),
  );
  if (match.evaluate().isEmpty) {
    return null;
  }
  return tester.widget<ColoredBox>(match.first).color;
}

Object? _scrimPaint(WidgetTester tester) {
  final scoped = find.byKey(
    const ValueKey<String>('omninest.backdrop.environment-scrim'),
  );
  if (scoped.evaluate().isEmpty) {
    return null;
  }
  for (final type in <Type>[DecoratedBox, ColoredBox]) {
    final match = find.descendant(
      of: scoped,
      matching: find.byWidgetPredicate((widget) => widget.runtimeType == type),
    );
    if (match.evaluate().isNotEmpty) {
      return tester.widget(match.first);
    }
  }
  return null;
}

LinearGradient? _scrimGradient(WidgetTester tester) {
  final paint = _scrimPaint(tester);
  if (paint is! DecoratedBox) {
    return null;
  }
  return (paint.decoration as BoxDecoration).gradient as LinearGradient?;
}

void main() {
  testWidgets('浅态四空间按原型梯度柔化：首页沉浸保留全显，媒体/阅读/文件逐级叠纸色洗层', (tester) async {
    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.light,
      policy: AppBackdropPolicy.portalMobile,
      tone: BackdropVisualTone.darkDefault,
    );
    expect(_surfaceOpacity(tester), 1.0);
    final homeDarkTop = _scrimGradient(tester);
    expect(homeDarkTop, isNotNull);
    expect(homeDarkTop!.colors.first.a, closeTo(0.22, 0.01));
    expect(homeDarkTop.colors[1].a, closeTo(0.10, 0.01));
    expect(homeDarkTop.colors.last.a, closeTo(0.36, 0.01));

    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.light,
      policy: AppBackdropPolicy.portalMobile,
      tone: BackdropVisualTone.lightDefault,
    );
    final homeBrightTop = _scrimGradient(tester);
    expect(homeBrightTop, isNotNull);
    expect(homeBrightTop!.colors.first.a, closeTo(0.25, 0.01));
    expect(homeBrightTop.colors.last.a, closeTo(0.70, 0.01));

    final expectedOpacities = <AppBackdropPolicy, double>{
      AppBackdropPolicy.ambientMedia: 0.34,
      AppBackdropPolicy.focusReading: 0.20,
      AppBackdropPolicy.utilitySurface: 0.12,
    };
    for (final entry in expectedOpacities.entries) {
      await _pumpShellBackdrop(
        tester,
        brightness: Brightness.light,
        policy: entry.key,
        tone: BackdropVisualTone.darkDefault,
      );
      expect(_surfaceOpacity(tester), closeTo(entry.value, 0.01));
      final wash = _scrimGradient(tester);
      expect(wash, isNotNull);
      expect(
        wash!.colors.first.toARGB32() & 0x00FFFFFF,
        BackdropStageColors.lightPaperWash.toARGB32() & 0x00FFFFFF,
      );
    }
  });

  testWidgets('暗态四空间按原型档位逐级压暗与降不透明度，高亮壁纸在沉浸档补强顶部护底', (tester) async {
    final expectedDark = <AppBackdropPolicy, (double, double)>{
      AppBackdropPolicy.portalMobile: (1.0, 0.08),
      AppBackdropPolicy.ambientMedia: (0.48, 0.28),
      AppBackdropPolicy.focusReading: (0.28, 0.74),
      AppBackdropPolicy.utilitySurface: (0.14, 0.86),
    };
    for (final entry in expectedDark.entries) {
      await _pumpShellBackdrop(
        tester,
        brightness: Brightness.dark,
        policy: entry.key,
        tone: BackdropVisualTone.darkDefault,
      );

      expect(_surfaceOpacity(tester), closeTo(entry.value.$1, 0.01));
      final gradient = _scrimGradient(tester);
      expect(gradient, isNotNull);
      expect(gradient!.colors.first.a, closeTo(entry.value.$2, 0.01));
      expect(_stageFill(tester), MobileEnvPalette.dark.stageSolid);
    }

    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.dark,
      policy: AppBackdropPolicy.portalMobile,
      tone: BackdropVisualTone.lightDefault,
    );
    final brightScrim = _scrimGradient(tester);
    expect(brightScrim, isNotNull);
    expect(brightScrim!.colors.first.a, closeTo(0.34, 0.01));
    expect(brightScrim.colors[1].a, closeTo(0.36, 0.01));
    expect(brightScrim.colors.last.a, closeTo(0.88, 0.01));
  });

  testWidgets('作用域「仅首页」仅放行门户，阻断音乐与媒体库/阅读/文件', (tester) async {
    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.dark,
      policy: AppBackdropPolicy.portalMobile,
      owner: 'route:/portal',
      scope: DesktopBackdropScope.homeOnly,
    );
    expect(_surfaceOpacity(tester), 1.0);

    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.dark,
      policy: AppBackdropPolicy.musicDeck,
      owner: 'route:/music',
      scope: DesktopBackdropScope.homeOnly,
    );
    expect(_surfaceOpacity(tester), 0.0);

    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.dark,
      policy: AppBackdropPolicy.ambientMedia,
      owner: 'route:/library',
      scope: DesktopBackdropScope.homeOnly,
    );
    expect(_surfaceOpacity(tester), 0.0);
  });

  testWidgets('浅态照片调色矩阵的对比度平移列采用 0-255 像素刻度', (tester) async {
    await _pumpShellBackdrop(
      tester,
      brightness: Brightness.light,
      policy: AppBackdropPolicy.ambientMedia,
      tone: BackdropVisualTone.darkDefault,
    );
    final filtered = tester.widget<ColorFiltered>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('omninest.backdrop.surface')),
        matching: find.byType(ColorFiltered),
      ),
    );
    const saturate = 0.88;
    const contrast = 0.98;
    const brightness = 1.04;
    const gain = brightness * contrast;
    const offset = brightness * 0.5 * (1 - contrast) * 255.0;
    final expected = ColorFilter.matrix(<double>[
      gain * (0.213 + 0.787 * saturate),
      gain * (0.715 - 0.715 * saturate),
      gain * (0.072 - 0.072 * saturate),
      0,
      offset,
      gain * (0.213 - 0.213 * saturate),
      gain * (0.715 + 0.285 * saturate),
      gain * (0.072 - 0.072 * saturate),
      0,
      offset,
      gain * (0.213 - 0.213 * saturate),
      gain * (0.715 - 0.715 * saturate),
      gain * (0.072 + 0.928 * saturate),
      0,
      offset,
      0,
      0,
      0,
      1,
      0,
    ]);
    expect(filtered.colorFilter, equals(expected));
  });
}
