import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/backdrop_scrim_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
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

/// 平板 v2 玻璃内页“关窗”兜底环境壁纸：当用户将自定义壁纸作用域设为
/// `homeOnly` / `homeMusic` 时，其余内页不再退回纯黑/纯白平底，而是沿用
/// 随包静物摄影做 22px/34px 柔和模糊透景，保持原型透景亮玻璃与双层墨色体系。
final AppBackdropAsset _tabletBundledAmbientAsset = AppBackdropAsset(
  id: bundledDefaultWallpaperId,
  path: bundledDefaultWallpaperAssetPath,
  title: 'OmniNest',
  mediaType: AppBackdropMediaType.image,
  sourceType: AppBackdropSourceType.bundled,
  fileSize: 0,
  modifiedAt: DateTime.fromMillisecondsSinceEpoch(0),
  createdAt: DateTime.fromMillisecondsSinceEpoch(0),
  updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
);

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
    // 环境模式仅在移动壳层下折算为壁纸强度；桌面端保持原有可读性语义，
    // 避免这次移动端空间重构改变桌面视觉基线。
    final mobileShell = shouldUseResponsiveMobileShell(
      mobilePlatform: isMobilePlatform,
      width: MediaQuery.sizeOf(context).width,
    );
    final isTabletViewport =
        mobileShell &&
        ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context));
    // 环境层的底、壁纸强度与遮罩必须和内容极性及材质同源：实底模式切纯中性画布。
    final solidSurface = mobileShell && LowPerfScope.isSolidSurface(context);
    final tabletImmersive =
        policy.environmentMode == AppEnvironmentMode.immersive;
    final tabletGlassInnerAmbientFallback =
        isTabletViewport &&
        !solidSurface &&
        !tabletImmersive &&
        policy.visible &&
        backdropState.hasActiveBackdrop &&
        !inScope;
    final effectiveAsset =
        tabletGlassInnerAmbientFallback ? _tabletBundledAmbientAsset : asset;
    final isCustomBackdrop =
        !tabletGlassInnerAmbientFallback &&
        effectiveAsset != null &&
        !effectiveAsset.isBundled;
    final enabled =
        policy.visible &&
        backdropState.hasActiveBackdrop &&
        (inScope || tabletGlassInnerAmbientFallback);
    final motionAllowed =
        enabled &&
        policy.motionAllowed &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    final effectivePolicy = AppBackdropPolicy(
      scene: policy.scene,
      visible: policy.visible && (inScope || tabletGlassInnerAmbientFallback),
      playbackMode: policy.playbackMode,
      readabilityMode: policy.readabilityMode,
      motionAllowed: motionAllowed,
      environmentMode: policy.environmentMode,
    );
    final envPalette =
        mobileShell
            ? mobileEnvPaletteFor(Theme.of(context), solidSurface: solidSurface)
            : null;
    final lightPolarity = envPalette?.brightness == Brightness.light;
    final presentation =
        mobileShell
            ? AppEnvironmentPresentation.of(policy.environmentMode)
            : null;
    final rawTone =
        tabletGlassInnerAmbientFallback
            ? BackdropVisualTone.darkDefault
            : (enabled && mobileShell
                ? (ref.watch(appBackdropToneProvider).asData?.value ??
                    BackdropVisualTone.darkDefault)
                : BackdropVisualTone.darkDefault);
    // 平板 v2（Home 开窗 / 内页关窗 + Light Glass 零白雾，对齐 tablet-v2.css:253-267）：
    // - 仅在 Solid 且未开启自定义壁纸（:not(.has-backdrop)）时隐藏全屏环境层并由 Home 左栏以 r=20 摄影窗承载内置壁纸；
    // - 开启自定义动态/图片壁纸时，无论 Glass 或 Solid 均全屏裸显自定义壁纸，并由 rawTone 驱动开放画布自适应墨色。
    final tabletSolidHideBundled =
        isTabletViewport && solidSurface && !isCustomBackdrop;
    final tone =
        isTabletViewport && lightPolarity && (!solidSurface || isCustomBackdrop)
            ? rawTone
            : (lightPolarity &&
                    policy.environmentMode != AppEnvironmentMode.immersive
                ? BackdropVisualTone.lightDefault
                : rawTone);
    final double surfaceOpacity;
    if (!enabled || tabletSolidHideBundled) {
      surfaceOpacity = 0.0;
    } else if (isTabletViewport) {
      surfaceOpacity = 1.0;
    } else {
      surfaceOpacity = presentation?.opacityFor(light: lightPolarity) ?? 1.0;
    }
    final double effectiveBlurSigma;
    if (isTabletViewport && !isCustomBackdrop) {
      effectiveBlurSigma =
          tabletImmersive ? 0.0 : (lightPolarity ? 22.0 : 34.0);
    } else if (isTabletViewport && isCustomBackdrop) {
      effectiveBlurSigma = 0.0;
    } else {
      effectiveBlurSigma =
          presentation?.blurSigmaFor(light: lightPolarity) ?? 0.0;
    }
    final transitionDuration = MotionToken.reduced(
      context,
      MotionToken.pageSwitch,
    );
    // 条件子项必须携带稳定 Key：无 Key 时 Stack 按位置匹配，可见性翻转会
    // 让路由内容被错误复用到兄弟元素之下并整树重挂（Router 期间 setState 断言）。
    Widget surface = AppBackdropSurface(
      asset: effectiveAsset,
      settings: backdropState.settings,
      policy: effectivePolicy,
      environmentBlurSigma: effectiveBlurSigma,
      active:
          enabled &&
          !tabletSolidHideBundled &&
          policy.playbackMode == AppBackdropPlaybackMode.continuous,
      // 暗化滑块统一使用纯黑压暗，避免浅色模式越调越叠一层发灰白雾。
      darkDimOnly: true,
    );
    if (isTabletViewport && !isCustomBackdrop && !solidSurface) {
      // 平板 v2 环境色温配方（tablet-v2.css:278-314）：Light Glass 内页提饱和透景，Dark Glass 内页降饱和沉静；
      // 模糊内页额外放大 1.08 倍防止高斯模糊边缘出现暗边晕影。
      if (!tabletImmersive) {
        surface = Transform.scale(scale: 1.08, child: surface);
      }
      if (lightPolarity) {
        surface = ColorFiltered(
          colorFilter: ColorFilter.matrix(
            _photoColorMatrix(
              saturate: tabletImmersive ? 1.06 : 1.26,
              brightness: tabletImmersive ? 1.03 : 1.05,
            ),
          ),
          child: surface,
        );
      } else if (!tabletImmersive) {
        surface = ColorFiltered(
          colorFilter: ColorFilter.matrix(_photoColorMatrix(saturate: 0.82)),
          child: surface,
        );
      }
    } else if (!isTabletViewport &&
        presentation != null &&
        lightPolarity &&
        presentation.hasLightPhotoFilter) {
      surface = ColorFiltered(
        colorFilter: ColorFilter.matrix(_lightPhotoMatrix(presentation)),
        child: surface,
      );
    } else if (!isTabletViewport &&
        presentation != null &&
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
        if (enabled &&
            presentation != null &&
            !tabletSolidHideBundled &&
            !(isTabletViewport && isCustomBackdrop))
          _EnvironmentModeScrim(
            key: const ValueKey<String>('omninest.backdrop.environment-scrim'),
            mode: policy.environmentMode,
            palette: envPalette,
            tone: tone,
            tabletV2: isTabletViewport,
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
              active: enabled && mobileShell && !tabletSolidHideBundled,
              tone: tone,
              isCustomBackdrop: enabled && isCustomBackdrop,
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
    this.tabletV2 = false,
    super.key,
  });

  final AppEnvironmentMode mode;

  /// 壳层解析出的环境极性；浅态按壁纸明暗采样决定走轻白纱或极轻暗边，暗态按壁纸明暗自适应护底。
  final MobileEnvPalette? palette;

  /// 壁纸缩略图一次性明暗采样结果。
  final BackdropVisualTone tone;

  /// 平板 Visual System v2 零白雾透景策略（tablet-v2.css:269-319）。
  final bool tabletV2;

  @override
  Widget build(BuildContext context) {
    final env = palette;
    if (tabletV2 && env != null) {
      final isHome = mode == AppEnvironmentMode.immersive;
      if (env.brightness == Brightness.light) {
        // Light Glass 零奶白遮罩：Home 仅底部轻暗锚定，内页仅微弱景深压暗让亮玻璃发光。
        return IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient:
                  isHome
                      ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.56, 1.0],
                        colors: [
                          TabletV2Tokens.lightHomeScrimTop,
                          TabletV2Tokens.lightHomeScrimMid,
                          TabletV2Tokens.lightHomeScrimBottom,
                        ],
                      )
                      : const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          TabletV2Tokens.lightInnerScrimTop,
                          TabletV2Tokens.lightInnerScrimBottom,
                        ],
                      ),
            ),
          ),
        );
      }
      // Dark Glass：Home 0.12->0.48->0.86，内页 0.54->0.82。
      return IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient:
                isHome
                    ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.66, 1.0],
                      colors: [
                        TabletV2Tokens.darkHomeScrimTop,
                        TabletV2Tokens.darkHomeScrimMid,
                        TabletV2Tokens.darkHomeScrimBottom,
                      ],
                    )
                    : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        TabletV2Tokens.darkInnerScrimTop,
                        TabletV2Tokens.darkInnerScrimBottom,
                      ],
                    ),
          ),
        ),
      );
    }
    if (env != null && env.brightness == Brightness.light) {
      // 浅色沉浸档（首页）随壁纸明暗自适应：暗壁纸叠轻暗护底保白字可读，亮壁纸叠轻纸洗层；
      // 媒体/阅读/文件三档统一叠加逐级增强的 `#F4F5F1` 纸色洗层，兑现浅色安静工作面。
      if (mode != AppEnvironmentMode.immersive || !tone.isTopDark) {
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
                darkEdge.withValues(alpha: 0.22),
                darkEdge.withValues(alpha: 0.10),
                darkEdge.withValues(alpha: 0.36),
              ],
              stops: const <double>[0.0, 0.45, 1.0],
            ),
          ),
        ),
      );
    }
    // 深色模式按四档环境强度（对齐 `index.css:29-38`）压暗；高光壁纸在沉浸档适度补强。
    final shade = env?.stage ?? Colors.black;
    final (topAlpha, midAlpha, bottomAlpha) = switch (mode) {
      AppEnvironmentMode.immersive =>
        tone.isOverallBright ? (0.34, 0.36, 0.88) : (0.08, 0.32, 0.88),
      AppEnvironmentMode.ambient => (0.28, 0.56, 0.89),
      AppEnvironmentMode.focus => (0.74, 0.78, 0.84),
      AppEnvironmentMode.utility => (0.86, 0.91, 0.94),
    };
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

/// 浅态纸色洗层：按环境模式逐级柔化壁纸并过渡至 `#F4F5F1` 纸面画布。
class _LightEnvironmentWash extends StatelessWidget {
  const _LightEnvironmentWash({required this.mode});

  final AppEnvironmentMode mode;

  @override
  Widget build(BuildContext context) {
    const paper = BackdropStageColors.lightPaperWash;
    final (top, mid, bottom) = switch (mode) {
      AppEnvironmentMode.immersive => (0.25, 0.45, 0.70),
      AppEnvironmentMode.ambient => (0.58, 0.68, 0.80),
      AppEnvironmentMode.focus => (0.76, 0.82, 0.88),
      AppEnvironmentMode.utility => (0.86, 0.91, 0.95),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            paper.withValues(alpha: top),
            paper.withValues(alpha: mid),
            paper.withValues(alpha: bottom),
          ],
          stops: const <double>[0.0, 0.45, 1.0],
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
  // Flutter ColorFilter.matrix 的平移列采用 0–255 像素值刻度，必须乘以 255.0 对齐 CSS contrast 偏移。
  final offset = brightness * 0.5 * (1 - contrast) * 255.0;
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
