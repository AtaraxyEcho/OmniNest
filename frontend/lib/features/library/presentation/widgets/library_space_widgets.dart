import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/mobile_sliding_segment_row.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/library/presentation/theme/library_space_colors.dart';
import 'package:omninest/features/library/presentation/widgets/library_space_tier.dart';
import 'package:omninest/features/photos/application/photo_browse_scope.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/app/navigation/photo_transition_registry.dart';
import 'package:omninest/features/portal/portal_ui.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';

/// Library 分段（All/Photos/Movies/Music）。
enum LibrarySegment { all, photos, movies, music }

/// 分段切换条（对齐原型 `polish.css:231-232 .lb .mx-tabs { width: 100% }`）：
/// 外层圆角 16dp 玻璃/实底容器包裹 4 项等分铺满宽度的滑动胶囊分段。
class LibrarySegmentBar extends StatelessWidget {
  const LibrarySegmentBar({
    required this.segment,
    required this.onChanged,
    this.page,
    super.key,
  });

  final LibrarySegment segment;
  final ValueChanged<LibrarySegment> onChanged;

  /// 可选连续页码，供明确需要跟手滑块的其他场景使用；普通点选采用隐式补间。
  final double? page;

  List<String> _labels(AppLocalizations l10n) => [
    l10n.librarySegmentAll,
    l10n.portalDockPhotos,
    l10n.libraryStatsMovies,
    l10n.mobileNavMusic,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final isLight = env.brightness == Brightness.light;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final visual = BackdropVisualScope.of(context);
    final crystal = visual.isLightGlassOverDarkWallpaper(
      env,
      solidSurface: solidSurface,
    );
    final labels = _labels(l10n);
    final containerBg =
        solidSurface
            ? env.segmentBg
            : (crystal
                ? MobileSurfaceTokens.crystalGlassFill
                : (isLight
                    ? env.sheetSolid.withValues(alpha: 0.86)
                    : env.stage.withValues(alpha: 0.72)));
    final containerBorder =
        solidSurface
            ? env.line12
            : (crystal ? MobileSurfaceTokens.crystalGlassBorder : env.line09);
    final activeInk = crystal ? MobileSurfaceTokens.crystalGlassInk : env.ink;
    final idleInk =
        crystal ? MobileSurfaceTokens.crystalGlassMuted : env.inkMuted;

    // 手机端对齐 polish.css:231-232 等分铺满；平板端对齐 tablet.css:12-13
    // `.mx-tabs { width: fit-content }` 紧凑自适应宽度（min-height: 44, padding-inline: 20）。
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: MobileEnvBlur(
        sigma: 22,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: containerBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: containerBorder),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final count = labels.length;
              final equalWidth =
                  !isTablet && constraints.maxWidth.isFinite && count > 0
                      ? ((constraints.maxWidth - 8 - (count - 1) * 4) / count)
                          .clamp(0.0, double.infinity)
                      : null;
              return MobileSlidingSegmentRow(
                labels: labels,
                selectedIndex: segment.index,
                page: page,
                onTap: (index) => onChanged(LibrarySegment.values[index]),
                activeInk: activeInk,
                idleInk: idleInk,
                equalSegmentWidth: equalWidth,
                gap: 4,
                segmentHeight: isTablet ? 44 : 40,
                minimumSegmentWidth: isTablet ? 88 : 66,
                labelPadding: isTablet ? 20 : 6,
                labelSize:
                    isTablet
                        ? AppTypography.labelMedium
                        : AppTypography.bodySmall,
                pill: BoxDecoration(
                  color:
                      solidSurface
                          ? (isLight
                              ? MobileSurfaceTokens.segSelectedLightSolid
                              : MobileSurfaceTokens.segSelectedDarkSolid)
                          : (crystal || !isLight
                              ? MobileSurfaceTokens.segSelectedDarkGlass
                              : MobileSurfaceTokens.segSelectedLightGlass),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        solidSurface
                            ? env.line09
                            : (crystal
                                ? MobileSurfaceTokens.crystalGlassBorder
                                : (isLight ? env.line09 : env.line15)),
                  ),
                  boxShadow:
                      solidSurface
                          ? [
                            BoxShadow(
                              color: env.elevShadow,
                              offset: const Offset(0, 1),
                              blurRadius: 3,
                            ),
                          ]
                          : [
                            BoxShadow(
                              color: env.pillGlow,
                              offset: const Offset(0, 3),
                              blurRadius: 10,
                            ),
                          ],
                ),
              );
            },
          ),
        ),
      ),
    );
    if (!isTablet) {
      return bar;
    }
    return Align(alignment: Alignment.centerLeft, child: bar);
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
    final size = MediaQuery.sizeOf(context);
    final isTablet = size.width >= 700 && size.height > 480;
    final env = context.env;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropVisual = BackdropVisualScope.of(context);
    final shadows = backdropVisual.floatingShadows(env);
    final pillInk = backdropVisual.actionPillInk(
      env,
      solidSurface: solidSurface,
    );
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
                  // 样例 `.mx-sect-head small` 取 `--muted`。
                  color: backdropVisual.floatingMutedInk(env),
                  fontSize: AppTypography.labelMicro,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  shadows: shadows,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: backdropVisual.floatingInk(env),
                  fontFamily: AppTypography.serifFamily,
                  fontFamilyFallback: AppTypography.serifFamilyFallback,
                  fontSize:
                      isTablet
                          ? AppTypography.headlineLarge
                          : AppTypography.sectionHeadingLarge,
                  fontWeight: FontWeight.w400,
                  height: 1.0,
                  shadows: shadows,
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              // 样例 `.mx-sect-head > button` 胶囊浅底 + 柔和墨色（detail.css:157 / tablet.css:51）。
              backgroundColor: backdropVisual.actionPillFill(
                env,
                solidSurface: solidSurface,
              ),
              foregroundColor: pillInk,
              side: BorderSide(
                color: backdropVisual.actionPillBorder(
                  env,
                  solidSurface: solidSurface,
                ),
              ),
              minimumSize: Size(48, isTablet ? 36 : 32),
              padding: EdgeInsets.symmetric(horizontal: isTablet ? 14 : 11),
              shape: const StadiumBorder(),
              textStyle: TextStyle(
                fontSize:
                    isTablet
                        ? AppTypography.bodySmall
                        : AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(actionLabel!),
                const SizedBox(width: 2),
                OmniIcon(icon: OmniIcons.chevron, size: 14, color: pillInk),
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
                      Flexible(
                        child: Text(
                          title,
                          maxLines:
                              MediaQuery.sizeOf(context).height < 500 ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
                            color: Colors.white,
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.displaySmall,
                            height: 0.98,
                            letterSpacing: -0.4,
                            shadows: [
                              Shadow(blurRadius: 14, color: Colors.black45),
                            ],
                          ),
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
                                  filled: true,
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
    this.badgeLabel,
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
  final String? badgeLabel;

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
    final posterImage = PortalMediaThumbnail(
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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(17),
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
                    if (badgeLabel != null && badgeLabel!.isNotEmpty)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: LibrarySpaceColors.panelScrim,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: MobileEnvPalette.dark.ink.withValues(
                                alpha: 0.16,
                              ),
                            ),
                          ),
                          child: Text(
                            badgeLabel!.toUpperCase(),
                            style: TextStyle(
                              color: MobileEnvPalette.dark.ink,
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    if (showPlayButton)
                      Positioned(
                        left: 9,
                        bottom: 11,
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
            ),
            const SizedBox(height: 9),
            Builder(
              builder: (context) {
                final visual = BackdropVisualScope.of(context);
                final env = context.env;
                final shadows = visual.floatingShadows(env);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: visual.floatingInk(env),
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        shadows: shadows,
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
                            color: visual.floatingMutedInk(env),
                            fontSize: AppTypography.labelMicro,
                            shadows: shadows,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// 封面左下角的播放浮钮（原型 `.mx-play`：30px 白 92% + 深色实心三角）。
///
/// 媒体库所有封面（海报 / 宽幅续看 / 专辑）共用这一枚，尺寸与图标一致，
/// 不再混用「酸绿大圆钮」与「描边三角」两套。
class _PosterPlayBadge extends StatelessWidget {
  const _PosterPlayBadge({this.onTap, required this.semanticLabel});

  final VoidCallback? onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: context.env.posterPlayBg,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 1.5),
          child: OmniIcon(
            icon: OmniIcons.play,
            size: 14,
            color: context.env.posterPlayFg,
            filled: true,
          ),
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
    this.transitionPhoto,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  /// 角标小播放钮回调；非空时点击角标直接起播，不触发外层详情跳转。
  final VoidCallback? onPlay;
  final PhotoItem? transitionPhoto;

  @override
  Widget build(BuildContext context) {
    final size = LibrarySpaceTier.resolve(context).albumSize;
    final photo = transitionPhoto;
    final image = PortalMediaThumbnail(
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
    );
    final playBadge = _PosterPlayBadge(
      onTap: onPlay,
      semanticLabel: '${AppLocalizations.of(context).corePlay} $title',
    );
    return MobilePressable(
      semanticLabel: title,
      onTap: () {
        if (photo != null && photo.hasCover && !photo.isVideo) {
          final renderObject = context.findRenderObject();
          if (renderObject is RenderBox && renderObject.hasSize) {
            final origin = renderObject.localToGlobal(Offset.zero);
            PhotoTransitionRegistry.capture(
              context: context,
              photoId: photo.id,
              imageUrl: photo.coverUrl!,
              cacheKey: photo.coverCacheKey,
              sourceRadius: 17,
              sourceRect: Rect.fromLTWH(origin.dx, origin.dy, size, size),
              memCacheHeight: 330,
            );
          }
        }
        onTap();
      },
      child: SizedBox(
        width: size,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: size,
              child: PhotoTransitionSourceVisibility(
                photoId: photo?.id ?? '',
                sourceRadius: 17,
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
                        child: image,
                      ),
                    ),
                    // 样例 `.mx-scrim`：封面整幅压一层底部渐深。
                    const Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(Radius.circular(17)),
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
                    // 仅音乐专辑/聆听轨（传入 onPlay）展示左下播放角标；相册、歌单与艺人卡不叠播放钮。
                    if (onPlay != null)
                      Positioned(left: 9, bottom: 11, child: playBadge),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Builder(
              builder: (context) {
                final visual = BackdropVisualScope.of(context);
                final env = context.env;
                final shadows = visual.floatingShadows(env);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: visual.floatingInk(env),
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        shadows: shadows,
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
                            color: visual.floatingMutedInk(env),
                            fontSize: AppTypography.labelMicro,
                            shadows: shadows,
                          ),
                        ),
                      ),
                  ],
                );
              },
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

/// 媒体库顶部分段切换条吸顶代理（对齐原型 `index.css:90` `.segmented { position: sticky }`）。
class LibraryStickySegmentDelegate extends SliverPersistentHeaderDelegate {
  const LibraryStickySegmentDelegate({
    required this.horizontalPadding,
    required this.child,
  });

  final double horizontalPadding;
  final Widget child;

  static const double _barHeight = 52;

  @override
  double get minExtent => _barHeight;

  @override
  double get maxExtent => _barHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Align(alignment: Alignment.center, child: child),
    );
  }

  @override
  bool shouldRebuild(covariant LibraryStickySegmentDelegate oldDelegate) {
    return oldDelegate.horizontalPadding != horizontalPadding ||
        oldDelegate.child != child;
  }
}

// 照片马赛克：4 列网格（首格 2×2，第 4 格跨 2 列），外层圆角 20 裁剪；
// 总数超出上限时在最后一格叠加 +N 遮罩。
class LibraryPhotoMosaic extends ConsumerWidget {
  const LibraryPhotoMosaic({
    required this.photos,
    required this.onOpenModule,
    this.totalCount,
    this.maxTiles = _defaultMaxTiles,
    this.source = PhotoBrowseSource.library,
    super.key,
  });

  final List<PhotoItem> photos;

  /// 点击计数瓦片进入照片模块。
  final VoidCallback onOpenModule;

  /// 服务端权威照片总数；缺省时回退到 `photos.length`。
  final int? totalCount;

  /// 最大展示格数（All 5 格、Photos 7 格；单元测试默认 4 格）。
  final int maxTiles;

  /// 打开照片时沿用入口分段来源，详情的上一张/下一张才能留在对应集合。
  final PhotoBrowseSource source;

  static const int _defaultMaxTiles = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final total = photos.length;
    if (total == 0) {
      return EnvEmptyState(
        icon: OmniIcons.image,
        title: l10n.libraryEmptyPhotosTitle,
        message: l10n.libraryEmptyPhotosMessage,
        compact: true,
      );
    }
    final tier = LibrarySpaceTier.resolve(context);
    Widget tile(PhotoItem photo, {BoxFit fit = BoxFit.cover}) {
      return LayoutBuilder(
        builder:
            (tileContext, _) => PhotoTransitionSourceVisibility(
              photoId: photo.id,
              sourceRadius: 10,
              child: MobilePressable(
                semanticLabel: photo.title,
                onTap: () {
                  ref
                      .read(photoBrowseScopeProvider.notifier)
                      .set(photos, source);
                  final cover = photo.coverUrl;
                  if (cover != null && cover.isNotEmpty && !photo.isVideo) {
                    PhotoTransitionRegistry.capture(
                      context: tileContext,
                      photoId: photo.id,
                      imageUrl: cover,
                      cacheKey: photo.coverCacheKey,
                      sourceRadius: 10,
                      memCacheHeight: 560,
                    );
                  }
                  context.push('/library/photo/${photo.id}');
                },
                child: PortalMediaThumbnail(
                  imageUrl: photo.coverUrl ?? '',
                  cacheKey: photo.coverCacheKey,
                  cacheHeight: 560,
                  fit: fit,
                  borderRadius: BorderRadius.zero,
                  fallback: ColoredBox(
                    color: scheme.surfaceContainerHigh,
                    child: Center(
                      child: OmniIcon(
                        icon: OmniIcons.image,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
      );
    }

    Widget wrapClip(Widget child) =>
        ClipRRect(borderRadius: BorderRadius.circular(20), child: child);

    if (total == 1) {
      // 单张铺满两行（原型 button:first-child 为 grid-row: span 2）。
      return wrapClip(
        SizedBox(height: tier.mosaicHeight, child: tile(photos.first)),
      );
    }
    if (total == 2) {
      return wrapClip(
        SizedBox(
          height: tier.mosaicHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 145, child: tile(photos[0])),
              const SizedBox(width: 6),
              Expanded(flex: 100, child: tile(photos[1])),
            ],
          ),
        ),
      );
    }
    if (total == 3) {
      return wrapClip(
        SizedBox(
          height: tier.mosaicHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 145, child: tile(photos[0])),
              const SizedBox(width: 6),
              Expanded(
                flex: 100,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tile(photos[1])),
                    const SizedBox(height: 6),
                    Expanded(child: tile(photos[2])),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final shownCount = total < maxTiles ? total : maxTiles;
    final remaining = (totalCount ?? total) - shownCount;
    Widget tileWithMore(int index, {required bool isLastShown}) {
      if (!isLastShown || remaining <= 0) {
        return tile(photos[index]);
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          tile(photos[index]),
          Positioned.fill(
            child: _MoreTile(count: remaining, onTap: onOpenModule),
          ),
        ],
      );
    }

    const gap = 6.0;
    final topBento = SizedBox(
      height: tier.mosaicHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 2, child: tile(photos.first)),
          const SizedBox(width: gap),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tile(photos[1])),
                      const SizedBox(width: gap),
                      Expanded(child: tile(photos[2])),
                    ],
                  ),
                ),
                const SizedBox(height: gap),
                Expanded(child: tileWithMore(3, isLastShown: shownCount == 4)),
              ],
            ),
          ),
        ],
      ),
    );
    if (shownCount <= 4) {
      return wrapClip(topBento);
    }
    final extraCount = shownCount - 4;
    return wrapClip(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          topBento,
          const SizedBox(height: gap),
          SizedBox(
            height: tier.mosaicRowHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < extraCount; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  Expanded(
                    // 原型 library.css:15-24：7 格底行比例 1:1:2，最后一张承载 +N 或主景。
                    flex: extraCount == 3 && i == 2 ? 2 : 1,
                    child: tileWithMore(
                      4 + i,
                      isLastShown: i == extraCount - 1,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 「+N」计数瓦片：深色遮罩铺满所在瓦（圆角由外层裁切承担）。
class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MobilePressable(
      semanticLabel: '+$count',
      onTap: onTap,
      child: ColoredBox(
        color: LibrarySpaceColors.panelScrim,
        child: Center(
          child: Text(
            '+$count',
            style: const TextStyle(
              // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
              color: Colors.white,
              fontSize: AppTypography.titleMedium,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

// 收藏照片横轨瓦片。
class LibraryFavoritePhotoTile extends ConsumerWidget {
  const LibraryFavoritePhotoTile({
    required this.photos,
    required this.index,
    super.key,
  });

  final List<PhotoItem> photos;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final photo = photos[index];
    return MobilePressable(
      semanticLabel: photo.title,
      onTap: () {
        ref
            .read(photoBrowseScopeProvider.notifier)
            .set(photos, PhotoBrowseSource.favorites);
        final cover = photo.coverUrl;
        if (cover != null && cover.isNotEmpty && !photo.isVideo) {
          PhotoTransitionRegistry.capture(
            context: context,
            photoId: photo.id,
            imageUrl: cover,
            cacheKey: photo.coverCacheKey,
            sourceRadius: 10,
            memCacheHeight: 280,
          );
        }
        context.push('/library/photo/${photo.id}');
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 118,
          height: 118,
          child: PhotoTransitionSourceVisibility(
            photoId: photo.id,
            sourceRadius: 10,
            child: PortalMediaThumbnail(
              imageUrl: photo.coverUrl ?? '',
              cacheKey: photo.coverCacheKey,
              cacheHeight: 280,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
              fallback: ColoredBox(
                color: scheme.surfaceContainerHigh,
                child: Center(
                  child: OmniIcon(
                    icon: OmniIcons.heart,
                    size: 20,
                    color: scheme.onSurfaceVariant,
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
