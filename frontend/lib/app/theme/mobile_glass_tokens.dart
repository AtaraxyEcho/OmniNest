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

/// 移动端底部导航栏、迷你播放器与横屏侧轨的新版清透液态玻璃设计令牌。
///
/// 严格对齐新版原型 `src/mobile/liquid.css`（v5/v6 终态）与 `liquidRefract.ts`：
/// - 清透无雾化：暗态 `blur=0 / saturate=1.35 / brightness=1.0`，浅态 `blur=0.5 / saturate=1.45 / brightness=1.0`；
/// - 单一边缘体系：去除叠加描边环，仅以 4 层顺滑内倒角（bevel）+ 3 层外环境影建立玻璃厚度；
/// - 静态零循环开销：边缘 20dp 凸面折射 + 色散在静止时零帧重算，仅触控/切页触发 900ms 阻尼脉冲；
/// - 所有裸色值集中登记于主题令牌层，供壳层与播放器组件统一消费。
@immutable
class MobileGlassTokens {
  const MobileGlassTokens({
    required this.navBody,
    required this.miniBody,
    required this.sheenDegrees,
    required this.sheen,
    required this.sheenStops,
    required this.sigma,
    required this.saturation,
    required this.brightness,
    required this.inner,
    required this.outer,
    required this.liftShadow,
    required this.causticOpacity,
    required this.causticSoftLight,
    required this.causticTopHighlight,
    required this.causticAccentAlpha,
    required this.ink,
    required this.inkActive,
    required this.inkSub,
    required this.textShadows,
    required this.iconShadows,
    required this.nextIconShadows,
    required this.buttonPoolColor,
    required this.miniTextPool,
    required this.progressTrackColor,
    required this.progressTrackInnerShadow,
    required this.solidFill,
    required this.solidBorder,
    required this.beadAccentAlpha,
    required this.beadSheenTop,
    required this.beadBottomGlow,
    required this.beadTopInner,
    required this.beadBottomInner,
    required this.beadBottomInnerBlur,
    required this.beadBottomInnerSpread,
    required this.beadInnerAmbient,
    required this.beadCyanEdge,
    required this.beadPinkEdge,
    required this.beadRimColor,
    required this.beadDropShadow,
    required this.beadSpecularPeak,
    required this.beadSpecularMid,
    required this.beadBottomArc,
    required this.coverArtHairline,
    required this.coverArtTopHighlight,
    required this.playDropletTopHighlight,
    required this.playDropletCounterGlint,
    required this.playDropletLowerBounce,
    required this.playDropletTopGloss,
    required this.playDropletBottomShade,
    required this.playDropletTopInner,
    required this.playDropletBottomInner,
    required this.playDropletAmbientInner,
    required this.playDropletContactRing,
    required this.landscapeRailFill,
    required this.landscapeRailHairline,
    required this.landscapeRailShadow,
    required this.landscapeRailIdleInk,
    required this.landscapeRailActiveInk,
  });

  final Color navBody;
  final Color miniBody;
  final double sheenDegrees;
  final List<Color> sheen;
  final List<double> sheenStops;
  final double sigma;
  final double saturation;
  final double brightness;
  final List<MobileInnerShadow> inner;
  final List<BoxShadow> outer;
  final BoxShadow liftShadow;
  final double causticOpacity;
  final bool causticSoftLight;
  final Color causticTopHighlight;
  final double causticAccentAlpha;
  final Color ink;
  final Color inkActive;
  final Color inkSub;
  final List<Shadow> textShadows;
  final List<Shadow> iconShadows;
  final List<Shadow> nextIconShadows;

  /// 清透玻璃按钮背后的柔和底池（`liquid.css:259, 708, 1042`）。
  final Color buttonPoolColor;

  /// 深色迷你播放器文案下方微暗椭圆底池（`liquid.css:1044`）。
  final Color miniTextPool;
  final Color progressTrackColor;
  final Color progressTrackInnerShadow;
  final Color solidFill;
  final Color solidBorder;

  // 底栏水滴滑块（nav-glider）
  final double beadAccentAlpha;
  final Color beadSheenTop;
  final Color beadBottomGlow;
  final Color beadTopInner;
  final Color beadBottomInner;
  final double beadBottomInnerBlur;
  final double beadBottomInnerSpread;
  final Color beadInnerAmbient;
  final Color beadCyanEdge;
  final Color beadPinkEdge;
  final Color beadRimColor;
  final Color beadDropShadow;
  final Color beadSpecularPeak;
  final Color beadSpecularMid;
  final Color beadBottomArc;

  // 迷你播放器封面与光泽播放水滴钮
  final Color coverArtHairline;
  final Color coverArtTopHighlight;
  final Color playDropletTopHighlight;
  final Color playDropletCounterGlint;
  final Color playDropletLowerBounce;
  final Color playDropletTopGloss;
  final Color playDropletBottomShade;
  final Color playDropletTopInner;
  final Color playDropletBottomInner;
  final Color playDropletAmbientInner;
  final Color playDropletContactRing;

  // 手机横屏左侧导航轨（`liquid.css:1059-1077`）
  final Color landscapeRailFill;
  final Color landscapeRailHairline;
  final BoxShadow landscapeRailShadow;
  final Color landscapeRailIdleInk;
  final Color landscapeRailActiveInk;

  /// 根据控件类型返回对应的本体底色（底栏最通透，迷你播放器略深增强可读性）。
  Color bodyFor({required bool miniPlayer}) => miniPlayer ? miniBody : navBody;

  /// 保持兼容旧测试读取 `body`（默认指向底栏本体底色）。
  Color get body => navBody;

  /// 浅态激活图标取更深的森绿强调色（高对比且不发飘），暗态保持亮酸绿强调色。
  Color resolveActiveIconInk({
    required Brightness brightness,
    required Color accent,
    required Color accentInk,
  }) {
    if (brightness == Brightness.light) {
      return Color.lerp(accent, accentInk, 0.72)!;
    }
    return accent;
  }

  static const Color _cool = Color(0xFF1C2834);

  static MobileGlassTokens of(Brightness brightness) {
    return brightness == Brightness.light ? light : dark;
  }

  static final MobileGlassTokens dark = MobileGlassTokens(
    // 对齐原型 liquid.css:529, 532 + index.css:884 `--shade: 9, 13, 12`。
    navBody: const Color.fromRGBO(9, 13, 12, 0.16),
    miniBody: const Color.fromRGBO(9, 13, 12, 0.30),
    sheenDegrees: 135,
    sheen: [
      Colors.white.withValues(alpha: 0.07),
      Colors.white.withValues(alpha: 0.0),
      Colors.white.withValues(alpha: 0.03),
    ],
    sheenStops: const [0.0, 0.45, 1.0],
    sigma: 0.0,
    saturation: 1.35,
    brightness: 1.0,
    // 对齐 liquid.css:1012-1016 v5 单一边缘顺滑内倒角（无多重描边环）。
    inner: [
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.34),
        const Offset(1, 1.5),
        2,
        -0.5,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.22),
        const Offset(0, 5),
        8,
        -6,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.16),
        const Offset(-1, -2),
        3,
        -1,
      ),
      MobileInnerShadow(
        Colors.black.withValues(alpha: 0.30),
        const Offset(0, -7),
        10,
        -7,
      ),
    ],
    // 对齐 liquid.css:991 三层外环境投影。
    outer: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.20),
        offset: const Offset(0, 1),
        blurRadius: 2,
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.28),
        offset: const Offset(0, 6),
        blurRadius: 12,
        spreadRadius: -6,
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.40),
        offset: const Offset(0, 18),
        blurRadius: 32,
        spreadRadius: -14,
      ),
    ],
    liftShadow: BoxShadow(
      color: Colors.black.withValues(alpha: 0.35),
      offset: const Offset(0, 8),
      blurRadius: 20,
      spreadRadius: -10,
    ),
    causticOpacity: 0.70,
    causticSoftLight: false,
    causticTopHighlight: Colors.white.withValues(alpha: 0.14),
    causticAccentAlpha: 0.24,
    ink: Colors.white.withValues(alpha: 0.90),
    inkActive: Colors.white,
    inkSub: Colors.white.withValues(alpha: 0.72),
    // 对齐 liquid.css:161, 184：单一干净阴影，去掉早期厚重浮雕叠影。
    textShadows: [
      Shadow(
        color: Colors.black.withValues(alpha: 0.40),
        offset: const Offset(0, 1),
        blurRadius: 2,
      ),
    ],
    iconShadows: [
      Shadow(
        color: Colors.black.withValues(alpha: 0.35),
        offset: const Offset(0, 1),
        blurRadius: 2,
      ),
    ],
    nextIconShadows: [
      Shadow(
        color: Colors.black.withValues(alpha: 0.30),
        offset: const Offset(0, 1),
        blurRadius: 3,
      ),
    ],
    buttonPoolColor: const Color.fromRGBO(9, 13, 12, 0.20),
    miniTextPool: const Color.fromRGBO(9, 13, 12, 0.20),
    progressTrackColor: Colors.white.withValues(alpha: 0.22),
    progressTrackInnerShadow: Colors.black.withValues(alpha: 0.30),
    solidFill: const Color.fromRGBO(9, 13, 12, 0.94),
    solidBorder: Colors.white.withValues(alpha: 0.10),
    beadAccentAlpha: 0.14,
    beadSheenTop: Colors.transparent,
    beadBottomGlow: Colors.transparent,
    beadTopInner: Colors.white.withValues(alpha: 0.42),
    beadBottomInner: Colors.black.withValues(alpha: 0.10),
    beadBottomInnerBlur: 2.5,
    beadBottomInnerSpread: 0,
    beadInnerAmbient: Colors.transparent,
    beadCyanEdge: const Color.fromRGBO(120, 200, 255, 0.32),
    beadPinkEdge: const Color.fromRGBO(255, 120, 160, 0.26),
    beadRimColor: Colors.white.withValues(alpha: 0.24),
    beadDropShadow: Colors.black.withValues(alpha: 0.16),
    beadSpecularPeak: Colors.white.withValues(alpha: 0.36),
    beadSpecularMid: Colors.white.withValues(alpha: 0.14),
    beadBottomArc: Colors.white.withValues(alpha: 0.20),
    coverArtHairline: Colors.white.withValues(alpha: 0.30),
    coverArtTopHighlight: Colors.white.withValues(alpha: 0.35),
    playDropletTopHighlight: Colors.white.withValues(alpha: 0.44),
    playDropletCounterGlint: Colors.white.withValues(alpha: 0.18),
    playDropletLowerBounce: Colors.transparent,
    playDropletTopGloss: Colors.white.withValues(alpha: 0.06),
    playDropletBottomShade: Colors.black.withValues(alpha: 0.10),
    playDropletTopInner: Colors.white.withValues(alpha: 0.42),
    playDropletBottomInner: Colors.black.withValues(alpha: 0.16),
    playDropletAmbientInner: Colors.transparent,
    playDropletContactRing: Colors.white.withValues(alpha: 0.24),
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
    // 对齐原型 liquid.css:741-749, 1018-1029：浅色清透无白雾，无外细描边环，0.5px 微柔化 + 1.45 饱和度。
    navBody: const Color.fromRGBO(255, 255, 255, 0.0),
    miniBody: const Color.fromRGBO(255, 255, 255, 0.08),
    sheenDegrees: 180,
    sheen: [
      Colors.white.withValues(alpha: 0.12),
      Colors.white.withValues(alpha: 0.0),
      Colors.white.withValues(alpha: 0.03),
    ],
    sheenStops: const [0.0, 0.28, 1.0],
    sigma: 0.5,
    saturation: 1.45,
    brightness: 1.0,
    // 轻量清透内倒角：大幅减轻底部冷灰暗影（0.22 -> 0.06），彻底消除老式金属圆柱明暗反差。
    inner: [
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.85),
        const Offset(0, 1),
        1.5,
        0,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.28),
        const Offset(0, 3),
        5,
        -3,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.32),
        const Offset(0, -1),
        2,
        -0.5,
      ),
      MobileInnerShadow(
        _cool.withValues(alpha: 0.06),
        const Offset(0, -4),
        6,
        -4,
      ),
    ],
    // 对齐 liquid.css:748, 1022：浅色去掉外接触描边环（--lg-contact: 0 0 0 0 transparent），仅留柔和外影。
    outer: [
      BoxShadow(
        color: _cool.withValues(alpha: 0.07),
        offset: const Offset(0, 1),
        blurRadius: 3,
      ),
      BoxShadow(
        color: _cool.withValues(alpha: 0.09),
        offset: const Offset(0, 6),
        blurRadius: 14,
        spreadRadius: -6,
      ),
      BoxShadow(
        color: _cool.withValues(alpha: 0.11),
        offset: const Offset(0, 14),
        blurRadius: 26,
        spreadRadius: -14,
      ),
    ],
    liftShadow: BoxShadow(
      color: _cool.withValues(alpha: 0.12),
      offset: const Offset(0, 6),
      blurRadius: 16,
      spreadRadius: -8,
    ),
    causticOpacity: 0.55,
    causticSoftLight: true,
    causticTopHighlight: Colors.white.withValues(alpha: 0.24),
    causticAccentAlpha: 0.08,
    ink: const Color(0xFF1F2A24),
    inkActive: const Color(0xFF0E1A13),
    inkSub: const Color(0xFF3A4640),
    textShadows: [
      Shadow(color: Colors.white.withValues(alpha: 0.35), blurRadius: 2),
    ],
    iconShadows: const [],
    nextIconShadows: const [],
    buttonPoolColor: Colors.transparent,
    miniTextPool: Colors.white.withValues(alpha: 0.16),
    progressTrackColor: _cool.withValues(alpha: 0.14),
    progressTrackInnerShadow: _cool.withValues(alpha: 0.14),
    solidFill: const Color(0xFFFFFFFF),
    solidBorder: _cool.withValues(alpha: 0.08),
    beadAccentAlpha: 0.13,
    beadSheenTop: Colors.transparent,
    beadBottomGlow: Colors.transparent,
    beadTopInner: Colors.white.withValues(alpha: 0.78),
    beadBottomInner: _cool.withValues(alpha: 0.08),
    beadBottomInnerBlur: 2.5,
    beadBottomInnerSpread: 0,
    beadInnerAmbient: Colors.transparent,
    beadCyanEdge: const Color.fromRGBO(120, 200, 255, 0.26),
    beadPinkEdge: const Color.fromRGBO(255, 120, 160, 0.20),
    beadRimColor: _cool.withValues(alpha: 0.10),
    beadDropShadow: _cool.withValues(alpha: 0.08),
    beadSpecularPeak: Colors.white.withValues(alpha: 0.72),
    beadSpecularMid: Colors.white.withValues(alpha: 0.26),
    beadBottomArc: Colors.white.withValues(alpha: 0.36),
    coverArtHairline: _cool.withValues(alpha: 0.12),
    coverArtTopHighlight: Colors.white.withValues(alpha: 0.50),
    playDropletTopHighlight: Colors.white.withValues(alpha: 0.78),
    playDropletCounterGlint: Colors.white.withValues(alpha: 0.30),
    playDropletLowerBounce: Colors.transparent,
    playDropletTopGloss: Colors.white.withValues(alpha: 0.32),
    playDropletBottomShade: _cool.withValues(alpha: 0.08),
    playDropletTopInner: Colors.white.withValues(alpha: 0.78),
    playDropletBottomInner: _cool.withValues(alpha: 0.09),
    playDropletAmbientInner: Colors.transparent,
    playDropletContactRing: _cool.withValues(alpha: 0.11),
    landscapeRailFill: Colors.white.withValues(alpha: 0.55),
    landscapeRailHairline: const Color.fromRGBO(18, 24, 20, 0.14),
    landscapeRailShadow: BoxShadow(
      color: _cool.withValues(alpha: 0.18),
      offset: const Offset(6, 0),
      blurRadius: 18,
      spreadRadius: -12,
    ),
    landscapeRailIdleInk: const Color(0xFF1F2A24),
    landscapeRailActiveInk: const Color(0xFF172014),
  );
}
