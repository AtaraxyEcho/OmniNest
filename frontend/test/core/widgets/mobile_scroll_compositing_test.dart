import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

void main() {
  Widget wrap({
    required Widget child,
    MobileEnvPalette palette = MobileEnvPalette.light,
    bool solidSurface = false,
    bool activeWallpaper = false,
    bool hosted = false,
  }) {
    Widget body = BackdropVisualScope(
      data:
          activeWallpaper
              ? const BackdropVisualData(active: true)
              : BackdropVisualData.inactive,
      child: child,
    );
    if (hosted) {
      body = MobileShellScope(hosted: true, child: body);
    }
    body = LowPerfScope(
      enabled: false,
      solidSurface: solidSurface,
      child: body,
    );
    return MaterialApp(
      theme: ThemeData(brightness: palette.brightness).withEnvPalette(palette),
      themeAnimationDuration: Duration.zero,
      home: Scaffold(body: body),
    );
  }

  testWidgets('MobilePageSurface 托管玻璃态将模糊背板隔离在 RepaintBoundary 兄弟层', (
    tester,
  ) async {
    const contentKey = ValueKey<String>('surface-content');
    await tester.pumpWidget(
      wrap(
        hosted: true,
        activeWallpaper: true,
        child: const MobilePageSurface(child: SizedBox.expand(key: contentKey)),
      ),
    );

    expect(find.byType(BackdropFilter), findsOneWidget);
    // 滚动前景不得位于 BackdropFilter 内部，否则每帧滚动都会把全屏模糊层标脏。
    expect(
      find.descendant(
        of: find.byType(BackdropFilter),
        matching: find.byKey(contentKey),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.byType(BackdropFilter),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });

  testWidgets('MobileContentTopFade 仅在无壁纸纯色舞台跳过 ShaderMask，壁纸与浅色空气画布保留羽化', (
    tester,
  ) async {
    // 1. Solid + 无壁纸：纯色舞台，跳过 ShaderMask。
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.light,
        solidSurface: true,
        activeWallpaper: false,
        child: const MobileContentTopFade(child: SizedBox.expand()),
      ),
    );
    expect(find.byType(ShaderMask), findsNothing);

    // 2. Dark Glass + 无壁纸：深色纯舞台，跳过 ShaderMask。
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.dark,
        solidSurface: false,
        activeWallpaper: false,
        child: const MobileContentTopFade(child: SizedBox.expand()),
      ),
    );
    expect(find.byType(ShaderMask), findsNothing);

    // 3. Solid + 有壁纸：壁纸仍透出，必须保留 ShaderMask 防止顶部压出实色带。
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.light,
        solidSurface: true,
        activeWallpaper: true,
        child: const MobileContentTopFade(child: SizedBox.expand()),
      ),
    );
    expect(find.byType(ShaderMask), findsOneWidget);

    // 4. Light Glass + 无壁纸：底层为浅色空气感径向渐变画布，保留 ShaderMask 避免色差断层。
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.light,
        solidSurface: false,
        activeWallpaper: false,
        child: const MobileContentTopFade(child: SizedBox.expand()),
      ),
    );
    expect(find.byType(ShaderMask), findsOneWidget);

    // 5. Glass + 有壁纸：保留 ShaderMask。
    await tester.pumpWidget(
      wrap(
        palette: MobileEnvPalette.dark,
        solidSurface: false,
        activeWallpaper: true,
        child: const MobileContentTopFade(child: SizedBox.expand()),
      ),
    );
    expect(find.byType(ShaderMask), findsOneWidget);
  });
}
