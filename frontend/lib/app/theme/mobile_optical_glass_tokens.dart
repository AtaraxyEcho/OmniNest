import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart'
    show MobileInnerShadow;

/// 光学水滴的单一形态快照：形变、径向渐变、内倒角、外投影与背景滤镜参数。
///
/// 样例用 CSS class 切换形态并由 transition 插值，这里把各个形态都固化成同构快照，
/// 由 [MobileOpticalDropletLook.lerp] 做逐项插值。`inner` 恒为 8 项、`outer` 恒为 2 项、
/// 渐变恒为 3 色 3 停点，缺项以透明补齐，保证任意两个形态之间可以线性过渡。
@immutable
class MobileOpticalDropletLook {
  const MobileOpticalDropletLook({
    required this.scaleX,
    required this.scaleY,
    required this.gradientColors,
    required this.gradientStops,
    required this.gradientCenterY,
    required this.gradientRadius,
    required this.inner,
    required this.outer,
    required this.sigma,
    required this.saturation,
    required this.brightness,
  });

  final double scaleX;
  final double scaleY;
  final List<Color> gradientColors;
  final List<double> gradientStops;

  /// 渐变中心在高度上的占比（样例 `at 50% 35%` / `at 50% 30%`）。
  final double gradientCenterY;

  /// 椭圆渐变半径相对盒子的倍率（样例 `100% 100%` / `105% 105%`）。
  final double gradientRadius;
  final List<MobileInnerShadow> inner;
  final List<BoxShadow> outer;
  final double sigma;
  final double saturation;
  final double brightness;

  MobileOpticalDropletLook copyWithScale(double x, double y) {
    return MobileOpticalDropletLook(
      scaleX: x,
      scaleY: y,
      gradientColors: gradientColors,
      gradientStops: gradientStops,
      gradientCenterY: gradientCenterY,
      gradientRadius: gradientRadius,
      inner: inner,
      outer: outer,
      sigma: sigma,
      saturation: saturation,
      brightness: brightness,
    );
  }

  /// 只换内倒角与外投影（长按镜片按速度倾斜时用）。
  MobileOpticalDropletLook copyWithShadows({
    List<MobileInnerShadow>? inner,
    List<BoxShadow>? outer,
  }) {
    return MobileOpticalDropletLook(
      scaleX: scaleX,
      scaleY: scaleY,
      gradientColors: gradientColors,
      gradientStops: gradientStops,
      gradientCenterY: gradientCenterY,
      gradientRadius: gradientRadius,
      inner: inner ?? this.inner,
      outer: outer ?? this.outer,
      sigma: sigma,
      saturation: saturation,
      brightness: brightness,
    );
  }

  static MobileOpticalDropletLook lerp(
    MobileOpticalDropletLook a,
    MobileOpticalDropletLook b,
    double t,
  ) {
    if (t <= 0) {
      return a;
    }
    if (t >= 1) {
      return b;
    }
    return MobileOpticalDropletLook(
      scaleX: a.scaleX + (b.scaleX - a.scaleX) * t,
      scaleY: a.scaleY + (b.scaleY - a.scaleY) * t,
      gradientColors: [
        for (var i = 0; i < a.gradientColors.length; i++)
          Color.lerp(a.gradientColors[i], b.gradientColors[i], t)!,
      ],
      gradientStops: [
        for (var i = 0; i < a.gradientStops.length; i++)
          a.gradientStops[i] + (b.gradientStops[i] - a.gradientStops[i]) * t,
      ],
      gradientCenterY:
          a.gradientCenterY + (b.gradientCenterY - a.gradientCenterY) * t,
      gradientRadius:
          a.gradientRadius + (b.gradientRadius - a.gradientRadius) * t,
      inner: [
        for (var i = 0; i < a.inner.length; i++)
          _lerpInner(a.inner[i], b.inner[i], t),
      ],
      outer: [
        for (var i = 0; i < a.outer.length; i++)
          BoxShadow.lerp(a.outer[i], b.outer[i], t)!,
      ],
      sigma: a.sigma + (b.sigma - a.sigma) * t,
      saturation: a.saturation + (b.saturation - a.saturation) * t,
      brightness: a.brightness + (b.brightness - a.brightness) * t,
    );
  }

  static MobileInnerShadow _lerpInner(
    MobileInnerShadow a,
    MobileInnerShadow b,
    double t,
  ) {
    return MobileInnerShadow(
      Color.lerp(a.color, b.color, t)!,
      Offset.lerp(a.offset, b.offset, t)!,
      a.blur + (b.blur - a.blur) * t,
      a.spread + (b.spread - a.spread) * t,
    );
  }
}

/// 光学液态玻璃（optical liquid glass）令牌：移动端底部导航坞与迷你播放器的唯一材质来源。
///
/// 逐值取自样例 `home_optical_liquid_glass.html`：
/// - `.optical-glass`（导航坞）与 `html.dark .optical-glass`；
/// - `.optical-droplet` 及其 `is-pressing` / `is-long-pressing` / `is-stretching` /
///   `is-gliding-near` / `is-gliding-far` / `is-settling`，含 `--lens-tilt-x` 方向性弯月面；
/// - `.mini-player-glass` 与 `html.dark .mini-player-glass`，含 `.is-playing` 封面抬升与环境光晕；
/// - `.player-ctrl-btn::before` 光晕、`.mini-progress-track` 与 `.mini-progress-fill`。
///
/// 样例里 `html.dark` 覆盖层的特异性高于单类形态规则，因此暗态只改本体底色、背景滤镜与
/// 阴影、不改形变：按压/拉伸/落位在暗态沿用本体材质，仅长按放大镜另有暗态配方。
/// 实底模式不在样例内，[solidDropletFill] 是为「实底外观」设置补的中性选中底。
@immutable
class MobileOpticalGlassTokens {
  const MobileOpticalGlassTokens({
    required this.ink,
    required this.inkVariant,
    required this.dockBody,
    required this.dockSigma,
    required this.dockSaturation,
    required this.dockBrightness,
    required this.dockInner,
    required this.dockLiftedInner,
    required this.dockOuter,
    required this.dockLiftedOuter,
    required this.dropletNormal,
    required this.dropletPress,
    required this.dropletLens,
    required this.dropletStretch,
    required this.dropletGlide,
    required this.dropletSettle,
    required this.miniBody,
    required this.miniSigma,
    required this.miniSaturation,
    required this.miniBrightness,
    required this.miniInner,
    required this.miniOuter,
    required this.miniPressOuter,
    required this.coverRing,
    required this.coverRestShadows,
    required this.coverPlayingShadows,
    required this.ambientOpacity,
    required this.progressTrackColors,
    required this.progressFillColors,
    required this.bloomColors,
    required this.bloomStops,
    required this.solidDropletFill,
    this.inkShadows = const <Shadow>[],
  });

  /// 选中舱位与主文案墨色（样例 `on-surface`）。
  final Color ink;

  /// 未选中舱位与次级文案墨色（样例 `on-surface-variant`）。
  final Color inkVariant;

  final Color dockBody;
  final double dockSigma;
  final double dockSaturation;
  final double dockBrightness;
  final List<MobileInnerShadow> dockInner;

  /// 拖拽/长按期间的内倒角（样例 `.optical-glass.is-dragging`）。
  final List<MobileInnerShadow> dockLiftedInner;
  final List<BoxShadow> dockOuter;

  /// 拖拽/长按期间的外投影（样例 `.optical-glass.is-dragging`）。
  final List<BoxShadow> dockLiftedOuter;

  final MobileOpticalDropletLook dropletNormal;
  final MobileOpticalDropletLook dropletPress;
  final MobileOpticalDropletLook dropletLens;
  final MobileOpticalDropletLook dropletStretch;

  /// 切页滑移与拖拽拉伸共用的清透材质（样例 `.is-gliding-*` / `.is-stretching`）。
  final MobileOpticalDropletLook dropletGlide;

  final MobileOpticalDropletLook dropletSettle;

  final Color miniBody;
  final double miniSigma;
  final double miniSaturation;
  final double miniBrightness;
  final List<MobileInnerShadow> miniInner;
  final List<BoxShadow> miniOuter;

  /// 播控按压期间的外投影（样例 `.mini-player-glass.is-pressing-right`）。
  final List<BoxShadow> miniPressOuter;

  /// 封面外细环（样例 `ring-1 ring-on-surface/10`）。
  final Color coverRing;

  /// 封面静止投影与播放态抬升投影（样例 `#mini-track-cover` / `.is-playing`）。
  final List<BoxShadow> coverRestShadows;
  final List<BoxShadow> coverPlayingShadows;

  /// 底部环境光晕的层不透明度（样例 `::after` 浅色 0.45 / `html.dark` 0.85）。
  final double ambientOpacity;

  /// 底缘渐隐进度轨与已播填充（样例 `.mini-progress-track` / `.mini-progress-fill`）。
  final List<Color> progressTrackColors;
  final List<Color> progressFillColors;

  /// 播控光晕（样例 `.player-ctrl-btn::before`；中间停点已并入样例的径向遮罩衰减）。
  final List<Color> bloomColors;
  final List<double> bloomStops;

  /// 实底外观下的选中舱位底色（对齐 `chrome.css:10, 21`）。
  final Color solidDropletFill;

  /// 深色壁纸或暗色玻璃上的微文字投影，保障底栏与迷你播放条在亮暗内容上清晰可读。
  final List<Shadow> inkShadows;

  static MobileOpticalGlassTokens of(Brightness brightness) {
    return brightness == Brightness.light ? light : dark;
  }

  /// 按极性、实底外观与底部壁纸明暗解析完整光学令牌（对齐 `refglass.css:274-312` & `chrome.css`）。
  static MobileOpticalGlassTokens resolve(
    Brightness brightness, {
    bool lightOnDarkBackdrop = false,
    bool solid = false,
  }) => _resolveMobileOpticalTokens(
    brightness,
    lightOnDarkBackdrop: lightOnDarkBackdrop,
    solid: solid,
  );

  MobileOpticalGlassTokens _withOverrides({
    Color? ink,
    Color? inkVariant,
    MobileOpticalDropletLook? dropletNormal,
    List<Color>? progressTrackColors,
    List<Color>? progressFillColors,
    Color? solidDropletFill,
    List<Shadow>? inkShadows,
  }) {
    return MobileOpticalGlassTokens(
      ink: ink ?? this.ink,
      inkVariant: inkVariant ?? this.inkVariant,
      dockBody: dockBody,
      dockSigma: dockSigma,
      dockSaturation: dockSaturation,
      dockBrightness: dockBrightness,
      dockInner: dockInner,
      dockLiftedInner: dockLiftedInner,
      dockOuter: dockOuter,
      dockLiftedOuter: dockLiftedOuter,
      dropletNormal: dropletNormal ?? this.dropletNormal,
      dropletPress: dropletPress,
      dropletLens: dropletLens,
      dropletStretch: dropletStretch,
      dropletGlide: dropletGlide,
      dropletSettle: dropletSettle,
      miniBody: miniBody,
      miniSigma: miniSigma,
      miniSaturation: miniSaturation,
      miniBrightness: miniBrightness,
      miniInner: miniInner,
      miniOuter: miniOuter,
      miniPressOuter: miniPressOuter,
      coverRing: coverRing,
      coverRestShadows: coverRestShadows,
      coverPlayingShadows: coverPlayingShadows,
      ambientOpacity: ambientOpacity,
      progressTrackColors: progressTrackColors ?? this.progressTrackColors,
      progressFillColors: progressFillColors ?? this.progressFillColors,
      bloomColors: bloomColors,
      bloomStops: bloomStops,
      solidDropletFill: solidDropletFill ?? this.solidDropletFill,
      inkShadows: inkShadows ?? this.inkShadows,
    );
  }

  /// 长按镜片按横向速度倾斜（样例 `--lens-tilt-x`）：
  /// 左右两侧白边与主投影整体平移，镜片像被手指「带着走」。
  MobileOpticalDropletLook lensWithTilt(double tiltPx) {
    final base = dropletLens;
    final inner = List<MobileInnerShadow>.of(base.inner);
    if (inner.length > 3) {
      inner[2] = _shiftInner(inner[2], tiltPx);
      inner[3] = _shiftInner(inner[3], tiltPx);
    }
    final outer = List<BoxShadow>.of(base.outer);
    if (outer.isNotEmpty) {
      final first = outer[0];
      outer[0] = BoxShadow(
        color: first.color,
        offset: first.offset + Offset(tiltPx, 0),
        blurRadius: first.blurRadius,
        spreadRadius: first.spreadRadius,
      );
    }
    return base.copyWithShadows(inner: inner, outer: outer);
  }

  static MobileInnerShadow _shiftInner(MobileInnerShadow shadow, double dx) {
    return MobileInnerShadow(
      shadow.color,
      shadow.offset + Offset(dx, 0),
      shadow.blur,
      shadow.spread,
    );
  }

  static const Color _slate = Color.fromRGBO(15, 23, 42, 1.0);
  static const Color _silver = Color.fromRGBO(130, 140, 160, 1.0);
  static const Color _dropletSilver = Color.fromRGBO(130, 145, 170, 1.0);
  static const Color _lensSilver = Color.fromRGBO(120, 140, 175, 1.0);
  static const Color _ice = Color.fromRGBO(180, 210, 255, 1.0);
  static const Color _paleIce = Color.fromRGBO(200, 225, 255, 1.0);
  static const Color _trackInk = Color.fromRGBO(26, 28, 27, 1.0);

  static final List<MobileInnerShadow> _lightDropletInner = _padInner([
    MobileInnerShadow(
      Colors.white.withValues(alpha: 1.0),
      const Offset(0, 2),
      1.5,
    ),
    MobileInnerShadow(
      Colors.white.withValues(alpha: 0.88),
      const Offset(0, -1.5),
      2,
    ),
    MobileInnerShadow(
      _dropletSilver.withValues(alpha: 0.16),
      const Offset(0, 5),
      8,
    ),
    MobileInnerShadow(
      _dropletSilver.withValues(alpha: 0.12),
      const Offset(0, -3),
      6,
    ),
  ]);

  static final List<BoxShadow> _lightDropletOuter = _padOuter([
    BoxShadow(
      color: _slate.withValues(alpha: 0.15),
      offset: const Offset(0, 4),
      blurRadius: 12,
      spreadRadius: -2,
    ),
  ]);

  static const Color _lightPrismCool = Color.fromRGBO(175, 225, 255, 1.0);
  static const Color _lightPrismWarm = Color.fromRGBO(255, 205, 225, 1.0);
  static const Color _darkPrismCool = Color.fromRGBO(130, 205, 255, 1.0);
  static const Color _darkPrismWarm = Color.fromRGBO(255, 175, 210, 1.0);

  static final List<MobileInnerShadow> _darkDockInner = [
    MobileInnerShadow(
      Colors.white.withValues(alpha: 0.50),
      const Offset(0, 1.5),
      1,
    ),
    MobileInnerShadow(_ice.withValues(alpha: 0.16), const Offset(0, -1.5), 2),
    MobileInnerShadow(
      Colors.white.withValues(alpha: 0.22),
      const Offset(2, 0),
      2.5,
    ),
    MobileInnerShadow(
      Colors.white.withValues(alpha: 0.24),
      const Offset(-2, 0),
      2.5,
    ),
    MobileInnerShadow(
      _darkPrismCool.withValues(alpha: 0.22),
      const Offset(2.5, 0),
      5,
    ),
    MobileInnerShadow(
      _darkPrismWarm.withValues(alpha: 0.18),
      const Offset(-2.5, 0),
      5,
    ),
    MobileInnerShadow(
      Colors.black.withValues(alpha: 0.30),
      const Offset(0, 7),
      14,
    ),
    MobileInnerShadow(
      Colors.black.withValues(alpha: 0.26),
      const Offset(0, -7),
      14,
    ),
  ];

  static final List<BoxShadow> _darkDockOuter = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.72),
      offset: const Offset(0, 18),
      blurRadius: 36,
      spreadRadius: -8,
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.35),
      offset: const Offset(0, 2),
      blurRadius: 8,
      spreadRadius: -1,
    ),
  ];

  static final List<MobileInnerShadow> _darkDropletInner = _padInner([
    MobileInnerShadow(
      Colors.white.withValues(alpha: 0.76),
      const Offset(0, 1.5),
      1,
    ),
    MobileInnerShadow(
      _paleIce.withValues(alpha: 0.28),
      const Offset(0, -1),
      1.5,
    ),
    MobileInnerShadow(
      Colors.black.withValues(alpha: 0.20),
      const Offset(0, 5),
      8,
    ),
  ]);

  static final List<BoxShadow> _darkDropletOuter = _padOuter([
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.50),
      offset: const Offset(0, 4),
      blurRadius: 12,
      spreadRadius: -2,
    ),
  ]);

  static List<MobileInnerShadow> _padInner(
    List<MobileInnerShadow> shadows, {
    int total = 8,
  }) {
    return [
      ...shadows,
      for (var i = shadows.length; i < total; i++)
        const MobileInnerShadow(Colors.transparent, Offset.zero, 0),
    ];
  }

  static List<BoxShadow> _padOuter(List<BoxShadow> shadows, {int total = 2}) {
    return [
      ...shadows,
      for (var i = shadows.length; i < total; i++)
        const BoxShadow(color: Colors.transparent),
    ];
  }

  static final MobileOpticalGlassTokens light = MobileOpticalGlassTokens(
    ink: const Color(0xFF0F1411),
    inkVariant: const Color(0xFF242D28),
    dockBody: const Color.fromRGBO(255, 255, 255, 0.09),
    dockSigma: 0.8,
    dockSaturation: 1.42,
    dockBrightness: 1.05,
    // 对齐原型 refglass.css:30-45：克制顶缘高光（.52）、底缘冰蓝（.18）与侧缘（.24/.26），
    // 消除浅色模式下过重的乳白色粗边。
    dockInner: [
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.52),
        const Offset(0, 1.5),
        1,
      ),
      const MobileInnerShadow(
        Color.fromRGBO(180, 210, 255, 0.18),
        Offset(0, -1.5),
        2,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.24),
        const Offset(2, 0),
        2.5,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.26),
        const Offset(-2, 0),
        2.5,
      ),
      MobileInnerShadow(
        _lightPrismCool.withValues(alpha: 0.22),
        const Offset(2.5, 0),
        5,
      ),
      MobileInnerShadow(
        _lightPrismWarm.withValues(alpha: 0.18),
        const Offset(-2.5, 0),
        5,
      ),
      MobileInnerShadow(
        _silver.withValues(alpha: 0.14),
        const Offset(0, 7),
        14,
      ),
      MobileInnerShadow(
        _silver.withValues(alpha: 0.12),
        const Offset(0, -7),
        14,
      ),
    ],
    dockLiftedInner: [
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.62),
        const Offset(0, 1.5),
        1,
      ),
      const MobileInnerShadow(
        Color.fromRGBO(180, 210, 255, 0.22),
        Offset(0, -1.5),
        2,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.30),
        const Offset(2, 0),
        2.5,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.32),
        const Offset(-2, 0),
        2.5,
      ),
      MobileInnerShadow(
        _silver.withValues(alpha: 0.18),
        const Offset(0, 8),
        16,
      ),
      MobileInnerShadow(
        _silver.withValues(alpha: 0.16),
        const Offset(0, -8),
        16,
      ),
    ],
    dockOuter: [
      // 补齐 FLUTTER-GLASS.md v2 / refglass.css 0.5px 浅色接触影环。
      const BoxShadow(
        color: Color.fromRGBO(15, 23, 42, 0.10),
        offset: Offset.zero,
        blurRadius: 0,
        spreadRadius: 0.5,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.16),
        offset: const Offset(0, 14),
        blurRadius: 30,
        spreadRadius: -8,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.06),
        offset: const Offset(0, 2),
        blurRadius: 6,
        spreadRadius: -1,
      ),
    ],
    dockLiftedOuter: [
      BoxShadow(
        color: _slate.withValues(alpha: 0.20),
        offset: const Offset(0, 18),
        blurRadius: 36,
        spreadRadius: -8,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.08),
        offset: const Offset(0, 4),
        blurRadius: 10,
        spreadRadius: -2,
      ),
    ],
    dropletNormal: _lightDroplet(
      scaleX: 1.0,
      scaleY: 1.0,
      colors: [
        Colors.white.withValues(alpha: 0.62),
        const Color.fromRGBO(244, 247, 252, 0.34),
        const Color.fromRGBO(225, 232, 244, 0.48),
      ],
      stops: const [0.0, 0.68, 1.0],
      centerY: 0.35,
      radius: 1.0,
      inner: _lightDropletInner,
      outer: _lightDropletOuter,
    ),
    dropletPress: _lightDroplet(
      scaleX: 0.88,
      scaleY: 0.88,
      colors: [
        Colors.white.withValues(alpha: 0.62),
        const Color.fromRGBO(244, 247, 252, 0.34),
        const Color.fromRGBO(225, 232, 244, 0.48),
      ],
      stops: const [0.0, 0.68, 1.0],
      centerY: 0.35,
      radius: 1.0,
      inner: _padInner([
        MobileInnerShadow(
          Colors.white.withValues(alpha: 1.0),
          const Offset(0, 2),
          2,
        ),
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.90),
          const Offset(0, -1),
          2,
        ),
      ]),
      outer: _padOuter([
        BoxShadow(
          color: _slate.withValues(alpha: 0.18),
          offset: const Offset(0, 2),
          blurRadius: 8,
          spreadRadius: -2,
        ),
      ]),
    ),
    dropletLens: _lightDroplet(
      scaleX: 1.36,
      scaleY: 1.28,
      colors: [
        Colors.white.withValues(alpha: 0.14),
        Colors.white.withValues(alpha: 0.05),
        const Color.fromRGBO(240, 246, 255, 0.28),
      ],
      stops: const [0.0, 0.58, 1.0],
      centerY: 0.30,
      radius: 1.05,
      inner: _padInner([
        MobileInnerShadow(
          Colors.white.withValues(alpha: 1.0),
          const Offset(0, 2.5),
          2,
        ),
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.92),
          const Offset(0, -2),
          2.5,
        ),
        // 样例 `inset calc(±2px + var(--lens-tilt-x)) 0 3px`：这两项由 lensWithTilt 平移。
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.78),
          const Offset(2, 0),
          3,
        ),
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.78),
          const Offset(-2, 0),
          3,
        ),
        // 方向性弯月面：迎光侧偏冷、背光侧偏暖。
        MobileInnerShadow(
          const Color.fromRGBO(155, 205, 255, 0.28),
          const Offset(3, 0),
          5,
        ),
        MobileInnerShadow(
          const Color.fromRGBO(255, 205, 175, 0.22),
          const Offset(-3, 0),
          5,
        ),
        MobileInnerShadow(
          _lensSilver.withValues(alpha: 0.12),
          const Offset(0, 8),
          14,
        ),
        MobileInnerShadow(
          _lensSilver.withValues(alpha: 0.10),
          const Offset(0, -6),
          12,
        ),
      ]),
      outer: _padOuter([
        BoxShadow(
          color: _slate.withValues(alpha: 0.24),
          offset: const Offset(0, 14),
          blurRadius: 28,
          spreadRadius: -4,
        ),
        BoxShadow(
          color: _slate.withValues(alpha: 0.10),
          offset: const Offset(0, 4),
          blurRadius: 10,
          spreadRadius: -2,
        ),
      ]),
      sigma: 0.5,
      saturation: 1.75,
      brightness: 1.12,
    ),
    dropletStretch: _lightGlideLook(1.38, 0.84),
    dropletGlide: _lightGlideLook(1.0, 1.0),
    dropletSettle: _lightDroplet(
      scaleX: 0.90,
      scaleY: 1.10,
      colors: [
        Colors.white.withValues(alpha: 0.62),
        const Color.fromRGBO(244, 247, 252, 0.34),
        const Color.fromRGBO(225, 232, 244, 0.48),
      ],
      stops: const [0.0, 0.68, 1.0],
      centerY: 0.35,
      radius: 1.0,
      inner: _lightDropletInner,
      outer: _lightDropletOuter,
    ),
    miniBody: const Color.fromRGBO(255, 255, 255, 0.16),
    miniSigma: 2.0,
    miniSaturation: 1.52,
    miniBrightness: 1.06,
    miniInner: [
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.50),
        const Offset(0, 1.5),
        1,
      ),
      const MobileInnerShadow(
        Color.fromRGBO(180, 210, 255, 0.18),
        Offset(0, -1.5),
        2,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.24),
        const Offset(2, 0),
        2.5,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.26),
        const Offset(-2, 0),
        2.5,
      ),
      MobileInnerShadow(
        _lightPrismCool.withValues(alpha: 0.22),
        const Offset(2.5, 0),
        5,
      ),
      MobileInnerShadow(
        _lightPrismWarm.withValues(alpha: 0.18),
        const Offset(-2.5, 0),
        5,
      ),
      MobileInnerShadow(
        _silver.withValues(alpha: 0.12),
        const Offset(0, 6),
        14,
      ),
      MobileInnerShadow(
        _silver.withValues(alpha: 0.10),
        const Offset(0, -6),
        14,
      ),
    ],
    miniOuter: [
      const BoxShadow(
        color: Color.fromRGBO(15, 23, 42, 0.10),
        offset: Offset.zero,
        blurRadius: 0,
        spreadRadius: 0.5,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.14),
        offset: const Offset(0, 14),
        blurRadius: 30,
        spreadRadius: -8,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.06),
        offset: const Offset(0, 2),
        blurRadius: 6,
        spreadRadius: -1,
      ),
    ],
    miniPressOuter: [
      const BoxShadow(
        color: Color.fromRGBO(15, 23, 42, 0.10),
        offset: Offset.zero,
        blurRadius: 0,
        spreadRadius: 0.5,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.14),
        offset: const Offset(0, 8),
        blurRadius: 18,
        spreadRadius: -6,
      ),
      BoxShadow(
        color: _slate.withValues(alpha: 0.06),
        offset: const Offset(0, 1),
        blurRadius: 4,
        spreadRadius: -1,
      ),
    ],
    coverRing: const Color(0xFF1A1C1B).withValues(alpha: 0.10),
    coverRestShadows: [
      BoxShadow(
        color: _slate.withValues(alpha: 0.08),
        offset: const Offset(0, 1),
        blurRadius: 3,
      ),
    ],
    coverPlayingShadows: [
      BoxShadow(
        color: _slate.withValues(alpha: 0.22),
        offset: const Offset(0, 6),
        blurRadius: 14,
        spreadRadius: -3,
      ),
    ],
    ambientOpacity: 0.45,
    progressTrackColors: [
      _trackInk.withValues(alpha: 0.0),
      _trackInk.withValues(alpha: 0.08),
      _trackInk.withValues(alpha: 0.08),
      _trackInk.withValues(alpha: 0.0),
    ],
    progressFillColors: [
      _trackInk.withValues(alpha: 0.04),
      _trackInk.withValues(alpha: 0.36),
      _trackInk.withValues(alpha: 0.0),
    ],
    bloomColors: [
      Colors.white.withValues(alpha: 0.50),
      Colors.white.withValues(alpha: 0.08),
      Colors.white.withValues(alpha: 0.0),
    ],
    bloomStops: const [0.0, 0.40, 0.70],
    solidDropletFill: const Color(0xFFECECF1),
  );

  static final MobileOpticalGlassTokens dark = MobileOpticalGlassTokens(
    ink: const Color(0xFFF6F7F5),
    inkVariant: const Color(0xFFC2CECA),
    dockBody: const Color.fromRGBO(12, 16, 22, 0.26),
    dockSigma: 0.9,
    dockSaturation: 1.55,
    dockBrightness: 1.10,
    dockInner: _darkDockInner,
    // 暗态 `html.dark .optical-glass` 的特异性高于 `.is-dragging`，拖拽期间沿用本体阴影。
    dockLiftedInner: _darkDockInner,
    dockOuter: _darkDockOuter,
    dockLiftedOuter: _darkDockOuter,
    dropletNormal: _darkDroplet(
      scaleX: 1.0,
      scaleY: 1.0,
      colors: [
        Colors.white.withValues(alpha: 0.22),
        Colors.white.withValues(alpha: 0.05),
        _paleIce.withValues(alpha: 0.20),
      ],
      stops: const [0.0, 0.62, 1.0],
      centerY: 0.30,
      radius: 1.0,
      inner: _darkDropletInner,
      outer: _darkDropletOuter,
    ),
    dropletPress: _darkDroplet(
      scaleX: 0.88,
      scaleY: 0.88,
      colors: [
        Colors.white.withValues(alpha: 0.22),
        Colors.white.withValues(alpha: 0.05),
        _paleIce.withValues(alpha: 0.20),
      ],
      stops: const [0.0, 0.62, 1.0],
      centerY: 0.30,
      radius: 1.0,
      inner: _darkDropletInner,
      outer: _darkDropletOuter,
    ),
    dropletLens: _darkDroplet(
      scaleX: 1.36,
      scaleY: 1.28,
      colors: [
        Colors.white.withValues(alpha: 0.16),
        Colors.white.withValues(alpha: 0.04),
        const Color.fromRGBO(210, 232, 255, 0.18),
      ],
      stops: const [0.0, 0.60, 1.0],
      centerY: 0.30,
      radius: 1.05,
      inner: _padInner([
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.85),
          const Offset(0, 2.5),
          2,
        ),
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.28),
          const Offset(0, -2),
          2.5,
        ),
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.38),
          const Offset(2, 0),
          3,
        ),
        MobileInnerShadow(
          Colors.white.withValues(alpha: 0.38),
          const Offset(-2, 0),
          3,
        ),
        // 方向性弯月面：迎光侧偏冷、背光侧偏暖。
        MobileInnerShadow(
          const Color.fromRGBO(130, 195, 255, 0.24),
          const Offset(3, 0),
          5,
        ),
        MobileInnerShadow(
          const Color.fromRGBO(255, 190, 165, 0.18),
          const Offset(-3, 0),
          5,
        ),
        MobileInnerShadow(
          Colors.black.withValues(alpha: 0.24),
          const Offset(0, 8),
          14,
        ),
      ]),
      outer: _padOuter([
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.68),
          offset: const Offset(0, 16),
          blurRadius: 32,
          spreadRadius: -4,
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.40),
          offset: const Offset(0, 4),
          blurRadius: 12,
          spreadRadius: -2,
        ),
      ]),
      sigma: 0.5,
      saturation: 1.65,
      brightness: 1.32,
    ),
    dropletStretch: _darkGlideLook(1.38, 0.84),
    dropletGlide: _darkGlideLook(1.0, 1.0),
    dropletSettle: _darkDroplet(
      scaleX: 0.90,
      scaleY: 1.10,
      colors: [
        Colors.white.withValues(alpha: 0.22),
        Colors.white.withValues(alpha: 0.05),
        _paleIce.withValues(alpha: 0.20),
      ],
      stops: const [0.0, 0.62, 1.0],
      centerY: 0.30,
      radius: 1.0,
      inner: _darkDropletInner,
      outer: _darkDropletOuter,
    ),
    miniBody: const Color.fromRGBO(14, 18, 25, 0.28),
    miniSigma: 2.2,
    miniSaturation: 1.60,
    miniBrightness: 1.12,
    miniInner: [
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.48),
        const Offset(0, 1.5),
        1,
      ),
      MobileInnerShadow(_ice.withValues(alpha: 0.16), const Offset(0, -1.5), 2),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.20),
        const Offset(2, 0),
        2.5,
      ),
      MobileInnerShadow(
        Colors.white.withValues(alpha: 0.22),
        const Offset(-2, 0),
        2.5,
      ),
      MobileInnerShadow(
        _darkPrismCool.withValues(alpha: 0.20),
        const Offset(2.5, 0),
        5,
      ),
      MobileInnerShadow(
        _darkPrismWarm.withValues(alpha: 0.16),
        const Offset(-2.5, 0),
        5,
      ),
      MobileInnerShadow(
        Colors.black.withValues(alpha: 0.28),
        const Offset(0, 6),
        14,
      ),
    ],
    miniOuter: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.66),
        offset: const Offset(0, 16),
        blurRadius: 32,
        spreadRadius: -8,
      ),
      const BoxShadow(color: Colors.transparent),
    ],
    miniPressOuter: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.66),
        offset: const Offset(0, 16),
        blurRadius: 32,
        spreadRadius: -8,
      ),
      const BoxShadow(color: Colors.transparent),
    ],
    coverRing: const Color(0xFFF3F5F4).withValues(alpha: 0.10),
    // 样例只在 `.is-playing` 上给了暗态投影，静止态沿用同一组浅色投影。
    coverRestShadows: [
      BoxShadow(
        color: _slate.withValues(alpha: 0.08),
        offset: const Offset(0, 1),
        blurRadius: 3,
      ),
    ],
    coverPlayingShadows: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.55),
        offset: const Offset(0, 6),
        blurRadius: 16,
        spreadRadius: -2,
      ),
    ],
    ambientOpacity: 0.85,
    progressTrackColors: [
      Colors.white.withValues(alpha: 0.0),
      Colors.white.withValues(alpha: 0.12),
      Colors.white.withValues(alpha: 0.12),
      Colors.white.withValues(alpha: 0.0),
    ],
    progressFillColors: [
      Colors.white.withValues(alpha: 0.08),
      Colors.white.withValues(alpha: 0.62),
      Colors.white.withValues(alpha: 0.0),
    ],
    bloomColors: [
      const Color.fromRGBO(214, 232, 255, 0.30),
      Colors.white.withValues(alpha: 0.04),
      Colors.white.withValues(alpha: 0.0),
    ],
    bloomStops: const [0.0, 0.42, 0.70],
    solidDropletFill: Colors.white.withValues(alpha: 0.10),
    inkShadows: const <Shadow>[
      Shadow(color: Color(0x47000000), blurRadius: 2, offset: Offset(0, 1)),
    ],
  );

  static MobileOpticalDropletLook _lightDroplet({
    required double scaleX,
    required double scaleY,
    required List<Color> colors,
    required List<double> stops,
    required double centerY,
    required double radius,
    required List<MobileInnerShadow> inner,
    required List<BoxShadow> outer,
    double sigma = 2.0,
    double saturation = 1.45,
    double brightness = 1.08,
  }) {
    return MobileOpticalDropletLook(
      scaleX: scaleX,
      scaleY: scaleY,
      gradientColors: colors,
      gradientStops: stops,
      gradientCenterY: centerY,
      gradientRadius: radius,
      inner: inner,
      outer: outer,
      sigma: sigma,
      saturation: saturation,
      brightness: brightness,
    );
  }

  static MobileOpticalDropletLook _darkDroplet({
    required double scaleX,
    required double scaleY,
    required List<Color> colors,
    required List<double> stops,
    required double centerY,
    required double radius,
    required List<MobileInnerShadow> inner,
    required List<BoxShadow> outer,
    double sigma = 1.5,
    double saturation = 1.6,
    double brightness = 1.18,
  }) {
    return MobileOpticalDropletLook(
      scaleX: scaleX,
      scaleY: scaleY,
      gradientColors: colors,
      gradientStops: stops,
      gradientCenterY: centerY,
      gradientRadius: radius,
      inner: inner,
      outer: outer,
      sigma: sigma,
      saturation: saturation,
      brightness: brightness,
    );
  }

  /// 浅色滑移/拉伸清透材质（样例 `.is-stretching` / `.is-gliding-*`）：
  /// 中心几乎全透、只留边缘一圈冷白，背景滤镜几乎不模糊但强饱和。
  static MobileOpticalDropletLook _lightGlideLook(
    double scaleX,
    double scaleY,
  ) {
    return _lightDroplet(
      scaleX: scaleX,
      scaleY: scaleY,
      colors: [
        Colors.white.withValues(alpha: 0.22),
        const Color.fromRGBO(244, 247, 252, 0.10),
        const Color.fromRGBO(225, 232, 244, 0.42),
      ],
      stops: const [0.0, 0.64, 1.0],
      centerY: 0.35,
      radius: 1.0,
      inner: _lightDropletInner,
      outer: _lightDropletOuter,
      sigma: 0.6,
      saturation: 1.75,
      brightness: 1.14,
    );
  }

  /// 暗色滑移/拉伸清透材质（样例 `html.dark .is-gliding-*`）。
  static MobileOpticalDropletLook _darkGlideLook(double scaleX, double scaleY) {
    return _darkDroplet(
      scaleX: scaleX,
      scaleY: scaleY,
      colors: [
        Colors.white.withValues(alpha: 0.12),
        Colors.white.withValues(alpha: 0.03),
        const Color.fromRGBO(200, 225, 255, 0.22),
      ],
      stops: const [0.0, 0.64, 1.0],
      centerY: 0.35,
      radius: 1.0,
      inner: _darkDropletInner,
      outer: _darkDropletOuter,
      sigma: 0.6,
      saturation: 1.70,
      brightness: 1.26,
    );
  }
}

/// 最新版样例 `buildRoundedRectRefractionMap` + `feDisplacementMap` 的窄边缘折射参数。
///
/// 仅在最外 10dp 窄环带（`Math.min(10, Math.min(w, h) * 0.30)`）内沿外法线位移，
/// 幅度 `pow(sin(t * pi/2), 1.45) * 116 * min(1, distFromEdge / 1.5)`，
/// 导航坞 `scale = 16`（最大位移 `116/255 × 16 ≈ 7.28dp`），
/// 迷你播放器 `scale = 14`（最大位移 `116/255 × 14 ≈ 6.37dp`）。
abstract final class MobileOpticalRefraction {
  /// 样例 `Math.min(10, Math.min(w, h) * 0.30)`。
  static double bezelFor(Size size) => math.min(10.0, size.shortestSide * 0.30);

  /// 导航坞最大逻辑位移：`116/255 × feDisplacementMap scale 16 ≈ 7.28dp`。
  static const double dockMaxDisplacement = 16.0 * 116.0 / 255.0;

  /// 迷你播放器最大逻辑位移：`116/255 × feDisplacementMap scale 14 ≈ 6.37dp`。
  static const double miniPlayerMaxDisplacement = 14.0 * 116.0 / 255.0;
}

/// 光学玻璃在实底模式与「浅色玻璃压在暗色壁纸」时的自适配衍生令牌
/// （对齐 `mobile/chrome.css:7-65` & `mobile/refglass.css:274-312`）。
MobileOpticalGlassTokens _resolveMobileOpticalTokens(
  Brightness brightness, {
  required bool lightOnDarkBackdrop,
  required bool solid,
}) {
  if (solid) {
    return brightness == Brightness.light
        ? _lightSolidTokens
        : _darkSolidTokens;
  }
  if (brightness == Brightness.light && lightOnDarkBackdrop) {
    return _lightOnDarkBackdropTokens;
  }
  return MobileOpticalGlassTokens.of(brightness);
}

final MobileOpticalGlassTokens _lightSolidTokens = MobileOpticalGlassTokens
    .light
    ._withOverrides(
      ink: const Color(0xFF111113),
      inkVariant: const Color(0xFF6C6C70),
      solidDropletFill: const Color(0xFFECECF1),
      inkShadows: const <Shadow>[],
    );

final MobileOpticalGlassTokens _darkSolidTokens = MobileOpticalGlassTokens.dark
    ._withOverrides(
      ink: const Color(0xFFF5F5F7),
      inkVariant: const Color(0xFF86868C),
      solidDropletFill: Colors.white.withValues(alpha: 0.10),
      inkShadows: const <Shadow>[],
    );

/// 浅色玻璃压在暗色壁纸上时的亮白自适配档（`refglass.css:275-312` `data-lg-tone="dark"`）。
final MobileOpticalGlassTokens _lightOnDarkBackdropTokens =
    MobileOpticalGlassTokens.light._withOverrides(
      ink: const Color(0xFFF7F8F6),
      inkVariant: const Color(0xDBF6F8F6),
      dropletNormal: MobileOpticalGlassTokens._darkDroplet(
        scaleX: 1.0,
        scaleY: 1.0,
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.06),
          const Color.fromRGBO(210, 232, 255, 0.20),
        ],
        stops: const [0.0, 0.62, 1.0],
        centerY: 0.30,
        radius: 1.0,
        inner: MobileOpticalGlassTokens._padInner([
          MobileInnerShadow(
            Colors.white.withValues(alpha: 0.68),
            const Offset(0, 1.5),
            1,
          ),
          MobileInnerShadow(
            const Color.fromRGBO(200, 225, 255, 0.26),
            const Offset(0, -1),
            1.5,
          ),
          MobileInnerShadow(
            Colors.black.withValues(alpha: 0.18),
            const Offset(0, 4),
            8,
          ),
        ]),
        outer: MobileOpticalGlassTokens._padOuter([
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            offset: const Offset(0, 4),
            blurRadius: 12,
            spreadRadius: -2,
          ),
        ]),
      ),
      progressTrackColors: [
        Colors.white.withValues(alpha: 0.0),
        Colors.white.withValues(alpha: 0.16),
        Colors.white.withValues(alpha: 0.16),
        Colors.white.withValues(alpha: 0.0),
      ],
      progressFillColors: [
        Colors.white.withValues(alpha: 0.12),
        Colors.white.withValues(alpha: 0.72),
        Colors.white.withValues(alpha: 0.0),
      ],
      inkShadows: const <Shadow>[
        Shadow(color: Color(0x7A000000), blurRadius: 2, offset: Offset(0, 1)),
      ],
    );
