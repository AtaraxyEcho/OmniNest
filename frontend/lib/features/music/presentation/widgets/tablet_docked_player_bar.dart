import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/music_chrome_colors.dart';
import 'package:omninest/app/theme/mobile_chrome_tokens.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/track_hue_color.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_queue_sheet.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';

/// 平板端横向三栏停靠播放条（严格对齐 `tablet.css:352-755` `.tb-player`）。
///
/// 尺寸 `max-width: 780`, `height: 74`, `border-radius: 22`：
/// - 左栏：50×50 封面 + 曲名与三柱动态均衡器 + 艺人 + 红心收藏；
/// - 中栏：上一首 / 38px 强调色播放暂停圆钮 / 下一首 + 可拖拽进度条与双向时钟；
/// - 右栏：队列抽屉钮（`showMusicDeckQueue`）+ 展开全屏播控钮（`onOpenPlayer`）。
class TabletDockedPlayerBar extends ConsumerStatefulWidget {
  const TabletDockedPlayerBar({
    required this.onOpenPlayer,
    this.solidChrome = false,
    this.onVisibilityChanged,
    super.key,
  });

  final VoidCallback onOpenPlayer;
  final bool solidChrome;
  final ValueChanged<bool>? onVisibilityChanged;

  @override
  ConsumerState<TabletDockedPlayerBar> createState() =>
      _TabletDockedPlayerBarState();
}

class _TabletDockedPlayerBarState extends ConsumerState<TabletDockedPlayerBar> {
  MusicAudioPlayback? _boundPlayer;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  /// 将 4Hz 播放进度与拖拽隔离到 ValueNotifier，避免每次刻度触发整条 BackdropFilter 重建。
  final ValueNotifier<Duration> _positionNotifier = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<Duration> _durationNotifier = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<double?> _dragFractionNotifier = ValueNotifier<double?>(
    null,
  );
  late final Listenable _progressListenable;
  bool? _lastVisible;

  void _bindPlayer(MusicAudioPlayback player) {
    if (identical(_boundPlayer, player)) return;
    _posSub?.cancel();
    _durSub?.cancel();
    _boundPlayer = player;
    _positionNotifier.value = player.state.position;
    _durationNotifier.value = player.state.duration;
    _posSub = player.stream.position.listen((value) {
      if (!mounted || _dragFractionNotifier.value != null) return;
      if ((value - _positionNotifier.value).inMilliseconds.abs() >= 250) {
        _positionNotifier.value = value;
      }
    });
    _durSub = player.stream.duration.listen((value) {
      if (!mounted) return;
      if (value != _durationNotifier.value) {
        _durationNotifier.value = value;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _progressListenable = Listenable.merge([
      _positionNotifier,
      _durationNotifier,
      _dragFractionNotifier,
    ]);
    _bindPlayer(ref.read(musicPlaybackSessionProvider).player);
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _durSub?.cancel();
    _positionNotifier.dispose();
    _durationNotifier.dispose();
    _dragFractionNotifier.dispose();
    super.dispose();
  }

  void _reportVisible(bool visible) {
    if (_lastVisible == visible) return;
    _lastVisible = visible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onVisibilityChanged?.call(visible);
      }
    });
  }

  String _clock(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showOmniFeedback(
        context,
        errorReason(error, l10n),
        severity: OmniFeedbackSeverity.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(
      musicPlaybackSessionProvider.select((session) => session.player),
    );
    _bindPlayer(player);
    final center = ref.watch(musicCenterControllerProvider).asData?.value;
    final currentItem = center?.currentItem;
    final track = currentItem?.track;
    if (track == null) {
      _reportVisible(false);
      return const SizedBox.shrink();
    }
    _reportVisible(true);

    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final lowPerf = LowPerfScope.isLowPerf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    final noBlur = widget.solidChrome || lowPerf || highContrast;
    final lightOnDarkBackdrop =
        !widget.solidChrome &&
        !highContrast &&
        isLight &&
        BackdropVisualScope.of(context).shouldUseLightInkOnBottom(env);
    final useLightStyle = isLight && !lightOnDarkBackdrop;
    final opaque =
        widget.solidChrome || highContrast || (lowPerf && !lightOnDarkBackdrop);
    final playing = center?.isPlaying == true;
    final controller = ref.read(musicCenterControllerProvider.notifier);
    final canFavorite =
        currentItem?.ref is LocalMusicRef &&
        ref.watch(
          userCapabilitiesProvider.select((caps) => caps.canManageOwnActivity),
        );
    final ambient = trackHueColor(track.hue, env.accent);
    final fallbackDuration = Duration(seconds: track.durationSeconds ?? 0);

    final ink =
        useLightStyle
            ? (opaque
                ? MobileChromeTokens.railLightInk
                : MobileChromeTokens.tbpLightInk)
            : MobileChromeTokens.tbpDarkInk;
    final muted =
        useLightStyle
            ? (opaque
                ? MobileChromeTokens.railLightMuted
                : MobileChromeTokens.tbpLightMuted)
            : MobileChromeTokens.tbpDarkMuted;
    final trackBg =
        useLightStyle
            ? MobileChromeTokens.tbpLightTrack
            : Colors.white.withValues(alpha: 0.20);
    const heartActive = MusicChromeColors.favoriteHeart;
    final playFill = useLightStyle ? env.accentInk : env.accent;
    final playFg = useLightStyle ? Colors.white : env.onAccent;
    final textShadows =
        !useLightStyle && !opaque
            ? const <Shadow>[
              Shadow(
                color: MobileChromeTokens.tbpDarkTextShadow,
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ]
            : null;

    const radius = 22.0;
    final BoxDecoration decoration;
    if (opaque) {
      // 对齐原型 surface.css:154-156：实底模式保持纯中性底面，不混入封面环境色。
      decoration = BoxDecoration(
        color: MobileChromeTokens.surface(
          brightness: env.brightness,
          miniPlayer: true,
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: MobileChromeTokens.line(env.brightness, miniPlayer: true),
        ),
        boxShadow: MobileChromeTokens.shadows(
          brightness: env.brightness,
          miniPlayer: true,
        ),
      );
    } else if (useLightStyle) {
      decoration = BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(MobileChromeTokens.tbpLightGlassTop, ambient, 0.08)!,
            MobileChromeTokens.tbpLightGlassBottom,
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: MobileChromeTokens.tbpLightEdge),
        boxShadow: MobileChromeTokens.shadows(
          brightness: Brightness.light,
          miniPlayer: true,
        ),
      );
    } else if (lowPerf) {
      decoration = BoxDecoration(
        color: MobileChromeTokens.surface(
          brightness: Brightness.dark,
          miniPlayer: true,
          ambientTint: ambient,
        ).withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: MobileChromeTokens.shadows(
          brightness: Brightness.dark,
          miniPlayer: true,
        ),
      );
    } else {
      decoration = BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(MobileChromeTokens.tbpDarkGlassTop, ambient, 0.14)!,
            MobileChromeTokens.tbpDarkGlassMid,
            MobileChromeTokens.tbpDarkGlassBottom,
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        boxShadow: MobileChromeTokens.shadows(
          brightness: Brightness.dark,
          miniPlayer: true,
        ),
      );
    }

    final bar = LayoutBuilder(
      builder: (context, constraints) {
        final compactBar = constraints.maxWidth < 720;
        final hPadLeft = compactBar ? 10.0 : 14.0;
        final hPadRight = compactBar ? 12.0 : 16.0;
        final sectionGap = compactBar ? 8.0 : 14.0;
        final coverSide = compactBar ? 44.0 : 50.0;
        final actionBtnSize = compactBar ? 38.0 : 44.0;
        return Container(
          key: const ValueKey('omninest.mobile.tablet-player-bar'),
          height: 74,
          padding: EdgeInsets.fromLTRB(hPadLeft, 0, hPadRight, 0),
          decoration: decoration,
          child: Row(
            children: [
              // 左栏：封面 + 曲名/均衡器/艺人 + 收藏
              Expanded(
                flex: compactBar ? 10 : 12,
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onOpenPlayer,
                        child: Row(
                          children: [
                            SizedBox.square(
                              dimension: coverSide,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: MusicDeckArtwork(
                                  title: track.title,
                                  imageUrl:
                                      track.listCoverUrl ?? track.coverUrl,
                                  borderRadius: 0,
                                ),
                              ),
                            ),
                            SizedBox(width: compactBar ? 9 : 12),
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
                                            color: ink,
                                            fontSize: AppTypography.bodyMedium,
                                            fontWeight: FontWeight.w600,
                                            shadows: textShadows,
                                          ),
                                        ),
                                      ),
                                      if (playing) ...[
                                        const SizedBox(width: 6),
                                        MusicPlayingBars(color: playFill),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    track.artistName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: AppTypography.bodySmall,
                                      shadows: textShadows,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (canFavorite && !compactBar)
                      _BarIconButton(
                        tooltip: l10n.photosFavorite,
                        icon:
                            track.favorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                        color: track.favorite ? heartActive : muted,
                        size: actionBtnSize,
                        onTap: () {
                          OmniHaptic.tap();
                          unawaited(
                            _run(() => controller.toggleFavorite(track)),
                          );
                        },
                      ),
                  ],
                ),
              ),
              SizedBox(width: sectionGap),
              // 中栏：播控三键 + 可交互进度轨
              ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: compactBar ? 176 : 240,
                  maxWidth: compactBar ? 260 : 340,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _BarIconButton(
                          tooltip: l10n.corePrevious,
                          icon: Icons.skip_previous_rounded,
                          color: ink,
                          size: 36,
                          iconSize: 20,
                          onTap: () {
                            OmniHaptic.tap();
                            unawaited(_run(controller.previousTrack));
                          },
                        ),
                        SizedBox(width: compactBar ? 6 : 10),
                        MobilePressable(
                          semanticLabel:
                              playing ? l10n.musicPause : l10n.musicPlay,
                          pressedScale: 0.92,
                          onTap: () {
                            OmniHaptic.tap();
                            unawaited(_run(controller.togglePlayback));
                          },
                          child: Container(
                            width: compactBar ? 34 : 38,
                            height: compactBar ? 34 : 38,
                            decoration: BoxDecoration(
                              color: playFill,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: compactBar ? 20 : 22,
                              color: playFg,
                            ),
                          ),
                        ),
                        SizedBox(width: compactBar ? 6 : 10),
                        _BarIconButton(
                          tooltip: l10n.coreNext,
                          icon: Icons.skip_next_rounded,
                          color: ink,
                          size: 36,
                          iconSize: 20,
                          onTap: () {
                            OmniHaptic.tap();
                            unawaited(_run(controller.nextTrack));
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    AnimatedBuilder(
                      animation: _progressListenable,
                      builder: (context, _) {
                        final durationVal = _durationNotifier.value;
                        final effectiveDuration =
                            durationVal.inSeconds > 0
                                ? durationVal
                                : fallbackDuration;
                        final totalMs = effectiveDuration.inMilliseconds;
                        final dragFraction = _dragFractionNotifier.value;
                        final posVal = _positionNotifier.value;
                        final progress =
                            dragFraction ??
                            (totalMs <= 0
                                ? 0.0
                                : (posVal.inMilliseconds / totalMs).clamp(
                                  0.0,
                                  1.0,
                                ));
                        final displayPosition =
                            dragFraction != null && totalMs > 0
                                ? Duration(
                                  milliseconds:
                                      (dragFraction * totalMs).round(),
                                )
                                : posVal;
                        return Row(
                          children: [
                            if (!compactBar) ...[
                              Text(
                                _clock(displayPosition),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: AppTypography.labelSmall,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  shadows: textShadows,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: _TabletScrubBar(
                                progress: progress,
                                trackColor: trackBg,
                                fillColor: playFill,
                                onScrubUpdate:
                                    (v) => _dragFractionNotifier.value = v,
                                onScrubEnd: (v) {
                                  _dragFractionNotifier.value = null;
                                  if (totalMs > 0) {
                                    final target = Duration(
                                      milliseconds: (v * totalMs).round(),
                                    );
                                    _positionNotifier.value = target;
                                    unawaited(
                                      ref
                                          .read(
                                            musicPlaybackSessionProvider
                                                .notifier,
                                          )
                                          .seekTo(target),
                                    );
                                  }
                                },
                              ),
                            ),
                            if (!compactBar) ...[
                              const SizedBox(width: 8),
                              Text(
                                _clock(effectiveDuration),
                                style: TextStyle(
                                  color: muted,
                                  fontSize: AppTypography.labelSmall,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  shadows: textShadows,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(width: sectionGap),
              // 右栏：队列 + 展开全屏
              Expanded(
                flex: compactBar ? 5 : 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _BarIconButton(
                      tooltip: l10n.musicQueueTitle,
                      omniIcon: OmniIcons.queue,
                      color: ink,
                      size: actionBtnSize,
                      onTap: () {
                        OmniHaptic.tap();
                        unawaited(showMusicDeckQueue(context));
                      },
                    ),
                    SizedBox(width: compactBar ? 0 : 4),
                    _BarIconButton(
                      tooltip: l10n.musicNowPlayingEyebrow,
                      icon: Icons.open_in_full_rounded,
                      iconSize: 18,
                      color: ink,
                      size: actionBtnSize,
                      onTap: () {
                        OmniHaptic.tap();
                        widget.onOpenPlayer();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );

    final shell = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child:
            noBlur
                ? bar
                : ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: MobileEnvBlur(
                    sigma: 26,
                    saturation: useLightStyle ? 1.9 : 1.85,
                    child: bar,
                  ),
                ),
      ),
    );

    return Semantics(
      container: true,
      label: '${track.title}, ${track.artistName}',
      child: shell,
    );
  }
}

class _BarIconButton extends StatelessWidget {
  const _BarIconButton({
    required this.tooltip,
    required this.color,
    required this.onTap,
    this.icon,
    this.omniIcon,
    this.size = 36,
    this.iconSize = 19,
  });

  final String tooltip;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;
  final OmniIconsData? omniIcon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MobilePressable(
        semanticLabel: tooltip,
        pressedScale: 0.90,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child:
                omniIcon != null
                    ? OmniIcon(icon: omniIcon!, size: iconSize, color: color)
                    : Icon(icon, size: iconSize, color: color),
          ),
        ),
      ),
    );
  }
}

class _TabletScrubBar extends StatefulWidget {
  const _TabletScrubBar({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
    required this.onScrubUpdate,
    required this.onScrubEnd,
  });

  final double progress;
  final Color trackColor;
  final Color fillColor;
  final ValueChanged<double> onScrubUpdate;
  final ValueChanged<double> onScrubEnd;

  @override
  State<_TabletScrubBar> createState() => _TabletScrubBarState();
}

class _TabletScrubBarState extends State<_TabletScrubBar> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final active = _hovered || _dragging;
    final clamped = widget.progress.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth <= 0 ? 1.0 : constraints.maxWidth;
        double fractionFor(double dx) => (dx / width).clamp(0.0, 1.0);
        return Semantics(
          slider: true,
          value: '${(clamped * 100).round()}%',
          onIncrease: () => widget.onScrubEnd((clamped + 0.05).clamp(0.0, 1.0)),
          onDecrease: () => widget.onScrubEnd((clamped - 0.05).clamp(0.0, 1.0)),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown:
                  (d) => widget.onScrubEnd(fractionFor(d.localPosition.dx)),
              onHorizontalDragStart: (d) {
                setState(() => _dragging = true);
                widget.onScrubUpdate(fractionFor(d.localPosition.dx));
              },
              onHorizontalDragUpdate:
                  (d) => widget.onScrubUpdate(fractionFor(d.localPosition.dx)),
              onHorizontalDragEnd: (_) {
                setState(() => _dragging = false);
                widget.onScrubEnd(clamped);
              },
              onHorizontalDragCancel: () => setState(() => _dragging = false),
              child: SizedBox(
                height: 32,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: SizedBox(
                        height: active ? 6 : 4,
                        width: double.infinity,
                        child: Stack(
                          children: [
                            ColoredBox(
                              color: widget.trackColor,
                              child: const SizedBox.expand(),
                            ),
                            FractionallySizedBox(
                              widthFactor: clamped,
                              child: ColoredBox(
                                color: widget.fillColor,
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (active)
                      Positioned(
                        left: (width * clamped - 5).clamp(0.0, width - 10),
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: widget.fillColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
