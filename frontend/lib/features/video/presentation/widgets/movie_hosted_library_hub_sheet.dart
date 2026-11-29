part of 'movie_shell.dart';

/// 托管影视页「片单与记录」底部入口面板。
class _HostedLibraryHubSheet extends StatelessWidget {
  const _HostedLibraryHubSheet({
    required this.counts,
    required this.canManage,
    required this.onSelect,
  });

  final Map<MovieSection, int> counts;
  final bool canManage;
  final ValueChanged<MovieSection> onSelect;

  static OmniIconsData _iconOf(MovieSection section) => switch (section) {
    MovieSection.favorites => OmniIcons.heart,
    MovieSection.watchlist => OmniIcons.bookmark,
    MovieSection.collections => OmniIcons.folder,
    MovieSection.history => OmniIcons.clock,
    _ => OmniIcons.settings,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final destinations = <(MovieSection, String, String)>[
      (
        MovieSection.favorites,
        l10n.videoSectionFavorites,
        '${counts[MovieSection.favorites] ?? 0}',
      ),
      (
        MovieSection.watchlist,
        l10n.desktopWatchlist,
        l10n.desktopMoviesWatchlist,
      ),
      (
        MovieSection.collections,
        l10n.videoSectionCollections,
        '${counts[MovieSection.collections] ?? 0}',
      ),
      (
        MovieSection.history,
        l10n.videoSectionHistory,
        '${counts[MovieSection.history] ?? 0}',
      ),
      if (canManage)
        (
          MovieSection.management,
          l10n.videoSectionMovieAdmin,
          l10n.videoRedesignSubAdmin,
        ),
    ];
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: ColoredBox(
            color: env.sheetSolid,
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: env.line15,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.moduleMoviesTitle.toUpperCase(),
                      style: TextStyle(
                        fontSize: AppTypography.labelMicro,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                        color: env.groupLabelInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.videoCollectionsSubtitle,
                      style: TextStyle(
                        fontFamily: AppTypography.serifFamily,
                        fontFamilyFallback: AppTypography.serifFamilyFallback,
                        fontSize: AppTypography.titleLarge,
                        color: env.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final (target, title, detail) in destinations)
                      MobileFeatureListRow(
                        icon: _iconOf(target),
                        title: title,
                        detail: detail,
                        onTap: () => onSelect(target),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
