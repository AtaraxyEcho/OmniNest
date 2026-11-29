part of 'series_detail_page.dart';

/// 剧集概览页签：可折叠简介（含行内编辑）、分季快跳条、管理快捷动作、演职员、资料卡与相似系列推荐。
class _SeriesOverviewTab extends StatefulWidget {
  const _SeriesOverviewTab({
    required this.detail,
    required this.editMode,
    required this.scraped,
    required this.overviewController,
    required this.probing,
    required this.exporting,
    required this.onSelectSeason,
    required this.onEditDetails,
    required this.onMatch,
    required this.onReprobe,
    required this.onExportNfo,
  });

  final MovieSeriesDetail detail;
  final bool editMode;
  final bool scraped;
  final TextEditingController overviewController;
  final bool probing;
  final bool exporting;
  final ValueChanged<int> onSelectSeason;
  final VoidCallback onEditDetails;
  final VoidCallback onMatch;
  final VoidCallback onReprobe;
  final VoidCallback onExportNfo;

  @override
  State<_SeriesOverviewTab> createState() => _SeriesOverviewTabState();
}

class _SeriesOverviewTabState extends State<_SeriesOverviewTab> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final detail = widget.detail;
    final series = detail.series;
    final rawOverview = (series.overview ?? '').trim();
    final synopsis =
        rawOverview.isNotEmpty
            ? rawOverview
            : (widget.scraped
                ? l10n.desktopMoviesNoOverview
                : l10n.desktopMoviesNoMetadataHint);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MobileEnvSectionHeader(title: l10n.videoOverviewLabel),
        const SizedBox(height: 10),
        if (widget.editMode)
          TextField(
            controller: widget.overviewController,
            minLines: 2,
            maxLines: 5,
            cursorColor: env.accentInk,
            style: TextStyle(
              fontSize: AppTypography.bodyLarge,
              height: 1.6,
              color: env.ink,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: env.surfaceRaised,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: env.accentInk),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: env.accentInk),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final style = TextStyle(
                fontSize: AppTypography.bodyLarge,
                height: 1.6,
                color: env.inkMuted,
              );
              final painter = TextPainter(
                text: TextSpan(text: synopsis, style: style),
                maxLines: 4,
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              )..layout(maxWidth: constraints.maxWidth);
              final canExpand = widget.scraped && painter.didExceedMaxLines;
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: env.surfaceGlass,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: env.line10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      synopsis,
                      maxLines: _expanded ? null : 4,
                      overflow:
                          _expanded
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                      style: style,
                    ),
                    if (canExpand) ...[
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            _expanded
                                ? l10n.desktopMoviesShowLess
                                : l10n.desktopMoviesReadMore,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w600,
                              color: env.accentInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        if (detail.seasons.isNotEmpty) ...[
          const SizedBox(height: 20),
          MobileEnvSectionHeader(title: l10n.desktopSeriesSeasonCountLabel),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final season in detail.seasons)
                Material(
                  color: env.surfaceGlass,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    onTap: () => widget.onSelectSeason(season.seasonNumber),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: env.line10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            seriesSeasonDisplayLabel(l10n, season),
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w600,
                              color: env.ink,
                            ),
                          ),
                          if (season.episodeCount != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              '${season.episodeCount}',
                              style: TextStyle(
                                fontFamily: AppTypography.monoFamily,
                                fontFamilyFallback:
                                    AppTypography.monoFamilyFallback,
                                fontSize: AppTypography.labelSmall,
                                color: env.accentInk,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (detail.writable) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SeriesActionChip(
                icon: Icons.edit_outlined,
                label: l10n.desktopMoviesEditDetails,
                onTap: widget.onEditDetails,
              ),
              _SeriesActionChip(
                icon: Icons.auto_awesome_outlined,
                label:
                    widget.scraped
                        ? l10n.desktopMoviesRematchMetadata
                        : l10n.desktopMoviesMatchMetadata,
                onTap: widget.onMatch,
              ),
              _SeriesActionChip(
                icon: Icons.refresh_rounded,
                label: l10n.desktopMoviesReprobe,
                busy: widget.probing,
                onTap: widget.probing ? null : widget.onReprobe,
              ),
              _SeriesActionChip(
                icon: Icons.download_outlined,
                label: l10n.desktopMoviesExportNfo,
                busy: widget.exporting,
                onTap: widget.exporting ? null : widget.onExportNfo,
              ),
            ],
          ),
        ],
        if (detail.cast.isNotEmpty || detail.crew.isNotEmpty) ...[
          const SizedBox(height: 22),
          MobileEnvSectionHeader(title: l10n.desktopMoviesCastCrew),
          const SizedBox(height: 10),
          _SeriesCastGrid(cast: detail.cast, crew: detail.crew),
        ],
        const SizedBox(height: 22),
        MobileEnvSectionHeader(title: l10n.desktopBookDetails),
        const SizedBox(height: 10),
        _SeriesFactsCard(detail: detail),
      ],
    );
  }
}

class _SeriesActionChip extends StatelessWidget {
  const _SeriesActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Material(
      color: env.surfaceGlass,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: env.line10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                busy ? Icons.hourglass_top_rounded : icon,
                size: 15,
                color: env.accentInk,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                  color: env.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeriesCastGrid extends StatelessWidget {
  const _SeriesCastGrid({required this.cast, required this.crew});

  final List<MovieCastMember> cast;
  final List<MovieCrewMember> crew;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final items = <(String, String, String?)>[
      for (final member in cast.take(10))
        (member.name, member.character ?? l10n.videoCast, member.profilePath),
      for (final person in crew.take(6))
        (person.name, person.job ?? l10n.videoCrew, person.profilePath),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        const gap = 10.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              Container(
                width: width,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: env.surfaceGlass,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: env.line10),
                ),
                child: Row(
                  children: [
                    _SeriesPersonAvatar(name: item.$1, profileUrl: item.$3),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w600,
                              color: env.ink,
                            ),
                          ),
                          Text(
                            item.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              color: env.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SeriesFactsCard extends StatelessWidget {
  const _SeriesFactsCard({required this.detail});

  final MovieSeriesDetail detail;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final s = detail.series;
    final totalEpisodes = detail.seasons.fold<int>(
      0,
      (sum, season) => sum + (season.episodeCount ?? 0),
    );
    final rows = <(String, String)>[
      (l10n.videoYear, s.firstAirDate?.year.toString() ?? s.year),
      (l10n.desktopSeriesSeasonCountLabel, '${detail.seasons.length}'),
      if (totalEpisodes > 0)
        (
          l10n.desktopSeriesEpisodes,
          l10n.desktopSeriesEpisodesCount(totalEpisodes),
        ),
      if (s.genres.isNotEmpty) (l10n.videoGenre, s.genres.join(' · ')),
      if ((s.contentRating ?? '').trim().isNotEmpty)
        (l10n.videoMetadataStatus, s.contentRating!.trim()),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: env.surfaceGlass,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: env.line10),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 16, color: env.line07),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    rows[i].$1,
                    style: TextStyle(
                      fontSize: AppTypography.bodySmall,
                      color: env.inkMuted,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    rows[i].$2,
                    textAlign: TextAlign.end,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTypography.bodyMedium,
                      fontWeight: FontWeight.w500,
                      color: env.ink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SeriesPersonAvatar extends StatelessWidget {
  const _SeriesPersonAvatar({required this.name, this.profileUrl});

  final String name;
  final String? profileUrl;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      width: 40,
      height: 40,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: env.surfaceRaised,
        border: Border.all(color: env.line10),
      ),
      child:
          profileUrl != null && profileUrl!.isNotEmpty
              ? MoviePosterImage(
                imageUrl: profileUrl,
                cacheKey: 'series-person-$name',
                cacheWidth: 96,
                fallback: _SeriesPersonInitials(name: name),
              )
              : _SeriesPersonInitials(name: name),
    );
  }
}

class _SeriesPersonInitials extends StatelessWidget {
  const _SeriesPersonInitials({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final initial = name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return Center(
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: AppTypography.monoFamily,
          fontFamilyFallback: AppTypography.monoFamilyFallback,
          fontSize: AppTypography.bodyLarge,
          fontWeight: FontWeight.w600,
          color: env.accentInk,
        ),
      ),
    );
  }
}

class _RelatedSeriesRail extends StatelessWidget {
  const _RelatedSeriesRail({required this.title, required this.items});

  final String title;
  final List<MovieSeries> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MobileEnvSectionHeader(title: title),
        const SizedBox(height: 12),
        SampleRail(
          children: [
            for (final candidate in items)
              SamplePosterCard(
                imageUrl: candidate.posterImageUrl,
                title: candidate.title,
                subtitle: [
                  candidate.year,
                  if (candidate.genres.isNotEmpty) candidate.genres.first,
                ].join(' · '),
                onTap: () => context.push(movieSeriesDetailRoute(candidate.id)),
              ),
          ],
        ),
      ],
    );
  }
}
