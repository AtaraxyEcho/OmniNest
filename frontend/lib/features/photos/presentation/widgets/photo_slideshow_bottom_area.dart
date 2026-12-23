part of 'photo_slideshow_overlays.dart';

/// 底部区容器：元信息 + 播放/暂停 + 分段进度 + 缩略图条开关 + 缩略图条。
///
/// [segments] 与 [thumbnailStrip] 由页面构建后按槽位嵌入，
/// 保持进度与图片缓存等可变状态仍归页面所有。
class SlideshowBottomArea extends StatelessWidget {
  static const intervals = SlideshowIntervalButton.intervals;

  const SlideshowBottomArea({
    required this.photo,
    required this.visible,
    required this.isPlaying,
    required this.intervalSeconds,
    required this.onIntervalSelected,
    required this.thumbnailsVisible,
    required this.onTogglePlay,
    required this.onToggleThumbnails,
    required this.segments,
    required this.thumbnailStrip,
    super.key,
  });

  final PhotoItem photo;
  final bool visible;
  final bool isPlaying;
  final int intervalSeconds;
  final ValueChanged<int> onIntervalSelected;
  final bool thumbnailsVisible;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleThumbnails;
  final Widget segments;
  final Widget thumbnailStrip;

  @override
  Widget build(BuildContext context) {
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: MotionToken.reduced(context, MotionToken.pageSwitch),
          // 语义子树常驻：opacity 归零默认摘除语义，会触发 Windows 桥更新失败。
          alwaysIncludeSemantics: true,
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(0, 0.12),
            duration: MotionToken.reduced(context, MotionToken.pageSwitch),
            curve: MotionToken.curve,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                0,
                24,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  // 对齐原型 photos.css:209：平板幻灯片底控条居中限宽 520px。
                  constraints: BoxConstraints(
                    maxWidth:
                        MediaQuery.sizeOf(context).shortestSide >= 700
                            ? 520
                            : double.infinity,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        photo.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: AppTypography.headlineSmall,
                          fontWeight: FontWeight.w300,
                          letterSpacing: -0.01,
                        ),
                      ),
                      Text(
                        _metaLine(photo, preferZh),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.45),
                          fontSize: AppTypography.bodySmall,
                          letterSpacing: 0.06,
                          fontWeight: FontWeight.w300,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          IconButton(
                            tooltip:
                                isPlaying
                                    ? AppLocalizations.of(context).photosPause
                                    : AppLocalizations.of(context).photosPlay,
                            onPressed: onTogglePlay,
                            icon: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white.withValues(alpha: 0.80),
                              size: 22,
                            ),
                          ),
                          SlideshowIntervalButton(
                            intervalSeconds: intervalSeconds,
                            onSelected: onIntervalSelected,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: segments),
                          const SizedBox(width: 12),
                          TextButton(
                            onPressed: onToggleThumbnails,
                            child: Text(
                              thumbnailsVisible
                                  ? AppLocalizations.of(context).photosStripHide
                                  : AppLocalizations.of(
                                    context,
                                  ).photosStripShow,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.50),
                                fontSize: AppTypography.labelSmall,
                                letterSpacing: 0.08,
                              ),
                            ),
                          ),
                        ],
                      ),
                      AnimatedSize(
                        duration: MotionToken.reduced(
                          context,
                          MotionToken.pageSwitch,
                        ),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.bottomCenter,
                        child:
                            thumbnailsVisible
                                ? thumbnailStrip
                                : const SizedBox.shrink(),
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
  }

  static String _metaLine(PhotoItem photo, bool preferZh) {
    final location = photo.locationDisplay(preferZh: preferZh);
    final date = photo.dateTaken ?? photo.createdAt;
    final dateText =
        date == null
            ? null
            : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';
    return [location, dateText].whereType<String>().join(' · ');
  }
}
