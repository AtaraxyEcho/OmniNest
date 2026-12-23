part of 'desktop_reader_page.dart';

/// 书库视图（样例 `Reader.tsx` 的 Library）：搜索 + 标签 + 排序 + 网格/列表。
enum _ReaderSort { recent, title, author, progress, added }

enum _ReaderType { all, books, comics }

class _ReaderLibraryQueryResult {
  const _ReaderLibraryQueryResult({
    required this.visible,
    required this.genres,
  });

  final List<ReaderItem> visible;
  final List<String> genres;
}

_ReaderLibraryQueryResult _buildReaderLibraryQuery({
  required List<ReaderItem> items,
  required String searchText,
  required DesktopReaderFilter status,
  required _ReaderType type,
  required String? genre,
  required _ReaderSort sort,
}) {
  final needle = searchText.trim().toLowerCase();
  final typedItems = items
      .where((item) {
        final comic = item.isDisplayedAsComic;
        return switch (type) {
          _ReaderType.all => true,
          _ReaderType.books => !comic,
          _ReaderType.comics => comic,
        };
      })
      .toList(growable: false);
  final genres =
      <String>{
          for (final item in typedItems)
            ...?item.genres?.where((g) => g.trim().isNotEmpty),
        }.toList()
        ..sort();

  final visible =
      typedItems.where((item) {
        final progress = normalizeReaderProgressPercent(item.progressPercent);
        final matchesStatus = switch (status) {
          DesktopReaderFilter.all => true,
          DesktopReaderFilter.inProgress => progress > 0 && progress < 90,
          DesktopReaderFilter.finished => progress >= 90,
          DesktopReaderFilter.unread => progress <= 0,
        };
        if (!matchesStatus) {
          return false;
        }
        if (genre != null && !(item.genres ?? const []).contains(genre)) {
          return false;
        }
        if (needle.isEmpty) {
          return true;
        }
        return '${item.title} ${item.authorName ?? ''} ${item.seriesName ?? ''} ${item.description ?? ''} ${(item.genres ?? const <String>[]).join(' ')}'
            .toLowerCase()
            .contains(needle);
      }).toList();

  visible.sort((a, b) {
    return switch (sort) {
      _ReaderSort.recent => (b.updatedAt ?? DateTime(0)).compareTo(
        a.updatedAt ?? DateTime(0),
      ),
      _ReaderSort.title => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
      _ReaderSort.author => (a.authorName ?? '').toLowerCase().compareTo(
        (b.authorName ?? '').toLowerCase(),
      ),
      _ReaderSort.progress => normalizeReaderProgressPercent(
        b.progressPercent,
      ).compareTo(normalizeReaderProgressPercent(a.progressPercent)),
      _ReaderSort.added => (b.createdAt ?? DateTime(0)).compareTo(
        a.createdAt ?? DateTime(0),
      ),
    };
  });

  return _ReaderLibraryQueryResult(visible: visible, genres: genres);
}

/// 书库顶部吸顶筛选/排序/视图切换栏（样例 `Reader.tsx:153-165` 的 `<StickyBar>`）。
class _ReaderLibraryStickyBar extends StatelessWidget {
  const _ReaderLibraryStickyBar({
    required this.search,
    required this.type,
    required this.sort,
    required this.grid,
    required this.status,
    required this.genre,
    required this.genres,
    required this.visibleCount,
    required this.hasActiveFilters,
    required this.onSearchChanged,
    required this.onTypeChanged,
    required this.onSortChanged,
    required this.onGridChanged,
    required this.onStatus,
    required this.onGenre,
    required this.onClearFilters,
  });

  final TextEditingController search;
  final _ReaderType type;
  final _ReaderSort sort;
  final bool grid;
  final DesktopReaderFilter status;
  final String? genre;
  final List<String> genres;
  final int visibleCount;
  final bool hasActiveFilters;
  final VoidCallback onSearchChanged;
  final ValueChanged<_ReaderType> onTypeChanged;
  final ValueChanged<_ReaderSort> onSortChanged;
  final ValueChanged<bool> onGridChanged;
  final ValueChanged<DesktopReaderFilter> onStatus;
  final ValueChanged<String?> onGenre;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final onCard = DesktopSurfaceContext.isOnCardSurface(context);
    final tone =
        onCard ? null : DesktopCanvasTextTone.of(context, topZone: true);
    final sortLabels = <_ReaderSort, String>{
      _ReaderSort.recent: l10n.desktopReaderSortRecent,
      _ReaderSort.title: l10n.desktopSortTitle,
      _ReaderSort.author: l10n.desktopSortAuthor,
      _ReaderSort.progress: l10n.desktopSortProgress,
      _ReaderSort.added: l10n.desktopSortAdded,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, barConstraints) {
              final searchField = DesktopTextField(
                keyName: 'desktop-reader-search',
                controller: search,
                hint: l10n.desktopReaderSearchHint,
                prefixIcon: DesktopIcons.search,
                width: barConstraints.maxWidth < 920 ? 220 : 280,
                height: 36,
                onChanged: (_) => onSearchChanged(),
              );
              final typeSeg = DesktopSeg<_ReaderType>(
                options: _ReaderType.values,
                value: type,
                small: true,
                labelOf:
                    (value) => switch (value) {
                      _ReaderType.all => l10n.desktopFilterAll,
                      _ReaderType.books => l10n.readerSegmentBooks,
                      _ReaderType.comics => l10n.readerSegmentComics,
                    },
                onChanged: onTypeChanged,
              );
              final sortGroup = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.desktopReaderSortLabel,
                    style: DesktopType.caption(
                      tone?.text3 ?? skin.text3,
                    ).copyWith(shadows: tone?.textShadows),
                  ),
                  const SizedBox(width: 8),
                  DesktopSelect<_ReaderSort>(
                    value: sort,
                    width: 148,
                    height: 36,
                    variant: DesktopSelectVariant.small,
                    options: [
                      for (final value in _ReaderSort.values)
                        DesktopSelectOption(
                          value: value,
                          label: sortLabels[value] ?? '',
                        ),
                    ],
                    onChanged: onSortChanged,
                  ),
                ],
              );
              final viewToggle = _LibraryViewToggle(
                isGrid: grid,
                gridTooltip: l10n.desktopFilesGridView,
                listTooltip: l10n.desktopFilesListView,
                onChanged: onGridChanged,
              );
              if (barConstraints.maxWidth < 920) {
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [searchField, typeSeg, sortGroup, viewToggle],
                );
              }
              return Row(
                children: [
                  searchField,
                  const SizedBox(width: 12),
                  typeSeg,
                  const Spacer(),
                  sortGroup,
                  const SizedBox(width: 10),
                  viewToggle,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final filterStatus in DesktopReaderFilter.values)
                DesktopChipButton(
                  soft: true,
                  label: switch (filterStatus) {
                    DesktopReaderFilter.all => l10n.desktopFilterAll,
                    DesktopReaderFilter.inProgress =>
                      l10n.desktopFilterInProgress,
                    DesktopReaderFilter.finished => l10n.desktopFilterFinished,
                    DesktopReaderFilter.unread => l10n.desktopFilterUnread,
                  },
                  selected: status == filterStatus,
                  onTap: () => onStatus(filterStatus),
                ),
              if (genres.isNotEmpty) ...[
                Container(
                  width: 1,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  color: skin.line,
                ),
                for (final itemGenre in genres.take(10))
                  DesktopChipButton(
                    label: itemGenre,
                    selected: genre == itemGenre,
                    onTap: () => onGenre(genre == itemGenre ? null : itemGenre),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          // 固定底行高度，避免切换「全部/图书/漫画」导致「清除筛选」显隐时吸顶栏高度跳变。
          SizedBox(
            height: 28,
            child: Row(
              children: [
                Text(
                  l10n.desktopReaderTitleCount(visibleCount),
                  style: DesktopType.caption(
                    tone?.text3 ?? skin.text3,
                  ).copyWith(shadows: tone?.textShadows),
                ),
                const Spacer(),
                if (hasActiveFilters)
                  DesktopLink(
                    label: l10n.desktopReaderClearFilters,
                    trailing: false,
                    onPressed: onClearFilters,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 书架/书库正文 Sliver 组：网格态走 `SliverGrid.builder`，列表态走 `SliverList.builder`，
/// 避免百本以上藏书全量展开造成滚动卡顿。
List<Widget> _buildReaderLibrarySlivers({
  required BuildContext context,
  required _ReaderLibraryQueryResult query,
  required bool loadingMore,
  required bool grid,
  required bool bookshelf,
  required bool bookshelfEmpty,
  required bool foldSeries,
  required VoidCallback onBrowse,
  required ValueChanged<ReaderItem> onOpen,
  required ValueChanged<ReaderItem> onRead,
}) {
  final l10n = AppLocalizations.of(context);
  final tone = DesktopCanvasTextTone.of(context);
  final visible = query.visible;

  final slivers = <Widget>[
    const SliverToBoxAdapter(child: SizedBox(height: 14)),
  ];
  if (visible.isEmpty && bookshelf && bookshelfEmpty) {
    slivers.add(
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Column(
            children: [
              Text(
                l10n.readerShelfEmpty,
                style: DesktopType.medium(
                  tone.text2,
                ).copyWith(shadows: tone.textShadows),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              DesktopButton(
                label: l10n.readerGoToLibrary,
                icon: DesktopIcons.book,
                variant: DesktopButtonVariant.soft,
                onPressed: onBrowse,
              ),
            ],
          ),
        ),
      ),
    );
  } else if (visible.isEmpty) {
    slivers.add(
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 70),
          child: Center(
            child: Text(
              l10n.desktopReaderEmpty,
              style: DesktopType.medium(
                tone.text3,
              ).copyWith(shadows: tone.textShadows),
            ),
          ),
        ),
      ),
    );
  } else if (grid) {
    final groups =
        foldSeries
            ? groupReaderSeries(visible)
            : [
              for (final item in visible)
                ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]),
            ];
    slivers.add(
      SliverLayoutBuilder(
        builder: (context, constraints) {
          final target = (MediaQuery.sizeOf(context).width * 0.12).clamp(
            150.0,
            190.0,
          );
          final columns = ((constraints.crossAxisExtent + 26) / (target + 26))
              .floor()
              .clamp(2, 8);
          final width =
              (constraints.crossAxisExtent - (columns - 1) * 26) / columns;
          return SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 26,
              mainAxisSpacing: 30,
              mainAxisExtent: width * 1.5 + 88,
            ),
            itemCount: groups.length,
            itemBuilder: (context, index) {
              final group = groups[index];
              return RepaintBoundary(
                child: _BookCard(
                  item: group.item,
                  volumeCount: group.volumes.length,
                  onTap: () => onOpen(group.item),
                  onRead: () => onRead(group.item),
                ),
              );
            },
          );
        },
      ),
    );
  } else {
    slivers.add(
      SliverList.builder(
        itemCount: visible.length,
        itemBuilder:
            (context, i) => RepaintBoundary(
              child: _ReaderRow(
                item: visible[i],
                onTap: () => onOpen(visible[i]),
                onRead: () => onRead(visible[i]),
              ),
            ),
      ),
    );
  }
  if (loadingMore) {
    slivers.add(
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: DesktopSpinner(size: 20)),
        ),
      ),
    );
  }
  return slivers;
}

class _ReaderRow extends ConsumerWidget {
  const _ReaderRow({
    required this.item,
    required this.onTap,
    required this.onRead,
  });

  final ReaderItem item;
  final VoidCallback onTap;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final progress = normalizeReaderProgressPercent(item.progressPercent);
    return GestureDetector(
      onSecondaryTapDown:
          (details) => _openBookContextMenu(
            context: context,
            ref: ref,
            item: item,
            position: details.globalPosition,
            onOpen: onTap,
            onRead: onRead,
          ),
      child: DesktopHoverLift(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tone.onDarkBackdrop ? tone.hoverFill : skin.raise,
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
            border: Border.all(
              color: tone.onDarkBackdrop ? tone.hairline : skin.line,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: DesktopReaderBookCover(
                    itemId: item.id,
                    title: item.title,
                    author: item.authorName ?? '',
                    coverUrl: item.coverUrl,
                    isComic: item.isDisplayedAsComic,
                    readerType: item.readerType,
                    volumeNumber: item.volumeNumber,
                    compact: true,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.rowTitle(
                        tone.text,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.authorName ?? item.itemType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DesktopType.caption(
                        tone.text3,
                      ).copyWith(shadows: tone.textShadows),
                    ),
                  ],
                ),
              ),
              if (item.rating != null) ...[
                Icon(DesktopIcons.starFilled, size: 11, color: skin.warm),
                const SizedBox(width: 4),
                Text(
                  item.rating!.toStringAsFixed(1),
                  style: DesktopType.numeric(
                    tone.text3,
                  ).copyWith(shadows: tone.textShadows),
                ),
                const SizedBox(width: 18),
              ],
              SizedBox(
                width: 140,
                child: DesktopProgress(fraction: progress / 100),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 44,
                child: Text(
                  '${progress.round()}%',
                  textAlign: TextAlign.right,
                  style: DesktopType.numeric(
                    tone.text3,
                  ).copyWith(shadows: tone.textShadows),
                ),
              ),
              const SizedBox(width: 14),
              DesktopButton(
                label:
                    progress > 0 && progress < 90
                        ? AppLocalizations.of(context).readerContinueReading
                        : AppLocalizations.of(context).readerStartReading,
                icon: DesktopIcons.book,
                variant: DesktopButtonVariant.soft,
                onPressed: onRead,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1:1 样例 `.vtoggle`（desktop.css:454）：3px 内距、10px 圆角、两个 30×28 紧凑视图按钮。
class _LibraryViewToggle extends StatelessWidget {
  const _LibraryViewToggle({
    required this.isGrid,
    required this.gridTooltip,
    required this.listTooltip,
    required this.onChanged,
  });

  final bool isGrid;
  final String gridTooltip;
  final String listTooltip;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final tone = DesktopCanvasTextTone.of(context);
    final onWallpaper =
        DesktopShellScope.isBackdropActive(context) &&
        !DesktopSurfaceContext.isOnCardSurface(context) &&
        !LowPerfScope.isSolidSurface(context);
    final shellBg =
        onWallpaper
            ? (tone.onDarkBackdrop
                ? const Color(0x7A080C10)
                : const Color(0xC7FAFCF8))
            : skin.raise;
    final shellBorder =
        onWallpaper
            ? (tone.onDarkBackdrop
                ? Colors.white.withValues(alpha: 0.26)
                : const Color(0x2914201A))
            : skin.line;
    final activeBg =
        onWallpaper
            ? (tone.onDarkBackdrop
                ? Colors.white.withValues(alpha: 0.24)
                : Colors.white)
            : skin.raise3;
    final activeInk =
        onWallpaper
            ? (tone.onDarkBackdrop ? Colors.white : const Color(0xFF151C19))
            : skin.text;
    final idleInk =
        onWallpaper
            ? (tone.onDarkBackdrop
                ? Colors.white.withValues(alpha: 0.72)
                : const Color(0xFF36443C))
            : skin.text2;

    Widget btn({
      required IconData icon,
      required String tooltip,
      required bool active,
      required VoidCallback onTap,
    }) {
      return Tooltip(
        message: tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: MotionToken.reduced(
                context,
                const Duration(milliseconds: 200),
              ),
              curve: Curves.easeOutCubic,
              width: 30,
              height: 28,
              decoration: BoxDecoration(
                color: active ? activeBg : activeBg.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: 16,
                  color: active ? activeInk : idleInk,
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
        color: shellBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: shellBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(
            icon: DesktopIcons.grid,
            tooltip: gridTooltip,
            active: isGrid,
            onTap: () => onChanged(true),
          ),
          btn(
            icon: DesktopIcons.list,
            tooltip: listTooltip,
            active: !isGrid,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}
