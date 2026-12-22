import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/global_theme_colors.dart';

/// 移动端工作台使用的尺寸与动效令牌。
abstract final class MobileLayoutTokens {
  /// 页面左右留白取样例的**主内容**档：`.content-scroll`、`.module-overlay > main`、
  /// `.search-overlay main`、`.book-detail-scroll`、`.weather-sheet > main` 都是 20。
  /// 样例的 16 属于底部抽屉（`.glass-sheet`/`.account-sheet`/`.notif-settings`
  /// 的 `10px 16px`），不是页面；顶栏本来就写死 20，取 16 会让正文左缘与顶栏差 4px。
  static const double horizontalPadding = 20;
  static const double sheetHorizontalPadding = 16;
  static const double tabletHorizontalPadding = 24;
  static const double sectionGap = 24;
  static const double itemGap = 12;
  static const double sheetRadius = 28;
  static const double radius = 8;
  static const double minimumTarget = 48;
  static const double secondaryTargetHeight = 44;
  static const double listRowHeight = 64;

  /// 平板及以上壳层内容（底栏 tab 组、迷你播放条、顶栏搜索框）的最大
  /// 宽度：超出部分两侧留白交给壁纸/玻璃，避免控件被整屏拉伸。
  static const double chromeMaxWidth = 720;

  static const double loginPhoneCardWidth = 360;
  static const double loginShortLandscapeCardWidth = 420;
  static const double loginTabletCardWidth = 460;
  static const double loginTabletSplitMinFormWidth = 420;
  static const double loginTabletSplitMaxFormWidth = 540;
  static const double loginTabletFieldHeight = 56;
  static const double loginShortLandscapeFieldHeight = 40;
  static const double loginShortLandscapeButtonHeight = 42;
  static const double loginOtpCellWidth = 42;
  static const double loginOtpCellHeight = 52;
  static const double loginOtpCellGap = 8;
  static const double loginOtpCellRadius = 12;
  static const double loginCardRadius = 26;
  static const double loginTabletCardRadius = 30;
  static const EdgeInsets loginPhoneCardPadding = EdgeInsets.fromLTRB(
    22,
    26,
    22,
    22,
  );
  static const EdgeInsets loginTabletCardPadding = EdgeInsets.fromLTRB(
    36,
    38,
    36,
    32,
  );
  static const EdgeInsets loginShortLandscapeCardPadding = EdgeInsets.fromLTRB(
    22,
    16,
    22,
    14,
  );
  static const EdgeInsets loginTabletSplitCardPadding = EdgeInsets.symmetric(
    vertical: 28,
    horizontal: 4,
  );

  /// 底部悬浮栈（迷你播放器 + 导航坞）共用的左右留白与底距（样例 `px-page-margin` / `pb-gutter-lg`）。
  static const double bottomStackPadding = 16;

  /// 迷你播放器与导航坞之间的间隙（样例 `gap-gutter-sm`）。
  static const double bottomStackGap = 8;

  /// 导航坞高度：内边距 6 + 舱位（上下 6 + 图标 20 + 间隙 2 + 标签 14）+ 内边距 6。
  static const double bottomDockHeight = 60;
  static const double bottomDockInnerPadding = 6;
  static const double bottomDockItemVerticalPadding = 6;
  static const double bottomDockIconSize = 20;
  static const double bottomDockItemGap = 2;

  /// 标签行在 1.0 字号下的行高（样例 `label-sm` 11/14），用于按无障碍字号推算坞高。
  static const double bottomDockLabelExtent = 14;

  /// 选中舱位光学水滴宽度（样例 `.optical-droplet` 72px）。
  static const double bottomDockDropletWidth = 72;

  /// 迷你播放器卡片几何（样例 `rounded-lg` 24 + `px-12` / `py-8` + 40 封面）。
  static const double miniPlayerRadius = 24;
  static const double miniPlayerPaddingHorizontal = 12;
  static const double miniPlayerPaddingVertical = 8;
  static const double miniPlayerArtworkSize = 40;
  static const double miniPlayerArtworkRadius = 12;
  static const double miniPlayerShortLandscapeArtworkSize = 38;
  static const double miniPlayerControlSize = 44;
  static const double miniPlayerTabletControlSize = 44;
  static const double miniPlayerProgressInset = 12;
  static const double miniPlayerProgressHeight = 2.5;

  /// 迷你播放器文案块在 1.0 字号下的高度（样例 13/18 + 12/16），用于按无障碍字号推算卡高。
  static const double miniPlayerTextExtent = 34;

  static const double miniPlayerTabletDockReserve = 96;
  static const double miniPlayerShortLandscapeDockReserve = 60;
  static const double miniPlayerTabletArtworkSize = 48;
  static const double miniPlayerTabletWideArtworkSize = 52;
  static const double miniPlayerTabletWidthMin = 320;
  static const double miniPlayerTabletWidthMax = 460;
  static const double miniPlayerTabletWidthRatio = 0.34;
  static const double miniPlayerTabletGutter = 36;
  static const double miniPlayerTabletWideGutter = 40;

  /// 达到该宽度后顶栏展示展开搜索框（替代标题右侧的搜索图标）。
  static const double topBarSearchMinWidth = 840;

  /// 展开搜索框的最大宽度：平板整条顶栏直接拉满会压过标题与操作区。
  static const double topBarSearchMaxWidth = 460;

  static const Duration pressDuration = Duration(milliseconds: 180);
  static const Duration stateDuration = Duration(milliseconds: 420);
  static const Duration pageDuration = Duration(milliseconds: 240);
  static const Curve motionCurve = Cubic(0.32, 0.72, 0.0, 1.0);

  static EdgeInsets pagePadding(BuildContext context) {
    return EdgeInsets.symmetric(
      horizontal:
          MediaQuery.sizeOf(context).width >= 600
              ? tabletHorizontalPadding
              : horizontalPadding,
    );
  }

  /// 定高容器随无障碍字号的放大倍率，区间与组合缩放封顶同源（1.0~1.6）。
  ///
  /// 移动壳层多数卡片与轨道是写死高度，1.6x 下正文会顶穿容器；稿子的
  /// 微型字号不放大（签名密度），因此改容器自撑而不是改字号。
  static double textHeightScale(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6).toDouble();
  }

  /// 按无障碍字号放大一个基准高度。
  static double scaleHeight(BuildContext context, double baseHeight) {
    return baseHeight * textHeightScale(context);
  }

  /// 导航坞在当前无障碍字号下的自然高度：标签行随字号放大，其余几何固定。
  static double bottomDockHeightFor(BuildContext context) {
    return bottomDockHeight +
        bottomDockLabelExtent * (textHeightScale(context) - 1.0);
  }

  /// 迷你播放器在当前无障碍字号下的自然高度：封面与文案块取高者。
  static double miniPlayerHeightFor(
    BuildContext context, {
    required double artworkSize,
  }) {
    final textExtent = miniPlayerTextExtent * textHeightScale(context);
    return miniPlayerPaddingVertical * 2 +
        (artworkSize > textExtent ? artworkSize : textExtent);
  }
}

@immutable
class MobileSemanticColors {
  const MobileSemanticColors({
    required this.pageMask,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSelected,
    required this.textPrimary,
    required this.textSecondary,
    required this.outline,
    required this.musicAccent,
    required this.warmAccent,
    required this.danger,
    required this.success,
  });

  final Color pageMask;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceSelected;
  final Color textPrimary;
  final Color textSecondary;
  final Color outline;
  final Color musicAccent;
  final Color warmAccent;
  final Color danger;
  final Color success;
}

extension MobileThemeContext on BuildContext {
  MobileSemanticColors get mobileColors {
    final scheme = Theme.of(this).colorScheme;
    final semantic = Theme.of(this).extension<GlobalThemeColors>();
    return MobileSemanticColors(
      pageMask: scheme.surface,
      surface: scheme.surfaceContainerLow,
      surfaceRaised: scheme.surfaceContainer,
      surfaceSelected: scheme.primaryContainer,
      textPrimary: scheme.onSurface,
      textSecondary: scheme.onSurfaceVariant,
      outline: scheme.outlineVariant,
      musicAccent: scheme.primary,
      warmAccent: scheme.tertiary,
      danger: scheme.error,
      success: semantic?.success ?? scheme.primary,
    );
  }
}
