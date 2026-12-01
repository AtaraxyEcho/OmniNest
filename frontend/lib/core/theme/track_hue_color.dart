import 'package:material_ui/material_ui.dart';

/// 零依赖曲目动态色相计算（与 `desktopTrackHue` 同算法）。
///
/// 消费后端扫描/刮削回填的 `track.hue`（0-359 HSV hue），未提取时回落到
/// 主题强调色；禁止使用曲目 id 哈希派生不可控色相。
Color trackHueColor(int? hue, Color fallback) {
  if (hue == null) {
    return fallback;
  }
  return HSVColor.fromAHSV(
    1,
    hue.clamp(0, 359).toDouble(),
    0.55,
    0.92,
  ).toColor();
}
