import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';

/// 桌面深浅色板逐值对齐原型 `desktop.css:18-36`。
///
/// 用户反馈的「深浅模式颜色不一致」先由这里排掉令牌漂移；真实观感偏差若
/// 仍存在，就只剩环境光/覆盖层级这类合成问题，不应再手改语义色。
void main() {
  test('桌面暗色令牌与样例一致', () {
    final skin = DesktopSkin.resolve(isDark: true, accent: DesktopAccent.sage);
    expect(skin.bg, const Color(0xFF141514));
    expect(skin.bg2, const Color(0xFF191A18));
    expect(skin.panelSolid, const Color(0xFF20211E));
    expect(skin.panel, const Color(0xFF1D1E1B));
    expect(skin.card, DesktopPalette.cardBaseDark.withValues(alpha: 0.58));
    expect(skin.text, const Color(0xFFEBECE5));
    expect(skin.text2, const Color(0xFFADAFA6));
    expect(skin.text3, const Color(0xFF95988F));
    expect(skin.accent, const Color(0xFFB8C4A6));
    expect(skin.accentInk, const Color(0xFF141C12));
    expect(skin.warm, const Color(0xFFC0AB89));
    expect(skin.veil.a, closeTo(0.72, 0.005));
    expect(DesktopPalette.danger, const Color(0xFFC9534B));
  });

  test('桌面浅色令牌与样例一致', () {
    final skin = DesktopSkin.resolve(isDark: false, accent: DesktopAccent.sage);
    expect(skin.bg, const Color(0xFFECEAE2));
    expect(skin.bg2, const Color(0xFFE4E2D9));
    expect(skin.panelSolid, const Color(0xFFFDFCF9));
    expect(skin.panel, const Color(0xFFFBFAF6));
    expect(skin.card, DesktopPalette.panelSolidLight);
    expect(skin.text, const Color(0xFF232720));
    expect(skin.text2, const Color(0xFF3B4638));
    expect(skin.text3, const Color(0xFF515D4C));
    expect(skin.accent, const Color(0xFF4B633C));
    expect(skin.accentInk, const Color(0xFFFFFFFF));
    expect(skin.warm, const Color(0xFF85582C));
    expect(skin.veil, const Color(0xFFEEF0EC).withValues(alpha: 0.80));
  });

  test('四档强调色与原型 quiet.css / light.css 逐值一致', () {
    expect(DesktopAccent.sage.dark, const Color(0xFFB8C4A6));
    expect(DesktopAccent.sage.light, const Color(0xFF4B633C));
    expect(DesktopAccent.sage.darkInk, const Color(0xFF141C12));
    expect(DesktopAccent.mist.dark, const Color(0xFF8FB2D6));
    expect(DesktopAccent.mist.light, const Color(0xFF3A6694));
    expect(DesktopAccent.mist.darkInk, const Color(0xFF0E1722));
    expect(DesktopAccent.copper.dark, const Color(0xFFD6A67A));
    expect(DesktopAccent.copper.light, const Color(0xFF945724));
    expect(DesktopAccent.copper.darkInk, const Color(0xFF1F140A));
    expect(DesktopAccent.iris.dark, const Color(0xFFA99BD8));
    expect(DesktopAccent.iris.light, const Color(0xFF6552A8));
    expect(DesktopAccent.iris.darkInk, const Color(0xFF161224));
  });

  test('壳层 chrome 与连续过渡令牌对齐 CSS 极性', () {
    final dark = DesktopSkin.resolve(isDark: true, accent: DesktopAccent.sage);
    final light = DesktopSkin.resolve(
      isDark: false,
      accent: DesktopAccent.sage,
    );

    expect(dark.lightProgress, 0.0);
    expect(dark.shellChromeSurface, dark.bg.withValues(alpha: 0.38));

    expect(light.lightProgress, 1.0);
    expect(light.shellChromeSurface, light.bg.withValues(alpha: 0.68));

    final quarter = dark.lerp(light, 0.25);
    final mid = dark.lerp(light, 0.5);
    final threeQuarter = dark.lerp(light, 0.75);
    expect(mid.lightProgress, closeTo(0.5, 0.001));
    expect(
      mid.shellChromeSurface,
      Color.lerp(
        mid.bg.withValues(alpha: 0.38),
        mid.bg.withValues(alpha: 0.68),
        mid.lightProgress,
      ),
    );
    expect(quarter.shellChromeSurface.a, closeTo(0.38 + 0.30 * 0.25, 0.005));
    expect(mid.shellChromeSurface.a, closeTo(0.53, 0.005));
    expect(
      threeQuarter.shellChromeSurface.a,
      closeTo(0.38 + 0.30 * 0.75, 0.005),
    );
    expect(
      quarter.shellChromeSurface.computeLuminance(),
      lessThan(mid.shellChromeSurface.computeLuminance()),
    );
    expect(
      mid.shellChromeSurface.computeLuminance(),
      lessThan(threeQuarter.shellChromeSurface.computeLuminance()),
    );
  });

  test('浅色 Files 主容器与吸顶表头令牌与样例一致', () {
    expect(DesktopPalette.filesMainSurfaceLight, const Color(0xCCF7F9F6));
    expect(DesktopPalette.filesHeadSurfaceLight, const Color(0xEBF7F9F6));
  });
}
