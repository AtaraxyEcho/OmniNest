part of 'desktop_series_detail_page.dart';

class _SeriesMetaStrip extends StatelessWidget {
  const _SeriesMetaStrip({
    required this.series,
    required this.seasons,
    this.onOpenEpisodes,
  });

  final MovieSeries series;
  final List<MovieSeason> seasons;
  final VoidCallback? onOpenEpisodes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final episodeCount = seasons.fold<int>(
      0,
      (sum, season) => sum + (season.episodeCount ?? 0),
    );
    final hasEpisodeCount = seasons.any(
      (season) => season.episodeCount != null,
    );
    final cells = <(String, String, String, VoidCallback?)>[
      (
        l10n.videoRating,
        series.rating != null ? '★ ${series.rating!.toStringAsFixed(1)}' : '—',
        'TMDB',
        null,
      ),
      (
        l10n.videoYear,
        series.firstAirDate?.year.toString() ?? '—',
        _seriesTypeLabel(series.seriesType, l10n),
        null,
      ),
      (
        l10n.desktopSeriesEpisodes,
        hasEpisodeCount ? '$episodeCount' : '—',
        l10n.desktopSeriesSeasonCount(seasons.length),
        onOpenEpisodes,
      ),
      (
        l10n.videoGenre,
        series.genres.isEmpty ? '—' : series.genres.take(2).join(' · '),
        '',
        null,
      ),
      (
        l10n.videoContentRating,
        series.contentRating?.isNotEmpty == true ? series.contentRating! : '—',
        '',
        null,
      ),
    ];
    final radius = BorderRadius.circular(16);
    final narrow = MediaQuery.sizeOf(context).width <= 1180;
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    final stripCard = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: radius,
        ),
        clipBehavior: Clip.antiAlias,
        child:
            narrow
                // 对齐原型 more.css:136：<=1180px 视口折为 3 列，避免 5 列挤压。
                ? LayoutBuilder(
                  builder: (context, constraints) {
                    final cellWidth = constraints.maxWidth / 3;
                    return Wrap(
                      children: [
                        for (var index = 0; index < cells.length; index++)
                          SizedBox(
                            width: cellWidth,
                            child: _MetaStripCell(
                              first: index % 3 == 0,
                              topBorder: index >= 3,
                              eyebrow: cells[index].$1.toUpperCase(),
                              value: cells[index].$2,
                              subtext: cells[index].$3,
                              onTap: cells[index].$4,
                            ),
                          ),
                      ],
                    );
                  },
                )
                : Row(
                  children: [
                    for (var index = 0; index < cells.length; index++)
                      Expanded(
                        child: _MetaStripCell(
                          first: index == 0,
                          eyebrow: cells[index].$1.toUpperCase(),
                          value: cells[index].$2,
                          subtext: cells[index].$3,
                          onTap: cells[index].$4,
                        ),
                      ),
                  ],
                ),
      ),
    );
    if (backdropActive && !solidSurface) {
      return DesktopGlassSurface(borderRadius: radius, child: stripCard);
    }
    return stripCard;
  }
}

class _MetaStripCell extends StatelessWidget {
  const _MetaStripCell({
    required this.first,
    this.topBorder = false,
    required this.eyebrow,
    required this.value,
    required this.subtext,
    this.onTap,
  });

  final bool first;
  final bool topBorder;
  final String eyebrow;
  final String value;
  final String subtext;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        border: Border(
          left: first ? BorderSide.none : BorderSide(color: skin.line),
          top: topBorder ? BorderSide(color: skin.line) : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DesktopType.eyebrow(skin.text3),
                ),
              ),
              if (onTap != null)
                Icon(DesktopIcons.chevron, size: 12, color: skin.accent),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.sectionTitle(
              skin.text,
            ).copyWith(letterSpacing: -24 * 0.01),
          ),
          if (subtext.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtext,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.caption(
                onTap != null ? skin.accent : skin.text3,
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) {
      return content;
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// 样例 `FilmDetail` 的剧集分支与影片共用 `.fd-hero` 构图。
///
/// 这里沿用影视详情的圆角卡：双层 `.cin-shade`、左下文案、右下 2° 海报，
/// 只是徽章换成剧集自身的状态（类型 / 年份 / 季数 / 评分）。
class _SeriesHero extends StatefulWidget {
  const _SeriesHero({
    required this.series,
    required this.seasons,
    required this.favorite,
    required this.busy,
    required this.onBack,
    required this.onPlay,
    required this.onToggleFavorite,
    this.onOpenEpisodes,
    this.resumeProgress = 0,
    this.onFromStart,
  });

  final MovieSeries series;
  final int seasons;
  final bool favorite;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onOpenEpisodes;
  final double resumeProgress;
  final VoidCallback? onFromStart;

  @override
  State<_SeriesHero> createState() => _SeriesHeroState();
}

class _SeriesHeroState extends State<_SeriesHero> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final series = widget.series;
    final viewport = MediaQuery.sizeOf(context);
    final heroHeight = (viewport.height * 0.48).clamp(360.0, 500.0);
    final leftInset = (viewport.width * 0.034).clamp(28.0, 56.0);
    final rightInset = (viewport.width * 0.04).clamp(28.0, 72.0);
    final bottomInset = (viewport.height * 0.04).clamp(26.0, 44.0);
    final posterWidth = (viewport.width * 0.15).clamp(150.0, 214.0);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
          border: Border.all(color: skin.line2),
          boxShadow: skin.shadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DesktopMetrics.radiusHero),
          child: SizedBox(
            height: heroHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 1180;
                final copyMaxWidth =
                    narrow
                        ? 680.0
                        : math
                            .min(680.0, constraints.maxWidth - 300)
                            .clamp(280.0, 680.0)
                            .toDouble();
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: DesktopCover(
                        url: series.heroImageUrl,
                        fallbackIcon: DesktopIcons.film,
                        cacheKey: 'desktop-series-hero:${series.id}',
                      ),
                    ),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              Color(0x00040709),
                              Color(0x59040709),
                              Color(0xD9040709),
                            ],
                            stops: [0, 0.45, 1],
                          ),
                        ),
                      ),
                    ),
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00040709), Color(0xB3040709)],
                            stops: [0.55, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 22,
                      top: 22,
                      child: DesktopButton(
                        label: l10n.desktopNavMovies,
                        icon: DesktopIcons.left,
                        variant: DesktopButtonVariant.glass,
                        onPressed: widget.onBack,
                      ),
                    ),
                    Positioned(
                      left: leftInset,
                      right: narrow ? leftInset : rightInset + posterWidth + 24,
                      bottom: bottomInset,
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: copyMaxWidth),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  DesktopChip(
                                    _seriesTypeLabel(series.seriesType, l10n),
                                    solid: true,
                                  ),
                                  DesktopChip(series.year, tone: Colors.white),
                                  if (widget.onOpenEpisodes != null)
                                    MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: widget.onOpenEpisodes,
                                        child: DesktopChip(
                                          l10n.desktopSeriesSeasonCount(
                                            widget.seasons,
                                          ),
                                          tone: Colors.white,
                                        ),
                                      ),
                                    )
                                  else
                                    DesktopChip(
                                      l10n.desktopSeriesSeasonCount(
                                        widget.seasons,
                                      ),
                                      tone: Colors.white,
                                    ),
                                  if ((series.contentRating ?? '').isNotEmpty)
                                    DesktopChip(
                                      series.contentRating!,
                                      tone: Colors.white,
                                    ),
                                  if (series.rating != null)
                                    DesktopChip(
                                      '★ ${series.rating!.toStringAsFixed(1)}',
                                      tone: skin.warm,
                                    ),
                                  if (_seriesNotScraped(series))
                                    DesktopChip(
                                      l10n.desktopMoviesNotScraped,
                                      tone: skin.warn,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                series.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.displayXl(
                                  Colors.white,
                                  viewport.width,
                                ),
                              ),
                              if ((series.overview ?? '')
                                  .trim()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  series.overview!.trim(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: DesktopType.quote(
                                    Colors.white.withValues(alpha: 0.82),
                                  ).copyWith(
                                    fontSize: DesktopType.sizePanelTitle,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                [
                                  series.year,
                                  if (series.genres.isNotEmpty)
                                    series.genres.take(2).join(' · '),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: DesktopType.body(
                                  Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                              if (widget.resumeProgress > 0.02) ...[
                                const SizedBox(height: 14),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 360,
                                  ),
                                  child: DesktopProgress(
                                    fraction: widget.resumeProgress,
                                    large: true,
                                    darkStage: true,
                                    label:
                                        '${(widget.resumeProgress * 100).round()}%',
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  DesktopButton(
                                    label:
                                        widget.resumeProgress > 0.02
                                            ? l10n.videoHeroResume
                                            : l10n.videoPlay,
                                    icon: DesktopIcons.play,
                                    variant: DesktopButtonVariant.primary,
                                    large: true,
                                    busy: widget.busy,
                                    onPressed:
                                        widget.busy ? null : widget.onPlay,
                                  ),
                                  if (widget.resumeProgress > 0.02 &&
                                      widget.onFromStart != null)
                                    DesktopButton(
                                      label: l10n.desktopMoviesFromStart,
                                      variant: DesktopButtonVariant.glass,
                                      large: true,
                                      onPressed:
                                          widget.busy
                                              ? null
                                              : widget.onFromStart,
                                    ),
                                  DesktopButton.iconOnly(
                                    icon:
                                        widget.favorite
                                            ? DesktopIcons.heartFilled
                                            : DesktopIcons.heart,
                                    variant: DesktopButtonVariant.glass,
                                    large: true,
                                    active: widget.favorite,
                                    foregroundOverride:
                                        widget.favorite ? skin.liked : null,
                                    tooltip: l10n.videoFavorite,
                                    onPressed:
                                        widget.busy
                                            ? null
                                            : widget.onToggleFavorite,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!narrow)
                      Positioned(
                        right: rightInset,
                        bottom: bottomInset,
                        child: AnimatedContainer(
                          duration: DesktopMotion.imageFade,
                          curve: DesktopMotion.spring,
                          transformAlignment: Alignment.center,
                          transform:
                              _hovered
                                  ? Matrix4.translationValues(0, -4, 0)
                                  : Matrix4.rotationZ(2 * math.pi / 180),
                          child: SizedBox(
                            width: posterWidth,
                            child: AspectRatio(
                              aspectRatio: 2 / 3,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xBF000000),
                                      blurRadius: 60,
                                      offset: const Offset(0, 30),
                                      spreadRadius: -16,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      DesktopCover(
                                        url: series.posterImageUrl,
                                        fallbackIcon: DesktopIcons.film,
                                        cacheKey:
                                            'desktop-series-poster:${series.id}',
                                      ),
                                      if (series.rating != null)
                                        Align(
                                          alignment: Alignment.topLeft,
                                          child: Padding(
                                            padding: const EdgeInsets.all(8),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(
                                                  alpha: 0.52,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.18),
                                                ),
                                              ),
                                              child: Text(
                                                '★ ${series.rating!.toStringAsFixed(1)}',
                                                style: DesktopType.micro(
                                                  DesktopPalette.onStage,
                                                ).copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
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
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

bool _seriesNotScraped(MovieSeries series) {
  final status = series.metadataStatus.toUpperCase();
  return status.isEmpty || status == 'PENDING' || status == 'FAILED';
}

String _seriesTypeLabel(String rawType, AppLocalizations l10n) {
  return switch (rawType.trim().toUpperCase()) {
    'ANIME' => l10n.videoLibraryTypeAnime,
    'TV' || 'SERIES' => l10n.videoLibraryTypeTvSeries,
    'MOVIE' => l10n.videoLibraryTypeMovie,
    _ => rawType,
  };
}

String _seriesMetadataStatusLabel(String rawStatus, BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return switch (rawStatus.trim().toUpperCase()) {
    'MATCHED' => l10n.videoRedesignStatusMatched,
    'MANUAL' => l10n.videoMetadataStatusManual,
    'PENDING' => l10n.videoRedesignStatusPending,
    'FAILED' => l10n.videoMetadataStatusFailed,
    _ => rawStatus.isEmpty ? '—' : rawStatus,
  };
}

class _SeriesFactsCard extends StatelessWidget {
  const _SeriesFactsCard({
    required this.series,
    required this.seasons,
    this.onOpenEpisodes,
  });

  final MovieSeries series;
  final List<MovieSeason> seasons;
  final VoidCallback? onOpenEpisodes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final rows = <(String, String)>[
      (l10n.videoType, _seriesTypeLabel(series.seriesType, l10n)),
      (l10n.videoYear, series.firstAirDate?.year.toString() ?? '—'),
      (l10n.desktopSeriesSeasonCountLabel, '${seasons.length}'),
      if (series.contentRating?.isNotEmpty == true)
        (l10n.videoContentRating, series.contentRating!),
      (
        l10n.videoScrapeStatus,
        _seriesMetadataStatusLabel(series.metadataStatus, context),
      ),
    ];
    // 对齐原型 MovieDetail.tsx 与电影详情 `_SpecCard`：无外框、左对齐双列键值表。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.desktopBookDetails.toUpperCase(),
          style: DesktopType.eyebrow(
            tone.text3,
          ).copyWith(shadows: tone.textShadows),
        ),
        const SizedBox(height: 16),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 140,
                  child: Text(
                    row.$1,
                    style: DesktopType.dense(
                      tone.text3,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    row.$2,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: DesktopType.dense(
                      tone.text,
                    ).copyWith(shadows: tone.textShadows),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 卡片与详情共用同一剧集编辑器；卡片先补齐演员数据，不复制表单实现。
Future<void> showDesktopSeriesMetadataDialog(
  BuildContext context,
  WidgetRef ref,
  MovieSeries series,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final detail = await ref.read(movieSeriesDetailProvider(series.id).future);
    if (!context.mounted) return;
    if (!detail.writable) {
      showDesktopToast(
        context,
        l10n.errorForbidden,
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
      return;
    }
    await showDesktopDrawer<void>(
      context,
      width: 520,
      builder:
          (_) => _SeriesEditDialog(series: detail.series, cast: detail.cast),
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.desktopMoviesEditDetails, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}
