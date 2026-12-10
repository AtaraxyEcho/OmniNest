import 'package:material_ui/material_ui.dart';

/// Reader 首页分区、书轨和封面尺寸，按移动原型的断点与轨道节奏取值。
abstract final class ReaderSpaceMetrics {
  static const double sectionHeaderBottom = 13;
  static const double sectionTitleGap = 3;
  static const double coverCaptionGap = 11;
  static const double authorCaptionGap = 2;
  static const double recentGridColumnGap = 14;
  static const double railItemGap = 14;
  static const double railMinimumWidth = 72;
  static const double railBottomPadding = 4;
  static const double railTopPadding = 2;
  static const double railBottomGap = 18;

  /// 字体行高与比例封面按设备像素取整时保留微量余量，避免书轨 Flex 亚像素溢出。
  static const double railTrackRoundingAllowance = 1;
  static const double recentSectionBottomGap = 18;
  static const double sectionBottomGap = 33;
  static const double librarySectionBottomGap = 33;
  static const double continueTopGap = 4;
  static const double continueBottomGap = 14;
  static const double insightBottomGap = 12;
  static const double contentSurfaceOpacity = 0.34;
  static const double bookCoverAspectRatio = 2 / 3;

  static int recentColumnsFor(Size size) {
    final isTablet = _shortSide(size) >= 700;
    final isLandscape = size.width > size.height;
    if (isTablet) return isLandscape ? 6 : 5;
    return isLandscape ? 4 : 3;
  }

  static int railColumnsFor(Size size) {
    final isTablet = _shortSide(size) >= 700;
    final isLandscape = size.width > size.height;
    if (isTablet) return isLandscape ? 7 : 5;
    return isLandscape ? 5 : 3;
  }

  static double _shortSide(Size size) =>
      size.width < size.height ? size.width : size.height;
}
