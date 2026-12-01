part of 'movie_center_page.dart';

/// 样例海报卡副题（年份 · 时长 · ★评分）。
String _movieCardSubtitle(MovieVideoItem item) {
  final runtimeMinutes =
      item.runtimeSeconds == null ? null : item.runtimeSeconds! ~/ 60;
  final parts = <String>[
    item.year,
    if (runtimeMinutes != null && runtimeMinutes > 0) '$runtimeMinutes min',
    if (item.rating != null && item.rating! > 0)
      '★ ${item.rating!.toStringAsFixed(1)}',
  ];
  return parts.join(' · ');
}

/// film-row 尾部更多钮：弹出轻量 Quick Look 底部操作卡（播放/查看详情/收藏/想看）。
class _FilmMoreButton extends ConsumerWidget {
  const _FilmMoreButton({required this.item});

  final MovieVideoItem item;

  Future<void> _openQuickLook(BuildContext hostContext, WidgetRef ref) async {
    final ambience = MobileSheetAmbience.capture(hostContext);
    await showModalBottomSheet<void>(
      context: hostContext,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      barrierColor: hostContext.env.modalScrim,
      builder:
          (sheetContext) => ambience.wrap(
            MobileSheetSemantics(
              child: _FilmQuickLookSheet(item: item, hostContext: hostContext),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      tooltip: AppLocalizations.of(context).videoMore,
      onPressed: () => unawaited(_openQuickLook(context, ref)),
      icon: Icon(
        Icons.more_horiz_rounded,
        size: 18,
        color: context.env.inkFaint,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _FilmQuickLookSheet extends ConsumerStatefulWidget {
  const _FilmQuickLookSheet({required this.item, required this.hostContext});

  final MovieVideoItem item;
  final BuildContext hostContext;

  @override
  ConsumerState<_FilmQuickLookSheet> createState() =>
      _FilmQuickLookSheetState();
}

class _FilmQuickLookSheetState extends ConsumerState<_FilmQuickLookSheet> {
  bool _busy = false;

  Future<void> _toggleFavorite(bool current) async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .toggleFavorite(widget.item, favorite: !current);
      if (!mounted) {
        return;
      }
      ref.invalidate(videoFavoriteStatusProvider(widget.item.id));
      Navigator.of(context).pop();
      if (widget.hostContext.mounted) {
        showMovieFeedback(
          widget.hostContext,
          current ? l10n.favoriteRemoved : l10n.favoriteAdded,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoFavorite, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _toggleWatchlist() async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final added = await ref
          .read(movieWatchlistProvider.notifier)
          .toggle(widget.item);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      if (added != null && widget.hostContext.mounted) {
        showMovieFeedback(
          widget.hostContext,
          added
              ? l10n.desktopMoviesAddedWatchlist
              : l10n.desktopMoviesRemovedWatchlist,
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.desktopMoviesWatchlist, error),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final canWriteActivity =
        ref.watch(userCapabilitiesProvider).canManageOwnActivity;
    final centerState = ref.watch(movieCenterControllerProvider).asData?.value;
    final favorited =
        centerState?.favoriteItems.any((entry) => entry.id == item.id) ?? false;
    final watchlisted = ref
        .watch(movieWatchlistProvider)
        .any((entry) => entry.id == item.id);
    final subtitle = _movieCardSubtitle(item);

    return Container(
      decoration: BoxDecoration(
        color: env.sheetSolid,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: env.line13)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: env.line25,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 44,
                        height: 62,
                        child: MoviePosterImage(
                          imageUrl: item.posterUrl,
                          cacheKey: 'movie-poster:${item.id}',
                          cacheWidth: 132,
                          fallback: ColoredBox(
                            color: env.surfaceRaised,
                            child: Icon(
                              Icons.movie_outlined,
                              size: 20,
                              color: env.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTypography.titleMedium,
                              fontWeight: FontWeight.w700,
                              color: env.ink,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppTypography.bodySmall,
                                color: env.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: env.line09),
              const SizedBox(height: 6),
              MobileSettingsTile(
                icon: Icons.play_arrow_rounded,
                title: l10n.videoPlay,
                onTap: () {
                  Navigator.of(context).pop();
                  if (widget.hostContext.mounted) {
                    unawaited(widget.hostContext.push(moviePlayRoute(item.id)));
                  }
                },
              ),
              MobileSettingsTile(
                icon: Icons.info_outline_rounded,
                title: l10n.videoHeroInfo,
                onTap: () {
                  Navigator.of(context).pop();
                  if (widget.hostContext.mounted) {
                    unawaited(widget.hostContext.push(movieDetailRoute(item)));
                  }
                },
              ),
              if (canWriteActivity) ...[
                MobileSettingsTile(
                  icon:
                      favorited
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                  title: favorited ? l10n.videoFavorited : l10n.videoFavorite,
                  onTap:
                      _busy
                          ? null
                          : () => unawaited(_toggleFavorite(favorited)),
                ),
                MobileSettingsTile(
                  icon:
                      watchlisted
                          ? Icons.bookmark_added_rounded
                          : Icons.bookmark_add_outlined,
                  title:
                      watchlisted
                          ? l10n.desktopMoviesRemoveWatchlist
                          : l10n.desktopMoviesAddWatchlist,
                  onTap: _busy ? null : () => unawaited(_toggleWatchlist()),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// cinema-hero 规格徽标（样例 cinema-badge）：按分辨率档位给 4K/1080P。
String? _movieBadgeText(MovieVideoItem? item) {
  final height = item?.resolutionHeight;
  if (height == null || height <= 0) {
    return null;
  }
  if (height >= 2000) {
    return '4K';
  }
  if (height >= 1000) {
    return '1080P';
  }
  return '${height}P';
}

/// 托管续播轨（样例 Continue poster-rail）。
Widget _hostedContinueRail(BuildContext context, MovieCenterState state) {
  if (state.continueWatching.isEmpty) {
    return const SizedBox.shrink();
  }
  return SampleRail(
    children: [
      for (final item in state.continueWatching)
        Hero(
          tag: 'movie-poster-${item.id}',
          child: Material(
            type: MaterialType.transparency,
            child: SamplePosterCard(
              imageUrl: item.posterUrl,
              title: item.title,
              subtitle: _episodeLabelOf(item) ?? '',
              progress:
                  item.progressPercent > 0 ? item.progressPercent / 100 : null,
              onTap:
                  () => unawaited(
                    context.push(
                      movieDetailRouteFromIds(
                        videoItemId: item.id,
                        seriesId: item.seriesId,
                      ),
                    ),
                  ),
              onPlay: () => unawaited(context.push(moviePlayRoute(item.id))),
            ),
          ),
        ),
    ],
  );
}

/// 托管 Films 档行列表（样例 film-row）：42×58 海报 + 标题/副题 + 更多钮。
Widget _hostedFilmRows(List<MovieVideoItem> items) {
  return SliverPadding(
    padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
    sliver: SliverList.separated(
      itemBuilder: (context, index) {
        final item = items[index];
        return SampleFilmRow(
          imageUrl: item.posterUrl,
          title: item.title,
          subtitle: _movieCardSubtitle(item),
          onTap: () => context.push(movieDetailRoute(item)),
          trailing: _FilmMoreButton(item: item),
        );
      },
      separatorBuilder: (_, _) => const SizedBox.shrink(),
      itemCount: items.length,
    ),
  );
}
