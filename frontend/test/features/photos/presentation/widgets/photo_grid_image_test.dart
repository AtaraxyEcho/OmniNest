import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/features/photos/application/photo_grid_image_pipeline.dart';
import 'package:omninest/features/photos/data/photo_grid_thumbnail_fetcher.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_grid_image.dart';

Future<ui.Image> _createSolidImage(int width, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF4CAF50),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

void main() {
  tearDown(() {
    PhotoGridThumbnailFetcher.resetForTest();
    PhotoGridImagePipeline.instance.clearMemoryCache();
  });

  test('管线限制并发上限、按 LIFO 优先调度最新任务并支持取消出屏任务', () async {
    final startedOrder = <String>[];
    final completers = <String, Completer<Uint8List?>>{};
    final cancelTokens = <String, CancelToken>{};
    var peakConcurrency = 0;
    var active = 0;

    final pipeline = PhotoGridImagePipeline.forTest(
      maxConcurrentWorkers: 2,
      bytesFetcher: ({
        required String diskKey,
        required String? photoId,
        required String? fallbackUrl,
        required CancelToken cancelToken,
      }) {
        final id = photoId!;
        startedOrder.add(id);
        cancelTokens[id] = cancelToken;
        active++;
        if (active > peakConcurrency) {
          peakConcurrency = active;
        }
        final completer = Completer<Uint8List?>();
        completers[id] = completer;
        return completer.future.whenComplete(() => active--);
      },
      bytesDecoder: (bytes, {required int? targetMaxDimension}) async {
        return _createSolidImage(16, 16);
      },
    );

    final received = <String, ui.Image>{};
    PhotoGridLoadHandle enqueue(String id) {
      return pipeline.enqueue(
        cacheKey: 'k-$id',
        diskKey: 'd-$id',
        photoId: id,
        fallbackUrl: null,
        targetMaxDimension: 360,
        onReady: (img) => received[id] = img,
        onFailed: () {},
      );
    }

    // 入队 5 个任务：前 2 个立即占用并发槽，后 3 个滞留 LIFO 队列（顺序 p3, p4, p5）。
    enqueue('p1');
    enqueue('p2');
    final h3 = enqueue('p3');
    enqueue('p4');
    enqueue('p5');

    expect(startedOrder, equals(<String>['p1', 'p2']));
    expect(peakConcurrency, equals(2));
    expect(pipeline.queuedCount, equals(3));

    // 模拟 p3 滚出视口被取消；p1 完成后应按 LIFO 先启动最新的 p5，而非旧的 p4/p3。
    h3.cancel();
    completers['p1']!.complete(Uint8List.fromList(<int>[1, 2, 3]));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(startedOrder, equals(<String>['p1', 'p2', 'p5']));

    // p2 完成后启动 p4；p3 因已取消绝不会被启动。
    completers['p2']!.complete(Uint8List.fromList(<int>[1, 2, 3]));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(startedOrder, equals(<String>['p1', 'p2', 'p5', 'p4']));
    expect(peakConcurrency, equals(2));

    completers['p5']!.complete(Uint8List.fromList(<int>[1, 2, 3]));
    completers['p4']!.complete(Uint8List.fromList(<int>[1, 2, 3]));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(received.keys, containsAll(<String>['p1', 'p2', 'p4', 'p5']));
    expect(received.containsKey('p3'), isFalse);

    // 同步命中 getSync 与 getSyncForPhoto，且返回独立克隆句柄。
    final syncHit = pipeline.getSyncForPhoto('p5');
    expect(syncHit, isNotNull);
    expect(syncHit!.width, equals(16));
    syncHit.dispose();

    for (final image in received.values) {
      image.dispose();
    }
    pipeline.clearMemoryCache();
    expect(pipeline.memoryEntryCount, equals(0));
  });

  test('内存 LRU 超出条目上限时淘汰最久未访问项', () async {
    final pipeline = PhotoGridImagePipeline.forTest(
      maxMemoryEntries: 2,
      bytesFetcher:
          ({
            required String diskKey,
            required String? photoId,
            required String? fallbackUrl,
            required CancelToken cancelToken,
          }) async => Uint8List.fromList(<int>[1]),
      bytesDecoder: (bytes, {required int? targetMaxDimension}) async {
        return _createSolidImage(8, 8);
      },
    );

    Future<ui.Image> load(String id) {
      final done = Completer<ui.Image>();
      pipeline.enqueue(
        cacheKey: 'k-$id',
        diskKey: 'd-$id',
        photoId: id,
        fallbackUrl: null,
        targetMaxDimension: 360,
        onReady: done.complete,
        onFailed: () => done.completeError(StateError('failed')),
      );
      return done.future;
    }

    final i1 = await load('p1');
    final i2 = await load('p2');
    // 访问 p1 刷新其 LRU 顺序，使 p2 成为最旧项。
    final touched = pipeline.getSync('k-p1');
    expect(touched, isNotNull);
    touched!.dispose();

    final i3 = await load('p3');

    expect(pipeline.memoryEntryCount, equals(2));
    final hit1 = pipeline.getSync('k-p1');
    final hit2 = pipeline.getSync('k-p2');
    final hit3 = pipeline.getSync('k-p3');
    expect(hit1, isNotNull);
    expect(hit2, isNull);
    expect(hit3, isNotNull);

    hit1!.dispose();
    hit3!.dispose();
    i1.dispose();
    i2.dispose();
    i3.dispose();
    pipeline.clearMemoryCache();
  });

  testWidgets('未配置后端 Dio 时回退至 fallbackBuilder', (tester) async {
    PhotoGridThumbnailFetcher.resetForTest();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 120,
          height: 120,
          child: PhotoGridImage(
            photoId: 'photo-fallback',
            fallbackUrl: 'https://example.com/cover.jpg',
            borderRadius: 10,
            placeholderColor: const Color(0xFF222222),
            fallbackBuilder:
                (_) => const ColoredBox(
                  key: Key('fallback-cover'),
                  color: Color(0xFF333333),
                ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('fallback-cover')), findsOneWidget);
  });

  testWidgets('高速滚动期间延后解码，落稳后立即解码并暴露 PhotoDecodedImageHost', (tester) async {
    var fetchCount = 0;
    final scrolling = ValueNotifier<bool>(true);
    var velocity = 3000.0;

    final pipeline = PhotoGridImagePipeline.forTest(
      bytesFetcher: ({
        required String diskKey,
        required String? photoId,
        required String? fallbackUrl,
        required CancelToken cancelToken,
      }) async {
        fetchCount++;
        return Uint8List.fromList(<int>[1, 2, 3]);
      },
      bytesDecoder: (bytes, {required int? targetMaxDimension}) async {
        return _createSolidImage(24, 18);
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 120,
          height: 90,
          child: PhotoGridImage(
            photoId: 'photo-scroll-defer',
            fallbackUrl: null,
            borderRadius: 10,
            placeholderColor: const Color(0xFF222222),
            pipeline: pipeline,
            scrollVelocityOf: () => velocity,
            scrollActiveListenable: scrolling,
            fallbackBuilder: (_) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(fetchCount, equals(0));

    // 滚动减速落稳，立即触发加载并解码。
    velocity = 0.0;
    scrolling.value = false;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();

    expect(fetchCount, equals(1));
    final hostRender =
        tester.allRenderObjects.whereType<PhotoDecodedImageHost>().firstOrNull;
    expect(hostRender, isNotNull);
    expect(hostRender!.decodedImage, isNotNull);
    expect(hostRender.decodedImage!.width, equals(24));
    expect(hostRender.decodedImage!.height, equals(18));

    await tester.pumpWidget(const SizedBox.shrink());
    scrolling.dispose();
    pipeline.clearMemoryCache();
  });

  testWidgets('单 Draw-Call 渲染节点支持命中测试，包裹在默认 GestureDetector 下单击可触发', (
    tester,
  ) async {
    var tapped = false;
    final pipeline = PhotoGridImagePipeline.forTest(
      bytesFetcher:
          ({
            required String diskKey,
            required String? photoId,
            required String? fallbackUrl,
            required CancelToken cancelToken,
          }) async => Uint8List.fromList(<int>[1, 2, 3]),
      bytesDecoder: (bytes, {required int? targetMaxDimension}) async {
        return _createSolidImage(20, 20);
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: GestureDetector(
            onTap: () => tapped = true,
            child: SizedBox(
              width: 120,
              height: 120,
              child: PhotoGridImage(
                photoId: 'photo-hit-test',
                fallbackUrl: null,
                borderRadius: 10,
                placeholderColor: const Color(0xFF222222),
                pipeline: pipeline,
                fallbackBuilder: (_) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();

    await tester.tap(find.byType(PhotoGridImage));
    await tester.pump();
    expect(tapped, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    pipeline.clearMemoryCache();
  });

  test('共享在飞请求的 CancelToken 仅在最后一个监听者取消时触发一次且不重复取消', () async {
    CancelToken? capturedToken;
    final fetchCompleter = Completer<Uint8List?>();
    final pipeline = PhotoGridImagePipeline.forTest(
      bytesFetcher: ({
        required String diskKey,
        required String? photoId,
        required String? fallbackUrl,
        required CancelToken cancelToken,
      }) {
        capturedToken = cancelToken;
        return fetchCompleter.future;
      },
      bytesDecoder: (bytes, {required int? targetMaxDimension}) async {
        return _createSolidImage(16, 16);
      },
    );

    final h1 = pipeline.enqueue(
      cacheKey: 'shared-k',
      diskKey: 'shared-d',
      photoId: 'p-shared',
      fallbackUrl: null,
      targetMaxDimension: 360,
      onReady: (img) => img.dispose(),
      onFailed: () {},
    );
    final h2 = pipeline.enqueue(
      cacheKey: 'shared-k',
      diskKey: 'shared-d',
      photoId: 'p-shared',
      fallbackUrl: null,
      targetMaxDimension: 360,
      onReady: (img) => img.dispose(),
      onFailed: () {},
    );

    expect(capturedToken, isNotNull);
    expect(capturedToken!.isCancelled, isFalse);

    // 取消第一个监听者时仍有第二个监听者存活，不得提前取消在飞下载。
    h1.cancel();
    expect(capturedToken!.isCancelled, isFalse);

    // 最后一个监听者取消后仅触发一次 scrolled-out；再次取消或清缓存均保持同一原因不重入。
    h2.cancel();
    expect(capturedToken!.isCancelled, isTrue);
    expect(capturedToken!.cancelError?.error, equals('scrolled-out'));
    h2.cancel();
    pipeline.clearMemoryCache();
    expect(capturedToken!.cancelError?.error, equals('scrolled-out'));

    fetchCompleter.complete(null);
    await Future<void>.delayed(const Duration(milliseconds: 10));
  });

  test('Cache-Control 落盘策略拒绝 RETRY_SOON 短缓存，避免 1024px 回退图固化', () {
    expect(
      PhotoGridThumbnailFetcher.isCacheControlDiskCacheable(
        'private, max-age=2592000, immutable',
      ),
      isTrue,
    );
    expect(
      PhotoGridThumbnailFetcher.isCacheControlDiskCacheable(
        'private, max-age=86400',
      ),
      isTrue,
    );
    expect(
      PhotoGridThumbnailFetcher.isCacheControlDiskCacheable(
        'private, max-age=60',
      ),
      isFalse,
    );
    expect(
      PhotoGridThumbnailFetcher.isCacheControlDiskCacheable(
        'no-store, max-age=0',
      ),
      isFalse,
    );
    expect(
      PhotoGridThumbnailFetcher.isCacheControlDiskCacheable(null),
      isFalse,
    );
  });

  testWidgets(
    'WarmPhotoGridSnapshot 未命中回退且 PhotoGridImage 异步解码直刷同一 RenderObject',
    (tester) async {
      final fetchCompleter = Completer<Uint8List?>();
      final decodedCompleter = Completer<ui.Image>();
      PhotoGridImagePipeline.instance.clearMemoryCache();
      final pipeline = PhotoGridImagePipeline.forTest(
        bytesFetcher:
            ({
              required String diskKey,
              required String? photoId,
              required String? fallbackUrl,
              required CancelToken cancelToken,
            }) => fetchCompleter.future,
        bytesDecoder: (bytes, {required int? targetMaxDimension}) async {
          final img = await _createSolidImage(32, 24);
          if (!decodedCompleter.isCompleted) {
            decodedCompleter.complete(img);
          }
          return img;
        },
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: WarmPhotoGridSnapshot(
            photoId: 'warm-miss-photo',
            fallback: SizedBox(key: Key('warm-fallback')),
          ),
        ),
      );
      expect(find.byKey(const Key('warm-fallback')), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 120,
            height: 90,
            child: PhotoGridImage(
              photoId: 'direct-paint-photo',
              fallbackUrl: null,
              borderRadius: 10,
              placeholderColor: const Color(0xFF222222),
              pipeline: pipeline,
              fallbackBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        ),
      );
      final beforeRender =
          tester.renderObject(find.byType(PhotoGridImage))
              as PhotoDecodedImageHost;
      expect(beforeRender.decodedImage, isNull);

      fetchCompleter.complete(Uint8List.fromList(<int>[1, 2, 3]));
      await tester.runAsync(() => decodedCompleter.future);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();

      final afterRender =
          tester.renderObject(find.byType(PhotoGridImage))
              as PhotoDecodedImageHost;
      expect(identical(beforeRender, afterRender), isTrue);
      expect(afterRender.decodedImage, isNotNull);
      expect(afterRender.decodedImage!.width, equals(32));

      await tester.pumpWidget(const SizedBox.shrink());
      pipeline.clearMemoryCache();
    },
  );
}
