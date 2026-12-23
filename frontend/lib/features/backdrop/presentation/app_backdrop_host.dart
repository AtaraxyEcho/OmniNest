import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/backdrop_scrim_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_scene_controller.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_tone_sampler.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop_policy.dart';
import 'package:omninest/features/backdrop/presentation/app_backdrop_surface.dart';

/// 判定当前场景是否在用户配置的壁纸作用域内。
///
/// - [DesktopBackdropScope.everywhere]：全站放行；
/// - [DesktopBackdropScope.homeMusic]：仅在门户（`/portal`）与音乐场景展示；
/// - [DesktopBackdropScope.homeOnly]：仅在门户首页（`/portal`）展示；
/// 其余路由平滑退场至纯色/画布背景。
bool _backdropAllowedByScope(
  DesktopBackdropScope scope,
  AppBackdropSceneState sceneState,
) {
  if (scope == DesktopBackdropScope.everywhere) {
    return true;
  }
  final scene = sceneState.policy.scene;
  if (scope == DesktopBackdropScope.homeOnly) {
    if (scene == AppBackdropScene.portal) {
      return true;
    }
    final owner = sceneState.owner;
    if (owner == null || owner.isEmpty) {
      return false;
    }
    final normalized =
        owner.startsWith('route:') ? owner.substring('route:'.length) : owner;
    return normalized == '/portal' || normalized.startsWith('/portal/');
  }
  if (scene == AppBackdropScene.portal ||
      scene == AppBackdropScene.musicDeck ||
      scene == AppBackdropScene.musicImmersive) {
    return true;
  }
  final owner = sceneState.owner;
  if (owner == null || owner.isEmpty) {
    return false;
  }
  final normalized =
      owner.startsWith('route:') ? owner.substring('route:'.length) : owner;
  return normalized == '/portal' ||
      normalized.startsWith('/portal/') ||
      normalized == '/music' ||
      normalized.startsWith('/music/');
}

/// 在路由内容下方承载唯一应用背景实例。
class AppBackdropHost extends ConsumerWidget {
  const AppBackdropHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backdropState =
        ref.watch(appBackdropControllerProvider).asData?.value ??
        const AppBackdropState();
    final sceneState = ref.watch(appBackdropSceneControllerProvider);
    final policy = sceneState.policy;
    final scope = ref.watch(desktopBackdropScopeProvider);
    final inScope = _backdropAllowedByScope(scope, sceneState);
    final asset = backdropState.selectedBackdrop;
    final enabled =
        policy.visible && inScope && backdropState.hasActiveBackdrop;
    final motionAllowed =
        enabled &&
        policy.motionAllowed &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    final effectivePolicy = AppBackdropPolicy(
      scene: policy.scene,
      visible: policy.visible && inScope,
      playbackMode: policy.playbackMode,
      readabilityMode: policy.readabilityMode,
      motionAllowed: motionAllowed,
      environmentMode: policy.environmentMode,
    );
    // 环境模式仅在移动壳层下折算为壁纸强度；桌面端保持原有可读性语义，
    // 避免这次移动端空间重构改变桌面视觉基线。
    final mobileShell = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    // 环境层的底、壁纸强度与遮罩必须和内容极性及材质同源：实底模式切纯中性画布。
    final solidSurface = mobileShell && LowPerfScope.isSolidSurface(context);
    final envPalette =
        mobileShell
            ? mobileEnvPaletteFor(Theme.of(context), solidSurface: solidSurface)
            : null;
    final lightPolarity = envPalette?.brightness == Brightness.light;
    final presentation =
        mobileShell
            ? AppEnvironmentPresentation.of(policy.environmentMode)
            : null;
    final tone =
        enabled && mobileShell
            ? (ref.watch(appBackdropToneProvider).asData?.value ??
                BackdropVisualTone.darkDefault)
            : BackdropVisualTone.darkDefault;
    final surfaceOpacity =
        enabled ? (presentation?.opacityFor(light: lightPolarity) ?? 1.0) : 0.0;
    final transitionDuration = MotionToken.reduced(
      context,
      MotionToken.pageSwitch,
    );
    // 条件子项必须携带稳定 Key：无 Key 时 Stack 按位置匹配，可见性翻转会
    // 让路由内容被错误复用到兄弟元素之下并整树重挂（Router 期间 setState 断言）。
    Widget surface = AppBackdropSurface(
      asset: asset,
      settings: backdropState.settings,
      policy: effectivePolicy,
      environmentBlurSigma:
          presentation?.blurSigmaFor(light: lightPolarity) ?? 0.0,
      active:
          enabled && policy.playbackMode == AppBackdropPlaybackMode.continuous,
      // 暗化滑块统一使用纯黑压暗，避免浅色模式越调越叠一层发灰白雾。
      darkDimOnly: true,
    );
    // 浅态摄影/媒体档对照片本身做 saturate/contrast/brightness；暗态工作/媒体/阅读档按档位降饱和度。
    if (presentation != null &&
        lightPolarity &&
        presentation.hasLightPhotoFilter) {
      surface = ColorFiltered(
        colorFilter: ColorFilter.matrix(_lightPhotoMatrix(presentation)),
        child: surface,
      );
    } else if (presentation != null &&
        !lightPolarity &&
        presentation.darkPhotoSaturate != null) {
      surface = ColorFiltered(
        colorFilter: ColorFilter.matrix(
          _photoColorMatrix(saturate: presentation.darkPhotoSaturate!),
        ),
        child: surface,
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        // 底层中性舞台画布始终保底挂载，避免 policy.visible 短暂为 false 时
        // 透明 Scaffold 露出纯黑帧缓冲。
        Positioned.fill(
          key: const ValueKey<String>('omninest.backdrop.default'),
          child: _DefaultAppBackdrop(
            palette: envPalette,
            solidSurface: solidSurface,
          ),
        ),
        Positioned.fill(
          key: const ValueKey<String>('omninest.backdrop.surface'),
          child: AnimatedOpacity(
            opacity: surfaceOpacity,
            duration: transitionDuration,
            curve: MotionToken.curve,
            alwaysIncludeSemantics: true,
            child: surface,
          ),
        ),
        // 移动壳层以环境模式遮罩替代桌面可读性渐变，避免两层遮罩叠加。
        if (enabled && presentation != null)
          _EnvironmentModeScrim(
            key: const ValueKey<String>('omninest.backdrop.environment-scrim'),
            mode: policy.environmentMode,
            palette: envPalette,
            tone: tone,
          ),
        if (enabled &&
            presentation == null &&
            policy.readabilityMode != AppBackdropReadabilityMode.none)
          _AppBackdropReadabilityLayer(
            key: const ValueKey<String>('omninest.backdrop.readability'),
            mode: policy.readabilityMode,
          ),
        Positioned.fill(
          key: const ValueKey<String>('omninest.backdrop.content'),
          child: BackdropVisualScope(
            data: BackdropVisualData(
              active: enabled && mobileShell,
              tone: tone,
            ),
            child: RepaintBoundary(child: child),
          ),
        ),
      ],
    );
  }
}

class _DefaultAppBackdrop extends StatelessWidget {
  const _DefaultAppBackdrop({this.palette, this.solidSurface = false});

  /// 壳层解析出的环境极性；null 表示桌面端，舞台底沿用主题容器色。
  final MobileEnvPalette? palette;
  final bool solidSurface;

  @override
  Widget build(BuildContext context) {
    final env = palette;
    // 舞台底必须跟内容极性同源：根主题是浅色而环境极性判成暗（壁纸采样为暗）时，
    // 取主题的容器色会把白字内容压在白底上。暗态的实底比 stage 提亮一档，
    // 避免玻璃卡片叠纯黑整体过暗；浅色玻璃无壁纸时按 glass.css:154-158 铺空气感径向画布。
    if (env != null) {
      if (!solidSurface && env.brightness == Brightness.light) {
        return Stack(
          fit: StackFit.expand,
          children: const [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0.0, 0.52, 1.0],
                  colors: <Color>[
                    MobileSurfaceTokens.lightAirTop,
                    MobileSurfaceTokens.lightAirMid,
                    MobileSurfaceTokens.lightAirBottom,
                  ],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.78),
                  radius: 1.05,
                  colors: <Color>[
                    MobileSurfaceTokens.lightAirGlow,
                    MobileSurfaceTokens.lightAirGlowTransparent,
                  ],
                ),
              ),
            ),
          ],
        );
      }
      return ColoredBox(color: env.stageSolid);
    }
    final scheme = Theme.of(context).colorScheme;
    final stage =
        scheme.brightness == Brightness.dark
            ? scheme.surfaceContainerLow
            : scheme.surface;
    return ColoredBox(color: stage);
  }
}

/// 环境模式遮罩：暗态按档位压暗，浅态按档位换面。
///
/// 两极性不是同一配方的深浅两档：样例第 4 层规定浅态只有沉浸档仍是摄影面
/// （墨色压暗渐变，照片满显），ambient/focus/utility 照片 `opacity: 0`、
/// 环境层平涂 `#e9eee7` 当真实画布。桌面端不注册极性，走暗态分支。
class _EnvironmentModeScrim extends StatelessWidget {
  const _EnvironmentModeScrim({
    required this.mode,
    this.palette,
    this.tone = BackdropVisualTone.darkDefault,
    super.key,
  });

  final AppEnvironmentMode mode;

  /// 壳层解析出的环境极性；浅态按壁纸明暗采样决定走轻白纱或极轻暗边，暗态按壁纸明暗自适应护底。
  final MobileEnvPalette? palette;

  /// 壁纸缩略图一次性明暗采样结果。
  final BackdropVisualTone tone;

  @override
  Widget build(BuildContext context) {
    final env = palette;
    if (env != null && env.brightness == Brightness.light) {
      // 浅色 + 亮顶壁纸（雪景/晴空/云雾山林）：仅叠极轻纸白边缘过渡（8%->4%->16%），不压白雾；
      // 浅色 + 暗顶壁纸（Reze/夜景/默认暗图）：走极轻暗边缘护底（18%->6%->22%），壁纸完整清透。
      if (!tone.isTopDark) {
        return IgnorePointer(child: _LightEnvironmentWash(mode: mode));
      }
      final darkEdge = MobileEnvPalette.dark.stage;
      return IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                darkEdge.withValues(alpha: 0.18),
                darkEdge.withValues(alpha: 0.06),
                darkEdge.withValues(alpha: 0.22),
              ],
              stops: const <double>[0.0, 0.45, 1.0],
            ),
          ),
        ),
      );
    }
    // 深色模式：常规/暗壁纸仅留极轻边缘护底（14%->6%->22%）；
    // 遇到纯白/雪景等高亮壁纸时温和补强压暗（34%->22%->38%），防止白字在亮图上丢失对比度。
    final shade = env?.stage ?? Colors.black;
    final topAlpha = tone.isOverallBright ? 0.34 : 0.14;
    final midAlpha = tone.isOverallBright ? 0.22 : 0.06;
    final bottomAlpha = tone.isOverallBright ? 0.38 : 0.22;
    final scrim = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            shade.withValues(alpha: topAlpha),
            shade.withValues(alpha: midAlpha),
            shade.withValues(alpha: bottomAlpha),
          ],
          stops: const <double>[0.0, 0.45, 1.0],
        ),
      ),
    );
    return IgnorePointer(child: scrim);
  }
}

/// 浅态极轻边缘护底：四空间统一保持壁纸完整清晰，仅在顶/底缘叠极淡纸色过渡。
class _LightEnvironmentWash extends StatelessWidget {
  const _LightEnvironmentWash({required this.mode});

  final AppEnvironmentMode mode;

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            BackdropStageColors.lightImmersiveStart,
            BackdropStageColors.lightImmersiveMid,
            BackdropStageColors.lightImmersiveEnd,
          ],
          stops: <double>[0.0, 0.45, 1.0],
        ),
      ),
    );
  }
}

/// 把 CSS `saturate(s) contrast(c) brightness(b)` 合成一个 5x4 颜色矩阵。
///
/// 三步都是逐通道仿射，合成后线性部分是 diag(b*c)·S(saturate)，
/// 偏移是 b*0.5*(1-c)：对比度绕 0.5 旋转，亮度直接乘。
List<double> _lightPhotoMatrix(AppEnvironmentPresentation presentation) {
  return _photoColorMatrix(
    saturate: presentation.lightPhotoSaturate ?? 1,
    contrast: presentation.lightPhotoContrast ?? 1,
    brightness: presentation.lightPhotoBrightness ?? 1,
  );
}

List<double> _photoColorMatrix({
  required double saturate,
  double contrast = 1,
  double brightness = 1,
}) {
  final gain = brightness * contrast;
  final offset = brightness * 0.5 * (1 - contrast);
  return <double>[
    gain * (0.213 + 0.787 * saturate),
    gain * (0.715 - 0.715 * saturate),
    gain * (0.072 - 0.072 * saturate),
    0,
    offset,
    gain * (0.213 - 0.213 * saturate),
    gain * (0.715 + 0.285 * saturate),
    gain * (0.072 - 0.072 * saturate),
    0,
    offset,
    gain * (0.213 - 0.213 * saturate),
    gain * (0.715 - 0.715 * saturate),
    gain * (0.072 + 0.928 * saturate),
    0,
    offset,
    0,
    0,
    0,
    1,
    0,
  ];
}

class _AppBackdropReadabilityLayer extends StatelessWidget {
  const _AppBackdropReadabilityLayer({required this.mode, super.key});

  final AppBackdropReadabilityMode mode;

  @override
  Widget build(BuildContext context) {
    final colors = switch (mode) {
      AppBackdropReadabilityMode.none => const <Color>[
        Colors.transparent,
        Colors.transparent,
        Colors.transparent,
      ],
      AppBackdropReadabilityMode.minimal => const <Color>[
        BackdropScrimColors.minimalTop,
        BackdropScrimColors.minimalMid,
        BackdropScrimColors.minimalBottom,
      ],
      AppBackdropReadabilityMode.content => const <Color>[
        BackdropScrimColors.contentTop,
        BackdropScrimColors.contentMid,
        BackdropScrimColors.contentBottom,
      ],
      AppBackdropReadabilityMode.work => const <Color>[
        BackdropScrimColors.workTop,
        BackdropScrimColors.workMid,
        BackdropScrimColors.workBottom,
      ],
      AppBackdropReadabilityMode.immersive => const <Color>[
        BackdropScrimColors.immersiveTop,
        BackdropScrimColors.immersiveMid,
        BackdropScrimColors.immersiveBottom,
      ],
    };
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
            stops: const <double>[0, 0.48, 1],
          ),
        ),
      ),
    );
  }
}
