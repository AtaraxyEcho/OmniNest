part of 'series_detail_page.dart';

/// 剧集详情头部剧照、浮动玻璃操作栏、海报身份卡（含行内快速标题编辑）与播放/指标带。
class _SeriesBackdropHero extends StatelessWidget {
  const _SeriesBackdropHero({
    required this.backdropUrl,
    required this.backdropCacheKey,
    required this.favorited,
    required this.canEdit,
    required this.editMode,
    required this.saving,
    required this.onBack,
    required this.onToggleEdit,
    this.onToggleFavorite,
    this.onMore,
  });

  final String? backdropUrl;
  final String backdropCacheKey;
  final bool favorited;
  final bool canEdit;
  final bool editMode;
  final bool saving;
  final VoidCallback onBack;
  final VoidCallback onToggleEdit;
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
                        color: editMode ? env.actionFill : env.iconButtonGlass,
                        borderRadius: BorderRadius.circular(24),
                        child: InkWell(
                          onTap: onToggleEdit,
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: editMode ? env.accentInk : env.line10,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              saving
                                  ? '…'
                                  : editMode
                                  ? l10n.videoDetailSave
                                  : l10n.videoDetailEdit,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                fontWeight: FontWeight.w600,
                                color: editMode ? env.actionFillInk : env.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (onToggleFavorite != null)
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
                    if (canEdit && onMore != null) ...[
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

class _SeriesPosterIdentityBlock extends StatelessWidget {
  const _SeriesPosterIdentityBlock({
    required this.series,
    required this.seasonCount,
    required this.editMode,
    required this.scraped,
    required this.titleController,
  });

  final MovieSeries series;
  final int seasonCount;
  final bool editMode;
  final bool scraped;
  final TextEditingController titleController;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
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
            tag: 'movie-poster-${series.id}',
            child: MoviePosterImage(
              imageUrl: series.posterImageUrl,
              cacheKey: 'movie-series-poster:${series.id}',
              cacheWidth: MoviePosterImage.decodeWidth(context, 160, cap: 480),
              alignment: Alignment.topCenter,
              fallback: ColoredBox(
                color: env.surfaceRaised,
                child: Icon(Icons.tv_outlined, size: 32, color: env.inkMuted),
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
                    if (!scraped)
                      _SeriesBadge(
                        label: l10n.desktopMoviesNotScraped,
                        foreground: env.statusWarning,
                        background: StatusTintColors.warningFill,
                      ),
                    if ((series.contentRating ?? '').trim().isNotEmpty)
                      _SeriesBadge(label: series.contentRating!.trim()),
                  ],
                ),
                const SizedBox(height: 6),
                if (editMode)
                  TextField(
                    controller: titleController,
                    cursorColor: env.accentInk,
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize: AppTypography.headlineSection,
                      color: env.ink,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: env.surfaceRaised,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: env.accentInk),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: env.accentInk),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  )
                else
                  Text(
                    series.title,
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
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (series.rating != null)
                      Text(
                        '★ ${series.rating!.toStringAsFixed(1)}',
                        style: TextStyle(
                          fontFamily: AppTypography.monoFamily,
                          fontFamilyFallback: AppTypography.monoFamilyFallback,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w700,
                          color: env.accentInk,
                        ),
                      ),
                    Text(
                      series.year,
                      style: TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.bodySmall,
                        color: env.inkMuted,
                      ),
                    ),
                    Text(
                      l10n.videoDetailSeasonCount(seasonCount),
                      style: TextStyle(
                        fontFamily: AppTypography.monoFamily,
                        fontFamilyFallback: AppTypography.monoFamilyFallback,
                        fontSize: AppTypography.bodySmall,
                        color: env.inkMuted,
                      ),
                    ),
                  ],
                ),
                if (series.genres.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final genre in series.genres.take(3))
                        _SeriesBadge(label: genre),
                    ],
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

class _SeriesBadge extends StatelessWidget {
  const _SeriesBadge({required this.label, this.foreground, this.background});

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

class _SeriesPlayAndMetricsStrip extends StatelessWidget {
  const _SeriesPlayAndMetricsStrip({
    required this.series,
    required this.seasonCount,
    required this.intent,
    required this.activeResume,
    required this.busyPlay,
    required this.onPlay,
    this.onFromStart,
    this.onOpenEpisodes,
  });

  final MovieSeries series;
  final int seasonCount;
  final SeriesPlayIntent? intent;
  final MovieContinueWatching? activeResume;
  final bool busyPlay;
  final VoidCallback onPlay;
  final VoidCallback? onFromStart;
  final VoidCallback? onOpenEpisodes;

  String _playLabel(AppLocalizations l10n) => switch (intent?.kind) {
    SeriesPlayIntentKind.resume => l10n.videoDetailContinueWatching,
    SeriesPlayIntentKind.nextEpisode => l10n.videoDetailPlayNextEpisode,
    _ => l10n.videoDetailPlay,
  };

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final resumeFraction =
        activeResume != null
            ? (activeResume!.progressPercent / 100).clamp(0.0, 1.0)
            : 0.0;

    final cells = <(String, String)>[
      (
        l10n.videoRating,
        series.rating != null ? series.rating!.toStringAsFixed(1) : '—',
      ),
      (l10n.videoYear, series.firstAirDate?.year.toString() ?? series.year),
      (l10n.desktopSeriesSeasonCountLabel, '$seasonCount'),
      (l10n.videoGenre, series.genres.isEmpty ? '—' : series.genres.first),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activeResume != null && resumeFraction > 0.02) ...[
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
                      l10n.desktopMoviesWatched((resumeFraction * 100).round()),
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        color: env.accentInk,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      activeResume!.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                    value: resumeFraction,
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
                onPressed: busyPlay ? null : onPlay,
                icon: Icon(
                  Icons.play_arrow_rounded,
                  size: 22,
                  color: env.actionFillInk,
                ),
                label: Text(
                  _playLabel(l10n),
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
            if (onFromStart != null) ...[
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
        const SizedBox(height: 16),
        MobilePressable(
          onTap: onOpenEpisodes,
          child: Container(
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
                                border: Border(
                                  left: BorderSide(color: env.line09),
                                ),
                              ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Column(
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
                              fontFamilyFallback:
                                  AppTypography.serifFamilyFallback,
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
          ),
        ),
      ],
    );
  }
}

class _SeriesTabBar extends StatelessWidget {
  const _SeriesTabBar({required this.active, required this.onSelect});

  final _SeriesTab active;
  final ValueChanged<_SeriesTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: MobileSegmentedControl<_SeriesTab>(
        values: _SeriesTab.values,
        selected: active,
        shrinkToFit: true,
        onSelected: onSelect,
        labelBuilder:
            (tab) => switch (tab) {
              _SeriesTab.overview => l10n.videoDetailTabOverview,
              _SeriesTab.episodes => l10n.desktopSeriesEpisodes,
            },
      ),
    );
  }
}

class _SeriesToolsRow extends StatelessWidget {
  const _SeriesToolsRow({required this.onFiles, required this.onSubtitles});

  final VoidCallback onFiles;
  final VoidCallback onSubtitles;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: onFiles,
            icon: const Icon(Icons.folder_open_rounded, size: 18),
            label: Text(l10n.desktopSeriesFiles),
            style: OutlinedButton.styleFrom(
              foregroundColor: env.accentInk,
              side: BorderSide(color: env.line10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          OutlinedButton.icon(
            onPressed: onSubtitles,
            icon: const Icon(Icons.subtitles_rounded, size: 18),
            label: Text(l10n.desktopSeriesSubtitles),
            style: OutlinedButton.styleFrom(
              foregroundColor: env.accentInk,
              side: BorderSide(color: env.line10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
