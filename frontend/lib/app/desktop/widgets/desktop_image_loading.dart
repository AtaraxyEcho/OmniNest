part of 'desktop_surfaces.dart';

class _ImageShimmer extends StatefulWidget {
  const _ImageShimmer({required this.borderRadius});

  final BorderRadius? borderRadius;

  @override
  State<_ImageShimmer> createState() => _ImageShimmerState();
}

class _ImageShimmerState extends State<_ImageShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.imageShimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final base = skin.raise2;
    // 样例 `polish.css:204`：100deg 扫光，中段提亮 12%。
    final highlight = Color.lerp(base, skin.text, 0.12)!;
    final radius = widget.borderRadius ?? BorderRadius.zero;
    return AnimatedBuilder(
      animation: _controller,
      builder:
          (context, _) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment(-1.6 + _controller.value * 3.2, -0.2),
                end: Alignment(-0.6 + _controller.value * 3.2, 0.2),
                colors: [base, highlight, base],
              ),
            ),
          ),
    );
  }
}

/// 解码完成后的柔焦清晰化入场（样例 `motion.css:15-18`）：
/// 透明度 600ms 淡入、同时从 18px 模糊收束至 0（900ms）；收束完毕卸载滤镜避免稳态开销。
class _ImageFadeIn extends StatefulWidget {
  const _ImageFadeIn({required this.child});

  final Widget child;

  @override
  State<_ImageFadeIn> createState() => _ImageFadeInState();
}

class _ImageFadeInState extends State<_ImageFadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.imageBlur,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
      return;
    }
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.value >= 1) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final raw = _controller.value;
        if (raw >= 0.999) {
          return child!;
        }
        // 透明度 600ms 先完成，模糊 900ms 缓慢收清。
        final opacityT = DesktopMotion.ease
            .transform((raw / (600 / 900)).clamp(0.0, 1.0))
            .clamp(0.0, 1.0);
        final blurT = DesktopMotion.ease.transform(raw).clamp(0.0, 1.0);
        final sigma = 18.0 * (1 - blurT);
        Widget content = Opacity(
          opacity: opacityT,
          alwaysIncludeSemantics: true,
          child: child,
        );
        if (sigma > 0.2) {
          content = ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.clamp,
            ),
            child: content,
          );
        }
        return content;
      },
      child: widget.child,
    );
  }
}
