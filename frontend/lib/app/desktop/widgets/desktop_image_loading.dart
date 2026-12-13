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

/// 解码完成后的柔滑淡入（纯图层合成 FadeTransition，避免 Windows 上 20+ 封面并发
/// 跑 900ms 逐帧 ImageFilter.blur 导致切页掉帧与卡顿）。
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
    duration: DesktopMotion.routeFade,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: DesktopMotion.ease,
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
    return FadeTransition(
      opacity: _opacity,
      alwaysIncludeSemantics: true,
      child: widget.child,
    );
  }
}
