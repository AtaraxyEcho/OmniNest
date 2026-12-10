import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_account_sheet.dart';
import 'package:omninest/app/mobile_shell/mobile_bottom_dock.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/mobile_shell/mobile_navigation_config.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_feature_bindings.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/mobile_shell/mobile_tablet_rail.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/widgets/mobile_offline_pill.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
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

class _HomeCompactClockData {
  const _HomeCompactClockData({
    this.compact = false,
    this.timeLabel = '',
    this.weatherLabel = '',
  });

  final bool compact;
  final String timeLabel;
  final String weatherLabel;

  @override
  bool operator ==(Object other) {
    return other is _HomeCompactClockData &&
        other.compact == compact &&
        other.timeLabel == timeLabel &&
        other.weatherLabel == weatherLabel;
  }

  @override
  int get hashCode => Object.hash(compact, timeLabel, weatherLabel);
}

class _MobileAppShellState extends ConsumerState<MobileAppShell> {
  /// 顶栏滚动态：样例 `App.tsx` 在非 Home 内容滚动 > 4px 时给 `.app-header`
  /// 挂 `.is-scrolled`（blur(24px) saturate(1.4) + 发丝底边）。Home 页永远透明悬浮。
  final ValueNotifier<bool> _topBarScrolled = ValueNotifier<bool>(false);
  final ValueNotifier<_HomeCompactClockData> _homeCompactClock =
      ValueNotifier<_HomeCompactClockData>(const _HomeCompactClockData());
  final ValueNotifier<bool> _miniPlayerVisible = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _topBarScrolled.dispose();
    _homeCompactClock.dispose();
    _miniPlayerVisible.dispose();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is! ScrollUpdateNotification &&
        notification is! ScrollStartNotification &&
        notification is! ScrollEndNotification) {
      return false;
    }
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final scrolled = notification.metrics.pixels > 4;
    if (_topBarScrolled.value != scrolled) {
      _topBarScrolled.value = scrolled;
    }
    // 让通知继续冒泡给页面自身的刷新/无限滚动监听。
    return false;
  }

  bool _onHomeCompactHeaderNotification(
    MobileHomeCompactHeaderNotification notification,
  ) {
    final prev = _homeCompactClock.value;
    final next = _HomeCompactClockData(
      compact: notification.compact,
      timeLabel:
          notification.timeLabel.isNotEmpty
              ? notification.timeLabel
              : prev.timeLabel,
      weatherLabel: notification.weatherLabel,
    );
    if (next != prev) {
      _homeCompactClock.value = next;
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
        final envPalette = mobileEnvPaletteFor(baseTheme, accent: accent);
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
        final bottomSafe = mediaPadding.bottom;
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
        final navHeight = (size.width * 0.155).clamp(58.0, 64.0).toDouble();
        final miniHeight = switch (tier) {
          MobileViewportTier.phoneShortLandscape =>
            MobileLayoutTokens.miniPlayerShortLandscapeDockReserve,
          MobileViewportTier.tabletRail =>
            MobileLayoutTokens.miniPlayerTabletDockReserve,
          _ => (size.width * 0.144).clamp(52.0, 58.0).toDouble() + 8.0,
        };
        final scopedBody = ValueListenableBuilder<bool>(
          valueListenable: _miniPlayerVisible,
          builder: (context, miniVisible, child) {
            final double bottomOverlay;
            if (selectionActive || subpageActive) {
              bottomOverlay = bottomSafe;
            } else if (!useRail) {
              bottomOverlay =
                  navHeight +
                  math.max(bottomSafe, 12.0) +
                  (miniVisible ? miniHeight : 0.0);
            } else {
              bottomOverlay =
                  slim
                      ? math.max(bottomSafe, 5.0) +
                          (miniVisible ? miniHeight : 12.0)
                      : miniHeight + bottomSafe;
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
        final content = AnimatedTheme(
          data: shellTheme,
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.curve,
          child: NotificationListener<MobileHomeCompactHeaderNotification>(
            onNotification: _onHomeCompactHeaderNotification,
            child: scopedBody,
          ),
        );
        final router = GoRouter.of(context);
        return PopScope<Object?>(
          // 已有路由页或弹层时先交给 Navigator 退栈；只有主空间根页才由壳层兜底。
          canPop: router.canPop(),
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || !mounted || router.canPop()) {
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
    final navHeight = (size.width * 0.155).clamp(58.0, 64.0).toDouble();
    final miniHeight = (size.width * 0.144).clamp(52.0, 58.0).toDouble() + 8.0;
    final bottomFadeHeight =
        (math.max(MediaQuery.paddingOf(context).bottom, 12.0) +
            navHeight +
            miniHeight +
            16.0) *
        0.6;
    final scrollContent = NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: widget.navigationShell,
    );
    // 对齐 liquid.css:901, 1049-1054：所有展示悬浮底栏的档位（含 600–699dp 窄平板）
    // 在清透玻璃模式下对内容底端做轻柔 1.0 -> 0.88 遮罩。
    final fadedContent =
        !solidChrome && !selectionActive && !subpageActive
            ? ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                final h = bounds.height;
                if (h <= 0) {
                  return const LinearGradient(
                    colors: [Colors.black, Colors.black],
                  ).createShader(bounds);
                }
                final fadeStart = (1.0 - bottomFadeHeight / h).clamp(0.0, 0.98);
                return LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0.0, fadeStart, 1.0],
                  colors: <Color>[
                    Colors.black,
                    Colors.black,
                    Colors.black.withValues(alpha: 0.88),
                  ],
                ).createShader(bounds);
              },
              child: scrollContent,
            )
            : scrollContent;
    return Stack(
      children: [
        // 四个空间统一满高通屏渲染，悬浮顶栏与悬浮底栏叠在其上，使滚动内容能从
        // 顶部羽化或毛玻璃顶栏下穿过，彻底消除对时钟的硬裁剪并保证 BackdropFilter 取样真实内容。
        Positioned.fill(child: fadedContent),
        if (!subpageActive)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _MobileTopBar(
              branch: widget.navigationShell.currentIndex,
              compactHeight: false,
              hideTrailingActions: false,
              scrolledNotifier: _topBarScrolled,
              homeCompactNotifier: _homeCompactClock,
            ),
          ),
        if (!selectionActive && !subpageActive)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 对齐原型 foundation.css:303-324：手机端首页始终保留悬浮迷你播放器
                // （仅平板在焦点播放卡可见时隐藏），并避免滚动临界点 0ms 硬切闪烁。
                MusicMobileMiniPlayerSlot(
                  onOpenPlayer: _openNowPlaying,
                  solidChrome: solidChrome,
                  maxWidth: miniMaxWidth,
                  onVisibilityChanged: (visible) {
                    if (_miniPlayerVisible.value != visible) {
                      _miniPlayerVisible.value = visible;
                    }
                  },
                ),
                MobileBottomDock(
                  selectedIndex: _destinationIndex,
                  solidChrome: solidChrome,
                  onSelected: _selectDestination,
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
                  Positioned.fill(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScrollNotification,
                      child: widget.navigationShell,
                    ),
                  ),
                  if (!subpageActive)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: _MobileTopBar(
                        branch: widget.navigationShell.currentIndex,
                        compactHeight: slim,
                        hideTrailingActions: !slim,
                        scrolledNotifier: _topBarScrolled,
                        homeCompactNotifier: _homeCompactClock,
                      ),
                    ),
                  if (offline)
                    MobileOfflinePill(message: l10n.mobileOfflineBanner),
                ],
              ),
            ),
          ],
        ),
        // 原型 App.tsx:228-235, foundation.css:323：平板首页仅在顶部 Continue 卡片可见时隐藏右下角迷你播放器，
        // 向下滚出首屏（_homeCompactClock == true）后自动恢复显示。
        if (!selectionActive && !subpageActive)
          ValueListenableBuilder<_HomeCompactClockData>(
            valueListenable: _homeCompactClock,
            builder: (context, clockData, child) {
              final homeScrolled = clockData.compact;
              final hideOnTabletHomeTop =
                  !slim &&
                  widget.navigationShell.currentIndex ==
                      MobileNavigationConfig.portalBranch &&
                  !homeScrolled;
              return Positioned(
                right: miniRight,
                bottom: miniBottom,
                width: miniWidth,
                child: IgnorePointer(
                  ignoring: hideOnTabletHomeTop,
                  child: AnimatedSlide(
                    offset:
                        hideOnTabletHomeTop
                            ? const Offset(0, 0.35)
                            : Offset.zero,
                    duration: MotionToken.reduced(context, MotionToken.normal),
                    curve: MotionToken.curve,
                    child: AnimatedOpacity(
                      opacity: hideOnTabletHomeTop ? 0.0 : 1.0,
                      duration: MotionToken.reduced(
                        context,
                        MotionToken.normal,
                      ),
                      alwaysIncludeSemantics: true,
                      child: child,
                    ),
                  ),
                ),
              );
            },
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
    if (branch != widget.navigationShell.currentIndex &&
        _topBarScrolled.value) {
      _topBarScrolled.value = false;
    }
    widget.navigationShell.goBranch(
      branch,
      initialLocation: branch == widget.navigationShell.currentIndex,
    );
  }

  void _openNowPlaying() {
    context.push('/music/now-playing');
  }
}

/// 顶栏：Home 为透明悬浮双圆钮（滚动滚走大时钟后左上平滑显现紧凑时钟/天气，永不模糊遮底）；
/// 其余三空间内容滚入顶栏下方后触发 24px 毛玻璃洗底。
class _MobileTopBar extends ConsumerWidget {
  const _MobileTopBar({
    required this.branch,
    required this.compactHeight,
    required this.hideTrailingActions,
    required this.scrolledNotifier,
    required this.homeCompactNotifier,
  });

  final int branch;
  final bool compactHeight;
  final bool hideTrailingActions;
  final ValueNotifier<bool> scrolledNotifier;
  final ValueNotifier<_HomeCompactClockData> homeCompactNotifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isHome = branch == MobileNavigationConfig.portalBranch;
    final title = _title(l10n);
    final subtitle = _subtitle(l10n);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final narrow = viewportWidth <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;
    final mediaTop = MediaQuery.paddingOf(context).top;
    final extraTopPad = compactHeight ? 8.0 : math.max(0.0, 20.0 - mediaTop);
    final baseHeight = compactHeight ? 60.0 : 64.0 + extraTopPad;
    final topBarMaxWidth =
        ResponsiveBreakpoints.showsTabletRail(viewportWidth)
            ? double.infinity
            : (viewportWidth >= ResponsiveBreakpoints.tabletRailStart
                ? 880.0
                : MobileLayoutTokens.chromeMaxWidth);
    return ValueListenableBuilder<bool>(
      valueListenable: scrolledNotifier,
      builder: (context, scrolled, _) {
        Widget rowContent(BuildContext rowContext) {
          final env = rowContext.env;
          return Row(
            children: [
              if (!isHome) ...[
                Expanded(
                  child: AnimatedSwitcher(
                    duration: MotionToken.reduced(
                      context,
                      MotionToken.spaceSwitch,
                    ),
                    switchInCurve: MotionToken.easeOutMobile,
                    switchOutCurve: MotionToken.mobileExitCurve,
                    layoutBuilder: excludeExitingSemanticsStack,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        alwaysIncludeSemantics: true,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.14),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Align(
                      key: ValueKey<String>('$title|$subtitle'),
                      alignment: Alignment.centerLeft,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: env.ink,
                              fontSize: AppTypography.titleLarge,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              height: 1.1,
                            ),
                          ),
                          if (!narrow)
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: env.inkMuted,
                                fontSize: AppTypography.labelSmall,
                                height: 1.4,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: IgnorePointer(
                    child:
                        compactHeight
                            ? const SizedBox.shrink()
                            : ValueListenableBuilder<_HomeCompactClockData>(
                              valueListenable: homeCompactNotifier,
                              builder: (context, data, _) {
                                return _HomeCompactClockHeader(data: data);
                              },
                            ),
                  ),
                ),
              ],
              // 平板左侧导轨底部（含横屏与竖屏）已承载搜索与账户入口，顶栏右侧不再重复渲染；
              // 仅在底栏模式或手机横屏紧凑轨（无底部动作）下保留顶栏入口。
              if (!hideTrailingActions) ...[
                _GlassCircleButton(
                  tooltip: l10n.searchTitle,
                  icon: OmniIcons.search,
                  iconSize: 20,
                  onTap: () => unawaited(rowContext.push('/search')),
                ),
                const SizedBox(width: 12),
                const MobileAccountAvatar(),
              ],
            ],
          );
        }

        final Widget bar = SafeArea(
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
                    8,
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
        // Home 页顶栏按原型永远保持透明悬浮，不套背景装饰盒；其他空间滚动后经
        // MobileScrolledBarChrome 300ms 平滑过渡到毛玻璃或 Solid 实底。
        if (isHome) {
          return bar;
        }
        return MobileScrolledBarChrome(scrolled: scrolled, child: bar);
      },
    );
  }

  String _title(AppLocalizations l10n) {
    return switch (branch) {
      MobileNavigationConfig.libraryBranch => l10n.mobileNavLibrary,
      MobileNavigationConfig.readerBranch => l10n.mobileNavReader,
      _ => l10n.mobileNavFiles,
    };
  }

  String _subtitle(AppLocalizations l10n) {
    return switch (branch) {
      MobileNavigationConfig.libraryBranch => l10n.mobileSpaceLibrarySubtitle,
      MobileNavigationConfig.readerBranch => l10n.mobileSpaceReaderSubtitle,
      _ => l10n.mobileSpaceFilesSubtitle,
    };
  }
}

/// Home 顶栏滚动接管态（`.home-compact`）：Instrument Serif 时钟 + 天气摘要从上轻淡入。
class _HomeCompactClockHeader extends StatelessWidget {
  const _HomeCompactClockHeader({required this.data});

  final _HomeCompactClockData data;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final visible = data.compact && data.timeLabel.isNotEmpty;
    return AnimatedSlide(
      offset: visible ? Offset.zero : const Offset(0, -0.22),
      duration: MotionToken.reduced(context, MotionToken.pageSwitch),
      curve: MotionToken.easeOutMobile,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        alwaysIncludeSemantics: true,
        duration: MotionToken.reduced(context, MotionToken.pageSwitch),
        curve: MotionToken.easeOutMobile,
        child: ExcludeSemantics(
          excluding: !visible,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              MediaQuery.withNoTextScaling(
                child: Text(
                  data.timeLabel,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.compactClock,
                    height: 1.0,
                    letterSpacing: -1,
                    color: env.ink,
                  ),
                ),
              ),
              if (data.weatherLabel.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    data.weatherLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      fontWeight: FontWeight.w600,
                      color: env.inkMuted,
                    ),
                  ),
                ),
              ],
            ],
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
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.90,
        onTap: onTap,
        child: ClipOval(
          child: MobileEnvBlur(
            sigma: 16,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: context.env.iconButtonGlass,
                shape: BoxShape.circle,
                border: Border.all(color: context.env.line10),
              ),
              child: Center(
                child: OmniIcon(
                  icon: icon,
                  size: iconSize,
                  color: context.env.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
