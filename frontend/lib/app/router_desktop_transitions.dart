part of 'router.dart';

/// 音乐沉浸播放页专属上滑淡入（700ms）与下滑淡出（400ms），
/// 带播放条封面到唱盘的共享元素过渡（`motion.css:42-44`）。
GoRoute _desktopNowPlayingRoute(
  String path,
  Widget Function(GoRouterState state) builder, {
  GlobalKey<NavigatorState>? parentNavigatorKey,
}) {
  return GoRoute(
    path: path,
    parentNavigatorKey: parentNavigatorKey,
    pageBuilder: (context, state) {
      final child = routeSurface(path, builder(state));
      if (!_isDesktopRouteContext(context)) {
        return _MobileNowPlayingPage(key: state.pageKey, child: child);
      }
      final hasArtSource = DesktopNowPlayingArtTransition.sourceRect != null;
      return CustomTransitionPage<void>(
        key: state.pageKey,
        transitionDuration:
            hasArtSource
                ? DesktopMotion.npArtTransition
                : DesktopMotion.nowPlayingIn,
        reverseTransitionDuration: DesktopMotion.nowPlayingOut,
        child: DesktopImmersiveOverlay(
          path: state.uri.toString(),
          child: child,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
            return child;
          }
          return DesktopNowPlayingTransitionWrapper(
            animation: animation,
            child: child,
          );
        },
      );
    },
  );
}

Page<void> _immersiveTransitionPage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  required Duration duration,
  Duration? reverseDuration,
  bool pureFade = false,
  bool readerMode = false,
  bool videoMode = false,
  String? photoTransitionId,
}) {
  final isDesktop = _isDesktopRouteContext(context);
  final wrapped =
      isDesktop
          ? DesktopImmersiveOverlay(path: state.uri.toString(), child: child)
          : child;
  // 对齐原型 polish.css:191-247：手机/平板沉浸阅读器走横向推入（400ms/300ms），不走居中淡缩。
  if (readerMode && !isDesktop) {
    return _mobileSecondaryTransitionPage(
      context,
      state.pageKey,
      wrapped,
      kind: _MobileRouteTransitionKind.push,
    );
  }
  final isDesktopPhotoViewer = isDesktop && photoTransitionId != null;
  final effectiveOpen =
      isDesktopPhotoViewer
          ? DesktopMotion.photoViewerOpen
          : readerMode
          ? DesktopMotion.readerEnter
          : videoMode
          ? (isDesktop
              ? DesktopMotion.videoEnter
              : MotionToken.mobileVideoEnter)
          : duration;
  final effectiveClose =
      isDesktopPhotoViewer
          ? DesktopMotion.photoViewerClose
          : readerMode
          ? DesktopMotion.readerExit
          : videoMode
          ? (isDesktop ? DesktopMotion.readerExit : MotionToken.mobileVideoExit)
          : (reverseDuration ?? duration);
  final photoTransitionRequest =
      !isDesktop && photoTransitionId != null
          ? PhotoTransitionRegistry.requestFor(photoTransitionId)
          : null;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // 照片查看器按样例 .viewer 全窗浮层叠加在照片墙之上，避免关闭首帧把
    // 下层 DesktopShell 与照片墙从 offstage 重新整树光栅化导致卡顿。
    opaque: !isDesktopPhotoViewer && photoTransitionRequest == null,
    transitionDuration:
        photoTransitionRequest == null
            ? (photoTransitionId != null && !isDesktop
                ? MotionToken.photoViewerEnter
                : effectiveOpen)
            : MotionToken.photoViewerEnter,
    reverseTransitionDuration:
        photoTransitionRequest == null
            ? (photoTransitionId != null && !isDesktop
                ? MotionToken.photoViewerExit
                : effectiveClose)
            : MotionToken.photoViewerExit,
    child: wrapped,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      if (isDesktop && photoTransitionId != null) {
        return DesktopPhotoViewerTransition(
          initialPhotoId: photoTransitionId,
          animation: animation,
          child: child,
        );
      }
      if (photoTransitionRequest != null) {
        return PhotoViewerSharedTransition(
          animation: animation,
          request: photoTransitionRequest,
          child: child,
        );
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: DesktopMotion.ease,
        reverseCurve:
            (readerMode || videoMode)
                ? DesktopMotion.easeOutExit.flipped
                : DesktopMotion.ease.flipped,
      );
      if (videoMode && isDesktop) {
        // 对齐原型 desktop/motion.css:118-119：桌面视频 500ms scale(1.02→1) 入场，300ms 纯淡出。
        final entering = animation.status != AnimationStatus.reverse;
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child:
              entering
                  ? ScaleTransition(
                    scale: Tween<double>(begin: 1.02, end: 1.0).animate(curved),
                    child: child,
                  )
                  : child,
        );
      }
      if (readerMode && isDesktop) {
        // 对齐原型 desktop/motion.css:123-126 `bv-in / bv-out`：
        // 500ms 入 / 300ms 出，opacity + translateY(2.5%) + scale(0.985→1)。
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      }
      if (pureFade) {
        return FadeTransition(
          opacity: curved,
          alwaysIncludeSemantics: true,
          child: child,
        );
      }
      return FadeTransition(
        opacity: curved,
        alwaysIncludeSemantics: true,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: photoTransitionId != null && !isDesktop ? 0.92 : 0.985,
            end: 1.0,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 全局查看器（Video / Reader / Comic / PhotoViewer）的柔和缩放/淡入淡出路由。
GoRoute _desktopViewerRoute(
  String path,
  Widget Function(GoRouterState state) builder, {
  required Duration duration,
  Duration? reverseDuration,
  bool pureFade = false,
  bool readerMode = false,
  bool videoMode = false,
  GlobalKey<NavigatorState>? parentNavigatorKey,
  String Function(GoRouterState state)? photoTransitionIdBuilder,
}) {
  return GoRoute(
    path: path,
    parentNavigatorKey: parentNavigatorKey,
    pageBuilder:
        (context, state) => _immersiveTransitionPage(
          context,
          state,
          routeSurface(path, builder(state)),
          duration: duration,
          reverseDuration: reverseDuration,
          pureFade: pureFade,
          readerMode: readerMode,
          videoMode: videoMode,
          photoTransitionId: photoTransitionIdBuilder?.call(state),
        ),
  );
}

/// 桌面工作区页面统一跨路由交错过渡（严格对齐原型 `motion.css:107-115` View Transitions）：
///
/// 旧页在 `0..300ms` 按 `--motion-ease-out`（`cubic-bezier(.4,0,.6,1)`）淡出并上移
/// `-6px`、微缩 `0.992`；新页延迟 `120ms`（`calc(.3s * .4)`）后在 `120..420ms`
/// 按 `--motion-ease`（`cubic-bezier(.22,.8,.24,1)`）淡入并由 `+14px / 0.992` 落位。
/// `opaque: false` 避免压出黑底闪屏，退场期间屏蔽指针与语义保持 Windows `ui::AXTree` 稳定。
Page<void> _desktopWorkspaceTransitionPage(
  BuildContext context,
  LocalKey key,
  Widget child,
) {
  const double outEnd = 300 / 420;
  const double inStart = 120 / 420;
  return CustomTransitionPage<void>(
    key: key,
    opaque: false,
    transitionDuration: DesktopMotion.routeTransitionTotal,
    reverseTransitionDuration: DesktopMotion.routeTransitionTotal,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final primaryEnter = CurvedAnimation(
        parent: animation,
        curve: const Interval(inStart, 1.0, curve: DesktopMotion.ease),
        reverseCurve: Interval(
          inStart,
          1.0,
          curve: DesktopMotion.easeOutExit.flipped,
        ),
      );
      final secondaryExit = CurvedAnimation(
        parent: secondaryAnimation,
        curve: const Interval(0.0, outEnd, curve: DesktopMotion.easeOutExit),
        reverseCurve: Interval(0.0, outEnd, curve: DesktopMotion.ease.flipped),
      );

      return AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          animation,
          secondaryAnimation,
        ]),
        builder: (context, inner) {
          final isPrimaryExiting = animation.status == AnimationStatus.reverse;
          final isSecondaryActive = secondaryAnimation.value > 0.001;
          final isSecondaryExiting =
              isSecondaryActive &&
              secondaryAnimation.status != AnimationStatus.reverse;
          final isExiting = isPrimaryExiting || isSecondaryExiting;

          final pVal = primaryEnter.value.clamp(0.0, 1.0);
          final sVal = secondaryExit.value.clamp(0.0, 1.0);
          final opacity = (pVal * (1.0 - sVal)).clamp(0.0, 1.0);

          // 区分主进/主退与次退/次返：进场自 +14px 落位，退场向 -6px 退让。
          final primaryDy =
              isPrimaryExiting ? -6.0 * (1.0 - pVal) : 14.0 * (1.0 - pVal);
          final secondaryDy =
              secondaryAnimation.status == AnimationStatus.reverse
                  ? 14.0 * sVal
                  : -6.0 * sVal;
          final dy = primaryDy + secondaryDy;

          final primaryScale = 0.992 + 0.008 * pVal;
          final secondaryScale = 1.0 - 0.008 * sVal;
          final scale = primaryScale * secondaryScale;

          return IgnorePointer(
            ignoring: isExiting,
            child: ExcludeSemantics(
              excluding: isExiting,
              child: Opacity(
                opacity: opacity,
                alwaysIncludeSemantics: true,
                child: Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topCenter,
                    child: inner,
                  ),
                ),
              ),
            ),
          );
        },
        child: RepaintBoundary(child: child),
      );
    },
  );
}

/// 桌面端工作区顶层分支切换过渡容器（样例 `quiet.css:39-40` `.route`）。
///
/// 切换侧边栏主模块时，旧分支在 260ms 内平滑淡出（同时屏蔽指针与语义避免
/// Windows AXTree 断链），新分支同步淡入并轻柔上浮 10px，其余分支保持
/// Offstage + TickerMode(false) + ExcludeSemantics 零开销休眠。
class _DesktopBranchTransitionContainer extends StatefulWidget {
  const _DesktopBranchTransitionContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<_DesktopBranchTransitionContainer> createState() =>
      _DesktopBranchTransitionContainerState();
}

class _DesktopBranchTransitionContainerState
    extends State<_DesktopBranchTransitionContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.routeTransitionTotal,
    value: 1,
  )..addStatusListener(_onStatusChanged);
  int? _exitingIndex;
  late final List<int> _branchEpochs = List<int>.filled(
    widget.children.length,
    0,
    growable: true,
  );

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && _exitingIndex != null) {
      setState(() => _exitingIndex = null);
    }
  }

  void _ensureEpochsLength() {
    while (_branchEpochs.length < widget.children.length) {
      _branchEpochs.add(0);
    }
  }

  @override
  void didUpdateWidget(covariant _DesktopBranchTransitionContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureEpochsLength();
    if (oldWidget.currentIndex == widget.currentIndex) {
      return;
    }
    // 不再在分支切换时递增 `_branchEpochs`：已常驻挂载的页面无需重置为
    // opacity 0 重播长达 ~1s 的区块级联入场，由当前容器的交叉淡入淡出直接承接。
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _exitingIndex = null;
      _controller.value = 1;
      return;
    }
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
    _ensureEpochsLength();
    final current = widget.currentIndex;
    final exiting = _exitingIndex;
    return Semantics(
      explicitChildNodes: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          const double outEnd = 300 / 420;
          const double inStart = 120 / 420;
          final raw = _controller.value.clamp(0.0, 1.0);
          final enterRaw = ((raw - inStart) / (1.0 - inStart)).clamp(0.0, 1.0);
          final exitRaw = (raw / outEnd).clamp(0.0, 1.0);
          final enterT = DesktopMotion.ease.transform(enterRaw).clamp(0.0, 1.0);
          final exitProgress = DesktopMotion.easeOutExit
              .transform(exitRaw)
              .clamp(0.0, 1.0);
          final exitT = 1.0 - exitProgress;
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                _DesktopBranchSlot(
                  key: ValueKey<int>(index),
                  isCurrent: index == current,
                  isExiting: index == exiting && index != current,
                  opacity:
                      index == current
                          ? enterT
                          : (index == exiting ? exitT : 0.0),
                  dy:
                      index == current
                          ? (1.0 - enterT) * 14.0
                          : (index == exiting ? -exitProgress * 6.0 : 0.0),
                  scale:
                      index == current
                          ? 0.992 + 0.008 * enterT
                          : (index == exiting
                              ? 1.0 - 0.008 * exitProgress
                              : 1.0),
                  epoch: _branchEpochs[index],
                  child: widget.children[index],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 顶层分支槽位：统一使用恒定树深（`IgnorePointer -> ExcludeSemantics ->
/// Offstage -> TickerMode -> Opacity -> Transform -> RepaintBoundary`），
/// 切页退场或休眠时绝不重排父节点或重挂载 StatefulShellBranch Navigator，
/// 从根源消除 Windows `ui::AXTree` 节点父子断链报错。
class _DesktopBranchSlot extends StatelessWidget {
  const _DesktopBranchSlot({
    required this.isCurrent,
    required this.isExiting,
    required this.opacity,
    required this.dy,
    required this.scale,
    required this.epoch,
    required this.child,
    super.key,
  });

  final bool isCurrent;
  final bool isExiting;
  final double opacity;
  final double dy;
  final double scale;
  final int epoch;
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
                offset: Offset(0, dy),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.topCenter,
                  child: RepaintBoundary(
                    child: DesktopRouteEpochScope(epoch: epoch, child: child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 桌面端二级详情页与管理后台页面构造。
///
/// 工作区（`DesktopShellMode.chrome`）内的常规与二级路由统一交由外层单一
/// `_RouteEnter` 承载 GPU 合成层过渡，此处直接返回 `NoTransitionPage` 消除
/// 双重入场动画打架；移动端保持平台默认 `MaterialPage`。
Page<void> _desktopRoutePage(
  BuildContext context,
  GoRouterState state,
  Widget child, {
  LocalKey? pageKey,
  _MobileRouteTransitionKind mobileKind = _MobileRouteTransitionKind.push,
}) {
  final key = pageKey ?? state.pageKey;
  if (!_isDesktopRouteContext(context)) {
    return _mobileSecondaryTransitionPage(
      context,
      key,
      child,
      kind: mobileKind,
    );
  }
  if (desktopShellModeForPath(state.uri.path) == DesktopShellMode.chrome) {
    return _desktopWorkspaceTransitionPage(context, key, child);
  }
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: DesktopMotion.routeExit,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: DesktopMotion.ease,
        reverseCurve: DesktopMotion.easeOutExit.flipped,
      );
      return FadeTransition(
        opacity: curved,
        alwaysIncludeSemantics: true,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.992, end: 1.0).animate(curved),
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      );
    },
  );
}
