import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/route/app_route_surface.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop_policy.dart';

void main() {
  group('routeBackdropPolicy', () {
    test('移动壳层：媒体路由 ambient、阅读 focus、其余 utility', () {
      expect(
        routeBackdropPolicy('/photos/albums/1', mobileShell: true),
        AppBackdropPolicy.ambientMedia,
      );
      expect(
        routeBackdropPolicy('/video/xyz/play', mobileShell: true),
        AppBackdropPolicy.ambientMedia,
      );
      expect(
        routeBackdropPolicy('/music/history', mobileShell: true),
        AppBackdropPolicy.ambientMedia,
      );
      expect(
        routeBackdropPolicy('/reader/items/9/chapters/1', mobileShell: true),
        AppBackdropPolicy.focusReading,
      );
      expect(
        routeBackdropPolicy('/profile', mobileShell: true),
        AppBackdropPolicy.utilitySurface,
      );
      expect(
        routeBackdropPolicy('/notifications', mobileShell: true),
        AppBackdropPolicy.utilitySurface,
      );
    });

    test('桌面端：照片/阅读静态快照，影视与系统页让出壁纸', () {
      // 样例 `useBackdropActive` 在 scope=all 下不按路由屏蔽壁纸；
      // 只有播放器/阅读会暂停动态素材（`BackdropLayer` 的 paused）。
      expect(
        routeBackdropPolicy('/photos/albums/1', mobileShell: false),
        AppBackdropPolicy.staticContent,
      );
      expect(
        routeBackdropPolicy('/reader/items/9', mobileShell: false),
        AppBackdropPolicy.staticContent,
      );
      expect(
        routeBackdropPolicy('/video/xyz', mobileShell: false),
        AppBackdropPolicy.content,
      );
      expect(
        routeBackdropPolicy('/music/history', mobileShell: false),
        AppBackdropPolicy.content,
      );
      expect(
        routeBackdropPolicy('/profile', mobileShell: false),
        AppBackdropPolicy.content,
      );
      expect(
        routeBackdropPolicy('/admin/overview', mobileShell: false),
        AppBackdropPolicy.content,
      );
    });

    test('桌面端所有路由策略都允许壁纸层透出', () {
      const paths = <String>[
        '/profile',
        '/admin/overview',
        '/video',
        '/video/xyz',
        '/music/history',
        '/photos/albums/1',
        '/reader/items/9',
      ];
      for (final path in paths) {
        expect(
          routeBackdropPolicy(path, mobileShell: false).visible,
          isTrue,
          reason: '$path should let the shell wallpaper show through',
        );
      }
    });

    test('四空间环境模式均保持 100% 壁纸清晰度且不强加环境模糊', () {
      for (final mode in AppEnvironmentMode.values) {
        final presentation = AppEnvironmentPresentation.of(mode);
        expect(presentation.wallpaperOpacity, 1);
        expect(presentation.lightWallpaperOpacity, 1);
        expect(presentation.blurSigma, 0);
        expect(presentation.blurSigmaFor(light: false), 0);
        expect(presentation.blurSigmaFor(light: true), 0);
        expect(presentation.darkPhotoSaturate, isNull);
        expect(presentation.hasLightPhotoFilter, isFalse);
      }
    });

    test('四空间分支策略全部可见、允许连贯播放且共享同一壁纸身份', () {
      for (final policy in const <AppBackdropPolicy>[
        AppBackdropPolicy.portalMobile,
        AppBackdropPolicy.ambientMedia,
        AppBackdropPolicy.focusReading,
        AppBackdropPolicy.utilitySurface,
      ]) {
        expect(policy.visible, isTrue);
        expect(policy.motionAllowed, isTrue);
        expect(policy.playbackMode, AppBackdropPlaybackMode.continuous);
      }
      expect(
        AppBackdropPolicy.portalMobile.environmentMode,
        AppEnvironmentMode.immersive,
      );
      expect(
        AppBackdropPolicy.ambientMedia.environmentMode,
        AppEnvironmentMode.ambient,
      );
      expect(
        AppBackdropPolicy.focusReading.environmentMode,
        AppEnvironmentMode.focus,
      );
      expect(
        AppBackdropPolicy.utilitySurface.environmentMode,
        AppEnvironmentMode.utility,
      );
    });
  });
}
