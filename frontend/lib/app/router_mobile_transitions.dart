part of 'router.dart';

/// 移动端二级路由统一推入过渡（220ms 入场 / 150ms 退场）。
///
/// 新页从右侧 8% 位移淡入至 0，同时对被覆盖的旧页施加 -4% 水平视差退让；
/// 退场期间自动屏蔽指针与语义，并通过 `RepaintBoundary` 与 `alwaysIncludeSemantics`
/// 隔离重绘层并维持无障碍语义树稳定。
Page<void> _mobileSecondaryTransitionPage(
  BuildContext context,
  LocalKey key,
  Widget child,
) {
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: MotionToken.pageSwitch,
    reverseTransitionDuration: MotionToken.fast,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final merged = Listenable.merge([animation, secondaryAnimation]);
      return AnimatedBuilder(
        animation: merged,
        child: RepaintBoundary(child: child),
        builder: (context, inner) {
          final enterT = MotionToken.curve
              .transform(animation.value.clamp(0.0, 1.0))
              .clamp(0.0, 1.0);
          final exitT = MotionToken.curve
              .transform(secondaryAnimation.value.clamp(0.0, 1.0))
              .clamp(0.0, 1.0);
          final isExiting = secondaryAnimation.value > 0.001;
          final dx = 0.08 * (1.0 - enterT) - 0.04 * exitT;
          final opacity = (enterT * (1.0 - 0.12 * exitT)).clamp(0.0, 1.0);
          return IgnorePointer(
            ignoring: isExiting,
            child: ExcludeSemantics(
              excluding: isExiting,
              child: Opacity(
                opacity: opacity,
                alwaysIncludeSemantics: true,
                child: FractionalTranslation(
                  translation: Offset(dx, 0),
                  child: inner,
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// 移动端四空间分支切换容器（220ms 双向 ±14px 交叉淡入淡出）。
///
/// 替代原先瞬隐 `Offstage` 与壳层外重复的 `ModuleSwitchTransition`，各分支
/// 保持恒定树深，非活跃分支维持 `Offstage + TickerMode(false) + ExcludeSemantics`。
class _MobileBranchTransitionContainer extends StatefulWidget {
  const _MobileBranchTransitionContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_MobileBranchTransitionContainer> createState() =>
      _MobileBranchTransitionContainerState();
}

class _MobileBranchTransitionContainerState
    extends State<_MobileBranchTransitionContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MotionToken.pageSwitch,
    value: 1,
  )..addStatusListener(_onStatusChanged);
  int? _exitingIndex;
  bool _forward = true;

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && _exitingIndex != null) {
      setState(() => _exitingIndex = null);
    }
  }

  @override
  void didUpdateWidget(covariant _MobileBranchTransitionContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex == widget.currentIndex) {
      return;
    }
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _exitingIndex = null;
      _controller.value = 1;
      return;
    }
    _forward = widget.currentIndex > oldWidget.currentIndex;
    _exitingIndex = oldWidget.currentIndex;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.currentIndex;
    final exiting = _exitingIndex;
    final dir = _forward ? 1.0 : -1.0;
    return Semantics(
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final raw = _controller.value.clamp(0.0, 1.0);
          final enterT = MotionToken.curve.transform(raw).clamp(0.0, 1.0);
          final exitProgress = Curves.easeOut.transform(raw).clamp(0.0, 1.0);
          final exitT = 1.0 - exitProgress;
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                _MobileBranchSlot(
                  key: ValueKey<int>(index),
                  isCurrent: index == current,
                  isExiting: index == exiting && index != current,
                  opacity:
                      index == current
                          ? enterT
                          : (index == exiting ? exitT : 0.0),
                  dx:
                      index == current
                          ? dir * 14.0 * (1.0 - enterT)
                          : (index == exiting ? -dir * 14.0 * exitProgress : 0),
                  child: widget.children[index],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MobileBranchSlot extends StatelessWidget {
  const _MobileBranchSlot({
    required this.isCurrent,
    required this.isExiting,
    required this.opacity,
    required this.dx,
    required this.child,
    super.key,
  });

  final bool isCurrent;
  final bool isExiting;
  final double opacity;
  final double dx;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !isCurrent,
      child: ExcludeSemantics(
        excluding: !isCurrent,
        child: Offstage(
          offstage: !isCurrent && !isExiting,
          child: TickerMode(
            enabled: isCurrent || isExiting,
            child: Opacity(
              opacity: opacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: RepaintBoundary(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 将移动端正在播放路由的 [AnimationController] 暴露给子树，供后续跟手下拉收起复用。
class MobileNowPlayingTransitionScope extends InheritedWidget {
  const MobileNowPlayingTransitionScope({
    required this.controller,
    required super.child,
    super.key,
  });

  final AnimationController? controller;

  static AnimationController? maybeControllerOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<MobileNowPlayingTransitionScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(MobileNowPlayingTransitionScope oldWidget) {
    return oldWidget.controller != controller;
  }
}

/// 移动端 `/music/now-playing` 专属非不透明上滑展开页面。
class _MobileNowPlayingPage extends Page<void> {
  const _MobileNowPlayingPage({required this.child, super.key});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    return _MobileNowPlayingRoute(settings: this, child: child);
  }
}

class _MobileNowPlayingRoute extends PageRoute<void> {
  _MobileNowPlayingRoute({required this.child, super.settings});

  final Widget child;

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => MotionToken.normal;

  @override
  Duration get reverseTransitionDuration => MotionToken.pageSwitch;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return MobileNowPlayingTransitionScope(
      controller: controller,
      child: child,
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return child;
    }
    final curved = CurvedAnimation(
      parent: animation,
      curve: MotionToken.curve,
      reverseCurve: MotionToken.curveIn,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(curved),
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
        alwaysIncludeSemantics: true,
        child: RepaintBoundary(child: child),
      ),
    );
  }
}
