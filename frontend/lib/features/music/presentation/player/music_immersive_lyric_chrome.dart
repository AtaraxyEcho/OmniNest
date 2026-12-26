part of 'music_immersive_lyrics.dart';

/// 自由浏览时间准星显示格式：`mm:ss`。
String _formatGuideClock(Duration position) {
  final totalSeconds = position.inSeconds < 0 ? 0 : position.inSeconds;
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// 自由滚动浏览期间的居中时间准星线：左细线 + 右侧可点按 `▶ mm:ss` 跳转胶囊。
///
/// 细线部分透传手势不阻挡继续滑屏，仅右侧胶囊响应点击立即 seek 到准星行。
class _LyricScrollGuide extends StatelessWidget {
  const _LyricScrollGuide({
    required this.palette,
    required this.timestamp,
    required this.onSeek,
  });

  final MusicImmersivePalette palette;
  final String timestamp;
  final VoidCallback onSeek;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: IgnorePointer(
              child: Container(
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      palette.text.withValues(alpha: 0.0),
                      palette.text.withValues(alpha: 0.22),
                      palette.text.withValues(alpha: 0.28),
                    ],
                    stops: const <double>[0.0, 0.25, 1.0],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: '${AppLocalizations.of(context).musicPlay} $timestamp',
            child: Material(
              color: palette.surfaceStrong,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                key: const ValueKey<String>('music-lyric-scroll-guide-seek'),
                borderRadius: BorderRadius.circular(999),
                onTap: onSeek,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          size: 16,
                          color: palette.accent,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          timestamp,
                          style: TextStyle(
                            color: palette.text.withValues(alpha: 0.90),
                            fontSize: AppTypography.bodySmall,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const <ui.FontFeature>[
                              ui.FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "回到当前播放"按钮：手动滚动暂停跟随后浮出，点击恢复跟随并滚回焦点行。
class _BackToCurrentButton extends StatelessWidget {
  const _BackToCurrentButton({
    required this.palette,
    required this.tooltip,
    required this.onTap,
  });

  final MusicImmersivePalette palette;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        // 子级 Text(tooltip) 已提供名称，重复写会让按钮名播两遍。
        child: Material(
          color: palette.surfaceStrong,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.my_location_rounded,
                    size: 15,
                    color: palette.text.withValues(alpha: 0.86),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tooltip,
                    style: TextStyle(
                      color: palette.text.withValues(alpha: 0.86),
                      fontSize: AppTypography.bodySmall,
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

/// 歌词区顶部/底部的渐隐遮罩。
class _LyricEdgeFade extends StatelessWidget {
  const _LyricEdgeFade({required this.child, this.mask});

  final Widget child;

  /// 复刻形态的渐隐区间（视口高度比例，起点与终点）：样例三布局各自不同，
  final (double, double)? mask;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        if (!height.isFinite || height <= 0) {
          return child;
        }
        final resolvedMask = mask;
        final double stop;
        final double end;
        if (resolvedMask != null) {
          stop = resolvedMask.$1.clamp(0.0, 0.5).toDouble();
          end = resolvedMask.$2.clamp(0.5, 1.0).toDouble();
        } else {
          final extent =
              (height * _edgeFadeHeightRatio)
                  .clamp(_edgeFadeMinHeight, _edgeFadeMaxHeight)
                  .toDouble();
          stop = (extent / height).clamp(0.0, 0.45).toDouble();
          end = 1 - stop;
        }
        return ShaderMask(
          key: const ValueKey('music-lyric-edge-fade'),
          blendMode: BlendMode.dstIn,
          shaderCallback:
              (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const <Color>[
                  kMusicLyricFadeClearWhite,
                  kMusicLyricActiveTextColor,
                  kMusicLyricActiveTextColor,
                  kMusicLyricFadeClearWhite,
                ],
                stops: <double>[0, stop, end, 1],
              ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}
