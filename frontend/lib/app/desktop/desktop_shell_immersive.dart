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
            right: 0,
            height: 12,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onPanStart:
                  (_) =>
                      ref
                          .read(windowChromeControllerProvider.notifier)
                          .startDragging(),
              onDoubleTap:
                  () =>
                      ref
                          .read(windowChromeControllerProvider.notifier)
                          .toggleMaximize(),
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
    // 跟随 AnimatedTheme 中的 skin.ambientOpacity (1.0 -> 0.55) 连续过渡深浅光池强度，
    // 避免主题切换跨越 t=0.5 时在 1 帧内突跳。
    final lightBlend = skin.lightProgress;
    final primaryAlpha = ui.lerpDouble(0.17, 0.22, lightBlend)!;
    final counterAlpha = ui.lerpDouble(0.07, 0.16, lightBlend)!;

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
              return CustomPaint(
                painter: _QuietAmbientPainter(
                  primaryColor: resolved,
                  primaryAlpha: primaryAlpha,
                  warmColor: skin.warm,
                  counterAlpha: counterAlpha,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 按样例 `quiet.css:15-17, 184, 187-188` 精确复现角部双椭圆光池：
/// - 在全窗画布上绘制，避免子矩形边界裁切出水平分层线；
/// - 使用 `farthest-corner` 椭圆衰减半径 (`66%` / `68%`) 与视口外中心偏移，
///   消除正圆过大引起的屏幕中央交叠及浅/深色背景圆环色带。
class _QuietAmbientPainter extends CustomPainter {
  const _QuietAmbientPainter({
    required this.primaryColor,
    required this.primaryAlpha,
    required this.warmColor,
    required this.counterAlpha,
  });

  final Color primaryColor;
  final double primaryAlpha;
  final Color warmColor;
  final double counterAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    // 右上主光池：`width: min(900px, 75vw); height: 640px; right: -120px; top: -260px`
    // CSS `radial-gradient(ellipse, ..., transparent 66%)` 归零半轴 = 半宽高 * sqrt(2) * 0.66。
    const primaryScale = math.sqrt2 * 0.66 * 0.5;
    final primaryBoxW = math.min(900.0, size.width * 0.75);
    const primaryBoxH = 640.0;
    _drawEllipticalPool(
      canvas,
      cx: size.width + 120.0 - primaryBoxW * 0.5,
      cy: -260.0 + primaryBoxH * 0.5,
      rx: primaryBoxW * primaryScale,
      ry: primaryBoxH * primaryScale,
      color: primaryColor,
      alpha: primaryAlpha,
    );

    // 左下暖平衡光池：`width: min(760px, 60vw); height: 560px; left: -200px; bottom: -280px`
    // CSS `radial-gradient(ellipse, var(--warm), transparent 68%)` 归零半轴 = 半宽高 * sqrt(2) * 0.68。
    const counterScale = math.sqrt2 * 0.68 * 0.5;
    final counterBoxW = math.min(760.0, size.width * 0.60);
    const counterBoxH = 560.0;
    _drawEllipticalPool(
      canvas,
      cx: -200.0 + counterBoxW * 0.5,
      cy: size.height + 280.0 - counterBoxH * 0.5,
      rx: counterBoxW * counterScale,
      ry: counterBoxH * counterScale,
      color: warmColor,
      alpha: counterAlpha,
    );
  }

  static void _drawEllipticalPool(
    Canvas canvas, {
    required double cx,
    required double cy,
    required double rx,
    required double ry,
    required Color color,
    required double alpha,
  }) {
    if (rx <= 1.0 || ry <= 1.0 || alpha <= 0.001) {
      return;
    }
    final colors = <Color>[
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha * 0.72),
      color.withValues(alpha: alpha * 0.42),
      color.withValues(alpha: alpha * 0.16),
      color.withValues(alpha: 0),
    ];
    const stops = <double>[0.0, 0.28, 0.56, 0.80, 1.0];
    final paint =
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            rx,
            colors,
            stops,
            TileMode.clamp,
          );
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1.0, ry / rx);
    canvas.drawCircle(Offset.zero, rx * 1.02, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _QuietAmbientPainter oldDelegate) {
    return primaryColor != oldDelegate.primaryColor ||
        (primaryAlpha - oldDelegate.primaryAlpha).abs() > 0.0005 ||
        warmColor != oldDelegate.warmColor ||
        (counterAlpha - oldDelegate.counterAlpha).abs() > 0.0005;
  }
}

/// 桌面工作区路由容器壳层。
///
/// 工作区各模块与详情页的交叉淡入淡出已统一由 `router.dart` 中的
/// `_desktopWorkspaceTransitionPage` 与 `_DesktopBranchTransitionContainer`
/// 在 `Navigator` 层同步驱动进场与退场，避免在此处再叠加一层 `Opacity(0→1)`
/// 把退场旧页和进场新页一起闪黑。
class _RouteEnter extends StatelessWidget {
  const _RouteEnter({
    required this.path,
    required this.child,
    this.suppressEnter = false,
  });

  final String path;
  final Widget child;
  final bool suppressEnter;

  @override
  Widget build(BuildContext context) {
    return DesktopRouteContainer(
      path: path,
      child: DesktopRouteEpochScope(
        epoch: 0,
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// 只上桌面设计语言、不上工作区 chrome 的作用域。
///
/// 登录 / 首启 / 公开分享页自带构图，但必须与已登录界面同一套色板与
/// 字体，否则登出瞬间会看到两种产品。未认证时壳层不构造，由它接管材质。
