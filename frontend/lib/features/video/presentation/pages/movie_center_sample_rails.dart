part of 'movie_center_page.dart';

/// 样例海报卡副题（年份 · 时长 · ★评分）。
///
/// 仅在存在真实年份时展示年份，避免已匹配剧集分集缺 `releaseDate` 时暴露「待识别」。
String _movieCardSubtitle(MovieVideoItem item) {
  final runtimeMinutes =
      item.runtimeSeconds == null ? null : item.runtimeSeconds! ~/ 60;
  final hasYear = item.releaseDate != null || item.metadata['year'] != null;
  final parts = <String>[
    if (hasYear && item.year.isNotEmpty) item.year,
    if (runtimeMinutes != null && runtimeMinutes > 0) '$runtimeMinutes min',
    if (item.rating != null && item.rating! > 0)
      '★ ${item.rating!.toStringAsFixed(1)}',
  ];
  return parts.join(' · ');
}

/// film-row 尾部更多钮：弹出轻量 Quick Look 底部操作卡（播放/查看详情/收藏/想看）。
class _FilmMoreButton extends ConsumerWidget {
  const _FilmMoreButton({required this.item, this.overlayCircle = false});

  final MovieVideoItem item;
  final bool overlayCircle;

  Future<void> _openQuickLook(BuildContext hostContext, WidgetRef ref) async {
    final ambience = MobileSheetAmbience.capture(hostContext);
    await showMobileModalSheet<void>(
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
    if (overlayCircle) {
      return _PosterOverlayMoreCircle(
        tooltip: AppLocalizations.of(context).videoMore,
        onTap: () => unawaited(_openQuickLook(context, ref)),
      );
    }
    return IconButton(
      tooltip: AppLocalizations.of(context).videoMore,
      onPressed: () => unawaited(_openQuickLook(context, ref)),
      icon: OmniIcon(
        icon: OmniIcons.more,
        size: 18,
        color: context.env.inkFaint,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// 剧集/动漫更多钮：与 `_FilmMoreButton` 保持同尺寸 40px 暗底毛玻璃圆钮，
/// 确保平板海报网格上不遗漏剧集/动漫快捷操作入口。
class _SeriesMoreButton extends StatelessWidget {
  const _SeriesMoreButton({
    required this.series,
    required this.typeLabel,
    required this.subtitle,
    this.overlayCircle = false,
  });

  final MovieSeries series;
  final String typeLabel;
  final String subtitle;
  final bool overlayCircle;

  void _openSheet(BuildContext context) {
    final detailLabel =
        Localizations.localeOf(context).languageCode == 'zh'
            ? '查看详情'
            : 'View details';
    unawaited(
      showMobileActionSheet(
        context,
        eyebrow: typeLabel,
        title: series.title,
        subtitle: subtitle,
        actions: [
          MobileActionItem(
            vector: OmniIcons.info,
            label: detailLabel,
            onTap: () => context.push(movieSeriesDetailRoute(series.id)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (overlayCircle) {
      return _PosterOverlayMoreCircle(
        tooltip: AppLocalizations.of(context).videoMore,
        onTap: () => _openSheet(context),
      );
    }
    return IconButton(
      tooltip: AppLocalizations.of(context).videoMore,
      onPressed: () => _openSheet(context),
      icon: OmniIcon(
        icon: OmniIcons.more,
        size: 18,
        color: context.env.inkFaint,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// 海报右上角暗底毛玻璃 40px 更多圆钮：使用 `MobileEnvPalette.dark` 语义色而非裸白字面量。
class _PosterOverlayMoreCircle extends StatelessWidget {
  const _PosterOverlayMoreCircle({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: MobileEnvPalette.dark.stage.withValues(alpha: 0.62),
        shape: CircleBorder(
          side: BorderSide(color: MobileEnvPalette.dark.line15),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 40,
            child: Center(
              child: OmniIcon(
                icon: OmniIcons.more,
                size: 18,
                color: MobileEnvPalette.dark.ink,
              ),
            ),
          ),
        ),
      ),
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

  Future<void> _toggleWatched(bool currentlyWatched) async {
    if (_busy) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(movieEngagementActionsProvider)
          .setWatched(
            videoItemId: widget.item.id,
            watched: !currentlyWatched,
            durationSeconds: widget.item.runtimeSeconds ?? 0,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieItemHistoryProvider(widget.item.id));
      ref.invalidate(movieDashboardProvider);
      ref.invalidate(movieCenterControllerProvider);
      Navigator.of(context).pop();
      if (widget.hostContext.mounted) {
        showMovieFeedback(
          widget.hostContext,
          currentlyWatched
              ? l10n.desktopMoviesMarkedUnwatched(widget.item.title)
              : l10n.desktopMoviesMarkedWatched(widget.item.title),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(
            l10n,
            currentlyWatched
                ? l10n.desktopMoviesMarkUnwatched
                : l10n.desktopMoviesMarkWatched,
            error,
          ),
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

    final tabletModal = isMobileTabletModal(context);
    return Container(
      decoration: BoxDecoration(
        color: env.sheetSolid,
        borderRadius: mobileSheetBorderRadius(context),
        border:
            tabletModal
                ? Border.all(color: env.line13)
                : Border(top: BorderSide(color: env.line13)),
      ),
      child: SafeArea(
        top: false,
        bottom: !tabletModal,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, tabletModal ? 18 : 10, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MobileSheetDragHandle(topMargin: 0, bottomMargin: 14),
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
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.film,
                                size: 20,
                                color: env.inkMuted,
                              ),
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
                vector: OmniIcons.play,
                vectorFilled: true,
                title: l10n.videoPlay,
                onTap: () {
                  Navigator.of(context).pop();
                  if (widget.hostContext.mounted) {
                    unawaited(widget.hostContext.push(moviePlayRoute(item.id)));
                  }
                },
              ),
              MobileSettingsTile(
                vector: OmniIcons.info,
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
                  vector: OmniIcons.heart,
                  vectorFilled: favorited,
                  iconColor: favorited ? MovieOverlayColors.coralHeart : null,
                  title: favorited ? l10n.videoFavorited : l10n.videoFavorite,
                  onTap:
                      _busy
                          ? null
                          : () => unawaited(_toggleFavorite(favorited)),
                ),
                MobileSettingsTile(
                  vector: OmniIcons.bookmark,
                  vectorFilled: watchlisted,
                  title:
                      watchlisted
                          ? l10n.desktopMoviesRemoveWatchlist
                          : l10n.desktopMoviesAddWatchlist,
                  onTap: _busy ? null : () => unawaited(_toggleWatchlist()),
                ),
                Builder(
                  builder: (context) {
                    final watched =
                        ref
                            .watch(movieItemHistoryProvider(item.id))
                            .asData
                            ?.value
                            ?.completed ??
                        false;
                    return MobileSettingsTile(
                      vector: OmniIcons.eye,
                      vectorFilled: watched,
                      title:
                          watched
                              ? l10n.desktopMoviesMarkUnwatched
                              : l10n.desktopMoviesMarkWatched,
                      onTap:
                          _busy
                              ? null
                              : () => unawaited(_toggleWatched(watched)),
                    );
                  },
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

/// 托管续播轨（样例 `.mx-wide` 横向宽卡，自动排除顶部 Hero 项）。
Widget _hostedContinueRail(
  BuildContext context,
  MovieCenterState state, {
  String? excludeId,
}) {
  final l10n = AppLocalizations.of(context);
  final entries = state.continueWatching
      .where((item) => excludeId == null || item.id != excludeId)
      .toList(growable: false);
  if (entries.isEmpty) {
    return const SizedBox.shrink();
  }
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(right: 20),
        child: MobileEnvSectionHeader(
          eyebrow: l10n.libraryPickUpEyebrow,
          title: l10n.videoSectionContinueWatching,
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height:
            ResponsiveBreakpoints.isTabletViewport(MediaQuery.sizeOf(context))
                ? 168
                : 140,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(right: 20),
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder:
              (context, index) => _HostedWideContinueCard(item: entries[index]),
        ),
      ),
    ],
  );
}

class _HostedWideContinueCard extends StatelessWidget {
  const _HostedWideContinueCard({required this.item});

  final MovieContinueWatching item;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final ep = _episodeLabelOf(item);
    final remaining =
        item.durationSeconds > 0 && item.durationSeconds > item.positionSeconds
            ? ((item.durationSeconds - item.positionSeconds) / 60)
                .round()
                .clamp(1, 9999)
            : null;
    final meta = [
      if (ep != null) ep,
      if (remaining != null) l10n.videoHeroMinutesLeft(remaining),
    ].join(' · ');
    final progress = (item.progressPercent / 100).clamp(0.0, 1.0);
    final viewport = MediaQuery.sizeOf(context);
    final screenWidth = viewport.width;
    final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
    final cardWidth =
        isTablet ? (screenWidth * 0.28).clamp(280.0, 320.0) : 236.0;
    final cardHeight = isTablet ? 168.0 : 134.0;
    return MobilePressable(
      semanticLabel: item.title,
      onTap:
          () => unawaited(
            context.push(
              movieDetailRouteFromIds(
                videoItemId: item.id,
                seriesId: item.seriesId,
              ),
            ),
          ),
      child: SizedBox(
        width: cardWidth,
        height: cardHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isTablet ? 22 : 18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'movie-poster-${item.id}',
                child: MoviePosterImage(
                  imageUrl: item.posterUrl,
                  cacheKey: 'movie-poster:${item.id}',
                  cacheWidth: 460,
                  fallback: ColoredBox(color: env.surfaceTint),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.48),
                      Colors.black.withValues(alpha: 0.88),
                    ],
                    stops: const [0.18, 0.58, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 11,
                right: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Semantics(
                      button: true,
                      label: '${l10n.corePlay} ${item.title}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap:
                            () => unawaited(
                              context.push(moviePlayRoute(item.id)),
                            ),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: env.posterPlayBg,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: OmniIcon(
                              icon: OmniIcons.play,
                              size: 14,
                              color: env.posterPlayFg,
                              filled: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              // polarity-stable：压在影像上
                              color: Colors.white,
                              fontSize: AppTypography.bodyMedium,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (meta.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                // polarity-stable：压在影像上
                                color: MovieOverlayColors.eyebrowOnImage,
                                fontSize: AppTypography.labelMicro,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (progress > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    color: env.accent,
                    backgroundColor: MovieOverlayColors.hairline,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// For you 分类海报轨（Films / Series / Anime）。
Widget _hostedCategoryPosterRail(
  BuildContext context, {
  required String eyebrow,
  required String title,
  required String actionLabel,
  required VoidCallback onSeeAll,
  required List<Widget> cards,
  double headerRightPadding = 20,
}) {
  if (cards.isEmpty) {
    return const SizedBox.shrink();
  }
  final size = MediaQuery.sizeOf(context);
  final isTablet = ResponsiveBreakpoints.isTabletViewport(size);
  final isLandscapeWide = isTablet && size.width >= 1024;
  if (isTablet) {
    // 对齐原型 tablet-v2.css:1598-1630：平板隐藏区段眉标、右端裸文本「查看全部」，
    // 横屏（>=1024）以 7 列整齐网格铺满首屏海报行。
    final tb = TabletV2Tokens.of(context);
    final shownCards = isLandscapeWide ? cards.take(7).toList() : cards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(right: headerRightPadding),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    // ignore: font_size_whitelist
                    fontSize: 26,
                    color: tb.canvasInk,
                    height: 1.1,
                    shadows: tb.canvasShadows,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onSeeAll,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        actionLabel,
                        style: TextStyle(
                          color: tb.canvasInk2,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w500,
                          shadows: tb.canvasShadows,
                        ),
                      ),
                      const SizedBox(width: 2),
                      OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 14,
                        color: tb.canvasInk2,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (isLandscapeWide)
          Padding(
            padding: EdgeInsets.only(right: headerRightPadding),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 14),
                  Expanded(
                    child:
                        i < shownCards.length
                            ? shownCards[i]
                            : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          )
        else
          SampleRail(children: shownCards),
      ],
    );
  }
  final isZh = Localizations.localeOf(context).languageCode == 'zh';
  final normalizedEyebrow =
      isZh && eyebrow.toUpperCase() == 'MOVIES' ? '' : eyebrow;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.only(right: headerRightPadding),
        child: MobileEnvSectionHeader(
          eyebrow: normalizedEyebrow,
          title: title,
          action: TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(
              backgroundColor: context.env.surfaceTint,
              foregroundColor: context.env.inkMuted,
              minimumSize: const Size(48, 32),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(actionLabel),
                const SizedBox(width: 2),
                OmniIcon(
                  icon: OmniIcons.chevron,
                  size: 14,
                  color: context.env.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      SampleRail(children: cards),
    ],
  );
}

/// 平板托管影视各分区统一水平边距（对齐原型 `tablet-v2.css:16` `--tb-gutter: clamp(24px, 3vw, 36px)`）。
double _hostedMovieHorizPad(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  if (!ResponsiveBreakpoints.isTabletViewport(size)) {
    return 20.0;
  }
  return TabletV2Tokens.gutterFor(size.width);
}

/// 平板海报墙网格代理：按系统字号缩放动态增加卡片底部标题预留高度，消除大字号 RenderFlex 溢出。
SliverGridDelegate _tabletPosterGridDelegate(
  BuildContext context, {
  required double gridWidth,
}) {
  const crossSpacing = 14.0;
  final columns = ((gridWidth + crossSpacing) / (176.0 + crossSpacing))
      .ceil()
      .clamp(3, 8);
  final tileWidth = (gridWidth - crossSpacing * (columns - 1)) / columns;
  final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6);
  final captionReserve = (48.0 * textScale).ceilToDouble();
  final mainAxisExtent = tileWidth * 1.5 + captionReserve;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    mainAxisSpacing: 18,
    crossAxisSpacing: crossSpacing,
    mainAxisExtent: mainAxisExtent,
  );
}

/// 托管 Films 档列表：平板（短边≥700dp）切换为 2:3 海报墙网格（`tablet.css:66-76`），
/// 手机保持 `.mx-row` 紧凑行列表。
Widget _hostedFilmRows(List<MovieVideoItem> items) {
  return SliverLayoutBuilder(
    builder: (context, constraints) {
      final isTablet = ResponsiveBreakpoints.isTabletViewport(
        MediaQuery.sizeOf(context),
      );
      if (isTablet) {
        final horizPad = _hostedMovieHorizPad(context);
        final gridWidth = (constraints.crossAxisExtent - horizPad * 2).clamp(
          280.0,
          1320.0,
        );
        return SliverPadding(
          padding: EdgeInsets.fromLTRB(horizPad, 8, horizPad, 0),
          sliver: SliverGrid(
            gridDelegate: _tabletPosterGridDelegate(
              context,
              gridWidth: gridWidth,
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              final item = items[index];
              return SamplePosterCard(
                imageUrl: item.posterUrl,
                title: item.title,
                subtitle: _movieCardSubtitle(item),
                topRightAction: _FilmMoreButton(
                  item: item,
                  overlayCircle: true,
                ),
                onTap: () => context.push(movieDetailRoute(item)),
                onPlay: null,
              );
            }, childCount: items.length),
          ),
        );
      }
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        sliver: SliverList.separated(
          itemBuilder: (context, index) {
            final item = items[index];
            final runtimeMinutes =
                item.runtimeSeconds == null ? null : item.runtimeSeconds! ~/ 60;
            final metaParts = <String>[
              if (item.year.isNotEmpty) item.year,
              if (runtimeMinutes != null && runtimeMinutes > 0)
                '$runtimeMinutes min',
              if (item.genres.isNotEmpty) item.genres.take(2).join(' / '),
            ];
            final rating =
                item.rating != null && item.rating! > 0
                    ? item.rating!.toStringAsFixed(1)
                    : null;
            return SampleFilmRow(
              imageUrl: item.posterUrl,
              title: item.title,
              subtitle: metaParts.join(' · '),
              ratingLabel: rating,
              onTap: () => context.push(movieDetailRoute(item)),
              trailing: _FilmMoreButton(item: item),
            );
          },
          separatorBuilder: (_, _) => const SizedBox.shrink(),
          itemCount: items.length,
        ),
      );
    },
  );
}
