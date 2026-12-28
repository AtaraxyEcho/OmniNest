/// 阅读器高亮预设色板（5 档出版水彩调：暖黄 / 青绿 / 雾灰湖蓝 / 珊瑚粉 / 淡紫）。
///
/// 历史数据库中的旧色批注在渲染层直接按十六进制解析，保持 100% 向下兼容。
class ReaderHighlightPalette {
  const ReaderHighlightPalette._();

  static const String defaultColor = '#F2D36B';

  static const List<String> colors = <String>[
    '#F2D36B',
    '#8CC5B2',
    '#84B4D8',
    '#E69A8D',
    '#A99BD8',
  ];
}
