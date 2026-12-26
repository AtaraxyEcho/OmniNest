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
