part of 'desktop_movies_page.dart';

/// 频道状态快筛（电影与剧集/动漫各自独立维度，切频道自动复位）。
enum _MoviesQuickStatus {
  all,
  unwatched,
  watched,
  topRated,
  uhd4k,
  watching,
  ongoing,
  ended,
}

/// 片库陈列视图：编辑级海报墙 / 16:9 剧照宽卡。
enum _MoviesViewMode { posters, showcase }

/// 智能年份筛选项：小体量库展示真实具体年份，大体量库自动过渡为「近 4 年 + 年代档」。
class _YearFilterOption {
  const _YearFilterOption({
    required this.key,
    required this.label,
    required this.matches,
  });

  final String key;
  final String label;
  final bool Function(int? year) matches;
}

bool _isMovie4k(MovieVideoItem item) {
  return (item.resolutionWidth ?? 0) >= 3800 ||
      (item.resolutionHeight ?? 0) >= 2100;
}

bool _isSeriesOngoing(MovieSeries series) {
  final raw = (series.metadata['status'] ?? '').toString().trim().toLowerCase();
  return raw == 'returning series' ||
      raw == 'in production' ||
      raw == 'post production';
}

bool _isSeriesEnded(MovieSeries series) {
  final raw = (series.metadata['status'] ?? '').toString().trim().toLowerCase();
  return raw == 'ended' || raw == 'canceled' || raw == 'cancelled';
}

List<String> _collectCountries(
  Iterable<Map<String, dynamic>> metadataList, {
  required bool preferZh,
}) {
  final counts = <String, int>{};
  for (final metadata in metadataList) {
    final countries =
        extractVideoEditorialMeta(metadata, preferZh: preferZh).countries;
    for (final country in countries) {
      counts[country] = (counts[country] ?? 0) + 1;
    }
  }
  final sorted =
      counts.entries.toList()..sort((a, b) {
        final diff = b.value.compareTo(a.value);
        return diff != 0 ? diff : a.key.compareTo(b.key);
      });
  return sorted.map((entry) => entry.key).take(12).toList(growable: false);
}

List<_YearFilterOption> _buildSmartYearOptions(
  Iterable<int?> rawYears,
  AppLocalizations l10n,
) {
  final years =
      rawYears.whereType<int>().where((y) => y > 1880).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
  if (years.isEmpty) return const <_YearFilterOption>[];
  if (years.length <= 8) {
    return [
      for (final y in years)
        _YearFilterOption(
          key: 'y:$y',
          label: '$y',
          matches: (year) => year == y,
        ),
    ];
  }
  final options = <_YearFilterOption>[];
  final recent = years.take(4).toList(growable: false);
  final minRecent = recent.last;
  for (final y in recent) {
    options.add(
      _YearFilterOption(key: 'y:$y', label: '$y', matches: (year) => year == y),
    );
  }
  if (years.any((y) => y >= 2020 && y < minRecent)) {
    options.add(
      _YearFilterOption(
        key: 'd:2020s',
        label: l10n.desktopMoviesDecade2020s,
        matches: (year) => year != null && year >= 2020 && year < minRecent,
      ),
    );
  }
  if (years.any((y) => y >= 2010 && y < 2020)) {
    options.add(
      _YearFilterOption(
        key: 'd:2010s',
        label: l10n.desktopMoviesDecade2010s,
        matches: (year) => year != null && year >= 2010 && year < 2020,
      ),
    );
  }
  if (years.any((y) => y >= 2000 && y < 2010)) {
    options.add(
      _YearFilterOption(
        key: 'd:2000s',
        label: l10n.desktopMoviesDecade2000s,
        matches: (year) => year != null && year >= 2000 && year < 2010,
      ),
    );
  }
  if (years.any((y) => y < 2000)) {
    options.add(
      _YearFilterOption(
        key: 'd:classic',
        label: l10n.desktopMoviesDecadeClassic,
        matches: (year) => year != null && year > 0 && year < 2000,
      ),
    );
  }
  return options;
}

/// 主流影库多维索引筛选面板（对齐豆瓣电影 / B站番剧索引 / Plex / Infuse 风格）：
/// - 去除厚重冗余的横幅与杂乱气泡边框墙；
/// - 顶部单行工具栏收拢「搜索 + 结果数 + 轻量化行内排序 + 视图切换 + 筛选折叠」；
/// - 下方按「状态 / 类型 / 地区 / 年份」四维结构化左对齐矩阵排布，未选中无边框、选中轻主题柔底。
class _MoviesLibraryIndexPanel extends StatelessWidget {
  const _MoviesLibraryIndexPanel({
    required this.tab,
    required this.totalVisibleCount,
    required this.search,
    required this.sort,
    required this.status,
    required this.genre,
    required this.country,
    required this.yearKey,
    required this.viewMode,
    required this.filtersExpanded,
    required this.genres,
    required this.countries,
    required this.yearOptions,
    required this.activeFilterCount,
    required this.onSearchChanged,
    required this.onSortChanged,
    required this.onStatusChanged,
    required this.onGenreChanged,
    required this.onCountryChanged,
    required this.onYearChanged,
    required this.onViewModeChanged,
    required this.onToggleFilters,
    required this.onClearFilters,
  });

  final DesktopMoviesTab tab;
  final int totalVisibleCount;
  final TextEditingController search;
  final _MoviesSort sort;
  final _MoviesQuickStatus status;
  final String? genre;
  final String? country;
  final String? yearKey;
  final _MoviesViewMode viewMode;
  final bool filtersExpanded;
  final List<String> genres;
  final List<String> countries;
  final List<_YearFilterOption> yearOptions;
  final int activeFilterCount;
  final VoidCallback onSearchChanged;
  final ValueChanged<_MoviesSort> onSortChanged;
  final ValueChanged<_MoviesQuickStatus> onStatusChanged;
  final ValueChanged<String?> onGenreChanged;
  final ValueChanged<String?> onCountryChanged;
  final ValueChanged<String?> onYearChanged;
  final ValueChanged<_MoviesViewMode> onViewModeChanged;
  final VoidCallback onToggleFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final isMovie = tab == DesktopMoviesTab.movies;
    final hasAnyFilter = activeFilterCount > 0 || search.text.trim().isNotEmpty;

    final statusOptions = <(_MoviesQuickStatus, String)>[
      (_MoviesQuickStatus.all, l10n.desktopFilterAll),
      if (isMovie) ...[
        (_MoviesQuickStatus.unwatched, l10n.desktopMoviesFilterUnwatched),
        (_MoviesQuickStatus.watched, l10n.videoWatched),
        (_MoviesQuickStatus.topRated, l10n.desktopMoviesFilterTopRated),
        (_MoviesQuickStatus.uhd4k, l10n.desktopMoviesFilter4k),
      ] else ...[
        (_MoviesQuickStatus.watching, l10n.desktopMoviesFilterWatching),
        (_MoviesQuickStatus.ongoing, l10n.desktopMoviesFilterOngoing),
        (_MoviesQuickStatus.ended, l10n.desktopMoviesFilterEnded),
        (_MoviesQuickStatus.topRated, l10n.desktopMoviesFilterTopRated),
      ],
    ];
    final countText = switch (tab) {
      DesktopMoviesTab.movies => l10n.desktopMoviesStatFilms(totalVisibleCount),
      DesktopMoviesTab.anime => l10n.desktopMoviesStatAnime(totalVisibleCount),
      _ => l10n.desktopMoviesStatSeries(totalVisibleCount),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: DesktopDetailPanel(
        padding: EdgeInsets.zero,
        radius: DesktopMetrics.radiusCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶部单行精炼工具栏：搜索 + 计数 + 行内排序 + 视图切换 + 折叠筛选。
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 860;
                  final searchField = DesktopTextField(
                    keyName: 'desktop-movies-search',
                    controller: search,
                    hint: l10n.videoSearchLibraryHint,
                    prefixIcon: DesktopIcons.search,
                    clearable: true,
                    width: compact ? 200 : 244,
                    height: 34,
                    onChanged: (_) => onSearchChanged(),
                  );
                  final countBadge = Text(
                    countText,
                    style: DesktopType.caption(skin.text3),
                  );
                  final sortBar = _InlineSortBar(
                    value: sort,
                    onChanged: onSortChanged,
                  );
                  final viewToggle = _ViewModeToggle(
                    mode: viewMode,
                    onChanged: onViewModeChanged,
                  );
                  final foldBtn = _FilterFoldButton(
                    expanded: filtersExpanded,
                    activeCount: activeFilterCount,
                    onTap: onToggleFilters,
                  );
                  if (compact) {
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            searchField,
                            const SizedBox(width: 12),
                            countBadge,
                            if (hasAnyFilter) ...[
                              const SizedBox(width: 10),
                              DesktopLink(
                                label: l10n.desktopReaderClearFilters,
                                trailing: false,
                                onPressed: onClearFilters,
                              ),
                            ],
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [sortBar, viewToggle, foldBtn],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      searchField,
                      const SizedBox(width: 14),
                      countBadge,
                      if (hasAnyFilter) ...[
                        const SizedBox(width: 12),
                        DesktopLink(
                          label: l10n.desktopReaderClearFilters,
                          trailing: false,
                          onPressed: onClearFilters,
                        ),
                      ],
                      const Spacer(),
                      sortBar,
                      const SizedBox(width: 10),
                      viewToggle,
                      const SizedBox(width: 8),
                      foldBtn,
                    ],
                  );
                },
              ),
            ),
            // 可折叠结构化多维筛选矩阵（状态 / 类型 / 地区 / 年份）。
            AnimatedSize(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              alignment: Alignment.topCenter,
              child:
                  filtersExpanded
                      ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Divider(height: 1, color: skin.line),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _FacetRow(
                                  label: l10n.desktopMoviesFacetStatus,
                                  children: [
                                    for (final option in statusOptions)
                                      _IndexFilterItem(
                                        label: option.$2,
                                        selected: status == option.$1,
                                        onTap: () => onStatusChanged(option.$1),
                                      ),
                                  ],
                                ),
                                if (genres.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  _FacetRow(
                                    label: l10n.desktopMoviesFacetGenre,
                                    children: [
                                      _IndexFilterItem(
                                        label: l10n.desktopFilterAll,
                                        selected: genre == null,
                                        onTap: () => onGenreChanged(null),
                                      ),
                                      for (final itemGenre in genres.take(16))
                                        _IndexFilterItem(
                                          label: itemGenre,
                                          selected: genre == itemGenre,
                                          onTap:
                                              () => onGenreChanged(
                                                genre == itemGenre
                                                    ? null
                                                    : itemGenre,
                                              ),
                                        ),
                                    ],
                                  ),
                                ],
                                if (countries.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  _FacetRow(
                                    label: l10n.desktopMoviesFacetRegion,
                                    children: [
                                      _IndexFilterItem(
                                        label: l10n.desktopFilterAll,
                                        selected: country == null,
                                        onTap: () => onCountryChanged(null),
                                      ),
                                      for (final itemCountry in countries)
                                        _IndexFilterItem(
                                          label: itemCountry,
                                          selected: country == itemCountry,
                                          onTap:
                                              () => onCountryChanged(
                                                country == itemCountry
                                                    ? null
                                                    : itemCountry,
                                              ),
                                        ),
                                    ],
                                  ),
                                ],
                                if (yearOptions.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  _FacetRow(
                                    label: l10n.desktopMoviesFacetYear,
                                    children: [
                                      _IndexFilterItem(
                                        label: l10n.desktopFilterAll,
                                        selected: yearKey == null,
                                        onTap: () => onYearChanged(null),
                                      ),
                                      for (final option in yearOptions)
                                        _IndexFilterItem(
                                          label: option.label,
                                          selected: yearKey == option.key,
                                          onTap:
                                              () => onYearChanged(
                                                yearKey == option.key
                                                    ? null
                                                    : option.key,
                                              ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      )
                      : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacetRow extends StatelessWidget {
  const _FacetRow({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 48,
          child: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.caption(skin.text3),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Wrap(spacing: 4, runSpacing: 4, children: children)),
      ],
    );
  }
}

/// 无边框编辑级筛选选项（未选中保持通透文字态，仅悬停微亮、选中亮轻柔主题底）。
class _IndexFilterItem extends StatelessWidget {
  const _IndexFilterItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color:
                    selected
                        ? skin.accentWash(skin.isDark ? 0.18 : 0.14)
                        : (hovered ? skin.raise2 : Colors.transparent),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                label,
                style: DesktopType.dense(
                  selected ? skin.accent : (hovered ? skin.text : skin.text2),
                ).copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ),
    );
  }
}

/// 轻量化行内排序条（最近 / 评分 / 年份 / 名称），替代笨重的下拉选择框。
class _InlineSortBar extends StatelessWidget {
  const _InlineSortBar({required this.value, required this.onChanged});

  final _MoviesSort value;
  final ValueChanged<_MoviesSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final labels = <_MoviesSort, String>{
      _MoviesSort.recent: l10n.desktopSortRecent,
      _MoviesSort.rating: l10n.desktopSortRating,
      _MoviesSort.year: l10n.desktopSortYear,
      _MoviesSort.title: l10n.desktopMoviesSortTitle,
    };
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        border: Border.all(color: skin.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in _MoviesSort.values)
            _InlineSortBtn(
              label: labels[item] ?? '',
              selected: item == value,
              onTap: () => onChanged(item),
            ),
        ],
      ),
    );
  }
}

class _InlineSortBtn extends StatelessWidget {
  const _InlineSortBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 11),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color:
                    selected
                        ? skin.accentWash(skin.isDark ? 0.20 : 0.15)
                        : (hovered ? skin.raise2 : Colors.transparent),
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
              ),
              child: Text(
                label,
                style: DesktopType.caption(
                  selected ? skin.accent : (hovered ? skin.text : skin.text2),
                ).copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ),
    );
  }
}

class _FilterFoldButton extends StatelessWidget {
  const _FilterFoldButton({
    required this.expanded,
    required this.activeCount,
    required this.onTap,
  });

  final bool expanded;
  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final highlighted = activeCount > 0;
    return DesktopHover(
      cursor: SystemMouseCursors.click,
      builder:
          (context, hovered) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color:
                    highlighted
                        ? skin.accentWash(skin.isDark ? 0.18 : 0.14)
                        : (hovered ? skin.raise2 : skin.raise),
                borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
                border: Border.all(
                  color:
                      highlighted
                          ? skin.accent.withValues(alpha: 0.42)
                          : (hovered ? skin.line2 : skin.line),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    DesktopIcons.filter,
                    size: 14,
                    color: highlighted ? skin.accent : skin.text2,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    activeCount > 0
                        ? '${l10n.desktopMoviesToggleFilters} · $activeCount'
                        : l10n.desktopMoviesToggleFilters,
                    style: DesktopType.caption(
                      highlighted ? skin.accent : skin.text2,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    expanded ? DesktopIcons.chevUp : DesktopIcons.chevDown,
                    size: 15,
                    color: highlighted ? skin.accent : skin.text3,
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.mode, required this.onChanged});

  final _MoviesViewMode mode;
  final ValueChanged<_MoviesViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        border: Border.all(color: skin.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ViewModeBtn(
            icon: DesktopIcons.grid,
            tooltip: l10n.desktopMoviesViewPoster,
            selected: mode == _MoviesViewMode.posters,
            onTap: () => onChanged(_MoviesViewMode.posters),
          ),
          _ViewModeBtn(
            icon: DesktopIcons.list,
            tooltip: l10n.desktopMoviesViewShowcase,
            selected: mode == _MoviesViewMode.showcase,
            onTap: () => onChanged(_MoviesViewMode.showcase),
          ),
        ],
      ),
    );
  }
}

class _ViewModeBtn extends StatelessWidget {
  const _ViewModeBtn({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Tooltip(
      message: tooltip,
      child: DesktopHover(
        cursor: SystemMouseCursors.click,
        builder:
            (context, hovered) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                width: 30,
                height: 26,
                decoration: BoxDecoration(
                  color:
                      selected
                          ? skin.accent
                          : (hovered ? skin.raise2 : Colors.transparent),
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusPill,
                  ),
                ),
                child: Icon(
                  icon,
                  size: 15,
                  color: selected ? skin.accentInk : skin.text2,
                ),
              ),
            ),
      ),
    );
  }
}

/// 纯净角标胶囊（用于海报/宽卡左上角或右上角 4K / 连载中标识）。
class _CardOverlayBadge extends StatelessWidget {
  const _CardOverlayBadge({
    required this.label,
    this.accent = false,
    this.accentColor,
  });

  final String label;
  final bool accent;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? DesktopSkin.of(context).accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: DesktopPalette.stageBlack.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPill),
        border: Border.all(
          color:
              accent
                  ? color.withValues(alpha: 0.52)
                  : Colors.white.withValues(alpha: 0.18),
        ),
      ),
      child: Text(
        label,
        style: DesktopType.nano(accent ? color : Colors.white),
      ),
    );
  }
}

int _libraryPosterColumns(double maxWidth) {
  const minTile = 176.0;
  const gap = 20.0;
  return ((maxWidth + gap) / (minTile + gap)).floor().clamp(2, 7);
}

/// 电影频道编辑级海报墙（对齐 Infuse / Apple TV+ / 豆瓣：纯净 2:3 封面在上，片名与元信息在下）。
class _LibraryMovieSliverGrid extends StatelessWidget {
  const _LibraryMovieSliverGrid({
    required this.items,
    required this.progressById,
  });

  final List<MovieVideoItem> items;
  final Map<String, double> progressById;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        const gap = 20.0;
        final columns = _libraryPosterColumns(constraints.crossAxisExtent);
        final tileWidth =
            (constraints.crossAxisExtent - gap * (columns - 1)) / columns;
        final posterHeight = tileWidth * 1.5;
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: gap,
              mainAxisSpacing: 24,
              mainAxisExtent: posterHeight + 54,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) => RepaintBoundary(
                  child: _LibraryMoviePosterCard(
                    item: items[index],
                    progress: progressById[items[index].id] ?? 0,
                  ),
                ),
          ),
        );
      },
    );
  }
}

/// 剧集 / 动漫频道编辑级海报墙（纯净 2:3 封面在上，剧名与年份/类型在下）。
class _LibrarySeriesSliverGrid extends StatelessWidget {
  const _LibrarySeriesSliverGrid({
    required this.items,
    required this.progressBySeriesId,
  });

  final List<MovieSeries> items;
  final Map<String, double> progressBySeriesId;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        const gap = 20.0;
        final columns = _libraryPosterColumns(constraints.crossAxisExtent);
        final tileWidth =
            (constraints.crossAxisExtent - gap * (columns - 1)) / columns;
        final posterHeight = tileWidth * 1.5;
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: gap,
              mainAxisSpacing: 24,
              mainAxisExtent: posterHeight + 54,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) => RepaintBoundary(
                  child: _LibrarySeriesPosterCard(
                    series: items[index],
                    progress: progressBySeriesId[items[index].id] ?? 0,
                  ),
                ),
          ),
        );
      },
    );
  }
}

class _LibraryMoviePosterCard extends ConsumerStatefulWidget {
  const _LibraryMoviePosterCard({required this.item, required this.progress});

  final MovieVideoItem item;
  final double progress;

  @override
  ConsumerState<_LibraryMoviePosterCard> createState() =>
      _LibraryMoviePosterCardState();
}

class _LibraryMoviePosterCardState
    extends ConsumerState<_LibraryMoviePosterCard> {
  bool _hovered = false;

  void _openContextMenu(BuildContext context, Offset position) {
    final l10n = AppLocalizations.of(context);
    final item = widget.item;
    final saved = ref
        .read(movieWatchlistProvider)
        .any((entry) => entry.id == item.id);
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed: () => desktopPush(context, DesktopRoutes.moviePlay(item.id)),
      ),
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed: () => desktopPush(context, movieDetailRoute(item)),
      ),
      DesktopMenuItem(
        label: l10n.desktopMoviesEditDetails,
        icon: DesktopIcons.edit,
        onPressed:
            () => unawaited(showDesktopMovieMetadataDialog(context, item)),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label:
            saved
                ? l10n.desktopMoviesRemoveWatchlist
                : l10n.desktopMoviesAddWatchlist,
        icon: saved ? DesktopIcons.bookmarkFilled : DesktopIcons.bookmark,
        onPressed: () => unawaited(_toggleMovieWatchlist(context, ref, item)),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final item = widget.item;
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final metaParts = <String>[
      if (item.releaseDate != null) '${item.releaseDate!.year}',
      if (item.runtimeSeconds != null && item.runtimeSeconds! > 0)
        _runtime(item.runtimeSeconds!),
      ...normalizeVideoGenres(item.genres, preferZh: preferZh).take(2),
    ];
    final radius = BorderRadius.circular(12);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => desktopPush(context, movieDetailRoute(item)),
        onSecondaryTapDown:
            (details) => _openContextMenu(context, details.globalPosition),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                decoration: BoxDecoration(
                  color: skin.raise,
                  borderRadius: radius,
                  boxShadow:
                      _hovered
                          ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.34),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                              spreadRadius: -8,
                            ),
                          ]
                          : null,
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color:
                        _hovered
                            ? skin.accent.withValues(alpha: 0.78)
                            : skin.line,
                    width: _hovered ? 1.5 : 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _hovered ? 1.035 : 1.0,
                      duration: DesktopMotion.of(
                        context,
                        DesktopMotion.cardSlide,
                      ),
                      curve: DesktopMotion.ease,
                      child: DesktopCover(
                        url: item.posterImageUrl ?? item.backdropImageUrl,
                        fallbackIcon: DesktopIcons.film,
                        cacheKey: 'desktop-movie-lib:${item.id}',
                        cacheWidth: 420,
                        cacheHeight: 630,
                      ),
                    ),
                    DesktopHoverPreview(
                      active: _hovered,
                      imageUrl: item.backdropImageUrl ?? item.posterImageUrl,
                      videoItemId: item.id,
                      durationSeconds: item.runtimeSeconds,
                    ),
                    if (item.rating != null)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: _DarkFrostedRatingChip(rating: item.rating!),
                      ),
                    if (_isMovie4k(item))
                      Positioned(
                        top: 10,
                        right: 10,
                        child: _CardOverlayBadge(
                          label: '4K',
                          accent: true,
                          accentColor: skin.accent,
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: _HoverCardPlay(
                        visible: _hovered,
                        label: l10n.desktopPlayTitle(item.title),
                        onTap:
                            () => desktopPush(
                              context,
                              DesktopRoutes.moviePlay(item.id),
                            ),
                      ),
                    ),
                    if (widget.progress > 0.01)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: widget.progress.clamp(0.0, 1.0),
                          minHeight: 3,
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          color: skin.accent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.rowTitle(
                tone.text,
              ).copyWith(shadows: tone.textShadows),
            ),
            const SizedBox(height: 3),
            Text(
              metaParts.isEmpty ? l10n.videoHeroMovie : metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.caption(
                tone.text3,
              ).copyWith(shadows: tone.textShadows),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibrarySeriesPosterCard extends ConsumerStatefulWidget {
  const _LibrarySeriesPosterCard({
    required this.series,
    required this.progress,
  });

  final MovieSeries series;
  final double progress;

  @override
  ConsumerState<_LibrarySeriesPosterCard> createState() =>
      _LibrarySeriesPosterCardState();
}

class _LibrarySeriesPosterCardState
    extends ConsumerState<_LibrarySeriesPosterCard> {
  bool _hovered = false;

  void _openContextMenu(BuildContext context, Offset position) {
    final l10n = AppLocalizations.of(context);
    final series = widget.series;
    final fav =
        ref.read(seriesFavoriteProvider(series.id)).asData?.value ??
        series.isFavorite;
    ref.read(desktopShellProvider.notifier).openMenu(position, [
      DesktopMenuItem(
        label: l10n.desktopPlay,
        icon: DesktopIcons.play,
        onPressed: () => unawaited(runDesktopSeriesPlay(context, ref, series)),
      ),
      DesktopMenuItem(
        label: l10n.desktopOpenDetails,
        icon: DesktopIcons.info,
        onPressed: () => desktopPush(context, '/video/series/${series.id}'),
      ),
      DesktopMenuItem(
        label: l10n.desktopMoviesEditDetails,
        icon: DesktopIcons.edit,
        onPressed:
            () => unawaited(
              showDesktopSeriesMetadataDialog(context, ref, series),
            ),
      ),
      const DesktopMenuItem.separator(),
      DesktopMenuItem(
        label: l10n.videoFavorite,
        icon: fav ? DesktopIcons.heartFilled : DesktopIcons.heart,
        onPressed:
            () => unawaited(
              runDesktopSeriesToggleFavorite(
                context,
                ref,
                series,
                currentFavorite: fav,
              ),
            ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final series = widget.series;
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final metaParts = <String>[
      if (series.firstAirDate != null) '${series.firstAirDate!.year}',
      ...normalizeVideoGenres(series.genres, preferZh: preferZh).take(2),
    ];
    final ongoing = _isSeriesOngoing(series);
    final radius = BorderRadius.circular(12);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => desktopPush(context, '/video/series/${series.id}'),
        onSecondaryTapDown:
            (details) => _openContextMenu(context, details.globalPosition),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: AnimatedContainer(
                duration: DesktopMotion.of(context, DesktopMotion.fast),
                decoration: BoxDecoration(
                  color: skin.raise,
                  borderRadius: radius,
                  boxShadow:
                      _hovered
                          ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.34),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                              spreadRadius: -8,
                            ),
                          ]
                          : null,
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(
                    color:
                        _hovered
                            ? skin.accent.withValues(alpha: 0.78)
                            : skin.line,
                    width: _hovered ? 1.5 : 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _hovered ? 1.035 : 1.0,
                      duration: DesktopMotion.of(
                        context,
                        DesktopMotion.cardSlide,
                      ),
                      curve: DesktopMotion.ease,
                      child: DesktopCover(
                        url: series.posterImageUrl ?? series.backdropImageUrl,
                        fallbackIcon: DesktopIcons.film,
                        cacheKey: 'desktop-series-lib:${series.id}',
                        cacheWidth: 420,
                        cacheHeight: 630,
                      ),
                    ),
                    DesktopHoverPreview(
                      active: _hovered,
                      imageUrl:
                          series.backdropImageUrl ?? series.posterImageUrl,
                      seriesId: series.id,
                    ),
                    if (series.rating != null)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: _DarkFrostedRatingChip(rating: series.rating!),
                      ),
                    if (ongoing)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: _CardOverlayBadge(
                          label: l10n.desktopMoviesFilterOngoing,
                          accent: true,
                          accentColor: skin.accent,
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: _HoverCardPlay(
                        visible: _hovered,
                        label: l10n.desktopPlayTitle(series.title),
                        onTap:
                            () => unawaited(
                              runDesktopSeriesPlay(context, ref, series),
                            ),
                      ),
                    ),
                    if (widget.progress > 0.01)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: LinearProgressIndicator(
                          value: widget.progress.clamp(0.0, 1.0),
                          minHeight: 3,
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          color: skin.accent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              series.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.rowTitle(
                tone.text,
              ).copyWith(shadows: tone.textShadows),
            ),
            const SizedBox(height: 3),
            Text(
              metaParts.isEmpty
                  ? l10n.videoSectionSeries
                  : metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesktopType.caption(
                tone.text3,
              ).copyWith(shadows: tone.textShadows),
            ),
          ],
        ),
      ),
    );
  }
}

int _showcaseGridColumns(double maxWidth) {
  if (maxWidth >= 1460) return 3;
  if (maxWidth >= 740) return 2;
  return 1;
}

/// 电影 16:9 剧照宽卡陈列视图。
class _ShowcaseMovieSliverGrid extends StatelessWidget {
  const _ShowcaseMovieSliverGrid({
    required this.items,
    required this.progressById,
  });

  final List<MovieVideoItem> items;
  final Map<String, double> progressById;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _showcaseGridColumns(constraints.crossAxisExtent);
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 18,
              mainAxisSpacing: 18,
              mainAxisExtent: 292,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) => RepaintBoundary(
                  child: _ShowcaseMovieCard(
                    item: items[index],
                    progress: progressById[items[index].id] ?? 0,
                  ),
                ),
          ),
        );
      },
    );
  }
}

class _ShowcaseSeriesSliverGrid extends StatelessWidget {
  const _ShowcaseSeriesSliverGrid({
    required this.items,
    required this.progressBySeriesId,
  });

  final List<MovieSeries> items;
  final Map<String, double> progressBySeriesId;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = _showcaseGridColumns(constraints.crossAxisExtent);
        return SliverPadding(
          padding: const EdgeInsets.only(bottom: DesktopMetrics.sectionGap + 8),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 18,
              mainAxisSpacing: 18,
              mainAxisExtent: 292,
            ),
            itemCount: items.length,
            itemBuilder:
                (context, index) => RepaintBoundary(
                  child: _ShowcaseSeriesCard(
                    series: items[index],
                    progress: progressBySeriesId[items[index].id] ?? 0,
                  ),
                ),
          ),
        );
      },
    );
  }
}

class _ShowcaseMovieCard extends ConsumerStatefulWidget {
  const _ShowcaseMovieCard({required this.item, required this.progress});

  final MovieVideoItem item;
  final double progress;

  @override
  ConsumerState<_ShowcaseMovieCard> createState() => _ShowcaseMovieCardState();
}

class _ShowcaseMovieCardState extends ConsumerState<_ShowcaseMovieCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final item = widget.item;
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final genres = normalizeVideoGenres(item.genres, preferZh: preferZh);
    final countries =
        extractVideoEditorialMeta(item.metadata, preferZh: preferZh).countries;
    final metaParts = <String>[
      if (item.releaseDate != null) '${item.releaseDate!.year}',
      if (countries.isNotEmpty) countries.first,
      if (item.runtimeSeconds != null && item.runtimeSeconds! > 0)
        _runtime(item.runtimeSeconds!),
      ...genres.take(2),
    ];
    final synopsis = (item.overview ?? '').trim();

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => desktopPush(context, movieDetailRoute(item)),
        child: _ShowcaseCardFrame(
          hovered: _hovered,
          art: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                scale: _hovered ? 1.04 : 1.0,
                duration: DesktopMotion.of(context, DesktopMotion.cardSlide),
                curve: DesktopMotion.ease,
                child: DesktopCover(
                  url: item.backdropImageUrl ?? item.posterImageUrl,
                  fallbackIcon: DesktopIcons.film,
                  cacheKey: 'desktop-movie-showcase:${item.id}',
                  cacheWidth: 760,
                ),
              ),
              DesktopHoverPreview(
                active: _hovered,
                imageUrl: item.backdropImageUrl ?? item.posterImageUrl,
                videoItemId: item.id,
                durationSeconds: item.runtimeSeconds,
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.16),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.64),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
              if (item.rating != null)
                Positioned(
                  left: 12,
                  top: 10,
                  child: _DarkFrostedRatingChip(rating: item.rating!),
                ),
              if (_isMovie4k(item))
                Positioned(
                  right: 12,
                  top: 10,
                  child: _CardOverlayBadge(
                    label: '4K',
                    accent: true,
                    accentColor: skin.accent,
                  ),
                ),
              Positioned(
                right: 12,
                bottom: 10,
                child: _HoverCardPlay(
                  visible: _hovered,
                  label: l10n.desktopPlayTitle(item.title),
                  onTap:
                      () => desktopPush(
                        context,
                        DesktopRoutes.moviePlay(item.id),
                      ),
                ),
              ),
              if (widget.progress > 0.01)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: widget.progress.clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    color: skin.accent,
                  ),
                ),
            ],
          ),
          title: item.title,
          meta: metaParts.join(' · '),
          synopsis: synopsis,
        ),
      ),
    );
  }
}

class _ShowcaseSeriesCard extends ConsumerStatefulWidget {
  const _ShowcaseSeriesCard({required this.series, required this.progress});

  final MovieSeries series;
  final double progress;

  @override
  ConsumerState<_ShowcaseSeriesCard> createState() =>
      _ShowcaseSeriesCardState();
}

class _ShowcaseSeriesCardState extends ConsumerState<_ShowcaseSeriesCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final series = widget.series;
    final preferZh = Localizations.localeOf(
      context,
    ).languageCode.toLowerCase().startsWith('zh');
    final genres = normalizeVideoGenres(series.genres, preferZh: preferZh);
    final editorial = extractVideoEditorialMeta(
      series.metadata,
      preferZh: preferZh,
    );
    final metaParts = <String>[
      if (series.firstAirDate != null) '${series.firstAirDate!.year}',
      if (editorial.countries.isNotEmpty) editorial.countries.first,
      ...genres.take(2),
    ];
    final synopsis = (series.overview ?? '').trim();
    final ongoing = _isSeriesOngoing(series);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => desktopPush(context, '/video/series/${series.id}'),
        child: _ShowcaseCardFrame(
          hovered: _hovered,
          art: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedScale(
                scale: _hovered ? 1.04 : 1.0,
                duration: DesktopMotion.of(context, DesktopMotion.cardSlide),
                curve: DesktopMotion.ease,
                child: DesktopCover(
                  url: series.backdropImageUrl ?? series.posterImageUrl,
                  fallbackIcon: DesktopIcons.film,
                  cacheKey: 'desktop-series-showcase:${series.id}',
                  cacheWidth: 760,
                ),
              ),
              DesktopHoverPreview(
                active: _hovered,
                imageUrl: series.backdropImageUrl ?? series.posterImageUrl,
                seriesId: series.id,
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.16),
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.64),
                      ],
                      stops: const [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
              if (series.rating != null)
                Positioned(
                  left: 12,
                  top: 10,
                  child: _DarkFrostedRatingChip(rating: series.rating!),
                ),
              if ((editorial.statusLabel ?? '').isNotEmpty)
                Positioned(
                  right: 12,
                  top: 10,
                  child: _CardOverlayBadge(
                    label: editorial.statusLabel!,
                    accent: ongoing,
                    accentColor: skin.accent,
                  ),
                ),
              Positioned(
                right: 12,
                bottom: 10,
                child: _HoverCardPlay(
                  visible: _hovered,
                  label: l10n.desktopPlayTitle(series.title),
                  onTap:
                      () =>
                          unawaited(runDesktopSeriesPlay(context, ref, series)),
                ),
              ),
              if (widget.progress > 0.01)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: widget.progress.clamp(0.0, 1.0),
                    minHeight: 3,
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    color: skin.accent,
                  ),
                ),
            ],
          ),
          title: series.title,
          meta: metaParts.join(' · '),
          synopsis: synopsis,
        ),
      ),
    );
  }
}

class _ShowcaseCardFrame extends StatelessWidget {
  const _ShowcaseCardFrame({
    required this.hovered,
    required this.art,
    required this.title,
    required this.meta,
    required this.synopsis,
  });

  final bool hovered;
  final Widget art;
  final String title;
  final String meta;
  final String synopsis;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final radius = BorderRadius.circular(14);
    return DesktopDetailPanel(
      padding: EdgeInsets.zero,
      radius: 14,
      child: AnimatedContainer(
        duration: DesktopMotion.of(context, DesktopMotion.fast),
        decoration: BoxDecoration(borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color:
                hovered
                    ? skin.accent.withValues(alpha: 0.72)
                    : Colors.transparent,
            width: hovered ? 1.4 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRect(child: SizedBox(height: 168, child: art)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 11, 15, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.rowTitle(skin.text),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DesktopType.nano(skin.text3),
                      ),
                    ],
                    if (synopsis.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(
                          synopsis,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DesktopType.caption(
                            skin.text2,
                          ).copyWith(height: 1.42),
                        ),
                      ),
                    ],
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
