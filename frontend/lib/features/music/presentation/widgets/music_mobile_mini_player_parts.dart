part of 'music_mobile_mini_player_slot.dart';

/// 迷你条封面：40dp 方形 + 12dp 圆角 + 1px 外细环，播放态平滑过渡到更深投影。
class _MiniCoverArt extends StatelessWidget {
  const _MiniCoverArt({
    required this.title,
    required this.imageUrl,
    required this.ring,
    required this.playing,
    required this.shadow,
  });

  final String title;
  final String? imageUrl;
  final Color ring;
  final bool playing;
  final BoxShadow shadow;

  @override
  Widget build(BuildContext context) {
    const radius = MobileLayoutTokens.miniPlayerArtworkRadius;
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: MusicDeckArtwork(
        title: title,
        imageUrl: imageUrl,
        borderRadius: 0,
      ),
    );
    return TweenAnimationBuilder<BoxShadow?>(
      tween: _BoxShadowTween(end: shadow),
      duration: MotionToken.reduced(
        context,
        playing
            ? MotionToken.opticalCoverShadowLift
            : MotionToken.opticalCoverShadowRest,
      ),
      curve:
          playing
              ? MotionToken.opticalGlideCurve
              : MotionToken.opticalCoverRestCurve,
      child: art,
      builder: (context, currentShadow, child) {
        return CustomPaint(
          painter: MobileGlassOuterShadowPainter(
            radius: radius,
            // 按 CSS `box-shadow` 叠层规范：1dp 细环置首项以落于投影之上。
            shadows: [
              BoxShadow(color: ring, spreadRadius: 1),
              if (currentShadow != null) currentShadow,
            ],
          ),
          child: child,
        );
      },
    );
  }
}

class _BoxShadowTween extends Tween<BoxShadow?> {
  _BoxShadowTween({required super.end}) : super(begin: null);

  @override
  BoxShadow? lerp(double t) => BoxShadow.lerp(begin, end, t);
}

/// 标题右侧的三条均衡器（样例 `.mini-eq`）：播放态显形并各自按 780/620/860ms 交替脉冲。
class _MiniEqualizer extends StatefulWidget {
  const _MiniEqualizer({required this.playing, required this.color});

  final bool playing;
  final Color color;

  @override
  State<_MiniEqualizer> createState() => _MiniEqualizerState();
}

class _MiniEqualizerState extends State<_MiniEqualizer>
    with TickerProviderStateMixin {
  static const List<Duration> _periods = <Duration>[
    MotionToken.opticalEqPulseA,
    MotionToken.opticalEqPulseB,
    MotionToken.opticalEqPulseC,
  ];
  static const List<Duration> _delays = <Duration>[
    Duration.zero,
    MotionToken.opticalEqPulseDelayB,
    MotionToken.opticalEqPulseDelayC,
  ];

  late final List<AnimationController> _bars;
  final List<Timer> _delayTimers = <Timer>[];

  @override
  void initState() {
    super.initState();
    _bars = <AnimationController>[
      for (final period in _periods)
        AnimationController(vsync: this, duration: period),
    ];
    _sync();
  }

  @override
  void didUpdateWidget(_MiniEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) {
      _sync();
    }
  }

  @override
  void dispose() {
    for (final timer in _delayTimers) {
      timer.cancel();
    }
    for (final bar in _bars) {
      bar.dispose();
    }
    super.dispose();
  }

  /// 播放时按样例的逐条延迟启动交替脉冲；减弱动效下停在错落静帧，不启动循环。
  void _sync() {
    for (final timer in _delayTimers) {
      timer.cancel();
    }
    _delayTimers.clear();
    for (final bar in _bars) {
      bar.stop();
      bar.value = 0.0;
    }
    if (!widget.playing) {
      return;
    }
    if (MotionToken.prefersReducedOnPlatform()) {
      const staticLevels = <double>[0.55, 0.95, 0.70];
      for (var i = 0; i < _bars.length; i++) {
        _bars[i].value = staticLevels[i];
      }
      return;
    }
    for (var i = 0; i < _bars.length; i++) {
      final bar = _bars[i];
      if (_delays[i] == Duration.zero) {
        bar.repeat(reverse: true);
      } else {
        _delayTimers.add(Timer(_delays[i], () => bar.repeat(reverse: true)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedOpacity(
        opacity: widget.playing ? 0.78 : 0.0,
        duration: MotionToken.reduced(context, MotionToken.opticalEqFade),
        curve: Curves.ease,
        alwaysIncludeSemantics: true,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.opticalEqSpread),
          curve: MotionToken.opticalDropletCurve,
          transformAlignment: Alignment.center,
          transform:
              Matrix4.identity()
                ..scaleByDouble(widget.playing ? 1.0 : 0.6, 1.0, 1.0, 1.0),
          child: SizedBox(
            height: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // 样例 `.mini-eq` 用 `gap: 1.5px`：间距只落在条与条之间，
                // 首尾不加，否则整条均衡器比样例宽 1.5dp（缩放后 5.94 vs 5.03）。
                for (var index = 0; index < _bars.length; index++) ...[
                  if (index > 0) const SizedBox(width: 1.5),
                  AnimatedBuilder(
                    animation: _bars[index],
                    builder: (context, _) {
                      // 样例 eq-pulse：ease-in-out，3px/0.55 → 10px/1.0。
                      final v = Curves.easeInOut.transform(_bars[index].value);
                      return SizedBox(
                        width: 1.8,
                        height: 3.0 + 7.0 * v,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.color.withValues(
                              alpha: 0.55 + 0.45 * v,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片底缘的环境光晕（样例 `.mini-player-glass::after`）：
/// 左下起色的椭圆径向渐变 + 8px 模糊，受卡片 24dp 圆角裁切，层不透明度按明暗取 0.45 / 0.85。
class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: opacity,
      duration: MotionToken.reduced(context, MotionToken.opticalAmbientFade),
      curve: Curves.ease,
      alwaysIncludeSemantics: true,
      child: ImageFiltered(
        // CSS `filter: blur(8px)` 直接指定高斯标准差 sigma = 8。
        imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: color),
          duration: MotionToken.reduced(context, MotionToken.opticalAmbientHue),
          curve: Curves.ease,
          builder: (context, value, _) {
            final resolved = value ?? color;
            return CustomPaint(
              painter: MobileGlassEllipseGradientPainter(
                colors: [
                  // 样例曲目列表 `--player-ambient` 峰值不透明度 0.28，CSS `ellipse at 25% 100%`
                  // 默认取 farthest-corner（rx = 0.75×√2 ≈ 1.06, ry = 1.0×√2 ≈ 1.414）。
                  resolved.withValues(alpha: 0.28),
                  resolved.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.72],
                centerX: 0.25,
                centerY: 1.0,
                radius: 1.414,
                radiusX: 1.06,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 贴卡片底缘的渐隐进度轨：两端淡出的细轨 + 同样渐隐的已播填充，无滑块。
class _OpticalProgressTrack extends StatelessWidget {
  const _OpticalProgressTrack({
    required this.value,
    required this.trackColors,
    required this.fillColors,
  });

  final double value;
  final List<Color> trackColors;
  final List<Color> fillColors;

  @override
  Widget build(BuildContext context) {
    final factor = value.clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              colors: trackColors,
              stops: const [0.0, 0.2, 0.8, 1.0],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: MotionToken.reduced(context, MotionToken.opticalProgress),
            curve: Curves.easeOut,
            widthFactor: factor,
            heightFactor: 1.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  colors: fillColors,
                  stops: const [0.0, 0.72, 1.0],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 无框播控钮：按压时泛起一圈柔光晕并把图标压到 0.82，松开后光晕向外扩散、图标回弹。
class _OpticalCtrlButton extends StatefulWidget {
  const _OpticalCtrlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.size,
    required this.tokens,
    this.nudge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  final MobileOpticalGlassTokens tokens;

  /// 下一首用「向前轻推」的释放形态，播放/暂停用原地回弹。
  final bool nudge;

  @override
  State<_OpticalCtrlButton> createState() => _OpticalCtrlButtonState();
}

enum _CtrlPhase { idle, pressing, cancelling, releasing }

class _OpticalCtrlButtonState extends State<_OpticalCtrlButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  _CtrlPhase _phase = _CtrlPhase.idle;
  double _cancelOpacity = 0.0;
  double _cancelScale = 0.72;
  double _cancelIconScale = 1.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: MotionToken.opticalBloomRelease,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    setState(() => _phase = _CtrlPhase.pressing);
    _controller.duration = MotionToken.reduced(
      context,
      MotionToken.opticalBloomPress,
    );
    _controller.forward(from: 0.0);
  }

  void _onCancel() {
    if (_phase != _CtrlPhase.pressing) {
      return;
    }
    final bloom = _bloomAt(_controller.value);
    final icon = _iconAt(_controller.value);
    _cancelOpacity = bloom.opacity;
    _cancelScale = bloom.scale;
    _cancelIconScale = icon.scale;
    setState(() => _phase = _CtrlPhase.cancelling);
    _controller.duration = MotionToken.reduced(
      context,
      MotionToken.opticalBloomFadeOut,
    );
    _controller.forward(from: 0.0);
  }

  void _onRelease() {
    if (_phase != _CtrlPhase.pressing) {
      return;
    }
    setState(() => _phase = _CtrlPhase.releasing);
    _controller.duration = MotionToken.reduced(
      context,
      MotionToken.opticalBloomRelease,
    );
    _controller.forward(from: 0.0);
  }

  /// 光晕（不透明度, 缩放, 横向位移）：按原始进度分段应用样例曲线，确保峰值准确落在 26%/28%。
  ({double opacity, double scale, double dx}) _bloomAt(double t) {
    switch (_phase) {
      case _CtrlPhase.idle:
        return (opacity: 0.0, scale: 0.72, dx: 0.0);
      case _CtrlPhase.pressing:
        // 样例 `:active::before`：opacity 80ms ease-out，scale 100ms ease-out。
        final opK = Curves.easeOut.transform((t / 0.8).clamp(0.0, 1.0));
        final scK = Curves.easeOut.transform(t.clamp(0.0, 1.0));
        return (
          opacity: 0.78 * opK,
          scale: 0.72 + (0.76 - 0.72) * scK,
          dx: 0.0,
        );
      case _CtrlPhase.cancelling:
        final opK = Curves.easeOut.transform(t.clamp(0.0, 1.0));
        final scK = MotionToken.opticalGlideCurve.transform(t.clamp(0.0, 1.0));
        return (
          opacity: _cancelOpacity * (1.0 - opK),
          scale: _cancelScale + (0.72 - _cancelScale) * scK,
          dx: 0.0,
        );
      case _CtrlPhase.releasing:
        final peak = widget.nudge ? 0.28 : 0.26;
        final peakOpacity = widget.nudge ? 0.94 : 0.96;
        final endScale = widget.nudge ? 1.38 : 1.42;
        final endDx = widget.nudge ? 6.0 : 0.0;
        final peakDx = widget.nudge ? 3.0 : 0.0;
        if (t <= peak) {
          final k = MotionToken.opticalBloomCurve.transform(
            (t / peak).clamp(0.0, 1.0),
          );
          return (
            opacity: 0.78 + (peakOpacity - 0.78) * k,
            scale: 0.76 + (1.06 - 0.76) * k,
            dx: peakDx * k,
          );
        }
        final k = MotionToken.opticalBloomCurve.transform(
          ((t - peak) / (1.0 - peak)).clamp(0.0, 1.0),
        );
        return (
          opacity: peakOpacity * (1.0 - k),
          scale: 1.06 + (endScale - 1.06) * k,
          dx: peakDx + (endDx - peakDx) * k,
        );
    }
  }

  /// 图标（缩放, 横向位移）：释放期按原始时间占前 300/480，各段独立应用弹性曲线。
  ({double scale, double dx}) _iconAt(double t) {
    switch (_phase) {
      case _CtrlPhase.idle:
        return (scale: 1.0, dx: 0.0);
      case _CtrlPhase.pressing:
        final k = Curves.easeOut.transform(t.clamp(0.0, 1.0));
        return (scale: 1.0 + (0.82 - 1.0) * k, dx: 0.0);
      case _CtrlPhase.cancelling:
        final k = MotionToken.opticalIconPopCurve.transform(t.clamp(0.0, 1.0));
        return (
          scale: _cancelIconScale + (1.0 - _cancelIconScale) * k,
          dx: 0.0,
        );
      case _CtrlPhase.releasing:
        final ti = (t / _iconReleaseShare).clamp(0.0, 1.0);
        final startScale = widget.nudge ? 0.84 : 0.82;
        final peak = widget.nudge ? 0.45 : 0.55;
        final peakScale = widget.nudge ? 1.04 : 1.08;
        final peakDx = widget.nudge ? 3.5 : 0.0;
        if (ti <= peak) {
          final k = MotionToken.opticalIconPopCurve.transform(
            (ti / peak).clamp(0.0, 1.0),
          );
          return (
            scale: startScale + (peakScale - startScale) * k,
            dx: peakDx * k,
          );
        }
        final k = MotionToken.opticalIconPopCurve.transform(
          ((ti - peak) / (1.0 - peak)).clamp(0.0, 1.0),
        );
        return (
          scale: peakScale + (1.0 - peakScale) * k,
          dx: peakDx * (1.0 - k),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final bloomSize = widget.size + _bloomBleed * 2;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: _onTapDown,
          onTapUp: (_) => _onRelease(),
          onTapCancel: _onCancel,
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final bloom = _bloomAt(_controller.value);
                    if (bloom.opacity <= 0.001) {
                      return const SizedBox.shrink();
                    }
                    return IgnorePointer(
                      child: Opacity(
                        opacity: bloom.opacity.clamp(0.0, 1.0),
                        alwaysIncludeSemantics: true,
                        child: Transform.translate(
                          offset: Offset(bloom.dx, 0),
                          child: Transform.scale(
                            scale: bloom.scale,
                            child: CustomPaint(
                              size: Size.square(bloomSize),
                              painter: _BloomPainter(
                                colors: tokens.bloomColors,
                                stops: tokens.bloomStops,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final icon = _iconAt(_controller.value);
                    return Transform.translate(
                      offset: Offset(icon.dx, 0),
                      child: Transform.scale(
                        scale: icon.scale,
                        child: Icon(
                          widget.icon,
                          size: 20,
                          color: tokens.ink,
                          shadows: tokens.inkShadows,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 光晕相对按钮向外溢出的半径（样例 `.player-ctrl-btn::before` 的 `inset: -16px`）。
const double _bloomBleed = 16;

/// 图标回弹只占释放动画的前 300/480。
const double _iconReleaseShare = 0.625;

class _BloomPainter extends CustomPainter {
  const _BloomPainter({required this.colors, required this.stops});

  final List<Color> colors;
  final List<double> stops;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || colors.isEmpty) {
      return;
    }
    // 样例 `radial-gradient(circle at 50% 45%, ...)` 的默认尺寸是最远角，
    // 方形盒下半径 = 边长 × sqrt(0.5² + 0.55²) ≈ 0.743。
    final center = Offset(size.width * 0.5, size.height * 0.45);
    final radius = size.width * 0.743;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(center, radius, colors, stops)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
    );
  }

  @override
  bool shouldRepaint(_BloomPainter oldDelegate) {
    return oldDelegate.colors != colors || oldDelegate.stops != stops;
  }
}
