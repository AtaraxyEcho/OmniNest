import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:omninest/app/desktop/desktop_ambient_hints.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_book_metadata_dialog.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_media_import_dialog.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_progress_sync_service.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';
import 'package:omninest/features/reader/application/reader_import_queue_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart'
    show readerApiProvider, ReaderCenterState;
import 'package:omninest/features/files/media_import_ui.dart'
    show ImportButtonStyle;
import 'package:omninest/features/reader/presentation/widgets/reader_library_import_action.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_series_group.dart';

/// 桌面阅读页（样例 `Reader.tsx`）。
///
/// 两档视图：Overview 是「继续阅读」大卡 + 洞察卡 + 状态筛选书架；

/// Library 是完整清单（搜索/排序/标签/网格-列表切换）。
part 'desktop_reader_book_card.dart';

enum DesktopReaderFilter { all, inProgress, finished, unread }

class DesktopReaderPage extends ConsumerStatefulWidget {
  const DesktopReaderPage({
    this.initialLibrary = false,
    this.initialBookshelf = false,
    super.key,
  });

  /// 书架深链在桌面复用原型的 Library 视图，移动端仍由独立书架页承载。
  final bool initialLibrary;

  /// 书架深链直接进入独立的书架列表视图。
  final bool initialBookshelf;

  @override
  ConsumerState<DesktopReaderPage> createState() => _DesktopReaderPageState();
}

enum _ReaderView { overview, bookshelf, library }

class _DesktopReaderPageState extends ConsumerState<DesktopReaderPage> {
  DesktopReaderFilter _filter = DesktopReaderFilter.all;
  late _ReaderView _view =
      widget.initialBookshelf
          ? _ReaderView.bookshelf
          : widget.initialLibrary
          ? _ReaderView.library
          : _ReaderView.overview;
  final TextEditingController _librarySearch = TextEditingController();
  _ReaderSort _librarySort = _ReaderSort.recent;
  _ReaderType _libraryType = _ReaderType.all;
  String? _libraryGenre;
  bool _libraryGrid = true;

  @override
  void didUpdateWidget(covariant DesktopReaderPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLibrary != widget.initialLibrary ||
        oldWidget.initialBookshelf != widget.initialBookshelf) {
      _view =
          widget.initialBookshelf
              ? _ReaderView.bookshelf
              : widget.initialLibrary
              ? _ReaderView.library
              : _ReaderView.overview;
    }
  }

  @override
  void dispose() {
    _librarySearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final centerAsync = ref.watch(readerCenterControllerProvider);
    final center = centerAsync.asData?.value;
    final dashboard = center?.dashboard;
    final readingStats = ref.watch(readerStatsProvider).asData?.value;
    final bookshelfAsync = ref.watch(readerBookshelfControllerProvider);
    final bookshelfState = bookshelfAsync.asData?.value;
    if (dashboard == null && centerAsync.hasError) {
      return DesktopErrorView(
        message: failureToast(
          l10n,
          l10n.readerLibraryLoadFailed,
          centerAsync.error ?? l10n.readerLibraryLoadFailed,
        ),
        onRetry: () => ref.invalidate(readerCenterControllerProvider),
      );
    }

    return DesktopSkeletonSwitcher(
      regionId: 'desktop-reader-home',
      hasData: dashboard != null,
      loading: dashboard == null,
      skeleton: const _ReaderPageSkeleton(),
      child:
          dashboard == null
              ? const SizedBox.shrink()
              : _buildLoadedPage(
                context: context,
                l10n: l10n,
                center: center,
                dashboard: dashboard,
                readingStats: readingStats,
                bookshelfState: bookshelfState,
              ),
    );
  }

  Widget _buildLoadedPage({
    required BuildContext context,
    required AppLocalizations l10n,
    required ReaderCenterState? center,
    required ReaderDashboard dashboard,
    required ReaderReadingStats? readingStats,
    required ReaderBookshelfState? bookshelfState,
  }) {
    final items = <ReaderItem>[
      ...?center?.items,
      ...dashboard.recentItems,
      ...dashboard.continueReading,
    ];
    final unique =
        <String, ReaderItem>{
          for (final item in items) item.id: item,
        }.values.toList();

    final current =
        dashboard.continueReading.isNotEmpty
            ? dashboard.continueReading.first
            : (unique.isEmpty ? null : unique.first);

    final books = unique
        .where((item) => !item.isDisplayedAsComic)
        .toList(growable: false);
    final comics = unique
        .where((item) => item.isDisplayedAsComic)
        .toList(growable: false);
    final recentItems = <String, ReaderItem>{
      for (final item in [
        ...dashboard.recentItems,
        ...dashboard.continueReading,
      ])
        item.id: item,
    }.values.take(6).toList(growable: false);
    final shelfItems =
        bookshelfState?.items ??
        unique.where((item) => item.addedToBookshelf).toList(growable: false);

    final libraryQuery = _buildReaderLibraryQuery(
      items: _view == _ReaderView.bookshelf ? shelfItems : unique,
      searchText: _librarySearch.text,
      status: _filter,
      type: _libraryType,
      genre: _libraryGenre,
      sort: _librarySort,
    );

    final headerTitle = switch (_view) {
      _ReaderView.overview => l10n.desktopNavReader,
      _ReaderView.bookshelf => l10n.readerNavBookshelf,
      _ReaderView.library => l10n.desktopReaderLibraryView,
    };
    final headerCount = switch (_view) {
      _ReaderView.overview =>
        dashboard.overview.totalItems > 0
            ? l10n.desktopReaderTitleCount(dashboard.overview.totalItems)
            : null,
      _ReaderView.bookshelf => l10n.desktopReaderTitleCount(
        libraryQuery.visible.length,
      ),
      _ReaderView.library => l10n.desktopReaderTitleCount(
        libraryQuery.visible.length,
      ),
    };
    final pageHead = DesktopPageHead(
      title: headerTitle,
      countLabel: headerCount,
      leading:
          _view == _ReaderView.overview
              ? null
              : DesktopButton.iconOnly(
                icon: DesktopIcons.left,
                variant: DesktopButtonVariant.soft,
                subtle: true,
                topZone: true,
                tooltip: l10n.desktopReaderOverview,
                onPressed: () => setState(() => _view = _ReaderView.overview),
              ),
      sticky: true,
      actions: [
        DesktopSeg<_ReaderView>(
          options: _ReaderView.values,
          value: _view,
          topZone: true,
          labelOf:
              (value) => switch (value) {
                _ReaderView.overview => l10n.desktopReaderOverview,
                _ReaderView.bookshelf => l10n.readerNavBookshelf,
                _ReaderView.library => l10n.desktopReaderLibraryView,
              },
          onChanged: (value) => setState(() => _view = value),
        ),
      ],
      secondaryActions: [
        ReaderLibraryImportAction(
          style: ImportButtonStyle.outlinedButton,
          label: l10n.filesImport,
          onPressedOverride: () => unawaited(_openImportDialog()),
          buttonBuilder:
              (context, {required onPressed, required busy}) => DesktopButton(
                label: l10n.filesImport,
                icon: DesktopIcons.upload,
                variant: DesktopButtonVariant.soft,
                subtle: true,
                topZone: true,
                onPressed: onPressed,
                busy: busy,
              ),
        ),
      ],
    );

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
            notification.metrics.axis != Axis.vertical ||
            notification is! ScrollUpdateNotification) {
          return false;
        }
        if (_view == _ReaderView.bookshelf &&
            notification.metrics.extentAfter < 360 &&
            bookshelfState?.hasMore == true &&
            bookshelfState?.loadingMore != true) {
          unawaited(
            ref.read(readerBookshelfControllerProvider.notifier).loadMore(),
          );
        } else if (_view == _ReaderView.library &&
            notification.metrics.extentAfter < 360 &&
            center?.itemsHasMore == true &&
            center?.itemsLoadingMore != true) {
          unawaited(
            ref.read(readerCenterControllerProvider.notifier).loadMoreItems(),
          );
        }
        return false;
      },
      child: DesktopSliverPage(
        scrollStorageKey: const PageStorageKey<String>('desktop-reader-scroll'),
        topPadding: DesktopMetrics.pageTopPaddingCompact,
        slivers: [
          // 始终保持固定 Column 结构，避免「总览 ↔ 书架/书库」切换时卸载重建
          // DesktopPageHead / DesktopSeg 导致滑块跳变。
          DesktopStickySliver(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pageHead,
                if (_view == _ReaderView.library ||
                    _view == _ReaderView.bookshelf)
                  _ReaderLibraryStickyBar(
                    search: _librarySearch,
                    type: _libraryType,
                    sort: _librarySort,
                    grid: _libraryGrid,
                    status: _filter,
                    genre: _libraryGenre,
                    genres: libraryQuery.genres,
                    visibleCount: libraryQuery.visible.length,
                    hasActiveFilters:
                        _librarySearch.text.trim().isNotEmpty ||
                        _filter != DesktopReaderFilter.all ||
                        _libraryType != _ReaderType.all ||
                        _libraryGenre != null,
                    onSearchChanged: () => setState(() {}),
                    onTypeChanged:
                        (value) => setState(() {
                          _libraryType = value;
                          _libraryGenre = null;
                        }),
                    onSortChanged:
                        (value) => setState(() => _librarySort = value),
                    onGridChanged:
                        (grid) => setState(() => _libraryGrid = grid),
                    onStatus: (value) => setState(() => _filter = value),
                    onGenre: (value) => setState(() => _libraryGenre = value),
                    onClearFilters:
                        () => setState(() {
                          _librarySearch.clear();
                          _filter = DesktopReaderFilter.all;
                          _libraryType = _ReaderType.all;
                          _libraryGenre = null;
                        }),
                  ),
              ],
            ),
          ),
          if (_view == _ReaderView.library ||
              _view == _ReaderView.bookshelf) ...[
            ..._buildReaderLibrarySlivers(
              context: context,
              query: libraryQuery,
              loadingMore:
                  _view == _ReaderView.bookshelf
                      ? bookshelfState?.loadingMore ?? false
                      : center?.itemsLoadingMore ?? false,
              grid: _libraryGrid,
              bookshelf: _view == _ReaderView.bookshelf,
              bookshelfEmpty:
                  _view == _ReaderView.bookshelf &&
                  (bookshelfState?.totalElements ?? 0) == 0,
              foldSeries: _librarySearch.text.trim().isEmpty,
              onBrowse: () => setState(() => _view = _ReaderView.library),
              onOpen: _openBook,
              onRead: (item) => unawaited(_openContinueReading(item)),
            ),
          ] else ...[
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final insights = _InsightRow(
                        books: books.length,
                        comics: comics.length,
                        readingHours:
                            readingStats == null
                                ? '—'
                                : (readingStats.totalMinutesThisWeek / 60)
                                    .toStringAsFixed(1),
                        streakDays: readingStats?.currentStreak,
                        dailyReading: dashboard.overview.dailyReading,
                        columns: constraints.maxWidth >= 860 ? 4 : 2,
                      );
                      if (current == null) {
                        return insights;
                      }
                      if (constraints.maxWidth < 1020) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _ContinueCard(
                              item: current,
                              availableWidth: constraints.maxWidth,
                              onContinue: _openContinueReading,
                              onOpen: _openBook,
                            ),
                            const SizedBox(height: 24),
                            insights,
                          ],
                        );
                      }
                      final insightWidth = math.max(
                        320.0,
                        (constraints.maxWidth - 24) / 2.5,
                      );
                      final resumeWidth = math.max(
                        0.0,
                        constraints.maxWidth - 24 - insightWidth,
                      );
                      // 并排分栏时统计卡固定 2×2 宫格（对齐原型 .i-cards，4K 不拆成 4×1）。
                      final alignedInsights = _InsightRow(
                        books: books.length,
                        comics: comics.length,
                        readingHours:
                            readingStats == null
                                ? '—'
                                : (readingStats.totalMinutesThisWeek / 60)
                                    .toStringAsFixed(1),
                        streakDays: readingStats?.currentStreak,
                        dailyReading: dashboard.overview.dailyReading,
                        columns: 2,
                      );
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _ContinueCard(
                                item: current,
                                availableWidth: resumeWidth,
                                onContinue: _openContinueReading,
                                onOpen: _openBook,
                              ),
                            ),
                            const SizedBox(width: 24),
                            SizedBox(
                              width: insightWidth,
                              child: alignedInsights,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 34),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 8),
                  if (recentItems.isNotEmpty)
                    _ShelfSection(
                      title: l10n.readerRecentTitle,
                      items: recentItems,
                      onOpen: _openBook,
                      onRead: (item) => unawaited(_openContinueReading(item)),
                      onSeeAll:
                          () => setState(() => _view = _ReaderView.library),
                      showAction: false,
                    ),
                  _ShelfSection(
                    title: l10n.readerNavBookshelf,
                    items: shelfItems,
                    onOpen: _openBook,
                    onRead: (item) => unawaited(_openContinueReading(item)),
                    onSeeAll:
                        () => setState(() => _view = _ReaderView.bookshelf),
                    emptyMessage: l10n.readerShelfEmpty,
                    foldSeries: true,
                    horizontal: true,
                    hasMore: bookshelfState?.hasMore ?? false,
                    loadingMore: bookshelfState?.loadingMore ?? false,
                    onLoadMore:
                        () => unawaited(
                          ref
                              .read(readerBookshelfControllerProvider.notifier)
                              .loadMore(),
                        ),
                    railKey: const ValueKey<String>(
                      'desktop-reader-bookshelf-rail',
                    ),
                  ),
                  _ShelfSection(
                    title: l10n.readerNavLibrary,
                    items: unique,
                    onOpen: _openBook,
                    onRead: (item) => unawaited(_openContinueReading(item)),
                    onSeeAll: () => setState(() => _view = _ReaderView.library),
                    emptyMessage: l10n.desktopReaderEmpty,
                    foldSeries: true,
                    horizontal: true,
                    maxGroups: _kReaderOverviewLibraryRailLimit,
                    totalCount: math.max(
                      dashboard.overview.totalItems,
                      unique.length,
                    ),
                    hasMore: center?.itemsHasMore ?? false,
                    loadingMore: center?.itemsLoadingMore ?? false,
                    onLoadMore:
                        () => unawaited(
                          ref
                              .read(readerCenterControllerProvider.notifier)
                              .loadMoreItems(),
                        ),
                    railKey: const ValueKey<String>(
                      'desktop-reader-library-rail',
                    ),
                    seeAllCardKey: const ValueKey<String>(
                      'desktop-reader-library-see-all-card',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 样例 `ImportDialog(kind:"book")`：先选目录文件/本机文件与目标空间，
  /// 再按来源分派到阅读导入队列或 `/reader/import`。
  Future<void> _openImportDialog() async {
    final l10n = AppLocalizations.of(context);
    final selection = await showDesktopMediaImportDialog(
      context,
      kind: DesktopMediaImportKind.books,
      allowSharedSpace: true,
    );
    if (!mounted || !context.mounted || selection == null) return;
    final suffix =
        selection.space == DesktopImportSpace.shared
            ? l10n.desktopMediaImportSharedTaskSuffix
            : '';
    if (selection.deviceFiles.isNotEmpty) {
      ref
          .read(readerImportQueueProvider.notifier)
          .enqueue(selection.deviceFiles, spaceType: selection.spaceType);
      showDesktopToast(
        context,
        '${l10n.desktopMediaImportQueued(selection.deviceFiles.length)}$suffix',
        icon: DesktopIcons.download,
        actionLabel: l10n.desktopViewTasks,
        onAction:
            () => ref
                .read(desktopShellProvider.notifier)
                .setPanel(DesktopPanel.tasks),
      );
      return;
    }
    var imported = 0;
    for (final fileNodeId in selection.fileNodeIds) {
      try {
        await ref.read(readerApiProvider).importFile(fileNodeId: fileNodeId);
        imported++;
      } on Object catch (error) {
        if (!mounted || !context.mounted) return;
        showDesktopToast(
          context,
          failureToast(l10n, l10n.filesImport, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
    if (imported == 0 || !mounted || !context.mounted) return;
    await ref.read(readerCenterControllerProvider.notifier).refresh();
    if (!mounted || !context.mounted) return;
    showDesktopToast(
      context,
      '${l10n.importProcessing(imported)}$suffix',
      kind: DesktopToastKind.success,
      icon: DesktopIcons.check,
    );
  }

  void _rememberReaderAmbient(ReaderItem item) {
    ref
        .read(desktopAmbientHintProvider.notifier)
        .rememberReaderBook(
          item.coverUrl,
          DesktopPalette.bookToneFor(item.id).tone,
        );
  }

  void _openBook(ReaderItem item) {
    _rememberReaderAmbient(item);
    desktopPush(context, DesktopRoutes.bookDetail(item.id));
  }

  Future<void> _openContinueReading(ReaderItem item) async {
    if (item.id.isEmpty) {
      return;
    }
    _rememberReaderAmbient(item);
    final encodedId = Uri.encodeComponent(item.id);
    if (item.isComic) {
      desktopPush(context, '/reader/comics/$encodedId/read');
      return;
    }
    if (item.itemType.toUpperCase() == 'PDF') {
      desktopPush(context, '/reader/pdfs/$encodedId/read');
      return;
    }

    try {
      final detail = await ref
          .read(readerItemDetailProvider(item.id).future)
          .timeout(const Duration(milliseconds: 500));
      if (!mounted) {
        return;
      }
      final chapterId = detail.progress?.chapterId;
      if (chapterId == null || chapterId.isEmpty) {
        _openBook(item);
        return;
      }
      desktopPush(
        context,
        '/reader/items/$encodedId/chapters/${Uri.encodeComponent(chapterId)}',
      );
    } on Exception {
      if (mounted) {
        _openBook(item);
      }
    }
  }
}

/// Reader 首屏骨架：页头 + 继续阅读/洞察双栏占位 + 书架卡片网格。
class _ReaderPageSkeleton extends StatelessWidget {
  const _ReaderPageSkeleton();

  @override
  Widget build(BuildContext context) {
    return DesktopSliverPage(
      topPadding: DesktopMetrics.pageTopPaddingCompact,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DesktopSkeletonBox(width: 140, height: 11, radius: 5.5),
              const SizedBox(height: 10),
              const DesktopSkeletonBox(width: 220, height: 32, radius: 8),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 900;
                  const hero = DesktopSkeletonBox(
                    height: 320,
                    radius: DesktopMetrics.radiusHero,
                  );
                  const insight = DesktopSkeletonBox(
                    height: 320,
                    radius: DesktopMetrics.radiusHero,
                    index: 2,
                  );
                  if (wide) {
                    final insightWidth = math.max(
                      320.0,
                      (constraints.maxWidth - 24) / 2.5,
                    );
                    return Row(
                      children: [
                        const Expanded(child: hero),
                        const SizedBox(width: 24),
                        SizedBox(width: insightWidth, child: insight),
                      ],
                    );
                  }
                  return const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [hero, SizedBox(height: 20), insight],
                  );
                },
              ),
              const SizedBox(height: 34),
              const DesktopSkeletonBox(width: 148, height: 20, radius: 6),
              const SizedBox(height: 16),
              const DesktopSkeletonCardGrid(
                count: 8,
                aspectRatio: 2 / 3,
                minTileWidth: 160,
                spacing: 26,
                runSpacing: 30,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.books,
    required this.comics,
    required this.readingHours,
    required this.streakDays,
    required this.columns,
    this.dailyReading = const [],
  });

  final int books;
  final int comics;
  final String readingHours;
  final int? streakDays;
  final int columns;
  final List<ReaderDailyReading> dailyReading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cards = <(String, String, String)>[
      (l10n.readerStatsBooks, '$books', l10n.readerStatsInLibrary),
      (l10n.readerSegmentComics, '$comics', l10n.readerStatsInLibrary),
      (l10n.readerStatsHoursTitle, readingHours, l10n.readerStatsThisWeek),
      (
        l10n.readerStatsStreak,
        streakDays == null ? '—' : l10n.readerStatsDayCount(streakDays!),
        l10n.readerStatsCurrent,
      ),
    ];
    final skin = DesktopSkin.of(context);
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final backdropActive = DesktopShellScope.isBackdropActive(context);
    // 样例 `.insight`：整块是一个玻璃面板（26/28 内距、26 圆角），四张
    // 卡片是面板内的 raise 小格（12/14、14 圆角、无描边），不是四张
    // 各自独立的 panel 卡；面板下半部是 14 天柱图与日期轴。
    final radius = BorderRadius.circular(DesktopMetrics.radiusHero);
    final panelCard = DesktopSurfaceContext(
      onCardSurface: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
        decoration: skin.cardDecorationFor(
          solid: solidSurface,
          backdropActive: backdropActive,
          borderRadius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 使用纯 Row/Expanded 栅格，避免在 IntrinsicHeight 内嵌套 LayoutBuilder 触发布局断言。
            Builder(
              builder: (context) {
                const spacing = 10.0;
                final cols = columns <= 0 ? 2 : columns;
                final rows = <Widget>[];
                for (var start = 0; start < cards.length; start += cols) {
                  final rowCards = cards.skip(start).take(cols).toList();
                  if (rows.isNotEmpty) {
                    rows.add(const SizedBox(height: spacing));
                  }
                  rows.add(
                    Row(
                      children: [
                        for (var j = 0; j < cols; j++) ...[
                          if (j > 0) const SizedBox(width: spacing),
                          Expanded(
                            child:
                                j < rowCards.length
                                    ? DesktopStagger(
                                      index: start + j,
                                      child: _InsightCard(
                                        label: rowCards[j].$1,
                                        value: rowCards[j].$2,
                                        subtitle: rowCards[j].$3,
                                      ),
                                    )
                                    : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows,
                );
              },
            ),
            const SizedBox(height: 20),
            _ReadingBars(days: dailyReading),
          ],
        ),
      ),
    );
    if (backdropActive && !solidSurface) {
      return DesktopGlassSurface(
        borderRadius: radius,
        blur: 20,
        saturation: 1.25,
        child: panelCard,
      );
    }
    return panelCard;
  }
}

/// 样例 `.bars` / `.bar-axis`：14 根柱从底部长起，逐柱交错入场，
/// 悬停展示深色数据气泡并将非悬停柱压暗至 0.4，下方日期轴只标首尾两天。
class _ReadingBars extends StatelessWidget {
  const _ReadingBars({required this.days});

  final List<ReaderDailyReading> days;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final l10n = AppLocalizations.of(context);
    // 后端按契约返回最近 14 天；截取尾部仍可兼容旧服务端返回更长序列。
    // 旧服务端暂时没有数据时仍保留 14 根基线柱，避免右卡片结构塌缩。
    final visibleDays =
        days.length > 14 ? days.sublist(days.length - 14) : days;
    final chartDays = <ReaderDailyReading?>[
      ...List<ReaderDailyReading?>.filled(
        math.max(0, 14 - visibleDays.length),
        null,
      ),
      ...visibleDays,
    ];
    final peak = visibleDays.fold<int>(
      0,
      (max, day) => math.max(max, day.minutes),
    );
    final scale = peak <= 0 ? 1 : peak;
    final items = <DesktopChartBarItem>[
      for (final day in chartDays)
        DesktopChartBarItem(
          // 原型 `Math.max(4, d * 10)%` 保证无阅读日仍有可见的 4% 基线柱。
          fraction: day == null ? 0.04 : math.max(0.04, day.minutes / scale),
          color: skin.accent,
          secondaryColor: skin.accent.withValues(alpha: 0.35),
          tipTitle: day == null ? null : _shortDate(day.date),
          tipValue:
              day == null
                  ? null
                  : (day.minutes <= 0
                      ? l10n.desktopReaderNoReading
                      : '${day.minutes} min'),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.readerStatsLast14, style: DesktopType.eyebrow(skin.text3)),
        const SizedBox(height: 8),
        DesktopInteractiveBarChart(
          items: items,
          height: 90,
          barSpacing: 6,
          minFraction: 0.04,
          stagger: true,
          axisStartLabel:
              visibleDays.isNotEmpty
                  ? _shortDate(visibleDays.first.date)
                  : null,
          axisEndLabel:
              visibleDays.isNotEmpty ? _shortDate(visibleDays.last.date) : null,
          axisLabelStyle: DesktopType.micro(skin.text3),
        ),
      ],
    );
  }

  static String _shortDate(String iso) {
    final parts = iso.split('-');
    if (parts.length < 3) return iso;
    final month = int.tryParse(parts[1]) ?? 0;
    final day = int.tryParse(parts[2]) ?? 0;
    return '$month/$day';
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.label,
    required this.value,
    required this.subtitle,
  });

  final String label;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: skin.raise,
        borderRadius: BorderRadius.circular(DesktopMetrics.radiusPop),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.micro(skin.text3),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.readerStatValue(skin.text),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesktopType.micro(skin.text3),
          ),
        ],
      ),
    );
  }
}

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
    final sortLabels = <_ReaderSort, String>{
      _ReaderSort.recent: l10n.desktopReaderSortRecent,
      _ReaderSort.title: l10n.desktopSortTitle,
      _ReaderSort.author: l10n.desktopSortAuthor,
      _ReaderSort.progress: l10n.desktopSortProgress,
      _ReaderSort.added: l10n.desktopSortAdded,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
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
                clearable: true,
                width: barConstraints.maxWidth < 920 ? 220 : 280,
                height: DesktopMetrics.searchBoxHeight,
                onChanged: (_) => onSearchChanged(),
              );
              final typeSeg = DesktopSeg<_ReaderType>(
                options: _ReaderType.values,
                value: type,
                subtle: true,
                topZone: true,
                labelOf:
                    (value) => switch (value) {
                      _ReaderType.all => l10n.desktopFilterAll,
                      _ReaderType.books => l10n.readerSegmentBooks,
                      _ReaderType.comics => l10n.readerSegmentComics,
                    },
                onChanged: onTypeChanged,
              );
              final sortSelect = DesktopSelect<_ReaderSort>(
                value: sort,
                width: 154,
                height: DesktopMetrics.searchBoxHeight,
                icon: DesktopIcons.sort,
                variant: DesktopSelectVariant.small,
                align: DesktopSelectAlign.end,
                options: [
                  for (final value in _ReaderSort.values)
                    DesktopSelectOption(
                      value: value,
                      label: sortLabels[value] ?? '',
                    ),
                ],
                onChanged: onSortChanged,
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
                  children: [searchField, typeSeg, sortSelect, viewToggle],
                );
              }
              return Row(
                children: [
                  searchField,
                  const SizedBox(width: 12),
                  typeSeg,
                  const Spacer(),
                  sortSelect,
                  const SizedBox(width: 10),
                  viewToggle,
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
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
                          DesktopReaderFilter.finished =>
                            l10n.desktopFilterFinished,
                          DesktopReaderFilter.unread =>
                            l10n.desktopFilterUnread,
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
                          onTap:
                              () => onGenre(
                                genre == itemGenre ? null : itemGenre,
                              ),
                        ),
                    ],
                  ],
                ),
              ),
              if (hasActiveFilters) ...[
                const SizedBox(width: 12),
                DesktopLink(
                  label: l10n.desktopReaderClearFilters,
                  trailing: false,
                  onPressed: onClearFilters,
                ),
              ],
            ],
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
    final style = DesktopControlSurfaceStyle.resolve(
      context,
      topZone: true,
      subtle: true,
    );
    final outerRadius = BorderRadius.circular(DesktopMetrics.radiusSeg);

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
                color:
                    active
                        ? style.segThumbFill
                        : style.segThumbFill.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(
                  DesktopMetrics.radiusSegThumb,
                ),
                border:
                    active && style.segThumbBorder != null
                        ? Border.all(color: style.segThumbBorder!)
                        : null,
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: 16,
                  color: active ? style.text : style.textMuted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget shell = Container(
      height: DesktopMetrics.searchBoxHeight,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: style.segTrackFill,
        borderRadius: outerRadius,
        border: Border.all(color: style.border),
        boxShadow: style.surfaceShadows,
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

    if (style.useGlassBlur) {
      shell = DesktopGlassSurface(
        borderRadius: outerRadius,
        blur: style.blur,
        saturation: style.saturation,
        child: shell,
      );
    }
    return shell;
  }
}
