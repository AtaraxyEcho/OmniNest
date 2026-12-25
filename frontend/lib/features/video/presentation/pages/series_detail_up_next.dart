part of 'series_detail_page.dart';

/// 剧集「接下来看」卡（原型 `SeriesDetail` 的 `.mx-up`）。
///
/// 原型取「第一个未看完的集」（跨季），封面 132×76 r13 + 播放钮 + 进度条 +
/// `UP NEXT` / `ALL CAUGHT UP` 眉标 + 标题 + 时长与进度；点按直接播放该集。
/// 全部看完时眉标换成 `ALL CAUGHT UP`，卡片仍可点（原型行为不变）。
class _SeriesUpNextCard extends ConsumerWidget {
  const _SeriesUpNextCard({required this.seriesId});

  final String seriesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final episodes =
        ref.watch(movieSeriesEpisodesProvider(seriesId)).asData?.value ??
        const <MovieVideoItem>[];
    final history =
        ref.watch(movieSeriesHistoryProvider(seriesId)).asData?.value ??
        const <MovieWatchHistory>[];
    if (episodes.isEmpty) {
      return const SizedBox.shrink();
    }
    final completed = <String, MovieWatchHistory>{
      for (final h in history) h.videoItemId: h,
    };
    // 原型按「季号 → 集号」顺序找第一个未看完的集。
    final ordered = [...episodes]..sort((a, b) {
      final bySeason = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
      return bySeason != 0
          ? bySeason
          : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
    });
    final next =
        ordered.where((ep) => completed[ep.id]?.completed != true).firstOrNull;
    final target = next ?? ordered.first;
    final progress = completed[target.id]?.progressPercent ?? 0;
    final label = _episodeLabel(target);
    final runtime = target.runtimeSeconds;
    final runtimeText =
        runtime == null || runtime <= 0 ? null : _formatRuntime(runtime);

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: env.surfaceGlass,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap:
              target.available
                  ? () => context.push(moviePlayRoute(target.id))
                  : null,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: env.line10),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 132,
                  height: 76,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MoviePosterImage(
                          imageUrl: target.backdropUrl ?? target.posterUrl,
                          cacheKey: 'series-up-next:${target.id}',
                          cacheWidth: 400,
                          cacheHeight: 240,
                          fallback: ColoredBox(
                            color: env.surfaceRaised,
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.film,
                                size: 20,
                                color: env.inkMuted,
                              ),
                            ),
                          ),
                        ),
                        // 原型 `.mx-scrim strong`：`linear-gradient(0deg, shade .94 0%,
                        // .55 42%, .08 78%, .28 100%)`。压在剧照上按 polarity-stable
                        // 取黑档（影像本身提供对比，两极性都不翻）。
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.94),
                                Colors.black.withValues(alpha: 0.55),
                                Colors.black.withValues(alpha: 0.08),
                                Colors.black.withValues(alpha: 0.28),
                              ],
                              stops: const [0, 0.42, 0.78, 1],
                            ),
                          ),
                        ),
                        Center(
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.play,
                                size: 15,
                                color: env.posterPlayFg,
                                filled: true,
                              ),
                            ),
                          ),
                        ),
                        if (progress > 0)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: SizedBox(
                              height: 3,
                              child: ColoredBox(
                                color: env.line10,
                                child: FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: (progress / 100).clamp(0.0, 1.0),
                                  child: ColoredBox(color: env.accent),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${next == null ? l10n.seriesAllCaughtUp : l10n.seriesUpNextEyebrow} · $label',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.labelMicro,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                          color: env.accentInk,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        target.episodeTitle ?? target.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.bodyMedium,
                          fontWeight: FontWeight.w600,
                          color: env.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (runtimeText != null) runtimeText,
                          if (next != null && progress > 0)
                            '${progress.round()}%',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.labelSmall,
                          color: env.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _episodeLabel(MovieVideoItem episode) {
    final season = episode.seasonNumber;
    final number = episode.episodeNumber;
    if (season == null && number == null) {
      return '';
    }
    return 'S${season ?? 1} E${number ?? 1}';
  }

  String _formatRuntime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours <= 0) {
      return '$minutes min';
    }
    return '${hours}h ${minutes}m';
  }
}
