import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_account_sheet.dart';
import 'package:omninest/app/mobile_shell/mobile_ambient_header_left.dart';
import 'package:omninest/app/mobile_shell/mobile_bottom_dock.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_navigation_config.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_feature_bindings.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/mobile_shell/mobile_tablet_rail.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_offline_pill.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/music/music_shell_ui.dart';

/// 移动平台及紧凑视口使用的应用级导航壳层（对齐原型四档响应式形态）。
///
/// 一级信息架构为四个空间：Home、Library、Reader、Files；音乐、照片、
/// 影视由 Library 直达并以全屏模块页承载。
/// - 手机竖屏 / 竖屏小平板（`< 700dp`）：浮动毛玻璃胶囊底栏 + 贴靠迷你播放器；
/// - 平板侧轨（`>= 700dp`）：左侧 96dp 玻璃导航轨 + 右下 380dp 停靠迷你播放器；
/// - 手机矮横屏（`height <= 480 && landscape`）：左侧 60dp 极简图标轨 + 右下紧缩迷你播放器。
class MobileAppShell extends ConsumerStatefulWidget {
  const MobileAppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MobileAppShell> createState() => _MobileAppShellState();
}

class _MobileAppShellState extends ConsumerState<MobileAppShell> {
  final ValueNotifier<bool> _homeCompact = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _miniPlayerVisible = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _homeCompact.dispose();
    _miniPlayerVisible.dispose();
    super.dispose();
  }

  bool _onHomeCompactHeaderNotification(
    MobileHomeCompactHeaderNotification notification,
  ) {
    if (_homeCompact.value != notification.compact) {
      _homeCompact.value = notification.compact;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fallback = MediaQuery.sizeOf(context);
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : fallback.width,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : fallback.height,
        );
        if (!shouldUseResponsiveMobileShell(
          mobilePlatform: isMobilePlatform,
          width: size.width,
        )) {
          return MobileShellScope(hosted: false, child: widget.navigationShell);
        }
        final tier = ResponsiveBreakpoints.mobileViewportTier(size);
        final branch = widget.navigationShell.currentIndex;
        final selectionActive = ref.watch(
          mobileShellSelectionActiveProvider(branch),
        );
        final routeUri = GoRouterState.of(context).uri;
        final isReaderSubpage =
            branch == MobileNavigationConfig.readerBranch &&
            (routeUri.path == '/reader/bookshelf' ||
                (routeUri.path == '/reader' &&
                    routeUri.queryParameters['view'] == 'library'));
        final subpageActive =
            ref.watch(mobileShellSubpageActiveProvider(branch)) ||
            isReaderSubpage;
        final offline =
            ref.watch(appOnlineStatusProvider).asData?.value == false;
        final backdropActive = ref.watch(
          mobileShellLocalBackdropActiveProvider,
        );
        final baseTheme = Theme.of(context);
        final accent = ref.watch(
          desktopAppearanceProvider.select((value) => value.accent),
        );
        final solidSurface = LowPerfScope.isSolidSurface(context);
        final envPalette = mobileEnvPaletteFor(
          baseTheme,
          accent: accent,
          solidSurface: solidSurface,
        );
        final shellTheme = MobileAppTheme.resolve(
          baseTheme,
          envPalette: envPalette,
        ).withEnvPalette(envPalette);
        final useRail =
            tier == MobileViewportTier.tabletRail ||
            tier == MobileViewportTier.phoneShortLandscape;
        final slim = tier == MobileViewportTier.phoneShortLandscape;
        final mediaPadding = MediaQuery.paddingOf(context);
        final normalTopInset =
            math.max(20.0, mediaPadding.top) +
            MobileLayoutTokens.scaleHeight(context, 64.0);
        final topInset =
            subpageActive
                ? 0.0
                : (slim
                    ? mediaPadding.top +
                        MobileLayoutTokens.scaleHeight(context, 60.0)
                    : normalTopInset);
        final bottomSafe = math.max(12.0, mediaPadding.bottom);
        final baseBody =
            useRail
                ? _buildRailLayout(
                  context,
                  size: size,
                  tier: tier,
                  selectionActive: selectionActive,
                  subpageActive: subpageActive,
                  offline: offline,
                )
                : _buildBottomNavigationLayout(
                  context,
                  size: size,
                  tier: tier,
                  selectionActive: selectionActive,
                  subpageActive: subpageActive,
                  offline: offline,
                );
        final navHeight = MobileLayoutTokens.bottomDockHeightFor(context);
        final miniHeight = switch (tier) {
          MobileViewportTier.phoneShortLandscape =>
            MobileLayoutTokens.miniPlayerShortLandscapeDockReserve,
          MobileViewportTier.tabletRail =>
            MobileLayoutTokens.miniPlayerTabletDockReserve,
          _ =>
            MobileLayoutTokens.bottomStackGap +
                MobileLayoutTokens.miniPlayerHeightFor(
                  context,
                  artworkSize: MobileLayoutTokens.miniPlayerArtworkSize,
                ),
        };
        final scopedBody = ValueListenableBuilder<bool>(
          valueListenable: _miniPlayerVisible,
          builder: (context, miniVisible, child) {
            final double bottomOverlay;
            if (subpageActive) {
              bottomOverlay = bottomSafe;
            } else if (selectionActive) {
              // 对齐原型 EXTENSION-NOTES.md：文件多选态保留迷你播放器，仅隐藏底栏；
              // 批量条读取 bottomOverlay 自动上移至迷你播放器上方避让。
              bottomOverlay =
                  math.max(bottomSafe, MobileLayoutTokens.bottomStackPadding) +
                  (miniVisible ? miniHeight : 0.0);
            } else if (!useRail) {
              // 对齐 MobileBottomDock 底部边距（max(12, bottomSafe) + 16），避免内容区少预留 12-16dp。
              final dockBottomReserve =
                  math.max(12.0, bottomSafe) +
                  MobileLayoutTokens.bottomStackPadding;
              bottomOverlay =
                  navHeight +
                  dockBottomReserve +
                  (miniVisible ? miniHeight : 0.0);
            } else {
              bottomOverlay =
                  slim
                      ? math.max(bottomSafe, 5.0) +
                          (miniVisible ? miniHeight : 12.0)
                      : (miniVisible ? miniHeight : 16.0) + bottomSafe;
            }
            return MobileShellScope(
              hosted: true,
              overlayInsets: EdgeInsets.only(
                top: topInset,
                bottom: bottomOverlay,
              ),
              child: child!,
            );
          },
          child: Scaffold(
            backgroundColor:
                backdropActive ? Colors.transparent : envPalette.stage,
            body: baseBody,
          ),
        );
        final backdropVisual = BackdropVisualScope.of(context);
        // 四空间顶栏均遵循原型 `polish.css:93-99` 永久透明无框，状态栏与底部手势条极性均随壁纸明暗自适应，
        // 同时显式保留 Edge-to-Edge 透明系统导航栏，避免覆盖根部 app.dart 的配置。
        final useLightStatusBar = backdropVisual.shouldUseLightInkOnTop(
          envPalette,
        );
        final useLightNavBar = backdropVisual.shouldUseLightInkOnBottom(
          envPalette,
        );
        final statusBarStyle = (useLightStatusBar
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarContrastEnforced: false,
              systemNavigationBarIconBrightness:
                  useLightNavBar ? Brightness.light : Brightness.dark,
            );
        final content = AnnotatedRegion<SystemUiOverlayStyle>(
          value: statusBarStyle,
          child: AnimatedTheme(
            data: shellTheme,
            duration: MotionToken.reduced(context, MotionToken.fast),
            curve: MotionToken.curve,
            child: NotificationListener<MobileHomeCompactHeaderNotification>(
              onNotification: _onHomeCompactHeaderNotification,
              child: scopedBody,
            ),
          ),
        );
        final router = GoRouter.of(context);
        final atPortalRoot =
            branch == MobileNavigationConfig.portalBranch &&
            !selectionActive &&
            !subpageActive;
        return PopScope<Object?>(
          // 已有路由页、弹层或已位于首页根节点时交由系统/Navigator 正常退栈或退回桌面；
          // 仅非首页主空间或存在多选/内嵌子页时由壳层消费返回键。
          canPop: router.canPop() || atPortalRoot,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || !mounted || router.canPop()) {
              return;
            }
            if (handleMobileShellBranchBack(ref, branch)) {
              return;
            }
            if (widget.navigationShell.currentIndex !=
                MobileNavigationConfig.portalBranch) {
              widget.navigationShell.goBranch(
                MobileNavigationConfig.portalBranch,
                initialLocation: true,
              );
            }
          },
          child: AppBackdropSceneScope(
            owner: 'app.mobile.shell',
            policy: MobileNavigationConfig.backdropPolicyForBranch(branch),
            child: content,
          ),
        );
      },
    );
  }

  Widget _buildBottomNavigationLayout(
    BuildContext context, {
    required Size size,
    required MobileViewportTier tier,
    required bool selectionActive,
    required bool subpageActive,
    required bool offline,
  }) {
    final l10n = AppLocalizations.of(context);
    final solidChrome = ref.watch(desktopAppearanceProvider).mobileChromeSolid;
    final miniMaxWidth =
        tier == MobileViewportTier.tabletPortrait
            ? 560.0
            : MobileLayoutTokens.chromeMaxWidth;
    return Stack(
      children: [
        // 四个空间统一满高通屏渲染，永久无框透明顶栏与悬浮底栏叠在其上，
        // 滚动内容由各空间顶部羽化遮罩柔化淡出，底层原始壁纸保持 100% 完整。
        Positioned.fill(child: widget.navigationShell),
        if (!subpageActive)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _MobileTopBar(
              branch: widget.navigationShell.currentIndex,
              compactHeight: false,
              hideTrailingActions: false,
              homeCompactNotifier: _homeCompact,
            ),
          ),
        if (!subpageActive)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 对齐原型 foundation.css:303-324：手机端首页与文件多选态均保留悬浮迷你播放器
                // （仅平板在焦点播放卡可见时隐藏），并避免滚动临界点 0ms 硬切闪烁。
                Padding(
                  padding: EdgeInsets.only(
                    bottom:
                        selectionActive
                            ? math.max(
                              MediaQuery.paddingOf(context).bottom,
                              MobileLayoutTokens.bottomStackPadding,
                            )
                            : 0.0,
                  ),
                  child: MusicMobileMiniPlayerSlot(
                    onOpenPlayer: _openNowPlaying,
                    solidChrome: solidChrome,
                    maxWidth: miniMaxWidth,
                    onVisibilityChanged: (visible) {
                      if (_miniPlayerVisible.value != visible) {
                        _miniPlayerVisible.value = visible;
                      }
                    },
                  ),
                ),
                if (!selectionActive)
                  ValueListenableBuilder<bool>(
                    valueListenable: _miniPlayerVisible,
                    builder:
                        (context, miniVisible, _) => MobileBottomDock(
                          selectedIndex: _destinationIndex,
                          solidChrome: solidChrome,
                          allowLift: !miniVisible,
                          onSelected: _selectDestination,
                        ),
                  ),
              ],
            ),
          ),
        if (offline) MobileOfflinePill(message: l10n.mobileOfflineBanner),
      ],
    );
  }

  Widget _buildRailLayout(
    BuildContext context, {
    required Size size,
    required MobileViewportTier tier,
    required bool selectionActive,
    required bool subpageActive,
    required bool offline,
  }) {
    final l10n = AppLocalizations.of(context);
    final solidChrome = ref.watch(desktopAppearanceProvider).mobileChromeSolid;
    final slim = tier == MobileViewportTier.phoneShortLandscape;
    final mediaPadding = MediaQuery.paddingOf(context);
    final railWidth =
        (slim
            ? 64.0
            : (ResponsiveBreakpoints.showsTabletRail(size.width)
                ? 100.0
                : 96.0)) +
        mediaPadding.left;
    final contentWidth = math.max(0.0, size.width - railWidth);
    final miniWidth =
        slim
            ? math.min(400.0, contentWidth * 0.52)
            : (size.width * MobileLayoutTokens.miniPlayerTabletWidthRatio)
                .clamp(
                  MobileLayoutTokens.miniPlayerTabletWidthMin,
                  MobileLayoutTokens.miniPlayerTabletWidthMax,
                )
                .toDouble();
    final miniRight =
        slim
            ? math.max(16.0, mediaPadding.right)
            : math.max(
              size.width >= ResponsiveBreakpoints.tabletRail
                  ? MobileLayoutTokens.miniPlayerTabletWideGutter
                  : MobileLayoutTokens.miniPlayerTabletGutter,
              mediaPadding.right,
            );
    final miniBottom =
        slim
            ? math.max(5.0, mediaPadding.bottom)
            : math.max(16.0, mediaPadding.bottom);
    return Stack(
      children: [
        Row(
          children: [
            // 原型 polish.css:214-224：平板左轨进出子页 300ms 平滑收窄滑出，避免硬卸载跳变。
            AnimatedSize(
              duration: MotionToken.reduced(context, MotionToken.normal),
              curve: MotionToken.curve,
              alignment: Alignment.centerLeft,
              child:
                  subpageActive
                      ? const SizedBox.shrink()
                      : MobileTabletRail(
                        selectedIndex: _destinationIndex,
                        onSelected: _selectDestination,
                        slim: slim,
                        solidChrome: solidChrome,
                      ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: widget.navigationShell),
                  if (!subpageActive)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _MobileTopBar(
                        branch: widget.navigationShell.currentIndex,
                        compactHeight: slim,
                        hideTrailingActions: !slim,
                        homeCompactNotifier: _homeCompact,
                      ),
                    ),
                  if (offline)
                    MobileOfflinePill(message: l10n.mobileOfflineBanner),
                  // 原型 tablet.css:352-419：平板端在主内容区底部居中停靠 780×74 三栏播放条，
                  // 并在首页焦点卡可见时平滑下滑隐藏，向下滚动后自动恢复。
                  if (!slim && !selectionActive && !subpageActive)
                    ValueListenableBuilder<bool>(
                      valueListenable: _homeCompact,
                      builder: (context, homeCompact, child) {
                        final hideOnTabletHomeTop =
                            widget.navigationShell.currentIndex ==
                                MobileNavigationConfig.portalBranch &&
                            !homeCompact;
                        final dockGutter =
                            MediaQuery.sizeOf(context).width >=
                                    ResponsiveBreakpoints.tabletRail
                                ? 40.0
                                : 36.0;
                        return Positioned(
                          left: dockGutter,
                          right: dockGutter + mediaPadding.right,
                          bottom: miniBottom,
                          child: IgnorePointer(
                            ignoring: hideOnTabletHomeTop,
                            child: AnimatedSlide(
                              offset:
                                  hideOnTabletHomeTop
                                      ? const Offset(0, 0.32)
                                      : Offset.zero,
                              duration: MotionToken.reduced(
                                context,
                                MotionToken.tabletPlayerToggle,
                              ),
                              curve: MotionToken.curve,
                              child: AnimatedOpacity(
                                opacity: hideOnTabletHomeTop ? 0.0 : 1.0,
                                duration: MotionToken.reduced(
                                  context,
                                  MotionToken.tabletPlayerToggle,
                                ),
                                alwaysIncludeSemantics: true,
                                child: child,
                              ),
                            ),
                          ),
                        );
                      },
                      child: TabletDockedPlayerBar(
                        onOpenPlayer: _openNowPlaying,
                        solidChrome: solidChrome,
                        onVisibilityChanged: (visible) {
                          if (_miniPlayerVisible.value != visible) {
                            _miniPlayerVisible.value = visible;
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        // 手机矮横屏沿用右下角迷你播放条。
        if (slim && !selectionActive && !subpageActive)
          Positioned(
            right: miniRight,
            bottom: miniBottom,
            width: miniWidth,
            child: MusicMobileMiniPlayerSlot(
              onOpenPlayer: _openNowPlaying,
              solidChrome: solidChrome,
              maxWidth: miniWidth,
              outerPadding: EdgeInsets.zero,
              onVisibilityChanged: (visible) {
                if (_miniPlayerVisible.value != visible) {
                  _miniPlayerVisible.value = visible;
                }
              },
            ),
          ),
      ],
    );
  }

  int get _destinationIndex {
    return MobileNavigationConfig.destinationIndexForBranch(
      widget.navigationShell.currentIndex,
    );
  }

  void _selectDestination(int index) {
    OmniHaptic.tap();
    final branch = MobileNavigationConfig.branchForDestination(index);
    widget.navigationShell.goBranch(
      branch,
      initialLocation: branch == widget.navigationShell.currentIndex,
    );
  }

  void _openNowPlaying() {
    context.push('/music/now-playing');
  }
}

/// 四空间永久无框透明顶栏（严格对齐原型 `polish.css:93-100, 149-207`）：
/// - 永不叠背景、毛玻璃或底边线，保持原始壁纸 100% 透出；
/// - 非首页（Library / Reader / Files）左上常驻可点击的 [MobileAmbientHeaderLeft]（日期+天气，无重复时钟）；
/// - Home 页初始左上留空，滚走天气行后以可点击的 [MobileAmbientHeaderLeft] 平滑淡入。
class _MobileTopBar extends ConsumerWidget {
  const _MobileTopBar({
    required this.branch,
    required this.compactHeight,
    required this.hideTrailingActions,
    required this.homeCompactNotifier,
  });

  final int branch;
  final bool compactHeight;
  final bool hideTrailingActions;
  final ValueNotifier<bool> homeCompactNotifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isHome = branch == MobileNavigationConfig.portalBranch;
    final size = MediaQuery.sizeOf(context);
    final viewportWidth = size.width;
    final narrow = viewportWidth <= 360;
    final isTablet =
        viewportWidth >= ResponsiveBreakpoints.tabletRailStart &&
        !compactHeight;
    final horizontalPad =
        isTablet
            ? (viewportWidth * 0.04).clamp(28.0, 44.0)
            : (narrow ? 14.0 : 20.0);
    final mediaTop = MediaQuery.paddingOf(context).top;
    final extraTopPad = compactHeight ? 6.0 : math.max(0.0, 20.0 - mediaTop);
    final baseHeight = compactHeight ? 60.0 : 64.0 + extraTopPad;
    final topBarMaxWidth =
        isTablet ? 1120.0 : MobileLayoutTokens.chromeMaxWidth;

    Widget rowContent(BuildContext rowContext) {
      return Row(
        children: [
          if (!isHome)
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: MobileAmbientHeaderLeft(),
              ),
            )
          else
            Expanded(
              child:
                  compactHeight
                      ? const SizedBox.shrink()
                      : ValueListenableBuilder<bool>(
                        valueListenable: homeCompactNotifier,
                        builder: (context, visible, child) {
                          return IgnorePointer(
                            ignoring: !visible,
                            child: AnimatedSlide(
                              offset:
                                  visible
                                      ? Offset.zero
                                      : const Offset(0, -0.14),
                              duration: MotionToken.reduced(
                                context,
                                MotionToken.pageSwitch,
                              ),
                              curve: MotionToken.easeOutMobile,
                              child: AnimatedOpacity(
                                opacity: visible ? 1.0 : 0.0,
                                alwaysIncludeSemantics: true,
                                duration: MotionToken.reduced(
                                  context,
                                  MotionToken.pageSwitch,
                                ),
                                curve: MotionToken.easeOutMobile,
                                child: ExcludeSemantics(
                                  excluding: !visible,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: child,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        child: const MobileAmbientHeaderLeft(),
                      ),
            ),
          // 平板左侧导轨底部（含横屏与竖屏）已承载搜索与账户入口，顶栏右侧不再重复渲染；
          // 仅在底栏模式或手机横屏紧凑轨（无底部动作）下保留顶栏入口。
          if (!hideTrailingActions) ...[
            _GlassCircleButton(
              tooltip: l10n.searchTitle,
              icon: OmniIcons.search,
              iconSize: 20,
              compact: compactHeight,
              onTap: () => unawaited(rowContext.push('/search')),
            ),
            const SizedBox(width: 12),
            const MobileAccountAvatar(),
          ],
        ],
      );
    }

    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: MobileLayoutTokens.scaleHeight(context, baseHeight),
        child: Center(
          child: ConstrainedBox(
            key: const ValueKey('omninest.mobile.top-bar'),
            constraints: BoxConstraints(maxWidth: topBarMaxWidth),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPad,
                extraTopPad,
                horizontalPad,
                compactHeight ? 6 : 8,
              ),
              child:
                  isHome
                      ? MobileEnvironmentScope(
                        photographic: true,
                        child: Builder(builder: rowContent),
                      )
                      : Builder(builder: rowContent),
            ),
          ),
        ),
      ),
    );
  }
}

/// 样例 icon-button：48 圆形玻璃钮（暗态烟熏底 / 浅态透白纸边 + blur，遵守低性能降级）。
class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconSize = 20,
    this.compact = false,
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback onTap;
  final double iconSize;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final crystal = BackdropVisualScope.of(
      context,
    ).isLightGlassOverDarkWallpaper(env, solidSurface: solidSurface);
    final fill =
        solidSurface
            ? env.surfaceRaised
            : (crystal
                ? MobileSurfaceTokens.crystalGlassFill
                : env.iconButtonGlass);
    final borderColor =
        solidSurface
            ? env.line12
            : (crystal ? MobileSurfaceTokens.crystalGlassBorder : env.line10);
    final glyphColor = crystal ? MobileEnvPalette.dark.ink : env.ink;
    final dimension = compact ? 44.0 : 48.0;
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.90,
        onTap: onTap,
        child: Container(
          width: dimension,
          height: dimension,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor),
          ),
          child: Center(
            child: OmniIcon(icon: icon, size: iconSize, color: glyphColor),
          ),
        ),
      ),
    );
  }
}
