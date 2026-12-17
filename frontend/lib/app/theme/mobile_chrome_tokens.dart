import 'package:material_ui/material_ui.dart';

/// 移动端底部导航、平板侧轨与悬浮播放条的纯中性/玻璃样式令牌
/// （严格对齐 `mobile/chrome.css`、`mobile/surface.css`、`mobile/tablet.css` 与 `mobile/glass.css`）。
abstract final class MobileChromeTokens {
  static const Color _dockDark = Color(0xFF161618);
  static const Color _miniPlayerDark = Color(0xFF1C1C1F);
  static const Color _dockLight = Color(0xFFFFFFFF);
  static const Color _miniPlayerLight = Color(0xFFFFFFFF);
  static const Color _darkLine = Color(0x0DFFFFFF);
  static const Color _darkMiniLine = Color(0x0EFFFFFF);
  static const Color _lightLine = Color(0x0E000000);

  // 平板侧轨纯中性实底与在线状态点 / 未读角标（`surface.css:114-120` & `tablet.css:337-346`）。
  static const Color railSolidDark = Color(0xFF1C1C1E);
  static const Color railSolidGliderDark = Color(0xFF323236);
  static const Color railSolidLight = Color(0xFFFFFFFF);
  static const Color railSolidGliderLight = Color(0xFFEFEFF4);
  static const Color railOnlineDot = Color(0xFF6CC98D);
  static const Color railOnlineRingDark = Color(0xD9101412);
  static const Color railOnlineRingLight = Color(0xEBFFFFFF);
  static const Color railUnreadBadgeBg = Color(0xFFE25D4C);
  static const Color railDarkInk = Color(0xFFF5F5F7);
  static const Color railDarkMuted = Color(0xFF8E8E93);
  static const Color railLightInk = Color(0xFF111113);
  static const Color railLightMuted = Color(0xFF6C6C70);

  // 平板侧轨玻璃面（`glass.css:392-480`）。
  static const Color railGlassDarkTop = Color(0x6612141A);
  static const Color railGlassDarkBottom = Color(0x7A0A0C10);
  static const Color railGlassLightTop = Color(0x75FFFFFF);
  static const Color railGlassLightBottom = Color(0x52F6F8FB);
  static const Color railGlassOnDarkBgTop = Color(0x2EFFFFFF);
  static const Color railGlassOnDarkBgBottom = Color(0x14FFFFFF);

  // 平板横向停靠播放条（`.tb-player`, `tablet.css:375-460`）。
  static const Color tbpDarkInk = Color(0xFFF7F9F7);
  static const Color tbpDarkInk2 = Color(0xE0F7F9F7);
  static const Color tbpDarkMuted = Color(0xA8F7F9F7);
  static const Color tbpDarkGlassTop = Color(0x75161A20);
  static const Color tbpDarkGlassMid = Color(0x5C0A0D12);
  static const Color tbpDarkGlassBottom = Color(0x6B0F1319);
  static const Color tbpLightInk = Color(0xFF0F1714);
  static const Color tbpLightInk2 = Color(0xFF223029);
  static const Color tbpLightMuted = Color(0xFF46544B);
  static const Color tbpLightGlassTop = Color(0xB8FFFFFF);
  static const Color tbpLightGlassBottom = Color(0x94F5F7FA);
  static const Color tbpLightTrack = Color(0x2E121C16);
  static const Color tbpLightEdge = Color(0x1A121C16);
  static const Color tbpHeartActiveDark = Color(0xFFF08A7E);
  static const Color tbpHeartActiveLight = Color(0xFFC43B32);
  static const Color tbpDarkTextShadow = Color(0x70000000);

  static Color surface({
    required Brightness brightness,
    required bool miniPlayer,
    Color? ambientTint,
  }) {
    if (brightness == Brightness.light) {
      return miniPlayer ? _miniPlayerLight : _dockLight;
    }
    if (!miniPlayer) {
      return _dockDark;
    }
    if (ambientTint == null) {
      return _miniPlayerDark;
    }
    return Color.lerp(_miniPlayerDark, ambientTint, 0.14)!;
  }

  static Color line(Brightness brightness, {bool miniPlayer = false}) {
    if (brightness == Brightness.light) {
      return _lightLine;
    }
    return miniPlayer ? _darkMiniLine : _darkLine;
  }

  static List<BoxShadow> shadows({
    required Brightness brightness,
    required bool miniPlayer,
  }) {
    if (brightness == Brightness.light) {
      return const [
        BoxShadow(
          color: Color(0x24000000),
          blurRadius: 26,
          spreadRadius: -10,
          offset: Offset(0, 10),
        ),
        BoxShadow(
          color: Color(0x0D000000),
          blurRadius: 6,
          spreadRadius: -1,
          offset: Offset(0, 2),
        ),
      ];
    }
    return miniPlayer
        ? const [
          BoxShadow(
            color: Color(0xC7000000),
            blurRadius: 30,
            spreadRadius: -6,
            offset: Offset(0, 12),
          ),
          BoxShadow(
            color: Color(0x6B000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ]
        : const [
          BoxShadow(
            color: Color(0xD1000000),
            blurRadius: 36,
            spreadRadius: -6,
            offset: Offset(0, 14),
          ),
          BoxShadow(
            color: Color(0x7A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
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
