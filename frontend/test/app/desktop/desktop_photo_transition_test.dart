import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_photo_transition.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';

import 'desktop_test_harness.dart';

PhotoItem _photo(String id, {int? width = 1600, int? height = 1000}) {
  return PhotoItem(
    id: id,
    fileNodeId: 'node-$id',
    title: 'Photo $id',
    format: 'jpg',
    fileSize: 1024,
    metadataStatus: 'READY',
    favorite: false,
    createdAt: DateTime(2026, 1, 1),
    width: width,
    height: height,
    coverUrl: 'https://example.invalid/photos/$id.jpg',
  );
}

Widget _wrapScoped(Widget child) {
  return ProviderScope(
    overrides: desktopSeedOverrides(),
    child: wrapDesktop(child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    DesktopPhotoTransitionRegistry.instance.reset();
  });

  tearDown(() {
    DesktopPhotoTransitionRegistry.instance.reset();
  });

  testWidgets('有源卡片锚点时，进场从卡片矩形放大展开，完成后交还舞台图片', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 320),
    );
    addTearDown(controller.dispose);

    final photo = _photo('p-1');
    var hiddenInStage = false;

    await tester.pumpWidget(
      _wrapScoped(
        Stack(
          children: [
            Positioned(
              left: 120,
              top: 180,
              width: 240,
              height: 150,
              child: DesktopPhotoAnchor(
                photo: photo,
                borderRadius: 10,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fill(
              child: DesktopPhotoViewerTransition(
                initialPhotoId: 'p-1',
                animation: controller,
                child: Builder(
                  builder: (context) {
                    hiddenInStage =
                        DesktopPhotoTransitionFlightScope.shouldHideStageImage(
                          context,
                        );
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );

    controller.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    final flightFinder = find.byKey(
      const ValueKey<String>('desktop-photo-flight-card'),
    );
    expect(flightFinder, findsOneWidget);
    expect(hiddenInStage, isTrue);

    final startRect = tester.getRect(flightFinder);
    expect(startRect.left, closeTo(120, 40));
    expect(startRect.width, greaterThanOrEqualTo(240));

    await tester.pump(const Duration(milliseconds: 140));
    final midRect = tester.getRect(flightFinder);
    expect(midRect.width, greaterThan(startRect.width));
    expect(midRect.height, greaterThan(startRect.height));

    await tester.pumpAndSettle();
    expect(flightFinder, findsNothing);
    expect(hiddenInStage, isFalse);
  });

  testWidgets('飞行期间查看器子树零逐帧重建，背景与控件通过动画引用驱动', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 520),
    );
    addTearDown(controller.dispose);

    final photo = _photo('p-1');
    var viewerBuildCount = 0;

    await tester.pumpWidget(
      _wrapScoped(
        Stack(
          children: [
            Positioned(
              left: 120,
              top: 180,
              width: 240,
              height: 150,
              child: DesktopPhotoAnchor(
                photo: photo,
                borderRadius: 10,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fill(
              child: DesktopPhotoViewerTransition(
                initialPhotoId: 'p-1',
                animation: controller,
                child: Builder(
                  builder: (context) {
                    viewerBuildCount++;
                    DesktopPhotoTransitionFlightScope.backdropOpacityOf(
                      context,
                    );
                    DesktopPhotoTransitionFlightScope.chromeOpacityOf(context);
                    DesktopPhotoTransitionFlightScope.isInFlightOf(context);
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );

    controller.forward();
    await tester.pump();
    final buildsAfterStart = viewerBuildCount;

    // 连续推进 10 帧飞行过程，查看器子树不得因动画进度而逐帧重建。
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(viewerBuildCount, equals(buildsAfterStart));

    await tester.pumpAndSettle();
    expect(viewerBuildCount, equals(buildsAfterStart + 1));
  });

  testWidgets('查看器翻页后退出时，按当前照片缩回对应卡片位置', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 320),
      value: 1,
    );
    addTearDown(controller.dispose);

    final owner = Object();
    final photo1 = _photo('p-1');
    final photo2 = _photo('p-2');

    await tester.pumpWidget(
      _wrapScoped(
        Stack(
          children: [
            Positioned(
              left: 80,
              top: 160,
              width: 220,
              height: 140,
              child: DesktopPhotoAnchor(
                photo: photo1,
                borderRadius: 10,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: 980,
              top: 420,
              width: 220,
              height: 140,
              child: DesktopPhotoAnchor(
                photo: photo2,
                borderRadius: 10,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fill(
              child: DesktopPhotoViewerTransition(
                initialPhotoId: 'p-1',
                animation: controller,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    // 模拟在查看器内翻到 p-2 后关闭。
    DesktopPhotoTransitionRegistry.instance.updateViewerStage(
      owner,
      DesktopPhotoViewerStageSnapshot(
        photoId: 'p-2',
        coverUrl: photo2.coverUrl,
        aspectRatio: 1.6,
        infoOpen: false,
        canFlyBack: true,
      ),
    );

    controller.reverse();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    final flightFinder = find.byKey(
      const ValueKey<String>('desktop-photo-flight-card'),
    );
    expect(flightFinder, findsOneWidget);
    final nearEndRect = tester.getRect(flightFinder);
    // 应朝右侧 p-2（left=980）收束，而非左侧 p-1（left=80）。
    expect(nearEndRect.center.dx, greaterThan(800));
    expect(nearEndRect.width, lessThan(400));

    await tester.pumpAndSettle();
    DesktopPhotoTransitionRegistry.instance.clearViewerStage(owner);
  });

  testWidgets('元数据缺尺寸时用卡片已解码位图的比例，落点与舞台同框', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 320),
    );
    addTearDown(controller.dispose);

    // 样例 Photos.tsx 用 naturalWidth/naturalHeight 而不是数据里的比例：
    // 卡片上已解码的位图是 4:3，卡片本身裁成 240×150，落点必须按 4:3 算。
    // createTestImage 需要真实异步，必须走 runAsync。
    final bitmap =
        (await tester.runAsync(
          () => createTestImage(width: 400, height: 300),
        ))!;
    final photo = _photo('p-3', width: null, height: null);
    double? landing;
    double? unrelatedLanding;
    int? sharedDecodeWidth;
    await tester.pumpWidget(
      _wrapScoped(
        Stack(
          children: [
            Positioned(
              left: 120,
              top: 180,
              width: 240,
              height: 150,
              child: DesktopPhotoAnchor(
                photo: photo,
                borderRadius: 10,
                child: RawImage(image: bitmap, fit: BoxFit.cover),
              ),
            ),
            Positioned.fill(
              child: DesktopPhotoViewerTransition(
                initialPhotoId: 'p-3',
                animation: controller,
                child: Builder(
                  builder: (context) {
                    landing = DesktopPhotoTransitionFlightScope.landingAspectOf(
                      context,
                      'p-3',
                    );
                    unrelatedLanding =
                        DesktopPhotoTransitionFlightScope.landingAspectOf(
                          context,
                          'p-1',
                        );
                    sharedDecodeWidth =
                        DesktopPhotoTransitionFlightScope.stageCacheWidthFor(
                          context,
                          'p-3',
                        );
                    return const SizedBox.expand();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );

    controller.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(
      find.byKey(const ValueKey<String>('desktop-photo-flight-card')),
      findsOneWidget,
    );
    expect(landing, closeTo(400 / 300, 0.001));
    expect(unrelatedLanding, isNull);
    // 飞行图与舞台共用同一解码宽度，落地命中同一份 ImageCache 位图。
    expect(sharedDecodeWidth, isNotNull);
    expect(sharedDecodeWidth, greaterThanOrEqualTo(256));

    await tester.pump(const Duration(milliseconds: 400));
    // 飞完仍保留同一比例：舞台据此定框，高清图就绪后只换像素不换几何。
    expect(landing, closeTo(400 / 300, 0.001));
  });

  testWidgets('位图与元数据都拿不到比例时不做共享元素飞行，退回居中淡入', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 320),
    );
    addTearDown(controller.dispose);

    final photo = _photo('p-4', width: null, height: null);
    // 只剩卡片矩形可估比例，落点与舞台 contain 框注定对不上：宁可不飞。
    await tester.pumpWidget(
      _wrapScoped(
        Stack(
          children: [
            Positioned(
              left: 120,
              top: 180,
              width: 240,
              height: 150,
              child: DesktopPhotoAnchor(
                photo: photo,
                borderRadius: 10,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fill(
              child: DesktopPhotoViewerTransition(
                initialPhotoId: 'p-4',
                animation: controller,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );

    controller.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(
      find.byKey(const ValueKey<String>('desktop-photo-flight-card')),
      findsNothing,
    );
    expect(
      DesktopPhotoTransitionFlightScope.landingAspectOf(
        tester.element(find.byType(DesktopPhotoViewerTransition)),
        'p-4',
      ),
      isNull,
    );
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('无锚点或查看器处于放大状态时回退为居中缩放淡入淡出', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 320),
    );
    addTearDown(controller.dispose);

    var hiddenInStage = true;
    await tester.pumpWidget(
      _wrapScoped(
        DesktopPhotoViewerTransition(
          initialPhotoId: 'missing-photo',
          animation: controller,
          child: Builder(
            builder: (context) {
              hiddenInStage =
                  DesktopPhotoTransitionFlightScope.shouldHideStageImage(
                    context,
                  );
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );

    controller.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const ValueKey<String>('desktop-photo-flight-card')),
      findsNothing,
    );
    expect(hiddenInStage, isFalse);
    expect(find.byType(Transform), findsWidgets);

    await tester.pumpAndSettle();
  });

  test('飞行落点矩形与 PhotoViewerStageLayout + resolvePhotoDisplayRect 零像素误差对齐', () {
    const viewport = Size(1440, 900);
    for (final testCase in const [
      (
        aspect: 1600 / 1000,
        naturalW: 1600,
        naturalH: 1000,
        hasFilmstrip: true,
        infoOpen: false,
      ),
      (
        aspect: 1000 / 1600,
        naturalW: 1000,
        naturalH: 1600,
        hasFilmstrip: false,
        infoOpen: false,
      ),
      (
        aspect: 200 / 150,
        naturalW: 200,
        naturalH: 150,
        hasFilmstrip: true,
        infoOpen: false,
      ),
      (
        aspect: 1600 / 1000,
        naturalW: 1600,
        naturalH: 1000,
        hasFilmstrip: true,
        infoOpen: true,
      ),
    ]) {
      final flightTarget =
          DesktopPhotoTransitionRegistry.computeViewerTargetRect(
            viewport,
            aspectRatio: testCase.aspect,
            infoOpen: testCase.infoOpen,
            hasFilmstrip: testCase.hasFilmstrip,
            naturalWidth: testCase.naturalW,
            naturalHeight: testCase.naturalH,
            devicePixelRatio: 1.5,
          );
      final stageLayout = PhotoViewerStageLayout.resolve(
        viewportSize: viewport,
        safePadding: EdgeInsets.zero,
        isDesktop: true,
        isTablet: false,
        chromeVisible: true,
        hasFilmstrip: testCase.hasFilmstrip,
        sidePanelOpen: testCase.infoOpen,
        sidePanelWidth: 326.0,
      );
      final stageRect = stageLayout.stagePadding.deflateRect(
        Offset.zero & viewport,
      );
      final expected = resolvePhotoDisplayRect(
        stageBounds: Offset.zero & stageRect.size,
        aspectRatio: testCase.aspect,
        naturalWidth: testCase.naturalW,
        naturalHeight: testCase.naturalH,
        devicePixelRatio: 1.5,
        protectLowResUpscale: true,
      ).shift(stageRect.topLeft);

      expect(flightTarget.left, closeTo(expected.left, 0.01));
      expect(flightTarget.top, closeTo(expected.top, 0.01));
      expect(flightTarget.width, closeTo(expected.width, 0.01));
      expect(flightTarget.height, closeTo(expected.height, 0.01));
    }
  });
}
