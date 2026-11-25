import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_hover_preview.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/features/video/data/movie_api.dart';
import 'package:omninest/features/video/domain/movie_playback_models.dart';
import 'package:omninest/features/video/video_dashboard.dart';

import 'desktop_test_harness.dart';

class _FakePreviewMovieApi implements MovieApi {
  _FakePreviewMovieApi(this.frames);

  final VideoPreviewFrames frames;

  @override
  Future<VideoPreviewFrames> itemPreviewFrames(
    String videoItemId, {
    int count = 6,
  }) async {
    return frames;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingImageProvider extends ImageProvider<_FailingImageProvider> {
  const _FailingImageProvider(this.url);

  final String url;

  @override
  Future<_FailingImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_FailingImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _FailingImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(
      Future<ImageInfo>.error(
        Exception('HTTP request failed, statusCode: 204, $url'),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _FailingImageProvider && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

class _InMemoryUrlImageProvider
    extends ImageProvider<_InMemoryUrlImageProvider> {
  const _InMemoryUrlImageProvider(this.url, this.image);

  final String url;
  final ui.Image image;

  @override
  Future<_InMemoryUrlImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<_InMemoryUrlImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    _InMemoryUrlImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return OneFrameImageStreamCompleter(
      SynchronousFuture<ImageInfo>(ImageInfo(image: image.clone())),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _InMemoryUrlImageProvider && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

Widget _wrap({required MovieApi api, required Widget child}) {
  return ProviderScope(
    overrides: [movieApiProvider.overrideWithValue(api)],
    child: wrapDesktop(SizedBox(width: 240, height: 340, child: child)),
  );
}

void main() {
  testWidgets(
    'DesktopHoverPreview suppresses 204 preload failures and keeps PREVIEW fallback',
    (tester) async {
      final api = _FakePreviewMovieApi(
        const VideoPreviewFrames(
          videoItemId: 'item-fail-204',
          durationSeconds: 600,
          frameUrlTemplate:
              '/api/v1/public/video/items/item-fail-204/preview-frame?token=t',
          frames: [
            VideoPreviewFrame(
              positionSeconds: 115,
              url: 'http://example.invalid/f1',
            ),
            VideoPreviewFrame(
              positionSeconds: 340,
              url: 'http://example.invalid/f2',
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        _wrap(
          api: api,
          child: const DesktopHoverPreview(
            active: true,
            imageUrl: 'http://example.invalid/poster',
            videoItemId: 'item-fail-204',
            durationSeconds: 600,
            frameImageProviderBuilder: _FailingImageProvider.new,
          ),
        ),
      );

      await tester.pump(DesktopMotion.hoverPreviewDelay);
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.text('PREVIEW'), findsOneWidget);
      expect(find.text('01:55 / 10:00'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'DesktopHoverPreview enters keyframe playback and cycles verified frames',
    (tester) async {
      final testImage =
          (await tester.runAsync(() => createTestImage(width: 4, height: 4)))!;
      addTearDown(testImage.dispose);
      final api = _FakePreviewMovieApi(
        const VideoPreviewFrames(
          videoItemId: 'item-ok-frames',
          durationSeconds: 600,
          frameUrlTemplate:
              '/api/v1/public/video/items/item-ok-frames/preview-frame?token=t',
          frames: [
            VideoPreviewFrame(positionSeconds: 65, url: 'mem://frame-1'),
            VideoPreviewFrame(positionSeconds: 185, url: 'mem://frame-2'),
          ],
        ),
      );

      await tester.pumpWidget(
        _wrap(
          api: api,
          child: DesktopHoverPreview(
            active: true,
            imageUrl: 'http://example.invalid/poster',
            videoItemId: 'item-ok-frames',
            durationSeconds: 600,
            frameImageProviderBuilder:
                (url) => _InMemoryUrlImageProvider(url, testImage),
          ),
        ),
      );

      await tester.pump(DesktopMotion.hoverPreviewDelay);
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('01:05 / 10:00'), findsOneWidget);

      await tester.pump(DesktopMotion.hoverPreviewFrameCycle);
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('03:05 / 10:00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'DesktopHoverPreview plays ready Animated WebP clip before falling back to frames',
    (tester) async {
      final testImage =
          (await tester.runAsync(() => createTestImage(width: 4, height: 4)))!;
      addTearDown(testImage.dispose);
      final api = _FakePreviewMovieApi(
        const VideoPreviewFrames(
          videoItemId: 'item-ready-webp',
          durationSeconds: 600,
          frameUrlTemplate:
              '/api/v1/public/video/items/item-ready-webp/preview-frame?token=t',
          previewClipUrl: 'mem://preview-clip.webp',
          previewClipReady: true,
          frames: [
            VideoPreviewFrame(positionSeconds: 65, url: 'mem://frame-1'),
          ],
        ),
      );

      await tester.pumpWidget(
        _wrap(
          api: api,
          child: DesktopHoverPreview(
            active: true,
            imageUrl: 'http://example.invalid/poster',
            videoItemId: 'item-ready-webp',
            durationSeconds: 600,
            frameImageProviderBuilder:
                (url) => _InMemoryUrlImageProvider(url, testImage),
          ),
        ),
      );

      await tester.pump(DesktopMotion.hoverPreviewDelay);
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('clip:mem://preview-clip.webp')),
        findsOneWidget,
      );
      expect(find.text('PREVIEW · 10:00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
