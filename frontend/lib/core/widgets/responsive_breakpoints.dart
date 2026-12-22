import 'dart:ui' show Size;

/// 移动端壳层四档视口分级，与移动端适配原型 media query 一一对应。
enum MobileViewportTier {
  /// 手机竖屏（width < 600 且非矮横屏）：底部悬浮胶囊 + 贴靠迷你播放器。
  phonePortrait,

  /// 手机矮横屏（height <= 480 且横屏）：64dp+安全区左侧极简图标轨 + 右下紧缩迷你播放器。
  phoneShortLandscape,

  /// 竖屏小平板 / 折叠屏中档（600 <= width < 700）：居中限宽底部胶囊与迷你播放器。
  tabletPortrait,

  /// 平板侧轨档（width >= 700 且运行于移动壳层）：96/100dp 玻璃左轨 + 右下 320-460dp 迷你播放器。
  tabletRail,
}

/// 移动/平板四档设备形态枚举（严格对齐原型 `src/mobile/useLayout.ts:3`）。
enum DeviceLayoutTier {
  phonePortrait,
  phoneLandscape,
  tabletPortrait,
  tabletLandscape,
}

/// 移动端/平板四档横竖屏布局参数（严格对齐原型 `src/mobile/useLayout.ts`）。
class MobileResponsiveLayout {
  const MobileResponsiveLayout({
    required this.tier,
    required this.tablet,
    required this.landscape,
    required this.recentCount,
    required this.gridColumns,
    required this.railCount,
  });

  final DeviceLayoutTier tier;
  final bool tablet;
  final bool landscape;
  final int recentCount;
  final int gridColumns;
  final int railCount;
}

/// 统一响应式断点常量。
///
/// 所有模块共享同一套断点值，避免各模块自定义不同阈值。
class ResponsiveBreakpoints {
  const ResponsiveBreakpoints._();

  /// 手机上限：600px 以下为手机布局。
  static const double mobile = 600;

  /// 平板上限：600-900px 为平板布局。
  static const double tablet = 900;

  /// 桌面下限：900px 以上为桌面布局。
  static const double desktop = 900;

  /// 宽屏下限：1200px 以上使用宽屏优化。
  static const double wide = 1200;

  /// 桌面侧栏画布下限：与桌面端最小窗口宽度一致，非托管内容窄于该值时
  /// 落触屏布局。与 [desktop]（是否切换移动壳层）是两个不同用途的阈值。
  static const double workbenchRail = 1024;

  // ── 移动壳层平板三档（以下为新增项，不改动上方既有阈值）──────────────
  //
  // 逐值对应设计基准 index.css 的三个 `@media` 段落：`(min-width: 600px)`
  // 复用既有 [mobile]，720 与 980 两档新增如下。桌面壳层判定不使用这些
  // 新值，因此与 [tablet]/[desktop]/[workbenchRail] 互不影响。

  /// 舞台限宽档下限：该档起 `.app-frame` 限宽 [stageFrameMaxWidth]、
  /// 内容页边距抬到 [contentHorizontalPadding]、媒体轨道卡片放大。
  static const double stageFrame = 720;

  /// 平板侧栏轨档下限：该档原型出现 `.tablet-rail` 并隐藏底部导航，
  /// Home 转为双栏，内容主栏限宽抬到 [moduleMainWideMaxWidth]。
  static const double tabletRail = 980;

  /// 原型 `.app-frame` 基线最大宽度（窄于 [stageFrame] 时使用）。
  static const double appFrameBaseMaxWidth = 1180;

  /// 原型 `.app-frame` 在 [stageFrame]-[tabletRail] 档的最大宽度。
  static const double stageFrameMaxWidth = 760;

  /// 原型 600-[tabletRail] 档 `.content-scroll` 与 `.app-header` 的居中限宽。
  static const double contentRailMaxWidth = 720;

  /// 原型 `.module-overlay > main` 基线限宽（窄于 [tabletRail] 时使用）。
  static const double moduleMainMaxWidth = 650;

  /// 原型 `.module-overlay > main` 在 [tabletRail] 档以上的限宽。
  static const double moduleMainWideMaxWidth = 760;

  /// 原型 [stageFrame] 档以上 `.content-scroll` 的左右页边距。
  static const double contentHorizontalPadding = 34;

  /// 原型 [stageFrame] 档以上 `.home-stage` 的左右页边距。
  static const double homeHorizontalPadding = 40;

  /// 判断宽度是否落在平板侧栏轨档（[tabletRail] 及以上）。
  static bool showsTabletRail(double width) => width >= tabletRail;

  /// 判断宽度是否落在舞台限宽档（[stageFrame] 至 [tabletRail]）。
  static bool isStageFramed(double width) =>
      width >= stageFrame && width < tabletRail;

  /// 判断宽度是否落在目录/sheet 档（[mobile] 至 [tabletRail]）。
  static bool isTabletBanded(double width) =>
      width >= mobile && width < tabletRail;

  /// 判断是否为手机宽度。
  static bool isMobile(double width) => width < mobile;

  /// 判断是否为平板宽度。
  static bool isTablet(double width) => width >= mobile && width < tablet;

  /// 判断是否为桌面宽度。
  static bool isDesktop(double width) => width >= desktop;

  /// 判断是否为宽屏。
  static bool isWide(double width) => width >= wide;

  /// 移动壳层平板侧轨起跳点（对应原型 `@media (min-width: 700px)`）。
  static const double tabletRailStart = 700;

  /// 手机矮横屏高度上限（对应原型 `@media (max-height: 480px) and (orientation: landscape)`）。
  static const double shortLandscapeMaxHeight = 480;

  /// 根据当前视口尺寸解析移动端壳层四档布局形态（对齐原型 `@media (max-height: 480px) and (orientation: landscape)`）。
  static MobileViewportTier mobileViewportTier(Size size) {
    if (size.height <= shortLandscapeMaxHeight && size.width > size.height) {
      return MobileViewportTier.phoneShortLandscape;
    }
    if (size.shortestSide >= tabletRailStart) {
      return MobileViewportTier.tabletRail;
    }
    if (size.width >= mobile && size.shortestSide >= mobile) {
      return MobileViewportTier.tabletPortrait;
    }
    return MobileViewportTier.phonePortrait;
  }

  /// 判断当前视口是否属于平板形态（短边 >= 700dp，旋转不变，对齐 `useLayout.ts:8`）。
  ///
  /// 避免使用 `size.width >= 700`，后者会把宽屏手机横屏（如 844×390）误判为平板。
  static bool isTabletViewport(Size size) =>
      size.shortestSide >= tabletRailStart;

  /// 按短边 >= 700 与宽高比推导横竖屏统一栅格/轨容量（对齐 `useLayout.ts`）。
  static MobileResponsiveLayout layoutSpecFor(Size size) {
    final shortSide = size.width < size.height ? size.width : size.height;
    final tablet = shortSide >= tabletRailStart;
    final landscape = size.width > size.height;
    if (tablet && landscape) {
      return MobileResponsiveLayout(
        tier: DeviceLayoutTier.tabletLandscape,
        tablet: true,
        landscape: true,
        recentCount: 6,
        gridColumns: size.width >= 1180 ? 8 : 6,
        railCount: 7,
      );
    }
    if (tablet) {
      return MobileResponsiveLayout(
        tier: DeviceLayoutTier.tabletPortrait,
        tablet: true,
        landscape: false,
        recentCount: 5,
        gridColumns: size.width >= 800 ? 5 : 4,
        railCount: 5,
      );
    }
    if (landscape) {
      return const MobileResponsiveLayout(
        tier: DeviceLayoutTier.phoneLandscape,
        tablet: false,
        landscape: true,
        recentCount: 4,
        gridColumns: 5,
        railCount: 5,
      );
    }
    return const MobileResponsiveLayout(
      tier: DeviceLayoutTier.phonePortrait,
      tablet: false,
      landscape: false,
      recentCount: 3,
      gridColumns: 3,
      railCount: 3,
    );
  }

  /// 判断是否为紧凑布局（移动端）：< 900px
  static bool isCompact(double width) => width < desktop;
}
