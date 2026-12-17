import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_floating_glass_chrome.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

void main() {
  Widget wrap({
    required MobileEnvPalette palette,
    required Widget child,
    bool highContrast = false,
    bool lowPerf = false,
  }) {
    Widget body = Scaffold(body: Center(child: child));
    if (lowPerf) {
      body = LowPerfScope(enabled: true, child: body);
    }
    if (highContrast) {
      body = MediaQuery(
        data: const MediaQueryData(highContrast: true),
        child: body,
      );
    }
    return MaterialApp(
      theme: ThemeData(brightness: palette.brightness).withEnvPalette(palette),
      home: body,
    );
  }

  testWidgets('深色光学液态玻璃采用单层背景滤镜与外侧挖空投影', (tester) async {
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.dark,
        child: const SizedBox(
          width: 320,
          height: 60,
          child: MobileFloatingGlassChrome(
            borderRadius: 999,
            child: Center(child: Text('Dock')),
          ),
        ),
      ),
    );

    expect(find.byType(BackdropFilter), findsOneWidget);
    final fill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (fill.decoration as BoxDecoration).color,
      MobileOpticalGlassTokens.dark.dockBody,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MobileGlassOuterShadowPainter,
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(ClipRRect),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is MobileGlassOuterShadowPainter,
        ),
      ),
      findsNothing,
      reason: '外阴影必须位于 ClipRRect 之外且在 BackdropFilter 之后，绝不污染折射采样',
    );
    final outerShadowFinder = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is MobileGlassOuterShadowPainter,
    );
    final chromeBoundaryWrappingShadow = find.descendant(
      of: find.byType(MobileFloatingGlassChrome),
      matching: find.ancestor(
        of: outerShadowFinder,
        matching: find.byType(RepaintBoundary),
      ),
    );
    expect(
      chromeBoundaryWrappingShadow,
      findsNothing,
      reason: 'RepaintBoundary 只能包裹 ClipRRect，不得包住外阴影画笔，避免溢出阴影被硬裁成四角暗三角',
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MobileGlassInnerShadowPainter,
      ),
      findsOneWidget,
    );
    // 浅色坞体抬升态须切到更亮的内倒角（样例 `.optical-glass.is-dragging`）。
    expect(
      MobileOpticalGlassTokens.light.dockLiftedInner,
      isNot(equals(MobileOpticalGlassTokens.light.dockInner)),
    );
    expect(
      MobileOpticalGlassTokens.light.dockLiftedInner[4].offset,
      const Offset(0, 8),
    );
  });

  testWidgets('浅色迷你条采用极淡本体与单层背景滤镜', (tester) async {
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.light,
        child: const SizedBox(
          width: 320,
          height: 60,
          child: MobileFloatingGlassChrome(
            borderRadius: 999,
            miniPlayer: true,
            child: Center(child: Text('Mini')),
          ),
        ),
      ),
    );

    expect(find.byType(BackdropFilter), findsOneWidget);
    final fill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (fill.decoration as BoxDecoration).color,
      MobileOpticalGlassTokens.light.miniBody,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MobileGlassInnerShadowPainter,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MobileGlassOuterShadowPainter,
      ),
      findsOneWidget,
    );
  });

  testWidgets('solid 模式、系统高对比度与低性能模式均去模糊回落清晰实底', (tester) async {
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.dark,
        child: const SizedBox(
          width: 320,
          height: 60,
          child: MobileFloatingGlassChrome(
            borderRadius: 24,
            solid: true,
            child: Center(child: Text('Solid')),
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    final solidFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (solidFill.decoration as BoxDecoration).color,
      MobileChromeTokens.surface(
        brightness: Brightness.dark,
        miniPlayer: false,
      ),
    );

    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.light,
        highContrast: true,
        child: const SizedBox(
          width: 320,
          height: 60,
          child: MobileFloatingGlassChrome(
            borderRadius: 999,
            child: Center(child: Text('HighContrast')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    final hcFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (hcFill.decoration as BoxDecoration).color,
      MobileGlassTokens.light.solidFill,
    );

    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.dark,
        lowPerf: true,
        child: const SizedBox(
          width: 320,
          height: 60,
          child: MobileFloatingGlassChrome(
            borderRadius: 999,
            child: Center(child: Text('LowPerf')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    final lpFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (lpFill.decoration as BoxDecoration).color,
      MobileGlassTokens.dark.solidFill,
    );
  });

  test('MobileResponsiveLayout 严格对齐原型 useLayout.ts 四档横竖屏列数', () {
    final phonePort = ResponsiveBreakpoints.layoutSpecFor(const Size(390, 844));
    expect(phonePort.tablet, isFalse);
    expect(phonePort.landscape, isFalse);
    expect(phonePort.gridColumns, 3);
    expect(phonePort.recentCount, 3);

    final phoneLand = ResponsiveBreakpoints.layoutSpecFor(const Size(844, 390));
    expect(phoneLand.tablet, isFalse);
    expect(phoneLand.landscape, isTrue);
    expect(phoneLand.gridColumns, 5);
    expect(phoneLand.recentCount, 4);

    final tabletPort = ResponsiveBreakpoints.layoutSpecFor(
      const Size(820, 1180),
    );
    expect(tabletPort.tablet, isTrue);
    expect(tabletPort.landscape, isFalse);
    expect(tabletPort.gridColumns, 5);
    expect(tabletPort.recentCount, 5);

    final tabletLand = ResponsiveBreakpoints.layoutSpecFor(
      const Size(1280, 800),
    );
    expect(tabletLand.tablet, isTrue);
    expect(tabletLand.landscape, isTrue);
    expect(tabletLand.gridColumns, 8);
    expect(tabletLand.recentCount, 6);
  });
}
