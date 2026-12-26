part of 'series_detail_page.dart';

/// 剧集详情简介与演职员展示。
class _SeriesOverviewTab extends StatefulWidget {
  const _SeriesOverviewTab({
    required this.detail,
    this.includeCast = true,
    this.tabletEditorial = false,
  });

  final MovieSeriesDetail detail;
  final bool includeCast;
  final bool tabletEditorial;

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
    final editorial = widget.tabletEditorial;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (rawOverview.isNotEmpty) ...[
          Text(
            l10n.desktopMoviesStory.toUpperCase(),
            style: TextStyle(
              fontSize: AppTypography.labelSmall,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
              color: env.inkMuted,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            rawOverview,
            maxLines: editorial || _expanded ? null : 3,
            overflow:
                editorial || _expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
            style:
                editorial
                    ? TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize: AppTypography.titleLarge,
                      height: 1.66,
                      color: env.ink,
                    )
                    : TextStyle(
                      fontSize: AppTypography.bodyLarge,
                      height: 1.6,
                      color: env.ink.withValues(alpha: 0.86),
                    ),
          ),
          if (!editorial && rawOverview.length > 120) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 0),
                  minimumSize: const Size(0, 32),
                ),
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
        if (widget.includeCast &&
            rawOverview.isNotEmpty &&
            (detail.cast.isNotEmpty || detail.crew.isNotEmpty))
          SizedBox(height: editorial ? 32 : 24),
        if (widget.includeCast &&
            (detail.cast.isNotEmpty || detail.crew.isNotEmpty))
          _SeriesCastSection(detail: detail, tabletEditorial: editorial),
      ],
    );
  }
}

class _SeriesCastSection extends StatelessWidget {
  const _SeriesCastSection({
    required this.detail,
    this.tabletEditorial = false,
  });

  final MovieSeriesDetail detail;
  final bool tabletEditorial;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.desktopMoviesCastCrew.toUpperCase(),
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: env.inkMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.desktopMoviesCastVoices,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize:
                tabletEditorial
                    ? AppTypography.loginCompactTitle
                    : AppTypography.sectionHeadingLarge,
            color: env.ink,
          ),
        ),
        const SizedBox(height: 12),
        _SeriesCastGrid(
          cast: detail.cast,
          crew: detail.crew,
          tabletEditorial: tabletEditorial,
        ),
      ],
    );
  }
}

class _SeriesCastGrid extends StatelessWidget {
  const _SeriesCastGrid({
    required this.cast,
    required this.crew,
    this.tabletEditorial = false,
  });

  final List<MovieCastMember> cast;
  final List<MovieCrewMember> crew;
  final bool tabletEditorial;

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

    if (tabletEditorial) {
      return VideoDetailTabletCastGrid(entries: items);
    }

    // 样例 .mx-cast：60×60 圆形横滑轨，底文居中 2 行。
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = items[index];
          return SizedBox(
            width: 72,
            child: Column(
              children: [
                _SeriesPersonAvatar(
                  name: item.$1,
                  profileUrl: item.$3,
                  size: 60,
                ),
                const SizedBox(height: 6),
                Text(
                  item.$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    color: env.ink,
                  ),
                ),
                Text(
                  item.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppTypography.labelMicro,
                    color: env.inkMuted,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SeriesPersonAvatar extends StatelessWidget {
  const _SeriesPersonAvatar({
    required this.name,
    this.profileUrl,
    this.size = 60,
  });

  final String name;
  final String? profileUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    return Container(
      width: size,
      height: size,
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
                cacheWidth: 120,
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
          fontFamily: AppTypography.serifFamily,
          fontFamilyFallback: AppTypography.serifFamilyFallback,
          // ignore: font_size_whitelist
          fontSize: 20,
          fontWeight: FontWeight.w400,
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
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.desktopMoviesYouMayAlsoLike.toUpperCase(),
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: env.inkMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: TextStyle(
            fontFamily: AppTypography.serifFamily,
            fontFamilyFallback: AppTypography.serifFamilyFallback,
            fontSize: AppTypography.sectionHeadingLarge,
            color: env.ink,
          ),
        ),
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
