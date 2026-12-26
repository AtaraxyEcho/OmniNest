part of 'movie_detail_page.dart';

class _OverviewTab extends StatefulWidget {
  const _OverviewTab({
    required this.item,
    this.factsStrip,
    this.tabletEditorial = false,
  });

  final MovieVideoItem item;
  final Widget? factsStrip;
  final bool tabletEditorial;

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final overview = (item.overview ?? '').trim();
    final editorial = widget.tabletEditorial;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (overview.isNotEmpty) ...[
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
            overview,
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
          if (!editorial && overview.length > 120) ...[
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
        if (widget.factsStrip != null) ...[
          if (overview.isNotEmpty) const SizedBox(height: 20),
          widget.factsStrip!,
        ],
        if ((overview.isNotEmpty || widget.factsStrip != null) &&
            (item.castMembers.isNotEmpty || item.crewMembers.isNotEmpty))
          SizedBox(height: editorial ? 32 : 24),
        if (item.castMembers.isNotEmpty || item.crewMembers.isNotEmpty) ...[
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
              fontSize: AppTypography.loginCompactTitle,
              color: env.ink,
            ),
          ),
          const SizedBox(height: 14),
          _CastAndCrewGrid(item: item, tabletEditorial: editorial),
        ],
      ],
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.vector,
    this.busy = false,
  }) : assert(icon != null || vector != null);

  final IconData? icon;
  final OmniIconsData? vector;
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
              if (busy)
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 15,
                  color: env.accentInk,
                )
              else if (vector != null)
                OmniIcon(icon: vector!, size: 15, color: env.accentInk)
              else
                Icon(icon!, size: 15, color: env.accentInk),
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

class _CastAndCrewGrid extends StatelessWidget {
  const _CastAndCrewGrid({required this.item, this.tabletEditorial = false});

  final MovieVideoItem item;
  final bool tabletEditorial;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final director =
        item.crewMembers
            .where(
              (member) => '${member.job} ${member.department}'
                  .toLowerCase()
                  .contains('director'),
            )
            .firstOrNull;
    final writer =
        item.crewMembers.where((member) {
          final text = '${member.job} ${member.department}'.toLowerCase();
          return text.contains('writer') || text.contains('screenplay');
        }).firstOrNull;

    final entries = <(String, String, String?)>[
      for (var i = 0; i < item.castMembers.length && i < 8; i++)
        (
          item.castMembers[i].name,
          item.castMembers[i].character?.trim().isNotEmpty == true
              ? item.castMembers[i].character!.trim()
              : (i == 0
                  ? l10n.desktopMoviesLead
                  : l10n.desktopMoviesCastMember),
          item.castMembers[i].profilePath,
        ),
      if (director != null && director.name.trim().isNotEmpty)
        (director.name, l10n.desktopMoviesDirector, director.profilePath),
      if (writer != null && writer.name.trim().isNotEmpty)
        (writer.name, l10n.desktopMoviesWriter, writer.profilePath),
    ];

    if (entries.isEmpty) {
      return Text(
        l10n.desktopMoviesNoCastCrew,
        style: TextStyle(
          fontSize: AppTypography.bodyMedium,
          color: env.inkMuted,
        ),
      );
    }

    if (tabletEditorial) {
      return VideoDetailTabletCastGrid(entries: entries);
    }

    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final entry = entries[index];
          return SizedBox(
            width: 72,
            child: Column(
              children: [
                _CastAvatar(name: entry.$1, profileUrl: entry.$3, size: 60),
                const SizedBox(height: 6),
                Text(
                  entry.$1,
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
                  entry.$2,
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

/// 影片详情加载态静态结构化骨架屏（无转圈指示器）。
class _MovieDetailSkeleton extends StatelessWidget {
  const _MovieDetailSkeleton({required this.onBack});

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
                              _box(env, width: 96, height: 18, radius: 8),
                              const SizedBox(height: 10),
                              _box(env, height: 26, radius: 10),
                              const SizedBox(height: 8),
                              _box(env, width: 160, height: 16, radius: 8),
                              const SizedBox(height: 12),
                              _box(env, width: 120, height: 16, radius: 8),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _box(env, height: 48, radius: 14),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _box(env, height: 44, radius: 13)),
                        const SizedBox(width: 10),
                        Expanded(child: _box(env, height: 44, radius: 13)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _box(env, height: 72, radius: 18),
                    const SizedBox(height: 18),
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
