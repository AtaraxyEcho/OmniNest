import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/app_slider.dart';

/// 显示播放、缓冲和拖动位置，并在指针悬停时提供时间预览。
class MoviePlayerProgressBar extends StatefulWidget {
  const MoviePlayerProgressBar({
    required this.polledPosition,
    required this.durationSeconds,
    required this.playerDuration,
    required this.bufferProgress,
    required this.isSeeking,
    required this.seekValue,
    required this.onSeekStart,
    required this.onSeeking,
    required this.onSeekEnd,
    required this.onMouseActivity,
    required this.formatDuration,
    this.isMobile = false,
    this.previewFrameUrlTemplate,
    super.key,
  });

  final ValueNotifier<Duration> polledPosition;
  final int durationSeconds;
  final Duration playerDuration;
  final String? previewFrameUrlTemplate;
  final ValueListenable<double> bufferProgress;
  final bool isSeeking;
  final double seekValue;
  final void Function(double) onSeekStart;
  final void Function(double) onSeeking;
  final void Function(double) onSeekEnd;
  final VoidCallback onMouseActivity;
  final String Function(Duration) formatDuration;
  final bool isMobile;

  @override
  State<MoviePlayerProgressBar> createState() => _MoviePlayerProgressBarState();
}

class _MoviePlayerProgressBarState extends State<MoviePlayerProgressBar> {
  static const Duration _previewFrameDebounce = Duration(milliseconds: 150);

  double? _hoverFraction;
  int? _debouncedPreviewSecond;
  Timer? _previewDebounceTimer;

  Duration get _effectiveDuration =>
      widget.durationSeconds > 0
          ? Duration(seconds: widget.durationSeconds)
          : widget.playerDuration;

  @override
  void didUpdateWidget(covariant MoviePlayerProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSeeking) {
      final duration = _effectiveDuration;
      if (duration.inMilliseconds > 0) {
        final targetSecond = _quantizePreviewSecond(
          (duration.inSeconds * widget.seekValue).round(),
          duration.inSeconds,
        );
        _schedulePreviewSecond(targetSecond);
      }
    } else if (oldWidget.isSeeking && _hoverFraction == null) {
      // 触控/鼠标拖动结束且未悬停时立即清理防抖状态，避免下次拖动先闪现旧帧。
      _previewDebounceTimer?.cancel();
      _debouncedPreviewSecond = null;
    }
  }

  @override
  void dispose() {
    _previewDebounceTimer?.cancel();
    super.dispose();
  }

  void _schedulePreviewSecond(int targetSecond) {
    if (_debouncedPreviewSecond == null) {
      // 首次悬停或拖动立即触发，无需等待首轮防抖。
      _debouncedPreviewSecond = targetSecond;
      return;
    }
    if (_debouncedPreviewSecond == targetSecond) {
      return;
    }
    _previewDebounceTimer?.cancel();
    _previewDebounceTimer = Timer(_previewFrameDebounce, () {
      if (!mounted) return;
      if (_debouncedPreviewSecond != targetSecond) {
        setState(() => _debouncedPreviewSecond = targetSecond);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Duration>(
      valueListenable: widget.polledPosition,
      builder: (context, polledPosition, _) {
        final duration = _effectiveDuration;
        final position =
            widget.isSeeking
                ? Duration(
                  milliseconds:
                      (widget.seekValue * duration.inMilliseconds).round(),
                )
                : polledPosition;
        final streamProgress =
            duration.inMilliseconds > 0
                ? (position.inMilliseconds / duration.inMilliseconds).clamp(
                  0.0,
                  1.0,
                )
                : 0.0;
        final displayValue =
            widget.isSeeking ? widget.seekValue : streamProgress;
        return LayoutBuilder(
          builder: (context, constraints) {
            final previewFraction =
                widget.isSeeking ? widget.seekValue : _hoverFraction;
            final targetPreviewSecond =
                previewFraction != null && duration.inMilliseconds > 0
                    ? _quantizePreviewSecond(
                      (duration.inSeconds * previewFraction).round(),
                      duration.inSeconds,
                    )
                    : null;
            return MouseRegion(
              onHover: (event) {
                final fraction = (event.localPosition.dx / constraints.maxWidth)
                    .clamp(0.0, 1.0);
                if (duration.inMilliseconds > 0) {
                  _schedulePreviewSecond(
                    _quantizePreviewSecond(
                      (duration.inSeconds * fraction).round(),
                      duration.inSeconds,
                    ),
                  );
                }
                if (_hoverFraction != fraction) {
                  setState(() => _hoverFraction = fraction);
                }
                widget.onMouseActivity();
              },
              onExit: (_) {
                _previewDebounceTimer?.cancel();
                setState(() {
                  _hoverFraction = null;
                  if (!widget.isSeeking) {
                    _debouncedPreviewSecond = null;
                  }
                });
              },
              child: SizedBox(
                height: 34,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomLeft,
                  children: [
                    _TimelineTrack(
                      displayValue: displayValue,
                      bufferProgress: widget.bufferProgress,
                      isActive: widget.isSeeking || _hoverFraction != null,
                      isMobile: widget.isMobile,
                      onSeekStart: widget.onSeekStart,
                      onSeeking: widget.onSeeking,
                      onSeekEnd: widget.onSeekEnd,
                      onMouseActivity: widget.onMouseActivity,
                    ),
                    if (previewFraction != null &&
                        duration.inMilliseconds > 0 &&
                        targetPreviewSecond != null)
                      _TimePreview(
                        fraction: previewFraction,
                        availableWidth: constraints.maxWidth,
                        previewSecond:
                            _debouncedPreviewSecond ?? targetPreviewSecond,
                        previewFrameUrlTemplate: widget.previewFrameUrlTemplate,
                        label: widget.formatDuration(
                          Duration(
                            milliseconds:
                                (duration.inMilliseconds * previewFraction)
                                    .round(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _TimelineTrack extends StatelessWidget {
  const _TimelineTrack({
    required this.displayValue,
    required this.bufferProgress,
    required this.isActive,
    required this.isMobile,
    required this.onSeekStart,
    required this.onSeeking,
    required this.onSeekEnd,
    required this.onMouseActivity,
  });

  final double displayValue;
  final ValueListenable<double> bufferProgress;
  final bool isActive;
  final bool isMobile;
  final void Function(double) onSeekStart;
  final void Function(double) onSeeking;
  final void Function(double) onSeekEnd;
  final VoidCallback onMouseActivity;

  @override
  Widget build(BuildContext context) {
    final colors = context.videoColors;
    final desktopSkin = DesktopSkin.maybeOf(context);
    final playedColor =
        isMobile
            ? context.env.accent
            : (desktopSkin?.brightAccent ?? colors.playerTimelinePlayed);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        reducedMotion ? Duration.zero : const Duration(milliseconds: 180);
    final trackHeight = isActive ? 7.0 : 4.0;
    final trackRadius = trackHeight / 2;
    final clampedValue = displayValue.clamp(0.0, 1.0);
    return SizedBox(
      height: 24,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final thumbLeft = (maxWidth * clampedValue - 7.0).clamp(
            0.0,
            (maxWidth - 14.0).clamp(0.0, double.infinity),
          );
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              // 轨道底色：hover / drag 时 4px → 7px 平滑增高。
              AnimatedContainer(
                duration: animDuration,
                curve: Curves.easeOutCubic,
                height: trackHeight,
                decoration: BoxDecoration(
                  color: colors.playerTimelineInactive,
                  borderRadius: BorderRadius.circular(trackRadius),
                ),
              ),
              // 缓冲轨道：同步 4px → 7px 增高。
              ValueListenableBuilder<double>(
                valueListenable: bufferProgress,
                builder: (context, progress, _) {
                  return AnimatedContainer(
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    height: trackHeight,
                    width: maxWidth * progress.clamp(0.0, 1.0),
                    decoration: BoxDecoration(
                      color: colors.playerTimelineBuffered,
                      borderRadius: BorderRadius.circular(trackRadius),
                    ),
                  );
                },
              ),
              // 已播放轨道：拖动时宽度零延迟跟手，仅高度按 hover/drag 平滑过渡。
              SizedBox(
                width: maxWidth * clampedValue,
                child: AnimatedContainer(
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  height: trackHeight,
                  decoration: BoxDecoration(
                    color: playedColor,
                    borderRadius: BorderRadius.circular(trackRadius),
                  ),
                ),
              ),
              // 交互与无障碍由 AppSlider 承接，视觉轨道与弹簧圆点由自定义层渲染。
              SliderTheme(
                data: SliderThemeData(
                  trackHeight: trackHeight,
                  thumbShape: SliderComponentShape.noThumb,
                  overlayShape: SliderComponentShape.noOverlay,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                ),
                child: AppSlider(
                  value: clampedValue,
                  onChangeStart: onSeekStart,
                  onChanged: (value) {
                    onSeeking(value);
                    onMouseActivity();
                  },
                  onChangeEnd: onSeekEnd,
                ),
              ),
              // 14px 弹簧圆点滑块：移动端常显 1.0 倍，拖拽时弹至 1.5 倍；桌面端默认隐身。
              Positioned(
                left: thumbLeft,
                child: IgnorePointer(
                  child: AnimatedScale(
                    scale:
                        isActive
                            ? (isMobile ? 1.5 : 1.0)
                            : (isMobile ? 1.0 : 0.0),
                    duration:
                        reducedMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                    curve: isActive ? Curves.easeOutBack : Curves.easeInCubic,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: colors.playerControlForeground,
                        shape: BoxShape.circle,
                        boxShadow: [
                          if (desktopSkin != null)
                            BoxShadow(
                              color: desktopSkin.accentWash(0.45),
                              spreadRadius: 4,
                            ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

int _quantizePreviewSecond(int hoveredSecond, int durationSeconds) {
  if (durationSeconds <= 2) {
    return 1;
  }
  final step =
      durationSeconds >= 1800
          ? 10
          : durationSeconds >= 240
          ? 5
          : 2;
  final bucket = (hoveredSecond ~/ step) * step;
  return bucket.clamp(1, durationSeconds - 1);
}

class _TimePreview extends StatelessWidget {
  const _TimePreview({
    required this.fraction,
    required this.availableWidth,
    required this.previewSecond,
    required this.label,
    this.previewFrameUrlTemplate,
  });

  final double fraction;
  final double availableWidth;
  final int previewSecond;
  final String label;
  final String? previewFrameUrlTemplate;

  @override
  Widget build(BuildContext context) {
    final template = previewFrameUrlTemplate?.trim();
    final hasFrame = template != null && template.isNotEmpty;
    final frameUrl = hasFrame ? '$template&t=$previewSecond' : null;
    final previewWidth = hasFrame ? 160.0 : 62.0;
    final maxLeft = (availableWidth - previewWidth).clamp(0.0, double.infinity);
    final rawLeft = availableWidth * fraction - previewWidth / 2;
    final left = rawLeft.clamp(0.0, maxLeft);
    final panelColor = context.videoColors.playerPanelSurface;
    return Positioned(
      left: left,
      bottom: 30,
      width: previewWidth,
      child: IgnorePointer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (frameUrl != null)
              Container(
                width: 160,
                height: 90,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.network(
                  frameUrl,
                  fit: BoxFit.cover,
                  cacheWidth: 320,
                  gaplessPlayback: true,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) {
                      return child;
                    }
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0.06),
                            Colors.white.withValues(alpha: 0.14),
                            Colors.white.withValues(alpha: 0.06),
                          ],
                        ),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.movie_outlined,
                          size: 20,
                          color: Colors.white38,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (_, _, _) => const SizedBox.expand(),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: panelColor.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                    color: context.videoColors.playerControlForeground,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
