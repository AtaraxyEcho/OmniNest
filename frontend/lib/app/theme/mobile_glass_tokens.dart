import 'package:material_ui/material_ui.dart';

/// 液态玻璃内阴影参数（对齐 CSS `inset` 阴影语法）。
@immutable
class MobileInnerShadow {
  const MobileInnerShadow(
    this.color,
    this.offset,
    this.blur, [
    this.spread = 0,
  ]);

  final Color color;
  final Offset offset;
  final double blur;
  final double spread;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MobileInnerShadow &&
            other.color == color &&
            other.offset == offset &&
            other.blur == blur &&
            other.spread == spread;
  }

  @override
  int get hashCode => Object.hash(color, offset, blur, spread);
}

/// 移动端左侧导航轨（平板 `>= 700dp` 与手机矮横屏）的玻璃令牌。
///
/// 底部导航坞与迷你播放器已改用光学液态玻璃配方，见 `MobileOpticalGlassTokens`；
/// 本表只保留侧轨仍在消费的角色与两条降级回落色。
@immutable
class MobileGlassTokens {
  const MobileGlassTokens({
    required this.solidFill,
    required this.solidBorder,
    required this.landscapeRailFill,
    required this.landscapeRailHairline,
    required this.landscapeRailShadow,
    required this.landscapeRailIdleInk,
    required this.landscapeRailActiveInk,
  });

  /// 高对比度与低性能回落的不透明表面与描边。
  final Color solidFill;
  final Color solidBorder;

  // 手机横屏左侧导航轨（`liquid.css:1059-1077`）
  final Color landscapeRailFill;
  final Color landscapeRailHairline;
  final BoxShadow landscapeRailShadow;
  final Color landscapeRailIdleInk;
  final Color landscapeRailActiveInk;

  static MobileGlassTokens of(Brightness brightness) {
    return brightness == Brightness.light ? light : dark;
  }

  static final MobileGlassTokens dark = MobileGlassTokens(
    solidFill: const Color.fromRGBO(9, 13, 12, 0.94),
    solidBorder: Colors.white.withValues(alpha: 0.10),
    landscapeRailFill: const Color.fromRGBO(9, 13, 12, 0.34),
    landscapeRailHairline: Colors.white.withValues(alpha: 0.14),
    landscapeRailShadow: BoxShadow(
      color: Colors.black.withValues(alpha: 0.40),
      offset: const Offset(6, 0),
      blurRadius: 18,
      spreadRadius: -12,
    ),
    landscapeRailIdleInk: Colors.white.withValues(alpha: 0.72),
    landscapeRailActiveInk: const Color(0xFF172014),
  );

  static final MobileGlassTokens light = MobileGlassTokens(
    solidFill: const Color(0xFFFFFFFF),
    solidBorder: const Color(0xFF1C2834).withValues(alpha: 0.08),
    landscapeRailFill: Colors.white.withValues(alpha: 0.55),
    landscapeRailHairline: const Color.fromRGBO(18, 24, 20, 0.14),
    landscapeRailShadow: BoxShadow(
      color: const Color(0xFF1C2834).withValues(alpha: 0.18),
      offset: const Offset(6, 0),
      blurRadius: 18,
      spreadRadius: -12,
    ),
    landscapeRailIdleInk: const Color(0xFF1F2A24),
    // 浅色横屏窄轨激活块为深色强调色，图标需用纯白以达到 WCAG AA 对比度。
    landscapeRailActiveInk: const Color(0xFFFFFFFF),
  );
}
