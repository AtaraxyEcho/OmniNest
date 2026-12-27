import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/app/module_entry_refresh_listener.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/env_empty_state.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show ImportButtonStyle;
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_import_queue_controller.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/application/reader_progress_snapshot.dart';
import 'package:omninest/features/reader/application/reader_progress_sync_service.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_empty_state.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_import_queue_cards.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_library_cards.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_library_import_action.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_fill.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_search_field.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_space_content.dart';

import 'package:omninest/features/reader/presentation/widgets/reader_parse_feedback.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_series_group.dart';

/// 书库页：全部条目网格，支持分段过滤、排序与搜索。
class ReaderCenterPage extends ConsumerStatefulWidget {
  const ReaderCenterPage({super.key});

  @override
  ConsumerState<ReaderCenterPage> createState() => _ReaderCenterPageState();
}

class _ReaderCenterPageState extends ConsumerState<ReaderCenterPage> {
  final TextEditingController _searchController = TextEditingController();
  late bool _showLibrary;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _showLibrary =
        GoRouterState.of(context).uri.queryParameters['view'] == 'library';
    // 搜索词由 controller 持有，跨页签切换保留
    final query =
        ref.read(readerCenterControllerProvider).asData?.value.searchQuery ??
        '';
    if (_searchController.text != query) {
      _searchController.text = query;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await ref.read(readerCenterControllerProvider.notifier).refresh();
  }

  // 托管移动端「书库」维护独立的本地筛选视图态，避免与「书架」共用 readerBookshelfViewProvider 互相污染。
  ReaderBookshelfViewState _hostedLibraryView =
      const ReaderBookshelfViewState();

  void _resetHostedLibraryFilters() {
    ref.read(readerCenterControllerProvider.notifier).resetLibraryFilters();
    if (mounted) {
      setState(() => _hostedLibraryView = const ReaderBookshelfViewState());
    } else {
      _hostedLibraryView = const ReaderBookshelfViewState();
    }
  }

  void _openHostedLibrary() {
    _resetHostedLibraryFilters();
    context.go('/reader?view=library');
  }

  void _returnToHostedOverview() {
    _resetHostedLibraryFilters();
    context.go('/reader');
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(readerCenterControllerProvider);
    final hosted = MobileShellScope.isHosted(context);
    if (hosted && _showLibrary) {
      return ModuleEntryRefreshListener(
        modulePath: '/reader',
        onRefresh:
            () => unawaited(
              ref.read(readerCenterControllerProvider.notifier).refresh(),
            ),
        child: _buildHostedLibraryPage(stateAsync),
      );
    }
    return ModuleEntryRefreshListener(
      modulePath: '/reader',
      onRefresh:
          () => unawaited(
            ref.read(readerCenterControllerProvider.notifier).refresh(),
          ),
      child: ReaderPageScaffold(
        target: ReaderPageTarget.library,
        onRefresh: _onRefresh,
        // 书库网格自带滚动体：续页只追加、不裁剪，必须交给视口惰性构建，
        // 否则滚到第 6 页时同屏挂着 300 张卡片与 300 个封面请求。
        childOwnScroll: true,
        // 阅读首页保持内容优先；完整书库由 _buildHostedLibraryPage 承接。
        header:
            hosted
                ? null
                : stateAsync.asData?.value == null
                ? null
                : _LibraryHeader(
                  itemCount: stateAsync.asData!.value.visibleItems.length,
                  searchController: _searchController,
                  segment: stateAsync.asData!.value.librarySegment,
                  onSearchChanged: (value) {
                    ref
                        .read(readerCenterControllerProvider.notifier)
                        .setSearchQuery(value);
                  },
                  onSegmentChanged:
                      (segment) => ref
                          .read(readerCenterControllerProvider.notifier)
                          .selectLibrarySegment(segment),
                ),
        child: ReaderParseFeedback(
          child: InfiniteScrollTrigger(
            enabled:
                (stateAsync.asData?.value.itemsHasMore ?? false) &&
                !(stateAsync.asData?.value.itemsLoadingMore ?? false),
            onLoadMore:
                () =>
                    ref
                        .read(readerCenterControllerProvider.notifier)
                        .loadMoreItems(),
            child: stateAsync.when(
              data: _buildContent,
              error:
                  (error, stackTrace) => _buildScrollHost([
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppErrorView(
                        message:
                            describeUserFacingError(
                              error,
                              l10n: AppLocalizations.of(context),
                            ).displayMessage,
                        onRetry:
                            () =>
                                ref.invalidate(readerCenterControllerProvider),
                      ),
                    ),
                  ]),
              loading:
                  () => _buildScrollHost([
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppLoading(),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }

  /// 内容滚动体：页面自带滚动，骨架不再包一层 SingleChildScrollView。
  ///
  /// 内边距与骨架默认取值一致（[ReaderPageScaffold.contentPaddingOf]），
  /// 所有内容以 sliver 形式交给同一个视口，网格只构建可见范围。
  Widget _buildScrollHost(List<Widget> slivers) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverPadding(
          padding: ReaderPageScaffold.contentPaddingOf(context),
          sliver: SliverMainAxisGroup(slivers: slivers),
        ),
      ],
    );
  }

  Widget _buildHostedLibraryPage(AsyncValue<ReaderCenterState> stateAsync) {
    final l10n = AppLocalizations.of(context);
    final data = stateAsync.asData?.value;
    if (data == null) {
      return ReaderPageScaffold(
        target: ReaderPageTarget.library,
        hostedSurface: true,
        header: MobileModuleHeader(
          title: l10n.readerNavLibrary,
          subtitle: l10n.readerNavLibrary,
          onBack: () => exitDetailRoute(context, fallbackRoute: '/reader'),
        ),
        child:
            stateAsync.hasError
                ? AppErrorView(
                  message: userFacingErrorText(stateAsync.error!, l10n: l10n),
                  onRetry: () => ref.invalidate(readerCenterControllerProvider),
                )
                : const SizedBox(height: 160, child: AppLoading()),
      );
    }
    final libraryView = _hostedLibraryView;
    final layout = libraryView.layout ?? ReaderShelfLayout.grid;
    final allItems = data.items;
    final filtered = filterReaderBookshelf(allItems, libraryView);
    scheduleReaderPageFill(
      ref,
      visibleCount: filtered.length,
      hasMore: data.itemsHasMore,
      isLoadingMore: data.itemsLoadingMore,
    );
    final importJobs = ref.watch(readerImportQueueProvider);

    Future<void> markItemStatus(ReaderItem item, {required bool read}) async {
      try {
        final progressSync = ref.read(readerProgressSyncServiceProvider);
        if (read) {
          await progressSync.markRead(item);
        } else {
          await progressSync.markUnread(item);
        }
        if (!mounted) return;
        ref.invalidate(readerBookshelfControllerProvider);
        ref.invalidate(readerCenterControllerProvider);
        ref.invalidate(readerDashboardProvider);
        ref.invalidate(readerStatsProvider);
        showReaderSnackBar(
          context,
          read ? l10n.desktopBookMarkedRead : l10n.desktopBookMarkedUnread,
        );
      } on Exception {
        if (!mounted) return;
        showReaderSnackBar(context, l10n.readerOperationFailed);
      }
    }

    return ReaderMobileCatalogView(
      isShelfPage: false,
      title: l10n.readerNavLibrary,
      allItems: allItems,
      filteredItems: filtered,
      view: libraryView.copyWith(layout: layout),
      headerAction: ReaderLibraryImportAction(
        style: ImportButtonStyle.outlinedButton,
        label: l10n.filesImport,
        buttonBuilder:
            (btnContext, {required onPressed, required busy}) =>
                MediaQuery.sizeOf(btnContext).shortestSide >= 700
                    ? TabletTopbarActionButton(
                      tooltip: l10n.filesImport,
                      icon: OmniIcons.plus,
                      onTap: onPressed ?? () {},
                    )
                    : MobileGlassIconButton(
                      tooltip: l10n.filesImport,
                      vector: OmniIcons.plus,
                      onPressed: onPressed ?? () {},
                    ),
      ),
      onBack: _returnToHostedOverview,
      onOpenBookshelf: () => context.go('/reader/bookshelf'),
      onRefresh: _onRefresh,
      onSearch: (value) {
        setState(
          () => _hostedLibraryView = _hostedLibraryView.copyWith(search: value),
        );
      },
      onStatus: (value) {
        setState(
          () => _hostedLibraryView = _hostedLibraryView.copyWith(status: value),
        );
      },
      onType: (value) {
        setState(
          () =>
              _hostedLibraryView = _hostedLibraryView.copyWith(
                type: value,
                clearType: value == null,
              ),
        );
      },
      onGenre: (value) {
        setState(
          () =>
              _hostedLibraryView = _hostedLibraryView.copyWith(
                genre: value,
                clearGenre: value == null,
              ),
        );
      },
      onSort: (value) {
        setState(
          () => _hostedLibraryView = _hostedLibraryView.copyWith(sort: value),
        );
      },
      onSelectLayout: (target) {
        if (target != layout) {
          setState(
            () =>
                _hostedLibraryView = _hostedLibraryView.copyWith(
                  layout: target,
                ),
          );
        }
      },
      onClearFilters: _resetHostedLibraryFilters,
      onOpenItem: _onOpenItem,
      onToggleBookshelf: _onToggleBookshelf,
      onMarkReadSingle: (item) => markItemStatus(item, read: true),
      onMarkUnreadSingle: (item) => markItemStatus(item, read: false),
      onMarkSelectedRead: (ids) async {
        final targets = allItems.where((item) => ids.contains(item.id));
        try {
          final progressSync = ref.read(readerProgressSyncServiceProvider);
          for (final item in targets) {
            await progressSync.markRead(item);
          }
          if (!mounted) return;
          ref.invalidate(readerBookshelfControllerProvider);
          ref.invalidate(readerCenterControllerProvider);
          ref.invalidate(readerDashboardProvider);
          ref.invalidate(readerStatsProvider);
          showReaderSnackBar(context, l10n.desktopBookMarkedRead);
        } on Exception {
          if (!mounted) return;
          showReaderSnackBar(context, l10n.readerOperationFailed);
        }
      },
      onBulkShelfAction: (ids) async {
        try {
          await ref
              .read(readerCenterControllerProvider.notifier)
              .addManyToBookshelf(ids);
          if (!mounted) return;
          showReaderSnackBar(context, l10n.readerAddedToBookshelf);
        } on Exception {
          if (!mounted) return;
          showReaderSnackBar(context, l10n.readerOperationFailed);
        }
      },
      hasMore: data.itemsHasMore,
      loadingMore: data.itemsLoadingMore,
      onLoadMore:
          () => unawaited(
            ref.read(readerCenterControllerProvider.notifier).loadMoreItems(),
          ),
      errorBanner:
          data.errorMessage == null
              ? null
              : MaterialBanner(
                content: Text(data.errorMessage!),
                actions: [
                  TextButton(
                    onPressed:
                        () =>
                            ref
                                .read(readerCenterControllerProvider.notifier)
                                .clearError(),
                    child: Text(l10n.readerClose),
                  ),
                ],
              ),
      topBanner:
          importJobs.isEmpty
              ? null
              : Column(
                children: [
                  for (final job in importJobs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ImportJobRow(job: job),
                    ),
                ],
              ),
    );
  }

  Widget _buildContent(ReaderCenterState data) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final visibleItems = data.visibleItems;
    scheduleReaderPageFill(
      ref,
      visibleCount: visibleItems.length,
      hasMore: data.itemsHasMore,
      isLoadingMore: data.itemsLoadingMore,
    );
    final importJobs = ref.watch(readerImportQueueProvider);
    final browseAll =
        data.librarySegment == ReaderLibrarySegment.all &&
        data.searchQuery.trim().isEmpty;

    final slivers = <Widget>[
      if (data.errorMessage != null)
        SliverToBoxAdapter(
          child: MaterialBanner(
            content: Text(data.errorMessage!),
            actions: [
              TextButton(
                onPressed:
                    () =>
                        ref
                            .read(readerCenterControllerProvider.notifier)
                            .clearError(),
                child: Text(l10n.readerClose),
              ),
            ],
          ),
        ),
      if (importJobs.isNotEmpty)
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 8),
              for (final job in importJobs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ImportJobRow(job: job),
                ),
            ],
          ),
        ),
    ];

    if (hosted && !_showLibrary) {
      final tabletEmbedded = MobileShellScope.isTabletEmbedded(context);
      if (tabletEmbedded) {
        final gutter = TabletV2Tokens.gutterFor(
          MediaQuery.sizeOf(context).width,
        );
        final topbarHeight = TabletTopbar.estimatedHeight(
          context,
          hasSubtitle: l10n.mobileSpaceReaderSubtitle.isNotEmpty,
        );
        slivers.insert(
          0,
          SliverToBoxAdapter(child: SizedBox(height: topbarHeight + 14.0)),
        );
        slivers.add(
          SliverToBoxAdapter(child: _buildHostedSpace(data, visibleItems)),
        );
        return MobilePageSurface(
          exposeBackdrop: true,
          child: TabletFloatingTopbarViewport(
            horizontalPadding: gutter,
            topbar: TabletTopbar(
              title: l10n.mobileNavReader,
              subtitle: l10n.mobileSpaceReaderSubtitle,
              searchPlaceholder: l10n.searchTitle,
              onSearchTap: () => context.push('/search?scope=reader'),
              actions: [
                ReaderLibraryImportAction(
                  style: ImportButtonStyle.outlinedButton,
                  label: l10n.filesImport,
                  buttonBuilder:
                      (btnContext, {required onPressed, required busy}) =>
                          TabletTopbarActionButton(
                            tooltip: l10n.filesImport,
                            icon: OmniIcons.plus,
                            onTap: onPressed ?? () {},
                          ),
                ),
              ],
            ),
            child: _buildScrollHost(slivers),
          ),
        );
      }
      slivers.insert(
        0,
        SliverToBoxAdapter(
          child: MobilePageScrollHead(
            title: l10n.mobileNavReader,
            subtitle: l10n.mobileSpaceReaderSubtitle,
          ),
        ),
      );
      slivers.add(
        SliverToBoxAdapter(child: _buildHostedSpace(data, visibleItems)),
      );
      return _buildScrollHost(slivers);
    }

    final showContinue = !hosted && browseAll && data.continueItems.isNotEmpty;
    if (showContinue) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _ContinueSection(
              items: data.continueItems.take(6).toList(),
              onOpenItem: _openContinueReading,
            ),
          ),
        ),
      );
    }
    slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 32)));
    slivers.add(
      visibleItems.isEmpty
          ? SliverToBoxAdapter(
            child: ReaderEmptyState(
              title: l10n.readerEmptyHint,
              subtitle: l10n.readerEmptyHintDesc,
              icon: Icons.library_books_outlined,
              action: ReaderLibraryImportAction(
                style: ImportButtonStyle.filledButton,
                label: l10n.readerImportBooks,
              ),
            ),
          )
          : _LibraryGridSliver(
            items: visibleItems,
            onOpenItem: _onOpenItem,
            onToggleBookshelf: _onToggleBookshelf,
            onDeleteItem: _onDeleteItem,
            foldSeries: false,
          ),
    );
    return _buildScrollHost(slivers);
  }

  /// 托管态 Reader 空间：样例 shelf 视图四段（特写/洞察/书轨/最近笔记）。
  Widget _buildHostedSpace(
    ReaderCenterState data,
    List<ReaderItem> visibleItems,
  ) {
    final l10n = AppLocalizations.of(context);
    // 复用控制器随下拉刷新一起更新的 dashboard：单独 watch readerDashboardProvider
    // 拿到的是没跟着刷新的旧缓存，导入或读完一本书后特写与书轨仍显示上一批书。
    final shelfState =
        ref.watch(readerBookshelfControllerProvider).asData?.value;
    final allItems = <String, ReaderItem>{
      for (final item in <ReaderItem>[
        ...data.items,
        ...data.dashboard.recentItems,
        ...data.continueItems,
        ...?shelfState?.items,
      ])
        item.id: item,
    }.values.toList(growable: false);
    final recent = <String, ReaderItem>{
      for (final item in <ReaderItem>[
        ...data.dashboard.recentItems,
        ...data.continueItems,
      ])
        item.id: item,
    }.values.toList(growable: false);
    final pool = recent.isNotEmpty ? recent : visibleItems;
    final feature = data.continueItems.firstOrNull ?? pool.firstOrNull;
    final shelfItems =
        shelfState?.items ??
        allItems.where((item) => item.addedToBookshelf).toList(growable: false);
    final today = DateTime.now();
    final freshItems =
        data.dashboard.itemsAddedToday == 0
            ? const <ReaderItem>[]
            : allItems
                .where((item) {
                  final addedAt = item.createdAt?.toLocal();
                  return addedAt != null &&
                      addedAt.year == today.year &&
                      addedAt.month == today.month &&
                      addedAt.day == today.day;
                })
                .toList(growable: false);
    final libraryItems = [...allItems]..sort(
      (a, b) => (b.updatedAt ?? b.createdAt ?? DateTime(0)).compareTo(
        a.updatedAt ?? a.createdAt ?? DateTime(0),
      ),
    );

    final overview = ref.watch(readerStatsOverviewProvider).asData?.value;

    final annotations =
        ref.watch(readerRecentAnnotationsProvider).asData?.value ??
        const <ReaderAnnotation>[];
    final notes = <ReaderSpaceNote>[
      for (final annotation in annotations)
        if ((annotation.highlightText ?? annotation.note)?.isNotEmpty == true)
          ReaderSpaceNote(
            annotationId: annotation.id,
            itemId: annotation.readerItemId,
            quote: annotation.highlightText ?? annotation.note ?? '',
            createdAt: annotation.createdAt,
          ),
    ];
    final bookTitles = <String, String>{
      for (final item in allItems)
        if (item.id.isNotEmpty) item.id: item.title,
    };

    if (feature == null && allItems.isEmpty) {
      // 整库为空：居中空态 + 导入 CTA（空态须可行动，而非纯提示）。
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EnvEmptyState(
            icon: OmniIcons.book,
            title: l10n.libraryEmptyBooksTitle,
            message: l10n.libraryEmptyBooksMessage,
          ),
          const SizedBox(height: 4),
          Center(
            child: ReaderLibraryImportAction(
              style: ImportButtonStyle.outlinedButton,
              label: l10n.readerImportBooks,
            ),
          ),
        ],
      );
    }
    return ReaderSpaceContent(
      featureItem: feature,
      freshItems: freshItems,
      recentItems: recent,
      shelfItems: shelfItems,
      shelfHasMore: shelfState?.hasMore ?? false,
      shelfLoadingMore: shelfState?.loadingMore ?? false,
      onLoadMoreShelf:
          () => unawaited(
            ref.read(readerBookshelfControllerProvider.notifier).loadMore(),
          ),
      libraryItems: libraryItems,
      libraryHasMore: data.itemsHasMore,
      libraryLoadingMore: data.itemsLoadingMore,
      libraryTotalCount:
          data.dashboard.overview.totalItems > libraryItems.length
              ? data.dashboard.overview.totalItems
              : libraryItems.length,
      onLoadMoreLibrary:
          () => unawaited(
            ref.read(readerCenterControllerProvider.notifier).loadMoreItems(),
          ),
      notes: notes,
      bookTitles: bookTitles,
      insightInProgress: overview?.inProgressCount ?? 0,
      insightFinished: overview?.completedCount ?? 0,
      dailyMinutes: overview?.dailyMinutes ?? const [],
      onResume: _openContinueReading,
      onOpenItem: _onOpenItem,
      onOpenBookshelf: () => context.push('/reader/bookshelf'),
      onOpenLibrary: _openHostedLibrary,
      onOpenStats: () => context.push('/reader/stats'),
    );
  }

  /// 书库/书架卡片：一律先进入详情页。
  void _onOpenItem(ReaderItem item) {
    if (item.id.isEmpty) {
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerOperationFailed,
      );
      return;
    }
    context.push('/reader/items/${Uri.encodeComponent(item.id)}');
  }

  /// 继续阅读卡：直接打开阅读器（定位到上次章节），返回时回到当前页。
  ///
  /// 漫画与 PDF 先按形态分流：它们的进度记录借用同一张进度表，但章节语义不同
  /// ——PDF 上报固定写 `chapterId: 'pdf'`，漫画上报不带章节，按文本章节路由
  /// 会把它们推进 `ReaderViewPage` 或退回详情页。
  Future<void> _openContinueReading(ReaderItem item) async {
    if (item.id.isEmpty) {
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerOperationFailed,
      );
      return;
    }
    if (item.isComic) {
      context.push('/reader/comics/${Uri.encodeComponent(item.id)}/read');
      return;
    }
    if (item.itemType.toUpperCase() == 'PDF') {
      context.push('/reader/pdfs/${Uri.encodeComponent(item.id)}/read');
      return;
    }
    final localSnapshot = ReaderProgressSnapshot.fromLocal(
      await ReaderLocalProgress.loadLatest(item.id),
    );
    if (!mounted) {
      return;
    }
    // 跨设备：并行取服务器进度（500ms 超时兜底），按 updatedAt 取全局
    // 最新解析章节；服务器不可达时退回本地，阅读器内加载层仍会修正。
    ReaderProgressSnapshot? serverSnapshot;
    try {
      final detail = await ref
          .read(readerItemDetailProvider(item.id).future)
          .timeout(const Duration(milliseconds: 500));
      serverSnapshot = ReaderProgressSnapshot.fromServer(detail.progress);
    } on Exception {
      serverSnapshot = null;
    }
    if (!mounted) {
      return;
    }
    final best = ReaderProgressSnapshot.latest(localSnapshot, serverSnapshot);
    if (best != null && best.hasReadableProgress) {
      final chapterId = Uri.encodeComponent(best.chapterId);
      context.push(
        '/reader/items/${Uri.encodeComponent(item.id)}/chapters/$chapterId',
      );
      return;
    }
    context.push('/reader/items/${Uri.encodeComponent(item.id)}');
  }

  Future<void> _onToggleBookshelf(ReaderItem item) async {
    try {
      final result = await ref
          .read(readerCenterControllerProvider.notifier)
          .setBookshelf(item.id, onBookshelf: !item.addedToBookshelf);
      if (mounted) {
        showReaderSnackBar(
          context,
          result.addedToBookshelf
              ? AppLocalizations.of(context).readerAddedToBookshelf
              : AppLocalizations.of(context).readerRemovedFromBookshelf,
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        showReaderSnackBar(
          context,
          describeUserFacingError(
            error,
            l10n: AppLocalizations.of(context),
          ).displayMessage,
        );
      }
    }
  }

  Future<void> _onDeleteItem(ReaderItem item) async {
    try {
      await ref
          .read(readerCenterControllerProvider.notifier)
          .deleteItem(item.id);
      if (!mounted) return;
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerDeletedItem(item.title),
      );
    } on Exception catch (error) {
      if (mounted) {
        showReaderSnackBar(
          context,
          describeUserFacingError(
            error,
            l10n: AppLocalizations.of(context),
          ).displayMessage,
        );
      }
    }
  }
}

/// 书库页头：标题 + 搜索 + 过滤页签 + 排序。
class _LibraryHeader extends StatelessWidget {
  const _LibraryHeader({
    required this.itemCount,
    required this.searchController,
    required this.segment,
    required this.onSearchChanged,
    required this.onSegmentChanged,
  });

  final int itemCount;
  final TextEditingController searchController;
  final ReaderLibrarySegment segment;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<ReaderLibrarySegment> onSegmentChanged;

  @override
  Widget build(BuildContext context) {
    final rc = context.readerColors;
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final ink = hosted ? context.env.ink : rc.onSurface;
    final muted = hosted ? context.env.inkMuted : rc.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              l10n.readerNavLibrary,
              style: TextStyle(
                color: ink,
                fontSize: MediaQuery.sizeOf(context).width >= 1024 ? 36 : 30,
                height: 1.15,
                fontFamily: kReaderSerifFamily,
                fontStyle: FontStyle.italic,
                letterSpacing: -0.5,
              ),
            ),
            const Spacer(),
            Text(
              '$itemCount',
              style: TextStyle(
                color: muted,
                fontSize: AppTypography.bodySmall,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            // 托管态模块顶栏隐藏，导入入口承接至书库页头。
            if (hosted) ...[const SizedBox(width: 12), _LibraryImportButton()],
          ],
        ),
        const SizedBox(height: 18),
        _SearchAndFilterRow(
          searchController: searchController,
          segment: segment,
          onSearchChanged: onSearchChanged,
          onSegmentChanged: onSegmentChanged,
        ),
      ],
    );
  }
}

/// 托管态书库页头的导入入口（模块顶栏隐藏后由页头承接）。
class _LibraryImportButton extends StatelessWidget {
  const _LibraryImportButton();

  @override
  Widget build(BuildContext context) {
    return const ReaderLibraryImportAction();
  }
}

/// 搜索框 + 下划线过滤页签 + 排序刷新。
class _SearchAndFilterRow extends StatelessWidget {
  const _SearchAndFilterRow({
    required this.searchController,
    required this.segment,
    required this.onSearchChanged,
    required this.onSegmentChanged,
  });

  final TextEditingController searchController;
  final ReaderLibrarySegment segment;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<ReaderLibrarySegment> onSegmentChanged;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final divider =
        hosted
            ? context.env.line13
            : context.readerColors.outlineVariant.withValues(alpha: 0.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 10,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280, minWidth: 160),
              child: ReaderSearchField(
                controller: searchController,
                onChanged: onSearchChanged,
              ),
            ),
            _FilterTabs(segment: segment, onChanged: onSegmentChanged),
          ],
        ),
        const SizedBox(height: 16),
        Container(height: 1, color: divider),
      ],
    );
  }
}

/// 下划线过滤页签（全部 / 书籍 / 漫画）。
class _FilterTabs extends StatelessWidget {
  const _FilterTabs({required this.segment, required this.onChanged});

  final ReaderLibrarySegment segment;
  final ValueChanged<ReaderLibrarySegment> onChanged;

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final l10n = AppLocalizations.of(context);
    if (hosted) {
      return MobileSegmentedControl<ReaderLibrarySegment>(
        values: ReaderLibrarySegment.values,
        selected: segment,
        labelBuilder:
            (s) => switch (s) {
              ReaderLibrarySegment.all => l10n.readerSegmentAll,
              ReaderLibrarySegment.books => l10n.readerSegmentBooks,
              ReaderLibrarySegment.comics => l10n.readerSegmentComics,
            },
        onSelected: onChanged,
      );
    }
    final rc = context.readerColors;
    final ink = rc.onSurface;
    final muted = rc.onSurfaceVariant;
    final indicator = rc.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children:
          ReaderLibrarySegment.values.map((s) {
            final selected = s == segment;
            return InkWell(
              onTap: () => onChanged(s),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                height: 32,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: selected ? indicator : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  switch (s) {
                    ReaderLibrarySegment.all => l10n.readerSegmentAll,
                    ReaderLibrarySegment.books => l10n.readerSegmentBooks,
                    ReaderLibrarySegment.comics => l10n.readerSegmentComics,
                  },
                  style: TextStyle(
                    fontSize: AppTypography.bodyMedium,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? ink : muted,
                  ),
                ),
              ),
            );
          }).toList(),
    );
  }
}

/// 继续阅读横滑区。
class _ContinueSection extends StatelessWidget {
  const _ContinueSection({required this.items, required this.onOpenItem});

  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final muted =
        MobileShellScope.isHosted(context)
            ? context.env.inkMuted
            : context.readerColors.onSurfaceVariant;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.readerContinueReading,
          style: TextStyle(
            color: muted,
            // ignore: font_size_whitelist
            fontSize: 10,
            height: 1.2,
            letterSpacing: 2.4,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final item in items) ...[
                ReaderContinueCard(item: item, onTap: () => onOpenItem(item)),
                const SizedBox(width: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// 书库网格 sliver：封面 + 标题作者，交给视口按需构建。
///
/// 条目由 controller 滚动续页累积（只追加不裁剪），因此这里必须是真正的
/// `SliverGrid` 而不是 `shrinkWrap` 网格：后者会把已加载的全部条目一次实例化。
class _LibraryGridSliver extends StatelessWidget {
  const _LibraryGridSliver({
    required this.items,
    required this.onOpenItem,
    this.onToggleBookshelf,
    this.onDeleteItem,
    this.foldSeries = false,
  });

  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpenItem;
  final ValueChanged<ReaderItem>? onToggleBookshelf;
  final ValueChanged<ReaderItem>? onDeleteItem;
  final bool foldSeries;

  @override
  Widget build(BuildContext context) {
    final groups =
        foldSeries
            ? groupReaderSeries(items)
            : [
              for (final item in items)
                ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]),
            ];
    // 列数与卡片高度都由可用横向尺寸决定，sliver 约束直接给出该尺寸。
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final columns = _columnCount(width);
        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 16,
            mainAxisSpacing: 20,
            mainAxisExtent: _tileHeight(context, width, columns),
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final group = groups[index];
            final item = group.item;
            return ReaderLibraryGridCard(
              item: item,
              onTap: () => onOpenItem(item),
              onToggleBookshelf: onToggleBookshelf,
              onDelete: onDeleteItem == null ? null : () => onDeleteItem!(item),
              // 只有主网格参与转场：上方「继续阅读」横滑轨同屏出现同一条目。
              enableHero: true,
              showBookshelfAction: MobileShellScope.isHosted(context),
              seriesVolumeCount: group.volumes.length,
            );
          }, childCount: groups.length),
        );
      },
    );
  }

  int _columnCount(double width) {
    // 比原配置多一列：封面仍 2:3，但单卡更窄更矮。
    if (width >= 1280) return 7;
    if (width >= 1024) return 6;
    if (width >= 640) return 5;
    return 3;
  }

  double _tileHeight(BuildContext context, double width, int columns) {
    final tileWidth = (width - 16.0 * (columns - 1)) / columns;
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    // 恢复原先 2:3 封面比例；文字区略压（标题两行 + 作者一行）。
    return tileWidth * 1.5 + 6 + 34.0 * textScale + 14.0 * textScale + 2;
  }
}
