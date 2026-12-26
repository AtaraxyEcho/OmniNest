part of 'desktop_now_playing_lyrics.dart';

class _LyricRowItem extends StatelessWidget {
  const _LyricRowItem({
    required this.line,
    required this.isCurrent,
    required this.distance,
    required this.lyricSize,
    required this.style,
    required this.fillPaint,
    required this.baseOpacity,
    required this.showTranslation,
    required this.activeProgress,
    required this.userScrolling,
    required this.onSeek,
  });

  final MusicLyricLine line;
  final bool isCurrent;
  final int distance;
  final double lyricSize;
  final DesktopNpStyle style;
  final DesktopNpPaint fillPaint;
  final double baseOpacity;
  final bool showTranslation;
  final ValueNotifier<double> activeProgress;
  final ValueNotifier<bool> userScrolling;
  final VoidCallback onSeek;

  @override
  Widget build(BuildContext context) {
    // 统一使用 w600 字重，避免当前行/非当前行切换时临界宽度句子重新折行导致整列跳动。
    final textStyle = DesktopType.sectionTitle(
      Colors.white,
    ).copyWith(fontSize: lyricSize, height: 1.28, fontWeight: FontWeight.w600);
    final plainSolidBase =
        !style.basePaint.split && !style.basePaint.top.gradient;

    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder: (context, isHovered) {
        final effectiveBaseOp =
            isHovered
                ? (baseOpacity + 0.35).clamp(0.45, 0.92)
                : (distance >= 4
                    ? (baseOpacity * 0.45).clamp(0.08, 1.0)
                    : baseOpacity);

        Widget lyricBody;
        if (isCurrent) {
          lyricBody = ValueListenableBuilder<double>(
            valueListenable: activeProgress,
            builder: (context, progress, _) {
              return _VisualLineWordFillText(
                text: line.text,
                words: line.words,
                textStyle: textStyle,
                progress: style.wordFill ? progress : 1.0,
                wordFill: style.wordFill,
                fillPaint: fillPaint,
                basePaint: style.basePaint,
                baseOpacity: baseOpacity,
                glow: style.glow,
              );
            },
          );
        } else if (plainSolidBase) {
          // 纯色非当前行直接绘制带透明度文本，跳过逐行 ShaderMask 离屏合成层。
          lyricBody = Text(
            line.text,
            style: textStyle.copyWith(
              color: style.basePaint.top.start.withValues(
                alpha: style.basePaint.top.start.a * effectiveBaseOp,
              ),
            ),
          );
        } else {
          lyricBody = ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback:
                (rect) => style.basePaint.createShader(
                  rect,
                  opacity: effectiveBaseOp,
                ),
            child: Text(line.text, style: textStyle),
          );
        }

        Widget content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            lyricBody,
            if (showTranslation && line.hasTranslation) ...[
              const SizedBox(height: 5),
              Text(
                line.translation!,
                style: DesktopType.dense(
                  Colors.white.withValues(
                    alpha: isCurrent ? 0.78 : (isHovered ? 0.62 : 0.34),
                  ),
                ).copyWith(fontSize: lyricSize * 0.62, height: 1.35),
              ),
            ],
          ],
        );

        // 仅对紧邻当前行的 1..3 档施加景深模糊；手动滚动浏览期间暂停模糊使所有歌词清晰可读。
        final blurSigma =
            (!isCurrent && !isHovered && distance >= 1 && distance <= 3)
                ? (distance * 0.7).clamp(0.0, 2.1)
                : 0.0;
        if (blurSigma > 0) {
          content = ValueListenableBuilder<bool>(
            valueListenable: userScrolling,
            builder: (context, browsing, child) {
              if (browsing) {
                return child!;
              }
              return ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: blurSigma,
                  sigmaY: blurSigma,
                ),
                child: child,
              );
            },
            child: content,
          );
        }

        // 当前行轻度放大 1.06×（左对齐原点）。
        content = AnimatedScale(
          scale: isCurrent ? 1.06 : 1.0,
          alignment: Alignment.centerLeft,
          duration: DesktopMotion.of(context, DesktopMotion.lyricLineScale),
          curve: DesktopMotion.ease,
          child: content,
        );

        return GestureDetector(
          onTap: onSeek,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color:
                  isHovered && !isCurrent
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                content,
                // 悬停跳转胶囊以 Stack 浮层贴右显示，避免挤压正文宽度导致悬停时折行抖动。
                if (isHovered && !isCurrent)
                  Positioned(
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xCC12161B),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            DesktopIcons.play,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatTimestamp(line.position),
                            style: DesktopType.numeric(
                              Colors.white,
                            ).copyWith(fontSize: _translationSize),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTimestamp(Duration value) {
    final totalSec = value.inSeconds < 0 ? 0 : value.inSeconds;
    final minutes = (totalSec ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSec % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
