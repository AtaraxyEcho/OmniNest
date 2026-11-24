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
    expect(skin.text2, const Color(0xFFA4A59D));
    expect(skin.text3, const Color(0xFF85877E));
    expect(skin.accent, const Color(0xFFB8C4A6));
    expect(skin.accentInk, const Color(0xFF0A1411));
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
    expect(skin.card, DesktopPalette.bgLight.withValues(alpha: 0.55));
    expect(skin.text, const Color(0xFF272B23));
    expect(skin.text2, const Color(0xFF565B4E));
    expect(skin.text3, const Color(0xFF6A6F61));
    expect(skin.accent, const Color(0xFF476138));
    expect(skin.accentInk, const Color(0xFFFFFFFF));
    expect(skin.warm, const Color(0xFF85582C));
    expect(skin.veil, const Color(0xFFEEF0EC).withValues(alpha: 0.80));
  });
}
