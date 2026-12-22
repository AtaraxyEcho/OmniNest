import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';

/// 浅极性功能前景的对比度闸门（纸面表 + 摄影表）。
///
/// 浅实例里有几个角色是把暗档粉彩逐字抄过来的（`storageCloud`、`folderGlyph`、
/// `storageProgressFill`），它们在深玻璃上没问题，压在纸面上只有 1.38-1.88:1，
/// 于是 Files 首页的存储卡云图标、四枚分区入口图标和存储进度条在浅色模式下
/// 几乎看不见。
///
/// 这张表钉的是"浅实例作为纸面表，其前景角色必须在纸面上过 AA"这一不变量。
/// `folderGlyph` 当前唯一的落点其实在首页摄影面（深玻璃），那里由
/// `lightPhotographic` 覆盖回粉彩；把它留在闸门里是为了这条不变量——
/// 若哪天去掉那条覆盖，纸面值本身必须是可读的。
///
/// 本闸门同时显式列出**已知的**低于阈值档位：那几档是样例刻意设的弱化层
///（见 `MobileEnvPalette` 类注释的取值规则②），改它们等于改视觉层级，
/// 属于待决的设计取舍而不是笔误，所以记在这里而不是悄悄放宽阈值。
void main() {
  const paper = Color(0xFFFBFBF8); // 原型 `light.css` sheet 面（--surface-solid）

  // 前景角色 -> 取值器。函数字面量不能进 const，故用 final。
  final requiredOnPaper = <String, Color Function(MobileEnvPalette)>{
    'ink': (p) => p.ink,
    'inkMuted': (p) => p.inkMuted,
    'inkFaint': (p) => p.inkFaint,
    'microLabelInk': (p) => p.microLabelInk,
    'groupLabelInk': (p) => p.groupLabelInk,
    'eyebrowInk': (p) => p.eyebrowInk,
    'accentInk': (p) => p.accentInk,
    'statusWarning': (p) => p.statusWarning,
    'statusDanger': (p) => p.statusDanger,
    'folderGlyph': (p) => p.folderGlyph,
    'storageCloud': (p) => p.storageCloud,
    'appearanceOptionInk': (p) => p.appearanceOptionInk,
    'segmentActiveInk': (p) => p.segmentActiveInk,
    'white52': (p) => p.white52,
    'white46': (p) => p.white46,
    'white70': (p) => p.white70,
    'white78': (p) => p.white78,
  };

  for (final entry in requiredOnPaper.entries) {
    test('浅实例前景角色 ${entry.key} 在纸面上过 AA', () {
      final color = entry.value(MobileEnvPalette.light);
      expect(
        _contrast(color, paper),
        greaterThanOrEqualTo(4.5),
        reason:
            '${entry.key} 压在 $paper 上只有 '
            '${_contrast(color, paper).toStringAsFixed(2)}:1',
      );
    });
  }

  test('图形进度条色与弱化档对比度满足 WCAG 1.4.11 与预期梯度', () {
    final light = MobileEnvPalette.light;
    expect(
      _contrast(light.storageProgressFill, paper),
      greaterThanOrEqualTo(3.0),
    );
    expect(_contrast(light.ink40, paper), greaterThanOrEqualTo(2.2));
    expect(_contrast(light.white43, paper), greaterThanOrEqualTo(2.4));
  });

  test('原型 `light.css` 下摄影面与画布面同源且壁纸区渐隐过渡平滑', () {
    final light = MobileEnvPalette.light;
    expect(MobileEnvPalette.lightPhotographic.folderGlyph, light.folderGlyph);
    expect(light.sceneVeilTop.a, closeTo(0.0, 0.05));
    expect(light.sceneVeilBottom.a, closeTo(0.6, 0.05));
    expect(MobileEnvPalette.dark.sceneVeilBottom.a, 1.0);
  });
}

double _contrast(Color foreground, Color background) {
  final blended = Color.alphaBlend(foreground, background);
  final lighter = math.max(
    blended.computeLuminance(),
    background.computeLuminance(),
  );
  final darker = math.min(
    blended.computeLuminance(),
    background.computeLuminance(),
  );
  return (lighter + 0.05) / (darker + 0.05);
}
