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

    test('四空间环境模式按原型梯度逐级柔化与降饱和', () {
      final immersive = AppEnvironmentPresentation.of(
        AppEnvironmentMode.immersive,
      );
      final ambient = AppEnvironmentPresentation.of(AppEnvironmentMode.ambient);
      final focus = AppEnvironmentPresentation.of(AppEnvironmentMode.focus);
      final utility = AppEnvironmentPresentation.of(AppEnvironmentMode.utility);

      expect(immersive.wallpaperOpacity, 1);
      expect(immersive.blurSigma, 0);
      expect(immersive.darkPhotoSaturate, isNull);

      expect(ambient.wallpaperOpacity, 0.48);
      expect(ambient.blurSigma, 12);
      expect(ambient.darkPhotoSaturate, 0.65);

      expect(focus.wallpaperOpacity, 0.28);
      expect(focus.blurSigma, 28);
      expect(focus.darkPhotoSaturate, 0.32);

      expect(utility.wallpaperOpacity, 0.14);
      expect(utility.blurSigma, 34);
      expect(utility.darkPhotoSaturate, 0.20);
      expect(
        utility.lightWallpaperOpacity,
        lessThan(ambient.lightWallpaperOpacity),
      );
    });

    test('四空间分支策略共享同一壁纸身份且专注/工具档暂停动态素材', () {
      for (final policy in const <AppBackdropPolicy>[
        AppBackdropPolicy.portalMobile,
        AppBackdropPolicy.ambientMedia,
        AppBackdropPolicy.focusReading,
        AppBackdropPolicy.utilitySurface,
      ]) {
        expect(policy.visible, isTrue);
      }
      expect(
        AppBackdropPolicy.portalMobile.playbackMode,
        AppBackdropPlaybackMode.continuous,
      );
      expect(
        AppBackdropPolicy.ambientMedia.playbackMode,
        AppBackdropPlaybackMode.continuous,
      );
      expect(
        AppBackdropPolicy.focusReading.playbackMode,
        AppBackdropPlaybackMode.paused,
      );
      expect(AppBackdropPolicy.focusReading.motionAllowed, isFalse);
      expect(
        AppBackdropPolicy.utilitySurface.playbackMode,
        AppBackdropPlaybackMode.paused,
      );
      expect(AppBackdropPolicy.utilitySurface.motionAllowed, isFalse);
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
