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
part 'desktop_reader_insights.dart';

/// Library 是完整清单（搜索/排序/标签/网格-列表切换）。
part 'desktop_reader_library.dart';
part 'desktop_reader_book_card.dart';
part 'desktop_reader_continue_card.dart';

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
    final inProgress =
        unique.where((item) {
          final progress = _progressOf(item);
          return progress > 0 && progress < 90;
        }).length;

    final libraryQuery = _buildReaderLibraryQuery(
      items: _view == _ReaderView.bookshelf ? shelfItems : unique,
      searchText: _librarySearch.text,
      status: _filter,
      type: _libraryType,
      genre: _libraryGenre,
      sort: _librarySort,
    );

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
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
          // 对齐原型 Reader.tsx:108：书库/书架已有吸顶筛选栏时页头随页面滚走，
          // 避免双 DesktopStickySliver 叠放占用 220px 并跑两道全宽 BackdropFilter。
          if (_view == _ReaderView.library || _view == _ReaderView.bookshelf)
            SliverToBoxAdapter(
              child: DesktopPageHead(
                eyebrow:
                    l10n
                        .desktopReaderHeadline(
                          dashboard.overview.totalItems,
                          inProgress,
                        )
                        .toUpperCase(),
                title: l10n.desktopNavReader,
                subtitle: l10n.desktopReaderSubtitle,
                actions: [
                  ReaderLibraryImportAction(
                    style: ImportButtonStyle.outlinedButton,
                    label: l10n.filesImport,
                    onPressedOverride: () => unawaited(_openImportDialog()),
                    buttonBuilder:
                        (context, {required onPressed, required busy}) =>
                            DesktopButton(
                              label: l10n.filesImport,
                              icon: DesktopIcons.upload,
                              variant: DesktopButtonVariant.soft,
                              onPressed: onPressed,
                              busy: busy,
                            ),
                  ),
                  DesktopSeg<_ReaderView>(
                    options: _ReaderView.values,
                    value: _view,
                    labelOf:
                        (value) => switch (value) {
                          _ReaderView.overview => l10n.desktopReaderOverview,
                          _ReaderView.bookshelf => l10n.readerNavBookshelf,
                          _ReaderView.library => l10n.desktopReaderLibraryView,
                        },
                    small: true,
                    onChanged: (value) => setState(() => _view = value),
                  ),
                ],
              ),
            )
          else
            DesktopStickySliver(
              child: DesktopPageHead(
                eyebrow:
                    l10n
                        .desktopReaderHeadline(
                          dashboard.overview.totalItems,
                          inProgress,
                        )
                        .toUpperCase(),
                title: l10n.desktopNavReader,
                subtitle: l10n.desktopReaderSubtitle,
                sticky: true,
                actions: [
                  ReaderLibraryImportAction(
                    style: ImportButtonStyle.outlinedButton,
                    label: l10n.filesImport,
                    onPressedOverride: () => unawaited(_openImportDialog()),
                    buttonBuilder:
                        (context, {required onPressed, required busy}) =>
                            DesktopButton(
                              label: l10n.filesImport,
                              icon: DesktopIcons.upload,
                              variant: DesktopButtonVariant.soft,
                              onPressed: onPressed,
                              busy: busy,
                            ),
                  ),
                  DesktopSeg<_ReaderView>(
                    options: _ReaderView.values,
                    value: _view,
                    labelOf:
                        (value) => switch (value) {
                          _ReaderView.overview => l10n.desktopReaderOverview,
                          _ReaderView.bookshelf => l10n.readerNavBookshelf,
                          _ReaderView.library => l10n.desktopReaderLibraryView,
                        },
                    small: true,
                    onChanged: (value) => setState(() => _view = value),
                  ),
                ],
              ),
            ),
          if (_view == _ReaderView.library ||
              _view == _ReaderView.bookshelf) ...[
            DesktopStickySliver(
              child: _ReaderLibraryStickyBar(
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
                onSortChanged: (value) => setState(() => _librarySort = value),
                onGridChanged: (grid) => setState(() => _libraryGrid = grid),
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
            ),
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
                  ),
                  _ShelfSection(
                    title: l10n.readerNavLibrary,
                    items: unique,
                    onOpen: _openBook,
                    onRead: (item) => unawaited(_openContinueReading(item)),
                    onSeeAll: () => setState(() => _view = _ReaderView.library),
                    emptyMessage: l10n.desktopReaderEmpty,
                    foldSeries: true,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  double _progressOf(ReaderItem item) =>
      normalizeReaderProgressPercent(item.progressPercent);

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

class _ShelfSection extends StatelessWidget {
  const _ShelfSection({
    required this.title,
    required this.items,
    required this.onOpen,
    required this.onRead,
    required this.onSeeAll,
    this.showAction = true,
    this.emptyMessage,
    this.foldSeries = false,
  });

  final String title;
  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpen;
  final ValueChanged<ReaderItem> onRead;
  final VoidCallback onSeeAll;
  final bool showAction;
  final String? emptyMessage;
  final bool foldSeries;

  @override
  Widget build(BuildContext context) {
    return DesktopSection(
      title: title,
      actionLabel:
          showAction ? AppLocalizations.of(context).desktopSeeAll : null,
      onAction: showAction ? onSeeAll : null,
      child:
          items.isEmpty
              ? DesktopEmpty(
                small: true,
                icon: DesktopIcons.book,
                message:
                    emptyMessage ??
                    AppLocalizations.of(context).desktopReaderEmpty,
              )
              : _Shelf(
                items: items,
                onOpen: onOpen,
                onRead: onRead,
                foldSeries: foldSeries,
                maxItems: foldSeries ? 10 : null,
              ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.items,
    required this.onOpen,
    required this.onRead,
    this.foldSeries = false,
    this.maxItems,
  });

  final List<ReaderItem> items;
  final ValueChanged<ReaderItem> onOpen;
  final ValueChanged<ReaderItem> onRead;
  final bool foldSeries;
  final int? maxItems;

  @override
  Widget build(BuildContext context) {
    final groups =
        foldSeries
            ? groupReaderSeries(items)
            : [
              for (final item in items)
                ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]),
            ];
    final visibleGroups =
        maxItems == null ? groups : groups.take(maxItems!).toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final target = (MediaQuery.sizeOf(context).width * 0.12).clamp(
          150.0,
          190.0,
        );
        final columns = ((constraints.maxWidth + 26) / (target + 26))
            .floor()
            .clamp(2, 8);
        final width = (constraints.maxWidth - (columns - 1) * 26) / columns;
        // 对齐原型 Reader.tsx:75-84：Overview 书架轨（限定条数）使用单行横滚而非折成多行。
        if (maxItems != null) {
          return DesktopHorizontalDragScope(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < visibleGroups.length; i++) ...[
                    if (i > 0) const SizedBox(width: 26),
                    SizedBox(
                      width: target,
                      child: DesktopStagger(
                        index: i,
                        child: _BookCard(
                          item: visibleGroups[i].item,
                          volumeCount: visibleGroups[i].volumes.length,
                          onTap: () => onOpen(visibleGroups[i].item),
                          onRead: () => onRead(visibleGroups[i].item),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Wrap(
          spacing: 26,
          runSpacing: 30,
          children: [
            for (var i = 0; i < visibleGroups.length; i++)
              SizedBox(
                width: width,
                child: DesktopStagger(
                  index: i,
                  child: _BookCard(
                    item: visibleGroups[i].item,
                    volumeCount: visibleGroups[i].volumes.length,
                    onTap: () => onOpen(visibleGroups[i].item),
                    onRead: () => onRead(visibleGroups[i].item),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BookCover extends StatelessWidget {
  const _BookCover({
    required this.item,
    this.large = false,
    this.hoveredOverride,
  });

  final ReaderItem item;
  final bool large;
  final bool? hoveredOverride;

  @override
  Widget build(BuildContext context) {
    return DesktopReaderBookCover(
      itemId: item.id,
      title: item.title,
      author: item.authorName ?? '',
      coverUrl: item.coverUrl,
      isComic: item.isDisplayedAsComic,
      readerType: item.readerType,
      volumeNumber: item.volumeNumber,
      large: large,
      hoveredOverride: hoveredOverride,
    );
  }
}
