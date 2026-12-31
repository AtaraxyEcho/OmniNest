import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_backdrop_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_tone_sampler.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_video_session.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';

/// 统一桌面壁纸范围判断，让常规工作区与沉浸路由切换到壁纸时使用同一条路由规则。
bool desktopBackdropAppliesToRoute(DesktopBackdropScope scope, String path) {
  if (scope == DesktopBackdropScope.everywhere) {
    return true;
  }
  final routePath = Uri.tryParse(path)?.path ?? path.split('?').first;
  if (scope == DesktopBackdropScope.homeOnly) {
    return routePath == DesktopRoutes.home;
  }
  return routePath == DesktopRoutes.home ||
      routePath.startsWith('${DesktopRoutes.music}/') ||
      routePath == DesktopRoutes.music;
}

/// 判断指定页面是否实际绘制壁纸，以便页面底色让出壁纸层。
bool desktopBackdropVisibleForRoute(WidgetRef ref, String path) {
  final configured = ref.watch(
    appBackdropControllerProvider.select(
      (async) => async.asData?.value.hasActiveBackdrop ?? false,
    ),
  );
  if (!configured) {
    return false;
  }
  return desktopBackdropAppliesToRoute(
    ref.watch(desktopBackdropScopeProvider),
    path,
  );
}

/// 桌面工作区的壁纸层（样例 `BackdropView.tsx` 的 `BackdropLayer`）。
///
/// 只在「已启用 + 选中素材可访问 + 当前页面在作用范围内」时铺满窗口；
/// 切出壁纸作用域时通过 `Offstage` 保活，并将 `player.pause()` 延后 1 帧到
/// `addPostFrameCallback` 执行，避免与切页首帧 D3D11 光栅化抢锁。
class DesktopBackdropLayer extends ConsumerStatefulWidget {
  const DesktopBackdropLayer({
    required this.path,
    this.suppressed = false,
    this.pauseOnly = false,
    super.key,
  });

  /// 当前工作区路径，用于判定「首页与音乐」范围。
  final String path;

  /// 当前是否被沉浸路由（播放页、查看器、阅读器等）覆盖；置真时隐藏并暂停解码。
  final bool suppressed;

  /// 仅暂停视频/动态壁纸解码但保持画面不离屏隐藏：用于半透明渐入的照片查看器，
  /// 避免在黑幕尚未淡入的第 0 帧直接把壁纸撤掉造成整屏黑闪。
  final bool pauseOnly;

  @override
  ConsumerState<DesktopBackdropLayer> createState() =>
      _DesktopBackdropLayerState();
}

class _DesktopBackdropLayerState extends ConsumerState<DesktopBackdropLayer> {
  static const Duration _scrollResumeDelay = Duration(milliseconds: 180);

  bool? _effectiveActive;
  int _pauseScheduleSeq = 0;
  bool _modalOpen = desktopModalOpenCountNotifier.value > 0;
  bool _scrollPaused = DesktopScrollMotion.isWheelScrolling;
  Timer? _scrollResumeTimer;

  @override
  void initState() {
    super.initState();
    desktopModalOpenCountNotifier.addListener(_onModalCountChanged);
    DesktopScrollMotion.wheelScrollingListenable.addListener(
      _onScrollMotionChanged,
    );
  }

  @override
  void dispose() {
    _scrollResumeTimer?.cancel();
    desktopModalOpenCountNotifier.removeListener(_onModalCountChanged);
    DesktopScrollMotion.wheelScrollingListenable.removeListener(
      _onScrollMotionChanged,
    );
    super.dispose();
  }

  void _onScrollMotionChanged() {
    if (!mounted) {
      return;
    }
    if (DesktopScrollMotion.isWheelScrolling) {
      _scrollResumeTimer?.cancel();
      _scrollResumeTimer = null;
      if (!_scrollPaused) {
        _setScrollPausedSafe(true);
      }
      return;
    }
    _scrollResumeTimer?.cancel();
    _scrollResumeTimer = Timer(_scrollResumeDelay, () {
      if (!mounted || DesktopScrollMotion.isWheelScrolling) {
        return;
      }
      if (_scrollPaused) {
        _setScrollPausedSafe(false);
      }
    });
  }

  void _setScrollPausedSafe(bool value) {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollPaused != value) {
          setState(() => _scrollPaused = value);
        }
      });
      return;
    }
    setState(() => _scrollPaused = value);
  }

  void _onModalCountChanged() {
    final next = desktopModalOpenCountNotifier.value > 0;
    if (next == _modalOpen || !mounted) {
      return;
    }
    // 弹层可能在 build/dispose 期间同步增减计数，延后到微任务/帧后再刷新状态。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final current = desktopModalOpenCountNotifier.value > 0;
      if (current != _modalOpen) {
        setState(() => _modalOpen = current);
      }
    });
  }

  void _syncActiveState(bool desiredActive, {bool immediatePause = false}) {
    final current = _effectiveActive;
    if (current == null) {
      _effectiveActive = desiredActive;
      return;
    }
    if (desiredActive) {
      // 从非壁纸页切入壁纸作用域（如切入 /music）时，延后 1 帧再唤醒视频/动态壁纸解码，
      // 避免与目标页首帧布局/封面解码和 D3D11 光栅化争抢渲染线程。
      if (!current) {
        final seq = ++_pauseScheduleSeq;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || seq != _pauseScheduleSeq) {
            return;
          }
          if (_effectiveActive != true) {
            setState(() => _effectiveActive = true);
          }
        });
        return;
      }
      _pauseScheduleSeq++;
      _effectiveActive = true;
      return;
    }
    if (immediatePause) {
      // 沉浸页（如全屏音乐播放页）可能挂载独立壁纸视图或全屏视频，立即让出解码会话。
      _pauseScheduleSeq++;
      _effectiveActive = false;
      return;
    }
    if (current) {
      // 切出壁纸作用域时延后 1 帧再把 active 置 false（触发 player.pause()），
      // 避免与新页面首帧 D3D11 光栅化争抢渲染线程锁。
      final seq = ++_pauseScheduleSeq;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || seq != _pauseScheduleSeq) {
          return;
        }
        if (_effectiveActive != false) {
          setState(() => _effectiveActive = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 窗口最小化后 Windows 会停掉 vsync，不经过帧尾回调，直接同步到视频会话触发休眠倒计时。
    ref.listen<bool>(
      windowChromeControllerProvider.select((s) => s.isMinimized),
      (_, minimized) {
        ref
            .read(appBackdropVideoSessionProvider.notifier)
            .setWindowMinimized(minimized);
      },
    );
    final state = ref.watch(appBackdropControllerProvider).asData?.value;
    if (state == null || !state.hasActiveBackdrop) {
      _pauseScheduleSeq++;
      _effectiveActive = false;
      return const SizedBox.shrink();
    }
    final asset = state.selectedBackdrop;
    if (asset == null) {
      _pauseScheduleSeq++;
      _effectiveActive = false;
      return const SizedBox.shrink();
    }
    final inScope = desktopBackdropAppliesToRoute(
      ref.watch(desktopBackdropScopeProvider),
      widget.path,
    );
    final inkPref = ref.watch(desktopBackdropInkProvider);
    final tone =
        ref.watch(appBackdropToneProvider).asData?.value ??
        BackdropVisualTone.darkDefault;
    final useLightInk = switch (inkPref) {
      DesktopBackdropInk.light => true,
      DesktopBackdropInk.dark => false,
      DesktopBackdropInk.auto => tone.isOverallDark,
    };
    final motionAllowed =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final isMinimized = ref.watch(
      windowChromeControllerProvider.select((s) => s.isMinimized),
    );
    final visible = inScope && !widget.suppressed;
    // 桌面弹层打开、活跃滚轮滚动或半透明查看器覆盖时暂停 4K 动态壁纸解码，
    // 保持末帧可见不撤层：既释放核显视频解码/纹理上传带宽，又彻底避免画面黑闪。
    final desiredActive =
        visible &&
        !widget.pauseOnly &&
        !_scrollPaused &&
        motionAllowed &&
        routeCurrent &&
        !isMinimized &&
        !_modalOpen;
    _syncActiveState(
      desiredActive,
      immediatePause: widget.suppressed || _scrollPaused,
    );

    // 切出壁纸作用域时不再返回空盒子：那样会把 AppBackdropSurface 连同
    // media_kit 的视频纹理整棵树卸载，点回首页再从零挂载，跨栏那一下的
    // 顿挫就来自这里。改由 Offstage 保活（0 绘制、0 命中），外层包裹
    // ExcludeSemantics 防止装饰壁纸节点污染 Windows AXTree。
    return ExcludeSemantics(
      child: Offstage(
        offstage: !visible,
        child: KeyedSubtree(
          key: const ValueKey('desktop-backdrop'),
          child: AppBackdropSurface(
            asset: asset,
            settings: state.settings,
            policy: AppBackdropPolicy(
              scene: AppBackdropScene.work,
              visible: true,
              playbackMode: AppBackdropPlaybackMode.continuous,
              readabilityMode: AppBackdropReadabilityMode.content,
              motionAllowed: motionAllowed,
            ),
            // 桌面给 0：环境档的 sigma 是移动壳层语义，压到实底前景页上会沿
            // 边界出现对角亮缝（`app_backdrop_surface.dart` 的既有结论）。
            environmentBlurSigma: 0,
            active: _effectiveActive ?? desiredActive,
            darkDimOnly: useLightInk,
            dimColorOverride:
                useLightInk
                    ? DesktopPalette.backdropDimDark
                    : DesktopPalette.backdropDimLight,
          ),
        ),
      ),
    );
  }
}

/// 桌面顶边羽化带专用的只读壁纸镜像：与 [DesktopBackdropLayer] 共享完全一致的
/// 素材、暗化与模糊参数，供 [DesktopContentTopFade] 按窗口坐标裁切绘出顶边羽化，
/// 彻底摆脱整屏 `ShaderMaskLayer` 离屏隔离导致滚动后卡片磨砂透明化的全局问题。
class DesktopBackdropMirror extends ConsumerWidget {
  const DesktopBackdropMirror({required this.path, super.key});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final state = ref.watch(appBackdropControllerProvider).asData?.value;
    final asset = state?.selectedBackdrop;
    if (state == null || !state.hasActiveBackdrop || asset == null) {
      return ColoredBox(color: skin.bg);
    }
    final inScope = desktopBackdropAppliesToRoute(
      ref.watch(desktopBackdropScopeProvider),
      path,
    );
    if (!inScope) {
      return ColoredBox(color: skin.bg);
    }
    final inkPref = ref.watch(desktopBackdropInkProvider);
    final tone =
        ref.watch(appBackdropToneProvider).asData?.value ??
        BackdropVisualTone.darkDefault;
    final useLightInk = switch (inkPref) {
      DesktopBackdropInk.light => true,
      DesktopBackdropInk.dark => false,
      DesktopBackdropInk.auto => tone.isOverallDark,
    };
    final motionAllowed =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return ColoredBox(
      color: skin.bg,
      child: AppBackdropSurface(
        asset: asset,
        settings: state.settings,
        policy: AppBackdropPolicy(
          scene: AppBackdropScene.work,
          visible: true,
          playbackMode: AppBackdropPlaybackMode.continuous,
          readabilityMode: AppBackdropReadabilityMode.content,
          motionAllowed: motionAllowed,
        ),
        environmentBlurSigma: 0,
        active: false,
        darkDimOnly: useLightInk,
        dimColorOverride:
            useLightInk
                ? DesktopPalette.backdropDimDark
                : DesktopPalette.backdropDimLight,
        passiveMirror: true,
      ),
    );
  }
}
