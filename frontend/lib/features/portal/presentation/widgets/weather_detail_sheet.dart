import 'dart:math' show max, min;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:omninest/features/portal/presentation/widgets/weather_degraded_notice.dart';
import 'package:omninest/features/portal/presentation/widgets/weather_detail_forecast.dart';

/// 样例 `.weather-scene` 的固定带高。
const double _weatherSceneBandHeight = 250;

/// 面板最高占屏比。
///
/// 样例 `.weather-sheet` 写的是 `max-height: 91dvh`，实测本仓面板自然高度 821
/// 对样例 840（同 390 宽），比样例还紧一档——所以"展开过多"不是抄漏，而是 91dvh
/// 这个上限本身在手机上等于整屏。按最新指令压到 78dvh，抽屉上方留出
/// 约 186px 的壁纸与页面，保持"背景可见"这条原则。
/// 天气抽屉高度上限比例（对齐原型 `max-height: 91dvh`）。
const double _weatherSheetMaxHeightFactor = 0.91;

/// 天气详情底部面板（原型 WeatherDetail 逐值复刻）。
///
/// 结构：「{城市} · 本地天气」眉标 + 衬线天况标题 → 当前大字温度 →
/// 逐时横轨 → 2×2 指标格 → 三日预报 → 环境跟随尾注。7-9px 微型字号为
/// 样例签名密度，逐行登记 font_size_whitelist 豁免。
/// 面板不采样页面壁纸：样例用 `.weather-scene` 把同一张壁纸接进头部，
/// 但带外被 32% 墨遮罩压暗、带内被 82% 白玻璃提亮，纵向明度跨度大的
/// 壁纸会在面板圆角处留下实测 79-118 级的硬边（008 §十三），
/// 已定：抽屉按普通面板显示，不做壁纸联动。
/// 打开天气详情面板（样例 modal-layer 逐值复刻）。
///
/// 样例是全屏 fixed 层：blur(8px) 遮罩 + rgba(0,0,0,.45) 压暗淡入，
/// 面板从屏幕底部上滑锚定（覆盖顶栏/底栏）。宿主分支使用嵌套
/// Navigator，必须推入根 Navigator，否则遮罩只盖住分支视口、面板被
/// 压缩在底栏之上（内容顶部被裁）。
Future<void> showWeatherDetailSheet(
  BuildContext ownerContext, {
  required WeatherData weather,
}) {
  final ambience = MobileSheetAmbience.capture(ownerContext);
  final modalScrim = ownerContext.env.modalScrim;
  return Navigator.of(ownerContext, rootNavigator: true).push(
    _WeatherSheetRoute(
      weather: weather,
      ambience: ambience,
      modalScrim: modalScrim,
    ),
  );
}

/// 天气面板路由：遮罩淡入（.2s）+ 面板上滑（.3s），均可用系统返回关闭。
class _WeatherSheetRoute extends PopupRoute<void> {
  _WeatherSheetRoute({
    required this.weather,
    required this.ambience,
    required this.modalScrim,
  });

  final WeatherData weather;
  final MobileSheetAmbience ambience;
  final Color modalScrim;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => null;

  /// 保持下方页面存活：遮罩的 BackdropFilter 需要取到壳层环境像素。
  @override
  bool get opaque => false;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      MotionToken.resolveForPlatform(MotionToken.normal);

  @override
  Duration get reverseTransitionDuration =>
      MotionToken.resolveForPlatform(MotionToken.fast);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Animation<double> progress =
        disableAnimations
            ? const AlwaysStoppedAnimation<double>(1.0)
            : CurvedAnimation(
              parent: animation,
              curve: MotionToken.curve,
              reverseCurve: MotionToken.curveIn,
            );
    // 遮罩即关闭入口：点暗区、系统返回/侧滑、下拉甩动三条退路都在，
    // 头部不再放第四颗重复的关闭钮（2026-10-15 定）。
    final closeTooltip = MaterialLocalizations.of(context).closeButtonTooltip;
    // Material 提供正文默认样式：裸 PopupRoute 页面没有 Scaffold/Material 祖先时，
    // 文本会落到 MaterialApp 的兜底样式（黄色双下划线），抽屉内每个文字都带上它。
    return Material(
      type: MaterialType.transparency,
      child: ambience.wrap(
        MobileSheetSemantics(
          child: Stack(
            children: [
              // 遮罩：仅低性能模式下关闭模糊，其余模式（含实底）均做背景模糊 + 压暗遮罩。
              Positioned.fill(
                child: Semantics(
                  button: true,
                  label: closeTooltip,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    child: Builder(
                      builder: (scrimContext) {
                        final scrimBox = DecoratedBoxTransition(
                          decoration: DecorationTween(
                            begin: const BoxDecoration(
                              color: Colors.transparent,
                            ),
                            end: BoxDecoration(color: modalScrim),
                          ).animate(progress),
                          child: const SizedBox.expand(),
                        );
                        if (LowPerfScope.isLowPerf(scrimContext)) {
                          return scrimBox;
                        }
                        final sigma =
                            isMobileTabletModal(scrimContext) ? 20.0 : 8.0;
                        return ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(
                              sigmaX: sigma,
                              sigmaY: sigma,
                              tileMode: TileMode.clamp,
                            ),
                            child: scrimBox,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Builder(
                builder: (sheetContext) {
                  final isTablet = isMobileTabletModal(sheetContext);
                  if (isTablet) {
                    return SafeArea(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: FadeTransition(
                            opacity: progress,
                            alwaysIncludeSemantics: true,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 0.96,
                                end: 1.0,
                              ).animate(progress),
                              child: _WeatherDragDismissSheet(weather: weather),
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return Align(
                    alignment: Alignment.bottomCenter,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 1),
                        end: Offset.zero,
                      ).animate(progress),
                      child: _WeatherDragDismissSheet(weather: weather),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 面板容器：承接顶部拖拽把手与头部的跟手下拉关闭，避免与内部滚动冲突。
class _WeatherDragDismissSheet extends StatefulWidget {
  const _WeatherDragDismissSheet({required this.weather});

  final WeatherData weather;

  @override
  State<_WeatherDragDismissSheet> createState() =>
      _WeatherDragDismissSheetState();
}

class _WeatherDragDismissSheetState extends State<_WeatherDragDismissSheet>
    with SingleTickerProviderStateMixin {
  static const double _dismissOffsetThreshold = 96;
  static const double _dismissVelocityThreshold = 240;

  late final AnimationController _snapController;
  double _dragOffset = 0;
  double _snapStartOffset = 0;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: MotionToken.resolveForPlatform(MotionToken.fast),
    )..addListener(() {
      if (!mounted) return;
      final t = MotionToken.curve.transform(_snapController.value);
      setState(() => _dragOffset = _snapStartOffset * (1 - t));
    });
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_dismissed) return;
    if (_snapController.isAnimating) {
      _snapController.stop();
    }
    final next = (_dragOffset + details.delta.dy).clamp(0.0, 320.0);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_dismissed) return;
    final velocity = details.primaryVelocity ?? 0;
    if (velocity > _dismissVelocityThreshold ||
        _dragOffset > _dismissOffsetThreshold) {
      _dismissed = true;
      Navigator.of(context).pop();
      return;
    }
    _snapBack();
  }

  void _snapBack() {
    if (_dragOffset <= 0) return;
    final duration = MotionToken.resolve(context, MotionToken.fast);
    if (duration == Duration.zero) {
      setState(() => _dragOffset = 0);
      return;
    }
    _snapStartOffset = _dragOffset;
    _snapController.duration = duration;
    _snapController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    // 面板经 PopupRoute 推入，可能挂在 root navigator 上而拿不到首页子树的极性注册，
    // 所以自带一份。面板本身是画布面（样例 `.weather-sheet` 浅态是实色纸面），
    // 只有首页子树才是摄影面，因此这里不传 photographic。
    return MobileEnvironmentScope(
      child: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: _WeatherDetailSheet(
          weather: widget.weather,
          onDragUpdate: _handleDragUpdate,
          onDragEnd: _handleDragEnd,
          onDragCancel: _snapBack,
        ),
      ),
    );
  }
}

class _WeatherDetailSheet extends ConsumerWidget {
  const _WeatherDetailSheet({
    required this.weather,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final WeatherData weather;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final screenSize = MediaQuery.sizeOf(context);
    final isTablet = isMobileTabletModal(context);
    final maxHeight =
        isTablet
            ? min(screenSize.height - 56.0, 840.0)
            : screenSize.height * _weatherSheetMaxHeightFactor;
    final location =
        weather.locationName.isNotEmpty
            ? weather.locationName
            : l10n.weatherSheetLocalFallback;
    final isWide = screenSize.width >= 600;
    // 样例 --safe-bottom 是 max(12px, env(safe-area-inset-bottom))，
    // 抽屉底至少留 12；平板居中弹窗底部给足 20px 呼吸感，避免最后一行预报被裁切。
    final safeBottom =
        isTablet ? 20.0 : max(12.0, MediaQuery.paddingOf(context).bottom);
    final sheetRadius =
        isTablet
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(30));
    final sheetBorder =
        isTablet
            ? Border.all(color: context.env.line13)
            : Border(top: BorderSide(color: context.env.line13));
    final textScale = MediaQuery.textScalerOf(
      context,
    ).scale(1.0).clamp(1.0, 2.0);
    final sceneBandHeight =
        (_weatherSceneBandHeight + (textScale - 1.0) * 150.0).ceilToDouble();
    final sheetWidth = isTablet ? 560.0 : (isWide ? 560.0 : double.infinity);
    if (weather.isDegraded) {
      // 降级态只给原因与重试入口，避免整屏 "--" 占位符。
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: isTablet ? null : onDragUpdate,
        onVerticalDragEnd: isTablet ? null : onDragEnd,
        onVerticalDragCancel: isTablet ? null : onDragCancel,
        child: Container(
          width: sheetWidth,
          padding: EdgeInsets.only(bottom: safeBottom),
          decoration: BoxDecoration(
            color: context.env.sheetSolid,
            borderRadius: sheetRadius,
            border: sheetBorder,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isTablet) const _WeatherSheetDragHandle(),
              WeatherDegradedNotice(status: weather.status),
            ],
          ),
        ),
      );
    }
    return Container(
      width: sheetWidth,
      constraints: BoxConstraints(maxHeight: maxHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.env.sheetSolid,
        borderRadius: sheetRadius,
        border: sheetBorder,
        boxShadow: [
          BoxShadow(
            color: context.env.sheetGlow,
            blurRadius: isTablet ? 90 : 60,
            offset: Offset(0, isTablet ? 36 : -25),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: sceneBandHeight,
            child: const _WeatherSceneBackdrop(),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: safeBottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: isTablet ? null : onDragUpdate,
                  onVerticalDragEnd: isTablet ? null : onDragEnd,
                  onVerticalDragCancel: isTablet ? null : onDragCancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 原型 WeatherDetail 头部直接铺写真实景，不叠拖拽条；上方留 10px 呼吸距。
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 86),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(19, 10, 14, 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n
                                          .weatherSheetLocationEyebrow(location)
                                          .toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: MobileEnvPalette.dark.white70,
                                        fontSize: AppTypography.labelMicro,
                                        letterSpacing: 1.4,
                                        fontWeight: FontWeight.w700,
                                        shadows: const [
                                          Shadow(
                                            color:
                                                MobileSurfaceTokens
                                                    .photoHeroTextShadow,
                                            blurRadius: 3,
                                            offset: Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      weather.text,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: MobileEnvPalette.dark.ink,
                                        fontFamily: AppTypography.serifFamily,
                                        fontFamilyFallback:
                                            AppTypography.serifFamilyFallback,
                                        // 样例 `.weather-sheet > header h2`：固定 27px 衬线。
                                        // ignore: font_size_whitelist
                                        fontSize: 27,
                                        height: 1.05,
                                        shadows: const [
                                          Shadow(
                                            color:
                                                MobileSurfaceTokens
                                                    .photoHeroTextShadow,
                                            blurRadius: 3,
                                            offset: Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              // 实景写真上方固定暗色半透圆钮 + 白叉，浅色模式也不被亮天空吞没。
                              MobilePressable(
                                key: const ValueKey<String>(
                                  'weather-sheet-close-button',
                                ),
                                semanticLabel: l10n.coreClose,
                                pressedScale: 0.90,
                                onTap: () => Navigator.of(context).pop(),
                                child: ClipOval(
                                  child: MobileEnvBlur(
                                    sigma: 14,
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: MobileEnvPalette.dark.stage
                                            .withValues(alpha: 0.56),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: MobileEnvPalette.dark.line15,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: OmniIcon(
                                        icon: OmniIcons.close,
                                        size: 20,
                                        color: MobileEnvPalette.dark.ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                          child: _WeatherCurrent(
                            weather: weather,
                            fahrenheit: fahrenheit,
                          ),
                        ),
                        // 浅色模式下整段下半区使用实色护底，防止滚动时深色预报/指标/尾注滑入顶部暗色实景图区导致不可读。
                        ColoredBox(
                          color: context.env.sheetSolid,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (weather.hourly.isNotEmpty)
                                  _HourlyWeather(
                                    weather: weather,
                                    fahrenheit: fahrenheit,
                                  ),
                                WeatherMetricsSection(
                                  weather: weather,
                                  fahrenheit: fahrenheit,
                                ),
                                WeatherForecastSection(
                                  weather: weather,
                                  fahrenheit: fahrenheit,
                                ),
                                const SizedBox(height: 20),
                                Row(
                                  children: [
                                    // 样例 .weather-environment span：6 圆点 + 0 0 8px 强调色光晕。
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: context.env.accent,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: context.env.accent,
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        l10n.weatherSheetEnvironmentNote,
                                        // 样例 .weather-environment：8px + 微型标签档墨色 + 浅层
                                        // 声明的 line-height 1.45（暗态无人声明行高）。
                                        style: TextStyle(
                                          color: context.env.microLabelInk,
                                          fontSize: AppTypography.labelMicro,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                // 样例 .weather-environment margin 20 0 5：尾注再留 5 到主区内沿。
                                const SizedBox(height: 5),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 场景图头：壁纸 → 视频缩略图 → 打包默认壁纸三级兜底，恒有图。
///
/// 样例 `.weather-scene` 是面板顶部 250px 的绝对定位层：图按该盒
/// `object-fit: cover` 重裁并加 `saturate(.7) + opacity(.72)`，上面再压一层
/// `.weather-scene span`——暗态是 5% 到实底的渐变，浅态是平涂墨色 .14。
class _WeatherSceneBackdrop extends ConsumerWidget {
  const _WeatherSceneBackdrop();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asset =
        ref.watch(appBackdropControllerProvider).asData?.value.selectedBackdrop;
    // 这一层只是顶部约 250px 的背景：按视口物理宽度解码即可，
    // 不限制会把 4K 壁纸整图解码进内存。
    final cacheWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    final bundled = BundledWallpaperPoster(cacheWidth: cacheWidth);
    final Widget rawScene;
    if (asset == null) {
      rawScene = bundled;
    } else if (asset.mediaType == AppBackdropMediaType.live) {
      rawScene = const LiveAuroraBackdrop(paused: true);
    } else if (asset.isBundled) {
      rawScene = bundled;
    } else {
      final sceneUrl =
          asset.isVideo
              ? (asset.thumbnailPath?.isNotEmpty == true
                  ? asset.thumbnailPath
                  : null)
              : asset.path;
      rawScene =
          sceneUrl == null || sceneUrl.isEmpty
              ? bundled
              : AppBackdropImage(
                url: sceneUrl,
                cacheKey: 'weather-backdrop:${asset.id}',
                fit: BoxFit.cover,
                maxDecodeWidth: cacheWidth,
                fallbackAsset: bundledDefaultWallpaperAssetPath,
              );
    }
    final isDark = context.env.brightness == Brightness.dark;
    // 浅色态保持原图饱和与满不透明度，避免顶部壁纸蒙灰（light.css:47）。
    final tonedScene =
        isDark
            ? Opacity(
              opacity: 0.72,
              alwaysIncludeSemantics: true,
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(<double>[
                  0.764, 0.215, 0.022, 0.000, 0.000, //
                  0.064, 0.914, 0.022, 0.000, 0.000, //
                  0.064, 0.215, 0.722, 0.000, 0.000, //
                  0.000, 0.000, 0.000, 1.000, 0.000, //
                ]),
                child: rawScene,
              ),
            )
            : rawScene;
    return Stack(
      fit: StackFit.expand,
      children: [
        tonedScene,
        DecoratedBox(
          decoration: BoxDecoration(
            // 对齐原型 light.css:56-63：浅色模式下气象实景头图叠加暗色渐变 scrim + 纯白文字，
            // 保持实景通透感与前景对比度。
            gradient:
                isDark
                    ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.env.sceneVeilTop,
                        context.env.sceneVeilBottom,
                      ],
                    )
                    : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      // 严格对齐原型 light.css:56-62：暗色遮罩保持至 70% 以上，
                      // 覆盖体感温度与未来 5 小时两行白字，再柔和过渡到纸白底面。
                      stops: const [0.0, 0.70, 0.88, 1.0],
                      colors: [
                        Colors.black.withValues(alpha: 0.24),
                        Colors.black.withValues(alpha: 0.64),
                        Colors.black.withValues(alpha: 0.42),
                        context.env.sheetSolid,
                      ],
                    ),
          ),
        ),
      ],
    );
  }
}

class _WeatherCurrent extends StatelessWidget {
  const _WeatherCurrent({required this.weather, required this.fahrenheit});

  final WeatherData weather;
  final bool fahrenheit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OmniIcon(
                icon: OmniIcons.weatherFor(int.tryParse(weather.icon) ?? -1),
                size: 35,
                color: MobileEnvPalette.dark.ink,
              ),
              const SizedBox(width: 14),
              // 样例 weather-current strong：固定 74px 衬线，屏蔽系统字号放大避免 360dp 溢出或压穿浅态护底带。
              Flexible(
                child: MediaQuery.withNoTextScaling(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${formatWeatherTempValue(weather.temp, fahrenheit: fahrenheit)}°',
                      style: TextStyle(
                        color: MobileEnvPalette.dark.ink,
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        // ignore: font_size_whitelist
                        fontSize: 74,
                        height: 0.9,
                        letterSpacing: -3,
                        shadows: const [
                          Shadow(
                            color: MobileSurfaceTokens.photoHeroTextShadow,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.weatherSheetFeelsLike(
              formatWeatherTempValue(weather.feelsLike, fahrenheit: fahrenheit),
            ),
            style: TextStyle(
              color: MobileEnvPalette.dark.inkMuted,
              fontSize: AppTypography.labelMicro,
              shadows: const [
                Shadow(
                  color: MobileSurfaceTokens.photoHeroTextShadow,
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          // 描述必须由数据生成：原先这里是一句写死的 ARB（"晴好将持续到傍晚，
          // 夜间转凉、安静。"），下雨天也照播，属于假状态。
          if (_nearTermRange(l10n) case final String range)
            Text(
              range,
              style: TextStyle(
                color: MobileEnvPalette.dark.inkMuted,
                fontSize: AppTypography.labelSmall,
                shadows: const [
                  Shadow(
                    color: MobileSurfaceTokens.photoHeroTextShadow,
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 逐时轨覆盖的温区。少于两小时就没有区间可说，返回 null 让这一行整条消失。
  String? _nearTermRange(AppLocalizations l10n) {
    if (weather.hourly.length < 2) {
      return null;
    }
    final hours = weather.hourly.take(5).toList();
    final temps = hours.map(
      (hour) => formatWeatherTempValue(hour.temp, fahrenheit: fahrenheit),
    );
    return l10n.weatherSheetHourRange(
      hours.length,
      temps.reduce(min),
      temps.reduce(max),
    );
  }
}

class _HourlyWeather extends StatelessWidget {
  const _HourlyWeather({required this.weather, required this.fahrenheit});

  final WeatherData weather;
  final bool fahrenheit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 样例固定 5 项、flex:1 均分（min-width 67），横向无间隙。
    final hours = weather.hourly.take(5).toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final innerWidth = constraints.maxWidth;
        final slotWidth = max(67.0, innerWidth / hours.length);
        // 样例 .hourly-weather：margin 0 -20px 抵消主区 20 内边距，
        // 上下发丝线通铺面板整宽，自身 padding 16px 20px 保住内容内沿。
        return OverflowBox(
          alignment: Alignment.center,
          fit: OverflowBoxFit.deferToChild,
          minWidth: innerWidth + 40,
          maxWidth: innerWidth + 40,
          child: Container(
            // 面板底固定是 sheetSolid，这里同值铺一层：壁纸带是钉在面板顶部的
            // 定高 Positioned，行本身会随内容滚动，任何时候滑进带内都不能透出来。
            decoration: BoxDecoration(
              color: context.env.sheetSolid,
              border: Border(
                top: BorderSide(color: context.env.line13),
                bottom: BorderSide(color: context.env.line13),
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < hours.length; index++)
                    SizedBox(
                      width: slotWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            index == 0
                                ? l10n.weatherHourNow
                                : hours[index].displayTime,
                            style: TextStyle(
                              color: context.env.microLabelInk,
                              fontSize: AppTypography.labelSmall,
                            ),
                          ),
                          const SizedBox(height: 10),
                          OmniIcon(
                            icon: OmniIcons.weatherByCode(hours[index].icon),
                            size: 19,
                            color: context.env.ink,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${formatWeatherTempValue(hours[index].temp, fahrenheit: fahrenheit)}°',
                            style: TextStyle(
                              color: context.env.ink,
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WeatherSheetDragHandle extends StatelessWidget {
  const _WeatherSheetDragHandle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Center(
        child: Container(
          key: const ValueKey<String>('weather-sheet-drag-handle'),
          width: 40,
          height: 5,
          decoration: BoxDecoration(
            color: context.env.line25,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}
