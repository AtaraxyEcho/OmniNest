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
import 'package:omninest/features/backdrop/presentation/app_backdrop_surface.dart';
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
  testWidgets('浅态四空间按壁纸明暗自适应护底：暗顶走极轻暗边，亮顶走极轻纸纱', (tester) async {
    for (final policy in const <AppBackdropPolicy>[
      AppBackdropPolicy.portalMobile,
      AppBackdropPolicy.ambientMedia,
      AppBackdropPolicy.focusReading,
      AppBackdropPolicy.utilitySurface,
    ]) {
      await _pumpShellBackdrop(
        tester,
        brightness: Brightness.light,
        policy: policy,
        tone: BackdropVisualTone.darkDefault,
      );

      expect(_surfaceOpacity(tester), 1.0);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('omninest.backdrop.surface')),
          matching: find.byType(ColorFiltered),
        ),
        findsNothing,
        reason: '不叠加降饱和滤镜，保持原图色泽',
      );
      final surface = tester.widget<AppBackdropSurface>(
        find.byType(AppBackdropSurface),
      );
      expect(surface.darkDimOnly, isTrue, reason: '浅色暗化滑块固定走纯黑压暗，不叠白雾');
      final darkTopGradient = _scrimGradient(tester);
      expect(darkTopGradient, isNotNull);
      expect(darkTopGradient!.colors.first.a, closeTo(0.18, 0.01));
      expect(darkTopGradient.colors[1].a, closeTo(0.06, 0.01));
      expect(darkTopGradient.colors.last.a, closeTo(0.22, 0.01));

      await _pumpShellBackdrop(
        tester,
        brightness: Brightness.light,
        policy: policy,
        tone: BackdropVisualTone.lightDefault,
      );
      final brightTopGradient = _scrimGradient(tester);
      expect(brightTopGradient, isNotNull);
      expect(brightTopGradient!.colors, const <Color>[
        BackdropStageColors.lightImmersiveStart,
        BackdropStageColors.lightImmersiveMid,
        BackdropStageColors.lightImmersiveEnd,
      ]);
      expect(brightTopGradient.colors.last.a, lessThanOrEqualTo(0.20));
    }
  });

  testWidgets('暗态四空间常规壁纸走极轻边缘压暗，高亮雪景壁纸温和补强护底', (tester) async {
    for (final policy in const <AppBackdropPolicy>[
      AppBackdropPolicy.portalMobile,
      AppBackdropPolicy.ambientMedia,
      AppBackdropPolicy.focusReading,
      AppBackdropPolicy.utilitySurface,
    ]) {
      await _pumpShellBackdrop(
        tester,
        brightness: Brightness.dark,
        policy: policy,
        tone: BackdropVisualTone.darkDefault,
      );

      expect(_surfaceOpacity(tester), 1.0);
      final gradient = _scrimGradient(tester);
      expect(gradient, isNotNull);
      expect(gradient!.colors.first.a, closeTo(0.14, 0.01));
      expect(gradient.colors[1].a, closeTo(0.06, 0.01));
      expect(gradient.colors.last.a, closeTo(0.22, 0.01));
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
    expect(brightScrim.colors[1].a, closeTo(0.22, 0.01));
    expect(brightScrim.colors.last.a, closeTo(0.38, 0.01));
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
}
