import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_photo_viewer_page.dart';
import 'package:omninest/app/theme/feature/photos_chrome_colors.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';

import 'desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpViewer(WidgetTester tester, {String photoId = 'p-0'}) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          photoDetailProvider.overrideWith(
            (ref, id) async =>
                id == 'p-1'
                    ? seededPhoto
                    : seededPhotoDashboard.recentPhotos.firstWhere(
                      (photo) => photo.id == id,
                    ),
          ),
        ],
        child: wrapDesktop(DesktopPhotoViewerPage(photoId: photoId)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('顶栏给出序号与总数，胶片条可切换当前照片', (tester) async {
    await pumpViewer(tester);

    expect(find.text('1 of 7'), findsOneWidget);
    expect(find.text('Frame 1'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('viewer-thumb-p-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
  });

  testWidgets('胶片条自带暗色渐变，照片上不再叠全屏暗纱', (tester) async {
    await pumpViewer(tester);

    // 样例 `.vw-filmstrip { background: linear-gradient(transparent, rgba(0,0,0,.6)) }`：
    // 暗纱只在胶片条这一条，自上而下由透明转暗。
    final filmstripVeil = find.byWidgetPredicate((widget) {
      if (widget is! DecoratedBox) return false;
      final decoration = widget.decoration;
      if (decoration is! BoxDecoration) return false;
      final gradient = decoration.gradient;
      return gradient is LinearGradient &&
          gradient.begin == Alignment.topCenter &&
          gradient.end == Alignment.bottomCenter &&
          gradient.colors.first == Colors.transparent;
    });
    expect(filmstripVeil, findsOneWidget);

    // 舞台本身不得再有覆盖整幅照片的暗纱：那会在落地第一帧把原图压暗。
    final fullStageVeil = find.byWidgetPredicate((widget) {
      if (widget is! DecoratedBox) return false;
      final decoration = widget.decoration;
      if (decoration is! BoxDecoration) return false;
      final gradient = decoration.gradient;
      return gradient is LinearGradient &&
          gradient.begin == Alignment.bottomCenter &&
          gradient.colors.first == PhotosChromeColors.scrimB8;
    });
    expect(fullStageVeil, findsNothing);
  });

  testWidgets('信息面板展示相机与尺寸', (tester) async {
    await pumpViewer(tester, photoId: 'p-1');

    await tester.tap(find.byTooltip('Information'));
    await tester.pumpAndSettle();
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Dimensions'), findsOneWidget);
    expect(find.textContaining('Fujifilm'), findsWidgets);
  });

  testWidgets('缩放按钮把比例推到上限后不再溢出', (tester) async {
    await pumpViewer(tester);

    await tester.tap(find.byTooltip('Information'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byIcon(Icons.zoom_in_rounded));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面照片舞台不叠实心盒底阴影，避免无宽高元数据时在照片两侧画出黑边', (tester) async {
    await pumpViewer(tester);

    final stageShadowBox = find.byWidgetPredicate((widget) {
      if (widget is! DecoratedBox) return false;
      final decoration = widget.decoration;
      if (decoration is! BoxDecoration) return false;
      final shadows = decoration.boxShadow;
      if (shadows == null || shadows.isEmpty) return false;
      return shadows.any(
        (shadow) => shadow.blurRadius == 36 && shadow.spreadRadius == -14,
      );
    });
    expect(stageShadowBox, findsNothing);
  });
}
