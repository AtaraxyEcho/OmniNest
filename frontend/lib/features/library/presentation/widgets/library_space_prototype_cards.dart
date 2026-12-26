import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_ken_burns.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';
import 'package:omninest/features/library/presentation/theme/library_space_colors.dart';
import 'package:omninest/features/photos/domain/photo_group.dart';
import 'package:omninest/features/portal/portal_ui.dart';

/// All 分段顶部 236dp Spotlight 聚焦大片卡（对齐原型 `.lb-spot`）。
class LibrarySpotlightCard extends StatelessWidget {
  const LibrarySpotlightCard({
    required this.imageUrl,
    required this.chipLabel,
    required this.title,
    required this.subtitle,
    required this.playSemanticLabel,
    required this.onTap,
    required this.onPlay,
    this.progress,
    this.heroId,
    super.key,
  });

  final String? imageUrl;
  final String chipLabel;
  final String title;
  final String subtitle;
  final String playSemanticLabel;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final double? progress;
  final String? heroId;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final poster =
        imageUrl != null && imageUrl!.isNotEmpty
            ? PortalMediaThumbnail(
              imageUrl: imageUrl!,
              cacheHeight: 540,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
              fallback: _fallback(env),
            )
            : _fallback(env);
    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.height <= 480 && viewport.width > viewport.height;
    final cardHeight =
        shortLandscape ? (viewport.height * 0.56).clamp(160.0, 236.0) : 236.0;
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: SizedBox(
        height: cardHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                // polarity-stable：卡片压底影，两极性同值
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 40,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileKenBurns(
                  child:
                      heroId != null
                          ? Hero(tag: 'movie-poster-$heroId', child: poster)
                          : poster,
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
                      stops: [0, 0.72],
                    ),
                  ),
                ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: MobileEnvBlur(
                      sigma: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: LibrarySpaceColors.panelScrim,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            // polarity-stable：压在影像上，对比由图片本身提供
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          chipLabel.toUpperCase(),
                          style: const TextStyle(
                            // polarity-stable：压在影像上，对比由图片本身提供
                            color: Colors.white,
                            fontSize: AppTypography.labelMicro,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 16,
                  bottom: 16,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                // polarity-stable：压在影像上，对比由图片本身提供
                                color: Colors.white,
                                fontFamily: AppTypography.serifFamily,
                                fontFamilyFallback:
                                    AppTypography.serifFamilyFallback,
                                fontSize: AppTypography.headlineLarge,
                                height: 1,
                              ),
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  // polarity-stable：压在影像上，对比由图片本身提供
                                  color: Colors.white.withValues(alpha: 0.74),
                                  fontSize: AppTypography.labelSmall,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Semantics(
                        button: true,
                        label: playSemanticLabel,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onPlay,
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: env.accent,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  // polarity-stable：图标按钮景深投影
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.play,
                                size: 22,
                                color: env.onAccentDeep,
                                filled: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (progress != null && progress! > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 3,
                      color: env.accent,
                      backgroundColor: LibrarySpaceColors.controlFill,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallback(MobileEnvPalette env) => ColoredBox(
    color: env.surfaceTint,
    child: Center(
      child: OmniIcon(icon: OmniIcons.film, size: 40, color: env.ink40),
    ),
  );
}

/// Movies 分段顶部 340dp Hero 大片卡（对齐原型 `.mx-hero.lb-feat`）。
class LibraryMovieHeroCard extends StatelessWidget {
  const LibraryMovieHeroCard({
    required this.imageUrl,
    required this.badgeLabel,
    required this.eyebrow,
    required this.title,
    required this.metaLine,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.onPrimary,
    required this.onSecondary,
    this.progress,
    super.key,
  });

  final String? imageUrl;
  final String? badgeLabel;
  final String eyebrow;
  final String title;
  final String metaLine;
  final String primaryLabel;
  final String secondaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final viewport = MediaQuery.sizeOf(context);
    final shortLandscape =
        viewport.height <= 480 && viewport.width > viewport.height;
    // 对齐原型 `library.css:81`：矮横屏手机限制 Hero 高度，避免遮挡后续内容。
    final heroHeight =
        shortLandscape ? (viewport.height * 0.78).clamp(200.0, 340.0) : 340.0;
    return MobilePressable(
      semanticLabel: title,
      onTap: onPrimary,
      child: SizedBox(
        height: heroHeight,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                // polarity-stable：Hero 卡压底投影
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 42,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileKenBurns(
                  child:
                      imageUrl != null && imageUrl!.isNotEmpty
                          ? PortalMediaThumbnail(
                            imageUrl: imageUrl!,
                            cacheHeight: 680,
                            fit: BoxFit.cover,
                            borderRadius: BorderRadius.zero,
                            fallback: ColoredBox(color: env.surfaceTint),
                          )
                          : ColoredBox(color: env.surfaceTint),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        LibrarySpaceColors.bannerBottomStart,
                        LibrarySpaceColors.bannerGradientEnd,
                      ],
                      stops: [0.1, 0.85],
                    ),
                  ),
                ),
                if (badgeLabel != null && badgeLabel!.isNotEmpty)
                  Positioned(
                    top: 14,
                    right: 14,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: MobileEnvBlur(
                        sigma: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: LibrarySpaceColors.panelScrim,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              // polarity-stable：压在影像上
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Text(
                            badgeLabel!,
                            style: const TextStyle(
                              // polarity-stable：压在影像上
                              color: Colors.white,
                              fontSize: AppTypography.labelNano,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 20,
                  right: 20,
                  top: 48,
                  bottom: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        eyebrow.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          // polarity-stable：压在影像上
                          color: LibrarySpaceColors.eyebrowOnImage,
                          fontSize: AppTypography.labelMicro,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Flexible(
                        child: Text(
                          title,
                          maxLines:
                              MediaQuery.sizeOf(context).height <=
                                      ResponsiveBreakpoints
                                          .shortLandscapeMaxHeight
                                  ? 1
                                  : 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            // polarity-stable：压在影像上
                            color: Colors.white,
                            fontFamily: AppTypography.serifFamily,
                            fontFamilyFallback:
                                AppTypography.serifFamilyFallback,
                            fontSize: AppTypography.displaySmall,
                            height: 0.98,
                          ),
                        ),
                      ),
                      if (metaLine.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        _HeroMetaLine(metaLine: metaLine),
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          MobilePressable(
                            semanticLabel: primaryLabel,
                            onTap: onPrimary,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              decoration: const ShapeDecoration(
                                color: LibrarySpaceColors.heroPrimaryBg,
                                shape: StadiumBorder(),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const OmniIcon(
                                    icon: OmniIcons.play,
                                    size: 15,
                                    color: LibrarySpaceColors.heroPrimaryInk,
                                    filled: true,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    primaryLabel,
                                    style: const TextStyle(
                                      color: LibrarySpaceColors.heroPrimaryInk,
                                      fontSize: AppTypography.bodySmall,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: MobileEnvBlur(
                              sigma: 14,
                              child: MobilePressable(
                                semanticLabel: secondaryLabel,
                                onTap: onSecondary,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 44,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: LibrarySpaceColors.controlFill,
                                    shape: StadiumBorder(
                                      side: BorderSide(
                                        // polarity-stable：压在影像上
                                        color: Colors.white.withValues(
                                          alpha: 0.24,
                                        ),
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const OmniIcon(
                                        icon: OmniIcons.film,
                                        size: 16,
                                        // polarity-stable：压在影像上
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        secondaryLabel,
                                        style: const TextStyle(
                                          // polarity-stable：压在影像上
                                          color: Colors.white,
                                          fontSize: AppTypography.bodyMedium,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (progress != null && progress! > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 3,
                      color: env.accent,
                      backgroundColor: LibrarySpaceColors.controlFill,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 宽幅继续观看卡（对齐原型 `.mx-wide`）。
class LibraryContinueWideCard extends StatelessWidget {
  const LibraryContinueWideCard({
    required this.imageUrl,
    required this.title,
    required this.detail,
    required this.playSemanticLabel,
    required this.onTap,
    required this.onPlay,
    this.progress,
    this.heroId,
    super.key,
  });

  final String? imageUrl;
  final String title;
  final String detail;
  final String playSemanticLabel;
  final VoidCallback onTap;
  final VoidCallback onPlay;
  final double? progress;
  final String? heroId;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: PortalMediaThumbnail(
        imageUrl: imageUrl ?? '',
        cacheHeight: 320,
        fit: BoxFit.cover,
        borderRadius: BorderRadius.zero,
        fallback: ColoredBox(
          color: env.surfaceTint,
          child: Center(
            child: OmniIcon(icon: OmniIcons.film, size: 26, color: env.white46),
          ),
        ),
      ),
    );
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return MobilePressable(
      semanticLabel: title,
      onTap: onTap,
      child: SizedBox(
        width: isTablet ? 280 : 236,
        height: isTablet ? 158 : 134,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              heroId != null
                  ? Hero(tag: 'movie-poster-$heroId', child: art)
                  : art,
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          LibrarySpaceColors.bannerGradientStart,
                        ],
                        stops: [0.35, 1],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 9,
                bottom: 10,
                child: Semantics(
                  button: true,
                  label: playSemanticLabel,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onPlay,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: env.posterPlayBg,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 1.5),
                          child: OmniIcon(
                            icon: OmniIcons.play,
                            size: 16,
                            color: env.posterPlayFg,
                            filled: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 52,
                right: 12,
                bottom: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        // polarity-stable：叠加于封面暗渐变之上
                        color: Colors.white,
                        fontSize: AppTypography.bodyMedium,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (detail.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            // polarity-stable：叠加于封面暗渐变之上
                            color: Colors.white.withValues(alpha: 0.72),
                            fontSize: AppTypography.labelMicro,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (progress != null && progress! > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 3,
                    color: env.accent,
                    backgroundColor: LibrarySpaceColors.controlFill,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 影院 Hero 元信息行：提取 `★` 为金星图标（#E9C87C）。
class _HeroMetaLine extends StatelessWidget {
  const _HeroMetaLine({required this.metaLine});

  final String metaLine;

  @override
  Widget build(BuildContext context) {
    final trimmed = metaLine.trim();
    final hasStar = trimmed.startsWith('★');
    final body = hasStar ? trimmed.substring(1).trimLeft() : trimmed;
    final style = TextStyle(
      // polarity-stable：压在影像上
      color: Colors.white.withValues(alpha: 0.76),
      fontSize: AppTypography.labelSmall,
    );
    if (!hasStar) {
      return Text(
        body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const OmniIcon(
          icon: OmniIcons.star,
          size: 12,
          color: LibrarySpaceColors.ratingStar,
          filled: true,
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            body,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// Photos 分段底部地点网格（对齐原型 `.lb-places`）。
class LibraryPlacesGrid extends StatelessWidget {
  const LibraryPlacesGrid({
    required this.groups,
    required this.onSelectPlace,
    super.key,
  });

  final List<PhotoGroup> groups;
  final ValueChanged<PhotoGroup> onSelectPlace;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final items = groups.take(6).toList(growable: false);
    if (items.isEmpty) {
      return EnvEmptyState(
        icon: OmniIcons.pin,
        title: AppLocalizations.of(context).photosNoPlaces,
        compact: true,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = ResponsiveBreakpoints.isTabletViewport(
          MediaQuery.sizeOf(context),
        );
        final columns = isTablet ? 3 : 2;
        final spacing = isTablet ? 12.0 : 8.0;
        final radius = isTablet ? 22.0 : 18.0;
        final tileWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        final tileHeight = isTablet ? tileWidth * 10 / 16 : 88.0;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final group in items)
              SizedBox(
                width: tileWidth,
                height: tileHeight,
                child: MobilePressable(
                  semanticLabel: group.groupKey,
                  onTap: () => onSelectPlace(group),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (group.photos.isNotEmpty &&
                            (group.photos.first.coverUrl?.isNotEmpty ?? false))
                          PortalMediaThumbnail(
                            imageUrl: group.photos.first.coverUrl!,
                            cacheKey: group.photos.first.coverCacheKey,
                            cacheHeight: 280,
                            fit: BoxFit.cover,
                            borderRadius: BorderRadius.zero,
                            fallback: ColoredBox(color: env.surfaceTint),
                          )
                        else
                          ColoredBox(color: env.surfaceTint),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                LibrarySpaceColors.bannerBottomStart,
                                Colors.transparent,
                              ],
                              stops: [0, 0.78],
                            ),
                          ),
                        ),
                        Positioned(
                          left: isTablet ? 16 : 12,
                          right: isTablet ? 16 : 12,
                          bottom: isTablet ? 14 : 10,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  group.groupKey.split(',').first.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    // polarity-stable：压在影像上
                                    color: Colors.white,
                                    fontSize:
                                        isTablet
                                            ? AppTypography.titleSmall
                                            : AppTypography.bodyMedium,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${group.photoCount}',
                                style: TextStyle(
                                  // polarity-stable：压在影像上
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize: AppTypography.labelMicro,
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
          ],
        );
      },
    );
  }
}
