part of 'music_mobile_now_playing.dart';

/// 播放页收藏心形钮（对齐原型 `44×44` 毛玻璃圆底 + 珊瑚实心 + 扩散光环）。
class _CoralHeartButton extends StatefulWidget {
  const _CoralHeartButton({
    required this.favorite,
    required this.tooltip,
    required this.onPressed,
  });

  static const double _diameter = 44.0;
  static const double _iconSize = 20.0;

  final bool favorite;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  State<_CoralHeartButton> createState() => _CoralHeartButtonState();
}

class _CoralHeartButtonState extends State<_CoralHeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _popController;

  @override
  void initState() {
    super.initState();
    _popController = AnimationController(
      vsync: this,
      duration: MotionToken.heartPop,
    );
  }

  @override
  void didUpdateWidget(_CoralHeartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.favorite && widget.favorite) {
      if (!MotionToken.prefersReduced(context)) {
        _popController.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _popController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    // 统一采用音乐红心强调色，确保已收藏状态在手机与平板端均清晰醒目。
    const activeColor = MusicChromeColors.favoriteHeart;
    return Semantics(
      button: true,
      toggled: widget.favorite,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap:
                widget.onPressed == null
                    ? null
                    : () {
                      if (widget.favorite) {
                        OmniHaptic.tap();
                      } else {
                        OmniHaptic.success();
                      }
                      widget.onPressed?.call();
                    },
            child: ClipOval(
              child: MobileEnvBlur(
                sigma: 14,
                child: AnimatedContainer(
                  duration: MotionToken.reduced(context, MotionToken.press),
                  curve: MotionToken.easeOutMobile,
                  width: _CoralHeartButton._diameter,
                  height: _CoralHeartButton._diameter,
                  alignment: Alignment.center,
                  // 对齐原型 nowplaying.css:142,157 `.np-heart`：仅半透毛玻璃圆底，无边框与发光投影。
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color:
                        widget.favorite
                            ? activeColor.withValues(alpha: 0.16)
                            : env.ink.withValues(alpha: 0.10),
                  ),
                  child: AnimatedBuilder(
                    animation: _popController,
                    builder: (context, child) {
                      final t = _popController.value;
                      final scale =
                          t == 0
                              ? 1.0
                              : t < 0.45
                              ? 1.0 + (0.32 * (t / 0.45))
                              : t < 0.75
                              ? 1.32 - (0.42 * ((t - 0.45) / 0.30))
                              : 0.90 + (0.10 * ((t - 0.75) / 0.25));
                      final ringOpacity =
                          t > 0 && t < 1 ? (1.0 - t) * 0.65 : 0.0;
                      final ringScale = 0.8 + t * 1.1;
                      return Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          if (ringOpacity > 0.01)
                            Transform.scale(
                              scale: ringScale,
                              child: Container(
                                width: _CoralHeartButton._diameter * 0.56,
                                height: _CoralHeartButton._diameter * 0.56,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: activeColor.withValues(
                                      alpha: ringOpacity,
                                    ),
                                    width: 1.8,
                                  ),
                                ),
                              ),
                            ),
                          Transform.scale(scale: scale, child: child),
                        ],
                      );
                    },
                    child: OmniIcon(
                      icon: OmniIcons.heart,
                      size: _CoralHeartButton._iconSize,
                      color: widget.favorite ? activeColor : env.ink,
                      filled: widget.favorite,
                    ),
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

/// 进度行（样例 `scrubber`）：进度轨（拖拽按压加粗）+ 双端时间。
class _MobileProgress extends StatefulWidget {
  const _MobileProgress({
    required this.player,
    required this.enabled,
    required this.onSeek,
  });

  final MusicAudioPlayback player;
  final bool enabled;

  /// 进度跳转经播放会话，避免与切歌加载竞争。
  final Future<void> Function(Duration position) onSeek;

  @override
  State<_MobileProgress> createState() => _MobileProgressState();
}

class _MobileProgressState extends State<_MobileProgress> {
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<Duration>(
      stream: widget.player.stream.duration,
      initialData: widget.player.state.duration,
      builder: (context, durationSnapshot) {
        final duration = durationSnapshot.data ?? Duration.zero;
        final totalMs = duration.inMilliseconds;
        return MusicThrottledPositionBuilder(
          player: widget.player,
          builder: (context, position) {
            final progress =
                totalMs <= 0
                    ? 0.0
                    : (position.inMilliseconds / totalMs)
                        .clamp(0.0, 1.0)
                        .toDouble();
            final remaining =
                duration > position ? duration - position : Duration.zero;
            return Column(
              children: [
                Listener(
                  onPointerDown: (_) => setState(() => _dragging = true),
                  onPointerUp: (_) => setState(() => _dragging = false),
                  onPointerCancel: (_) => setState(() => _dragging = false),
                  child: MusicPlaybackProgressBar(
                    value: progress,
                    semanticLabel: l10n.portalMusicVisualizerSeek,
                    trackHeight: _dragging ? 10 : 6,
                    // 样例进度轨已播段为酸绿（--accent），右侧显示剩余时间。
                    activeColor: context.env.accent,
                    inactiveColor: context.env.line15,
                    thumbColor: Colors.white,
                    thumbRadius: 8,
                    onChanged:
                        widget.enabled && totalMs > 0
                            ? (value) => unawaited(
                              widget.onSeek(
                                Duration(
                                  milliseconds: (totalMs * value).round(),
                                ),
                              ),
                            )
                            : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Text(
                        _formatDuration(position),
                        style: _timeStyle(context.env),
                      ),
                      const Spacer(),
                      Text(
                        '-${_formatDuration(remaining)}',
                        style: _timeStyle(context.env),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  TextStyle _timeStyle(MobileEnvPalette env) => TextStyle(
    color: env.inkFaint,
    fontSize: AppTypography.labelSmall,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

/// 五控制行（原型 `App.tsx:346-352` `.np-ctl`）：模式 / 上一首 / 播放 /
/// 下一首 / 队列。
///
/// 左侧是**一颗**轮换钮，点击按 `order → loop → shuffle → one` 前进一档，
/// 图标随当前档变化（原型 `ModeButton`）；右端是打开播放队列的入口。
/// 此前用"随机开关 + 循环开关"两颗独立钮，与原型不符。
class _MobileTransportRow extends StatelessWidget {
  const _MobileTransportRow({
    required this.enabled,
    required this.isPlaying,
    required this.playMode,
    required this.onRequestPlayMode,
    required this.onPrevious,
    required this.onNext,
    required this.onTogglePlayback,
    required this.onOpenQueue,
    this.primaryDiameter = 72.0,
    this.compactButtons = false,
    this.sideDiameterOverride,
    this.sideIconSize = 30.0,
    this.showQueueButton = true,
    this.trailingActionIcon,
    this.trailingActionTooltip,
    this.onTrailingAction,
    this.minimal = false,
  });

  final bool enabled;
  final bool isPlaying;
  final MusicPlayMode playMode;
  final void Function(MusicPlayMode mode) onRequestPlayMode;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onTogglePlayback;

  /// 原型 5 键的右端是队列入口；平板分栏已有常驻队列标签时可改用 [trailingActionIcon]。
  final VoidCallback onOpenQueue;
  final double primaryDiameter;

  /// 窄横屏（如 700×400）右列放不下原型 56/44 尺寸时退回 48 命中盒。
  final bool compactButtons;

  /// 歌词页原型切歌键 52px；封面页保持 56px。
  final double? sideDiameterOverride;

  /// 切歌图标字号：封面页 30px、歌词页 26px（对齐原型 NowPlaying）。
  final double sideIconSize;
  final bool showQueueButton;
  final OmniIconsData? trailingActionIcon;
  final String? trailingActionTooltip;
  final VoidCallback? onTrailingAction;

  /// 手机歌词页精简三键模式：只保留上一首 / 播放 / 下一首，腾出更多歌词高度。
  final bool minimal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sideDiameter = sideDiameterOverride ?? (compactButtons ? 48.0 : 56.0);
    final modeDiameter = compactButtons ? 48.0 : 44.0;
    // 原型 `ModeButton`：一颗钮，按枚举顺序前进一档，图标随四档切换。
    final (modeIcon, modeLabel) = switch (playMode) {
      MusicPlayMode.sequential => (
        OmniIcons.orderPlay,
        l10n.musicPlayModeSequential,
      ),
      MusicPlayMode.repeatAll => (OmniIcons.repeat, l10n.musicRepeatAll),
      MusicPlayMode.shuffle => (OmniIcons.shuffle, l10n.musicShuffle),
      MusicPlayMode.repeatOne => (OmniIcons.repeatOne, l10n.musicRepeatOne),
    };
    final modeActive = playMode != MusicPlayMode.sequential;
    final env = context.env;
    if (minimal) {
      return Padding(
        padding: EdgeInsets.fromLTRB(0, primaryDiameter <= 50 ? 6 : 10, 0, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: l10n.musicDeckPrevious,
              onPressed: enabled ? onPrevious : null,
              style: IconButton.styleFrom(
                foregroundColor: env.ink,
                minimumSize: Size.square(sideDiameter),
              ),
              icon: OmniIcon(icon: OmniIcons.previous, size: sideIconSize),
            ),
            const SizedBox(width: 28),
            _MobilePrimaryPlayButton(
              isPlaying: isPlaying,
              tooltip: isPlaying ? l10n.musicPause : l10n.musicPlay,
              onPressed: enabled ? onTogglePlayback : null,
              diameter: primaryDiameter,
            ),
            const SizedBox(width: 28),
            IconButton(
              tooltip: l10n.musicDeckNext,
              onPressed: enabled ? onNext : null,
              style: IconButton.styleFrom(
                foregroundColor: env.ink,
                minimumSize: Size.square(sideDiameter),
              ),
              icon: OmniIcon(icon: OmniIcons.next, size: sideIconSize),
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final trailing =
            showQueueButton
                ? _MobileModeButton(
                  tooltip: l10n.musicQueueTitle,
                  vector: OmniIcons.queue,
                  active: false,
                  diameter: modeDiameter,
                  onPressed: enabled ? onOpenQueue : null,
                )
                : trailingActionIcon != null
                ? _MobileModeButton(
                  tooltip: trailingActionTooltip ?? '',
                  vector: trailingActionIcon!,
                  active: false,
                  diameter: modeDiameter,
                  onPressed: onTrailingAction,
                )
                : SizedBox.square(dimension: modeDiameter);
        final row = Padding(
          padding: EdgeInsets.fromLTRB(
            0,
            primaryDiameter <= 56 ? 8 : 16,
            0,
            14,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MobileModeButton(
                    tooltip: modeLabel,
                    vector: modeIcon,
                    active: modeActive,
                    diameter: modeDiameter,
                    onPressed:
                        enabled
                            ? () => onRequestPlayMode(_nextMode(playMode))
                            : null,
                  ),
                  IconButton(
                    tooltip: l10n.musicDeckPrevious,
                    onPressed: enabled ? onPrevious : null,
                    style: IconButton.styleFrom(
                      foregroundColor: env.ink,
                      minimumSize: Size.square(sideDiameter),
                    ),
                    icon: OmniIcon(
                      icon: OmniIcons.previous,
                      size: sideIconSize,
                    ),
                  ),
                  _MobilePrimaryPlayButton(
                    isPlaying: isPlaying,
                    tooltip: isPlaying ? l10n.musicPause : l10n.musicPlay,
                    onPressed: enabled ? onTogglePlayback : null,
                    diameter: primaryDiameter,
                  ),
                  IconButton(
                    tooltip: l10n.musicDeckNext,
                    onPressed: enabled ? onNext : null,
                    style: IconButton.styleFrom(
                      foregroundColor: env.ink,
                      minimumSize: Size.square(sideDiameter),
                    ),
                    icon: OmniIcon(icon: OmniIcons.next, size: sideIconSize),
                  ),
                  trailing,
                ],
              ),
            ),
          ),
        );
        // 320 级极窄屏才整体缩放，其余宽度由 maxWidth 420 居中限宽保持紧凑节奏。
        if (constraints.maxWidth < 280) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: row,
          );
        }
        return row;
      },
    );
  }
}

/// 四态轮换的下一档：order → loop → shuffle → one → order。
MusicPlayMode _nextMode(MusicPlayMode mode) {
  const order = [
    MusicPlayMode.sequential,
    MusicPlayMode.repeatAll,
    MusicPlayMode.shuffle,
    MusicPlayMode.repeatOne,
  ];
  return order[(order.indexOf(mode) + 1) % order.length];
}

/// 随机 / 循环开关钮：48 命中、图标 20，未点亮用次级白、点亮用酸绿。
class _MobileModeButton extends StatelessWidget {
  const _MobileModeButton({
    required this.tooltip,
    required this.vector,
    required this.active,
    required this.onPressed,
    this.diameter = 42,
  });

  final String tooltip;
  final OmniIconsData vector;
  final bool active;
  final VoidCallback? onPressed;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final motionDisabled = MotionToken.prefersReduced(context);
    return Semantics(
      button: true,
      toggled: active ? true : null,
      child: IconButton(
        tooltip: tooltip,
        onPressed:
            onPressed == null
                ? null
                : () {
                  OmniHaptic.tap();
                  onPressed!();
                },
        style: IconButton.styleFrom(
          foregroundColor: active ? context.env.accent : context.env.inkMuted,
          backgroundColor:
              active ? context.env.ink.withValues(alpha: 0.14) : null,
          minimumSize: Size.square(diameter),
        ),
        icon: TweenAnimationBuilder<double>(
          // 原型 `.np-mode`：切模式时从 scale(0.7) rotate(-14deg) 弹回正位。
          key: ValueKey<OmniIconsData>(vector),
          tween: Tween<double>(begin: motionDisabled ? 1.0 : 0.0, end: 1.0),
          duration: MotionToken.reduced(context, MotionToken.normal),
          curve: MotionToken.easeOutMobile,
          builder: (context, t, child) {
            final scale = 0.7 + 0.3 * t;
            final angle = -0.2443 * (1.0 - t); // -14deg -> 0
            return Transform.scale(
              scale: scale,
              child: Transform.rotate(angle: angle, child: child),
            );
          },
          child: OmniIcon(icon: vector, size: 22),
        ),
      ),
    );
  }
}

/// 头部玻璃圆钮（样例 `.icon-button` 48×48）：返回与 ⋯ 同一档位。
///
/// 图标恒用样例同源矢量：稿子里这两枚都是 `arrow` / `more` 描边图元，
/// 不留 Material 字形。
class _MobileHeaderButton extends StatelessWidget {
  const _MobileHeaderButton({
    required this.tooltip,
    required this.vector,
    required this.onPressed,
  });

  final String tooltip;
  final OmniIconsData vector;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: ClipOval(
        child: MobileEnvBlur(
          sigma: 14,
          child: IconButton(
            onPressed: onPressed,
            style: IconButton.styleFrom(
              foregroundColor: context.env.ink,
              // 原型 .icon-button：rgba(tint,.12)，不是深色实底。
              backgroundColor: context.env.ink.withValues(alpha: 0.12),
              side: BorderSide(color: context.env.line10),
              minimumSize: const Size(48, 48),
              maximumSize: const Size(48, 48),
            ),
            icon: OmniIcon(icon: vector, size: 22, color: context.env.ink),
          ),
        ),
      ),
    );
  }
}

/// 封面页主播放/暂停圆钮（原型 `.np-play`：72px 实底酸绿圆盘 + 酸绿柔和投影 + 填充矢量图标）。
class _MobilePrimaryPlayButton extends StatefulWidget {
  const _MobilePrimaryPlayButton({
    required this.isPlaying,
    required this.tooltip,
    required this.onPressed,
    required this.diameter,
  });

  final bool isPlaying;
  final String tooltip;
  final VoidCallback? onPressed;
  final double diameter;

  @override
  State<_MobilePrimaryPlayButton> createState() =>
      _MobilePrimaryPlayButtonState();
}

class _MobilePrimaryPlayButtonState extends State<_MobilePrimaryPlayButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final enabled = widget.onPressed != null;
    final iconSize = widget.diameter >= 70 ? 30.0 : 26.0;
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.tooltip,
        child: AnimatedScale(
          scale: _pressed && enabled ? 0.94 : 1.0,
          duration: MotionToken.reduced(context, MotionToken.fast),
          curve: MotionToken.easeOutMobile,
          child: Container(
            width: widget.diameter,
            height: widget.diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: enabled ? env.accent : env.ink.withValues(alpha: 0.08),
              boxShadow:
                  enabled
                      ? <BoxShadow>[
                        BoxShadow(
                          color: env.accent.withValues(alpha: 0.45),
                          blurRadius: 30,
                          spreadRadius: -10,
                          offset: const Offset(0, 14),
                        ),
                      ]
                      : const <BoxShadow>[],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap:
                    enabled
                        ? () {
                          OmniHaptic.tap();
                          widget.onPressed!();
                        }
                        : null,
                onHighlightChanged:
                    enabled
                        ? (value) => setState(() => _pressed = value)
                        : null,
                splashColor: env.onAccent.withValues(alpha: 0.16),
                highlightColor: env.onAccent.withValues(alpha: 0.08),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: MotionToken.reduced(context, MotionToken.fast),
                    layoutBuilder: excludeExitingSemanticsStack,
                    transitionBuilder:
                        (child, animation) => FadeTransition(
                          opacity: animation,
                          alwaysIncludeSemantics: true,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.84,
                              end: 1.0,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                    child: OmniIcon(
                      key: ValueKey<bool>(widget.isPlaying),
                      icon: widget.isPlaying ? OmniIcons.pause : OmniIcons.play,
                      size: iconSize,
                      filled: true,
                      color:
                          enabled
                              ? env.onAccent
                              : env.inkMuted.withValues(alpha: 0.5),
                    ),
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
