import 'package:material_ui/material_ui.dart';

/// 跨端共享的界面强调色档位（桌面端与移动端环境光色板共用同一偏好源）。
///
/// 数值对应桌面 `DesktopPalette` 柔化终值：集中放在 `app/appearance`，
/// 避免移动端外壳与主题反向依赖 `app/desktop/`。
enum DesktopAccent {
  sage('Sage', Color(0xFFB8C4A6), Color(0xFF476138)),
  mist('Mist', Color(0xFF9DB7D4), Color(0xFF3F6A93)),
  copper('Copper', Color(0xFFD1A47C), Color(0xFF8F5624)),
  iris('Iris', Color(0xFFB0A5D6), Color(0xFF6A58B0));

  const DesktopAccent(this.label, this.dark, this.light);

  /// 档位名，用于设置页色板与持久化键。
  final String label;
  final Color dark;
  final Color light;

  Color resolve({required bool isDark}) => isDark ? dark : light;

  static DesktopAccent fromName(String? name) {
    return DesktopAccent.values.firstWhere(
      (accent) => accent.name == name,
      orElse: () => DesktopAccent.sage,
    );
  }
}
