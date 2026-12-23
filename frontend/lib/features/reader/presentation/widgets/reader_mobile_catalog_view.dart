import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/core/widgets/mobile_action_sheet.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_header.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_tiles.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_parse_feedback.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_series_group.dart';

part 'reader_mobile_catalog_controls.dart';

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
    this.onBrowseLibrary,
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
  final VoidCallback? onBrowseLibrary;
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

  Future<void> _showItemMenu(ReaderItem item) async {
    final l10n = AppLocalizations.of(context);
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final isDone = percent >= 90;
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
    final solidSurface = ref.watch(
      desktopAppearanceProvider.select((v) => v.mobileChromeSolid),
    );
    final l10n = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final size = media.size;
    // 以物理短边判定平板形态，避免主流手机横屏（宽 740–932dp）被误判为平板横屏。
    final isTablet = size.shortestSide >= 700;
    final isTabletLandscape = isTablet && size.width > size.height;
    final isPhoneLandscape = !isTablet && size.width > size.height;
    // 对齐原型 useLayout.ts:11 书架网格列数：手机竖3/横5，平板竖4-5/横6-8。
    final gridColumns =
        isTabletLandscape
            ? (size.width >= 1180 ? 8 : 6)
            : (isTablet
                ? (size.width >= 800 ? 5 : 4)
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

    final topPadding = media.padding.top + 56 + 6;
    final bottomPadding = media.padding.bottom + (_selecting ? 132 : 28);

    final filtersWidget = _buildFilters(
      context: context,
      l10n: l10n,
      allItems: all,
      filteredCount: filtered.length,
      wrapPills: isTabletLandscape,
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
                      child:
                          isTabletLandscape
                              ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width:
                                        264 +
                                        MediaQuery.paddingOf(context).left,
                                    child: SingleChildScrollView(
                                      padding: EdgeInsets.fromLTRB(
                                        24 + MediaQuery.paddingOf(context).left,
                                        topPadding,
                                        10,
                                        bottomPadding,
                                      ),
                                      child: filtersWidget,
                                    ),
                                  ),
                                  Expanded(
                                    child: CustomScrollView(
                                      controller: _scrollController,
                                      scrollCacheExtent:
                                          const ScrollCacheExtent.pixels(700),
                                      physics:
                                          const AlwaysScrollableScrollPhysics(
                                            parent: BouncingScrollPhysics(),
                                          ),
                                      slivers: [
                                        SliverPadding(
                                          padding: EdgeInsets.fromLTRB(
                                            14,
                                            topPadding,
                                            24 +
                                                MediaQuery.paddingOf(
                                                  context,
                                                ).right,
                                            0,
                                          ),
                                          sliver: SliverMainAxisGroup(
                                            slivers: resultsSlivers,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                              : CustomScrollView(
                                controller: _scrollController,
                                scrollCacheExtent:
                                    const ScrollCacheExtent.pixels(700),
                                physics: const AlwaysScrollableScrollPhysics(
                                  parent: BouncingScrollPhysics(),
                                ),
                                slivers: [
                                  SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      20 + MediaQuery.paddingOf(context).left,
                                      topPadding,
                                      20 + MediaQuery.paddingOf(context).right,
                                      0,
                                    ),
                                    sliver: SliverMainAxisGroup(
                                      slivers: [
                                        SliverToBoxAdapter(
                                          child: filtersWidget,
                                        ),
                                        ...resultsSlivers,
                                      ],
                                    ),
                                  ),
                                ],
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
    final booksCount = allItems.where((b) => !b.isComic).length;
    final comicsCount = allItems.where((b) => b.isComic).length;
    final inProgressCount =
        allItems.where((b) {
          final p = normalizeReaderProgressPercent(b.progressPercent);
          return p > 0 && p < 90;
        }).length;
    final finishedCount =
        allItems.where((b) {
          final p = normalizeReaderProgressPercent(b.progressPercent);
          return p >= 90;
        }).length;
    final unreadCount =
        allItems.where((b) {
          final p = normalizeReaderProgressPercent(b.progressPercent);
          return p <= 0;
        }).length;

    final typeTab = _currentTypeTab();
    final tags =
        {
            for (final item in allItems)
              if (typeTab == _CatalogTypeTab.all ||
                  (typeTab == _CatalogTypeTab.comics) == item.isComic)
                for (final g in item.genres ?? const <String>[])
                  if (g.trim().isNotEmpty) g.trim(),
          }.toList()
          ..sort();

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
        // 独立 44dp 圆角搜索框（原型 .rl-search）：暗色在 stageSolid 上以 6.5% 柔白浮起，
        // 亮色遵循 light.css:174 使用 90% 纯白卡片底。
        Container(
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
        ),
        const SizedBox(height: 12),
        // 分段类型控件（原型 polish.css:231-232 .rl-seg { width: 100% }：全宽等分）。
        _CatalogSegmentedTabs(
          selected: typeTab,
          expand: true,
          labels: [
            l10n.readerSegmentAll,
            l10n.readerSegmentBooks,
            l10n.readerSegmentComics,
          ],
          onSelected: _selectTypeTab,
        ),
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
        // 标签横向胶囊条（原型 .rl-tags）。
        if (tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          if (wrapPills)
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in tags)
                  _TagFilterChip(
                    label: tag,
                    selected:
                        widget.view.genre?.toLowerCase() == tag.toLowerCase(),
                    onTap:
                        () => widget.onGenre(
                          widget.view.genre?.toLowerCase() == tag.toLowerCase()
                              ? null
                              : tag,
                        ),
                  ),
              ],
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < tags.length; i++) ...[
                    if (i > 0) const SizedBox(width: 7),
                    _TagFilterChip(
                      label: tags[i],
                      selected:
                          widget.view.genre?.toLowerCase() ==
                          tags[i].toLowerCase(),
                      onTap:
                          () => widget.onGenre(
                            widget.view.genre?.toLowerCase() ==
                                    tags[i].toLowerCase()
                                ? null
                                : tags[i],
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
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                _selecting ? FontWeight.w600 : FontWeight.w500,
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
            final mainAxisExtent = tileWidth * 1.5 + 64;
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
