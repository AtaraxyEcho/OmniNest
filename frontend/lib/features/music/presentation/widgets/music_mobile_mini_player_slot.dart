import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/theme/track_hue_color.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_floating_glass_chrome.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';

/// 应用级移动端壳层使用的光学液态玻璃迷你播放条（对齐样例 `home_optical_liquid_glass.html`）。
///
/// - 卡片：24dp 圆角 + 12/8 内边距 + 40dp 封面（12 圆角、外细环），不使用强调色；
/// - 播放态：封面抬升并加深投影、标题右侧三条均衡器、卡片底缘外侧的环境光晕；
/// - 播控：无框图标钮，按压时泛起一圈柔光晕，松开后向外扩散；整卡只随「下一首」轻微倾斜；
/// - 进度：贴卡片底缘的渐隐细轨（无滑块），纯展示，不接收指针；
/// - 手势：水平跟手拖拽切上下曲（旧曲划出、新曲自对侧涌入），上滑展开全屏播控。
class MusicMobileMiniPlayerSlot extends ConsumerStatefulWidget {
  const MusicMobileMiniPlayerSlot({
    required this.onOpenPlayer,
    this.solidChrome = false,
    this.maxWidth = MobileLayoutTokens.chromeMaxWidth,
    this.outerPadding = const EdgeInsets.fromLTRB(16, 0, 16, 8),
    this.onVisibilityChanged,
    super.key,
  });

  final VoidCallback onOpenPlayer;
  final bool solidChrome;
  final double maxWidth;
  final EdgeInsetsGeometry outerPadding;
  final ValueChanged<bool>? onVisibilityChanged;

  @override
  ConsumerState<MusicMobileMiniPlayerSlot> createState() =>
      _MusicMobileMiniPlayerSlotState();
}

class _MusicMobileMiniPlayerSlotState
    extends ConsumerState<MusicMobileMiniPlayerSlot>
    with SingleTickerProviderStateMixin {
  /// 水平滑切的可视状态：位移与不透明度由单个控制器按阶段插值。
  late final AnimationController _swipeAnim;
  final ValueNotifier<({double dx, double opacity})> _swipeVisual =
      ValueNotifier<({double dx, double opacity})>((dx: 0.0, opacity: 1.0));
  ({double dx, double opacity}) _swipeFrom = (dx: 0.0, opacity: 1.0);
  ({double dx, double opacity}) _swipeTo = (dx: 0.0, opacity: 1.0);
  double _rawSwipeDx = 0.0;
  bool _swiping = false;
  int _swipeGeneration = 0;

  /// 播控按压期间整卡倾斜（样例 `.is-pressing-right`，只跟随「下一首」）。
  bool _pressing = false;
  Timer? _pressTimer;

  bool? _lastReportedVisible;
  MusicAudioPlayback? _boundPlayer;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  // 播控进度仅驱动底缘 2.5px 进度条，禁止 8Hz setState 重建整块 BackdropFilter 玻璃。
  final ValueNotifier<double> _progress = ValueNotifier<double>(0.0);
  DateTime _lastPaint = DateTime.fromMillisecondsSinceEpoch(0);
  bool _syncScheduled = false;

  void _updateProgressValue() {
    final next =
        _duration.inMilliseconds <= 0
            ? 0.0
            : (_position.inMilliseconds / _duration.inMilliseconds).clamp(
              0.0,
              1.0,
            );
    if (_progress.value != next) {
      _progress.value = next;
    }
  }

  @override
  void initState() {
    super.initState();
    _swipeAnim = AnimationController(
      vsync: this,
      duration: MotionToken.opticalSwipeIn,
    )..addListener(_onSwipeTick);
    _bindPlayer(ref.read(musicPlaybackSessionProvider).player);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scheduleSync();
      }
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _pressTimer?.cancel();
    _swipeAnim
      ..removeListener(_onSwipeTick)
      ..dispose();
    _swipeVisual.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _notifyVisibility(bool visible) {
    if (_lastReportedVisible == visible || widget.onVisibilityChanged == null) {
      return;
    }
    _lastReportedVisible = visible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onVisibilityChanged?.call(visible);
      }
    });
  }

  void _onSwipeTick() {
    final t = MotionToken.opticalSwipeCurve.transform(_swipeAnim.value);
    final opacityT = Curves.ease.transform(_swipeAnim.value);
    _swipeVisual.value = (
      dx: _swipeFrom.dx + (_swipeTo.dx - _swipeFrom.dx) * t,
      opacity:
          _swipeFrom.opacity +
          (_swipeTo.opacity - _swipeFrom.opacity) * opacityT,
    );
  }

  /// 样例 `switchTrack`：旧曲向反方向划出 26dp 并淡出，140ms 后换曲并自对侧涌入。
  Future<void> _commitSwipe({required bool next}) async {
    final generation = ++_swipeGeneration;
    final dir = next ? 1.0 : -1.0;
    final reduced = MotionToken.prefersReduced(context);
    if (!reduced) {
      _swipeFrom = _swipeVisual.value;
      _swipeTo = (dx: -dir * _swipeOffset, opacity: 0.0);
      _swipeAnim.duration = MotionToken.opticalSwipeOut;
      await _swipeAnim.forward(from: 0.0);
      if (!mounted || generation != _swipeGeneration) {
        return;
      }
    }
    await _runCommand(
      next ? () => _controller.nextTrack() : () => _controller.previousTrack(),
    );
    if (!mounted || generation != _swipeGeneration) {
      return;
    }
    if (reduced) {
      _swipeVisual.value = (dx: 0.0, opacity: 1.0);
      return;
    }
    _swipeFrom = (dx: dir * _swipeOffset, opacity: 0.0);
    _swipeTo = (dx: 0.0, opacity: 1.0);
    _swipeAnim.duration = MotionToken.opticalSwipeIn;
    unawaited(_swipeAnim.forward(from: 0.0));
  }

  void _animateSwipeToRest() {
    final current = _swipeVisual.value;
    if (MotionToken.prefersReduced(context)) {
      _swipeAnim.stop();
      _swipeVisual.value = (dx: 0.0, opacity: 1.0);
      return;
    }
    _swipeFrom = current;
    _swipeTo = (dx: 0.0, opacity: 1.0);
    _swipeAnim.duration = MotionToken.opticalSwipeIn;
    unawaited(_swipeAnim.forward(from: 0.0));
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _swipeGeneration++;
    _swipeAnim.stop();
    _rawSwipeDx = 0.0;
    if (!_swiping) {
      setState(() => _swiping = true);
    }
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    _rawSwipeDx += details.delta.dx;
    // 样例：位移按 0.48 阻尼跟手，淡出按原始位移 140dp 线性衰减并保底 0.35。
    final fade = math.max(0.35, 1.0 - _rawSwipeDx.abs() / 140.0);
    _swipeVisual.value = (dx: _rawSwipeDx * 0.48, opacity: fade);
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final rawDx = _rawSwipeDx;
    _rawSwipeDx = 0.0;
    if (_swiping) {
      setState(() => _swiping = false);
    }
    if (rawDx.abs() < _swipeCommitDistance) {
      _animateSwipeToRest();
      return;
    }
    OmniHaptic.tap();
    unawaited(_commitSwipe(next: rawDx < 0));
  }

  void _onHorizontalDragCancel() {
    _rawSwipeDx = 0.0;
    if (_swiping) {
      setState(() => _swiping = false);
    }
    _animateSwipeToRest();
  }

  /// 样例只让「下一首」带整卡倾斜（`triggerPlayerTap(nextBtn, 'is-nudging', true)`）。
  void _onControlPressed({required bool tilt}) {
    if (!tilt) {
      return;
    }
    _pressTimer?.cancel();
    setState(() => _pressing = true);
    _pressTimer = Timer(MotionToken.opticalMiniPressHold, () {
      if (mounted) {
        setState(() => _pressing = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(
      musicPlaybackSessionProvider.select((session) => session.player),
    );
    if (!identical(_boundPlayer, player)) {
      _bindPlayer(player);
    }
    ref.listen<(String?, String?, bool)>(
      musicCenterControllerProvider.select((async) {
        final value = async.asData?.value;
        return (
          value?.currentItem?.playableKey,
          value?.playbackPlan?.url,
          value?.isPlaying ?? false,
        );
      }),
      (_, _) => _scheduleSync(),
    );
    final (track, playing) = ref.watch(
      musicCenterControllerProvider.select((async) {
        final center = async.asData?.value;
        return (
          center?.currentItem?.track ?? center?.activeTrack,
          center?.isPlaying == true,
        );
      }),
    );
    final visible = track != null;
    _notifyVisibility(visible);
    if (!visible) {
      return _visibilityTransition(
        visible: false,
        child: const SizedBox.shrink(),
      );
    }

    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.width > viewport.height &&
        viewport.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight;
    final tabletChrome = ResponsiveBreakpoints.isTabletViewport(viewport);
    final wideTablet =
        tabletChrome && viewport.width >= ResponsiveBreakpoints.wide;
    final artSize =
        tabletChrome
            ? (wideTablet
                ? MobileLayoutTokens.miniPlayerTabletWideArtworkSize
                : MobileLayoutTokens.miniPlayerTabletArtworkSize)
            : (shortLandscape
                ? MobileLayoutTokens.miniPlayerShortLandscapeArtworkSize
                : MobileLayoutTokens.miniPlayerArtworkSize);
    final controlSize =
        tabletChrome
            ? MobileLayoutTokens.miniPlayerTabletControlSize
            : MobileLayoutTokens.miniPlayerControlSize;
    final titleSize =
        wideTablet
            ? AppTypography.miniPlayerTabletWideTitle
            : (tabletChrome
                ? AppTypography.bodyLarge
                : AppTypography.bodyMedium);

    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final opaque =
        widget.solidChrome ||
        LowPerfScope.isLowPerf(context) ||
        MediaQuery.highContrastOf(context);
    final backdrop = BackdropVisualScope.of(context);
    final lightOnDarkBackdrop =
        !opaque &&
        env.brightness == Brightness.light &&
        backdrop.shouldUseLightInkOnBottom(env);
    final tokens = MobileOpticalGlassTokens.resolve(
      env.brightness,
      lightOnDarkBackdrop: lightOnDarkBackdrop,
      solid: widget.solidChrome,
    );
    // 样例按曲目给 `--player-ambient`：这里取后端回填的曲目色相，缺省回落主题强调色。
    final ambient = trackHueColor(track.hue, env.accent);

    // 样例 `#mini-track-swipe`：仅封面与文案随横滑/切歌平移淡出，右侧播控钮始终静止。
    final trackSwipeContent = Row(
      children: [
        SizedBox.square(
          dimension: artSize,
          child: AnimatedContainer(
            duration: MotionToken.reduced(
              context,
              playing
                  ? MotionToken.opticalCoverLift
                  : MotionToken.opticalCoverRest,
            ),
            curve:
                playing
                    ? MotionToken.opticalCoverLiftCurve
                    : MotionToken.opticalCoverRestCurve,
            transformAlignment: Alignment.center,
            transform:
                Matrix4.identity()
                  ..translateByDouble(0.0, playing ? -0.5 : 0.0, 0.0, 1.0)
                  ..scaleByDouble(
                    playing ? 1.02 : 0.92,
                    playing ? 1.02 : 0.92,
                    1.0,
                    1.0,
                  ),
            child: RepaintBoundary(
              child: Hero(
                tag: 'music-now-playing-cover-${track.id}',
                flightShuttleBuilder: (
                  flightContext,
                  animation,
                  flightDirection,
                  fromHeroContext,
                  toHeroContext,
                ) {
                  return AnimatedBuilder(
                    animation: animation,
                    builder: (context, child) {
                      final r =
                          MobileLayoutTokens.miniPlayerArtworkRadius +
                          (28.0 - MobileLayoutTokens.miniPlayerArtworkRadius) *
                              animation.value;
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(r),
                        child: child,
                      );
                    },
                    child: MusicDeckArtwork(
                      title: track.title,
                      imageUrl: track.coverUrl ?? track.listCoverUrl,
                      borderRadius: 0,
                    ),
                  );
                },
                child: _MiniCoverArt(
                  title: track.title,
                  imageUrl: track.listCoverUrl,
                  ring: tokens.coverRing,
                  playing: playing,
                  shadow:
                      playing
                          ? tokens.coverPlayingShadows.first
                          : tokens.coverRestShadows.first,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: MobileLayoutTokens.miniPlayerPaddingHorizontal),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.ink,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w600,
                        // 样例 `#mini-track-title` 写死 650 与 -0.01em。
                        fontVariations: const [FontVariation('wght', 650)],
                        letterSpacing: -0.01 * titleSize,
                        shadows: tokens.inkShadows,
                        height: 16 / 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MiniEqualizer(playing: playing, color: tokens.ink),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                track.artistName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.inkVariant,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.1,
                  shadows: tokens.inkShadows,
                  height: 15 / 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final controlsRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _OpticalCtrlButton(
          size: controlSize,
          tokens: tokens,
          tooltip: playing ? l10n.musicPause : l10n.musicPlay,
          icon: playing ? Icons.pause : Icons.play_arrow,
          onTap: () {
            OmniHaptic.tap();
            _onControlPressed(tilt: false);
            unawaited(_runCommand(_controller.togglePlayback));
          },
        ),
        const SizedBox(width: 4),
        _OpticalCtrlButton(
          size: controlSize,
          tokens: tokens,
          nudge: true,
          tooltip: l10n.coreNext,
          icon: Icons.skip_next,
          onTap: () {
            OmniHaptic.tap();
            _onControlPressed(tilt: true);
            unawaited(_commitSwipe(next: true));
          },
        ),
      ],
    );

    final content = Semantics(
      container: true,
      label: '${track.title}, ${track.artistName}',
      child: Padding(
        padding: widget.outerPadding,
        // 平板宽度下浮卡限宽居中，与底栏 tab 组同宽，避免整屏拉伸。
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxWidth),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // 样例仅支持上滑展开全屏播控。
              onVerticalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity < -240) {
                  widget.onOpenPlayer();
                }
              },
              child: AnimatedContainer(
                duration: MotionToken.reduced(
                  context,
                  MotionToken.opticalMiniPress,
                ),
                curve: MotionToken.opticalMiniPressCurve,
                transformAlignment: Alignment.center,
                transform:
                    _pressing
                        ? (Matrix4.identity()
                          // CSS `perspective(600px) rotateY(1.4deg)`：右缘向屏内压低。
                          ..setEntry(3, 2, -1 / 600)
                          ..rotateY(1.4 * math.pi / 180)
                          ..scaleByDouble(0.988, 0.988, 1.0, 1.0))
                        : Matrix4.identity(),
                child: MobileFloatingGlassChrome(
                  borderRadius: MobileLayoutTokens.miniPlayerRadius,
                  solid: widget.solidChrome,
                  miniPlayer: true,
                  lifted: _pressing,
                  // 仅在非低性能、非高对比且非实底时挂载 SDF 折射着色器，避免低性能态空载 shader。
                  refract: !opaque,
                  ambientTint: ambient,
                  child: Stack(
                    children: [
                      // 样例 `.mini-player-glass::after` 位于 `overflow-hidden` 卡内底缘，
                      // Solid 模式下严格隐藏（refglass.css:268），玻璃模式下贴封面下方柔和泛光。
                      if (!widget.solidChrome)
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: -10,
                          height: 22,
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: _AmbientGlow(
                                color: ambient,
                                opacity: tokens.ambientOpacity,
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal:
                              MobileLayoutTokens.miniPlayerPaddingHorizontal,
                          vertical:
                              MobileLayoutTokens.miniPlayerPaddingVertical,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                dragStartBehavior: DragStartBehavior.down,
                                onTap: widget.onOpenPlayer,
                                onHorizontalDragStart: _onHorizontalDragStart,
                                onHorizontalDragUpdate: _onHorizontalDragUpdate,
                                onHorizontalDragEnd: _onHorizontalDragEnd,
                                onHorizontalDragCancel: _onHorizontalDragCancel,
                                child: ValueListenableBuilder<
                                  ({double dx, double opacity})
                                >(
                                  valueListenable: _swipeVisual,
                                  child: trackSwipeContent,
                                  builder: (context, swipe, child) {
                                    return Transform.translate(
                                      offset: Offset(swipe.dx, 0),
                                      child: Opacity(
                                        opacity: swipe.opacity,
                                        alwaysIncludeSemantics: true,
                                        child: child,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(
                              width:
                                  MobileLayoutTokens
                                      .miniPlayerPaddingHorizontal,
                            ),
                            controlsRow,
                          ],
                        ),
                      ),
                      Positioned(
                        left: MobileLayoutTokens.miniPlayerProgressInset,
                        right: MobileLayoutTokens.miniPlayerProgressInset,
                        bottom: 0,
                        height: MobileLayoutTokens.miniPlayerProgressHeight,
                        // 样例把进度轨改成被动指示：`pointer-events: none` + `aria-hidden`。
                        child: ExcludeSemantics(
                          child: IgnorePointer(
                            child: ValueListenableBuilder<double>(
                              valueListenable: _progress,
                              builder:
                                  (context, progressValue, _) =>
                                      _OpticalProgressTrack(
                                        value: progressValue,
                                        trackColors: tokens.progressTrackColors,
                                        fillColors: tokens.progressFillColors,
                                      ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return _visibilityTransition(visible: true, child: content);
  }

  Widget _visibilityTransition({required bool visible, required Widget child}) {
    return AnimatedSwitcher(
      duration: MotionToken.reduced(context, MotionToken.normal),
      switchInCurve: MotionToken.easeOutMobile,
      switchOutCurve: MotionToken.easeInMobile,
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: (transitionChild, animation) {
        final offset = Tween<Offset>(
          begin: const Offset(0, 0.30),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child: SlideTransition(position: offset, child: transitionChild),
        );
      },
      child:
          visible
              ? KeyedSubtree(
                key: const ValueKey('mini-player-visible'),
                child: child,
              )
              : const SizedBox.shrink(key: ValueKey('mini-player-hidden')),
    );
  }

  MusicCenterController get _controller {
    return ref.read(musicCenterControllerProvider.notifier);
  }

  void _bindPlayer(MusicAudioPlayback player) {
    if (identical(_boundPlayer, player)) {
      return;
    }
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _boundPlayer = player;
    _position = player.state.position;
    _duration = player.state.duration;
    _updateProgressValue();
    _positionSubscription = player.stream.position.listen((position) {
      final now = DateTime.now();
      if (now.difference(_lastPaint) < const Duration(milliseconds: 120)) {
        return;
      }
      _lastPaint = now;
      _position = position;
      if (mounted) {
        _updateProgressValue();
      }
    });
    _durationSubscription = player.stream.duration.listen((duration) {
      if (duration != _duration) {
        _duration = duration;
        if (mounted) {
          _updateProgressValue();
        }
      }
    });
  }

  Future<void> _runCommand(Future<void> Function() command) async {
    try {
      await command();
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      showOmniFeedback(
        context,
        failureToast(l10n, l10n.musicPlaybackError, error),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  void _scheduleSync() {
    if (_syncScheduled) {
      return;
    }
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) {
        return;
      }
      unawaited(
        ref.read(musicPlaybackSessionProvider.notifier).syncFromCenterState(),
      );
    });
  }
}

/// 样例横滑切歌的提交阈值与划出/涌入位移（`switchTrack` 的 ±34 / ±26）。
const double _swipeCommitDistance = 34;
const double _swipeOffset = 26;

/// 迷你条封面：40dp 方形 + 12dp 圆角 + 1px 外细环，播放态平滑过渡到更深投影。
class _MiniCoverArt extends StatelessWidget {
  const _MiniCoverArt({
    required this.title,
    required this.imageUrl,
    required this.ring,
    required this.playing,
    required this.shadow,
  });

  final String title;
  final String? imageUrl;
  final Color ring;
  final bool playing;
  final BoxShadow shadow;

  @override
  Widget build(BuildContext context) {
    const radius = MobileLayoutTokens.miniPlayerArtworkRadius;
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: MusicDeckArtwork(
        title: title,
        imageUrl: imageUrl,
        borderRadius: 0,
      ),
    );
    return TweenAnimationBuilder<BoxShadow?>(
      tween: _BoxShadowTween(end: shadow),
      duration: MotionToken.reduced(
        context,
        playing
            ? MotionToken.opticalCoverShadowLift
            : MotionToken.opticalCoverShadowRest,
      ),
      curve:
          playing
              ? MotionToken.opticalGlideCurve
              : MotionToken.opticalCoverRestCurve,
      child: art,
      builder: (context, currentShadow, child) {
        return CustomPaint(
          painter: MobileGlassOuterShadowPainter(
            radius: radius,
            // 按 CSS `box-shadow` 叠层规范：1dp 细环置首项以落于投影之上。
            shadows: [
              BoxShadow(color: ring, spreadRadius: 1),
              if (currentShadow != null) currentShadow,
            ],
          ),
          child: child,
        );
      },
    );
  }
}

class _BoxShadowTween extends Tween<BoxShadow?> {
  _BoxShadowTween({required super.end}) : super(begin: null);

  @override
  BoxShadow? lerp(double t) => BoxShadow.lerp(begin, end, t);
}

/// 标题右侧的三条均衡器（样例 `.mini-eq`）：播放态显形并各自按 780/620/860ms 交替脉冲。
class _MiniEqualizer extends StatefulWidget {
  const _MiniEqualizer({required this.playing, required this.color});

  final bool playing;
  final Color color;

  @override
  State<_MiniEqualizer> createState() => _MiniEqualizerState();
}

class _MiniEqualizerState extends State<_MiniEqualizer>
    with TickerProviderStateMixin {
  static const List<Duration> _periods = <Duration>[
    MotionToken.opticalEqPulseA,
    MotionToken.opticalEqPulseB,
    MotionToken.opticalEqPulseC,
  ];
  static const List<Duration> _delays = <Duration>[
    Duration.zero,
    MotionToken.opticalEqPulseDelayB,
    MotionToken.opticalEqPulseDelayC,
  ];

  late final List<AnimationController> _bars;
  final List<Timer> _delayTimers = <Timer>[];

  @override
  void initState() {
    super.initState();
    _bars = <AnimationController>[
      for (final period in _periods)
        AnimationController(vsync: this, duration: period),
    ];
    _sync();
  }

  @override
  void didUpdateWidget(_MiniEqualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) {
      _sync();
    }
  }

  @override
  void dispose() {
    for (final timer in _delayTimers) {
      timer.cancel();
    }
    for (final bar in _bars) {
      bar.dispose();
    }
    super.dispose();
  }

  /// 播放时按样例的逐条延迟启动交替脉冲；减弱动效下停在错落静帧，不启动循环。
  void _sync() {
    for (final timer in _delayTimers) {
      timer.cancel();
    }
    _delayTimers.clear();
    for (final bar in _bars) {
      bar.stop();
      bar.value = 0.0;
    }
    if (!widget.playing) {
      return;
    }
    if (MotionToken.prefersReducedOnPlatform()) {
      const staticLevels = <double>[0.55, 0.95, 0.70];
      for (var i = 0; i < _bars.length; i++) {
        _bars[i].value = staticLevels[i];
      }
      return;
    }
    for (var i = 0; i < _bars.length; i++) {
      final bar = _bars[i];
      if (_delays[i] == Duration.zero) {
        bar.repeat(reverse: true);
      } else {
        _delayTimers.add(Timer(_delays[i], () => bar.repeat(reverse: true)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedOpacity(
        opacity: widget.playing ? 0.78 : 0.0,
        duration: MotionToken.reduced(context, MotionToken.opticalEqFade),
        curve: Curves.ease,
        alwaysIncludeSemantics: true,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.opticalEqSpread),
          curve: MotionToken.opticalDropletCurve,
          transformAlignment: Alignment.center,
          transform:
              Matrix4.identity()
                ..scaleByDouble(widget.playing ? 1.0 : 0.6, 1.0, 1.0, 1.0),
          child: SizedBox(
            height: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // 样例 `.mini-eq` 用 `gap: 1.5px`：间距只落在条与条之间，
                // 首尾不加，否则整条均衡器比样例宽 1.5dp（缩放后 5.94 vs 5.03）。
                for (var index = 0; index < _bars.length; index++) ...[
                  if (index > 0) const SizedBox(width: 1.5),
                  AnimatedBuilder(
                    animation: _bars[index],
                    builder: (context, _) {
                      // 样例 eq-pulse：ease-in-out，3px/0.55 → 10px/1.0。
                      final v = Curves.easeInOut.transform(_bars[index].value);
                      return SizedBox(
                        width: 1.8,
                        height: 3.0 + 7.0 * v,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.color.withValues(
                              alpha: 0.55 + 0.45 * v,
                            ),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 卡片底缘的环境光晕（样例 `.mini-player-glass::after`）：
/// 左下起色的椭圆径向渐变 + 8px 模糊，受卡片 24dp 圆角裁切，层不透明度按明暗取 0.45 / 0.85。
class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: opacity,
      duration: MotionToken.reduced(context, MotionToken.opticalAmbientFade),
      curve: Curves.ease,
      alwaysIncludeSemantics: true,
      child: ImageFiltered(
        // CSS `filter: blur(8px)` 直接指定高斯标准差 sigma = 8。
        imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: color),
          duration: MotionToken.reduced(context, MotionToken.opticalAmbientHue),
          curve: Curves.ease,
          builder: (context, value, _) {
            final resolved = value ?? color;
            return CustomPaint(
              painter: MobileGlassEllipseGradientPainter(
                colors: [
                  // 样例曲目列表 `--player-ambient` 峰值不透明度 0.28，CSS `ellipse at 25% 100%`
                  // 默认取 farthest-corner（rx = 0.75×√2 ≈ 1.06, ry = 1.0×√2 ≈ 1.414）。
                  resolved.withValues(alpha: 0.28),
                  resolved.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.72],
                centerX: 0.25,
                centerY: 1.0,
                radius: 1.414,
                radiusX: 1.06,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 贴卡片底缘的渐隐进度轨：两端淡出的细轨 + 同样渐隐的已播填充，无滑块。
class _OpticalProgressTrack extends StatelessWidget {
  const _OpticalProgressTrack({
    required this.value,
    required this.trackColors,
    required this.fillColors,
  });

  final double value;
  final List<Color> trackColors;
  final List<Color> fillColors;

  @override
  Widget build(BuildContext context) {
    final factor = value.clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              colors: trackColors,
              stops: const [0.0, 0.2, 0.8, 1.0],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: MotionToken.reduced(context, MotionToken.opticalProgress),
            curve: Curves.easeOut,
            widthFactor: factor,
            heightFactor: 1.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  colors: fillColors,
                  stops: const [0.0, 0.72, 1.0],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 无框播控钮：按压时泛起一圈柔光晕并把图标压到 0.82，松开后光晕向外扩散、图标回弹。
class _OpticalCtrlButton extends StatefulWidget {
  const _OpticalCtrlButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.size,
    required this.tokens,
    this.nudge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;
  final MobileOpticalGlassTokens tokens;

  /// 下一首用「向前轻推」的释放形态，播放/暂停用原地回弹。
  final bool nudge;

  @override
  State<_OpticalCtrlButton> createState() => _OpticalCtrlButtonState();
}

enum _CtrlPhase { idle, pressing, cancelling, releasing }

class _OpticalCtrlButtonState extends State<_OpticalCtrlButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  _CtrlPhase _phase = _CtrlPhase.idle;
  double _cancelOpacity = 0.0;
  double _cancelScale = 0.72;
  double _cancelIconScale = 1.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: MotionToken.opticalBloomRelease,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    setState(() => _phase = _CtrlPhase.pressing);
    _controller.duration = MotionToken.reduced(
      context,
      MotionToken.opticalBloomPress,
    );
    _controller.forward(from: 0.0);
  }

  void _onCancel() {
    if (_phase != _CtrlPhase.pressing) {
      return;
    }
    final bloom = _bloomAt(_controller.value);
    final icon = _iconAt(_controller.value);
    _cancelOpacity = bloom.opacity;
    _cancelScale = bloom.scale;
    _cancelIconScale = icon.scale;
    setState(() => _phase = _CtrlPhase.cancelling);
    _controller.duration = MotionToken.reduced(
      context,
      MotionToken.opticalBloomFadeOut,
    );
    _controller.forward(from: 0.0);
  }

  void _onRelease() {
    if (_phase != _CtrlPhase.pressing) {
      return;
    }
    setState(() => _phase = _CtrlPhase.releasing);
    _controller.duration = MotionToken.reduced(
      context,
      MotionToken.opticalBloomRelease,
    );
    _controller.forward(from: 0.0);
  }

  /// 光晕（不透明度, 缩放, 横向位移）：按原始进度分段应用样例曲线，确保峰值准确落在 26%/28%。
  ({double opacity, double scale, double dx}) _bloomAt(double t) {
    switch (_phase) {
      case _CtrlPhase.idle:
        return (opacity: 0.0, scale: 0.72, dx: 0.0);
      case _CtrlPhase.pressing:
        // 样例 `:active::before`：opacity 80ms ease-out，scale 100ms ease-out。
        final opK = Curves.easeOut.transform((t / 0.8).clamp(0.0, 1.0));
        final scK = Curves.easeOut.transform(t.clamp(0.0, 1.0));
        return (
          opacity: 0.78 * opK,
          scale: 0.72 + (0.76 - 0.72) * scK,
          dx: 0.0,
        );
      case _CtrlPhase.cancelling:
        final opK = Curves.easeOut.transform(t.clamp(0.0, 1.0));
        final scK = MotionToken.opticalGlideCurve.transform(t.clamp(0.0, 1.0));
        return (
          opacity: _cancelOpacity * (1.0 - opK),
          scale: _cancelScale + (0.72 - _cancelScale) * scK,
          dx: 0.0,
        );
      case _CtrlPhase.releasing:
        final peak = widget.nudge ? 0.28 : 0.26;
        final peakOpacity = widget.nudge ? 0.94 : 0.96;
        final endScale = widget.nudge ? 1.38 : 1.42;
        final endDx = widget.nudge ? 6.0 : 0.0;
        final peakDx = widget.nudge ? 3.0 : 0.0;
        if (t <= peak) {
          final k = MotionToken.opticalBloomCurve.transform(
            (t / peak).clamp(0.0, 1.0),
          );
          return (
            opacity: 0.78 + (peakOpacity - 0.78) * k,
            scale: 0.76 + (1.06 - 0.76) * k,
            dx: peakDx * k,
          );
        }
        final k = MotionToken.opticalBloomCurve.transform(
          ((t - peak) / (1.0 - peak)).clamp(0.0, 1.0),
        );
        return (
          opacity: peakOpacity * (1.0 - k),
          scale: 1.06 + (endScale - 1.06) * k,
          dx: peakDx + (endDx - peakDx) * k,
        );
    }
  }

  /// 图标（缩放, 横向位移）：释放期按原始时间占前 300/480，各段独立应用弹性曲线。
  ({double scale, double dx}) _iconAt(double t) {
    switch (_phase) {
      case _CtrlPhase.idle:
        return (scale: 1.0, dx: 0.0);
      case _CtrlPhase.pressing:
        final k = Curves.easeOut.transform(t.clamp(0.0, 1.0));
        return (scale: 1.0 + (0.82 - 1.0) * k, dx: 0.0);
      case _CtrlPhase.cancelling:
        final k = MotionToken.opticalIconPopCurve.transform(t.clamp(0.0, 1.0));
        return (
          scale: _cancelIconScale + (1.0 - _cancelIconScale) * k,
          dx: 0.0,
        );
      case _CtrlPhase.releasing:
        final ti = (t / _iconReleaseShare).clamp(0.0, 1.0);
        final startScale = widget.nudge ? 0.84 : 0.82;
        final peak = widget.nudge ? 0.45 : 0.55;
        final peakScale = widget.nudge ? 1.04 : 1.08;
        final peakDx = widget.nudge ? 3.5 : 0.0;
        if (ti <= peak) {
          final k = MotionToken.opticalIconPopCurve.transform(
            (ti / peak).clamp(0.0, 1.0),
          );
          return (
            scale: startScale + (peakScale - startScale) * k,
            dx: peakDx * k,
          );
        }
        final k = MotionToken.opticalIconPopCurve.transform(
          ((ti - peak) / (1.0 - peak)).clamp(0.0, 1.0),
        );
        return (
          scale: peakScale + (1.0 - peakScale) * k,
          dx: peakDx * (1.0 - k),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = widget.tokens;
    final bloomSize = widget.size + _bloomBleed * 2;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: _onTapDown,
          onTapUp: (_) => _onRelease(),
          onTapCancel: _onCancel,
          child: SizedBox.square(
            dimension: widget.size,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final bloom = _bloomAt(_controller.value);
                    if (bloom.opacity <= 0.001) {
                      return const SizedBox.shrink();
                    }
                    return IgnorePointer(
                      child: Opacity(
                        opacity: bloom.opacity.clamp(0.0, 1.0),
                        alwaysIncludeSemantics: true,
                        child: Transform.translate(
                          offset: Offset(bloom.dx, 0),
                          child: Transform.scale(
                            scale: bloom.scale,
                            child: CustomPaint(
                              size: Size.square(bloomSize),
                              painter: _BloomPainter(
                                colors: tokens.bloomColors,
                                stops: tokens.bloomStops,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final icon = _iconAt(_controller.value);
                    return Transform.translate(
                      offset: Offset(icon.dx, 0),
                      child: Transform.scale(
                        scale: icon.scale,
                        child: Icon(
                          widget.icon,
                          size: 20,
                          color: tokens.ink,
                          shadows: tokens.inkShadows,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 光晕相对按钮向外溢出的半径（样例 `.player-ctrl-btn::before` 的 `inset: -16px`）。
const double _bloomBleed = 16;

/// 图标回弹只占释放动画的前 300/480。
const double _iconReleaseShare = 0.625;

class _BloomPainter extends CustomPainter {
  const _BloomPainter({required this.colors, required this.stops});

  final List<Color> colors;
  final List<double> stops;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || colors.isEmpty) {
      return;
    }
    // 样例 `radial-gradient(circle at 50% 45%, ...)` 的默认尺寸是最远角，
    // 方形盒下半径 = 边长 × sqrt(0.5² + 0.55²) ≈ 0.743。
    final center = Offset(size.width * 0.5, size.height * 0.45);
    final radius = size.width * 0.743;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(center, radius, colors, stops)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
    );
  }

  @override
  bool shouldRepaint(_BloomPainter oldDelegate) {
    return oldDelegate.colors != colors || oldDelegate.stops != stops;
  }
}
