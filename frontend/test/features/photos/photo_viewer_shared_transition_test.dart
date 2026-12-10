import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_flight.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_shared_transition.dart';

void main() {
  group('PhotoFlightGeometry 与宽高比计算', () {
    test('t=0 可见矩形等于瓦片矩形，t=1 等于舞台矩形，中途无空边', () {
      const source = Rect.fromLTWH(18, 116, 92, 92);
      final cases = <Rect>[
        // 横图
        const Rect.fromLTWH(10, 260, 370, 240),
        // 竖图
        const Rect.fromLTWH(65, 110, 260, 480),
        // 方图
        const Rect.fromLTWH(10, 220, 370, 370),
      ];

      for (final dest in cases) {
        final geo = PhotoFlightGeometry(
          source: source,
          dest: dest,
          sourceRadius: 10,
          destRadius: 4,
        );

        final r0 = geo.visibleRectAt(0);
        expect(r0.left, closeTo(source.left, 0.01));
        expect(r0.top, closeTo(source.top, 0.01));
        expect(r0.width, closeTo(source.width, 0.01));
        expect(r0.height, closeTo(source.height, 0.01));

        final r1 = geo.visibleRectAt(1);
        expect(r1.left, closeTo(dest.left, 0.01));
        expect(r1.top, closeTo(dest.top, 0.01));
        expect(r1.width, closeTo(dest.width, 0.01));
        expect(r1.height, closeTo(dest.height, 0.01));

        for (final t in [0.15, 0.35, 0.5, 0.72, 0.9]) {
          final rt = geo.visibleRectAt(t);
          expect(rt.width, greaterThan(0));
          expect(rt.height, greaterThan(0));
          // 中途裁切区完全包含在变换后的图片范围内，不会露出空边。
          final inset = geo.insetAt(t);
          expect(inset.horizontal, lessThan(dest.width));
          expect(inset.vertical, lessThan(dest.height));
        }
      }
    });

    test('EXIF orientation 5-8 交换宽高，且 decodedAspect 优先于元数据', () {
      expect(
        effectivePhotoAspectRatio(width: 4000, height: 3000, orientation: 1),
        closeTo(4 / 3, 0.001),
      );
      expect(
        effectivePhotoAspectRatio(width: 4000, height: 3000, orientation: 6),
        closeTo(3 / 4, 0.001),
      );
      expect(
        effectivePhotoAspectRatio(
          width: 4000,
          height: 3000,
          orientation: 6,
          decodedAspect: 1.5,
        ),
        closeTo(1.5, 0.001),
      );
      expect(
        effectivePhotoAspectRatio(
          width: 4000,
          height: 3000,
          orientation: 1,
          quarterTurns: 1,
        ),
        closeTo(3 / 4, 0.001),
      );
    });
  });

  group('PhotoViewerSharedTransition 原地飞行与退出编排', () {
    testWidgets('进入完成前后目标子 State 是同一实例且尺寸不变，且无额外 Hero 穿梭层', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: _InPlaceHarness()));
      await tester.pumpAndSettle();

      const sourceRect = Rect.fromLTWH(18, 116, 92, 92);
      final source = find.byKey(_InPlaceHarness.tile1Key);
      expect(tester.getRect(source), sourceRect);

      await tester.tap(source);
      await tester.pump();
      expect(PhotoTransitionRegistry.hiddenPhotoIds.value, contains('photo-1'));
      expect(find.byType(Hero), findsNothing);

      final probeBefore = tester.state<_IdentityProbeState>(
        find.byType(_IdentityProbe),
      );
      final sizeBefore = tester.getSize(find.byType(_IdentityProbe));

      // 进入中段
      await tester.pump(const Duration(milliseconds: 230));
      final probeMid = tester.state<_IdentityProbeState>(
        find.byType(_IdentityProbe),
      );
      expect(identical(probeBefore, probeMid), isTrue);

      // 进入完成
      await tester.pumpAndSettle();
      final probeAfter = tester.state<_IdentityProbeState>(
        find.byType(_IdentityProbe),
      );
      final sizeAfter = tester.getSize(find.byType(_IdentityProbe));
      expect(identical(probeBefore, probeAfter), isTrue);
      expect(sizeAfter, sizeBefore);
      expect(tester.takeException(), isNull);
    });

    testWidgets('退出透明度时间表：150ms 时 chrome 归零，340ms 时 backdrop 归零', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: _InPlaceHarness()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_InPlaceHarness.tile1Key));
      await tester.pumpAndSettle();

      final harness = tester.state<_InPlaceHarnessState>(
        find.byType(_InPlaceHarness),
      );
      await harness.triggerClose();
      await tester.pump();

      // 150ms 后 chrome 已完全淡出，backdrop 仍可见
      await tester.pump(const Duration(milliseconds: 155));
      expect(harness.lastChromeOpacity, closeTo(0.0, 0.02));
      expect(harness.lastBackdropOpacity, greaterThan(0.2));

      // 340ms 后 backdrop 归零
      await tester.pump(const Duration(milliseconds: 190));
      expect(harness.lastBackdropOpacity, closeTo(0.0, 0.02));

      await tester.pumpAndSettle();
      expect(PhotoTransitionRegistry.requestFor('photo-1'), isNull);
      expect(PhotoTransitionRegistry.hiddenPhotoIds.value, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('翻页后退出自动重定位到当前照片瓦片并切换隐藏目标', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: _InPlaceHarness()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_InPlaceHarness.tile1Key));
      await tester.pumpAndSettle();
      expect(PhotoTransitionRegistry.hiddenPhotoIds.value, equals({'photo-1'}));

      // 切换到 photo-2 后退出
      final harness = tester.state<_InPlaceHarnessState>(
        find.byType(_InPlaceHarness),
      );
      harness.switchToPhoto('photo-2');
      await tester.pump();

      await harness.triggerClose();
      await tester.pump();

      expect(PhotoTransitionRegistry.hiddenPhotoIds.value, equals({'photo-2'}));
      final snap = PhotoTransitionRegistry.exitSnapshot;
      expect(snap, isNotNull);
      expect(snap!.photoId, 'photo-2');
      expect(snap.skipFlight, isFalse);
      expect(snap.destinationRect, const Rect.fromLTWH(130, 116, 92, 92));

      await tester.pumpAndSettle();
      expect(PhotoTransitionRegistry.hiddenPhotoIds.value, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('下拉 150px 退出从当前位置起飞，旋转或跳过飞行时降级为不飞行', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const MaterialApp(home: _InPlaceHarness()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_InPlaceHarness.tile1Key));
      await tester.pumpAndSettle();

      final harness = tester.state<_InPlaceHarnessState>(
        find.byType(_InPlaceHarness),
      );
      await harness.triggerClose(
        startOffset: const Offset(0, 150),
        startScale: 0.88,
        startBackdropAlpha: 0.55,
      );
      await tester.pump();

      final snap = PhotoTransitionRegistry.exitSnapshot!;
      final geo = PhotoFlightGeometry(
        source: snap.destinationRect!,
        dest: _InPlaceHarnessState.destRect,
        startOffset: snap.startOffset,
        startScale: snap.startScale,
      );
      final startVisible = geo.visibleRectAt(1.0);
      expect(
        startVisible.center.dy,
        closeTo(_InPlaceHarnessState.destRect.center.dy + 150, 1.0),
      );
      expect(harness.lastBackdropOpacity, lessThanOrEqualTo(0.56));

      await tester.pumpAndSettle();

      // 再次打开并以 skipFlight（如旋转后）退出
      await tester.tap(find.byKey(_InPlaceHarness.tile1Key));
      await tester.pumpAndSettle();
      await harness.triggerClose(skipFlight: true);
      await tester.pump();
      expect(PhotoTransitionRegistry.exitSnapshot!.skipFlight, isTrue);
      expect(PhotoTransitionRegistry.hiddenPhotoIds.value, isEmpty);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

class _IdentityProbe extends StatefulWidget {
  const _IdentityProbe();

  @override
  State<_IdentityProbe> createState() => _IdentityProbeState();
}

class _IdentityProbeState extends State<_IdentityProbe> {
  @override
  Widget build(BuildContext context) {
    return const ColoredBox(color: Colors.amber);
  }
}

class _InPlaceHarness extends StatefulWidget {
  const _InPlaceHarness();

  static const tile1Key = ValueKey<String>('tile-1');
  static const tile2Key = ValueKey<String>('tile-2');

  @override
  State<_InPlaceHarness> createState() => _InPlaceHarnessState();
}

class _InPlaceHarnessState extends State<_InPlaceHarness>
    with SingleTickerProviderStateMixin {
  static const _tile1Rect = Rect.fromLTWH(18, 116, 92, 92);
  static const _tile2Rect = Rect.fromLTWH(130, 116, 92, 92);
  static const destRect = Rect.fromLTWH(75, 332, 240, 180);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionToken.photoViewerEnter,
    reverseDuration: MotionToken.photoViewerExit,
  );

  PhotoTransitionRequest? _request;
  String _activePhotoId = 'photo-1';
  double lastBackdropOpacity = 1.0;
  double lastChromeOpacity = 1.0;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && _request != null && mounted) {
        setState(() => _request = null);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open(BuildContext tileContext, String photoId, Rect rect) {
    PhotoTransitionRegistry.capture(
      context: tileContext,
      photoId: photoId,
      imageUrl: 'https://example.test/$photoId.jpg',
      cacheKey: 'cache-$photoId',
      sourceRect: rect,
      sourceRadius: 10,
    );
    final req = PhotoTransitionRegistry.requestFor(photoId);
    if (req == null) return;
    setState(() {
      _request = req;
      _activePhotoId = photoId;
    });
    _controller.forward(from: 0);
  }

  void switchToPhoto(String photoId) {
    PhotoTransitionRegistry.setCurrentViewerPhotoId(photoId);
    setState(() => _activePhotoId = photoId);
  }

  Future<void> triggerClose({
    bool skipFlight = false,
    Offset startOffset = Offset.zero,
    double startScale = 1.0,
    double startBackdropAlpha = 1.0,
  }) async {
    await PhotoTransitionRegistry.prepareExit(
      currentPhotoId: _activePhotoId,
      skipFlight: skipFlight,
      startOffset: startOffset,
      startScale: startScale,
      startBackdropAlpha: startBackdropAlpha,
    );
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final request = _request;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fromRect(
            rect: _tile1Rect,
            child: PhotoTransitionSourceVisibility(
              photoId: 'photo-1',
              sourceRadius: 10,
              child: Builder(
                builder:
                    (ctx) => GestureDetector(
                      key: _InPlaceHarness.tile1Key,
                      onTap: () => _open(ctx, 'photo-1', _tile1Rect),
                      child: const ColoredBox(color: Colors.blueGrey),
                    ),
              ),
            ),
          ),
          Positioned.fromRect(
            rect: _tile2Rect,
            child: PhotoTransitionSourceVisibility(
              photoId: 'photo-2',
              sourceRadius: 10,
              child: Builder(
                builder:
                    (ctx) => GestureDetector(
                      key: _InPlaceHarness.tile2Key,
                      onTap: () => _open(ctx, 'photo-2', _tile2Rect),
                      child: const ColoredBox(color: Colors.teal),
                    ),
              ),
            ),
          ),
          if (request != null)
            PhotoViewerSharedTransition(
              animation: _controller,
              request: request,
              child: Builder(
                builder: (viewerCtx) {
                  final scope = PhotoViewerTransitionScope.maybeOf(viewerCtx)!;
                  return AnimatedBuilder(
                    animation: Listenable.merge([
                      scope.backdropOpacity,
                      scope.chromeOpacity,
                    ]),
                    builder: (context, _) {
                      lastBackdropOpacity = scope.backdropOpacity.value;
                      lastChromeOpacity = scope.chromeOpacity.value;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned.fromRect(
                            rect: destRect,
                            child: PhotoFlightTarget(
                              photoId: _activePhotoId,
                              destRect: destRect,
                              destRadius: 4,
                              child: const _IdentityProbe(),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
