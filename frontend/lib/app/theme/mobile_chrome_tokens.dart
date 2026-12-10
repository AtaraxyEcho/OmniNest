import 'package:material_ui/material_ui.dart';

/// 移动端底部导航与迷你播放器的实底样式令牌。
abstract final class MobileChromeTokens {
  static const Color _dockDark = Color(0xFF19211F);
  static const Color _miniPlayerDark = Color(0xFF27322F);
  static const Color _dockLight = Color(0xFFFBFBF8);
  static const Color _miniPlayerLight = Color(0xFFFFFFFF);
  static const Color _darkLine = Color(0x14FFFFFF);
  static const Color _lightLine = Color(0x1418211D);

  static Color surface({
    required Brightness brightness,
    required bool miniPlayer,
  }) {
    if (brightness == Brightness.light) {
      return miniPlayer ? _miniPlayerLight : _dockLight;
    }
    return miniPlayer ? _miniPlayerDark : _dockDark;
  }

  static Color line(Brightness brightness) =>
      brightness == Brightness.light ? _lightLine : _darkLine;

  static List<BoxShadow> shadows({
    required Brightness brightness,
    required bool miniPlayer,
  }) {
    if (brightness == Brightness.light) {
      return miniPlayer
          ? const [
            BoxShadow(
              color: Color(0x4D14201A),
              blurRadius: 32,
              spreadRadius: -10,
              offset: Offset(0, 16),
            ),
            BoxShadow(
              color: Color(0x1A14201A),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ]
          : const [
            BoxShadow(
              color: Color(0x3814201A),
              blurRadius: 22,
              spreadRadius: -12,
              offset: Offset(0, 8),
            ),
          ];
    }
    return miniPlayer
        ? const [
          BoxShadow(
            color: Color(0xA6000000),
            blurRadius: 30,
            spreadRadius: -10,
            offset: Offset(0, 14),
          ),
          BoxShadow(
            color: Color(0x4D000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ]
        : const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 24,
            spreadRadius: -12,
            offset: Offset(0, 10),
          ),
        ];
  }

  static Color activeFill({
    required Brightness brightness,
    required Color accent,
  }) =>
      brightness == Brightness.light
          ? Color.lerp(accent, Colors.white, 0.55)!
          : accent;
}
