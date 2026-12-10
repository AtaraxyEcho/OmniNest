import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';

void main() {
  group('shouldUseResponsiveMobileShell', () {
    test('桌面原生应用任意窗口宽度恒定保留桌面壳层（不做跨端宽度断点）', () {
      expect(
        shouldUseResponsiveMobileShell(mobilePlatform: false, width: 360),
        isFalse,
      );
      expect(
        shouldUseResponsiveMobileShell(mobilePlatform: false, width: 899),
        isFalse,
      );
      expect(
        shouldUseResponsiveMobileShell(mobilePlatform: false, width: 900),
        isFalse,
      );
      expect(
        shouldUseResponsiveMobileShell(mobilePlatform: false, width: 3840),
        isFalse,
      );
    });

    test('Web 端严格按宿主设备区分壳层：桌面浏览器恒走桌面壳，移动/平板浏览器恒走移动壳', () {
      // 桌面浏览器（宿主 OS 为桌面系统）任意宽窄窗 → 桌面布局。
      expect(
        resolveMobileShell(
          mobilePlatform: false,
          web: true,
          hostPlatform: TargetPlatform.windows,
          width: 360,
        ),
        isFalse,
      );
      expect(
        resolveMobileShell(
          mobilePlatform: false,
          web: true,
          hostPlatform: TargetPlatform.macOS,
          width: 899,
        ),
        isFalse,
      );
      // 手机浏览器窄屏 → 移动布局。
      expect(
        resolveMobileShell(
          mobilePlatform: false,
          web: true,
          hostPlatform: TargetPlatform.android,
          width: 414,
        ),
        isTrue,
      );
      expect(
        resolveMobileShell(
          mobilePlatform: false,
          web: true,
          hostPlatform: TargetPlatform.iOS,
          width: 390,
        ),
        isTrue,
      );
      // 平板浏览器横屏宽屏 → 仍保持移动/平板壳层，不跨端跳入桌面壳。
      expect(
        resolveMobileShell(
          mobilePlatform: false,
          web: true,
          hostPlatform: TargetPlatform.android,
          width: 1200,
        ),
        isTrue,
      );
    });

    test('Android 和 iOS 原生端在平板宽度继续使用移动端信息架构', () {
      expect(
        shouldUseResponsiveMobileShell(mobilePlatform: true, width: 1280),
        isTrue,
      );
    });
  });
}
