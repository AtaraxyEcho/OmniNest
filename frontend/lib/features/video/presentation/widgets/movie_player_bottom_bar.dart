import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/core/widgets/animated_switcher_semantics.dart';
import 'package:omninest/features/video/domain/movie_models.dart'
    hide SubtitleTrack;
import 'package:omninest/features/video/presentation/widgets/movie_player_controls.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_icons.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_progress_bar.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_volume.dart';

/// 播放器底部控制栏，根据输入方式使用桌面或移动布局。
class MoviePlayerBottomBar extends StatelessWidget {
  const MoviePlayerBottomBar({
    required this.plan,
    required this.polledPosition,
    required this.playerDuration,
    required this.bufferProgress,
    required this.isSeeking,
    required this.seekValue,
    required this.onSeekStart,
    required this.onSeeking,
    required this.onSeekEnd,
    required this.onMouseActivity,
    required this.volume,
    required this.isMuted,
    required this.onToggleMute,
    required this.onVolumeChanged,
    required this.setPlayerVolume,
    required this.playbackSpeed,
    required this.activeSubtitleId,
    required this.onAudioTap,
    required this.onSubtitleTap,
    required this.onSpeedTap,
    required this.onSettingsTap,
    required this.onFullscreenTap,
    required this.isFullscreen,
    required this.formatDuration,
    required this.playing,
    this.initialPlaying = false,
    required this.onPlayPause,
    required this.isMobile,
    this.onPreviousEpisode,
    this.onNextEpisode,
    this.onSeekBackward,
    this.onSeekForward,
    this.onRotateTap,
    this.isLandscapeOrientation = false,
    super.key,
  });

  final PlaybackPlan plan;
  final ValueNotifier<Duration> polledPosition;
  final Duration playerDuration;
  final ValueListenable<double> bufferProgress;
  final bool isSeeking;
  final double seekValue;
  final void Function(double) onSeekStart;
  final void Function(double) onSeeking;
  final void Function(double) onSeekEnd;
  final VoidCallback onMouseActivity;
  final double volume;
  final bool isMuted;
  final VoidCallback onToggleMute;
  final void Function(double) onVolumeChanged;
  final void Function(double) setPlayerVolume;
  final double playbackSpeed;
  final int? activeSubtitleId;
  final VoidCallback? onAudioTap;
  final VoidCallback onSubtitleTap;
  final VoidCallback onSpeedTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onFullscreenTap;
  final bool isFullscreen;
  final String Function(Duration) formatDuration;
  final Stream<bool> playing;
  final bool initialPlaying;
  final VoidCallback onPlayPause;
  final bool isMobile;
  final VoidCallback? onPreviousEpisode;
  final VoidCallback? onNextEpisode;
  final VoidCallback? onSeekBackward;
  final VoidCallback? onSeekForward;

  /// 横竖屏手动旋转入口：null（Web/桌面）时隐藏旋转钮。
  final VoidCallback? onRotateTap;

  /// 当前生效方向（手动锁或设备方向），驱动旋转钮图标状态。
  final bool isLandscapeOrientation;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        final controlMaxWidth = constraints.maxWidth;
        final density = _resolveDensity(controlMaxWidth, textScale);
        final animationsDisabled = MediaQuery.disableAnimationsOf(context);
        // 样例 `.v-bar` 的左右内距固定 28px；移动端沿用比例内距，
        // 窄屏上 28px 会把两枚时间挤掉。
        final horizontalPadding =
            isMobile ? (controlMaxWidth * 0.012).clamp(12.0, 22.0) : 28.0;
        // 桌面无边框/全屏贴底：不再按窗口高度百分比抬升（4K 下会把
        // 底栏浮到离屏幕底很远）。系统安全区仅在非全屏时参与。
        final mediaQuery = MediaQuery.of(context);
        final systemBottom = isFullscreen ? 0.0 : mediaQuery.viewPadding.bottom;
        final bottomInset =
            switch ((isFullscreen, isMobile)) {
              (true, true) => 12.0,
              (false, true) => 8.0,
              (_, false) => 0.0,
            } +
            systemBottom;
        // 样例底栏上方有 70px 渐变（`.v-bar { padding-top: 70px }`），
        // 让文字压在画面上时不贴边；移动端保持紧凑。
        final topPadding =
            isMobile
                ? (mediaQuery.size.height * (isFullscreen ? 0.028 : 0.024))
                    .clamp(20.0, 40.0)
                : 70.0;

        // 渐变铺满窗口底缘；全屏时不叠 SafeArea，避免任务栏残留 padding。
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.transparent, context.videoColors.playerBarBg],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SizedBox(
            key: const Key('moviePlayerControlViewport'),
            width: double.infinity,
            child: AnimatedPadding(
              key: const Key('moviePlayerBottomBarContent'),
              duration:
                  animationsDisabled
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                topPadding,
                horizontalPadding,
                _bottomPaddingFor(density) + bottomInset,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MoviePlayerProgressBar(
                    polledPosition: polledPosition,
                    durationSeconds: plan.durationSeconds,
                    playerDuration: playerDuration,
                    previewFrameUrlTemplate: plan.previewFrameUrlTemplate,
                    bufferProgress: bufferProgress,
                    isSeeking: isSeeking,
                    seekValue: seekValue,
                    onSeekStart: onSeekStart,
                    onSeeking: onSeeking,
                    onSeekEnd: onSeekEnd,
                    onMouseActivity: onMouseActivity,
                    formatDuration: formatDuration,
                  ),
                  const SizedBox(height: 6),
                  AnimatedSwitcher(
                    duration:
                        animationsDisabled
                            ? Duration.zero
                            : const Duration(milliseconds: 160),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    // 密度切换会整棵替换控制条，退场子树排除语义。
                    layoutBuilder: excludeExitingSemanticsStack,
                    transitionBuilder: semanticsSafeFadeTransition,
                    child: switch (density) {
                      _MoviePlayerControlDensity.compact =>
                        _buildCompactControls(context),
                      _MoviePlayerControlDensity.medium => _buildMediumControls(
                        context,
                      ),
                      _MoviePlayerControlDensity.expanded =>
                        _buildExpandedControls(context),
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  _MoviePlayerControlDensity _resolveDensity(
    double availableWidth,
    double textScale,
  ) {
    // 移动播放器只有一种 chrome：竖屏与横屏都是「进度条 + 双端时间 +
    // 左下前后集 + 右下三小钮」，中央键组承担播放与 ±10s。宽屏 Android
    // 不切回桌面密度行，否则底部会重新长出传输行与音量条。
    if (isMobile) {
      return _MoviePlayerControlDensity.compact;
    }
    final scale = textScale.clamp(1.0, 1.3);
    final compactRequirement = 720.0 * scale;
    final expandedRequirement = 1260.0 * scale;
    if (availableWidth < compactRequirement) {
      return _MoviePlayerControlDensity.compact;
    }
    if (availableWidth < expandedRequirement) {
      return _MoviePlayerControlDensity.medium;
    }
    return _MoviePlayerControlDensity.expanded;
  }

  double _bottomPaddingFor(_MoviePlayerControlDensity density) {
    // 样例 `.v-bar` 底距 20px；移动端维持紧凑档。
    if (!isMobile) {
      return 20;
    }
    return switch (density) {
      _MoviePlayerControlDensity.compact => 8,
      _MoviePlayerControlDensity.medium => 12,
      _MoviePlayerControlDensity.expanded => 14,
    };
  }

  Widget _buildExpandedControls(BuildContext context) {
    return _buildInlineControls(
      context,
      key: const Key('moviePlayerControlsExpanded'),
      showVolumeSlider: true,
      showSpeed: true,
      compactTime: false,
    );
  }

  Widget _buildMediumControls(BuildContext context) {
    return _buildInlineControls(
      context,
      key: const Key('moviePlayerControlsMedium'),
      showVolumeSlider: true,
      showSpeed: true,
      compactTime: true,
    );
  }

  Widget _buildCompactControls(BuildContext context) {
    if (!isMobile) {
      return _buildInlineControls(
        context,
        key: const Key('moviePlayerControlsCompact'),
        showVolumeSlider: false,
        showSpeed: true,
        compactTime: true,
      );
    }
    final l10n = AppLocalizations.of(context);
    final targetSize = 48.0;
    // 样例紧凑形态：进度条下挂双端时间，再下面是单行工具行——剧集左前/后集、
    // 右 字幕/设置/旋转；播放交给中央键组，音轨/倍速收进设置面板。
    return Column(
      key: const Key('moviePlayerControlsCompact'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildEdgeTimes(context),
        SizedBox(
          height: targetSize,
          child: Row(
            children: [
              if (onPreviousEpisode != null)
                MoviePlayerIconButton(
                  glyph: MoviePlayerGlyphKind.skipPrev,
                  tooltip: l10n.videoPreviousEpisode,
                  onPressed: onPreviousEpisode,
                  size: targetSize,
                ),
              if (onNextEpisode != null)
                MoviePlayerIconButton(
                  glyph: MoviePlayerGlyphKind.skipNext,
                  tooltip: l10n.videoNextEpisode,
                  onPressed: onNextEpisode,
                  size: targetSize,
                ),
              const Spacer(),
              MoviePlayerIconButton(
                glyph:
                    activeSubtitleId != null
                        ? MoviePlayerGlyphKind.subtitles
                        : MoviePlayerGlyphKind.subtitlesOff,
                tooltip: l10n.videoSubtitle,
                selected: activeSubtitleId != null,
                onPressed: onSubtitleTap,
                size: targetSize,
              ),
              MoviePlayerIconButton(
                glyph: MoviePlayerGlyphKind.settings,
                tooltip: l10n.videoPlaybackSettings,
                onPressed: onSettingsTap,
                size: targetSize,
              ),
              if (onRotateTap != null)
                MoviePlayerIconButton(
                  glyph: MoviePlayerGlyphKind.rotate,
                  tooltip: l10n.videoToggleOrientation,
                  onPressed: onRotateTap,
                  selected: isLandscapeOrientation,
                  size: targetSize,
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 进度条两端时间：左=当前（拖动中跟随拖动值），右=总时长。
  Widget _buildEdgeTimes(BuildContext context) {
    final colors = context.videoColors;
    final style = TextStyle(
      color: colors.playerControlMuted,
      fontSize: AppTypography.labelSmall,
      fontWeight: FontWeight.w600,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
    return ValueListenableBuilder<Duration>(
      valueListenable: polledPosition,
      builder: (context, polledPosition, _) {
        final duration =
            plan.durationSeconds > 0
                ? Duration(seconds: plan.durationSeconds)
                : playerDuration;
        final position =
            isSeeking
                ? Duration(
                  milliseconds: (seekValue * duration.inMilliseconds).round(),
                )
                : polledPosition;
        return Padding(
          key: const Key('moviePlayerEdgeTimes'),
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
          child: Row(
            children: [
              Text(formatDuration(position), style: style),
              const Spacer(),
              Text(formatDuration(duration), style: style),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInlineControls(
    BuildContext context, {
    required Key key,
    required bool showVolumeSlider,
    required bool showSpeed,
    required bool compactTime,
  }) {
    final targetSize = isMobile ? 48.0 : 32.0;
    return SizedBox(
      height: targetSize,
      child: Row(
        key: key,
        children: [
          Expanded(
            child: Row(
              key: const Key('moviePlayerLeftControls'),
              children: [
                _buildTransportControls(context, targetSize: targetSize),
                if (!isMobile) const SizedBox(width: 4),
                if (!isMobile)
                  MoviePlayerVolume(
                    volume: volume,
                    isMuted: isMuted,
                    onToggleMute: onToggleMute,
                    onVolumeChanged: onVolumeChanged,
                    onMouseActivity: onMouseActivity,
                    setPlayerVolume: setPlayerVolume,
                    showSlider: showVolumeSlider,
                    buttonSize: targetSize,
                  ),
                const SizedBox(width: 8),
                Flexible(child: _buildTimeLabel(context, compact: compactTime)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _buildRightControls(
            context,
            targetSize: targetSize,
            showSpeed: showSpeed,
          ),
        ],
      ),
    );
  }

  Widget _buildTransportControls(
    BuildContext context, {
    required double targetSize,
  }) {
    final l10n = AppLocalizations.of(context);
    final iconSize = isMobile ? 24.0 : 19.0;
    return Row(
      key: const Key('moviePlayerTransportControls'),
      mainAxisSize: MainAxisSize.min,
      children: [
        MoviePlayerIconButton(
          glyph: MoviePlayerGlyphKind.skipPrev,
          tooltip: l10n.videoPreviousEpisode,
          onPressed: onPreviousEpisode,
          size: targetSize,
          iconSize: iconSize,
        ),
        if (!isMobile && onSeekBackward != null)
          MoviePlayerIconButton(
            glyph: MoviePlayerGlyphKind.seekBack10,
            tooltip: l10n.videoSeekBackwardSeconds(10),
            onPressed: onSeekBackward,
            size: targetSize,
            iconSize: iconSize,
          ),
        _PlayPauseButton(
          playing: playing,
          initialPlaying: initialPlaying,
          onPressed: onPlayPause,
          size: targetSize,
          iconSize: isMobile ? 26.0 : 21.0,
        ),
        if (!isMobile && onSeekForward != null)
          MoviePlayerIconButton(
            glyph: MoviePlayerGlyphKind.seekForward10,
            tooltip: l10n.videoSeekForwardSeconds(10),
            onPressed: onSeekForward,
            size: targetSize,
            iconSize: iconSize,
          ),
        MoviePlayerIconButton(
          glyph: MoviePlayerGlyphKind.skipNext,
          tooltip: l10n.videoNextEpisode,
          onPressed: onNextEpisode,
          size: targetSize,
          iconSize: iconSize,
        ),
      ],
    );
  }

  Widget _buildRightControls(
    BuildContext context, {
    required double targetSize,
    required bool showSpeed,
  }) {
    final l10n = AppLocalizations.of(context);
    final iconSize = isMobile ? 24.0 : 19.0;
    return Row(
      key: const Key('moviePlayerRightControls'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onAudioTap != null)
          MoviePlayerIconButton(
            glyph: MoviePlayerGlyphKind.audioTrack,
            tooltip: l10n.coreLanguage,
            onPressed: onAudioTap,
            size: targetSize,
            iconSize: iconSize,
          ),
        MoviePlayerIconButton(
          glyph:
              activeSubtitleId != null
                  ? MoviePlayerGlyphKind.subtitles
                  : MoviePlayerGlyphKind.subtitlesOff,
          tooltip: l10n.videoSubtitle,
          selected: activeSubtitleId != null,
          onPressed: onSubtitleTap,
          size: targetSize,
          iconSize: iconSize,
        ),
        if (showSpeed) SpeedButton(speed: playbackSpeed, onTap: onSpeedTap),
        MoviePlayerIconButton(
          glyph: MoviePlayerGlyphKind.settings,
          tooltip: l10n.videoPlaybackSettings,
          onPressed: onSettingsTap,
          size: targetSize,
          iconSize: iconSize,
        ),
        MoviePlayerIconButton(
          glyph:
              isFullscreen
                  ? MoviePlayerGlyphKind.fullscreenExit
                  : MoviePlayerGlyphKind.fullscreenEnter,
          tooltip:
              isFullscreen
                  ? l10n.videoExitFullscreen
                  : l10n.videoEnterFullscreen,
          onPressed: onFullscreenTap,
          size: targetSize,
          iconSize: iconSize,
        ),
      ],
    );
  }

  Widget _buildTimeLabel(BuildContext context, {required bool compact}) {
    final colors = context.videoColors;
    return ValueListenableBuilder<Duration>(
      valueListenable: polledPosition,
      builder: (context, position, _) {
        final duration =
            plan.durationSeconds > 0
                ? Duration(seconds: plan.durationSeconds)
                : playerDuration;
        return Text(
          compact
              ? '${formatDuration(position)} / ${formatDuration(duration)}'
              : '${formatDuration(position)}  /  ${formatDuration(duration)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.playerControlForeground,
            fontSize: AppTypography.bodySmall,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
      },
    );
  }
}

enum _MoviePlayerControlDensity { compact, medium, expanded }

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({
    required this.playing,
    this.initialPlaying = false,
    required this.onPressed,
    required this.size,
    this.iconSize = 28,
  });

  final Stream<bool> playing;
  final bool initialPlaying;
  final VoidCallback onPressed;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: playing,
      initialData: initialPlaying,
      builder: (context, snapshot) {
        final isPlaying = snapshot.data ?? initialPlaying;
        return MoviePlayerIconButton(
          glyph:
              isPlaying
                  ? MoviePlayerGlyphKind.pause
                  : MoviePlayerGlyphKind.play,
          tooltip:
              isPlaying
                  ? AppLocalizations.of(context).videoPause
                  : AppLocalizations.of(context).videoPlay,
          onPressed: onPressed,
          size: size,
          iconSize: iconSize,
        );
      },
    );
  }
}
