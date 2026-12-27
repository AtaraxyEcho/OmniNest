import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_album_picker_sheet.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_slideshow_stage_layout.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_chrome.dart';

void main() {
  group('SlideshowFrameLayout 三端智能构图', () {
    test('桌面端 16:9 播 3:2 相机横图满屏沉浸，播竖图或超宽屏播 4:3 切圆角画廊相框', () {
      final landscapeOnDesktop = SlideshowFrameLayout.resolve(
        viewportSize: const Size(1920, 1080),
        safePadding: EdgeInsets.zero,
        deviceForm: SlideshowDeviceForm.desktop,
        naturalWidth: 4200,
        naturalHeight: 2800,
        devicePixelRatio: 1.0,
      );
      expect(
        landscapeOnDesktop.presentation,
        SlideshowFramePresentation.fullBleedCover,
      );
      expect(landscapeOnDesktop.stagePadding, EdgeInsets.zero);

      final portraitOnDesktop = SlideshowFrameLayout.resolve(
        viewportSize: const Size(1920, 1080),
        safePadding: EdgeInsets.zero,
        deviceForm: SlideshowDeviceForm.desktop,
        naturalWidth: 2400,
        naturalHeight: 3600,
        devicePixelRatio: 1.0,
      );
      expect(
        portraitOnDesktop.presentation,
        SlideshowFramePresentation.framedContain,
      );
      expect(portraitOnDesktop.frameRadius, 10.0);
      expect(portraitOnDesktop.targetFrameRect, isNotNull);
      expect(portraitOnDesktop.targetFrameRect!.height, lessThan(1080));

      final fourThreeOnUltrawide = SlideshowFrameLayout.resolve(
        viewportSize: const Size(2560, 1080),
        safePadding: EdgeInsets.zero,
        deviceForm: SlideshowDeviceForm.desktop,
        naturalWidth: 4000,
        naturalHeight: 3000,
        devicePixelRatio: 1.0,
      );
      expect(
        fourThreeOnUltrawide.presentation,
        SlideshowFramePresentation.framedContain,
      );
    });

    test('平板端 16:10 播 3:2/4:3/16:9 横图满铺，播竖图切避让底部字幕坞的圆角相框', () {
      for (final (w, h) in [(3300, 2224), (4000, 3000), (3840, 2160)]) {
        final layout = SlideshowFrameLayout.resolve(
          viewportSize: const Size(1280, 800),
          safePadding: const EdgeInsets.only(top: 24, bottom: 24),
          deviceForm: SlideshowDeviceForm.tablet,
          naturalWidth: w,
          naturalHeight: h,
          devicePixelRatio: 2.0,
          hostedCaptionOverlay: true,
        );
        expect(
          layout.presentation,
          SlideshowFramePresentation.fullBleedCover,
          reason: '$w×$h 在 1280×800 平板横屏应自然满铺',
        );
      }

      final portraitOnTablet = SlideshowFrameLayout.resolve(
        viewportSize: const Size(1280, 800),
        safePadding: const EdgeInsets.only(top: 24, bottom: 24),
        deviceForm: SlideshowDeviceForm.tablet,
        naturalWidth: 2400,
        naturalHeight: 3600,
        devicePixelRatio: 2.0,
        hostedCaptionOverlay: true,
      );
      expect(
        portraitOnTablet.presentation,
        SlideshowFramePresentation.framedContain,
      );
      expect(portraitOnTablet.frameRadius, 14.0);
      expect(portraitOnTablet.stagePadding.bottom, greaterThanOrEqualTo(180));
      expect(portraitOnTablet.targetFrameRect!.bottom, lessThanOrEqualTo(620));
    });

    test('手机端竖屏播竖图满铺，播横图完整画框展示不裁主体', () {
      final portraitOnPhone = SlideshowFrameLayout.resolve(
        viewportSize: const Size(390, 844),
        safePadding: const EdgeInsets.only(top: 44, bottom: 34),
        deviceForm: SlideshowDeviceForm.phone,
        naturalWidth: 2160,
        naturalHeight: 3840,
        devicePixelRatio: 3.0,
        hostedCaptionOverlay: true,
      );
      expect(
        portraitOnPhone.presentation,
        SlideshowFramePresentation.fullBleedCover,
      );

      final landscapeOnPhone = SlideshowFrameLayout.resolve(
        viewportSize: const Size(390, 844),
        safePadding: const EdgeInsets.only(top: 44, bottom: 34),
        deviceForm: SlideshowDeviceForm.phone,
        naturalWidth: 4000,
        naturalHeight: 2666,
        devicePixelRatio: 3.0,
        hostedCaptionOverlay: true,
      );
      expect(
        landscapeOnPhone.presentation,
        SlideshowFramePresentation.framedContain,
      );
      expect(landscapeOnPhone.frameRadius, 12.0);
      expect(landscapeOnPhone.targetFrameRect!.width, closeTo(358, 0.5));
    });

    test('低分辨率小图禁止拉伸满屏，自动退回带防糊上限的画廊相框', () {
      final tiny = SlideshowFrameLayout.resolve(
        viewportSize: const Size(1280, 800),
        safePadding: const EdgeInsets.only(top: 24, bottom: 24),
        deviceForm: SlideshowDeviceForm.tablet,
        naturalWidth: 320,
        naturalHeight: 200,
        devicePixelRatio: 2.0,
        hostedCaptionOverlay: true,
      );
      expect(tiny.presentation, SlideshowFramePresentation.framedContain);
      expect(tiny.targetFrameRect!.width, lessThanOrEqualTo(360));
    });

    test('列表元数据缺失宽高时，首帧缩略图档仅取长宽比不误判为低清小图导致跳变', () {
      final thumbLandscape = SlideshowFrameLayout.resolve(
        viewportSize: const Size(1280, 800),
        safePadding: const EdgeInsets.only(top: 24, bottom: 24),
        deviceForm: SlideshowDeviceForm.tablet,
        naturalWidth: 400,
        naturalHeight: 267,
        devicePixelRatio: 2.0,
        hostedCaptionOverlay: true,
        knownOriginalResolution: false,
      );
      expect(
        thumbLandscape.presentation,
        SlideshowFramePresentation.fullBleedCover,
      );
    });
  });

  group('平板照片查看器顶栏与相册选择器回归守卫', () {
    testWidgets('平板查看器顶栏关闭圆钮与幻灯片胶囊紧贴内容宽，不撑满遮挡标题', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: OmniNestTheme.dark(),
          locale: const Locale('zh'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Align(
              alignment: Alignment.topCenter,
              child: PhotoViewerHostedHeader(
                title: 'StockSnap_XHBLQZQP6J',
                subtitle: '第 5 / 共 24 张 · 2011-06-06',
                onBack: () {},
                onSlideshow: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final closeFinder = find.byTooltip('关闭');
      final slideshowFinder = find.byTooltip('幻灯片');
      final titleFinder = find.text('StockSnap_XHBLQZQP6J');

      expect(closeFinder, findsOneWidget);
      expect(slideshowFinder, findsOneWidget);
      expect(titleFinder, findsOneWidget);

      final closeRect = tester.getRect(closeFinder);
      final slideshowRect = tester.getRect(slideshowFinder);
      final titleRect = tester.getRect(titleFinder);

      expect(closeRect.width, closeTo(40, 2));
      expect(slideshowRect.width, lessThan(150));
      expect(closeRect.right, lessThan(titleRect.left));
      expect(titleRect.right, lessThan(slideshowRect.left));
    });

    testWidgets('平板端选择相册以居中玻璃弹窗呈现并展示新建卡片与空态', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: OmniNestTheme.dark(),
          locale: const Locale('zh'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => Center(
                    child: TextButton(
                      onPressed:
                          () => showPhotoAlbumPickerSheet(
                            context,
                            albums: const <PhotoAlbum>[],
                            photoCount: 1,
                            forceDark: true,
                            onCreateAlbum:
                                ({required name, description}) async =>
                                    PhotoAlbum(
                                      id: 'a-1',
                                      name: name,
                                      description: description ?? '',
                                      photoCount: 0,
                                      createdAt: DateTime.utc(2026, 12, 27),
                                      updatedAt: DateTime.utc(2026, 12, 27),
                                    ),
                          ),
                      child: const Text('open-picker'),
                    ),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open-picker'));
      await tester.pumpAndSettle();

      expect(find.text('选择相册'), findsOneWidget);
      expect(find.text('新建相册'), findsOneWidget);
      // 平板端以居中玻璃弹窗呈现，不落底也不超过 460dp 宽。
      final shellRect = tester.getRect(find.byType(MobileModalGlassShell));
      expect(shellRect.width, lessThanOrEqualTo(462));
      expect((shellRect.center.dy - 400).abs(), lessThan(80));
    });
  });
}
