part of 'mobile_sample_kit.dart';

/// 样例 `.mx-wide`：236×134 宽幅续看卡，左下 32px 白 92% 播放钮，
/// 右侧叠 13px 标题 + 11px 副题，底部 3px 进度条。
class SampleWideCard extends StatelessWidget {
  const SampleWideCard({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.onPlay,
    this.progress,
    this.imageBuilder,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;
  final double? progress;

  /// 鉴权封面构造器：站内封面要带 Bearer 才能取到，调用方传入
  /// `PortalMediaThumbnail` 之类的组件，缺省走通用网络图。
  final Widget Function(String url)? imageBuilder;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isTablet = size.width >= 700 && size.height > 480;
    // 对齐原型 tablet.css:59-63：平板续看宽卡放大至 280-320 × 168（r22 / 38px 播放钮），手机维持 236×134。
    final cardWidth =
        isTablet ? (size.width * 0.28).clamp(280.0, 320.0) : 236.0;
    final cardHeight = isTablet ? 168.0 : 134.0;
    final radius = isTablet ? 22.0 : 18.0;
    final playSize = isTablet ? 38.0 : 32.0;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: cardWidth,
        height: cardHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _SampleCoverBody(imageUrl: imageUrl, imageBuilder: imageBuilder),
              // 样例 `.mx-scrim`：顶部 6% 压色、38% 起渐深到底部 55%。
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x0F000000),
                      Color(0x00000000),
                      Color(0x8C000000),
                    ],
                    stops: [0, 0.38, 1],
                  ),
                ),
              ),
              if (onPlay != null)
                Positioned(
                  left: isTablet ? 12 : 9,
                  bottom: isTablet ? 12 : 10,
                  child: _SamplePlayCircle(
                    onTap: onPlay!,
                    size: playSize,
                    iconSize: isTablet ? 17 : 15,
                  ),
                ),
              Positioned(
                left: isTablet ? 62 : 52,
                right: 12,
                bottom: isTablet ? 14 : 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize:
                            isTablet
                                ? AppTypography.titleSmall
                                : AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                        // polarity-stable：压在封面暗渐变之上
                        color: Colors.white,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: AppTypography.labelSmall,
                            // polarity-stable：压在封面暗渐变之上
                            color: Color(0xB8FFFFFF),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (progress != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _SampleProgress(value: progress!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 样例 `.home-book`：继续阅读卡（62 宽 2:3 封面 + 眉标/标题/作者/进度）。
///
/// [cover] 由调用方给定：站内书籍封面要鉴权下载，必须走 `AuthCoverImage`，
/// 走通用网络图会拿到 401 从而整块空白。
class SampleBookCard extends StatelessWidget {
  const SampleBookCard({
    required this.cover,
    required this.eyebrow,
    required this.title,
    required this.author,
    required this.progress,
    required this.progressLabel,
    this.onTap,
    super.key,
  });

  final Widget cover;
  final String eyebrow;
  final String title;
  final String author;
  final double progress;
  final String progressLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final visual = BackdropVisualScope.of(context);
    final size = MediaQuery.sizeOf(context);
    final isTablet = size.width >= 700 && size.height > 480;
    final radius = isTablet ? 22.0 : 19.0;
    final borderRadius = BorderRadius.circular(radius);
    final cardInk = visual.l1CardInk(env, solidSurface: solidSurface);
    final cardMuted = visual.l1CardMutedInk(env, solidSurface: solidSurface);
    final cardWidth = isTablet ? 300.0 : math.min(260.0, size.width * 0.74);
    final card = Container(
      width: cardWidth,
      padding: EdgeInsets.all(isTablet ? 14 : 12),
      decoration: visual.l1CardDecoration(
        env,
        solidSurface: solidSurface,
        borderRadius: borderRadius,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: isTablet ? 78 : 62,
            height: isTablet ? 117 : 93,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(3),
                bottomLeft: Radius.circular(3),
                topRight: Radius.circular(9),
                bottomRight: Radius.circular(9),
              ),
              child: cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: cardMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.titleMedium,
                    fontWeight: FontWeight.w600,
                    color: cardInk,
                  ),
                ),
                if (author.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: cardMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 3,
                  decoration: BoxDecoration(
                    color: env.line15,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: progress.clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: env.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  progressLabel,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: cardMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // 首页横滑继续阅读卡位于滚动流内，遵循 FLUTTER-GLASS 预算不挂 BackdropFilter，
    // 依靠 l1CardDecoration 玻璃描边与半透底色维持层次并确保滚动丝滑。
    return InkWell(
      onTap: onTap,
      borderRadius: borderRadius,
      child: ClipRRect(borderRadius: borderRadius, child: card),
    );
  }
}

/// 样例 `.mx-row`：影视浏览列表行。
///
/// 缩略图走 `.mx-art.thumb`（56×78 r12）并叠 `.mx-scrim` 全幅压色，
/// 有进度时底边贴 3px `.mx-bar`；评分/进度合并成 `.mx-row-copy em`
/// 这一行独立强调色文本（11px、距上 6px、实心星标在前）。
class SampleFilmRow extends StatelessWidget {
  const SampleFilmRow({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    this.ratingLabel,
    this.progressLabel,
    this.progress,
    this.imageBuilder,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String subtitle;
  final String? ratingLabel;
  final String? progressLabel;

  /// 观看进度（0..1）；非空时在缩略图底边渲染 `.mx-bar`。
  final double? progress;

  /// 鉴权封面构造器：站内封面要带 Bearer 才能取到，缺省走通用网络图。
  final Widget Function(String url)? imageBuilder;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 70),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: env.line07)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 78,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _SampleCoverBody(
                        imageUrl: imageUrl,
                        imageBuilder: imageBuilder,
                      ),
                      // `.mx-scrim` 是全幅层，避免缩略图边缘露出裸色。
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x0F000000),
                              Color(0x00000000),
                              Color(0x8C000000),
                            ],
                            stops: [0, 0.38, 1],
                          ),
                        ),
                      ),
                      if (progress != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _SampleArtworkProgress(value: progress!),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w700,
                        color: env.ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.labelFloor,
                          color: env.inkMuted,
                        ),
                      ),
                    ],
                    if (ratingLabel != null || progressLabel != null) ...[
                      const SizedBox(height: 6),
                      DefaultTextStyle.merge(
                        style: TextStyle(
                          fontSize: AppTypography.labelFloor,
                          fontWeight: FontWeight.w600,
                          color: env.accentInk,
                        ),
                        child: Row(
                          children: [
                            if (ratingLabel != null) ...[
                              OmniIcon(
                                icon: OmniIcons.star,
                                size: 11,
                                color: env.accentInk,
                                filled: true,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  progressLabel != null
                                      ? '$ratingLabel · $progressLabel'
                                      : ratingLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ] else if (progressLabel != null)
                              Flexible(
                                child: Text(
                                  progressLabel!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// 样例 `.mx-bar`：压在封面影像上的 3px 进度条，轨道取白 26% 以保持两极性可读。
class _SampleArtworkProgress extends StatelessWidget {
  const _SampleArtworkProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      color: _onArtworkHairline,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: value.clamp(0.0, 1.0),
        child: Container(color: context.env.accent),
      ),
    );
  }
}
