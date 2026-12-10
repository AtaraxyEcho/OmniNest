import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/auth/auth_client.dart';

void main() {
  group('AuthClient.resolvePlatformFor', () {
    test('手机与平板按设备形态上报独立平台标识', () {
      expect(
        AuthClient.resolvePlatformFor(
          isWeb: false,
          targetPlatform: TargetPlatform.android,
          isTablet: false,
        ),
        'android',
      );
      expect(
        AuthClient.resolvePlatformFor(
          isWeb: false,
          targetPlatform: TargetPlatform.android,
          isTablet: true,
        ),
        'android-tablet',
      );
      expect(
        AuthClient.resolvePlatformFor(
          isWeb: false,
          targetPlatform: TargetPlatform.iOS,
          isTablet: false,
        ),
        'ios',
      );
      expect(
        AuthClient.resolvePlatformFor(
          isWeb: false,
          targetPlatform: TargetPlatform.iOS,
          isTablet: true,
        ),
        'ios-tablet',
      );
      expect(
        AuthClient.resolvePlatformFor(
          isWeb: true,
          targetPlatform: TargetPlatform.android,
          isTablet: true,
        ),
        'web',
      );
    });
  });

  group('AuthClient.isTabletViewport', () {
    test('冷启动首帧 physicalSize 为空时仍可按硬件显示屏尺寸准确识别平板', () {
      expect(
        AuthClient.isTabletViewport(
          displaySize: const Size(2560, 1600),
          displayDpr: 2.0,
          physicalSize: Size.zero,
          viewDpr: 2.0,
        ),
        isTrue,
      );
    });

    test('高分手机（411×914dp）识别为非平板', () {
      expect(
        AuthClient.isTabletViewport(
          displaySize: const Size(1440, 3200),
          displayDpr: 3.5,
          physicalSize: const Size(1440, 3200),
          viewDpr: 3.5,
        ),
        isFalse,
      );
    });
  });
}
