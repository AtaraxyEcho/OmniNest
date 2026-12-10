import 'package:material_ui/material_ui.dart';

/// 阅读空间封面与设置面板的固定色。
///
/// 书轨封面是纸色插画，两极性同值；设置面板的滑轨阴影同理，
/// 不随主题翻转。
abstract final class ReaderSpaceColors {
  /// 无封面时的纸封三色轮换：纸色与首字母墨色。
  static const List<(Color, Color)> coverPaperPalette = [
    (Color(0xFFC9B97F), Color(0xFF2B2924)),
    (Color(0xFF8F988D), Color(0xFF161C19)),
    (Color(0xFFC4AEA2), Color(0xFF2B2924)),
  ];

  /// 纸封书脊高光。
  static const Color coverSpineHighlight = Color(0x29FFFFFF);

  /// 设置面板浅态旋钮投影。
  static const Color knobShadow = Color(0x401A1D1B);

  /// 详情页收藏心形激活态（珊瑚红，对齐原型 `#ef8e8e`）。
  static const Color favoriteCoral = Color(0xFFEF8E8E);

  /// 详情页「已读完」状态胶囊（对齐原型 `.rd-chips .st.Finished` 的 `#9bd18d`）。
  static const Color statusFinished = Color(0xFF9BD18D);

  /// 沉浸封面顶部渐变暗幕与卡片底幕。
  static const Color heroWashScrimTop = Color(0x660B100D);
  static const Color heroWashScrimMid = Color(0xB80B100D);
}
