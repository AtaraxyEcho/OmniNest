import 'package:material_ui/material_ui.dart';

/// 跨端共享的界面强调色档位（桌面端与移动端环境光色板共用同一偏好源）。
///
/// 数值对应桌面 `DesktopPalette` 柔化终值：集中放在 `app/appearance`，
/// 避免移动端外壳与主题反向依赖 `app/desktop/`。
enum DesktopAccent {
  // 对齐原型 quiet.css:135-138 与 mobile/light.css:37-40,157-161 统一四强调色板。
  sage('Sage', Color(0xFFB8C4A6), Color(0xFF4B633C), Color(0xFF141C12)),
  mist('Mist', Color(0xFF8FB2D6), Color(0xFF3A6694), Color(0xFF0E1722)),
  copper('Copper', Color(0xFFD6A67A), Color(0xFF945724), Color(0xFF1F140A)),
  iris('Iris', Color(0xFFA99BD8), Color(0xFF6552A8), Color(0xFF161224));

  const DesktopAccent(this.label, this.dark, this.light, this.darkInk);

  /// 档位名，用于设置页色板与持久化键。
  final String label;
  final Color dark;
  final Color light;
  final Color darkInk;

  static const Color lightInk = Color(0xFFFFFFFF);

  Color resolve({required bool isDark}) => isDark ? dark : light;

  Color resolveInk({required bool isDark}) => isDark ? darkInk : lightInk;

  static DesktopAccent fromName(String? name) {
    return DesktopAccent.values.firstWhere(
      (accent) => accent.name == name,
      orElse: () => DesktopAccent.sage,
    );
  }
}
