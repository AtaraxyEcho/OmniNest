part of 'desktop_shell.dart';

/// 桌面端根 `Navigator` 沉浸式全窗路由覆盖壳层。
///
/// 用于 `parentNavigatorKey: rootNavigatorKey` 的沉浸路由页面：补齐无边框窗口
/// 顶部拖拽条、`DesktopToasts()` 与 `DesktopShellScope(hosted: false)`；
/// 无桌面壳宿主（移动端或未登录过渡态）时直接透传 `child`。
class DesktopImmersiveOverlay extends ConsumerWidget {
  const DesktopImmersiveOverlay({
    required this.path,
    required this.child,
    super.key,
  });

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasDesktopHost =
        context.dependOnInheritedWidgetOfExactType<DesktopRouterScope>() !=
            null &&
        Theme.of(context).extension<DesktopSkin>() != null;
    if (!hasDesktopHost) {
      return child;
    }
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    final backdropConfigured = ref.watch(
      appBackdropControllerProvider.select(
        (async) => async.asData?.value.hasActiveBackdrop ?? false,
      ),
    );
    final backdropScope = ref.watch(desktopBackdropScopeProvider);
    final backdropActive =
        backdropConfigured &&
        desktopBackdropAppliesToRoute(backdropScope, routePath);
    return DesktopShellScope(
      hosted: false,
      backdropActive: backdropActive,
      child: _DesktopImmersiveCanvas(path: path, child: child),
    );
  }
}

/// 沉浸路由前景覆盖层（与常规工作区共享底层 `_AmbientLayer` 与 `DesktopBackdropLayer`）。
class _DesktopImmersiveCanvas extends ConsumerWidget {
  const _DesktopImmersiveCanvas({required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFullscreen = ref.watch(
      windowChromeControllerProvider.select((state) => state.isFullscreen),
    );
    final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (isDesktopPlatform && !isFullscreen)
          Positioned(
            top: 0,
            left: isMacOS ? 80 : 0,
            right: isMacOS ? 0 : 148,
            height: 14,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart:
                  (_) =>
                      ref
                          .read(windowChromeControllerProvider.notifier)
                          .startDragging(),
              child: const SizedBox.expand(),
            ),
          ),
        const DesktopToasts(),
      ],
    );
  }
}

/// Quiet Space 双光池环境层（样例 `Shell.tsx:22-35` + `quiet.css:15-17, 184, 187-188`）：
/// 仅在右上角投射随当前空间平滑变色的主光池，并在左下角投射暖色平衡光池；
/// 个人照片与重型模糊底图永不进入环境光层，稳态零重绘且保持克制中性画布。
class _AmbientLayer extends ConsumerWidget {
  const _AmbientLayer({required this.path, super.key});

  final String path;

  Color _resolvePoolColor(WidgetRef ref) {
    final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
    if (routePath == '/' || routePath == '/portal') {
      return DesktopPalette.quietLightHome;
    }
    if (routePath.startsWith('/video')) {
      return DesktopPalette.quietLightMovies;
    }
    if (routePath.startsWith('/music')) {
      final trackHue = ref.watch(
        musicCenterControllerProvider.select(
          (snapshot) => snapshot.asData?.value.currentItem?.track.hue,
        ),
      );
      if (trackHue != null) {
        return desktopTrackHue(trackHue, DesktopPalette.quietLightHome);
      }
      return DesktopPalette.quietLightHome;
    }
    if (routePath.startsWith('/photos')) {
      return DesktopPalette.quietLightPhotos;
    }
    if (routePath.startsWith('/reader')) {
      return DesktopPalette.quietLightReader;
    }
    return DesktopPalette.quietLightNeutral;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final poolColor = _resolvePoolColor(ref);
    final primaryAlpha = skin.isDark ? 0.17 : 0.22;
    final counterAlpha = skin.isDark ? 0.07 : 0.16;

    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          key: const ValueKey('quiet-ambient'),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: poolColor),
            duration: DesktopMotion.of(context, DesktopMotion.quietLight),
            curve: Curves.ease,
            builder: (context, animatedColor, _) {
              final resolved = animatedColor ?? poolColor;
              return Stack(
                fit: StackFit.expand,
                children: [
                  // 全屏绘制双光池，避免小矩形边界硬裁切产生浅色背景水平分层线。
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.72, -0.88),
                        radius: 1.05,
                        colors: [
                          resolved.withValues(alpha: primaryAlpha),
                          resolved.withValues(alpha: primaryAlpha * 0.35),
                          resolved.withValues(alpha: 0),
                        ],
                        stops: const [0.0, 0.42, 1.0],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.82, 0.92),
                        radius: 0.95,
                        colors: [
                          skin.warm.withValues(alpha: counterAlpha),
                          skin.warm.withValues(alpha: counterAlpha * 0.32),
                          skin.warm.withValues(alpha: 0),
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 页面入场（样例 `quiet.css:39-40` `.route`）：淡入 + 轻微 6px 上浮。
/// 顶层 6 个工作区主分支之间切换由 `_DesktopBranchTransitionContainer` 同步承载
/// 退场淡出 + 入场上升，此处避免重复叠动画；其余路由（管理台/设置/二级详情页）
/// 统一由本组件承载平滑入场。
class _RouteEnter extends StatefulWidget {
  const _RouteEnter({
    required this.path,
    required this.child,
    this.suppressEnter = false,
  });

  final String path;
  final Widget child;
  final bool suppressEnter;

  @override
  State<_RouteEnter> createState() => _RouteEnterState();
}

class _RouteEnterState extends State<_RouteEnter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.routeFade,
    value: 1,
  );
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _controller,
    curve: DesktopMotion.ease,
  );
  int _routeEpoch = 0;

  static int? _indexedBranchOf(String location) {
    final p = Uri.tryParse(location)?.path ?? location.split('?').first;
    if (p == '/' || p == '/portal') return 0;
    if (p == '/movies' || p.startsWith('/movies/')) return 1;
    if (p == '/photos' || p.startsWith('/photos/')) return 2;
    if (p == '/music' || p.startsWith('/music/')) return 3;
    if (p == '/reader' || p.startsWith('/reader/')) return 4;
    if (p == '/files' || p.startsWith('/files/')) return 5;
    return null;
  }

  @override
  void didUpdateWidget(_RouteEnter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path == widget.path) {
      return;
    }
    final oldBranch = _indexedBranchOf(oldWidget.path);
    final newBranch = _indexedBranchOf(widget.path);
    final switchedBetweenBranches =
        oldBranch != null && newBranch != null && oldBranch != newBranch;
    if (!switchedBetweenBranches) {
      _routeEpoch++;
    }
    if (widget.suppressEnter ||
        switchedBetweenBranches ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _controller.value = 1;
      return;
    }
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DesktopRouteContainer(
      path: widget.path,
      child: DesktopRouteEpochScope(
        epoch: _routeEpoch,
        child: AnimatedBuilder(
          animation: _curved,
          child: RepaintBoundary(child: widget.child),
          builder: (context, child) {
            final t = _curved.value.clamp(0.0, 1.0);
            return Opacity(
              opacity: t,
              alwaysIncludeSemantics: true,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 5.0),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 只上桌面设计语言、不上工作区 chrome 的作用域。
///
/// 登录 / 首启 / 公开分享页自带构图，但必须与已登录界面同一套色板与
/// 字体，否则登出瞬间会看到两种产品。未认证时壳层不构造，由它接管材质。
