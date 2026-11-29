part of 'movie_detail_page.dart';

/// 影片详情头部剧照、浮动玻璃操作栏、海报身份卡与播放/清单行为带。
class _DetailBackdropHero extends StatelessWidget {
  const _DetailBackdropHero({
    required this.backdropUrl,
    required this.backdropCacheKey,
    required this.favorited,
    required this.canEdit,
    required this.canManageActions,
    required this.scraped,
    required this.onBack,
    required this.onEdit,
    this.onToggleFavorite,
    this.onMore,
  });

  final String? backdropUrl;
  final String backdropCacheKey;
  final bool favorited;
  final bool canEdit;
  final bool canManageActions;
  final bool scraped;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 248,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (backdropUrl != null && backdropUrl!.isNotEmpty)
            MoviePosterImage(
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
          else
            ColoredBox(color: env.surfaceRaised),
          // 底部溶入当前极性舞台底色：保证下方的标题与元信息在深/浅模式均有高对比度。
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.45, 0.85, 1.0],
                colors: [
                  env.stage.withValues(alpha: 0.25),
                  env.stage.withValues(alpha: 0.10),
                  env.stage.withValues(alpha: 0.72),
                  env.stage,
                ],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    MobileGlassIconButton(
                      tooltip: l10n.videoDetailBack,
                      vector: OmniIcons.chevronLeft,
                      onPressed: onBack,
                    ),
                    const Spacer(),
                    if (canEdit) ...[
                      Material(
                        color: env.iconButtonGlass,
                        borderRadius: BorderRadius.circular(24),
                        child: InkWell(
                          onTap: onEdit,
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: env.line10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              l10n.videoDetailEdit,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                                color: env.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (onToggleFavorite != null) ...[
                      Semantics(
                        button: true,
                        toggled: favorited,
                        label: l10n.videoFavorite,
                        child: Material(
                          color: env.iconButtonGlass,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: onToggleFavorite,
                            customBorder: const CircleBorder(),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: env.line10),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                favorited
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 22,
                                color: favorited ? env.accentInk : env.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (canManageActions && onMore != null) ...[
                      const SizedBox(width: 8),
                      MobileGlassIconButton(
                        tooltip: l10n.desktopMoviesEditDetails,
                        icon: Icons.more_horiz_rounded,
                        onPressed: onMore!,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterIdentityBlock extends StatelessWidget {
  const _PosterIdentityBlock({
    required this.item,
    required this.watched,
    required this.scraped,
  });

  final MovieVideoItem item;
  final bool watched;
  final bool scraped;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final director =
        item.crewMembers
            .where((member) => member.job?.toLowerCase() == 'director')
            .map((member) => member.name)
            .firstOrNull;
    final tagline = (item.tagline ?? '').trim();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: 108,
          height: 154,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: env.surfaceRaised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: env.line12),
            boxShadow: [
              BoxShadow(
                color: env.cardGlow,
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Hero(
            tag: 'movie-poster-${item.id}',
            child: MoviePosterImage(
              imageUrl: item.posterImageUrl,
              cacheKey: 'movie-poster:${item.id}',
              cacheWidth: MoviePosterImage.decodeWidth(context, 160, cap: 480),
              alignment: Alignment.topCenter,
              fallback: ColoredBox(
                color: env.surfaceRaised,
                child: Icon(
                  Icons.movie_outlined,
                  size: 32,
                  color: env.inkMuted,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (watched)
                      _MetaBadge(
                        label: l10n.videoWatched,
                        foreground: env.accentInk,
                        background: env.accentInk.withValues(alpha: 0.12),
                      ),
                    if (!scraped)
                      _MetaBadge(
                        label: l10n.desktopMoviesNotScraped,
                        foreground: env.statusWarning,
                        background: StatusTintColors.warningFill,
                      ),
                    if ((item.contentRating ?? '').trim().isNotEmpty)
                      _MetaBadge(label: item.contentRating!.trim()),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  item.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.headlineSection,
                    height: 1.15,
                    color: env.ink,
                  ),
                ),
                if (tagline.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    tagline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      fontStyle: FontStyle.italic,
                      color: env.inkMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (item.rating != null)
                      Text(
                        '★ ${item.rating!.toStringAsFixed(1)}',
                        style: TextStyle(
                          fontFamily: AppTypography.monoFamily,
                          fontFamilyFallback: AppTypography.monoFamilyFallback,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w700,
                          color: env.accentInk,
                        ),
                      ),
                    Text(
                      item.year,
                      style: TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.bodySmall,
                        color: env.inkMuted,
                      ),
                    ),
                    if (item.runtimeSeconds != null && item.runtimeSeconds! > 0)
                      Text(
                        item.runtimeText,
                        style: TextStyle(
                          fontFamily: AppTypography.monoFamily,
                          fontFamilyFallback: AppTypography.monoFamilyFallback,
                          fontSize: AppTypography.bodySmall,
                          color: env.inkMuted,
                        ),
                      ),
                  ],
                ),
                if (item.genres.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final genre in item.genres.take(3))
                        _MetaBadge(label: genre),
                    ],
                  ),
                ],
                if (director != null && director.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${l10n.videoDetailDirector} · $director',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: env.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, this.foreground, this.background});

  final String label;
  final Color? foreground;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background ?? env.surfaceTint,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: env.line10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTypography.labelMicro,
          fontWeight: FontWeight.w600,
          color: foreground ?? env.inkMuted,
        ),
      ),
    );
  }
}

class _PlayAndEngagementStrip extends StatelessWidget {
  const _PlayAndEngagementStrip({
    required this.item,
    required this.history,
    required this.watched,
    required this.watchlisted,
    required this.engaging,
    required this.onPlay,
    required this.onFromStart,
    this.onToggleWatchlist,
    this.onToggleWatched,
  });

  final MovieVideoItem item;
  final MovieWatchHistory? history;
  final bool watched;
  final bool watchlisted;
  final bool engaging;
  final VoidCallback onPlay;
  final VoidCallback onFromStart;
  final VoidCallback? onToggleWatchlist;
  final VoidCallback? onToggleWatched;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final rawPercent = history?.progressPercent ?? 0;
    final progress = watched ? 0.0 : (rawPercent / 100.0).clamp(0.0, 1.0);
    final resumable = progress > 0.02 && progress < 0.98;
    final remainingMin =
        resumable && (item.runtimeSeconds ?? 0) > 0
            ? (((item.runtimeSeconds!) * (1 - progress)) / 60).round().clamp(
              1,
              9999,
            )
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (resumable) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: env.surfaceGlass,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: env.line10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.desktopMoviesWatched((progress * 100).round()),
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        color: env.accentInk,
                      ),
                    ),
                    const Spacer(),
                    if (remainingMin != null)
                      Text(
                        l10n.videoHeroMinutesLeft(remainingMin),
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          color: env.inkMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: env.line12,
                    valueColor: AlwaysStoppedAnimation<Color>(env.accentInk),
                  ),
                ),
              ],
            ),
          ),
        ],
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onPlay,
                icon: Icon(
                  Icons.play_arrow_rounded,
                  size: 22,
                  color: env.actionFillInk,
                ),
                label: Text(
                  resumable
                      ? '${l10n.videoHeroResume} (${(progress * 100).round()}%)'
                      : l10n.videoDetailPlay,
                  style: TextStyle(
                    fontSize: AppTypography.bodyLarge,
                    fontWeight: FontWeight.w700,
                    color: env.actionFillInk,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: env.actionFill,
                  foregroundColor: env.actionFillInk,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            if (resumable) ...[
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: onFromStart,
                icon: Icon(Icons.replay_rounded, size: 18, color: env.ink),
                label: Text(
                  l10n.desktopMoviesFromStart,
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: env.surfaceGlass,
                  foregroundColor: env.ink,
                  side: BorderSide(color: env.line12),
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (onToggleWatchlist != null || onToggleWatched != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              if (onToggleWatchlist != null)
                Expanded(
                  child: _SecondaryGlassToggleButton(
                    icon:
                        watchlisted
                            ? Icons.bookmark_added_rounded
                            : Icons.bookmark_add_outlined,
                    label:
                        watchlisted
                            ? l10n.desktopMoviesRemoveWatchlist
                            : l10n.desktopMoviesAddWatchlist,
                    active: watchlisted,
                    disabled: engaging,
                    onTap: onToggleWatchlist!,
                  ),
                ),
              if (onToggleWatchlist != null && onToggleWatched != null)
                const SizedBox(width: 10),
              if (onToggleWatched != null)
                Expanded(
                  child: _SecondaryGlassToggleButton(
                    icon:
                        watched
                            ? Icons.check_circle_rounded
                            : Icons.check_circle_outline_rounded,
                    label:
                        watched
                            ? l10n.desktopMoviesMarkUnwatched
                            : l10n.desktopMoviesMarkWatched,
                    active: watched,
                    disabled: engaging,
                    onTap: onToggleWatched!,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SecondaryGlassToggleButton extends StatelessWidget {
  const _SecondaryGlassToggleButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.disabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: active ? env.accentInk.withValues(alpha: 0.14) : env.surfaceGlass,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color:
                  active ? env.accentInk.withValues(alpha: 0.45) : env.line10,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: active ? env.accentInk : env.inkMuted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTypography.bodySmall,
                    fontWeight: FontWeight.w600,
                    color: active ? env.accentInk : env.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    final quality =
        (item.resolutionHeight ?? 0) >= 2160
            ? '4K UHD'
            : (item.resolutionHeight ?? 0) >= 1080
            ? '1080p'
            : (item.resolutionHeight != null && item.resolutionHeight! > 0)
            ? '${item.resolutionHeight}p'
            : '—';

    final cells = <(String, String)>[
      (
        l10n.videoRating,
        item.rating != null ? item.rating!.toStringAsFixed(1) : '—',
      ),
      (l10n.videoYear, item.releaseDate?.year.toString() ?? item.year),
      (l10n.videoDuration, runtimeLabel),
      (l10n.desktopMoviesQuality, quality),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: env.surfaceGlass,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: env.line10),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              child: Container(
                decoration:
                    i == 0
                        ? null
                        : BoxDecoration(
                          border: Border(left: BorderSide(color: env.line09)),
                        ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      cells[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelNano,
                        fontWeight: FontWeight.w700,
                        color: env.groupLabelInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      cells[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.titleMedium,
                        color: env.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
