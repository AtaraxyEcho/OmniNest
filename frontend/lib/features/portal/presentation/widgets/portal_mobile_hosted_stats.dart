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
    final totalMovieTitles =
        movie == null ? null : movie.stats.movieCount + movie.stats.seriesCount;
    final listeningHours = (music?.weekListeningSeconds ?? 0) / 3600;

    final entries = <_SpatialModuleStat>[
      _SpatialModuleStat(
        key: const ValueKey<String>('portal-home-stat-video'),
        icon: OmniIcons.film,
        label: l10n.desktopNavMovies,
        value: totalMovieTitles,
        unit: l10n.desktopHomeQuietUnitTitles,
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
    final hasActiveTrack = ref.watch(
      portalMusicSnapshotProvider.select(
        (value) => value.asData?.value.activeTrack != null,
      ),
    );
    final focusedReaderId = _focusedReaderItemId(
      hasActiveTrack: hasActiveTrack,
      continueReading: reader?.continueReading ?? const <ReaderItem>[],
    );
    final recentReaderId =
        _pickDistinctReaderItem(
          continueReading: reader?.continueReading ?? const <ReaderItem>[],
          recentItems: reader?.recentItems ?? const <ReaderItem>[],
          excludedIds: {if (focusedReaderId != null) focusedReaderId},
        )?.id;
    final utilityReadingItem = _pickDistinctReaderItem(
      continueReading: reader?.continueReading ?? const <ReaderItem>[],
      recentItems: reader?.recentItems ?? const <ReaderItem>[],
      excludedIds: {
        if (focusedReaderId != null) focusedReaderId,
        if (recentReaderId != null) recentReaderId,
      },
    );
    final hasAnyReaderBook =
        reader != null &&
        (reader.continueReading.isNotEmpty || reader.recentItems.isNotEmpty);
    final showReadingCard =
        reader != null && (utilityReadingItem != null || !hasAnyReaderBook);
    if (storage == null && !showReadingCard) {
      return const SizedBox.shrink();
    }
    final cards = <Widget>[
      if (storage != null)
        _SpatialStorageCard(
          key: const ValueKey<String>('portal-home-storage'),
          stats: storage,
        ),
      if (showReadingCard)
        _SpatialReadingCard(
          key: const ValueKey<String>('portal-home-reading'),
          item: utilityReadingItem,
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
                  child: OmniIcon(
                    icon: OmniIcons.cloud,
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
                OmniIcon(
                  icon: OmniIcons.chevron,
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
      onTap:
          current == null
              ? () => context.go('/reader')
              : () => unawaited(context.push('/reader/items/${current.id}')),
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
                          child: Center(
                            child: OmniIcon(
                              icon: OmniIcons.book,
                              size: 20,
                              color: env.accentInk,
                            ),
                          ),
                        )
                        : AuthCoverImage(
                          itemId: current.id,
                          coverUrl: current.coverUrl,
                          width: 48,
                          height: 64,
                          fallback: Center(
                            child: OmniIcon(
                              icon: OmniIcons.book,
                              size: 20,
                              color: env.accentInk,
                            ),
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
            OmniIcon(icon: OmniIcons.chevron, size: 18, color: env.inkFaint),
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
            if (loading) ...[
              const MobileSkeletonBlock(width: 56, height: 28),
              const SizedBox(height: 8),
              const MobileSkeletonBlock(width: 88, height: 12),
            ] else ...[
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
                    color:
                        failed ? context.env.accentInk : context.env.inkMuted,
                    fontSize: AppTypography.labelMicro,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// 天气胶囊（原型 weather-line）：常驻轻玻璃态（移除 sigma: 0 空滤镜），
/// 悬停时略微提亮描边与底色；几何取原型（min-height 42 / radius 21）。
class _WeatherLinePill extends StatefulWidget {
  const _WeatherLinePill({
    required this.child,
    required this.onTap,
    required this.semanticLabel,
    super.key,
  });

  final Widget child;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  State<_WeatherLinePill> createState() => _WeatherLinePillState();
}

class _WeatherLinePillState extends State<_WeatherLinePill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: MobilePressable(
        semanticLabel: widget.semanticLabel,
        onTap: widget.onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: AnimatedContainer(
              duration: MotionToken.reduced(context, MotionToken.fast),
              curve: MotionToken.curve,
              // 样例 `.weather-line` 是块级 flex：胶囊铺满舞台宽度，内容组
              // 靠 justify-content:center 聚到中间，所以底色与点击区都是整条。
              width: double.infinity,
              alignment: Alignment.center,
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _hovered ? context.env.surfaceGlass : context.env.line07,
                borderRadius: BorderRadius.circular(21),
                border: Border.all(
                  color: _hovered ? context.env.line15 : context.env.line09,
                ),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
