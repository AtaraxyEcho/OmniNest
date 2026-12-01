import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sliding_segment_row.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/library/presentation/theme/library_space_colors.dart';
import 'package:omninest/features/library/presentation/widgets/library_space_tier.dart';
import 'package:omninest/features/photos/application/photo_browse_scope.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/portal/portal_ui.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';

part 'library_photo_mosaic.dart';

/// Library 分段（All/Photos/Movies/Music）。
enum LibrarySegment { all, photos, movies, music }

/// 分段切换条：轻量胶囊分段，切换不离开 Library 空间。
class LibrarySegmentBar extends StatelessWidget {
  const LibrarySegmentBar({
    required this.segment,
    required this.onChanged,
    this.page,
    super.key,
  });

  final LibrarySegment segment;
  final ValueChanged<LibrarySegment> onChanged;

  /// 与原生 PageView 同轴的连续档页码：传入后选中胶囊跟手滑过，
  /// 而不是等页面落定才跳到新段。
  final double? page;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // 顺序必须与 LibrarySegment.values 一致（all, photos, movies, music）。
    final labels = [
      l10n.librarySegmentAll,
      l10n.portalDockPhotos,
      l10n.portalDockMovies,
      l10n.mobileNavMusic,
    ];
    // 分段是空间内主导航，按触控裁决抬到 48；标签总宽超出可用宽度时
    // 横向可滚，不靠缩放或裁剪兜底。
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.env.segmentBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.env.line09),
        ),
        child: MobileSlidingSegmentRow(
          labels: labels,
          selectedIndex: segment.index,
          page: page,
          onTap: (index) => onChanged(LibrarySegment.values[index]),
          activeInk: context.env.onAccentDeep,
          idleInk: context.env.inkMuted,
          // 媒体库分段按标签自定宽度、段间不留隙（与改造前的排布一致）。
          gap: 0,
          segmentHeight: MobileLayoutTokens.minimumTarget,
          minimumSegmentWidth: 0,
          labelPadding: 16,
          labelSize: AppTypography.bodyMedium,
          // 选中胶囊配方与模块分段同源：暗态黑 18%、浅态 6% 墨，都走 pillGlow。
          pill: BoxDecoration(
            color: context.env.accent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: context.env.pillGlow,
                offset: const Offset(0, 3),
                blurRadius: 10,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Library 区块标题：eyebrow + 标题 + 「查看全部」动作。
class LibrarySectionHeader extends StatelessWidget {
  const LibrarySectionHeader({
    required this.eyebrow,
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String eyebrow;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.groupLabelInk,
                  // ignore: font_size_whitelist
                  fontSize: 9,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.env.ink,
                  // ignore: font_size_whitelist
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: context.env.white70,
              minimumSize: const Size(48, 38),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(fontSize: AppTypography.labelSmall),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(actionLabel!),
                const SizedBox(width: 1),
                OmniIcon(
                  icon: OmniIcons.chevron,
                  size: 16,
                  color: context.env.white70,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 记忆横幅：最新相册大图 + 衬线标题 + 主行动。
class LibraryFeatureBanner extends StatelessWidget {
  const LibraryFeatureBanner({
    required this.imageUrl,
    required this.eyebrow,
    required this.title,
    required this.detail,
    required this.actionLabel,
    required this.onTap,
    super.key,
  });

  final String? imageUrl;
  final String eyebrow;
  final String title;
  final String detail;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tier = LibrarySpaceTier.resolve(context);
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: SizedBox(
        height: tier.featureHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 45,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl != null && imageUrl!.isNotEmpty)
                  PortalMediaThumbnail(
                    imageUrl: imageUrl!,
                    cacheHeight: 620,
                    fit: BoxFit.cover,
                    borderRadius: BorderRadius.zero,
                    fallback: _bannerFallback(context),
                  )
                else
                  _bannerFallback(context),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        LibrarySpaceColors.bannerGradientStart,
                        LibrarySpaceColors.bannerGradientEnd,
                      ],
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        LibrarySpaceColors.bannerBottomStart,
                        Colors.transparent,
                      ],
                      stops: [0, 0.6],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 23),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        style: const TextStyle(
                          // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
                          color: LibrarySpaceColors.eyebrowOnImage,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
                          color: Colors.white,
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          fontSize: AppTypography.displaySmall,
                          height: 0.98,
                          letterSpacing: -0.4,
                          shadows: [
                            Shadow(blurRadius: 14, color: Colors.black45),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          // polarity-stable：压在影像暗底上，与主标题同属浅色系，浅色模式不翻暗字
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                      const SizedBox(height: 15),
                      // 视觉行动胶囊：点击由外层 MobilePressable 统一承接，
                      // 避免再嵌一层 FilledButton.icon 造成语义树按钮重复。
                      ExcludeSemantics(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 64,
                              minHeight: 43,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 17),
                            decoration: ShapeDecoration(
                              color: context.env.buttonInk,
                              shape: const StadiumBorder(),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OmniIcon(
                                  icon: OmniIcons.play,
                                  size: 16,
                                  color: context.env.onButtonInk,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  actionLabel,
                                  style: TextStyle(
                                    color: context.env.onButtonInk,
                                    fontSize: AppTypography.bodySmall,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

  Widget _bannerFallback(BuildContext context) {
    return ColoredBox(
      color: context.env.surfaceTint,
      child: Center(
        child: OmniIcon(
          icon: OmniIcons.image,
          size: 40,
          color: context.env.ink40,
        ),
      ),
    );
  }
}

/// 横向内容轨通用容器：右侧出血延伸到屏幕边缘。
class LibraryRail extends StatelessWidget {
  const LibraryRail({required this.height, required this.children, super.key});

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // 右出血：轨道内容允许滚动到父容器右缘之外（样例 margin-right:-20）。
    // 出血量取当前档位的页边距，保证出血后正好贴到内容盒外缘。
    final bleed = LibrarySpaceTier.resolve(context).horizontalPadding;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder:
            (context, constraints) => OverflowBox(
              alignment: Alignment.centerLeft,
              maxWidth: constraints.maxWidth + bleed,
              child: SizedBox(
                width: constraints.maxWidth + bleed,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  // 边缘释放横向滑动手势给外层 MobileSegmentPager。
                  physics: const ClampingScrollPhysics(),
                  clipBehavior: Clip.none,
                  itemCount: children.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 13),
                  itemBuilder: (context, index) => children[index],
                ),
              ),
            ),
      ),
    );
  }
}

/// 影视海报卡：海报 + 进度 + 播放浮钮。
class LibraryPosterCard extends StatelessWidget {
  const LibraryPosterCard({
    required this.imageUrl,
    required this.title,
    required this.detail,
    this.progress,
    this.heroId,
    this.showPlayButton = true,
    required this.onTap,
    this.onPlay,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String? detail;

  /// 0-1 播放进度；null 不显示进度条。
  final double? progress;

  /// 非空时包裹 `Hero(tag: 'movie-poster-$heroId')` 对接详情页转场。
  final String? heroId;
  final bool showPlayButton;
  final VoidCallback onTap;

  /// 角标小播放钮回调；非空时点击角标直接起播，不触发外层详情跳转。
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final tier = LibrarySpaceTier.resolve(context);
    final posterImage = ClipRRect(
      borderRadius: BorderRadius.circular(17),
      child: PortalMediaThumbnail(
        imageUrl: imageUrl ?? '',
        cacheHeight: 420,
        fit: BoxFit.cover,
        borderRadius: BorderRadius.zero,
        fallback: ColoredBox(
          color: context.env.surfaceTint,
          child: Center(
            child: OmniIcon(
              icon: OmniIcons.film,
              size: 26,
              color: context.env.white46,
            ),
          ),
        ),
      ),
    );
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: SizedBox(
        width: tier.posterWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: tier.posterHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  heroId != null
                      ? Hero(tag: 'movie-poster-$heroId', child: posterImage)
                      : posterImage,
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              LibrarySpaceColors.thumbnailFadeEnd,
                            ],
                            stops: [0.4, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (showPlayButton)
                    Positioned(
                      left: 10,
                      bottom: 13,
                      child: _PosterPlayBadge(
                        onTap: onPlay,
                        semanticLabel:
                            '${AppLocalizations.of(context).corePlay} $title',
                      ),
                    ),
                  if (progress != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: progress!.clamp(0, 1),
                        minHeight: 3,
                        color: context.env.accentInk,
                        // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
                        backgroundColor: LibrarySpaceColors.controlFill,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (detail != null && detail!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.labelMicro,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 海报左下角的白色播放浮钮（原型 poster-play）。
class _PosterPlayBadge extends StatelessWidget {
  const _PosterPlayBadge({this.onTap, required this.semanticLabel});

  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 35,
      height: 35,
      decoration: BoxDecoration(
        color: context.env.posterPlayBg,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: OmniIcon(
          icon: OmniIcons.play,
          size: 16,
          color: context.env.posterPlayFg,
        ),
      ),
    );
    if (onTap == null) {
      return badge;
    }
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: badge,
      ),
    );
  }
}

// 音乐专辑卡：方形封面 + 播放浮钮。
class LibraryAlbumCard extends StatelessWidget {
  const LibraryAlbumCard({
    required this.imageUrl,
    required this.title,
    required this.detail,
    required this.onTap,
    this.onPlay,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  /// 角标小播放钮回调；非空时点击角标直接起播，不触发外层详情跳转。
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final size = LibrarySpaceTier.resolve(context).albumSize;
    final playBadge = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: context.env.accent,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: context.env.accent.withValues(alpha: 0.35),
            blurRadius: 12,
          ),
        ],
      ),
      child: Center(
        child: OmniIcon(
          icon: OmniIcons.play,
          size: 18,
          color: context.env.onAccent,
        ),
      ),
    );
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: SizedBox(
        width: size,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 25,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: PortalMediaThumbnail(
                        imageUrl: imageUrl ?? '',
                        cacheHeight: 330,
                        fit: BoxFit.cover,
                        borderRadius: BorderRadius.zero,
                        fallback: ColoredBox(
                          color: context.env.surfaceTint,
                          child: Center(
                            child: OmniIcon(
                              icon: OmniIcons.music,
                              size: 26,
                              color: context.env.white46,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child:
                        onPlay != null
                            ? Semantics(
                              button: true,
                              label:
                                  '${AppLocalizations.of(context).corePlay} $title',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: onPlay,
                                child: playBadge,
                              ),
                            )
                            : playBadge,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.env.ink,
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (detail != null && detail!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.env.inkMuted,
                    fontSize: AppTypography.labelMicro,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 由继续观看条目计算「剩余分钟」描述文本。
String libraryContinueDetail(
  AppLocalizations l10n,
  MovieContinueWatching item,
) {
  final duration = item.durationSeconds;
  final position = item.positionSeconds;
  if (duration > 0 && position >= 0 && duration > position) {
    final minutes = ((duration - position) / 60).round();
    if (minutes > 0) {
      return l10n.libraryMinutesLeft(minutes);
    }
  }
  final percent = item.progressPercent.round();
  if (percent > 0) {
    return '$percent%';
  }
  return '';
}
