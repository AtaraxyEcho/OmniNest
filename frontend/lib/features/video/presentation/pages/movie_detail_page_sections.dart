part of 'movie_detail_page.dart';

/// 影片详情折叠吸顶顶栏（SliverAppBar + 视差背景）、静态骨架屏、海报身份卡与播放/清单行为带。
class _DetailSliverBackdropBar extends StatelessWidget {
  const _DetailSliverBackdropBar({
    required this.title,
    required this.backdropUrl,
    required this.backdropCacheKey,
    required this.canEdit,
    required this.onBack,
    required this.onEdit,
    this.posterHeroTag,
  });

  final String title;
  final String? posterHeroTag;
  final String? backdropUrl;
  final String backdropCacheKey;
  final bool canEdit;
  final VoidCallback onBack;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final art =
        backdropUrl != null && backdropUrl!.isNotEmpty
            ? MoviePosterImage(
              imageUrl: backdropUrl,
              cacheKey: backdropCacheKey,
              cacheWidth: MoviePosterImage.decodeWidth(
                context,
                MediaQuery.sizeOf(context).width,
                cap: 1600,
              ),
              alignment: Alignment.topCenter,
              fallback: ColoredBox(color: env.surfaceRaised),
            )
            : ColoredBox(color: env.surfaceRaised);
    return MovieDetailSliverHeader(
      title: title,
      leading: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: MovieDetailHeroScrimButton(
            tooltip: l10n.videoDetailBack,
            icon: OmniIcons.chevronLeft,
            onPressed: onBack,
          ),
        ),
      ),
      actions: [
        if (canEdit)
          Center(
            child: MovieDetailHeroScrimButton(
              tooltip: l10n.videoDetailEdit,
              icon: OmniIcons.edit,
              iconSize: 18,
              onPressed: onEdit,
            ),
          ),
        SizedBox(width: MediaQuery.sizeOf(context).width >= 700 ? 28 : 16),
      ],
      background: Stack(
        fit: StackFit.expand,
        children: [
          posterHeroTag != null ? Hero(tag: posterHeroTag!, child: art) : art,
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.25, 0.62, 1.0],
                colors: [
                  Colors.black.withValues(alpha: 0.40),
                  Colors.transparent,
                  env.stage.withValues(alpha: 0.60),
                  env.stage,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterIdentityBlock extends StatelessWidget {
  const _PosterIdentityBlock({required this.item});

  final MovieVideoItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final eyebrowParts = <String>[
      if (item.genres.isNotEmpty) item.genres.take(2).join(' · '),
      if (item.runtimeSeconds != null && item.runtimeSeconds! > 0)
        item.runtimeText,
    ];
    final qualityBadge = _videoResolutionLabel(item.resolutionHeight);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrowParts.isNotEmpty) ...[
          Text(
            eyebrowParts.join(' · ').toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTypography.monoFamily,
              fontFamilyFallback: AppTypography.monoFamilyFallback,
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: env.accentInk,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          item.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            // ignore: font_size_whitelist
            fontSize: 42,
            height: 0.98,
            letterSpacing: -0.5,
            color: env.ink,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (item.rating != null && item.rating! > 0)
              _MetaBadge(
                label: item.rating!.toStringAsFixed(1),
                leadingIcon: OmniIcons.star,
                filledIcon: true,
                foreground:
                    env.brightness == Brightness.light
                        ? MovieOverlayColors.ratingAmberLight
                        : MovieOverlayColors.ratingGold,
              ),
            if (item.year.isNotEmpty) _MetaBadge(label: item.year),
            if (item.runtimeSeconds != null && item.runtimeSeconds! > 0)
              _MetaBadge(label: item.runtimeText),
            if (qualityBadge != null) _MetaBadge(label: qualityBadge),
          ],
        ),
      ],
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({
    required this.label,
    this.leadingIcon,
    this.filledIcon = false,
    this.foreground,
    this.background,
  });

  final String label;
  final OmniIconsData? leadingIcon;
  final bool filledIcon;
  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final fg = foreground ?? env.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? env.surfaceTint,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: env.line10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingIcon != null) ...[
            OmniIcon(
              icon: leadingIcon!,
              size: 12,
              color: fg,
              filled: filledIcon,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelMicro,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayAndEngagementStrip extends StatelessWidget {
  const _PlayAndEngagementStrip({
    required this.watchlisted,
    required this.favorited,
    required this.engaging,
    required this.primaryLabel,
    required this.onPlay,
    required this.onMore,
    this.onToggleWatchlist,
    this.onToggleFavorite,
  });

  final bool watchlisted;
  final bool favorited;
  final bool engaging;
  final String primaryLabel;
  final VoidCallback onPlay;
  final VoidCallback onMore;
  final VoidCallback? onToggleWatchlist;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: onPlay,
          icon: OmniIcon(
            icon: OmniIcons.play,
            size: 17,
            color: env.actionFillInk,
            filled: true,
          ),
          label: Text(
            primaryLabel,
            style: TextStyle(
              fontSize: AppTypography.bodyMedium,
              fontWeight: FontWeight.w700,
              color: env.actionFillInk,
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: env.actionFill,
            foregroundColor: env.actionFillInk,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                toggled: watchlisted,
                label:
                    watchlisted
                        ? l10n.desktopMoviesInWatchlist
                        : l10n.desktopMoviesAddWatchlist,
                child: Material(
                  color:
                      LowPerfScope.isSolidSurface(context)
                          ? env.surfaceGlass
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: engaging ? null : onToggleWatchlist,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              watchlisted
                                  ? env.accentInk.withValues(alpha: 0.55)
                                  : env.ink.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OmniIcon(
                            icon:
                                watchlisted ? OmniIcons.check : OmniIcons.plus,
                            size: 17,
                            color: watchlisted ? env.accentInk : env.ink,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              watchlisted
                                  ? l10n.desktopMoviesInWatchlist
                                  : l10n.desktopMoviesAddWatchlist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                                color: watchlisted ? env.accentInk : env.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _DetailSquareAction(
              tooltip: l10n.videoFavorite,
              toggled: favorited,
              onTap: engaging ? null : onToggleFavorite,
              color: favorited ? MovieOverlayColors.coralHeart : env.ink,
              icon: OmniIcon(
                icon: OmniIcons.heart,
                size: 18,
                color: favorited ? MovieOverlayColors.coralHeart : env.ink,
                strokeWidth: favorited ? 2.4 : 1.8,
                filled: favorited,
              ),
            ),
            const SizedBox(width: 8),
            _DetailSquareAction(
              tooltip: l10n.coreMore,
              onTap: onMore,
              color: env.ink,
              icon: OmniIcon(icon: OmniIcons.more, size: 22, color: env.ink),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailSquareAction extends StatelessWidget {
  const _DetailSquareAction({
    required this.tooltip,
    required this.onTap,
    required this.color,
    required this.icon,
    this.toggled = false,
  });

  final String tooltip;
  final VoidCallback? onTap;
  final Color color;
  final Widget icon;
  final bool toggled;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: toggled,
        label: tooltip,
        child: Material(
          color:
              LowPerfScope.isSolidSurface(context)
                  ? env.surfaceGlass
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color:
                      toggled
                          ? color.withValues(alpha: 0.5)
                          : env.ink.withValues(alpha: 0.14),
                ),
              ),
              child: icon,
            ),
          ),
        ),
      ),
    );
  }
}

class _MovieResumeStrip extends StatelessWidget {
  const _MovieResumeStrip({
    required this.item,
    required this.history,
    required this.onFromStart,
  });

  final MovieVideoItem item;
  final MovieWatchHistory? history;
  final VoidCallback onFromStart;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final percent = (history?.progressPercent ?? 0).clamp(0, 100).toInt();
    final progress = percent / 100.0;
    if (progress <= 0.02 || progress >= 0.98 || history?.completed == true) {
      return const SizedBox.shrink();
    }
    final remainingMinutes =
        (item.runtimeSeconds ?? 0) > 0
            ? (((item.runtimeSeconds!) * (1 - progress)) / 60).round().clamp(
              1,
              9999,
            )
            : null;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: env.line12,
              valueColor: AlwaysStoppedAnimation<Color>(env.accentInk),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  remainingMinutes != null
                      ? l10n.videoHeroMinutesLeft(remainingMinutes)
                      : l10n.desktopMoviesWatched(percent),
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.inkMuted,
                  ),
                ),
              ),
              TextButton(
                onPressed: onFromStart,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 0),
                  minimumSize: const Size(0, 28),
                ),
                child: Text(
                  l10n.desktopMoviesFromStart,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.accentInk,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MovieIssueBanner extends ConsumerWidget {
  const _MovieIssueBanner({
    required this.item,
    required this.onMatch,
    required this.onAddSubtitle,
  });

  final MovieVideoItem item;
  final VoidCallback onMatch;
  final VoidCallback onAddSubtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final capabilities = ref.watch(userCapabilitiesProvider);
    if (!capabilities.canManageMediaLibrary && !item.writable) {
      return const SizedBox.shrink();
    }
    final scraped =
        item.metadataStatus.toUpperCase() == 'MATCHED' ||
        item.metadataStatus.toUpperCase() == 'MANUAL';
    final subtitles = ref.watch(movieSubtitlesProvider(item.id));
    final String title;
    final String hint;
    final String action;
    final OmniIconsData icon;
    final VoidCallback onPressed;
    if (!scraped) {
      title = l10n.desktopMoviesIssueNoMetadata;
      hint = l10n.desktopMoviesNoMetadataHint;
      action = l10n.desktopMoviesIssueMatchAction;
      icon = OmniIcons.sparkle;
      onPressed = onMatch;
    } else if (subtitles.asData?.value.isEmpty == true) {
      title = l10n.desktopMoviesIssueNoSubtitles;
      hint = l10n.desktopMoviesIssueNoSubtitlesHint;
      action = l10n.desktopMoviesIssueAddAction;
      icon = OmniIcons.captions;
      onPressed = onAddSubtitle;
    } else {
      return const SizedBox.shrink();
    }

    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: 4, bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: env.accentInk.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: env.accentInk.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            OmniIcon(icon: icon, size: 18, color: env.accentInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: AppTypography.bodyLarge,
                      fontWeight: FontWeight.w700,
                      color: env.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      height: 1.35,
                      color: env.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: env.actionFill,
                foregroundColor: env.actionFillInk,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(
                action,
                style: TextStyle(
                  fontSize: AppTypography.labelMedium,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String? _videoResolutionLabel(int? height) {
  if (height == null || height <= 0) {
    return null;
  }
  if (height >= 2000) {
    return '4K';
  }
  return '${height}P';
}

class _DetailMetricsStrip extends StatelessWidget {
  const _DetailMetricsStrip({required this.item});

  final MovieVideoItem item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final runtimeMinutes = (item.runtimeSeconds ?? 0) ~/ 60;
    final runtimeLabel =
        runtimeMinutes > 0
            ? (runtimeMinutes >= 60
                ? '${runtimeMinutes ~/ 60}h ${runtimeMinutes % 60}m'
                : '${runtimeMinutes}m')
            : '—';
    final yearValue =
        item.releaseDate?.year.toString() ??
        (item.year.isEmpty ? '—' : item.year);
    final genreValue = item.genres.isEmpty ? '—' : item.genres.first;
    final ratingValue =
        item.rating != null ? '★ ${item.rating!.toStringAsFixed(1)}' : '—';

    final cells = <(String, String)>[
      (l10n.videoYear, yearValue),
      (l10n.videoDuration, runtimeLabel),
      (l10n.videoGenre, genreValue),
      (l10n.videoRating, ratingValue),
    ];

    Widget factCell((String, String) entry) => Expanded(
      child: Container(
        color: env.surfaceGlass,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.$1.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTypography.labelMicro,
                letterSpacing: 1.2,
                color: env.inkMuted,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              entry.$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTypography.bodyLarge,
                fontWeight: FontWeight.w600,
                color: env.ink,
              ),
            ),
          ],
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: env.line09),
        ),
        child: Column(
          children: [
            Row(
              children: [
                factCell(cells[0]),
                Container(width: 1, height: 64, color: env.line07),
                factCell(cells[1]),
              ],
            ),
            Divider(height: 1, thickness: 1, color: env.line07),
            Row(
              children: [
                factCell(cells[2]),
                Container(width: 1, height: 64, color: env.line07),
                factCell(cells[3]),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
