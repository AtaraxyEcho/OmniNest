import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_category_normalizer.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_header.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_tiles.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_parse_feedback.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_series_group.dart';

enum _CatalogTypeTab { all, books, comics }

/// 移动端书库与书架共用全屏页面（1:1 复刻原型 `Reader.tsx` `.rl-page`）。
///
/// 书库（Book library）与书架（Bookshelf）共享同一套筛选、排序、多选、
/// 3/5 列纸封网格、发丝线列表与底部批量工具栏，仅在顶栏右动作、提示条与
/// 书架快捷操作上按 [isShelfPage] 区分。
class ReaderMobileCatalogView extends ConsumerStatefulWidget {
  const ReaderMobileCatalogView({
    required this.isShelfPage,
    required this.title,
    required this.allItems,
    required this.filteredItems,
    required this.view,
    required this.headerAction,
    required this.onBack,
    required this.onRefresh,
    required this.onSearch,
    required this.onStatus,
    required this.onType,
    required this.onGenre,
    required this.onSort,
    required this.onSelectLayout,
    required this.onClearFilters,
    required this.onOpenItem,
    required this.onToggleBookshelf,
    required this.onMarkReadSingle,
    required this.onMarkUnreadSingle,
    required this.onMarkSelectedRead,
    required this.onBulkShelfAction,
    this.onBulkAddToCollection,
    this.onBrowseLibrary,
    this.onOpenBookshelf,
    this.hasMore = false,
    this.loadingMore = false,
    this.onLoadMore,
    this.errorBanner,
    this.topBanner,
    super.key,
  });

  final bool isShelfPage;
  final String title;
  final List<ReaderItem> allItems;
  final List<ReaderItem> filteredItems;
  final ReaderBookshelfViewState view;
  final Widget headerAction;
  final VoidCallback onBack;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onSearch;
  final ValueChanged<ReaderShelfStatus> onStatus;
  final ValueChanged<String?> onType;
  final ValueChanged<String?> onGenre;
  final ValueChanged<ReaderShelfSort> onSort;
  final ValueChanged<ReaderShelfLayout> onSelectLayout;
  final VoidCallback onClearFilters;
  final ValueChanged<ReaderItem> onOpenItem;
  final Future<void> Function(ReaderItem item) onToggleBookshelf;
  final Future<void> Function(ReaderItem item) onMarkReadSingle;
  final Future<void> Function(ReaderItem item) onMarkUnreadSingle;
  final Future<void> Function(Set<String> itemIds) onMarkSelectedRead;
  final Future<void> Function(Set<String> itemIds) onBulkShelfAction;
  final Future<void> Function(Set<String> itemIds)? onBulkAddToCollection;
  final VoidCallback? onBrowseLibrary;
  final VoidCallback? onOpenBookshelf;
  final bool hasMore;
  final bool loadingMore;
  final VoidCallback? onLoadMore;
  final Widget? errorBanner;
  final Widget? topBanner;

  @override
  ConsumerState<ReaderMobileCatalogView> createState() =>
      _ReaderMobileCatalogViewState();
}

class _ReaderMobileCatalogViewState
    extends ConsumerState<ReaderMobileCatalogView> {
  final ScrollController _scrollController = ScrollController();
  late final TextEditingController _searchController;
  final Set<String> _selectedIds = <String>{};
  bool _selecting = false;
  bool _batchBusy = false;
  final ValueNotifier<double> _scrollProgress = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.view.search);
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ReaderMobileCatalogView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view.search != oldWidget.view.search &&
        _searchController.text != widget.view.search) {
      _searchController.text = widget.view.search;
    }
    if (oldWidget.isShelfPage != widget.isShelfPage) {
      _selecting = false;
      _selectedIds.clear();
      _scrollProgress.value = 0.0;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _scrollProgress.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final next = MobileScrolledBarChrome.ramp(
      _scrollController.offset,
      start: 0,
      end: 40,
    );
    if ((next - _scrollProgress.value).abs() > 0.002) {
      _scrollProgress.value = next;
    }
  }

  void _toggleSelectionMode() {
    setState(() {
      _selecting = !_selecting;
      _selectedIds.clear();
    });
  }

  void _toggleItemSelection(String itemId) {
    setState(() {
      if (!_selectedIds.add(itemId)) {
        _selectedIds.remove(itemId);
      }
    });
  }

  void _toggleGroupSelection(ReaderSeriesGroup group) {
    setState(() {
      final ids = group.volumes.map((e) => e.id).toSet();
      final allPicked = ids.every(_selectedIds.contains);
      if (allPicked) {
        _selectedIds.removeAll(ids);
      } else {
        _selectedIds.addAll(ids);
      }
    });
  }

  void _toggleSelectAll(List<ReaderItem> visible) {
    final visibleIds = visible.map((e) => e.id).toSet();
    final allPicked =
        visibleIds.isNotEmpty && visibleIds.every(_selectedIds.contains);
    setState(() {
      if (allPicked) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(visibleIds);
      }
    });
  }

  Future<void> _runBulkMarkRead(Set<String> chosen) async {
    if (_batchBusy || chosen.isEmpty) return;
    setState(() => _batchBusy = true);
    try {
      await widget.onMarkSelectedRead(chosen);
      if (!mounted) return;
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _runBulkShelf(Set<String> chosen) async {
    if (_batchBusy || chosen.isEmpty) return;
    setState(() => _batchBusy = true);
    try {
      await widget.onBulkShelfAction(chosen);
      if (!mounted) return;
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _runBulkAddToCollection(Set<String> chosen) async {
    final handler = widget.onBulkAddToCollection;
    if (_batchBusy || chosen.isEmpty || handler == null) return;
    setState(() => _batchBusy = true);
    try {
      await handler(chosen);
      if (!mounted) return;
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _showItemMenu(ReaderItem item) async {
    final l10n = AppLocalizations.of(context);
    final isDone = item.isCompleted;
    await showMobileActionSheet(
      context,
      title: item.title,
      subtitle: item.authorName,
      actions: [
        MobileActionItem(
          label: l10n.desktopBookDetails,
          vector: OmniIcons.book,
          onTap: () => widget.onOpenItem(item),
        ),
        MobileActionItem(
          label: l10n.searchFooterSelect,
          vector: OmniIcons.select,
          onTap: () {
            setState(() {
              _selecting = true;
              _selectedIds
                ..clear()
                ..add(item.id);
            });
          },
        ),
        MobileActionItem(
          label:
              item.addedToBookshelf
                  ? l10n.readerRemoveFromBookshelf
                  : l10n.readerAddToBookshelf,
          vector: item.addedToBookshelf ? OmniIcons.close : OmniIcons.plus,
          onTap: () => unawaited(widget.onToggleBookshelf(item)),
        ),
        if (isDone)
          MobileActionItem(
            label: l10n.desktopBookMarkUnread,
            vector: OmniIcons.undo,
            onTap: () => unawaited(widget.onMarkUnreadSingle(item)),
          )
        else
          MobileActionItem(
            label: l10n.desktopBookMarkRead,
            vector: OmniIcons.check,
            onTap: () => unawaited(widget.onMarkReadSingle(item)),
          ),
      ],
    );
  }

  ReaderShelfSort _nextSort(ReaderShelfSort current) {
    return switch (current) {
      ReaderShelfSort.recent => ReaderShelfSort.title,
      ReaderShelfSort.title => ReaderShelfSort.author,
      ReaderShelfSort.author => ReaderShelfSort.progress,
      ReaderShelfSort.progress => ReaderShelfSort.recent,
      ReaderShelfSort.added => ReaderShelfSort.recent,
    };
  }

  String _sortLabel(AppLocalizations l10n, ReaderShelfSort sort) {
    return switch (sort) {
      ReaderShelfSort.recent => l10n.readerSortRecent,
      ReaderShelfSort.title => l10n.desktopSortTitle,
      ReaderShelfSort.author => l10n.desktopSortAuthor,
      ReaderShelfSort.progress => l10n.desktopSortProgress,
      ReaderShelfSort.added => l10n.desktopSortAdded,
    };
  }

  _CatalogTypeTab _currentTypeTab() {
    final t = widget.view.type?.toUpperCase();
    if (t == 'BOOKS') return _CatalogTypeTab.books;
    if (t == 'COMICS') return _CatalogTypeTab.comics;
    return _CatalogTypeTab.all;
  }

  void _selectTypeTab(_CatalogTypeTab tab) {
    widget.onGenre(null);
    widget.onType(switch (tab) {
      _CatalogTypeTab.all => null,
      _CatalogTypeTab.books => 'BOOKS',
      _CatalogTypeTab.comics => 'COMICS',
    });
  }

  @override
  Widget build(BuildContext context) {
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final l10n = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final size = media.size;
    // 以物理短边判定平板形态，避免主流手机横屏（宽 740–932dp）被误判为平板横屏。
    final isTablet = size.shortestSide >= 700;
    final isTabletLandscape = isTablet && size.width > size.height;
    final isPhoneLandscape = !isTablet && size.width > size.height;
    // 平板横屏使用 6–7 列让书籍封面舒展铺满画布；竖屏 4–5 列，手机 3/5 列。
    final gridColumns =
        isTabletLandscape
            ? (size.width >= 1440 ? 7 : 6)
            : (isTablet
                ? (size.width >= 820 ? 5 : 4)
                : (isPhoneLandscape ? 5 : 3));
    final layout = widget.view.layout ?? ReaderShelfLayout.grid;
    final filtered = widget.filteredItems;
    final all = widget.allItems;

    final visibleIds = filtered.map((e) => e.id).toSet();
    final chosen = _selectedIds.where(visibleIds.contains).toSet();
    final allSelected =
        visibleIds.isNotEmpty && chosen.length == visibleIds.length;

    final folded =
        layout == ReaderShelfLayout.grid &&
        !_selecting &&
        widget.view.search.trim().isEmpty;
    final displayGroups =
        folded
            ? groupReaderSeries(filtered)
            : [
              for (final item in filtered)
                ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]),
            ];

    if (isTablet) {
      return _buildTabletCatalogScaffold(
        context: context,
        l10n: l10n,
        media: media,
        allItems: all,
        filtered: filtered,
        displayGroups: displayGroups,
        chosen: chosen,
        allSelected: allSelected,
        layout: layout,
        gridColumns: gridColumns,
      );
    }

    final topPadding = media.padding.top + 56 + 6;
    final bottomPadding = media.padding.bottom + (_selecting ? 132 : 28);

    final filtersWidget = _buildFilters(
      context: context,
      l10n: l10n,
      allItems: all,
      filteredCount: filtered.length,
      wrapPills: false,
    );

    final resultsSlivers = _buildResultSlivers(
      context: context,
      l10n: l10n,
      allItems: all,
      filtered: filtered,
      displayGroups: displayGroups,
      layout: layout,
      columns: gridColumns,
      bottomPadding: bottomPadding,
      includeToolbar: true,
    );

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          setState(() {
            _selecting = false;
            _selectedIds.clear();
          });
          return;
        }
        widget.onBack();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: MobilePageSurface(
          child: ReaderParseFeedback(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: InfiniteScrollTrigger(
                    enabled: widget.hasMore && !widget.loadingMore,
                    onLoadMore: widget.onLoadMore ?? () {},
                    child: RefreshIndicator(
                      onRefresh: widget.onRefresh,
                      edgeOffset: topPadding,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          // 平板 v2 书架/书库统一 1240px 居中流式布局，移除挤压 8 列书封的 264px 左侧栏。
                          constraints: BoxConstraints(
                            maxWidth: isTablet ? 1240 : double.infinity,
                          ),
                          child: CustomScrollView(
                            controller: _scrollController,
                            scrollCacheExtent: const ScrollCacheExtent.pixels(
                              700,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            slivers: [
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  isTablet ? 28 : 20,
                                  topPadding,
                                  isTablet ? 28 : 20,
                                  0,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: filtersWidget,
                                ),
                              ),
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  isTablet ? 28 : 20,
                                  12,
                                  isTablet ? 28 : 20,
                                  0,
                                ),
                                sliver: SliverMainAxisGroup(
                                  slivers: resultsSlivers,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _scrollProgress,
                    builder:
                        (context, progress, _) => ReaderDetailHeader(
                          title: widget.title,
                          scrolled: progress > 0.05,
                          scrollProgress: progress,
                          solidSurface: solidSurface,
                          onBack: widget.onBack,
                          actions: [widget.headerAction],
                        ),
                  ),
                ),
                if (_selecting)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: media.padding.bottom + 12,
                    child: ReaderMobileBulkBar(
                      selectedCount: chosen.length,
                      allSelected: allSelected,
                      isShelfPage: widget.isShelfPage,
                      busy: _batchBusy,
                      onToggleSelectAll: () => _toggleSelectAll(filtered),
                      onMarkFinished: () => unawaited(_runBulkMarkRead(chosen)),
                      onBulkShelfAction: () => unawaited(_runBulkShelf(chosen)),
                      onAddToCollection:
                          widget.onBulkAddToCollection == null
                              ? null
                              : () =>
                                  unawaited(_runBulkAddToCollection(chosen)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters({
    required BuildContext context,
    required AppLocalizations l10n,
    required List<ReaderItem> allItems,
    required int filteredCount,
    required bool wrapPills,
  }) {
    final env = context.env;
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final booksCount = allItems.where((b) => !b.isDisplayedAsComic).length;
    final comicsCount = allItems.where((b) => b.isDisplayedAsComic).length;
    final inProgressCount = allItems.where((b) => b.isReading).length;
    final finishedCount = allItems.where((b) => b.isCompleted).length;
    final unreadCount = allItems.where((b) => b.isUnread).length;

    final typeTab = _currentTypeTab();
    final typedItems = allItems.where(
      (item) =>
          typeTab == _CatalogTypeTab.all ||
          (typeTab == _CatalogTypeTab.comics) == item.isDisplayedAsComic,
    );
    final categories = collectReaderBookCategories(
      typedItems,
      excludeComicCategory: typeTab == _CatalogTypeTab.comics,
    );

    final summary =
        '${l10n.desktopReaderTitleCount(filteredCount)} · '
        '$booksCount ${l10n.readerSegmentBooks} · '
        '$comicsCount ${l10n.readerSegmentComics}';

    final statusButtons = <Widget>[
      _StatusFilterChip(
        label: l10n.readerSegmentAll,
        count: allItems.length,
        selected: widget.view.status == ReaderShelfStatus.all,
        onTap: () => widget.onStatus(ReaderShelfStatus.all),
      ),
      _StatusFilterChip(
        label: l10n.readerStatsInProgress,
        count: inProgressCount,
        selected: widget.view.status == ReaderShelfStatus.inProgress,
        onTap: () => widget.onStatus(ReaderShelfStatus.inProgress),
      ),
      _StatusFilterChip(
        label: l10n.readerStatsCompleted,
        count: finishedCount,
        selected: widget.view.status == ReaderShelfStatus.completed,
        onTap: () => widget.onStatus(ReaderShelfStatus.completed),
      ),
      _StatusFilterChip(
        label: l10n.notificationFilterUnreadLabel,
        count: unreadCount,
        selected: widget.view.status == ReaderShelfStatus.unread,
        onTap: () => widget.onStatus(ReaderShelfStatus.unread),
      ),
    ];

    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final searchField = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color:
            Theme.of(context).brightness == Brightness.light
                ? Colors.white.withValues(alpha: 0.9)
                : Colors.white.withValues(alpha: 0.065),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              Theme.of(context).brightness == Brightness.light
                  ? env.line10
                  : env.line07,
        ),
      ),
      child: Row(
        children: [
          OmniIcon(icon: OmniIcons.search, size: 16, color: env.inkMuted),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: widget.onSearch,
              textAlignVertical: TextAlignVertical.center,
              style: TextStyle(
                color: env.ink,
                fontSize: AppTypography.bodyLarge,
              ),
              decoration: InputDecoration(
                isDense: true,
                isCollapsed: true,
                constraints: const BoxConstraints(),
                filled: false,
                fillColor: Colors.transparent,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                hintText:
                    widget.isShelfPage
                        ? l10n.readerSearchHint
                        : l10n.desktopReaderSearchHint,
                hintStyle: TextStyle(
                  color: env.inkMuted,
                  fontSize: AppTypography.bodyLarge,
                ),
              ),
            ),
          ),
          if (widget.view.search.isNotEmpty)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _searchController.clear();
                widget.onSearch('');
              },
              child: SizedBox(
                width: 28,
                height: 28,
                child: Center(
                  child: OmniIcon(
                    icon: OmniIcons.close,
                    size: 14,
                    color: env.inkMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    final typeTabs = _CatalogSegmentedTabs(
      selected: typeTab,
      expand: true,
      labels: [
        l10n.readerSegmentAll,
        l10n.readerSegmentBooks,
        l10n.readerSegmentComics,
      ],
      onSelected: _selectTypeTab,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 统计副标题行（原型 .rl-title）。
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            summary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: env.inkMuted,
              fontSize: AppTypography.labelSmall,
            ),
          ),
        ),
        // 平板端将搜索栏与类型分段合并为单行紧致工具条，减少 4-5 行纵向堆叠。
        if (isTablet)
          Row(
            children: [
              Expanded(child: searchField),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: typeTabs,
              ),
            ],
          )
        else ...[
          searchField,
          const SizedBox(height: 12),
          typeTabs,
        ],
        const SizedBox(height: 12),
        // 状态计数横向胶囊条（原型 .rl-status）。
        if (wrapPills)
          Wrap(spacing: 7, runSpacing: 7, children: statusButtons)
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < statusButtons.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  statusButtons[i],
                ],
              ],
            ),
          ),
        // 规范化一级分类横向胶囊条（与桌面端共源，避免图书馆原始主题词泛滥）。
        if (categories.isNotEmpty) ...[
          const SizedBox(height: 10),
          if (wrapPills)
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final category in categories)
                  _TagFilterChip(
                    label: category.label(preferZh: preferZh),
                    selected: widget.view.genre == category.key,
                    onTap:
                        () => widget.onGenre(
                          widget.view.genre == category.key
                              ? null
                              : category.key,
                        ),
                  ),
              ],
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < categories.length; i++) ...[
                    if (i > 0) const SizedBox(width: 7),
                    _TagFilterChip(
                      label: categories[i].label(preferZh: preferZh),
                      selected: widget.view.genre == categories[i].key,
                      onTap:
                          () => widget.onGenre(
                            widget.view.genre == categories[i].key
                                ? null
                                : categories[i].key,
                          ),
                    ),
                  ],
                ],
              ),
            ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }

  List<Widget> _buildResultSlivers({
    required BuildContext context,
    required AppLocalizations l10n,
    required List<ReaderItem> allItems,
    required List<ReaderItem> filtered,
    required List<ReaderSeriesGroup> displayGroups,
    required ReaderShelfLayout layout,
    required int columns,
    required double bottomPadding,
    bool includeToolbar = true,
  }) {
    final env = context.env;
    final slivers = <Widget>[
      if (widget.errorBanner != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: widget.errorBanner!,
          ),
        ),
      if (widget.topBanner != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: widget.topBanner!,
          ),
        ),
      // 工具行（原型 .rl-tools）：左排序胶囊，右选择胶囊 + 网格/列表切换。
      if (includeToolbar)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _ToolsPillButton(
                  onTap: () => widget.onSort(_nextSort(widget.view.sort)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OmniIcon(icon: OmniIcons.list, size: 14, color: env.ink),
                      const SizedBox(width: 6),
                      Text(
                        l10n.desktopReaderSortLabel,
                        style: TextStyle(
                          color: env.inkMuted,
                          fontSize: AppTypography.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _sortLabel(l10n, widget.view.sort),
                        style: TextStyle(
                          color: env.ink,
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ToolsPillButton(
                      active: _selecting,
                      onTap: _toggleSelectionMode,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OmniIcon(
                            icon: OmniIcons.check,
                            size: 14,
                            color: _selecting ? env.accentInk : env.ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _selecting
                                ? l10n.readerDone
                                : l10n.searchFooterSelect,
                            style: TextStyle(
                              color: _selecting ? env.accentInk : env.ink,
                              fontSize: AppTypography.bodySmall,
                              fontWeight:
                                  _selecting
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ViewModeToggle(
                      layout: layout,
                      onSelect: widget.onSelectLayout,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];

    if (filtered.isEmpty) {
      final shelfTrulyEmpty = widget.isShelfPage && allItems.isEmpty;
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: ReaderMobileCatalogEmptyCard(
              icon: shelfTrulyEmpty ? OmniIcons.book : OmniIcons.search,
              title:
                  shelfTrulyEmpty
                      ? l10n.readerShelfEmpty
                      : l10n.readerNoSearchResults,
              subtitle: shelfTrulyEmpty ? l10n.readerShelfEmptyHint : null,
              actionLabel:
                  shelfTrulyEmpty
                      ? l10n.readerGoToLibrary
                      : l10n.desktopReaderClearFilters,
              onAction:
                  shelfTrulyEmpty
                      ? widget.onBrowseLibrary
                      : () {
                        _searchController.clear();
                        widget.onClearFilters();
                      },
            ),
          ),
        ),
      );
    } else if (layout == ReaderShelfLayout.grid) {
      // 按实际列宽动态推导主轴高度（2:3 封面 + 64dp 两行书名与作者槽），
      // 杜绝平板横屏 8 列固定 aspectRatio 0.51 下的底部 RenderFlex 溢出。
      slivers.add(
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final crossAxisExtent = constraints.crossAxisExtent;
            final tileWidth = ((crossAxisExtent - (columns - 1) * 14) / columns)
                .clamp(72.0, double.infinity);
            final textScaler = MediaQuery.textScalerOf(context);
            final mainAxisExtent =
                tileWidth * 1.5 + 14.0 + textScaler.scale(54.0);
            return SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 14,
                mainAxisSpacing: 18,
                mainAxisExtent: mainAxisExtent,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final group = displayGroups[index];
                final item = group.item;
                final groupSelected = group.volumes.every(
                  (v) => _selectedIds.contains(v.id),
                );
                return ReaderMobileCoverTile(
                  item: item,
                  volumeCount: group.volumes.length,
                  isShelfPage: widget.isShelfPage,
                  selecting: _selecting,
                  selected: groupSelected,
                  onTap:
                      _selecting
                          ? () => _toggleGroupSelection(group)
                          : () => widget.onOpenItem(item),
                  onLongPress:
                      _selecting ? () {} : () => unawaited(_showItemMenu(item)),
                  onToggleBookshelf:
                      widget.isShelfPage
                          ? null
                          : () => unawaited(widget.onToggleBookshelf(item)),
                );
              }, childCount: displayGroups.length),
            );
          },
        ),
      );
    } else {
      slivers.add(
        SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final item = filtered[index];
            return ReaderMobileListRow(
              item: item,
              isShelfPage: widget.isShelfPage,
              selecting: _selecting,
              selected: _selectedIds.contains(item.id),
              onTap:
                  _selecting
                      ? () => _toggleItemSelection(item.id)
                      : () => widget.onOpenItem(item),
              onLongPress:
                  _selecting ? () {} : () => unawaited(_showItemMenu(item)),
              onToggleBookshelf:
                  widget.isShelfPage
                      ? null
                      : () => unawaited(widget.onToggleBookshelf(item)),
            );
          }, childCount: filtered.length),
        ),
      );
    }

    if (widget.loadingMore) {
      slivers.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: AppLoading()),
          ),
        ),
      );
    }

    slivers.add(SliverToBoxAdapter(child: SizedBox(height: bottomPadding)));
    return slivers;
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).shortestSide >= 700) {
      return TabletFilterChip(
        label: label,
        count: count,
        selected: selected,
        onTap: onTap,
      );
    }
    final env = context.env;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final idleBg =
        isLight ? env.surfaceTint : Colors.white.withValues(alpha: 0.06);
    // 对齐原型 surface.css:350-355：激活状态胶囊采用中性高对比反转（深态白底黑字 / 浅态深墨底白字），不再使用酸绿填底。
    final activeBg = env.ink;
    final activeFg = env.stageSolid;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? activeBg : idleBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? activeBg : env.line07),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? activeFg : env.inkMuted,
                fontSize: AppTypography.bodySmall,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                color: (selected ? activeFg : env.inkMuted).withValues(
                  alpha: 0.72,
                ),
                fontSize: AppTypography.labelSmall,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TagFilterChip extends StatelessWidget {
  const _TagFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).shortestSide >= 700) {
      return TabletFilterChip(label: label, selected: selected, onTap: onTap);
    }
    final env = context.env;
    final activeBg = env.ink;
    final activeFg = env.stageSolid;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        constraints: const BoxConstraints(minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? activeBg : env.line09),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: selected ? activeFg : env.inkMuted,
            fontSize: AppTypography.labelSmall,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ToolsPillButton extends StatelessWidget {
  const _ToolsPillButton({
    required this.onTap,
    required this.child,
    this.active = false,
  });

  final VoidCallback onTap;
  final Widget child;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    if (isTablet) {
      final tb = TabletV2Tokens.of(context);
      final surface = tb.controlSurface(context);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: active ? surface.chipActiveFill : surface.chipIdleFill,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? surface.chipActiveBorder : surface.chipIdleBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [child],
          ),
        ),
      );
    }
    final env = context.env;
    final isLight = Theme.of(context).brightness == Brightness.light;
    final idleBg =
        isLight ? env.surfaceTint : Colors.white.withValues(alpha: 0.065);
    final activeBg = isLight ? env.surfaceRaised : env.line15;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: MotionToken.reduced(context, MotionToken.fast),
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: active ? activeBg : idleBg,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: active ? env.line15 : env.line09),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [child],
        ),
      ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.layout, required this.onSelect});

  final ReaderShelfLayout layout;
  final ValueChanged<ReaderShelfLayout> onSelect;

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 700;
    final l10n = AppLocalizations.of(context);
    if (isTablet) {
      final tb = TabletV2Tokens.of(context);
      final surface = tb.controlSurface(context, primary: false);
      return Container(
        height: 36,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: surface.chipIdleFill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: surface.chipIdleBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _tabletToggleBtn(
              context,
              tooltip: l10n.filesViewGrid,
              icon: OmniIcons.grid,
              active: layout == ReaderShelfLayout.grid,
              activeFill: surface.indicatorFill,
              activeInk: surface.activeInk,
              idleInk: surface.idleInk,
              onTap: () {
                OmniHaptic.select();
                onSelect(ReaderShelfLayout.grid);
              },
            ),
            _tabletToggleBtn(
              context,
              tooltip: l10n.filesViewList,
              icon: OmniIcons.list,
              active: layout == ReaderShelfLayout.list,
              activeFill: surface.indicatorFill,
              activeInk: surface.activeInk,
              idleInk: surface.idleInk,
              onTap: () {
                OmniHaptic.select();
                onSelect(ReaderShelfLayout.list);
              },
            ),
          ],
        ),
      );
    }
    final env = context.env;
    final isLight = Theme.of(context).brightness == Brightness.light;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color:
            isLight ? env.surfaceTint : Colors.white.withValues(alpha: 0.065),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleBtn(
            context,
            tooltip: l10n.filesViewGrid,
            icon: OmniIcons.grid,
            active: layout == ReaderShelfLayout.grid,
            onTap: () => onSelect(ReaderShelfLayout.grid),
          ),
          _toggleBtn(
            context,
            tooltip: l10n.filesViewList,
            icon: OmniIcons.list,
            active: layout == ReaderShelfLayout.list,
            onTap: () => onSelect(ReaderShelfLayout.list),
          ),
        ],
      ),
    );
  }

  Widget _tabletToggleBtn(
    BuildContext context, {
    required String tooltip,
    required OmniIconsData icon,
    required bool active,
    required Color activeFill,
    required Color activeInk,
    required Color idleInk,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          width: 34,
          height: 28,
          decoration: BoxDecoration(
            color: active ? activeFill : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: OmniIcon(
            icon: icon,
            size: 15,
            color: active ? activeInk : idleInk,
          ),
        ),
      ),
    );
  }

  Widget _toggleBtn(
    BuildContext context, {
    required String tooltip,
    required OmniIconsData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    final env = context.env;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionToken.reduced(context, MotionToken.fast),
          width: 34,
          height: 28,
          decoration: BoxDecoration(
            color: active ? env.line15 : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: OmniIcon(
            icon: icon,
            size: 15,
            color: active ? env.ink : env.inkMuted,
          ),
        ),
      ),
    );
  }
}

/// 分段类型控件：直接复用全局 [MobileSegmentedControl]，与 Photos / Movies / Music 等模块完全同源。
class _CatalogSegmentedTabs extends StatelessWidget {
  const _CatalogSegmentedTabs({
    required this.selected,
    required this.labels,
    required this.onSelected,
    this.expand = false,
  });

  final _CatalogTypeTab selected;
  final List<String> labels;
  final ValueChanged<_CatalogTypeTab> onSelected;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return MobileSegmentedControl<_CatalogTypeTab>(
      values: _CatalogTypeTab.values,
      selected: selected,
      expand: expand,
      labelBuilder: (tab) => labels[_CatalogTypeTab.values.indexOf(tab)],
      onSelected: onSelected,
    );
  }
}

extension _ReaderMobileCatalogTabletX on _ReaderMobileCatalogViewState {
  /// 平板端原生书架 / 书库视图：
  /// 统一采用 `TabletFloatingTopbarViewport` + `TabletTopbar`（内联搜索 + 42px 动作钮 + 播放胶囊）、
  /// 无外框编辑式类型 Tab（全部/图书/漫画）与右侧选择/视图切换、以及单行轻盈筛选与排序工具条，
  /// 彻底告别 5 层纵向控件堆叠与全宽拉伸胶囊。
  Widget _buildTabletCatalogScaffold({
    required BuildContext context,
    required AppLocalizations l10n,
    required MediaQueryData media,
    required List<ReaderItem> allItems,
    required List<ReaderItem> filtered,
    required List<ReaderSeriesGroup> displayGroups,
    required Set<String> chosen,
    required bool allSelected,
    required ReaderShelfLayout layout,
    required int gridColumns,
  }) {
    final tb = TabletV2Tokens.of(context);
    final surface = tb.controlSurface(context);
    final gutter = TabletV2Tokens.gutterFor(media.size.width);
    final bottomPadding = media.padding.bottom + (_selecting ? 116.0 : 32.0);
    final booksCount = allItems.where((b) => !b.isDisplayedAsComic).length;
    final comicsCount = allItems.where((b) => b.isDisplayedAsComic).length;
    final summary =
        '${l10n.desktopReaderTitleCount(filtered.length)} · '
        '$booksCount ${l10n.readerSegmentBooks} · '
        '$comicsCount ${l10n.readerSegmentComics}';

    final typeTab = _currentTypeTab();
    final typedItems = allItems
        .where((b) {
          return switch (typeTab) {
            _CatalogTypeTab.all => true,
            _CatalogTypeTab.books => !b.isDisplayedAsComic,
            _CatalogTypeTab.comics => b.isDisplayedAsComic,
          };
        })
        .toList(growable: false);

    final inProgressCount = typedItems.where((b) => b.isReading).length;
    final finishedCount = typedItems.where((b) => b.isCompleted).length;
    final unreadCount = typedItems.where((b) => b.isUnread).length;

    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final categories = collectReaderBookCategories(
      typedItems,
      excludeComicCategory: typeTab == _CatalogTypeTab.comics,
    );

    final hasActiveFilters =
        widget.view.search.trim().isNotEmpty ||
        widget.view.status != ReaderShelfStatus.all ||
        widget.view.type != null ||
        widget.view.genre != null;

    final topbarHeight = TabletTopbar.estimatedHeight(
      context,
      hasSubtitle: summary.isNotEmpty,
    );
    const subheaderHeight = 48.0;

    final statusStatuses = const <ReaderShelfStatus>[
      ReaderShelfStatus.all,
      ReaderShelfStatus.inProgress,
      ReaderShelfStatus.completed,
      ReaderShelfStatus.unread,
    ];
    final selectedStatusIdx = statusStatuses.indexOf(widget.view.status);

    Future<void> openSortSheet() async {
      await showMobileActionSheet(
        context,
        eyebrow: l10n.desktopReaderSortLabel,
        title: l10n.desktopReaderSortLabel,
        actions: [
          for (final sortOption in ReaderShelfSort.values)
            MobileActionItem(
              label: _sortLabel(l10n, sortOption),
              active: widget.view.sort == sortOption,
              onTap: () => widget.onSort(sortOption),
            ),
        ],
      );
    }

    final filterBar = Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  TabletFilterChipRow(
                    selectedIndex:
                        selectedStatusIdx < 0 ? 0 : selectedStatusIdx,
                    onSelected: (i) => widget.onStatus(statusStatuses[i]),
                    items: [
                      TabletTabItem(
                        label: l10n.readerSegmentAll,
                        count: typedItems.length,
                      ),
                      TabletTabItem(
                        label: l10n.readerStatsInProgress,
                        count: inProgressCount,
                      ),
                      TabletTabItem(
                        label: l10n.readerStatsCompleted,
                        count: finishedCount,
                      ),
                      TabletTabItem(
                        label: l10n.notificationFilterUnreadLabel,
                        count: unreadCount,
                      ),
                    ],
                  ),
                  if (categories.isNotEmpty) ...[
                    Container(
                      width: 1,
                      height: 18,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      color: tb.canvasLine,
                    ),
                    for (var i = 0; i < categories.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      TabletFilterChip(
                        label: categories[i].label(preferZh: preferZh),
                        selected: widget.view.genre == categories[i].key,
                        onTap: () {
                          OmniHaptic.select();
                          widget.onGenre(
                            widget.view.genre == categories[i].key
                                ? null
                                : categories[i].key,
                          );
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (hasActiveFilters) ...[
            const SizedBox(width: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                OmniHaptic.tap();
                widget.onClearFilters();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Text(
                  l10n.desktopReaderClearFilters,
                  style: TextStyle(
                    color: tb.canvasAccent,
                    fontSize: AppTypography.labelSmall,
                    fontWeight: FontWeight.w600,
                    shadows: tb.canvasShadows,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 10),
          TabletFilterChip(
            label: _sortLabel(l10n, widget.view.sort),
            selected: widget.view.sort != ReaderShelfSort.recent,
            icon: const OmniIcon(icon: OmniIcons.list, size: 14),
            onTap: () {
              OmniHaptic.tap();
              unawaited(openSortSheet());
            },
          ),
        ],
      ),
    );

    final resultsSlivers = _buildResultSlivers(
      context: context,
      l10n: l10n,
      allItems: allItems,
      filtered: filtered,
      displayGroups: displayGroups,
      layout: layout,
      columns: gridColumns,
      bottomPadding: bottomPadding,
      includeToolbar: false,
    );

    final parentScope =
        context.dependOnInheritedWidgetOfExactType<MobileShellScope>();
    final canSwitchSpace =
        (widget.isShelfPage && widget.onBrowseLibrary != null) ||
        (!widget.isShelfPage && widget.onOpenBookshelf != null);

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          _toggleSelectionMode();
          return;
        }
        widget.onBack();
      },
      child: MobileShellScope(
        hosted: true,
        tabletEmbedded: true,
        overlayInsets: parentScope?.overlayInsets ?? EdgeInsets.zero,
        tabletNowCapsuleBuilder: parentScope?.tabletNowCapsuleBuilder,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: MobilePageSurface(
            exposeBackdrop: true,
            child: ReaderParseFeedback(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TabletFloatingTopbarViewport(
                    horizontalPadding: gutter,
                    hasSubtitle: summary.isNotEmpty,
                    pinnedSubheaderHeight: subheaderHeight,
                    pinnedSubheader: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child:
                                canSwitchSpace
                                    ? TabletSegmentedTabs(
                                      selectedIndex: widget.isShelfPage ? 0 : 1,
                                      onSelected: (idx) {
                                        if (idx == 0 && !widget.isShelfPage) {
                                          widget.onOpenBookshelf?.call();
                                        } else if (idx == 1 &&
                                            widget.isShelfPage) {
                                          widget.onBrowseLibrary?.call();
                                        }
                                      },
                                      items: [
                                        TabletTabItem(
                                          label: l10n.readerNavBookshelf,
                                        ),
                                        TabletTabItem(
                                          label: l10n.readerNavLibrary,
                                        ),
                                      ],
                                    )
                                    : _CatalogSegmentedTabs(
                                      selected: typeTab,
                                      expand: false,
                                      labels: [
                                        l10n.readerSegmentAll,
                                        l10n.readerSegmentBooks,
                                        l10n.readerSegmentComics,
                                      ],
                                      onSelected: _selectTypeTab,
                                    ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (canSwitchSpace) ...[
                                TabletSegmentedTabs(
                                  compact: true,
                                  selectedIndex: _CatalogTypeTab.values.indexOf(
                                    typeTab,
                                  ),
                                  onSelected:
                                      (i) => _selectTypeTab(
                                        _CatalogTypeTab.values[i],
                                      ),
                                  items: [
                                    TabletTabItem(label: l10n.readerSegmentAll),
                                    TabletTabItem(
                                      label: l10n.readerSegmentBooks,
                                    ),
                                    TabletTabItem(
                                      label: l10n.readerSegmentComics,
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                              ],
                              _ToolsPillButton(
                                active: _selecting,
                                onTap: () {
                                  OmniHaptic.tap();
                                  _toggleSelectionMode();
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    OmniIcon(
                                      icon: OmniIcons.check,
                                      size: 14,
                                      color:
                                          _selecting
                                              ? surface.chipActiveInk
                                              : surface.chipIdleInk,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _selecting
                                          ? l10n.readerDone
                                          : l10n.searchFooterSelect,
                                      style: TextStyle(
                                        color:
                                            _selecting
                                                ? surface.chipActiveInk
                                                : surface.chipIdleInk,
                                        fontSize: AppTypography.labelSmall,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _ViewModeToggle(
                                layout: layout,
                                onSelect: widget.onSelectLayout,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    topbar: TabletTopbar(
                      title: widget.title,
                      subtitle: summary,
                      onBack: widget.onBack,
                      searchPlaceholder:
                          widget.isShelfPage
                              ? l10n.readerSearchHint
                              : l10n.desktopReaderSearchHint,
                      searchValue: widget.view.search,
                      onSearchChanged: widget.onSearch,
                      actions: [widget.headerAction],
                    ),
                    child: InfiniteScrollTrigger(
                      enabled: widget.hasMore && !widget.loadingMore,
                      onLoadMore: widget.onLoadMore ?? () {},
                      child: RefreshIndicator(
                        color: tb.progAccent,
                        onRefresh: widget.onRefresh,
                        edgeOffset: topbarHeight + subheaderHeight,
                        child: CustomScrollView(
                          controller: _scrollController,
                          scrollCacheExtent: const ScrollCacheExtent.pixels(
                            700,
                          ),
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          slivers: [
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                gutter,
                                topbarHeight + subheaderHeight + 16.0,
                                gutter,
                                0,
                              ),
                              sliver: SliverToBoxAdapter(child: filterBar),
                            ),
                            SliverPadding(
                              padding: EdgeInsets.symmetric(horizontal: gutter),
                              sliver: SliverMainAxisGroup(
                                slivers: resultsSlivers,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_selecting)
                    Positioned(
                      left: gutter,
                      right: gutter,
                      bottom: media.padding.bottom + 16,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: ReaderMobileBulkBar(
                            selectedCount: chosen.length,
                            allSelected: allSelected,
                            isShelfPage: widget.isShelfPage,
                            busy: _batchBusy,
                            onToggleSelectAll: () => _toggleSelectAll(filtered),
                            onMarkFinished:
                                () => unawaited(_runBulkMarkRead(chosen)),
                            onBulkShelfAction:
                                () => unawaited(_runBulkShelf(chosen)),
                            onAddToCollection:
                                widget.onBulkAddToCollection == null
                                    ? null
                                    : () => unawaited(
                                      _runBulkAddToCollection(chosen),
                                    ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
