import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_tone_sampler.dart';

Uint8List _solidRgba(int width, int height, int r, int g, int b) {
  final bytes = Uint8List(width * height * 4);
  for (var i = 0; i < bytes.length; i += 4) {
    bytes[i] = r;
    bytes[i + 1] = g;
    bytes[i + 2] = b;
    bytes[i + 3] = 255;
  }
  return bytes;
}

Uint8List _splitTopDarkBottomBrightRgba(int width, int height) {
  final bytes = Uint8List(width * height * 4);
  final splitRow = (height * 0.45).round();
  for (var y = 0; y < height; y++) {
    final isTop = y < splitRow;
    final v = isTop ? 18 : 235;
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 4;
      bytes[i] = v;
      bytes[i + 1] = v;
      bytes[i + 2] = v;
      bytes[i + 3] = 255;
    }
  }
  return bytes;
}

void main() {
  group('sampleRgbaLuminance', () {
    test('纯暗壁纸识别为顶部与整体均偏暗', () {
      final tone = sampleRgbaLuminance(_solidRgba(8, 10, 20, 24, 28), 8, 10);
      expect(tone.isTopDark, isTrue);
      expect(tone.isOverallDark, isTrue);
      expect(tone.isOverallBright, isFalse);
    });

    test('纯亮雪景壁纸识别为高亮且顶部非暗', () {
      final tone = sampleRgbaLuminance(_solidRgba(8, 10, 242, 244, 246), 8, 10);
      expect(tone.isTopDark, isFalse);
      expect(tone.isOverallDark, isFalse);
      expect(tone.isOverallBright, isTrue);
    });

    test('上暗下亮壁纸识别为顶部偏暗而整体偏亮', () {
      final tone = sampleRgbaLuminance(
        _splitTopDarkBottomBrightRgba(8, 20),
        8,
        20,
      );
      expect(tone.isTopDark, isTrue);
      expect(tone.isOverallDark, isFalse);
    });
  });

  group('BackdropVisualData 自适配规则', () {
    test('无壁纸纯色态完全退回原主题色，无投影也无额外磨砂背板', () {
      const data = BackdropVisualData.inactive;
      expect(
        data.floatingInk(MobileEnvPalette.light),
        MobileEnvPalette.light.ink,
      );
      expect(data.floatingShadows(MobileEnvPalette.light), isNull);
      expect(data.workspaceSurfaceFill(MobileEnvPalette.light), isNull);
      expect(data.workspaceSurfaceFill(MobileEnvPalette.dark), isNull);
      expect(data.shouldUseLightInkOnTop(MobileEnvPalette.light), isFalse);
    });

    test('浅色 + 暗顶壁纸：顶部翻白字，工作区提供浅磨砂背板', () {
      const data = BackdropVisualData(
        active: true,
        tone: BackdropVisualTone(topLuminance: 0.12, overallLuminance: 0.25),
      );
      expect(data.shouldUseLightInkOnTop(MobileEnvPalette.light), isTrue);
      expect(
        data.floatingInk(MobileEnvPalette.light, topZone: true),
        MobileEnvPalette.dark.ink,
      );
      expect(
        data.floatingShadows(MobileEnvPalette.light, topZone: true),
        isNotNull,
      );
      expect(data.workspaceSurfaceFill(MobileEnvPalette.light), isNotNull);
    });

    test('浅色 + 纯亮壁纸：顶部保持深黑字，不强行翻白', () {
      const data = BackdropVisualData(
        active: true,
        tone: BackdropVisualTone.lightDefault,
      );
      expect(data.shouldUseLightInkOnTop(MobileEnvPalette.light), isFalse);
      expect(
        data.floatingInk(MobileEnvPalette.light, topZone: true),
        MobileEnvPalette.light.ink,
      );
    });

    test('深色 + 纯亮壁纸：依然使用白字且标记整体高亮供护底补强', () {
      const data = BackdropVisualData(
        active: true,
        tone: BackdropVisualTone.lightDefault,
      );
      expect(data.shouldUseLightInkOnTop(MobileEnvPalette.dark), isTrue);
      expect(data.tone.isOverallBright, isTrue);
      expect(data.workspaceSurfaceFill(MobileEnvPalette.dark), isNotNull);
    });

    test('上亮下暗壁纸识别为顶部非暗而底部偏暗，供浅色底缘柔化托底判断', () {
      const tone = BackdropVisualTone(
        topLuminance: 0.78,
        overallLuminance: 0.55,
        bottomLuminance: 0.18,
      );
      expect(tone.isTopDark, isFalse);
      expect(tone.isBottomDark, isTrue);
    });
  });
}
