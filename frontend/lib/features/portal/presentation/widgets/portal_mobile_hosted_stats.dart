part of 'portal_mobile_shell.dart';

/// 四模块实时台账：数字与说明都来自 Portal 已订阅的同一组摘要 provider。
class _SpatialModuleStats extends ConsumerWidget {
  const _SpatialModuleStats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final movieAsync = ref.watch(portalMovieDashboardProvider);
    final musicAsync = ref.watch(portalMusicSnapshotProvider);
    final photoAsync = ref.watch(portalPhotoDashboardProvider);
    final readerAsync = ref.watch(portalReaderDashboardProvider);
    final readerStatsAsync = ref.watch(portalReaderStatsProvider);
    final movie = movieAsync.asData?.value;
    final music = musicAsync.asData?.value;
    final photos = photoAsync.asData?.value;
    final reader = readerAsync.asData?.value;
    final readingStats = readerStatsAsync.asData?.value;
    final watchingCount = movie?.continueWatching.length;
    final listeningHours = (music?.weekListeningSeconds ?? 0) / 3600;

    final entries = <_SpatialModuleStat>[
      _SpatialModuleStat(
        key: const ValueKey<String>('portal-home-stat-video'),
        icon: OmniIcons.film,
        label: l10n.desktopNavMovies,
        value: watchingCount,
        detail:
            watchingCount == null
                ? null
                : l10n.desktopHomeQuietMoviesDetail(watchingCount),
        route: '/library',
        section: PortalDashboardSection.video,
        loading: movieAsync.isLoading && movie == null,
        failed: movieAsync.hasError && movie == null,
      ),
      _SpatialModuleStat(
        key: const ValueKey<String>('portal-home-stat-music'),
        icon: OmniIcons.music,
        label: l10n.desktopNavMusic,
        value: music?.trackCount,
        unit: l10n.desktopHomeQuietUnitTracks,
        detail:
            music == null
                ? null
                : l10n.desktopHomeQuietMusicDetail(
                  listeningHours.toStringAsFixed(1),
                ),
        route: '/music',
        section: PortalDashboardSection.music,
        loading: musicAsync.isLoading && music == null,
        failed: musicAsync.hasError && music == null,
      ),
      _SpatialModuleStat(
        key: const ValueKey<String>('portal-home-stat-photos'),
        icon: OmniIcons.image,
        label: l10n.desktopNavPhotos,
        value: photos?.totalPhotos,
        unit: l10n.desktopHomeQuietUnitPhotos,
        detail:
            photos == null
                ? null
                : l10n.desktopHomeQuietPhotosDetail(photos.itemsAddedToday),
        route: '/photos',
        section: PortalDashboardSection.photos,
        loading: photoAsync.isLoading && photos == null,
        failed: photoAsync.hasError && photos == null,
      ),
      _SpatialModuleStat(
        key: const ValueKey<String>('portal-home-stat-reader'),
        icon: OmniIcons.book,
        label: l10n.desktopNavReader,
        value: reader?.overview.totalItems,
        unit: l10n.desktopHomeQuietUnitBooks,
        detail:
            readingStats == null
                ? null
                : l10n.desktopHomeQuietReaderDetail(readingStats.currentStreak),
        route: '/reader',
        section: PortalDashboardSection.reader,
        loading:
            (readerAsync.isLoading && reader == null) ||
            (readerStatsAsync.isLoading && readingStats == null),
        failed:
            (readerAsync.hasError && reader == null) ||
            (readerStatsAsync.hasError && readingStats == null),
      ),
    ];

    Widget row(int first, int second) {
      return Row(
        children: [
          Expanded(child: entries[first]),
          const SizedBox(width: 10),
          Expanded(child: entries[second]),
        ],
      );
    }

    return Column(children: [row(0, 1), const SizedBox(height: 10), row(2, 3)]);
  }
}

/// 托管首页保留的存储与阅读详情卡；窄屏堆叠，平板并排。
class _SpatialUtilityCards extends ConsumerWidget {
  const _SpatialUtilityCards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storage = ref.watch(portalStorageStatsProvider).asData?.value;
    final reader = ref.watch(portalReaderDashboardProvider).asData?.value;
    if (storage == null && reader == null) {
      return const SizedBox.shrink();
    }
    final cards = <Widget>[
      if (storage != null)
        _SpatialStorageCard(
          key: const ValueKey<String>('portal-home-storage'),
          stats: storage,
        ),
      if (reader != null)
        _SpatialReadingCard(
          key: const ValueKey<String>('portal-home-reading'),
          item: reader.continueReading.firstOrNull,
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return Column(
            children: [
              for (var index = 0; index < cards.length; index++) ...[
                if (index > 0) const SizedBox(height: 12),
                cards[index],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var index = 0; index < cards.length; index++) ...[
              if (index > 0) const SizedBox(width: 12),
              Expanded(child: cards[index]),
            ],
          ],
        );
      },
    );
  }
}

class _SpatialStorageCard extends StatelessWidget {
  const _SpatialStorageCard({required this.stats, super.key});

  final FileStorageStats stats;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final used = stats.usedBytes / (1024 * 1024 * 1024);
    final quota = stats.quotaBytes / (1024 * 1024 * 1024);
    final ratio = stats.isQuotaUnlimited ? 0.0 : stats.usageRatio;
    final detail =
        stats.isQuotaUnlimited
            ? l10n.portalStorageUnlimited(used.toStringAsFixed(1))
            : '${used.toStringAsFixed(1)} / ${quota.toStringAsFixed(1)} GiB · ${(ratio * 100).round()}%';
    return MobilePressable(
      onTap: () => context.go('/files'),
      child: Container(
        constraints: const BoxConstraints(minHeight: 116),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: env.surfaceRaised,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: env.line10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: env.surfaceTint,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.cloud_outlined,
                    size: 20,
                    color: env.accentInk,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.portalStorageTitle,
                    style: TextStyle(
                      color: env.ink,
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: env.inkFaint,
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 5,
                child: ColoredBox(
                  color: env.line15,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: ratio.clamp(0.0, 1.0),
                      child: ColoredBox(color: env.accent),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: env.inkMuted,
                fontSize: AppTypography.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpatialReadingCard extends StatelessWidget {
  const _SpatialReadingCard({required this.item, super.key});

  final ReaderItem? item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final env = context.env;
    final current = item;
    final progress = (current?.progressPercent ?? 0).clamp(0.0, 1.0);
    return MobilePressable(
      onTap: () => context.go('/reader'),
      child: Container(
        constraints: const BoxConstraints(minHeight: 116),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: env.surfaceRaised,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: env.line10),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 48,
                height: 64,
                child:
                    current == null
                        ? ColoredBox(
                          color: env.surfaceTint,
                          child: Icon(
                            Icons.menu_book_outlined,
                            color: env.accentInk,
                          ),
                        )
                        : AuthCoverImage(
                          itemId: current.id,
                          coverUrl: current.coverUrl,
                          width: 48,
                          height: 64,
                          fallback: Icon(
                            Icons.menu_book_outlined,
                            color: env.accentInk,
                          ),
                        ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.portalReading,
                    style: TextStyle(
                      color: env.inkMuted,
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    current?.title ?? l10n.portalNoReadingBook,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: env.ink,
                      fontSize: AppTypography.titleSmall,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (current != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 4,
                        child: ColoredBox(
                          color: env.line15,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress,
                              child: ColoredBox(color: env.accent),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${(progress * 100).round()}%',
                      style: TextStyle(
                        color: env.inkMuted,
                        fontSize: AppTypography.labelMicro,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: env.inkFaint),
          ],
        ),
      ),
    );
  }
}

class _SpatialModuleStat extends ConsumerWidget {
  const _SpatialModuleStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.route,
    required this.section,
    required this.loading,
    required this.failed,
    this.unit,
    super.key,
  });

  final OmniIconsData icon;
  final String label;
  final int? value;
  final String? unit;
  final String? detail;
  final String route;
  final PortalDashboardSection section;
  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final format = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );
    final shownDetail = detail ?? (failed ? l10n.coreRetry : null);
    return MobilePressable(
      semanticLabel: [
        label,
        if (value != null) format.format(value),
        if (shownDetail != null) shownDetail,
      ].join(' · '),
      onTap: () {
        if (failed) {
          unawaited(
            ref
                .read(portalDashboardActionsProvider)
                .retry(section, force: true),
          );
          return;
        }
        if (route == '/library' || route == '/reader') {
          context.go(route);
        } else {
          unawaited(context.push(route));
        }
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 116),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.env.surfaceRaised,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: context.env.line10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                OmniIcon(icon: icon, size: 18, color: context.env.accentInk),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.inkMuted,
                      fontSize: AppTypography.labelSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: Text(
                    value == null ? '—' : format.format(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.env.ink,
                      fontSize: AppTypography.headlineMedium,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (unit != null) ...[
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      unit!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.env.inkFaint,
                        fontSize: AppTypography.labelMicro,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (shownDetail != null) ...[
              const SizedBox(height: 5),
              Text(
                shownDetail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: failed ? context.env.accentInk : context.env.inkMuted,
                  fontSize: AppTypography.labelMicro,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
