part of 'series_detail_page.dart';

/// 剧集详情折叠吸顶顶栏（SliverAppBar + 视差背景）、静态骨架屏、海报身份卡与播放/指标带。
class _SeriesSliverBackdropBar extends StatelessWidget {
  const _SeriesSliverBackdropBar({
    required this.title,
    required this.backdropUrl,
    required this.backdropCacheKey,
    required this.canEdit,
    required this.onBack,
    required this.onEdit,
  });

  final String title;
  final String? backdropUrl;
  final String backdropCacheKey;
  final bool canEdit;
  final VoidCallback onBack;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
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
        SizedBox(
          width:
              ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))
                  ? 28
                  : 16,
        ),
      ],
      background: Stack(
        fit: StackFit.expand,
        children: [
          if (backdropUrl != null && backdropUrl!.isNotEmpty)
            Hero(
              tag: backdropCacheKey.replaceFirst(
                'movie-series-backdrop:',
                'movie-poster-',
              ),
              child: MoviePosterImage(
                imageUrl: backdropUrl,
                cacheKey: backdropCacheKey,
                cacheWidth: MoviePosterImage.decodeWidth(
                  context,
                  MediaQuery.sizeOf(context).width,
                  cap: 1600,
                ),
                alignment: Alignment.topCenter,
                fallback: ColoredBox(color: env.surfaceRaised),
              ),
            )
          else
            ColoredBox(color: env.surfaceRaised),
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

/// 剧集详情加载态静态结构化骨架屏（无转圈指示器）。
class _SeriesDetailSkeleton extends StatelessWidget {
  const _SeriesDetailSkeleton({required this.onBack});

  final VoidCallback onBack;

  Widget _box(
    MobileEnvPalette env, {
    double? width,
    required double height,
    double radius = 12,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: env.surfaceRaised,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 210,
              color: env.surfaceRaised,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              alignment: Alignment.topLeft,
              child: MobileGlassIconButton(
                tooltip: l10n.videoDetailBack,
                vector: OmniIcons.chevronLeft,
                onPressed: onBack,
              ),
            ),
            MobileConstrainedContent(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _box(env, width: 108, height: 154, radius: 16),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _box(env, width: 88, height: 18, radius: 8),
                              const SizedBox(height: 10),
                              _box(env, height: 26, radius: 10),
                              const SizedBox(height: 8),
                              _box(env, width: 150, height: 16, radius: 8),
                              const SizedBox(height: 12),
                              _box(env, width: 112, height: 16, radius: 8),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _box(env, height: 48, radius: 14),
                    const SizedBox(height: 16),
                    _box(env, height: 72, radius: 18),
                    const SizedBox(height: 18),
                    _box(env, width: 180, height: 36, radius: 12),
                    const SizedBox(height: 16),
                    _box(env, height: 112, radius: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeriesPosterIdentityBlock extends ConsumerWidget {
  const _SeriesPosterIdentityBlock({
    required this.series,
    required this.hasEpisodes,
  });

  final MovieSeries series;
  final bool hasEpisodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final episodes =
        hasEpisodes
            ? ref.watch(movieSeriesEpisodesProvider(series.id)).asData?.value ??
                const <MovieVideoItem>[]
            : const <MovieVideoItem>[];
    final resolutionHeight = episodes
        .map((episode) => episode.resolutionHeight ?? 0)
        .fold<int>(0, (highest, height) => height > highest ? height : highest);
    final qualityLabel =
        resolutionHeight >= 2000
            ? '4K'
            : resolutionHeight > 0
            ? '${resolutionHeight}P'
            : null;
    final kindLabel =
        series.seriesType.toUpperCase() == 'ANIME'
            ? l10n.videoSectionAnime
            : l10n.videoSectionSeries;
    final eyebrowParts = <String>[
      kindLabel,
      if (series.genres.isNotEmpty) series.genres.take(2).join(' · '),
    ];
    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrowParts.join(' · ').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.monoFamily,
            fontFamilyFallback: AppTypography.monoFamilyFallback,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.45,
            color: isTablet ? TabletV2Tokens.watchStillEyebrow : env.accentInk,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          series.title,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize:
                isTablet
                    ? AppTypography.displayLarge
                    : AppTypography.loginTabletTitle,
            height: 0.98,
            letterSpacing: -0.5,
            color: isTablet ? TabletV2Tokens.photoWindowInk : env.ink,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (series.rating != null && series.rating! > 0)
              _SeriesBadge(
                label: '★ ${series.rating!.toStringAsFixed(1)}',
                foreground:
                    isTablet
                        ? TabletV2Tokens.goldRatingInk
                        : (env.brightness == Brightness.light
                            ? MovieOverlayColors.ratingAmberLight
                            : MovieOverlayColors.ratingGold),
                background: isTablet ? TabletV2Tokens.goldRatingFill : null,
                borderColor: isTablet ? TabletV2Tokens.goldRatingBorder : null,
              ),
            if (series.year.isNotEmpty)
              _SeriesBadge(
                label: series.year,
                foreground: isTablet ? TabletV2Tokens.photoWindowInk : null,
                background: isTablet ? TabletV2Tokens.stageChipBg : null,
                borderColor: isTablet ? TabletV2Tokens.stageChipBorder : null,
              ),
            if (series.genres.isNotEmpty)
              _SeriesBadge(
                label: series.genres.first,
                foreground: isTablet ? TabletV2Tokens.photoWindowInk : null,
                background: isTablet ? TabletV2Tokens.stageChipBg : null,
                borderColor: isTablet ? TabletV2Tokens.stageChipBorder : null,
              ),
            if (qualityLabel != null)
              _SeriesBadge(
                label: qualityLabel,
                foreground: isTablet ? TabletV2Tokens.photoWindowInk : null,
                background: isTablet ? TabletV2Tokens.stageChipBg : null,
                borderColor: isTablet ? TabletV2Tokens.stageChipBorder : null,
              ),
          ],
        ),
      ],
    );
  }
}

class _SeriesBadge extends StatelessWidget {
  const _SeriesBadge({
    required this.label,
    this.foreground,
    this.background,
    this.borderColor,
  });

  final String label;
  final Color? foreground;
  final Color? background;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? env.surfaceTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? env.line10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTypography.labelSmall,
          fontWeight: FontWeight.w600,
          color: foreground ?? env.inkMuted,
        ),
      ),
    );
  }
}

class _SeriesPlayAndMetricsStrip extends StatelessWidget {
  const _SeriesPlayAndMetricsStrip({
    required this.busyPlay,
    required this.primaryLabel,
    required this.watchlisted,
    required this.favorited,
    required this.onPlay,
    required this.onMore,
    this.engagingWatchlist = false,
    this.onToggleWatchlist,
    this.onToggleFavorite,
  });

  final bool busyPlay;
  final String primaryLabel;
  final bool watchlisted;
  final bool favorited;
  final bool engagingWatchlist;
  final VoidCallback onPlay;
  final VoidCallback onMore;
  final VoidCallback? onToggleWatchlist;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    if (ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))) {
      return VideoDetailTabletActionRow(
        primaryLabel: primaryLabel,
        onPlay: onPlay,
        busyPlay: busyPlay,
        watchlisted: watchlisted,
        favorited: favorited,
        busy: engagingWatchlist,
        onMore: onMore,
        onToggleWatchlist: onToggleWatchlist,
        onToggleFavorite: onToggleFavorite,
      );
    }
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: busyPlay ? null : onPlay,
          icon: OmniIcon(
            icon: OmniIcons.play,
            size: 17,
            color: env.actionFillInk,
            filled: true,
          ),
          label: Text(
            primaryLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
                    onTap: engagingWatchlist ? null : onToggleWatchlist,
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
            _SeriesSquareAction(
              tooltip: l10n.videoFavorite,
              toggled: favorited,
              onTap: onToggleFavorite,
              icon: OmniIcon(
                icon: OmniIcons.heart,
                size: 18,
                color: favorited ? MovieOverlayColors.coralHeart : env.ink,
                strokeWidth: favorited ? 2.4 : 1.8,
                filled: favorited,
              ),
            ),
            const SizedBox(width: 8),
            _SeriesSquareAction(
              tooltip: l10n.coreMore,
              onTap: onMore,
              icon: OmniIcon(icon: OmniIcons.more, size: 22, color: env.ink),
            ),
          ],
        ),
      ],
    );
  }
}

class _SeriesSquareAction extends StatelessWidget {
  const _SeriesSquareAction({
    required this.tooltip,
    required this.onTap,
    required this.icon,
    this.toggled = false,
  });

  final String tooltip;
  final VoidCallback? onTap;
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
                          ? MovieOverlayColors.coralHeart.withValues(alpha: 0.5)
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

class _SeriesResumeStrip extends StatelessWidget {
  const _SeriesResumeStrip({
    required this.watched,
    required this.total,
    this.activeResume,
    this.onFromStart,
  });

  final int watched;
  final int total;
  final MovieContinueWatching? activeResume;
  final VoidCallback? onFromStart;

  @override
  Widget build(BuildContext context) {
    if (total <= 0) {
      return const SizedBox.shrink();
    }
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final progress = (watched / total).clamp(0.0, 1.0);
    if (ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))) {
      final tokens = TabletV2Tokens.of(context);
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: TabletV2Tokens.watchStillTrack,
                    valueColor: AlwaysStoppedAnimation<Color>(tokens.btnAccent),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Text(
                l10n.seriesEpisodesWatchedProgress(watched, total),
                style: const TextStyle(
                  fontSize: AppTypography.bodySmall,
                  color: TabletV2Tokens.watchStillSubtitle,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 18),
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
                  l10n.seriesEpisodesWatchedProgress(watched, total),
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.inkMuted,
                  ),
                ),
              ),
              if (activeResume != null && onFromStart != null)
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

class _SeriesIssueBanner extends ConsumerWidget {
  const _SeriesIssueBanner({
    required this.series,
    required this.hasEpisodes,
    required this.canManage,
    required this.canMatch,
    required this.onMatch,
    required this.onEdit,
    required this.onAddSubtitle,
  });

  final MovieSeries series;
  final bool hasEpisodes;
  final bool canManage;
  final bool canMatch;
  final VoidCallback onMatch;
  final VoidCallback onEdit;
  final VoidCallback onAddSubtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canManage) {
      return const SizedBox.shrink();
    }
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final scraped =
        series.metadataStatus.toUpperCase() == 'MATCHED' ||
        series.metadataStatus.toUpperCase() == 'MANUAL';
    if (scraped && !hasEpisodes) {
      return const SizedBox.shrink();
    }
    final episodes =
        scraped && hasEpisodes
            ? ref.watch(movieSeriesEpisodesProvider(series.id)).asData?.value ??
                const <MovieVideoItem>[]
            : const <MovieVideoItem>[];
    // 仅检查首集字幕状态避免 50-128 集长番进详情页瞬间并发 N 次字幕接口请求。
    final sampleEpisode = episodes.isNotEmpty ? episodes.first : null;
    final sampleTracks =
        sampleEpisode == null
            ? null
            : ref.watch(movieSubtitlesProvider(sampleEpisode.id));
    final allSubtitleListsLoaded =
        scraped && sampleTracks != null && sampleTracks.asData != null;
    final hasSubtitle = sampleTracks?.asData?.value.isNotEmpty == true;

    final String title;
    final String hint;
    final String action;
    final OmniIconsData icon;
    final VoidCallback onPressed;
    if (!scraped) {
      title = l10n.desktopMoviesIssueNoMetadata;
      hint = l10n.desktopMoviesNoMetadataHint;
      action =
          canMatch ? l10n.desktopMoviesIssueMatchAction : l10n.videoDetailEdit;
      icon = canMatch ? OmniIcons.sparkle : OmniIcons.edit;
      onPressed = canMatch ? onMatch : onEdit;
    } else if (allSubtitleListsLoaded && !hasSubtitle) {
      title = l10n.desktopMoviesIssueNoSubtitles;
      hint = l10n.desktopMoviesIssueNoSubtitlesHint;
      action = l10n.desktopMoviesIssueAddAction;
      icon = OmniIcons.captions;
      onPressed = onAddSubtitle;
    } else {
      return const SizedBox.shrink();
    }

    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    if (isTablet) {
      final tokens = TabletV2Tokens.of(context);
      final noBlur = tokens.isSolid || LowPerfScope.disablesBlur(context);
      final card = Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: TabletV2Tokens.stageChipBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: TabletV2Tokens.stageWatchlistOnBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OmniIcon(icon: icon, size: 17, color: tokens.btnAccent),
            const SizedBox(width: 11),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w700,
                      color: TabletV2Tokens.photoWindowInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppTypography.labelSmall,
                      height: 1.35,
                      color: TabletV2Tokens.watchStillSubtitle,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: tokens.btnAccent,
                foregroundColor: tokens.btnAccentInk,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: const StadiumBorder(),
              ),
              child: Text(
                action,
                style: const TextStyle(
                  fontSize: AppTypography.labelMedium,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
      return Semantics(
        liveRegion: true,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child:
                    noBlur
                        ? card
                        : MobileEnvBlur(
                          sigma: 14,
                          saturation: 1.3,
                          child: card,
                        ),
              ),
            ),
          ),
        ),
      );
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

class _SeriesFacts extends StatelessWidget {
  const _SeriesFacts({required this.series, required this.seasonCount});

  final MovieSeries series;
  final int seasonCount;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final cells = <(String, String)>[
      (l10n.videoYear, series.firstAirDate?.year.toString() ?? series.year),
      (l10n.desktopSeriesSeasonCountLabel, '$seasonCount'),
      (l10n.videoGenre, series.genres.isEmpty ? '—' : series.genres.first),
      (
        l10n.videoRating,
        series.rating != null ? '★ ${series.rating!.toStringAsFixed(1)}' : '—',
      ),
    ];
    Widget cell((String, String) entry) => Expanded(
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
                fontSize: AppTypography.labelSmall,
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

    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: env.line09),
        ),
        child:
            isTablet
                // 对齐原型 tablet.css:94：平板端四项基础信息排成单行四列，避免浪费横屏空间。
                ? Row(
                  children: [
                    cell(cells[0]),
                    Container(width: 1, height: 64, color: env.line07),
                    cell(cells[1]),
                    Container(width: 1, height: 64, color: env.line07),
                    cell(cells[2]),
                    Container(width: 1, height: 64, color: env.line07),
                    cell(cells[3]),
                  ],
                )
                : Column(
                  children: [
                    Row(
                      children: [
                        cell(cells[0]),
                        Container(width: 1, height: 64, color: env.line07),
                        cell(cells[1]),
                      ],
                    ),
                    Divider(height: 1, thickness: 1, color: env.line07),
                    Row(
                      children: [
                        cell(cells[2]),
                        Container(width: 1, height: 64, color: env.line07),
                        cell(cells[3]),
                      ],
                    ),
                  ],
                ),
      ),
    );
  }
}
