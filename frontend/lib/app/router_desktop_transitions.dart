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
        return NoTransitionPage<void>(key: state.pageKey, child: child);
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
  String? photoTransitionId,
}) {
  final isDesktop = _isDesktopRouteContext(context);
  final wrapped =
      isDesktop
          ? DesktopImmersiveOverlay(path: state.uri.toString(), child: child)
          : child;
  final isDesktopPhotoViewer = isDesktop && photoTransitionId != null;
  final effectiveOpen =
      isDesktopPhotoViewer ? DesktopMotion.photoViewerOpen : duration;
  final effectiveClose =
      isDesktopPhotoViewer
          ? DesktopMotion.photoViewerClose
          : (reverseDuration ?? duration);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // 照片查看器按样例 .viewer 全窗浮层叠加在照片墙之上，避免关闭首帧把
    // 下层 DesktopShell 与照片墙从 offstage 重新整树光栅化导致卡顿。
    opaque: !isDesktopPhotoViewer,
    transitionDuration: effectiveOpen,
    reverseTransitionDuration: effectiveClose,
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
      final curved = CurvedAnimation(
        parent: animation,
        curve: DesktopMotion.ease,
        reverseCurve: DesktopMotion.ease,
      );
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
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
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
          photoTransitionId: photoTransitionIdBuilder?.call(state),
        ),
  );
}

/// 桌面端工作区顶层分支切换过渡容器（样例 `quiet.css:39-40` `.route`）。
///
/// 切换侧边栏主模块时，旧分支在 200ms 内平滑淡出（同时屏蔽指针与语义避免
/// Windows AXTree 断链），新分支同步淡入并轻柔上浮 6px，其余分支保持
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
    duration: DesktopMotion.routeFade,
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
    if (widget.currentIndex >= 0 && widget.currentIndex < _branchEpochs.length) {
      _branchEpochs[widget.currentIndex]++;
    }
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
          final raw = _controller.value.clamp(0.0, 1.0);
          final enterT = DesktopMotion.ease.transform(raw).clamp(0.0, 1.0);
          final exitT =
              1.0 - Curves.easeOut.transform((raw / 0.65).clamp(0.0, 1.0));
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var index = 0; index < widget.children.length; index++)
                if (index == exiting && index != current)
                  IgnorePointer(
                    ignoring: true,
                    child: ExcludeSemantics(
                      excluding: true,
                      child: Opacity(
                        opacity: exitT,
                        alwaysIncludeSemantics: true,
                        child: Transform.translate(
                          offset: Offset(0, -(1 - exitT) * 4.0),
                          child: RepaintBoundary(
                            child: DesktopRouteEpochScope(
                              epoch: _branchEpochs[index],
                              child: widget.children[index],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else if (index == current)
                  Opacity(
                    opacity: enterT,
                    alwaysIncludeSemantics: true,
                    child: Transform.translate(
                      offset: Offset(0, (1 - enterT) * 5.0),
                      child: RepaintBoundary(
                        child: DesktopRouteEpochScope(
                          epoch: _branchEpochs[index],
                          child: widget.children[index],
                        ),
                      ),
                    ),
                  )
                else
                  Offstage(
                    offstage: true,
                    child: TickerMode(
                      enabled: false,
                      child: ExcludeSemantics(
                        excluding: true,
                        child: DesktopRouteEpochScope(
                          epoch: _branchEpochs[index],
                          child: widget.children[index],
                        ),
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
