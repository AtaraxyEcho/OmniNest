part of 'series_detail_page.dart';

/// 剧集详情「剧集」折叠区块（原型 `SeriesDetail` 的 `.mx-sect.mx-toc`）。
///
/// 结构逐值对齐原型：折叠头（眉标 + 衬线标题 + 旋转 chevron）→ 折叠体
/// （`.mx-eptools` 季按钮与视图切换 → `.mx-ranges` 分页页签 → `.mx-eps` 列表
/// 或 `.mx-epgrid` 网格）。原型这一段没有卡片包裹，行直接挂在页面内容盒上，
/// 分隔线是每行底部的发丝线。
class _SeriesEpisodesTab extends ConsumerStatefulWidget {
  const _SeriesEpisodesTab({
    required this.detail,
    required this.selectedSeasonNumber,
    required this.focusEpisodeId,
    required this.onSelectSeason,
  });

  final MovieSeriesDetail detail;
  final int? selectedSeasonNumber;
  final String? focusEpisodeId;
  final ValueChanged<int> onSelectSeason;

  @override
  ConsumerState<_SeriesEpisodesTab> createState() => _SeriesEpisodesTabState();
}

class _SeriesEpisodesTabState extends ConsumerState<_SeriesEpisodesTab> {
  /// 原型 `PAGE_EPS`：列表态每页 10 集，超过 10 集才出现列表↔网格切换。
  static const int _pageSize = 10;

  final GlobalKey _anchorRowKey = GlobalKey(
    debugLabel: 'mobile-series-anchor-ep',
  );
  int? _activeSeasonNumber;
  String? _scrolledAnchorSignature;
  bool _open = true;
  bool _grid = false;

  /// 用户显式选中的页；null 表示跟随锚点集所在页（原型打开即定位到下一集）。
  int? _page;

  @override
  void didUpdateWidget(covariant _SeriesEpisodesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.detail.series.id != widget.detail.series.id) {
      _activeSeasonNumber = null;
      _scrolledAnchorSignature = null;
      _page = null;
      return;
    }
    if (widget.selectedSeasonNumber != null &&
        widget.selectedSeasonNumber != oldWidget.selectedSeasonNumber) {
      _activeSeasonNumber = widget.selectedSeasonNumber;
      _page = null;
    }
  }

  int? _resolveResumeSeasonNumber({
    required SeriesPlayIntent? playIntent,
    required List<MovieWatchHistory> historyList,
    required List<MovieContinueWatching> continueWatching,
    required List<MovieVideoItem> allEpisodes,
  }) {
    if (playIntent == null) {
      return null;
    }
    if (playIntent.kind == SeriesPlayIntentKind.nextEpisode &&
        playIntent.afterVideoItemId != null &&
        allEpisodes.isNotEmpty) {
      final nextId = pickSeriesPlayEpisodeId(
        orderedEpisodes: sortEpisodesForPlay(allEpisodes),
        afterVideoItemId: playIntent.afterVideoItemId,
      );
      if (nextId != null) {
        final nextSeason =
            allEpisodes
                .where((ep) => ep.id == nextId)
                .firstOrNull
                ?.seasonNumber;
        if (nextSeason != null) {
          return nextSeason;
        }
      }
    }
    if (playIntent.seasonNumber != null) {
      return playIntent.seasonNumber;
    }
    final targetId = playIntent.videoItemId ?? playIntent.afterVideoItemId;
    if (targetId == null) {
      return null;
    }
    return continueWatching
            .where((entry) => entry.id == targetId)
            .firstOrNull
            ?.seasonNumber ??
        historyList
            .where((entry) => entry.videoItemId == targetId)
            .firstOrNull
            ?.seasonNumber ??
        allEpisodes
            .where((entry) => entry.id == targetId)
            .firstOrNull
            ?.seasonNumber;
  }

  void _scheduleAnchorScroll(String anchorSignature) {
    if (_scrolledAnchorSignature == anchorSignature) {
      return;
    }
    _scrolledAnchorSignature = anchorSignature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final anchorContext = _anchorRowKey.currentContext;
      if (anchorContext == null || Scrollable.maybeOf(anchorContext) == null) {
        return;
      }
      unawaited(
        Scrollable.ensureVisible(
          anchorContext,
          alignment: 0.25,
          duration: MotionToken.resolve(anchorContext, MotionToken.fast),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  /// 原型 `toggleEp`：写回播放进度接口的 `completed`，把该集标为已看 / 未看。
  Future<void> _toggleWatched(MovieVideoItem episode, bool watched) async {
    final l10n = AppLocalizations.of(context);
    final duration = episode.runtimeSeconds ?? 0;
    try {
      await ref
          .read(movieEngagementActionsProvider)
          .setWatched(
            videoItemId: episode.id,
            watched: watched,
            durationSeconds: duration,
          );
      if (!mounted) {
        return;
      }
      ref.invalidate(movieSeriesHistoryProvider(widget.detail.series.id));
      ref.invalidate(movieCenterControllerProvider);
      ref.invalidate(seriesPlayIntentProvider(widget.detail.series.id));
      showMovieFeedback(
        context,
        watched ? l10n.seriesMarkAsWatched : l10n.seriesMarkAsUnwatched,
      );
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.seriesEpisodeWatched, error),
          isError: true,
        );
      }
    }
  }

  Future<void> _showSeasonPicker(
    List<MovieSeason> seasons,
    MovieSeason activeSeason,
    Map<int, List<MovieVideoItem>> episodesBySeason,
    Map<String, MovieWatchHistory> historyByItem,
    int? nextUpSeasonNumber,
  ) async {
    final selected = await showSeriesSeasonPickerSheet(
      context,
      seriesTitle: widget.detail.series.title,
      seasons: seasons,
      activeSeasonNumber: activeSeason.seasonNumber,
      episodesBySeason: episodesBySeason,
      historyByItem: historyByItem,
      nextUpSeasonNumber: nextUpSeasonNumber,
    );
    if (!mounted || selected == null || selected == activeSeason.seasonNumber) {
      return;
    }
    // 原型 `goSeason`：换季后回到锚点所在页（没有锚点即第一页）。
    setState(() {
      _activeSeasonNumber = selected;
      _page = null;
    });
    widget.onSelectSeason(selected);
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final seasons = widget.detail.seasons;
    if (seasons.isEmpty) {
      return Text(
        l10n.desktopSeriesEpisodesEmpty,
        style: TextStyle(
          fontSize: AppTypography.bodyMedium,
          color: env.inkMuted,
        ),
      );
    }

    final historyList =
        ref
            .watch(movieSeriesHistoryProvider(widget.detail.series.id))
            .asData
            ?.value ??
        const <MovieWatchHistory>[];
    final continueWatching =
        ref
            .watch(movieCenterControllerProvider)
            .asData
            ?.value
            .dashboard
            .continueWatching ??
        const <MovieContinueWatching>[];
    final allEpisodes =
        ref
            .watch(movieSeriesEpisodesProvider(widget.detail.series.id))
            .asData
            ?.value ??
        const <MovieVideoItem>[];
    final playIntent =
        ref
            .watch(seriesPlayIntentProvider(widget.detail.series.id))
            .asData
            ?.value;

    final resumeSeasonNumber = _resolveResumeSeasonNumber(
      playIntent: playIntent,
      historyList: historyList,
      continueWatching: continueWatching,
      allEpisodes: allEpisodes,
    );
    final focusSeasonNumber =
        allEpisodes
            .where((episode) => episode.id == widget.focusEpisodeId)
            .firstOrNull
            ?.seasonNumber;
    final initialSeasonNumber = resolveInitialSeriesSeasonNumber(
      seasons: seasons,
      preferredSeasonNumber: focusSeasonNumber ?? widget.selectedSeasonNumber,
      resumeSeasonNumber: resumeSeasonNumber,
    );
    final selectedSeasonNumber =
        focusSeasonNumber ?? _activeSeasonNumber ?? initialSeasonNumber;
    final activeSeason =
        seasons
            .where((season) => season.seasonNumber == selectedSeasonNumber)
            .firstOrNull ??
        seasons.first;
    final historyByItem = <String, MovieWatchHistory>{
      for (final h in historyList) h.videoItemId: h,
    };
    final seasonAsync = ref.watch(
      movieSeasonDetailProvider(
        SeasonKey(
          seriesId: widget.detail.series.id,
          seasonNumber: activeSeason.seasonNumber,
        ),
      ),
    );
    final episodes =
        seasonAsync.asData?.value.episodes ??
        allEpisodes
            .where((ep) => ep.seasonNumber == activeSeason.seasonNumber)
            .toList();

    final episodesBySeason = <int, List<MovieVideoItem>>{
      for (final season in seasons)
        season.seasonNumber:
            season.seasonNumber == activeSeason.seasonNumber
                ? episodes
                : allEpisodes
                    .where((ep) => ep.seasonNumber == season.seasonNumber)
                    .toList(),
    };
    final totalCount =
        allEpisodes.isNotEmpty
            ? allEpisodes.length
            : seasons.fold<int>(
              0,
              (sum, season) => sum + (season.episodeCount ?? 0),
            );
    final nextUpId = _resolveNextUpId(allEpisodes, historyByItem);
    final nextUpSeasonNumber =
        allEpisodes.where((ep) => ep.id == nextUpId).firstOrNull?.seasonNumber;

    // 仅在显式深链指定 focusEpisodeId 时自动滚动定位到分集；
    // 普通进页续看只在分集面板内预选对应季与页码，不强行滚离顶部 Hero、续播钮与简介。
    final pageAnchorId =
        (widget.focusEpisodeId != null &&
                episodes.any((e) => e.id == widget.focusEpisodeId))
            ? widget.focusEpisodeId!
            : (playIntent?.kind == SeriesPlayIntentKind.resume &&
                playIntent?.videoItemId != null &&
                episodes.any((e) => e.id == playIntent!.videoItemId))
            ? playIntent!.videoItemId!
            : null;
    if (widget.focusEpisodeId != null &&
        episodes.any((e) => e.id == widget.focusEpisodeId)) {
      _scheduleAnchorScroll(
        '${widget.detail.series.id}:${activeSeason.seasonNumber}:${widget.focusEpisodeId}',
      );
    }

    final pageCount =
        episodes.isEmpty ? 0 : (episodes.length / _pageSize).ceil();
    final anchorIndex =
        pageAnchorId == null
            ? -1
            : episodes.indexWhere((e) => e.id == pageAnchorId);
    final page =
        (pageCount == 0
            ? 0
            : (_page ?? (anchorIndex < 0 ? 0 : anchorIndex ~/ _pageSize)).clamp(
              0,
              pageCount - 1,
            ));
    final seasonDone =
        episodes.where((ep) => historyByItem[ep.id]?.completed == true).length;

    return Padding(
      // 原型 `.mx-sect { margin: 0 0 26px }`。
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SeriesEpisodesFoldHeader(
            open: _open,
            totalCount: totalCount,
            seasonCount: seasons.length,
            onToggle: () => setState(() => _open = !_open),
          ),
          // 原型 `.mx-collapse`：grid-template-rows 0fr→1fr + opacity 0→1，
          // `.mx-collapse > div { overflow: hidden }` —— 这里的 Clip.hardEdge
          // 同时承担「折叠裁剪」与「分页页签出血被祖先裁掉」两件事。
          AnimatedSize(
            duration: MotionToken.slow,
            curve: MotionToken.easeOutMobile,
            clipBehavior: Clip.hardEdge,
            alignment: Alignment.topCenter,
            child: AnimatedOpacity(
              opacity: _open ? 1 : 0,
              duration: MotionToken.normal,
              alwaysIncludeSemantics: true,
              child:
                  _open
                      ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 原型 `.mx-eptools { margin-top: 4px; gap: 10px }`，平板季选择器限宽 360px。
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                Flexible(
                                  fit:
                                      MediaQuery.sizeOf(context).shortestSide >=
                                              700
                                          ? FlexFit.loose
                                          : FlexFit.tight,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.sizeOf(
                                                    context,
                                                  ).shortestSide >=
                                                  700
                                              ? 360
                                              : double.infinity,
                                    ),
                                    child: _SeriesSeasonButton(
                                      seasonNumber: activeSeason.seasonNumber,
                                      watchedCount: seasonDone,
                                      episodeCount: episodes.length,
                                      interactive: seasons.length > 1,
                                      onTap:
                                          seasons.length > 1
                                              ? () => unawaited(
                                                _showSeasonPicker(
                                                  seasons,
                                                  activeSeason,
                                                  episodesBySeason,
                                                  historyByItem,
                                                  nextUpSeasonNumber,
                                                ),
                                              )
                                              : null,
                                    ),
                                  ),
                                ),
                                if (episodes.length > _pageSize) ...[
                                  const SizedBox(width: 10),
                                  _SeriesEpisodeViewToggle(
                                    grid: _grid,
                                    onChanged:
                                        (value) =>
                                            setState(() => _grid = value),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (pageCount > 1 && !_grid)
                            _SeriesEpisodeRangeTabs(
                              pageCount: pageCount,
                              page: page,
                              total: episodes.length,
                              pageSize: _pageSize,
                              onSelected:
                                  (value) => setState(() => _page = value),
                            ),
                          if (seasonAsync.isLoading && episodes.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(20),
                              child: AppLoading(),
                            )
                          else if (_grid)
                            _SeriesEpisodeGrid(
                              episodes: episodes,
                              historyByItem: historyByItem,
                              nextUpId: nextUpId,
                            )
                          else
                            _SeriesEpisodeList(
                              episodes: episodes,
                              page: page,
                              pageSize: _pageSize,
                              historyByItem: historyByItem,
                              anchorId: pageAnchorId,
                              anchorRowKey: _anchorRowKey,
                              posterUrl:
                                  widget.detail.series.posterImageUrl ??
                                  widget.detail.series.backdropImageUrl,
                              seriesId: widget.detail.series.id,
                              onToggleWatched: _toggleWatched,
                            ),
                        ],
                      )
                      : const SizedBox(width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }

  /// 原型 `nextAt`：按「季号 → 集号」顺序取第一个未看完的集；全部看完时为 null。
  String? _resolveNextUpId(
    List<MovieVideoItem> episodes,
    Map<String, MovieWatchHistory> historyByItem,
  ) {
    if (episodes.isEmpty) {
      return null;
    }
    final ordered = [...episodes]..sort((a, b) {
      final bySeason = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
      return bySeason != 0
          ? bySeason
          : (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
    });
    return ordered
        .where((ep) => historyByItem[ep.id]?.completed != true)
        .firstOrNull
        ?.id;
  }
}

/// 原型 `.mx-sect-head.mx-fold`：眉标 + 衬线标题 + 旋转 chevron 的折叠头。
class _SeriesEpisodesFoldHeader extends StatelessWidget {
  const _SeriesEpisodesFoldHeader({
    required this.open,
    required this.totalCount,
    required this.seasonCount,
    required this.onToggle,
  });

  final bool open;
  final int totalCount;
  final int seasonCount;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final title = StringBuffer(l10n.desktopSeriesEpisodesCount(totalCount));
    if (seasonCount > 1) {
      title.write(' · ${l10n.seriesSeasonsCount(seasonCount)}');
    }
    return Semantics(
      button: true,
      expanded: open,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          hoverColor: env.surfaceTint,
          highlightColor: env.surfaceTint,
          splashColor: env.surfaceTint,
          onTap: onToggle,
          child: Padding(
            // 原型 `.mx-sect-head { margin-bottom: 12px; align-items: center }`
            // （`.mx-fold` 把 align-items 覆盖成 center）。
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.seriesEpisodesEyebrow,
                        style: TextStyle(
                          fontSize: AppTypography.labelSmall,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                          color: env.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title.toString(),
                        style: TextStyle(
                          fontFamily: AppTypography.serifFamily,
                          fontFamilyFallback: AppTypography.serifFamilyFallback,
                          fontSize: AppTypography.sectionHeadingLarge,
                          height: 1.0,
                          color: env.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                // 同步所有详情页折叠头：仅保留简洁旋转图标，移除冗余圆底按钮框。
                SizedBox.square(
                  dimension: 32,
                  child: Center(
                    child: AnimatedRotation(
                      turns: open ? 0.25 : 0,
                      duration: MotionToken.modePop,
                      curve: MotionToken.easeOutMobile,
                      child: OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 18,
                        color: env.inkMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 原型 `.mx-season`：46 高 / r14 / tint .14 描边的季按钮；单季时是 `.static`
/// （无描边、无内衬、不可点）。
class _SeriesSeasonButton extends StatelessWidget {
  const _SeriesSeasonButton({
    required this.seasonNumber,
    required this.watchedCount,
    required this.episodeCount,
    required this.interactive,
    required this.onTap,
  });

  final int seasonNumber;
  final int watchedCount;
  final int episodeCount;
  final bool interactive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final label = Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Flexible(
          child: Text(
            interactive
                ? l10n.desktopSeriesSeasonTitle(seasonNumber)
                : l10n.seriesAllEpisodes,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: AppTypography.bodyLarge, color: env.ink),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$watchedCount / $episodeCount',
          style: TextStyle(
            fontSize: AppTypography.labelSmall,
            color: env.inkMuted,
          ),
        ),
      ],
    );
    if (!interactive) {
      return SizedBox(height: 46, child: Center(child: label));
    }
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: env.ink.withValues(alpha: 0.14)),
          ),
          child: Row(
            children: [
              Expanded(child: label),
              OmniIcon(icon: OmniIcons.chevron, size: 15, color: env.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 原型 `.mx-view`：列表↔网格切换（仅超过 10 集时出现）。
class _SeriesEpisodeViewToggle extends StatelessWidget {
  const _SeriesEpisodeViewToggle({required this.grid, required this.onChanged});

  final bool grid;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    Widget button({
      required bool selected,
      required OmniIconsData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color:
              selected ? env.ink.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: SizedBox.square(
              dimension: 38,
              child: Center(
                child: OmniIcon(
                  icon: icon,
                  size: 16,
                  color: selected ? env.ink : env.inkMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: env.line07,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(
            selected: !grid,
            icon: OmniIcons.list,
            label: l10n.seriesEpisodesListView,
            onTap: () => onChanged(false),
          ),
          button(
            selected: grid,
            icon: OmniIcons.grid,
            label: l10n.seriesEpisodesGridView,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

/// 原型 `.mx-ranges`：列表态的分页页签「1–10」「11–20」。
///
/// `margin: 12px -20px 0; padding: 0 20px` —— 行盒每侧宽出一个页边距出血到
/// 屏幕边，再用等量内衬把页签拉回内容带；祖先 `.mx-collapse > div` 的
/// `overflow: hidden` 会把出血裁掉（折叠体的 Clip.hardEdge 即等价物）。
class _SeriesEpisodeRangeTabs extends StatelessWidget {
  const _SeriesEpisodeRangeTabs({
    required this.pageCount,
    required this.page,
    required this.total,
    required this.pageSize,
    required this.onSelected,
  });

  final int pageCount;
  final int page;
  final int total;
  final int pageSize;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final viewport = MediaQuery.sizeOf(context);
    final isTablet = ResponsiveBreakpoints.isTabletViewport(viewport);
    final bleed =
        isTablet
            ? (viewport.width * 0.04).clamp(28.0, 52.0)
            : (MobileShellScope.isHosted(context) ? 16.0 : 20.0);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        // 原型页签高 32；OverflowBox 必须同时给出高度，否则子级拿到无界高度。
        height: 32,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth + bleed * 2;
            return OverflowBox(
              alignment: Alignment.center,
              minWidth: width,
              maxWidth: width,
              minHeight: 32,
              maxHeight: 32,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: bleed),
                child: Row(
                  children: [
                    for (var index = 0; index < pageCount; index++) ...[
                      if (index > 0) const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        selected: index == page,
                        child: Material(
                          color:
                              index == page ? env.accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => onSelected(index),
                            child: Container(
                              height: 32,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color:
                                      index == page ? env.accent : env.line12,
                                ),
                              ),
                              child: Text(
                                '${index * pageSize + 1}–'
                                '${(index + 1) * pageSize < total ? (index + 1) * pageSize : total}',
                                style: TextStyle(
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight:
                                      index == page
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                  color:
                                      index == page
                                          ? env.onAccent
                                          : env.inkMuted,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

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
    final episodeNumber = episode.episodeNumber ?? (index + 1);
    return Semantics(
      button: true,
      // 原型 `aria-label={`${tr("Episode")} ${episodeNumber}`}`，中文终值是「第几集」。
      label: '${l10n.seriesEpisodeAriaLabel} $episodeNumber',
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
              '$episodeNumber',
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

/// 原型 `SeriesDetail` 的季选择面板：`.mx-seasons` 行（季号舱 + 标题 + 已看进度条
/// + 全看完对勾 / 「接下来」标记），点按即切换并回落到该季的锚点页。
Future<int?> showSeriesSeasonPickerSheet(
  BuildContext context, {
  required String seriesTitle,
  required List<MovieSeason> seasons,
  required int activeSeasonNumber,
  required Map<int, List<MovieVideoItem>> episodesBySeason,
  required Map<String, MovieWatchHistory> historyByItem,
  required int? nextUpSeasonNumber,
}) {
  final ambience = MobileSheetAmbience.capture(context);
  return showMobileModalSheet<int>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    presentation: MobileSheetPresentation.bottomSheet,
    backgroundColor: Colors.transparent,
    barrierColor: context.env.modalScrim,
    builder: (sheetContext) {
      return ambience.wrap(
        MobileSheetSemantics(
          child: _SeriesSeasonPickerBody(
            seriesTitle: seriesTitle,
            seasons: seasons,
            activeSeasonNumber: activeSeasonNumber,
            episodesBySeason: episodesBySeason,
            historyByItem: historyByItem,
            nextUpSeasonNumber: nextUpSeasonNumber,
          ),
        ),
      );
    },
  );
}

class _SeriesSeasonPickerBody extends StatelessWidget {
  const _SeriesSeasonPickerBody({
    required this.seriesTitle,
    required this.seasons,
    required this.activeSeasonNumber,
    required this.episodesBySeason,
    required this.historyByItem,
    required this.nextUpSeasonNumber,
  });

  final String seriesTitle;
  final List<MovieSeason> seasons;
  final int activeSeasonNumber;
  final Map<int, List<MovieVideoItem>> episodesBySeason;
  final Map<String, MovieWatchHistory> historyByItem;
  final int? nextUpSeasonNumber;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    final isTablet = isMobileTabletModal(context);
    return Align(
      alignment: isTablet ? Alignment.center : Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 600, maxHeight: maxHeight),
        child: MobileModalGlassShell(
          child: SafeArea(
            top: false,
            bottom: !isTablet,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const MobileSheetDragHandle(topMargin: 10, bottomMargin: 4),
                MobileSheetTitleBar(
                  eyebrow: seriesTitle,
                  title: l10n.seriesSeasonPickerTitle,
                  padding: const EdgeInsets.fromLTRB(20, 4, 14, 12),
                ),
                Divider(height: 1, color: env.line09),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 4, 22, 18),
                    children: [
                      for (final season in seasons)
                        _SeriesSeasonPickerRow(
                          season: season,
                          active: season.seasonNumber == activeSeasonNumber,
                          episodes:
                              episodesBySeason[season.seasonNumber] ??
                              const <MovieVideoItem>[],
                          historyByItem: historyByItem,
                          isNextUp: season.seasonNumber == nextUpSeasonNumber,
                          onTap:
                              () => Navigator.of(
                                context,
                              ).pop(season.seasonNumber),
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
}

class _SeriesSeasonPickerRow extends StatelessWidget {
  const _SeriesSeasonPickerRow({
    required this.season,
    required this.active,
    required this.episodes,
    required this.historyByItem,
    required this.isNextUp,
    required this.onTap,
  });

  final MovieSeason season;
  final bool active;
  final List<MovieVideoItem> episodes;
  final Map<String, MovieWatchHistory> historyByItem;
  final bool isNextUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final l10n = AppLocalizations.of(context);
    final total =
        episodes.isNotEmpty ? episodes.length : (season.episodeCount ?? 0);
    final done =
        episodes.where((ep) => historyByItem[ep.id]?.completed == true).length;
    final allDone = total > 0 && done >= total;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          // 原型 `.mx-seasons button { padding: 12px 4px; gap: 14px }`。
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: env.line07)),
          ),
          child: Row(
            children: [
              // 原型 `.mx-ss-n`：40×40 r13 衬线季号舱，选中时酸绿实底 + 深字。
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? env.accent : env.ink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  '${season.seasonNumber}',
                  style: TextStyle(
                    fontFamily: AppTypography.serifFamily,
                    fontFamilyFallback: AppTypography.serifFamilyFallback,
                    fontSize: AppTypography.titleLarge,
                    color: active ? env.onAccent : env.ink,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.desktopSeriesSeasonTitle(season.seasonNumber),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodyLarge,
                        color: env.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.seriesSeasonWatchedCount(done, total),
                      style: TextStyle(
                        fontSize: AppTypography.labelSmall,
                        color: env.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    // 原型 `.mx-ss-copy .mx-bar`：静态 3px 进度条。
                    SizedBox(
                      height: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: ColoredBox(
                          color: env.line10,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor:
                                total == 0 ? 0 : (done / total).clamp(0.0, 1.0),
                            child: ColoredBox(color: env.accent),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (allDone)
                OmniIcon(icon: OmniIcons.check, size: 17, color: env.inkMuted)
              else if (isNextUp)
                Text(
                  l10n.seriesUpNextTag,
                  style: TextStyle(
                    fontSize: AppTypography.labelSmall,
                    color: env.accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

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

    final isTablet = ResponsiveBreakpoints.isTabletViewport(
      MediaQuery.sizeOf(context),
    );
    final tokens = isTablet ? TabletV2Tokens.of(context) : null;
    final thumbW = isTablet ? 204.0 : 132.0;
    final thumbH = isTablet ? 114.0 : 76.0;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(isTablet ? 20 : 18),
        child: InkWell(
          borderRadius: BorderRadius.circular(isTablet ? 20 : 18),
          onTap:
              target.available
                  ? () => context.push(moviePlayRoute(target.id))
                  : null,
          child: Container(
            padding:
                isTablet
                    ? const EdgeInsets.fromLTRB(16, 16, 24, 16)
                    : const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(isTablet ? 20 : 18),
              color: isTablet ? null : env.surfaceGlass,
              gradient:
                  isTablet && tokens != null
                      ? LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0.0, 0.54],
                        colors: [
                          Color.lerp(
                            tokens.panelColor ?? tokens.pageBg,
                            tokens.progAccent,
                            tokens.isLight ? 0.08 : 0.12,
                          )!,
                          tokens.isLight && !tokens.isSolid
                              ? env.surfaceGlass
                              : (tokens.panelColor ?? tokens.pageBg),
                        ],
                      )
                      : null,
              border: Border.all(
                color: isTablet && tokens != null ? tokens.line : env.line10,
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: thumbW,
                  height: thumbH,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(isTablet ? 14 : 13),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MoviePosterImage(
                          imageUrl: target.backdropUrl ?? target.posterUrl,
                          cacheKey: 'series-up-next:${target.id}',
                          cacheWidth: 480,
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
                            width: isTablet ? 44 : 34,
                            height: isTablet ? 44 : 34,
                            decoration: BoxDecoration(
                              color:
                                  isTablet
                                      ? TabletV2Tokens.stageGlassBtnBg
                                      : env.posterPlayBg,
                              shape: BoxShape.circle,
                              border:
                                  isTablet
                                      ? Border.all(
                                        color: TabletV2Tokens.stageChipBorder,
                                      )
                                      : null,
                            ),
                            child: Center(
                              child: OmniIcon(
                                icon: OmniIcons.play,
                                size: isTablet ? 18 : 15,
                                color:
                                    // polarity-stable：压在深色舞台玻璃播放钮上
                                    isTablet ? Colors.white : env.posterPlayFg,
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
                                  child: ColoredBox(
                                    color: tokens?.progAccent ?? env.accent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: isTablet ? 20 : 12),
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
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w700,
                          color: tokens?.accText ?? env.accentInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        target.episodeTitle ?? target.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            isTablet
                                ? TextStyle(
                                  fontFamily: AppTypography.serifFamily,
                                  fontFamilyFallback:
                                      AppTypography.serifFamilyFallback,
                                  fontSize: AppTypography.headlineSmall,
                                  height: 1.1,
                                  color: tokens?.panelInk ?? env.ink,
                                )
                                : TextStyle(
                                  fontSize: AppTypography.bodyMedium,
                                  fontWeight: FontWeight.w600,
                                  color: env.ink,
                                ),
                      ),
                      const SizedBox(height: 4),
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
                          color: tokens?.panelMuted ?? env.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isTablet && tokens != null) ...[
                  const SizedBox(width: 16),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tokens.selFill,
                      border: Border.all(color: tokens.line),
                    ),
                    child: Center(
                      child: OmniIcon(
                        icon: OmniIcons.chevron,
                        size: 16,
                        color: tokens.panelMuted,
                      ),
                    ),
                  ),
                ],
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
