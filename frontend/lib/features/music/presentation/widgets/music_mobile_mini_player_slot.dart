import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';

/// 应用级移动端壳层使用的清透液态玻璃迷你播放插槽（对齐新版 `liquid.css` v5/v6 与 `App.tsx`）。
///
/// - 全圆角胶囊（`borderRadius: 999`）、圆形封面（`borderRadius: 999`）与光泽水滴播放钮；
/// - 3px 细水线进度条对齐标题下方（避开封面与右侧按钮），永不被胶囊圆角裁切；
/// - 支持水平跟手拖拽滑切上下曲（带阻力与淡出回弹）、上滑展开全屏、下滑收起卡片。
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
  final MobileGlassPulseController _pulseController =
      MobileGlassPulseController();

  /// 封面回读用的离屏边界；封面本身已鉴权解码，回读不产生第二次请求。
  final GlobalKey _coverProbeKey = GlobalKey();

  /// 当前封面的 8×8 平均色（`--np-tint`）；取样失败时保持 null。
  Color? _coverTint;

  /// 已取样过的曲目 id，避免同一封面重复回读。
  String? _tintProbedForTrackId;

  /// 已被下滑收起的曲目：切歌后自动回归。
  String? _dismissedForTrackId;
  bool? _lastReportedVisible;

  /// 水平跟手滑切状态（对齐 App.tsx:326-349）：累计原始位移单次施加橡胶阻尼，
  /// 并用 ValueNotifier + 单次 AnimationController 驱动内容位移，拖拽期零重建玻璃滤镜。
  late final AnimationController _swipeReturnAnim;
  final ValueNotifier<({double dx, double opacity})> _swipeVisual =
      ValueNotifier<({double dx, double opacity})>((dx: 0.0, opacity: 1.0));
  double _rawSwipeDx = 0.0;
  double _returnFromDx = 0.0;
  double _returnFromOpacity = 1.0;
  bool _swiping = false;

  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  DateTime _lastPaint = DateTime.fromMillisecondsSinceEpoch(0);
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _swipeReturnAnim = AnimationController(
      vsync: this,
      duration: MotionToken.miniSwipeReturn,
    )..addListener(_onSwipeReturnTick);
    _bindPlayer(ref.read(musicPlaybackSessionProvider).player);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scheduleSync();
      }
    });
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

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _swipeReturnAnim
      ..removeListener(_onSwipeReturnTick)
      ..dispose();
    _swipeVisual.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  double _dampSwipe(double raw) {
    if (raw >= 0) {
      return raw.clamp(0.0, 90.0) * 0.7 + (raw - 90.0).clamp(0.0, 60.0) * 0.1;
    }
    return raw.clamp(-90.0, 0.0) * 0.7 + (raw + 90.0).clamp(-60.0, 0.0) * 0.1;
  }

  void _onSwipeReturnTick() {
    final t = MotionToken.miniSwipeCurve.transform(_swipeReturnAnim.value);
    final opacityT = Curves.easeOut.transform(_swipeReturnAnim.value);
    _swipeVisual.value = (
      dx: _returnFromDx * (1.0 - t),
      opacity: (_returnFromOpacity + (1.0 - _returnFromOpacity) * opacityT)
          .clamp(0.0, 1.0),
    );
  }

  void _animateSwipeToRest({
    required double fromDx,
    required double fromOpacity,
  }) {
    if (MotionToken.prefersReduced(context)) {
      _swipeReturnAnim.stop();
      _swipeVisual.value = (dx: 0.0, opacity: 1.0);
      return;
    }
    _returnFromDx = fromDx;
    _returnFromOpacity = fromOpacity;
    _swipeVisual.value = (dx: fromDx, opacity: fromOpacity);
    _swipeReturnAnim.duration = MotionToken.miniSwipeReturn;
    unawaited(_swipeReturnAnim.forward(from: 0.0));
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _swipeReturnAnim.stop();
    _rawSwipeDx = 0.0;
    if (!_swiping) {
      setState(() => _swiping = true);
    }
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    _rawSwipeDx += details.delta.dx;
    final damped = _dampSwipe(_rawSwipeDx);
    final alpha = (damped.abs() / 70.0).clamp(0.0, 1.0);
    final opacity = (1.0 - alpha * 0.55).clamp(0.45, 1.0);
    _swipeVisual.value = (dx: damped, opacity: opacity);
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final rawDx = _rawSwipeDx;
    final current = _swipeVisual.value;
    _rawSwipeDx = 0.0;
    if (_swiping) {
      setState(() => _swiping = false);
    }
    // Flutter 横滑识别器在 onHorizontalDragStart 前会消耗约 18dp 的 kTouchSlop，
    // 46dp 起手后行程对应约 64dp 总手指滑动距离，严格对齐原型 App.tsx:347。
    final committed = rawDx.abs() >= 46.0 || velocity.abs() >= 360.0;
    if (!committed) {
      _animateSwipeToRest(fromDx: current.dx, fromOpacity: current.opacity);
      return;
    }
    OmniHaptic.tap();
    if (!widget.solidChrome) {
      _pulseController.pulse(peak: 1.35);
    }
    final next = velocity <= -360.0 || (velocity.abs() < 360.0 && rawDx < 0);
    if (next) {
      unawaited(_runCommand(() => _controller.nextTrack()));
    } else {
      unawaited(_runCommand(() => _controller.previousTrack()));
    }
    // 对齐 App.tsx:332-333：旧曲划走后新曲从对侧 ±46dp 淡入涌入。
    _animateSwipeToRest(fromDx: next ? 46.0 : -46.0, fromOpacity: 0.0);
  }

  void _onHorizontalDragCancel() {
    final current = _swipeVisual.value;
    _rawSwipeDx = 0.0;
    if (_swiping) {
      setState(() => _swiping = false);
    }
    if (current.dx.abs() > 0.5 || current.opacity < 0.99) {
      _animateSwipeToRest(fromDx: current.dx, fromOpacity: current.opacity);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(musicCenterControllerProvider, (_, _) => _scheduleSync());
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final item = center?.currentItem;
    final track = item?.track ?? center?.activeTrack;
    final visible = track != null && track.id != _dismissedForTrackId;
    _notifyVisibility(visible);
    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.width > viewport.height &&
        viewport.height <= ResponsiveBreakpoints.shortLandscapeMaxHeight;
    final tabletChrome =
        viewport.width >= ResponsiveBreakpoints.tabletRailStart &&
        viewport.height > ResponsiveBreakpoints.shortLandscapeMaxHeight;
    final wideTablet =
        tabletChrome && viewport.width >= ResponsiveBreakpoints.wide;
    final miniHeight =
        tabletChrome
            ? wideTablet
                ? MobileLayoutTokens.miniPlayerTabletWideHeight
                : MobileLayoutTokens.miniPlayerTabletHeight
            : shortLandscape
            ? MobileLayoutTokens.miniPlayerShortLandscapeHeight
            : (viewport.width * 0.144).clamp(52.0, 58.0).toDouble();
    final artSize =
        tabletChrome
            ? wideTablet
                ? MobileLayoutTokens.miniPlayerTabletWideArtworkSize
                : MobileLayoutTokens.miniPlayerTabletArtworkSize
            : (miniHeight - 12).clamp(38.0, 46.0).toDouble();
    if (!visible) {
      return _visibilityTransition(
        visible: false,
        child: const SizedBox.shrink(),
      );
    }
    final progress =
        _duration.inMilliseconds <= 0
            ? 0.0
            : (_position.inMilliseconds / _duration.inMilliseconds).clamp(
              0.0,
              1.0,
            );
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final glassTokens = MobileGlassTokens.of(env.brightness);
    final glassMode = !widget.solidChrome;
    // 对齐 liquid.css:168, 174：清透液态玻璃采用全圆角胶囊（999）与圆形封面（999）。
    final capsuleRadius = glassMode ? 999.0 : (tabletChrome ? 22.0 : 18.0);
    final coverRadius = glassMode ? 999.0 : 12.0;
    final playButtonSize = tabletChrome ? 44.0 : 40.0;
    final titleColor = glassMode ? glassTokens.inkActive : env.ink;
    final subtitleColor = glassMode ? glassTokens.inkSub : env.inkMuted;
    final textShadows = glassMode ? glassTokens.textShadows : const <Shadow>[];
    // 对齐原型 App.tsx:354 + foundation.css:314, 327：仅平板 >=860px 且非短横屏显示 4 根波形条。
    final showWave =
        center?.isPlaying == true &&
        tabletChrome &&
        viewport.width >= 860 &&
        viewport.height >= 481;
    final scrubLeft = miniHeight + 4.0;
    final scrubRight =
        tabletChrome ? 112.0 : (viewport.width <= 360 ? 96.0 : 104.0);

    final trackRow = Row(
      children: [
        const SizedBox(width: 5),
        SizedBox.square(
          dimension: artSize,
          child: RepaintBoundary(
            key: _coverProbeKey,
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
                    final beginR = glassMode ? artSize / 2 : 12.0;
                    final r = beginR + (28.0 - beginR) * animation.value;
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
                borderRadius: coverRadius,
                glassMode: glassMode,
                tokens: glassTokens,
              ),
            ),
          ),
        ),
        SizedBox(width: tabletChrome ? 14 : 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: titleColor,
                  fontSize:
                      wideTablet
                          ? AppTypography.miniPlayerTabletWideTitle
                          : tabletChrome
                          ? AppTypography.bodyLarge
                          : AppTypography.labelSmall,
                  fontWeight: FontWeight.w700,
                  letterSpacing: glassMode ? 0.08 : null,
                  shadows: textShadows.isEmpty ? null : textShadows,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                track.artistName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: subtitleColor,
                  fontSize:
                      tabletChrome
                          ? AppTypography.labelMedium
                          : AppTypography.labelSmall,
                  shadows: textShadows.isEmpty ? null : textShadows,
                ),
              ),
            ],
          ),
        ),
        if (showWave) ...[
          const SizedBox(width: 6),
          MusicPlayingBars(
            color:
                env.brightness == Brightness.light ? env.accentInk : env.accent,
            size: 13,
            barWidth: 2,
            active: true,
          ),
        ],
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
              onHorizontalDragStart: _onHorizontalDragStart,
              onHorizontalDragUpdate: _onHorizontalDragUpdate,
              onHorizontalDragEnd: _onHorizontalDragEnd,
              onHorizontalDragCancel: _onHorizontalDragCancel,
              // 对齐原型 App.tsx:327-350：仅支持上滑展开全屏播控（取消误触下滑永久隐藏陷阱）。
              onVerticalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity < -240) {
                  widget.onOpenPlayer();
                }
              },
              child: MobileFloatingGlassChrome(
                borderRadius: capsuleRadius,
                solid: widget.solidChrome,
                miniPlayer: true,
                accentWash: true,
                lifted: _swiping,
                coverTint: _coverTint,
                pulseController: _pulseController,
                child: SizedBox(
                  height: miniHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: ClipRect(
                              child: Material(
                                type: MaterialType.transparency,
                                child: InkWell(
                                  onTap: () {
                                    if (!widget.solidChrome) {
                                      _pulseController.pulse(peak: 1.35);
                                    }
                                    widget.onOpenPlayer();
                                  },
                                  borderRadius: BorderRadius.circular(
                                    glassMode ? 999 : 14,
                                  ),
                                  child: ValueListenableBuilder<
                                    ({double dx, double opacity})
                                  >(
                                    valueListenable: _swipeVisual,
                                    child: trackRow,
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
                            ),
                          ),
                          const SizedBox(width: 4),
                          _MiniPlayDiscButton(
                            size: playButtonSize,
                            glassMode: glassMode,
                            tokens: glassTokens,
                            tooltip:
                                center?.isPlaying == true
                                    ? l10n.musicPause
                                    : l10n.musicPlay,
                            icon:
                                center?.isPlaying == true
                                    ? OmniIcons.pause
                                    : OmniIcons.play,
                            onTap: () {
                              OmniHaptic.tap();
                              if (!widget.solidChrome) {
                                _pulseController.pulse(peak: 1.35);
                              }
                              unawaited(
                                _runCommand(_controller.togglePlayback),
                              );
                            },
                          ),
                          const SizedBox(width: 2),
                          _MiniStrokeButton(
                            size: tabletChrome ? 44 : 40,
                            color: titleColor,
                            shadows:
                                glassMode ? glassTokens.nextIconShadows : null,
                            tooltip: l10n.coreNext,
                            icon: OmniIcons.next,
                            onTap: () {
                              OmniHaptic.tap();
                              unawaited(_runCommand(_controller.nextTrack));
                            },
                          ),
                          // 原型 `.mini-player` 液态玻璃右侧内边距为 7px（liquid.css:171）。
                          SizedBox(width: glassMode ? 7 : 8),
                        ],
                      ),
                      // 对齐 liquid.css:374-434, 487-510：无论玻璃或实底模式，进度条均内缩对齐标题下方。
                      Positioned(
                        left: scrubLeft,
                        right: scrubRight,
                        bottom: widget.solidChrome ? 1 : 4,
                        height: 3,
                        child: IgnorePointer(
                          child: LinearGradientProgress(
                            value: progress.clamp(0, 1),
                            barColor:
                                env.brightness == Brightness.light
                                    ? env.accentInk
                                    : env.accent,
                            trackColor:
                                glassMode
                                    ? glassTokens.progressTrackColor
                                    : env.line07,
                            glow: glassMode,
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
    _position = player.state.position;
    _duration = player.state.duration;
    _positionSubscription = player.stream.position.listen((position) {
      final now = DateTime.now();
      if (now.difference(_lastPaint) < const Duration(milliseconds: 120)) {
        return;
      }
      _lastPaint = now;
      if (mounted) {
        setState(() => _position = position);
      }
    });
    _durationSubscription = player.stream.duration.listen((duration) {
      if (mounted && duration != _duration) {
        setState(() => _duration = duration);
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
      unawaited(_probeCoverTint());
    });
  }

  /// 回读已渲染封面的 8×8 平均色，对齐原型 `App.tsx:315-323` 的 canvas 取样。
  ///
  /// 走 `RenderRepaintBoundary.toImage` 而非重新拉图：迷你播放器的封面已经完成鉴权
  /// 与解码，回读不会把 Bearer 带进探测逻辑，也不会为 5% 环境色多发一次请求。
  Future<void> _probeCoverTint() async {
    final center = ref.read(musicCenterControllerProvider).asData?.value;
    final track = center?.currentItem?.track ?? center?.activeTrack;
    final trackId = track?.id;
    if (trackId == null) {
      if (_coverTint != null || _tintProbedForTrackId != null) {
        setState(() {
          _coverTint = null;
          _tintProbedForTrackId = null;
        });
      }
      return;
    }
    if (trackId == _tintProbedForTrackId) {
      return;
    }
    final renderObject = _coverProbeKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary ||
        !renderObject.hasSize ||
        renderObject.size.isEmpty) {
      return;
    }
    _tintProbedForTrackId = trackId;
    // 样例在换曲时先清空再取样，避免上一首的封面色停留到新封面解码完成。
    if (_coverTint != null) {
      setState(() => _coverTint = null);
    }
    final longestSide = math.max(
      renderObject.size.width,
      renderObject.size.height,
    );
    ui.Image? image;
    try {
      image = await renderObject.toImage(pixelRatio: 8 / longestSide);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null || !mounted) {
        return;
      }
      final bytes = Uint8List.view(
        data.buffer,
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final count = bytes.length ~/ 4;
      if (count == 0) {
        return;
      }
      var r = 0;
      var g = 0;
      var b = 0;
      for (var i = 0; i + 2 < bytes.length; i += 4) {
        r += bytes[i];
        g += bytes[i + 1];
        b += bytes[i + 2];
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _coverTint = Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count);
      });
    } on Object {
      // 平台纹理无法离屏捕获时保持未设置，与样例「取样失败就不设 --np-tint」一致；
      // 环境色缺失只损失 5% 氛围，不影响播放与任何操作。
    } finally {
      image?.dispose();
    }
  }
}

/// 迷你播放器封面承载件：对齐 `liquid.css:174, 734-736` 全圆封面、0.5px 外细环与顶缘内高光。
class _MiniCoverArt extends StatelessWidget {
  const _MiniCoverArt({
    required this.title,
    required this.imageUrl,
    required this.borderRadius,
    required this.glassMode,
    required this.tokens,
  });

  final String title;
  final String? imageUrl;
  final double borderRadius;
  final bool glassMode;
  final MobileGlassTokens tokens;

  @override
  Widget build(BuildContext context) {
    final artwork = MusicDeckArtwork(
      title: title,
      imageUrl: imageUrl,
      borderRadius: borderRadius,
    );
    if (!glassMode) {
      return artwork;
    }
    return CustomPaint(
      painter: MobileGlassOuterShadowPainter(
        radius: borderRadius,
        shadows: [
          if (tokens.coverArtHairline.a > 0)
            BoxShadow(color: tokens.coverArtHairline, spreadRadius: 0.5),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          artwork,
          IgnorePointer(
            child: CustomPaint(
              painter: MobileGlassInnerShadowPainter(
                radius: borderRadius,
                shadows: [
                  MobileInnerShadow(
                    tokens.coverArtTopHighlight,
                    const Offset(0, 1),
                    0.5,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 迷你播放器主播放钮：与底栏选中水珠统一为无高亮清透液态玻璃圆滴材质。
class _MiniPlayDiscButton extends StatelessWidget {
  const _MiniPlayDiscButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    required this.glassMode,
    required this.tokens,
    this.size = 40,
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback onTap;
  final bool glassMode;
  final MobileGlassTokens tokens;
  final double size;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    if (!glassMode) {
      return Tooltip(
        message: tooltip,
        child: MobilePressable(
          semanticLabel: tooltip,
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: env.accent,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: OmniIcon(
              icon: icon,
              size: 18,
              color: env.onAccent,
              filled: icon == OmniIcons.play,
            ),
          ),
        ),
      );
    }

    final half = size / 2;
    final isLight = env.brightness == Brightness.light;
    final playOpticalShift =
        icon == OmniIcons.play ? const Offset(1.0, 0.0) : Offset.zero;
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.92,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: MobileGlassOuterShadowPainter(
              radius: half,
              shadows: [
                BoxShadow(
                  color: tokens.playDropletContactRing,
                  spreadRadius: 0.5,
                ),
                BoxShadow(
                  color: env.accent.withValues(alpha: isLight ? 0.32 : 0.24),
                  offset: const Offset(0, 4),
                  blurRadius: 10,
                  spreadRadius: -3,
                ),
              ],
            ),
            child: ClipOval(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: MobileGlassPlayDropletPainter(
                      accent: env.accent,
                      isLight: isLight,
                      tokens: tokens,
                    ),
                  ),
                  Center(
                    child: Transform.translate(
                      offset: playOpticalShift,
                      child: OmniIcon(
                        icon: icon,
                        size: 17,
                        color: env.onAccent,
                        filled: icon == OmniIcons.play,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 迷你条描边钮（样例 40×40 命中盒，带统一按压回弹与暗态液态浮影）。
class _MiniStrokeButton extends StatelessWidget {
  const _MiniStrokeButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.color,
    this.shadows,
    this.size,
  });

  final String tooltip;
  final OmniIconsData icon;
  final VoidCallback onTap;
  final Color? color;
  final List<Shadow>? shadows;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? context.env.ink;
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.90,
        onTap: onTap,
        child: SizedBox(
          width: size ?? 40,
          height: size ?? 40,
          child: Center(
            child: OmniIcon(
              icon: icon,
              size: 19,
              color: iconColor,
              shadows: shadows,
            ),
          ),
        ),
      ),
    );
  }
}

/// 迷你条的水线进度：强调色走到 value 比例，液态玻璃态呈微亮渐变丝线 + 6px 辉光。
class LinearGradientProgress extends StatelessWidget {
  const LinearGradientProgress({
    required this.value,
    required this.barColor,
    required this.trackColor,
    this.glow = false,
    super.key,
  });

  final double value;
  final Color barColor;
  final Color trackColor;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final factor = value <= 0 ? 0.0 : value.clamp(0.0, 1.0);
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (trackColor.a > 0)
          DecoratedBox(
            decoration: BoxDecoration(
              color: trackColor,
              borderRadius: glow ? BorderRadius.circular(3) : null,
            ),
          ),
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: factor,
          child:
              glow
                  ? CustomPaint(
                    painter: _GlowingProgressThreadPainter(color: barColor),
                  )
                  : ColoredBox(color: barColor),
        ),
      ],
    );
  }
}

class _GlowingProgressThreadPainter extends CustomPainter {
  const _GlowingProgressThreadPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color.withValues(alpha: 0.60)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );
    // polarity-stable
    final highlight = Color.lerp(color, Colors.white, 0.45) ?? color;
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          colors: [color, highlight],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlowingProgressThreadPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
