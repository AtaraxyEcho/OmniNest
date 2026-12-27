import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/photos/presentation/widgets/photo_viewer_stage_layout.dart';

void main() {
  group('PhotoViewerStageLayout', () {
    test('沉浸态全端归零留白与圆角以无干扰全幅看图', () {
      for (final (isDesktop, isTablet, size) in [
        (true, false, const Size(1600, 1000)),
        (false, true, const Size(1280, 800)),
        (false, false, const Size(390, 844)),
      ]) {
        final layout = PhotoViewerStageLayout.resolve(
          viewportSize: size,
          safePadding: const EdgeInsets.only(top: 24, bottom: 20),
          isDesktop: isDesktop,
          isTablet: isTablet,
          chromeVisible: false,
          hasFilmstrip: true,
        );
        expect(layout.stagePadding, EdgeInsets.zero);
        expect(layout.imageRadius, 0.0);
        expect(layout.showStageShadow, isFalse);
      }
    });

    test('平板横屏浏览态保留展陈安全留白，展开右侧抽屉时舞台右移让位', () {
      const size = Size(1280, 800);
      final drawerWidth = photoTabletSideDrawerWidth(size.width);
      final normal = PhotoViewerStageLayout.resolve(
        viewportSize: size,
        safePadding: const EdgeInsets.only(top: 24, bottom: 20),
        isDesktop: false,
        isTablet: true,
        chromeVisible: true,
        hasFilmstrip: true,
      );
      expect(normal.stagePadding.left, greaterThanOrEqualTo(40));
      expect(normal.stagePadding.right, equals(normal.stagePadding.left));
      expect(normal.stagePadding.top, greaterThanOrEqualTo(80));
      expect(normal.stagePadding.bottom, greaterThanOrEqualTo(150));
      expect(normal.imageRadius, 8.0);
      expect(normal.showStageShadow, isTrue);

      final withDrawer = PhotoViewerStageLayout.resolve(
        viewportSize: size,
        safePadding: const EdgeInsets.only(top: 24, bottom: 20),
        isDesktop: false,
        isTablet: true,
        chromeVisible: true,
        hasFilmstrip: true,
        sidePanelOpen: true,
        sidePanelWidth: drawerWidth,
      );
      expect(withDrawer.stagePadding.right, closeTo(drawerWidth + 24.0, 0.1));
    });

    test('桌面端随胶片条显隐动态回收底部空间并避让右侧信息栏', () {
      const size = Size(1600, 1000);
      final withFilmstrip = PhotoViewerStageLayout.resolve(
        viewportSize: size,
        safePadding: EdgeInsets.zero,
        isDesktop: true,
        isTablet: false,
        chromeVisible: true,
        hasFilmstrip: true,
      );
      final withoutFilmstrip = PhotoViewerStageLayout.resolve(
        viewportSize: size,
        safePadding: EdgeInsets.zero,
        isDesktop: true,
        isTablet: false,
        chromeVisible: true,
        hasFilmstrip: false,
        sidePanelOpen: true,
        sidePanelWidth: 326,
      );
      expect(
        withFilmstrip.stagePadding.bottom,
        greaterThan(withoutFilmstrip.stagePadding.bottom),
      );
      expect(withoutFilmstrip.stagePadding.right, closeTo(350.0, 0.1));
    });

    test('手机端浏览态水平满宽且垂直避开顶底控栏', () {
      final layout = PhotoViewerStageLayout.resolve(
        viewportSize: const Size(390, 844),
        safePadding: const EdgeInsets.only(top: 44, bottom: 34),
        isDesktop: false,
        isTablet: false,
        chromeVisible: true,
        hasFilmstrip: true,
      );
      expect(layout.stagePadding.left, 0);
      expect(layout.stagePadding.right, 0);
      expect(layout.stagePadding.top, 100);
      expect(layout.stagePadding.bottom, 158);
      expect(layout.imageRadius, 0);
    });
  });

  group('resolvePhotoDisplayRect & resolvePhotoDoubleTapScale', () {
    test('高清原图完整 contain 铺满安全舞台，低分辨率小图防过度糊化放大', () {
      const stage = Rect.fromLTWH(40, 80, 1200, 620);
      final highRes = resolvePhotoDisplayRect(
        stageBounds: stage,
        aspectRatio: 3 / 2,
        naturalWidth: 4200,
        naturalHeight: 2800,
        devicePixelRatio: 2.0,
        protectLowResUpscale: true,
      );
      expect(highRes.height, closeTo(620, 0.1));
      expect(highRes.width, closeTo(930, 0.1));

      final tinyIcon = resolvePhotoDisplayRect(
        stageBounds: stage,
        aspectRatio: 1.0,
        naturalWidth: 240,
        naturalHeight: 240,
        devicePixelRatio: 2.0,
        protectLowResUpscale: true,
      );
      expect(tinyIcon.width, lessThan(400));
      expect(tinyIcon.width, closeTo(300, 0.1));
      expect(tinyIcon.height, closeTo(300, 0.1));
      expect(tinyIcon.center, stage.center);
    });

    test('宽幅全景图或跨方向图片双击优先铺满短边，标准比例走 2.4x 细节检视', () {
      final panoScale = resolvePhotoDoubleTapScale(
        stageSize: const Size(1200, 700),
        imageSize: const Size(1200, 400),
      );
      expect(panoScale, closeTo(1.75, 0.01));

      final standardScale = resolvePhotoDoubleTapScale(
        stageSize: const Size(1200, 700),
        imageSize: const Size(1050, 700),
      );
      expect(standardScale, closeTo(2.4, 0.01));
    });
  });
}
