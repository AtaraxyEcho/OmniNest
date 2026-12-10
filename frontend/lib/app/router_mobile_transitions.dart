part of 'router.dart';

/// 移动端二级路由转场形态（对齐原型 `polish.css:188-265`）：
/// - [push]：模块全屏页与阅读器（手机右推 `34%` / 退 `28%`，平板轻滑 `5%`）；
/// - [rise]：详情页（自下浮起 `7%` + `0.98 → 1.0` 轻缩放，退场下沉 `9%`）；
/// - [soft]：全局搜索与视频播放器（`0.985 ↔ 1.0` 柔和缩放淡入淡出）。
enum _MobileRouteTransitionKind { push, rise, soft }

/// 移动端二级路由方向性入场转场（对齐原型 `motion-tokens.css` & `polish.css`）：
/// - 入场 `--motion-t`（400ms）/ 轻层 `--motion-t-fast`（300ms），退场统一 300ms；
/// - 退场期间自动屏蔽指针与语义，并通过 `RepaintBoundary` 隔离重绘。
Page<void> _mobileSecondaryTransitionPage(
  BuildContext context,
  LocalKey key,
  Widget child, {
  _MobileRouteTransitionKind kind = _MobileRouteTransitionKind.push,
}) {
  final enterDuration =
      kind == _MobileRouteTransitionKind.push
          ? MotionToken.mobilePushEnter
          : MotionToken.mobilePushExit;
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: enterDuration,
    reverseTransitionDuration: MotionToken.mobilePushExit,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final size = MediaQuery.sizeOf(context);
      final isWideOrLandscape =
          size.width >= ResponsiveBreakpoints.tabletRailStart ||
          (size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
              size.width > size.height);
      final merged = Listenable.merge([animation, secondaryAnimation]);
      return AnimatedBuilder(
        animation: merged,
        child: RepaintBoundary(child: child),
        builder: (context, inner) {
          final isReversing = animation.status == AnimationStatus.reverse;
          final rawEnter = animation.value.clamp(0.0, 1.0);
          final enterT = (isReversing
                  ? MotionToken.mobileExitCurve
                  : MotionToken.easeOutMobile)
              .transform(rawEnter)
              .clamp(0.0, 1.0);
          final exitT = MotionToken.easeOutMobile
              .transform(secondaryAnimation.value.clamp(0.0, 1.0))
              .clamp(0.0, 1.0);
          final isCovered = secondaryAnimation.value > 0.001;

          final double dx;
          final double dy;
          final double scale;
          switch (kind) {
            case _MobileRouteTransitionKind.push:
              final shiftRatio =
                  isWideOrLandscape ? 0.05 : (isReversing ? 0.28 : 0.34);
              final parallax = isWideOrLandscape ? 0.02 : 0.06;
              dx =
                  size.width * shiftRatio * (1.0 - enterT) -
                  size.width * parallax * exitT;
              dy = 0.0;
              scale = 1.0;
            case _MobileRouteTransitionKind.rise:
              final riseRatio = isReversing ? 0.09 : 0.07;
              dx = 0.0;
              dy = size.height * riseRatio * (1.0 - enterT);
              scale = 0.98 + 0.02 * enterT;
            case _MobileRouteTransitionKind.soft:
              // 原型 polish.css:263-266：搜索等柔入浮层带 -16px 顶部轻落位移。
              dx = 0.0;
              dy = -16.0 * (1.0 - enterT);
              scale = 0.985 + 0.015 * enterT;
          }

          // 被覆盖的下层页面保持不透明（仅随视差位移），避免二次推入/弹出时把底层壁纸透出来。
          final opacity = enterT.clamp(0.0, 1.0);
          Widget transformed = inner!;
          if (scale != 1.0) {
            transformed = Transform.scale(scale: scale, child: transformed);
          }
          if (dx != 0.0 || dy != 0.0) {
            transformed = Transform.translate(
              offset: Offset(dx, dy),
              child: transformed,
            );
          }
          return IgnorePointer(
            ignoring: isCovered,
            child: ExcludeSemantics(
              excluding: isCovered,
              child: Opacity(
                opacity: opacity,
                alwaysIncludeSemantics: true,
                child: transformed,
              ),
            ),
          );
        },
      );
    },
  );
}

/// 移动端四空间分支切换容器（对齐原型 `foundation.css:48-52` 与 `336-351`）：
/// - 切换动画期间同时保持入场页（active）与退场页（was）可见，消除旧页瞬间消失的闪断感；
/// - 手机竖屏：240ms 双向并行滑移交叉淡化（旧页 `0 → -28px*dir`，新页 `+28px*dir → 0`）；
/// - 平板/横屏：400ms 序贯切换（旧页前 45% 原地淡出，新页 35% 延迟后从 `+16px` 浮入）；
/// - 动画完成后旧分支切回 `Offstage`，不残留后台绘制成本。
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
    duration: MotionToken.spaceSwitch,
    value: 1,
  )..addStatusListener(_handleStatusChanged);

  int? _previousIndex;
  double _direction = 1.0;

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && _previousIndex != null) {
      setState(() {
        _previousIndex = null;
      });
    }
  }

  bool _isRailMode(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= ResponsiveBreakpoints.tabletRailStart ||
        (size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
            size.width > size.height);
  }

  @override
  void didUpdateWidget(covariant _MobileBranchTransitionContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex == widget.currentIndex) {
      return;
    }
    _direction = widget.currentIndex >= oldWidget.currentIndex ? 1.0 : -1.0;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _previousIndex = null;
      _controller.value = 1;
      return;
    }
    _previousIndex = oldWidget.currentIndex;
    _controller.duration =
        _isRailMode(context)
            ? MotionToken.mobileSpaceTablet
            : MotionToken.spaceSwitch;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.currentIndex;
    final previous = _previousIndex;
    final isRailMode = _isRailMode(context);
    return Semantics(
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final raw = _controller.value.clamp(0.0, 1.0);
          final double enterOpacity;
          final Offset enterOffset;
          final double exitOpacity;
          final Offset exitOffset;

          if (isRailMode) {
            // 平板/横屏严格序贯切换：旧页前 38% 彻底淡出离场，新页自 38% 起从 +16px 浮入，
            // 避免旧/新空间顶栏在同一帧重叠产生残影（对齐原型 foundation.css:336-351）。
            final outRaw = (raw / 0.38).clamp(0.0, 1.0);
            exitOpacity =
                raw >= 0.38
                    ? 0.0
                    : 1.0 -
                        MotionToken.mobileExitCurve
                            .transform(outRaw)
                            .clamp(0.0, 1.0);
            exitOffset = Offset.zero;

            final inRaw = ((raw - 0.38) / 0.62).clamp(0.0, 1.0);
            final inT = MotionToken.easeOutMobile
                .transform(inRaw)
                .clamp(0.0, 1.0);
            enterOpacity = inT;
            enterOffset = Offset(0, 16.0 * (1.0 - inT));
          } else {
            // 手机竖屏双向并行滑移交叉淡化。
            final t = MotionToken.easeOutMobile.transform(raw).clamp(0.0, 1.0);
            enterOpacity = t;
            enterOffset = Offset(28.0 * _direction * (1.0 - t), 0);
            exitOpacity = (1.0 - t).clamp(0.0, 1.0);
            exitOffset = Offset(-28.0 * _direction * t, 0);
          }

          // 严格保持 Stack 子节点固定顺序 0..N-1，严禁重排：分支内含 Navigator 与
          // InheritedWidget，重排会触发 Element 失活重挂并抛出 `_dependents.isEmpty` 断言。
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                _MobileBranchSlot(
                  key: ValueKey<int>(index),
                  isCurrent: index == current,
                  isVisible:
                      (index == current && (!isRailMode || raw >= 0.38)) ||
                      (previous != null &&
                          index == previous &&
                          exitOpacity > 0.001 &&
                          raw < 1.0),
                  opacity:
                      index == current
                          ? enterOpacity
                          : (index == previous ? exitOpacity : 0.0),
                  offset:
                      index == current
                          ? enterOffset
                          : (index == previous ? exitOffset : Offset.zero),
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
    required this.isVisible,
    required this.opacity,
    required this.offset,
    required this.child,
    super.key,
  });

  final bool isCurrent;
  final bool isVisible;
  final double opacity;
  final Offset offset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !isCurrent,
      child: ExcludeSemantics(
        excluding: !isCurrent,
        child: Offstage(
          offstage: !isVisible,
          child: TickerMode(
            enabled: isCurrent,
            child: Opacity(
              opacity: opacity,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: offset,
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
        .getInheritedWidgetOfExactType<MobileNowPlayingTransitionScope>()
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
  Duration get transitionDuration => MotionToken.mobilePushEnter;

  @override
  Duration get reverseTransitionDuration => MotionToken.mobilePushExit;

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
      curve: MotionToken.easeOutMobile,
      reverseCurve: MotionToken.mobileExitCurve,
    );
    // 保持 100% 不透明纯上滑/下滑，避免 0.92 淡入淡出在进出首尾几帧透出下层首页背景图。
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(curved),
      child: RepaintBoundary(child: child),
    );
  }
}
