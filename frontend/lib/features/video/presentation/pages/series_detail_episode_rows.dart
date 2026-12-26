part of 'series_detail_page.dart';

/// 原型 `.mx-eps` / `.mx-ep`：无卡片的裸行 + 底部发丝线，右侧带已看勾选。
class _SeriesEpisodeList extends StatelessWidget {
  const _SeriesEpisodeList({
    required this.episodes,
    required this.page,
    required this.pageSize,
    required this.historyByItem,
    required this.anchorId,
    required this.anchorRowKey,
    required this.posterUrl,
    required this.seriesId,
    required this.onToggleWatched,
  });

  final List<MovieVideoItem> episodes;
  final int page;
  final int pageSize;
  final Map<String, MovieWatchHistory> historyByItem;
  final String? anchorId;
  final GlobalKey anchorRowKey;
  final String? posterUrl;
  final String seriesId;
  final Future<void> Function(MovieVideoItem episode, bool watched)
  onToggleWatched;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final start = page * pageSize;
    final end =
        (start + pageSize) < episodes.length
            ? start + pageSize
            : episodes.length;
    final size = MediaQuery.sizeOf(context);
    // 仅宽屏平板（短边 >= 700 且宽 > 900）启用双列剧集，避免 768dp 竖屏与手机横屏每列文字过度挤压。
    final isTablet =
        ResponsiveBreakpoints.isTabletViewport(size) && size.width > 900;
    final visible = [for (var index = start; index < end; index++) index];
    Widget buildRow(int index) => _SeriesEpisodeRow(
      key: episodes[index].id == anchorId ? anchorRowKey : null,
      episode: episodes[index],
      index: index,
      history: historyByItem[episodes[index].id],
      posterUrl: posterUrl,
      seriesId: seriesId,
      onToggleWatched: onToggleWatched,
      dividerColor: env.line07,
    );
    return Padding(
      // 原型 `.mx-eps { margin-top: 12px }`；平板按 `tablet.css:103` 采用双列分栏避免行跨屏拉长。
      padding: const EdgeInsets.only(top: 12),
      child:
          isTablet
              ? Column(
                children: [
                  for (var i = 0; i < visible.length; i += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: buildRow(visible[i])),
                        const SizedBox(width: 28),
                        Expanded(
                          child:
                              i + 1 < visible.length
                                  ? buildRow(visible[i + 1])
                                  : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                ],
              )
              : Column(
                children: [for (final index in visible) buildRow(index)],
              ),
    );
  }
}

class _SeriesEpisodeRow extends ConsumerWidget {
  const _SeriesEpisodeRow({
    required this.episode,
    required this.index,
    required this.history,
    required this.posterUrl,
    required this.seriesId,
    required this.onToggleWatched,
    required this.dividerColor,
    super.key,
  });

  final MovieVideoItem episode;
  final int index;
  final MovieWatchHistory? history;
  final String? posterUrl;
  final String seriesId;
  final Future<void> Function(MovieVideoItem episode, bool watched)
  onToggleWatched;
  final Color dividerColor;

  String? _unavailableLabel(AppLocalizations l10n) {
    return switch (episodeUnavailableReason(episode.availabilityStatus)) {
      EpisodeUnavailableReason.none => null,
      EpisodeUnavailableReason.fileMissing => l10n.videoEpisodeFileMissing,
      EpisodeUnavailableReason.fileChanged => l10n.videoEpisodeFileChanged,
      EpisodeUnavailableReason.sourceUnavailable =>
        l10n.videoEpisodeSourceUnavailable,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final watched = history?.completed == true;
    final progress = history?.progressPercent ?? 0;
    final available = episode.available;
    final unavailableLabel = _unavailableLabel(l10n);
    final canManageLibrary =
        ref.watch(userCapabilitiesProvider).canManageMediaLibrary &&
        ref.watch(canAccessAdminConsoleProvider);
    final runtime = episode.runtimeSeconds;
    final runtimeText =
        runtime == null || runtime <= 0 ? null : _formatRuntime(runtime);
    final roundedProgress = progress.round();
    // 原型 `em`：`{runtime}` + 已看 / 进度百分比（未满 1% 时不展示 0% 噪点）。
    final metaText = <String>[
      if (runtimeText != null) runtimeText,
      if (watched)
        l10n.seriesEpisodeWatched
      else if (roundedProgress > 0)
        '$roundedProgress%',
    ].join(' · ');
    // 原型 `.mx-ep.seen` 把标题与简介压到 55%。
    final copyAlpha = watched ? 0.55 : 1.0;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: dividerColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                hoverColor: env.surfaceTint,
                highlightColor: env.surfaceTint,
                splashColor: env.surfaceTint,
                onTap:
                    available
                        ? () => context.push(moviePlayRoute(episode.id))
                        : null,
                child: Padding(
                  // 原型 `.mx-ep-main { padding: 11px 0; gap: 12px }`。
                  padding: const EdgeInsets.symmetric(
                    vertical: 11,
                    horizontal: 6,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 104,
                        height: 62,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // 原型缩略图用剧集封面（`film.src`），不是分集剧照；限解码尺寸防 4K 全图解码。
                              MoviePosterImage(
                                imageUrl: posterUrl,
                                cacheKey: 'movie-series-episode:$seriesId',
                                cacheWidth: 320,
                                cacheHeight: 200,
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
                              // 原型 `.mx-scrim`：顶部 .06 → 38% 透明 → 底部 .55。
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.06),
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.55),
                                    ],
                                    stops: const [0, 0.38, 1],
                                  ),
                                ),
                              ),
                              // 原型 `.mx-num`：左下 18px 衬线白字集号。
                              Positioned(
                                left: 8,
                                bottom: 6,
                                child: Text(
                                  '${episode.episodeNumber ?? (index + 1)}',
                                  style: TextStyle(
                                    fontFamily: AppTypography.serifFamily,
                                    fontFamilyFallback:
                                        AppTypography.serifFamilyFallback,
                                    // ignore: font_size_whitelist
                                    fontSize: 18,
                                    height: 1.0,
                                    // polarity-stable：压在封面渐变暗角上
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              // 原型：只有「有进度且未看完」才画进度条。
                              if (progress > 0 && !watched)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: SizedBox(
                                    height: 3,
                                    child: ColoredBox(
                                      // polarity-stable：压在封面上的进度槽
                                      color: Colors.white.withValues(
                                        alpha: 0.26,
                                      ),
                                      child: FractionallySizedBox(
                                        alignment: Alignment.centerLeft,
                                        widthFactor: (progress / 100).clamp(
                                          0.0,
                                          1.0,
                                        ),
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
                          children: [
                            Text(
                              episode.cleanEpisodeTitle ?? episode.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTypography.bodyMedium,
                                color: env.ink.withValues(alpha: copyAlpha),
                              ),
                            ),
                            if (unavailableLabel != null) ...[
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 8,
                                children: [
                                  Text(
                                    unavailableLabel,
                                    style: TextStyle(
                                      fontSize: AppTypography.labelSmall,
                                      color: env.statusDanger,
                                    ),
                                  ),
                                  if (canManageLibrary)
                                    InkWell(
                                      onTap: () => context.go('/admin/storage'),
                                      child: Text(
                                        l10n.videoEpisodeCheckLibrarySource,
                                        style: TextStyle(
                                          fontSize: AppTypography.labelSmall,
                                          color: env.accentInk,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ] else if (episode.overview != null &&
                                episode.overview!.trim().isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                episode.overview!.trim(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  color: env.inkMuted.withValues(
                                    alpha: copyAlpha,
                                  ),
                                ),
                              ),
                            ],
                            if (metaText.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                metaText,
                                style: TextStyle(
                                  fontSize: AppTypography.labelSmall,
                                  color: env.accentInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 原型 `.mx-ep-check`：34×34 圆钮，选中时酸绿实底 + 深字对勾。
          Semantics(
            button: true,
            toggled: watched,
            label:
                watched ? l10n.seriesMarkAsUnwatched : l10n.seriesMarkAsWatched,
            child: Material(
              color: watched ? env.accent : Colors.transparent,
              shape: CircleBorder(
                side: BorderSide(
                  color: watched ? env.accent : env.ink.withValues(alpha: 0.16),
                ),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => unawaited(onToggleWatched(episode, !watched)),
                child: SizedBox.square(
                  dimension: 34,
                  child: Center(
                    child: OmniIcon(
                      icon: OmniIcons.check,
                      size: 16,
                      color: watched ? env.onAccent : env.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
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

/// 原型 `.mx-epgrid`：网格态只显示集号，已看淡化、下一集高亮。
class _SeriesEpisodeGrid extends StatelessWidget {
  const _SeriesEpisodeGrid({
    required this.episodes,
    required this.historyByItem,
    required this.nextUpId,
  });

  final List<MovieVideoItem> episodes;
  final Map<String, MovieWatchHistory> historyByItem;
  final String? nextUpId;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    return Padding(
      // 原型 `.mx-epgrid { margin-top: 14px }`。
      padding: const EdgeInsets.only(top: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 原型 `repeat(auto-fill, minmax(50px, 1fr))`：按 50dp 最小列宽求列数。
          final columns = ((constraints.maxWidth + 8) / (50 + 8)).floor().clamp(
            1,
            episodes.length,
          );
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < episodes.length; index++)
                SizedBox(
                  width: (constraints.maxWidth - 8 * (columns - 1)) / columns,
                  height: 44,
                  child: _gridCell(context, env, l10n, episodes[index], index),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _gridCell(
    BuildContext context,
    MobileEnvPalette env,
    AppLocalizations l10n,
    MovieVideoItem episode,
    int index,
  ) {
    final watched = historyByItem[episode.id]?.completed == true;
    final now = nextUpId != null && episode.id == nextUpId;
    final available = episode.available;
    return Semantics(
      button: true,
      // 原型 `aria-label={`${tr("Episode")} ${i + 1}`}`，中文终值是「第几集」。
      label: '${l10n.seriesEpisodeAriaLabel} ${index + 1}',
      child: Material(
        color:
            now
                ? env.accent
                : watched
                ? env.ink.withValues(alpha: 0.06)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap:
              available ? () => context.push(moviePlayRoute(episode.id)) : null,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    now
                        ? env.accent
                        : watched
                        ? Colors.transparent
                        : env.ink.withValues(alpha: 0.14),
              ),
            ),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: AppTypography.bodyMedium,
                fontWeight: now ? FontWeight.w700 : FontWeight.w400,
                color: now ? env.onAccent : (watched ? env.inkMuted : env.ink),
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
