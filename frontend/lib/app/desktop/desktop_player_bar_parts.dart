part of 'desktop_player_bar.dart';

/// 空闲态条：样例在没有曲目时仍保留同一块玻璃面板，只是换成引导入口。
class _IdleBar extends StatelessWidget {
  const _IdleBar({required this.onOpenMusic});

  final VoidCallback onOpenMusic;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        const SizedBox(width: 4),
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: skin.raise2,
            borderRadius: BorderRadius.circular(DesktopMetrics.radius),
          ),
          child: Icon(DesktopIcons.music, size: 22, color: skin.text3),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.desktopNothingPlaying,
                style: DesktopType.denseStrong(skin.text),
              ),
              Text(
                l10n.desktopNothingPlayingHint,
                style: DesktopType.micro(skin.text3),
              ),
            ],
          ),
        ),
        const DesktopMusicQualityBadge(frameless: true),
        const SizedBox(width: 10),
        DesktopButton(
          label: l10n.desktopOpenMusic,
          icon: DesktopIcons.chevron,
          variant: DesktopButtonVariant.soft,
          onPressed: onOpenMusic,
        ),
      ],
    );
  }
}

class _TrackCell extends StatelessWidget {
  const _TrackCell({
    required this.track,
    required this.playing,
    required this.narrow,
    required this.onOpen,
  });

  final MusicPortalTrack track;
  final bool playing;
  final bool narrow;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    return DesktopHover(
      builder:
          (context, hovered) => Tooltip(
            message: l10n.desktopOpenNowPlaying,
            child: GestureDetector(
              onTap: onOpen,
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                decoration: BoxDecoration(
                  color: hovered ? skin.raise : skin.raise.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      duration: DesktopMotion.of(context, DesktopMotion.soft),
                      curve: DesktopMotion.ease,
                      scale: hovered ? 1.03 : 1.0,
                      child: _PlayerArt(
                        track: track,
                        playing: playing,
                        size: narrow ? 48 : 56,
                        radius:
                            narrow
                                ? DesktopMetrics.radiusSm
                                : DesktopMetrics.radius,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: DesktopRise(
                                  key: ValueKey<String>(track.id),
                                  duration: DesktopMotion.pane,
                                  offset: 8,
                                  child: Text(
                                    track.title,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    style: DesktopType.bodyStrong(skin.text),
                                  ),
                                ),
                              ),
                              _PlayingMicroEq(
                                playing: playing,
                                color: skin.accent,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.artistName,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.fieldHint(skin.text3),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

/// 播放条三柱微均衡器（`playerctl.css:280-309`）：播放时平滑展开 11×11 强调色脉冲。
class _PlayingMicroEq extends StatefulWidget {
  const _PlayingMicroEq({required this.playing, required this.color});

  final bool playing;
  final Color color;

  @override
  State<_PlayingMicroEq> createState() => _PlayingMicroEqState();
}

class _PlayingMicroEqState extends State<_PlayingMicroEq>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: DesktopMotion.equalizerPulse,
  );
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync();
  }

  @override
  void didUpdateWidget(covariant _PlayingMicroEq oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.playing && !_reduced) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: DesktopMotion.of(context, DesktopMotion.fast),
      curve: DesktopMotion.ease,
      width: widget.playing ? 18 : 0,
      height: 11,
      padding: EdgeInsets.only(left: widget.playing ? 7 : 0),
      clipBehavior: Clip.hardEdge,
      decoration: const BoxDecoration(),
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: 11,
        maxWidth: 11,
        minHeight: 11,
        maxHeight: 11,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              double barHeight(double phase) {
                if (!widget.playing || _reduced) {
                  return 6;
                }
                final wave =
                    0.5 +
                    0.5 * math.sin((_controller.value * 2 * math.pi) + phase);
                return 4 + 7 * wave;
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final phase in const [0.0, 2.1, 4.2])
                    Container(
                      width: 2,
                      height: barHeight(phase),
                      decoration: BoxDecoration(
                        color: widget.color,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radiusPill,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 播放条 56×56（窄屏 48×48）圆角方形封面 + 共享元素飞入锚点。
class _PlayerArt extends StatelessWidget {
  const _PlayerArt({
    required this.track,
    required this.playing,
    required this.size,
    required this.radius,
  });

  final MusicPortalTrack track;
  final bool playing;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final br = BorderRadius.circular(radius);
    return Container(
      key: DesktopNowPlayingArtTransition.sourceKey,
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(color: skin.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 16,
            spreadRadius: -4,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: DesktopCover(
          url: track.listCoverUrl ?? track.coverUrl,
          kind: DesktopCoverKind.music,
          fallbackIcon: DesktopIcons.music,
          cacheKey: 'desktop-player-${track.id}',
          iconSize: 20,
        ),
      ),
    );
  }
}

/// 42×42 强调色主播放按钮（`playerctl.css:344-362`）。
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    super.key,
    required this.playing,
    required this.onPressed,
  });

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final label = playing ? l10n.desktopPause : l10n.desktopPlay;
    return Semantics(
      button: true,
      label: label,
      child: DesktopHover(
        builder:
            (context, hovered) => GestureDetector(
              onTap: onPressed,
              behavior: HitTestBehavior.opaque,
              child: Tooltip(
                message: label,
                child: DesktopPressScale(
                  enabled: true,
                  scale: 0.92,
                  child: AnimatedScale(
                    duration: DesktopMotion.of(
                      context,
                      DesktopMotion.playerControlSwap,
                    ),
                    curve: DesktopMotion.ease,
                    scale: hovered ? 1.06 : 1,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: skin.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: skin.accentWash(hovered ? 0.82 : 0.68),
                            blurRadius: hovered ? 22 : 18,
                            offset: Offset(0, hovered ? 8 : 6),
                            spreadRadius: -6,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        playing ? DesktopIcons.pause : DesktopIcons.play,
                        size: 20,
                        color: skin.accentInk,
                      ),
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
  }
}

/// 独立订阅 `musicPortalPlaybackTimelineProvider` 的进度条与时间文案容器。
class _IsolatedPlayerSeekBar extends StatefulWidget {
  const _IsolatedPlayerSeekBar({
    required this.durationSeconds,
    required this.showTimes,
  });

  final int durationSeconds;
  final bool showTimes;

  @override
  State<_IsolatedPlayerSeekBar> createState() => _IsolatedPlayerSeekBarState();
}

class _IsolatedPlayerSeekBarState extends State<_IsolatedPlayerSeekBar> {
  double? _scrubSeconds;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final timeline = ref.watch(musicPortalPlaybackTimelineProvider);
        final engine = ref.watch(musicAudioPlaybackProvider);
        return StreamBuilder<Duration>(
          stream: widget.durationSeconds > 0 ? null : engine.stream.duration,
          initialData: engine.state.duration,
          builder: (context, durationSnap) {
            final effectiveDuration =
                widget.durationSeconds > 0
                    ? widget.durationSeconds
                    : (durationSnap.data?.inSeconds ?? 0);
            return _PlayerSeekBar(
              timeline: timeline,
              scrubSeconds: _scrubSeconds,
              durationSeconds: effectiveDuration,
              showTimes: widget.showTimes,
              onScrub: (value) => setState(() => _scrubSeconds = value),
              onCommit: (value) {
                setState(() => _scrubSeconds = null);
                timeline.seek(Duration(milliseconds: (value * 1000).round()));
              },
            );
          },
        );
      },
    );
  }
}

class _PlayerSeekBar extends StatelessWidget {
  const _PlayerSeekBar({
    required this.timeline,
    required this.scrubSeconds,
    required this.durationSeconds,
    required this.showTimes,
    required this.onScrub,
    required this.onCommit,
  });

  final MusicPortalPlaybackTimeline timeline;
  final double? scrubSeconds;
  final int durationSeconds;
  final bool showTimes;
  final ValueChanged<double> onScrub;
  final ValueChanged<double> onCommit;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final trackColor =
        skin.isDark
            ? Colors.white.withValues(alpha: 0.20)
            : DesktopPalette.raiseBaseLight.withValues(alpha: 0.18);
    return SizedBox(
      height: DesktopMetrics.playerBarSeekHeight,
      child: StreamBuilder<Duration>(
        stream: timeline.positionStream,
        initialData: timeline.position,
        builder: (context, snapshot) {
          final positionSeconds =
              scrubSeconds ??
              (snapshot.data ?? Duration.zero).inMilliseconds / 1000;
          return Row(
            children: [
              if (showTimes) ...[
                SizedBox(
                  width: DesktopMetrics.playerBarSeekTimeWidth,
                  child: Text(
                    formatDesktopClock(
                      Duration(milliseconds: (positionSeconds * 1000).round()),
                    ),
                    textAlign: TextAlign.right,
                    style: DesktopType.numeric(skin.text3).copyWith(height: 1),
                  ),
                ),
                SizedBox(width: DesktopMetrics.playerBarSeekGap),
              ],
              Expanded(
                child: DesktopSlider(
                  height: DesktopMetrics.playerBarSeekHeight,
                  value: positionSeconds,
                  max: durationSeconds <= 0 ? 1 : durationSeconds.toDouble(),
                  trackColor: trackColor,
                  fillColor: skin.accent,
                  onChanged: durationSeconds <= 0 ? (_) {} : onScrub,
                  onCommit: durationSeconds <= 0 ? null : onCommit,
                ),
              ),
              if (showTimes) ...[
                SizedBox(width: DesktopMetrics.playerBarSeekGap),
                SizedBox(
                  width: DesktopMetrics.playerBarSeekTimeWidth,
                  child: Text(
                    formatDesktopClock(Duration(seconds: durationSeconds)),
                    textAlign: TextAlign.left,
                    style: DesktopType.numeric(skin.text3).copyWith(height: 1),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
