import 'package:material_ui/material_ui.dart';

/// 阅读生成式封面配色（对齐原型 reader.css 纸质编辑色板，按标题哈希稳定取色）。
class ReaderGeneratedCoverColors {
  const ReaderGeneratedCoverColors._();

  static const List<(Color, Color)> palettes = [
    (Color(0xFFD5CCAD), Color(0xFF2B271F)),
    (Color(0xFFC9B97F), Color(0xFF2A2418)),
    (Color(0xFF8F988D), Color(0xFF1D241E)),
    (Color(0xFFC4AEA2), Color(0xFF2B211C)),
  ];

  static const Color coverText = Color(0xFF26231C);
  static const Color highlightTint = Color(0xFFFFEB3B);
}

/// 影视播放与继续观看的零散 chrome 色。
class MovieChromeColors {
  const MovieChromeColors._();

  static const Color continueLabelOnImage = Color(0xE6FFFFFF);
  static const Color playerTopBarScrim = Color(0xC7000000);
  static const Color trackChipBackground = Color(0xFF2A2A36);
  static const Color trackChipText = Color(0xFFC3C0FF);
  static const Color progressTrack = Color(0x66000000);
  static const Color collectionCardScrim = Color(0x4D000000);
}

/// Portal 标题压字阴影/底色。
class PortalHeroColors {
  const PortalHeroColors._();

  static const Color titleBackdrop = Color(0xF21A2228);
}
