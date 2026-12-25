import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

/// 内容空间页内随滚动滑走的页面标题（严格对齐原型 `polish.css:101-106 .page-scroll-head`）。
///
/// Library / Reader / Files 的空间标题与副标题不再钉死在顶部栏，
/// 而是作为滚动内容流的首块自然向上滑出，由顶部羽化遮罩柔化隐去。
class MobilePageScrollHead extends StatelessWidget {
  const MobilePageScrollHead({
    required this.title,
    required this.subtitle,
    this.padding = const EdgeInsets.only(top: 2, bottom: 14),
    super.key,
  });

  final String title;
  final String subtitle;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    final titleColor = backdropVisual.floatingInk(env, topZone: true);
    final subtitleColor = backdropVisual.floatingMutedInk(env, topZone: true);
    final shadows = backdropVisual.floatingShadows(env, topZone: true);
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTypography.headlineMedium,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1.12,
              color: titleColor,
              shadows: shadows,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTypography.pageScrollHeadSubtitle,
                color: subtitleColor,
                shadows: shadows,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 四大主空间内容滚动体的顶部羽化遮罩（严格对齐原型 `polish.css:88-91, 140-141, 212-214`）。
///
/// 仅对滚动内容应用 `BlendMode.dstIn` 线性渐隐，不遮挡、不模糊底层的原始环境壁纸，
/// 配合永久全透明的左上角 `MobileAmbientHeaderLeft` 与右上角悬浮操作钮。
class MobileContentTopFade extends StatelessWidget {
  const MobileContentTopFade({
    required this.child,
    this.isHome = false,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final bool isHome;
  final bool enabled;

  /// 计算原型 `--st-x = max(0px, env(safe-area-inset-top) - 20px)`。
  static double safeTopExtra(BuildContext context) {
    return math.max(0.0, MediaQuery.paddingOf(context).top - 20.0);
  }

  /// 计算四空间内容滚动体顶部预留内边距（对齐 `polish.css:86, 139, 210`）。
  static double scrollTopPadding(BuildContext context, {required bool isHome}) {
    final size = MediaQuery.sizeOf(context);
    final shortLandscape =
        size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        size.width > size.height;
    if (shortLandscape) {
      return 14.0;
    }
    final mediaTop = MediaQuery.paddingOf(context).top;
    final extraTopPad = math.max(0.0, 20.0 - mediaTop);
    final barHeight = MobileLayoutTokens.scaleHeight(context, 64.0);
    final barBottom = mediaTop + barHeight + extraTopPad;
    final isTablet =
        size.width >= ResponsiveBreakpoints.tabletRailStart &&
        size.height > ResponsiveBreakpoints.shortLandscapeMaxHeight;
    if (isTablet) {
      return barBottom + 16.0;
    }
    return isHome ? barBottom + 12.0 : barBottom + 6.0;
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return child;
    }
    final size = MediaQuery.sizeOf(context);
    final shortLandscape =
        size.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight &&
        size.width > size.height;
    if (shortLandscape) {
      return child;
    }
    final mediaTop = MediaQuery.paddingOf(context).top;
    final extraTopPad = math.max(0.0, 20.0 - mediaTop);
    final barHeight = MobileLayoutTokens.scaleHeight(context, 64.0);
    final barBottom = mediaTop + barHeight + extraTopPad;
    final isTablet =
        size.width >= ResponsiveBreakpoints.tabletRailStart &&
        size.height > ResponsiveBreakpoints.shortLandscapeMaxHeight;
    // 羽化起点严格落在无框顶栏（含 AmbientHeaderLeft）底缘之下，防止滚动标题渗入日期/天气字后。
    final fadeStartPx =
        isTablet
            ? barBottom - 2.0
            : (isHome ? barBottom - 4.0 : barBottom - 6.0);
    final fadeEndPx =
        isTablet
            ? barBottom + 36.0
            : (isHome ? barBottom + 34.0 : barBottom + 28.0);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final activeWallpaper = BackdropVisualScope.of(context).active;
    final env = context.env;
    // 悬浮底栏与迷你播放器位于滚动区下方：按 FLUTTER-GLASS.md v2 对内容底部
    // `bottomOverlay + 24` 区域应用 1.0 -> 0.35 渐隐遮罩，消除玻璃穿透导致的文字碰撞。
    final shellBottomOverlay = MobileShellScope.overlayInsetsOf(context).bottom;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final hasFloatingBottomChrome =
        !solidSurface && shellBottomOverlay > bottomSafe + 24.0;
    final bottomFadePx =
        hasFloatingBottomChrome ? shellBottomOverlay + 24.0 : 0.0;
    // 仅当无活动壁纸且无悬浮底栏玻璃渐隐、底层为纯色 env.stageSolid 时，
    // 才用顶部轻量渐变替代整屏 ShaderMask。
    final flatSolidStage =
        !activeWallpaper &&
        !hasFloatingBottomChrome &&
        (solidSurface || env.brightness == Brightness.dark);
    if (flatSolidStage) {
      // 与 MobileAppShell 无壁纸态的 Scaffold(backgroundColor: env.stage) 同色，
      // 避免深色模式下 env.stageSolid (#141A19) 压在 env.stage (#0B1110) 上形成顶部色带。
      final stage = env.stage;
      final startStop = (fadeStartPx / fadeEndPx).clamp(0.0, 0.90);
      return Stack(
        fit: StackFit.expand,
        children: [
          child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: fadeEndPx,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: <double>[0.0, startStop, 1.0],
                    colors: <Color>[stage, stage, stage.withValues(alpha: 0.0)],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final h = bounds.height;
        if (h <= 0) {
          return const LinearGradient(
            colors: <Color>[Colors.black, Colors.black],
          ).createShader(bounds);
        }
        final start = (fadeStartPx / h).clamp(0.0, 0.30);
        final end = (fadeEndPx / h).clamp(start + 0.01, 0.45);
        if (bottomFadePx <= 0) {
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const <Color>[
              Colors.transparent,
              Colors.transparent,
              Colors.black,
              Colors.black,
            ],
            stops: <double>[0.0, start, end, 1.0],
          ).createShader(bounds);
        }
        final bottomStart = (1.0 - bottomFadePx / h).clamp(end + 0.05, 0.92);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.transparent,
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.black.withValues(alpha: 0.35),
          ],
          stops: <double>[0.0, start, end, bottomStart, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
