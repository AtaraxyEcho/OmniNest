part of 'desktop_now_playing_page.dart';

/// 桌面端居中紧凑播控底栏：
/// 波形进度条收束在 760px 视觉宽内，下方为严格对称的 5 键居中排布
/// （播放模式 · 上一首 · 主播放圆盘 · 下一首 · 悬浮音量浮层）。
class _Transport extends StatelessWidget {
  const _Transport({
    required this.trackId,
    required this.playing,
    required this.hueColor,
    required this.playMode,
    required this.position,
    required this.positionStream,
    required this.duration,
    required this.dragging,
    required this.dragValue,
    required this.volumeStream,
    required this.initialVolume,
    required this.onSeek,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onCyclePlayMode,
    required this.onPrevious,
    required this.onToggle,
    required this.onNext,
    required this.onToggleMute,
    required this.onVolumeChanged,
  });

  final String trackId;
  final bool playing;
  final Color hueColor;
  final MusicPlayMode playMode;
  final Duration position;
  final Stream<Duration> positionStream;
  final Duration duration;
  final bool dragging;
  final double? dragValue;
  final Stream<double> volumeStream;
  final double initialVolume;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onDragStart;
  final ValueChanged<double> onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onCyclePlayMode;
  final VoidCallback onPrevious;
  final VoidCallback onToggle;
  final VoidCallback onNext;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onVolumeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final maxMs =
        duration.inMilliseconds <= 0 ? 1.0 : duration.inMilliseconds.toDouble();
    final modeIcon = switch (playMode) {
      MusicPlayMode.sequential => DesktopIcons.listOrder,
      MusicPlayMode.repeatAll => DesktopIcons.repeatAll,
      MusicPlayMode.shuffle => DesktopIcons.shuffle,
      MusicPlayMode.repeatOne => DesktopIcons.repeatOne,
    };
    final modeLabel = switch (playMode) {
      MusicPlayMode.sequential => l10n.desktopPlayInOrder,
      MusicPlayMode.repeatAll => l10n.desktopRepeatAll,
      MusicPlayMode.shuffle => l10n.desktopShuffle,
      MusicPlayMode.repeatOne => l10n.desktopRepeatOne,
    };
    final modeActive = playMode != MusicPlayMode.sequential;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StreamBuilder<Duration>(
              stream: positionStream,
              initialData: position,
              builder: (context, snapshot) {
                final liveMs = (snapshot.data ?? position).inMilliseconds
                    .toDouble()
                    .clamp(0.0, maxMs);
                final shownMs =
                    dragging && dragValue != null
                        ? dragValue!.clamp(0.0, maxMs)
                        : liveMs;
                final shownDuration = Duration(milliseconds: shownMs.round());
                final remaining =
                    duration > shownDuration
                        ? duration - shownDuration
                        : Duration.zero;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 44),
                      child: Text(
                        formatDesktopClock(shownDuration),
                        style: DesktopType.numeric(
                          Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: RepaintBoundary(
                        child: _WaveSeek(
                          trackId: trackId,
                          hueColor: hueColor,
                          position: shownDuration,
                          duration: duration,
                          playing: playing,
                          onDragStart: onDragStart,
                          onDragUpdate:
                              (value) =>
                                  onDragUpdate(value.inMilliseconds.toDouble()),
                          onCommit: (value) {
                            onDragEnd();
                            onSeek(value);
                          },
                          onDragCancel: onDragEnd,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 44),
                      child: Text(
                        '-${formatDesktopClock(remaining)}',
                        textAlign: TextAlign.right,
                        style: DesktopType.numeric(
                          Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 64,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    DesktopIconButton(
                      key: const ValueKey('desktop-np-mode'),
                      icon: modeIcon,
                      size: 38,
                      iconSize: 18,
                      active: modeActive,
                      color:
                          modeActive
                              ? skin.accent
                              : Colors.white.withValues(alpha: 0.78),
                      tooltip: '$modeLabel — ${l10n.desktopClickToSwitch}',
                      onPressed: onCyclePlayMode,
                    ),
                    const SizedBox(width: 22),
                    DesktopIconButton(
                      key: const ValueKey('desktop-np-previous'),
                      icon: DesktopIcons.previous,
                      size: 40,
                      iconSize: 21,
                      color: Colors.white.withValues(alpha: 0.90),
                      tooltip: l10n.desktopPrevious,
                      onPressed: onPrevious,
                    ),
                    const SizedBox(width: 18),
                    Tooltip(
                      message: playing ? l10n.desktopPause : l10n.desktopPlay,
                      child: DesktopHover(
                        cursor: SystemMouseCursors.click,
                        builder:
                            (context, hovered) => GestureDetector(
                              key: const ValueKey('desktop-np-play'),
                              onTap: onToggle,
                              child: AnimatedScale(
                                scale: hovered ? 1.06 : 1.0,
                                duration: DesktopMotion.of(
                                  context,
                                  DesktopMotion.springHover,
                                ),
                                curve: DesktopMotion.spring,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.09),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.12,
                                      ),
                                    ),
                                  ),
                                  child: Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.42,
                                          ),
                                          blurRadius: 20,
                                          offset: const Offset(0, 8),
                                          spreadRadius: -4,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      playing
                                          ? DesktopIcons.pause
                                          : DesktopIcons.play,
                                      size: 22,
                                      color: const Color(0xFF07090B),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    DesktopIconButton(
                      key: const ValueKey('desktop-np-next'),
                      icon: DesktopIcons.next,
                      size: 40,
                      iconSize: 21,
                      color: Colors.white.withValues(alpha: 0.90),
                      tooltip: l10n.desktopNext,
                      onPressed: onNext,
                    ),
                    const SizedBox(width: 22),
                    StreamBuilder<double>(
                      stream: volumeStream,
                      initialData: initialVolume,
                      builder: (context, snapshot) {
                        final vol = (snapshot.data ?? initialVolume).clamp(
                          0.0,
                          100.0,
                        );
                        return _NowPlayingVolumePopover(
                          volume: vol,
                          onVolumeChanged: onVolumeChanged,
                          onToggleMute: onToggleMute,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 沉浸播放页居中底栏的悬浮垂直音量胶囊：
/// 悬停或点击向上弹出 46px 磨砂胶囊滑条，支持滚轮 ±5% 与右键静音，
/// 按钮本体保持 38px 占宽以与左侧播放模式严格对称。
class _NowPlayingVolumePopover extends StatefulWidget {
  const _NowPlayingVolumePopover({
    required this.volume,
    required this.onVolumeChanged,
    required this.onToggleMute,
  });

  final double volume;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;

  @override
  State<_NowPlayingVolumePopover> createState() =>
      _NowPlayingVolumePopoverState();
}

class _NowPlayingVolumePopoverState extends State<_NowPlayingVolumePopover>
    with SingleTickerProviderStateMixin {
  final LayerLink _link = LayerLink();
  final Object _tapRegionGroup = Object();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: DesktopMotion.volumePop,
    reverseDuration: DesktopMotion.fast,
  );
  OverlayEntry? _entry;
  Timer? _hoverCloseTimer;
  bool _open = false;
  bool _buttonHovered = false;
  bool _panelHovered = false;
  bool _draggingSlider = false;

  @override
  void didUpdateWidget(covariant _NowPlayingVolumePopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_open && oldWidget.volume != widget.volume) {
      _entry?.markNeedsBuild();
    }
  }

  @override
  void deactivate() {
    _hoverCloseTimer?.cancel();
    _hoverCloseTimer = null;
    if (_open) {
      _open = false;
      _removeEntry();
    }
    super.deactivate();
  }

  @override
  void dispose() {
    _hoverCloseTimer?.cancel();
    _removeEntry();
    _anim.dispose();
    super.dispose();
  }

  IconData _iconFor(double v) {
    if (v <= 0) return DesktopIcons.mute;
    if (v <= 50) return DesktopIcons.volumeLow;
    return DesktopIcons.volume;
  }

  void _handleWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final step = event.scrollDelta.dy < 0 ? 5.0 : -5.0;
    widget.onVolumeChanged((widget.volume + step).clamp(0.0, 100.0));
  }

  void _onButtonHover(bool hovered) {
    _buttonHovered = hovered;
    if (hovered) {
      _hoverCloseTimer?.cancel();
      _show();
    } else {
      _scheduleHoverClose();
    }
  }

  void _onPanelHover(bool hovered) {
    _panelHovered = hovered;
    if (hovered) {
      _hoverCloseTimer?.cancel();
    } else {
      _scheduleHoverClose();
    }
  }

  void _scheduleHoverClose() {
    _hoverCloseTimer?.cancel();
    if (_buttonHovered || _panelHovered || _draggingSlider) {
      return;
    }
    _hoverCloseTimer = Timer(DesktopMotion.fast, () {
      if (!mounted) return;
      if (!_buttonHovered && !_panelHovered && !_draggingSlider) {
        _close();
      }
    });
  }

  void _toggle() {
    _hoverCloseTimer?.cancel();
    if (_open) {
      _close();
    } else {
      _show();
    }
  }

  void _show() {
    if (_open || _entry != null) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    setState(() => _open = true);
    final entry = OverlayEntry(builder: _buildOverlay);
    _entry = entry;
    overlay.insert(entry);
    final dur = DesktopMotion.of(context, DesktopMotion.volumePop);
    _anim.duration = dur;
    if (dur == Duration.zero) {
      _anim.value = 1;
    } else {
      _anim.forward(from: 0);
    }
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _entry?.markNeedsBuild();
    final dur = DesktopMotion.of(context, DesktopMotion.fast);
    _anim.reverseDuration = dur;
    if (dur == Duration.zero) {
      _removeEntry();
    } else {
      _anim.reverse().whenComplete(() {
        if (!_open) {
          _removeEntry();
        }
      });
    }
  }

  void _removeEntry() {
    final entry = _entry;
    _entry = null;
    entry?.remove();
    entry?.dispose();
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final pct = widget.volume.round().clamp(0, 100);
    final icon = _iconFor(widget.volume);
    final radius = BorderRadius.circular(DesktopMetrics.radiusCapsule);

    final decoration =
        solidSurface
            ? BoxDecoration(
              color: DesktopPalette.solidVolumePopDark,
              borderRadius: radius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            )
            : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DesktopPalette.cardBaseDark.withValues(alpha: 0.68),
                  DesktopPalette.stageBlack.withValues(alpha: 0.58),
                ],
              ),
              borderRadius: radius,
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            );

    final capsule = DesktopSurfaceContext(
      onCardSurface: true,
      child: Listener(
        onPointerSignal: _handleWheel,
        child: Container(
          key: const ValueKey('desktop-np-volume-popover'),
          width: 46,
          padding: const EdgeInsets.fromLTRB(0, 11, 0, 8),
          decoration: decoration,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pct',
                style: DesktopType.quietMicro(
                  Colors.white.withValues(alpha: 0.80),
                ).copyWith(fontWeight: FontWeight.w600, height: 1),
              ),
              const SizedBox(height: 9),
              _NowPlayingVerticalSlider(
                value: widget.volume,
                accent: skin.accent,
                onChanged: widget.onVolumeChanged,
                onDragStateChanged: (dragging) {
                  _draggingSlider = dragging;
                  if (!dragging) {
                    _scheduleHoverClose();
                  }
                },
              ),
              const SizedBox(height: 9),
              Tooltip(
                message: l10n.desktopMute,
                preferBelow: true,
                verticalOffset: 18,
                child: DesktopIconButton(
                  key: const ValueKey('desktop-np-mute'),
                  icon: icon,
                  size: 30,
                  iconSize: 15,
                  active: widget.volume <= 0,
                  color:
                      widget.volume <= 0
                          ? skin.accent
                          : Colors.white.withValues(alpha: 0.82),
                  onPressed: widget.onToggleMute,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final visual = DesktopOutsetShadow(
      borderRadius: radius,
      shadows:
          solidSurface
              ? const <BoxShadow>[]
              : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.68),
                  blurRadius: 42,
                  spreadRadius: -12,
                  offset: const Offset(0, 20),
                ),
              ],
      child:
          solidSurface
              ? ClipRRect(borderRadius: radius, child: capsule)
              : DesktopGlassSurface(
                borderRadius: radius,
                blur: 28,
                saturation: 1.9,
                brightness: 1.04,
                child: capsule,
              ),
    );

    return Stack(
      children: [
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.topCenter,
          followerAnchor: Alignment.bottomCenter,
          // 底部留出 12px 透明桥接区并包入 MouseRegion，指针从按钮直上滑入胶囊不会断悬停。
          child: MouseRegion(
            onEnter: (_) => _onPanelHover(true),
            onExit: (_) => _onPanelHover(false),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TapRegion(
                groupId: _tapRegionGroup,
                onTapOutside: (_) => _close(),
                child: Material(
                  type: MaterialType.transparency,
                  child: IgnorePointer(
                    ignoring: !_open,
                    child: AnimatedBuilder(
                      animation: _anim,
                      builder: (context, child) {
                        final t = DesktopMotion.volumePopCurve
                            .transform(_anim.value)
                            .clamp(0.0, 1.2);
                        final op = _anim.value.clamp(0.0, 1.0);
                        return Opacity(
                          opacity: op,
                          alwaysIncludeSemantics: true,
                          child: Transform.translate(
                            offset: Offset(0, 10 * (1 - op)),
                            child: Transform.scale(
                              scale: 0.92 + 0.08 * t,
                              alignment: Alignment.bottomCenter,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: visual,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final pct = widget.volume.round().clamp(0, 100);
    final muted = widget.volume <= 0;
    // 悬停即弹出上方垂直音量胶囊（内置实时百分比与静音键），触发按钮不叠视觉 Tooltip
    // 以避免浮层碰撞遮挡，读屏语义仍由 Semantics 完整提供。
    return Semantics(
      label: '${l10n.desktopMute} · $pct%',
      child: MouseRegion(
        onEnter: (_) => _onButtonHover(true),
        onExit: (_) => _onButtonHover(false),
        child: TapRegion(
          groupId: _tapRegionGroup,
          child: CompositedTransformTarget(
            link: _link,
            child: Listener(
              onPointerSignal: _handleWheel,
              child: GestureDetector(
                onSecondaryTap: widget.onToggleMute,
                child: DesktopIconButton(
                  key: const ValueKey('desktop-np-volume'),
                  icon: _iconFor(widget.volume),
                  size: 38,
                  iconSize: 18,
                  active: _open,
                  color:
                      _open
                          ? skin.accent
                          : Colors.white.withValues(alpha: muted ? 0.52 : 0.78),
                  onPressed: _toggle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NowPlayingVerticalSlider extends StatefulWidget {
  const _NowPlayingVerticalSlider({
    required this.value,
    required this.accent,
    required this.onChanged,
    required this.onDragStateChanged,
  });

  final double value;
  final Color accent;
  final ValueChanged<double> onChanged;
  final ValueChanged<bool> onDragStateChanged;

  @override
  State<_NowPlayingVerticalSlider> createState() =>
      _NowPlayingVerticalSliderState();
}

class _NowPlayingVerticalSliderState extends State<_NowPlayingVerticalSlider> {
  static const double _trackHeight = 112;
  bool _hovered = false;
  bool _dragging = false;

  void _updateFromDy(double dy) {
    final ratio = (1.0 - dy / _trackHeight).clamp(0.0, 1.0);
    widget.onChanged(ratio * 100.0);
  }

  void _setDragging(bool dragging) {
    if (_dragging == dragging) return;
    setState(() => _dragging = dragging);
    widget.onDragStateChanged(dragging);
  }

  @override
  Widget build(BuildContext context) {
    final fraction = (widget.value / 100.0).clamp(0.0, 1.0);
    final active = _hovered || _dragging;
    final trackW = active ? 7.0 : 5.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _updateFromDy(d.localPosition.dy),
        onVerticalDragStart: (d) {
          _setDragging(true);
          _updateFromDy(d.localPosition.dy);
        },
        onVerticalDragUpdate: (d) => _updateFromDy(d.localPosition.dy),
        onVerticalDragEnd: (_) => _setDragging(false),
        onVerticalDragCancel: () => _setDragging(false),
        child: SizedBox(
          width: 28,
          height: _trackHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                curve: DesktopMotion.ease,
                width: trackW,
                height: _trackHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusPill,
                  ),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: fraction,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.accent,
                        borderRadius: BorderRadius.circular(
                          DesktopMetrics.radiusPill,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: fraction * _trackHeight - 6.5,
                child: AnimatedScale(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  scale: active ? 1.06 : 0.86,
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.08),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.38),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 纯文本歌词回退：仅在无任何时间轴时按行展示。
List<String> _plainLyricLines(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return const <String>[];
  }
  final tag = RegExp(r'\[\d{1,2}:\d{2}(?:[.:]\d{1,3})?\]');
  return raw
      .split('\n')
      .map((line) => line.replaceAll(tag, '').trim())
      .where(
        (line) =>
            line.isNotEmpty &&
            !line.startsWith('[') &&
            !line.startsWith('{"t"') &&
            !line.startsWith('{"c"'),
      )
      .toList(growable: false);
}

/// 队列行的时长（样例 `.q-row time`）：秒数缺失时留空而不是显示 0:00。
String _queueDuration(int? seconds) {
  if (seconds == null || seconds <= 0) {
    return '';
  }
  return formatDesktopClock(Duration(seconds: seconds));
}
