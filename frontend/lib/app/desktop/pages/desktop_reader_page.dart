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
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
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
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';
import 'package:omninest/features/reader/application/reader_import_queue_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart'
    show ReaderCenterState;
import 'package:omninest/features/reader/domain/reader_models.dart'
    show ReaderLibrarySegment;
import 'package:omninest/features/files/media_import_ui.dart'
    show ImportButtonStyle;
import 'package:omninest/features/reader/presentation/widgets/reader_collection_dialogs.dart';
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
  final ScrollController _scroll = ScrollController();
  _ReaderSort _librarySort = _ReaderSort.recent;
  _ReaderType _libraryType = _ReaderType.all;
  String? _libraryCategory;
  String? _selectedCollectionId;
  String? _spaceTypeFilter;
  bool _libraryGrid = true;
  bool _filtersExpanded = true;
  bool _restoredStorage = false;
  bool _selecting = false;
  bool _batchBusy = false;
  final Set<String> _selectedIds = <String>{};

  static const String _filtersExpandedStorageKey =
      'desktop-reader-filters-open';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restoredStorage) return;
    _restoredStorage = true;
    final saved = PageStorage.maybeOf(
      context,
    )?.readState(context, identifier: _filtersExpandedStorageKey);
    if (saved is bool) {
      _filtersExpanded = saved;
    }
  }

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
    _scroll.dispose();
    super.dispose();
  }

  ReaderLibrarySegment _segmentFor(_ReaderType type) => switch (type) {
    _ReaderType.all => ReaderLibrarySegment.all,
    _ReaderType.books => ReaderLibrarySegment.books,
    _ReaderType.comics => ReaderLibrarySegment.comics,
  };

  String? _readingStatusFor(DesktopReaderFilter filter) => switch (filter) {
    DesktopReaderFilter.all => null,
    DesktopReaderFilter.inProgress => ReaderReadingStatus.reading,
    DesktopReaderFilter.finished => ReaderReadingStatus.completed,
    DesktopReaderFilter.unread => ReaderReadingStatus.unread,
  };

  ReaderServerSortBy _serverSortFor(_ReaderSort sort) => switch (sort) {
    _ReaderSort.recent => ReaderServerSortBy.recentRead,
    _ReaderSort.updated => ReaderServerSortBy.updatedAt,
    _ReaderSort.added => ReaderServerSortBy.createdAt,
    _ReaderSort.title => ReaderServerSortBy.title,
    _ReaderSort.author => ReaderServerSortBy.author,
    _ReaderSort.releaseDate => ReaderServerSortBy.releaseDate,
    _ReaderSort.rating => ReaderServerSortBy.rating,
    _ReaderSort.progress => ReaderServerSortBy.progress,
  };

  /// 将桌面端搜索词、类型、状态、书单、空间与白名单排序全部下推到服务端分页控制器。
  void _syncServerFiltersForView(_ReaderView targetView) {
    final query = _librarySearch.text;
    final segment = _segmentFor(_libraryType);
    final readingStatus = _readingStatusFor(_filter);
    final serverSort =
        _selectedCollectionId != null && _librarySort == _ReaderSort.recent
            ? ReaderServerSortBy.collectionOrder
            : (_librarySort == _ReaderSort.recent
                ? null
                : _serverSortFor(_librarySort));
    if (targetView == _ReaderView.library) {
      ref
          .read(readerCenterControllerProvider.notifier)
          .applyServerQuery(
            librarySegment: segment,
            searchQuery: query,
            readingStatus: readingStatus,
            updateReadingStatus: true,
            collectionId: _selectedCollectionId,
            updateCollectionId: true,
            spaceType: _spaceTypeFilter,
            updateSpaceType: true,
            serverSortBy: serverSort,
            updateServerSortBy: true,
          );
    } else if (targetView == _ReaderView.bookshelf) {
      ref
          .read(readerBookshelfControllerProvider.notifier)
          .applyServerQuery(
            librarySegment: segment,
            searchQuery: query,
            readingStatus: readingStatus,
            updateReadingStatus: true,
            collectionId: _selectedCollectionId,
            updateCollectionId: true,
            spaceType: _spaceTypeFilter,
            updateSpaceType: true,
            serverSortBy: serverSort,
            updateServerSortBy: true,
          );
    } else {
      ref.read(readerCenterControllerProvider.notifier).resetLibraryFilters();
      ref.read(readerBookshelfControllerProvider.notifier).resetFilters();
    }
  }

  void _toggleSelectionMode() {
    setState(() {
      _selecting = !_selecting;
      _selectedIds.clear();
    });
  }

  void _toggleSelectItem(String itemId) {
    setState(() {
      if (!_selecting) _selecting = true;
      if (!_selectedIds.add(itemId)) {
        _selectedIds.remove(itemId);
      }
    });
  }

  Future<void> _runDesktopBatch({
    required ReaderBatchAction action,
    String? readingStatus,
    bool? resetProgress,
    String? collectionId,
    bool? deleteSourceFiles,
    required String successMessage,
  }) async {
    if (_batchBusy || _selectedIds.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _batchBusy = true);
    try {
      final result = await ref
          .read(readerOrganizationActionsProvider)
          .executeBatch(
            action: action,
            itemIds: _selectedIds.toList(growable: false),
            readingStatus: readingStatus,
            resetProgress: resetProgress,
            collectionId: collectionId,
            deleteSourceFiles: deleteSourceFiles,
          );
      if (!mounted) return;
      final okCount = result.succeededIds.length;
      final failCount = result.failedItems.length;
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
      showDesktopToast(
        context,
        failCount == 0
            ? '$successMessage（$okCount 本）'
            : '$successMessage：成功 $okCount 本，失败 $failCount 本',
        kind: failCount == 0 ? DesktopToastKind.success : DesktopToastKind.warn,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        errorReason(error, l10n),
        kind: DesktopToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _confirmBatchDelete() async {
    if (_batchBusy || _selectedIds.isEmpty) return;
    var deleteSourceFiles = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              final l10n = AppLocalizations.of(ctx);
              return AlertDialog(
                title: const Text('批量删除书籍'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('确定将选中的 ${_selectedIds.length} 本书从阅读库移出吗？'),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: deleteSourceFiles,
                      title: const Text('同时永久删除源文件（不可恢复）'),
                      onChanged:
                          (v) => setDialogState(
                            () => deleteSourceFiles = v ?? false,
                          ),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(l10n.coreCancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(l10n.coreDelete),
                  ),
                ],
              );
            },
          ),
    );
    if (confirmed != true || !mounted) return;
    await _runDesktopBatch(
      action: ReaderBatchAction.delete,
      deleteSourceFiles: deleteSourceFiles,
      successMessage: '已删除',
    );
  }

  void _switchView(_ReaderView next) {
    if (_view == next) {
      if (_scroll.hasClients && _scroll.offset > 1.0) {
        unawaited(
          _scroll.animateTo(
            0,
            duration: DesktopMotion.fade,
            curve: DesktopMotion.ease,
          ),
        );
      }
      return;
    }
    setState(() {
      _view = next;
      _selecting = false;
      _selectedIds.clear();
    });
    _syncServerFiltersForView(next);
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.jumpTo(0);
    }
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

    final collections =
        ref.watch(readerCollectionsProvider).asData?.value ??
        const <ReaderCollection>[];
    final facetsQuery = ReaderFacetsQuery(
      readerType: switch (_libraryType) {
        _ReaderType.all => null,
        _ReaderType.books => 'BOOK',
        _ReaderType.comics => 'COMICS',
      },
      bookshelfOnly:
          _view == _ReaderView.bookshelf && _selectedCollectionId == null,
      collectionId: _selectedCollectionId,
      spaceType: _spaceTypeFilter,
    );
    final facets =
        (_view == _ReaderView.library || _view == _ReaderView.bookshelf)
            ? ref.watch(readerFacetsProvider(facetsQuery)).asData?.value
            : null;
    final canWrite = ref.watch(mediaWriteCapabilityProvider);

    final hasServerOnlyScope =
        _selectedCollectionId != null || _spaceTypeFilter != null;
    final librarySourceItems =
        _view == _ReaderView.bookshelf
            ? shelfItems
            : (hasServerOnlyScope
                ? (center?.items ?? const <ReaderItem>[])
                : ((center?.items.isNotEmpty ?? false)
                    ? center!.items
                    : unique));
    final libraryQuery = _buildReaderLibraryQuery(
      items: librarySourceItems,
      searchText: _librarySearch.text,
      status: _filter,
      type: _libraryType,
      categoryKey: _libraryCategory,
      sort: _librarySort,
      preserveServerOrder:
          hasServerOnlyScope ||
          (_view == _ReaderView.bookshelf
              ? bookshelfState?.serverSortBy != null
              : center?.serverSortBy != null),
    );
    final activeFilterCount =
        (_filter != DesktopReaderFilter.all ? 1 : 0) +
        (_libraryCategory != null ? 1 : 0) +
        (_selectedCollectionId != null ? 1 : 0) +
        (_spaceTypeFilter != null ? 1 : 0);

    final serverTotal = switch (_view) {
      _ReaderView.overview => dashboard.overview.totalItems,
      _ReaderView.bookshelf =>
        _libraryCategory == null
            ? (bookshelfState?.totalElements ?? libraryQuery.visible.length)
            : libraryQuery.visible.length,
      _ReaderView.library =>
        _libraryCategory == null && (center?.totalElements ?? 0) > 0
            ? center!.totalElements
            : libraryQuery.visible.length,
    };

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
      _ReaderView.bookshelf => l10n.desktopReaderTitleCount(serverTotal),
      _ReaderView.library => l10n.desktopReaderTitleCount(serverTotal),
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
                onPressed: () => _switchView(_ReaderView.overview),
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
          onChanged: _switchView,
        ),
      ],
      secondaryActions: [
        if (_view == _ReaderView.overview) ...[
          DesktopButton.iconOnly(
            icon: DesktopIcons.clock,
            variant: DesktopButtonVariant.soft,
            subtle: true,
            topZone: true,
            tooltip: l10n.readerStatsTitle,
            onPressed: () => desktopPush(context, '/reader/stats'),
          ),
          if (ref.watch(mediaWriteCapabilityProvider))
            DesktopButton.iconOnly(
              icon: DesktopIcons.settings,
              variant: DesktopButtonVariant.soft,
              subtle: true,
              topZone: true,
              tooltip: l10n.readerAdminModuleTitle,
              onPressed: () => desktopPush(context, '/reader/admin'),
            ),
        ],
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

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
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
                ref
                    .read(readerCenterControllerProvider.notifier)
                    .loadMoreItems(),
              );
            }
            return false;
          },
          child: DesktopSliverPage(
            controller: _scroll,
            scrollStorageKey: const PageStorageKey<String>(
              'desktop-reader-scroll',
            ),
            topPadding: DesktopMetrics.pageTopPaddingCompact,
            slivers: [
              // 仅页头吸顶，筛选面板随内容流滚动（与影视片库一致），避免大段筛选条冻结遮挡书架封面。
              DesktopStickySliver(child: pageHead),
              if (_view == _ReaderView.library ||
                  _view == _ReaderView.bookshelf)
                SliverToBoxAdapter(
                  child: _ReaderLibraryIndexPanel(
                    search: _librarySearch,
                    type: _libraryType,
                    sort: _librarySort,
                    grid: _libraryGrid,
                    status: _filter,
                    categoryKey: _libraryCategory,
                    categories: libraryQuery.categories,
                    collections: collections,
                    selectedCollectionId: _selectedCollectionId,
                    spaceType: _spaceTypeFilter,
                    facets: facets,
                    selecting: _selecting,
                    filtersExpanded: _filtersExpanded,
                    activeFilterCount: activeFilterCount,
                    hasAnyFilter:
                        _librarySearch.text.trim().isNotEmpty ||
                        _libraryType != _ReaderType.all ||
                        activeFilterCount > 0,
                    onSearchChanged: () {
                      setState(() {});
                      if (_view == _ReaderView.library) {
                        ref
                            .read(readerCenterControllerProvider.notifier)
                            .setSearchQuery(_librarySearch.text);
                      } else if (_view == _ReaderView.bookshelf) {
                        ref
                            .read(readerBookshelfControllerProvider.notifier)
                            .setSearchQuery(_librarySearch.text);
                      }
                    },
                    onTypeChanged: (value) {
                      setState(() {
                        _libraryType = value;
                        _libraryCategory = null;
                      });
                      _syncServerFiltersForView(_view);
                    },
                    onSortChanged: (value) {
                      setState(() => _librarySort = value);
                      _syncServerFiltersForView(_view);
                    },
                    onGridChanged:
                        (grid) => setState(() => _libraryGrid = grid),
                    onStatus: (value) {
                      setState(() => _filter = value);
                      _syncServerFiltersForView(_view);
                    },
                    onCategory:
                        (value) => setState(() => _libraryCategory = value),
                    onSelectCollection: (collectionId) {
                      setState(() => _selectedCollectionId = collectionId);
                      _syncServerFiltersForView(_view);
                    },
                    onCreateCollection: () {
                      unawaited(
                        showReaderCollectionEditorDialog(context, ref).then((
                          c,
                        ) {
                          if (c != null && mounted && context.mounted) {
                            showDesktopToast(
                              context,
                              '已创建书单「${c.name}」',
                              kind: DesktopToastKind.success,
                            );
                          }
                        }),
                      );
                    },
                    onEditCollection: (collection) {
                      unawaited(
                        showReaderCollectionEditorDialog(
                          context,
                          ref,
                          existing: collection,
                        ).then((_) {
                          if (mounted &&
                              _selectedCollectionId == collection.id) {
                            final stillExists =
                                ref
                                    .read(readerCollectionsProvider)
                                    .asData
                                    ?.value
                                    .any((c) => c.id == collection.id) ??
                                false;
                            if (!stillExists) {
                              setState(() => _selectedCollectionId = null);
                              _syncServerFiltersForView(_view);
                            }
                          }
                        }),
                      );
                    },
                    onSpaceType: (space) {
                      setState(() => _spaceTypeFilter = space);
                      _syncServerFiltersForView(_view);
                    },
                    onToggleSelectionMode: _toggleSelectionMode,
                    onToggleFilters: () {
                      final next = !_filtersExpanded;
                      setState(() => _filtersExpanded = next);
                      PageStorage.maybeOf(context)?.writeState(
                        context,
                        next,
                        identifier: _filtersExpandedStorageKey,
                      );
                    },
                    onClearFilters: () {
                      setState(() {
                        _librarySearch.clear();
                        _filter = DesktopReaderFilter.all;
                        _libraryType = _ReaderType.all;
                        _libraryCategory = null;
                        _selectedCollectionId = null;
                        _spaceTypeFilter = null;
                        _librarySort = _ReaderSort.recent;
                      });
                      _syncServerFiltersForView(_view);
                    },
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
                      _selectedCollectionId == null &&
                      (bookshelfState?.totalElements ?? 0) == 0,
                  foldSeries: _librarySearch.text.trim().isEmpty && !_selecting,
                  selectionMode: _selecting,
                  selectedIds: _selectedIds,
                  onToggleSelect: _toggleSelectItem,
                  onBrowse: () => _switchView(_ReaderView.library),
                  onOpen: _openBook,
                  onRead: (item) => unawaited(_openContinueReading(item)),
                ),
                if (_selecting)
                  const SliverToBoxAdapter(child: SizedBox(height: 88)),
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
                          onRead:
                              (item) => unawaited(_openContinueReading(item)),
                          onSeeAll: () => _switchView(_ReaderView.library),
                          showAction: false,
                        ),
                      _ShelfSection(
                        title: l10n.readerNavBookshelf,
                        items: shelfItems,
                        onOpen: _openBook,
                        onRead: (item) => unawaited(_openContinueReading(item)),
                        onSeeAll: () => _switchView(_ReaderView.bookshelf),
                        emptyMessage: l10n.readerShelfEmpty,
                        foldSeries: true,
                        horizontal: true,
                        hasMore: bookshelfState?.hasMore ?? false,
                        loadingMore: bookshelfState?.loadingMore ?? false,
                        onLoadMore:
                            () => unawaited(
                              ref
                                  .read(
                                    readerBookshelfControllerProvider.notifier,
                                  )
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
                        onSeeAll: () => _switchView(_ReaderView.library),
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
        ),
        if (_selecting &&
            (_view == _ReaderView.library || _view == _ReaderView.bookshelf))
          Positioned(
            left: 24,
            right: 24,
            bottom: DesktopMetrics.playerBarClearanceFor(
              MediaQuery.sizeOf(context).width,
            ),
            child: Center(
              child: _DesktopReaderBatchBar(
                selectedCount: _selectedIds.length,
                visibleCount: libraryQuery.visible.length,
                busy: _batchBusy,
                inCollection: _selectedCollectionId != null,
                isBookshelf: _view == _ReaderView.bookshelf,
                canWrite: canWrite,
                onSelectAll: () {
                  setState(() {
                    final allIds =
                        libraryQuery.visible.map((e) => e.id).toSet();
                    if (_selectedIds.length == allIds.length &&
                        allIds.isNotEmpty) {
                      _selectedIds.clear();
                    } else {
                      _selectedIds
                        ..clear()
                        ..addAll(allIds);
                    }
                  });
                },
                onAddToCollection: () async {
                  final ok = await showReaderCollectionPickerDialog(
                    context,
                    ref,
                    itemIds: _selectedIds.toList(growable: false),
                  );
                  if (ok && mounted && context.mounted) {
                    setState(() {
                      _selectedIds.clear();
                      _selecting = false;
                    });
                    showDesktopToast(
                      context,
                      '已加入自定义书单',
                      kind: DesktopToastKind.success,
                    );
                  }
                },
                onRemoveFromCollection:
                    _selectedCollectionId == null
                        ? null
                        : () => unawaited(
                          _runDesktopBatch(
                            action: ReaderBatchAction.removeFromCollection,
                            collectionId: _selectedCollectionId,
                            successMessage: '已移出当前书单',
                          ),
                        ),
                onMarkCompleted:
                    () => unawaited(
                      _runDesktopBatch(
                        action: ReaderBatchAction.setStatus,
                        readingStatus: ReaderReadingStatus.completed,
                        successMessage: '已标记为已读完',
                      ),
                    ),
                onMarkUnread:
                    () => unawaited(
                      _runDesktopBatch(
                        action: ReaderBatchAction.setStatus,
                        readingStatus: ReaderReadingStatus.unread,
                        resetProgress: false,
                        successMessage: '已标记为未读',
                      ),
                    ),
                onToggleBookshelf:
                    () => unawaited(
                      _runDesktopBatch(
                        action:
                            _view == _ReaderView.bookshelf
                                ? ReaderBatchAction.removeFromBookshelf
                                : ReaderBatchAction.addToBookshelf,
                        successMessage:
                            _view == _ReaderView.bookshelf ? '已移出书架' : '已加入书架',
                      ),
                    ),
                onQueueScrape:
                    canWrite
                        ? () => unawaited(
                          _runDesktopBatch(
                            action: ReaderBatchAction.queueScrape,
                            successMessage: '已提交在线元数据匹配',
                          ),
                        )
                        : null,
                onDelete:
                    canWrite ? () => unawaited(_confirmBatchDelete()) : null,
                onCancel: _toggleSelectionMode,
              ),
            ),
          ),
      ],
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
        await ref
            .read(readerCenterControllerProvider.notifier)
            .importFile(fileNodeId: fileNodeId);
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

/// 书库视图排序：与服务端白名单 sortBy 一一对应。
enum _ReaderSort {
  recent,
  updated,
  added,
  title,
  author,
  releaseDate,
  rating,
  progress,
}

enum _ReaderType { all, books, comics }

class _ReaderLibraryQueryResult {
  const _ReaderLibraryQueryResult({
    required this.visible,
    required this.categories,
  });

  final List<ReaderItem> visible;
  final List<ReaderBookCategory> categories;
}

_ReaderLibraryQueryResult _buildReaderLibraryQuery({
  required List<ReaderItem> items,
  required String searchText,
  required DesktopReaderFilter status,
  required _ReaderType type,
  required String? categoryKey,
  required _ReaderSort sort,
  bool preserveServerOrder = false,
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
  final categories = collectReaderBookCategories(
    typedItems,
    excludeComicCategory: type == _ReaderType.comics,
  );

  final visible =
      typedItems.where((item) {
        final effectiveStatus = item.effectiveReadingStatus;
        final matchesStatus = switch (status) {
          DesktopReaderFilter.all => true,
          DesktopReaderFilter.inProgress =>
            effectiveStatus == ReaderReadingStatus.reading,
          DesktopReaderFilter.finished =>
            effectiveStatus == ReaderReadingStatus.completed,
          DesktopReaderFilter.unread =>
            effectiveStatus == ReaderReadingStatus.unread,
        };
        if (!matchesStatus) {
          return false;
        }
        if (!matchesReaderCategoryFilter(item, categoryKey)) {
          return false;
        }
        if (needle.isEmpty) {
          return true;
        }
        return '${item.title} ${item.authorName ?? ''} ${item.seriesName ?? ''} ${item.publisher ?? ''} ${item.description ?? ''} ${(item.genres ?? const <String>[]).join(' ')}'
            .toLowerCase()
            .contains(needle);
      }).toList();

  if (!preserveServerOrder) {
    visible.sort((a, b) {
      return switch (sort) {
        _ReaderSort.recent => (b.lastReadAt ?? b.updatedAt ?? DateTime(0))
            .compareTo(a.lastReadAt ?? a.updatedAt ?? DateTime(0)),
        _ReaderSort.updated => (b.updatedAt ?? DateTime(0)).compareTo(
          a.updatedAt ?? DateTime(0),
        ),
        _ReaderSort.title => a.title.toLowerCase().compareTo(
          b.title.toLowerCase(),
        ),
        _ReaderSort.author => (a.authorName ?? '').toLowerCase().compareTo(
          (b.authorName ?? '').toLowerCase(),
        ),
        _ReaderSort.releaseDate => (b.releaseDate ?? DateTime(0)).compareTo(
          a.releaseDate ?? DateTime(0),
        ),
        _ReaderSort.rating => (b.rating ?? -1).compareTo(a.rating ?? -1),
        _ReaderSort.progress => normalizeReaderProgressPercent(
          b.progressPercent,
        ).compareTo(normalizeReaderProgressPercent(a.progressPercent)),
        _ReaderSort.added => (b.createdAt ?? DateTime(0)).compareTo(
          a.createdAt ?? DateTime(0),
        ),
      };
    });
  }

  return _ReaderLibraryQueryResult(visible: visible, categories: categories);
}

/// 主流书库多维索引筛选面板（与桌面影视索引面板保持同一套玻璃卡片语言）：
/// - 顶栏单行收敛「搜索 + 图书/漫画类型 + 重置 + 批量管理 + 排序 + 视图切换 + 筛选折叠」；
/// - 折叠区按「书单 / 状态 / 空间 / 分类」结构化左对齐矩阵排布。
class _ReaderLibraryIndexPanel extends StatelessWidget {
  const _ReaderLibraryIndexPanel({
    required this.search,
    required this.type,
    required this.sort,
    required this.grid,
    required this.status,
    required this.categoryKey,
    required this.categories,
    required this.collections,
    required this.selectedCollectionId,
    required this.spaceType,
    required this.facets,
    required this.selecting,
    required this.filtersExpanded,
    required this.activeFilterCount,
    required this.hasAnyFilter,
    required this.onSearchChanged,
    required this.onTypeChanged,
    required this.onSortChanged,
    required this.onGridChanged,
    required this.onStatus,
    required this.onCategory,
    required this.onSelectCollection,
    required this.onCreateCollection,
    required this.onEditCollection,
    required this.onSpaceType,
    required this.onToggleSelectionMode,
    required this.onToggleFilters,
    required this.onClearFilters,
  });

  final TextEditingController search;
  final _ReaderType type;
  final _ReaderSort sort;
  final bool grid;
  final DesktopReaderFilter status;
  final String? categoryKey;
  final List<ReaderBookCategory> categories;
  final List<ReaderCollection> collections;
  final String? selectedCollectionId;
  final String? spaceType;
  final ReaderFacets? facets;
  final bool selecting;
  final bool filtersExpanded;
  final int activeFilterCount;
  final bool hasAnyFilter;
  final VoidCallback onSearchChanged;
  final ValueChanged<_ReaderType> onTypeChanged;
  final ValueChanged<_ReaderSort> onSortChanged;
  final ValueChanged<bool> onGridChanged;
  final ValueChanged<DesktopReaderFilter> onStatus;
  final ValueChanged<String?> onCategory;
  final ValueChanged<String?> onSelectCollection;
  final VoidCallback onCreateCollection;
  final ValueChanged<ReaderCollection> onEditCollection;
  final ValueChanged<String?> onSpaceType;
  final VoidCallback onToggleSelectionMode;
  final VoidCallback onToggleFilters;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final preferZh = Localizations.localeOf(context).languageCode == 'zh';
    final sortLabels = <_ReaderSort, String>{
      _ReaderSort.recent: l10n.desktopReaderSortRecent,
      _ReaderSort.updated: '最近更新',
      _ReaderSort.added: l10n.desktopSortAdded,
      _ReaderSort.title: l10n.desktopSortTitle,
      _ReaderSort.author: l10n.desktopSortAuthor,
      _ReaderSort.releaseDate: '出版日期',
      _ReaderSort.rating: '评分最高',
      _ReaderSort.progress: l10n.desktopSortProgress,
    };
    String withCount(String base, int? count) =>
        count == null ? base : '$base ($count)';
    final statusOptions = <(DesktopReaderFilter, String)>[
      (
        DesktopReaderFilter.all,
        withCount(l10n.desktopFilterAll, facets?.allCount),
      ),
      (
        DesktopReaderFilter.inProgress,
        withCount(l10n.desktopFilterInProgress, facets?.readingCount),
      ),
      (
        DesktopReaderFilter.finished,
        withCount(l10n.desktopFilterFinished, facets?.completedCount),
      ),
      (
        DesktopReaderFilter.unread,
        withCount(l10n.desktopFilterUnread, facets?.unreadCount),
      ),
    ];
    final spaceOptions = <(String?, String)>[
      (null, l10n.desktopFilterAll),
      ('PERSONAL', '个人空间'),
      ('SHARED', '共享空间'),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DesktopDetailPanel(
        padding: EdgeInsets.zero,
        radius: DesktopMetrics.radiusCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 920;
                  final searchField = DesktopTextField(
                    keyName: 'desktop-reader-search',
                    controller: search,
                    hint: l10n.desktopReaderSearchHint,
                    prefixIcon: DesktopIcons.search,
                    clearable: true,
                    width: compact ? 200 : 244,
                    height: 34,
                    onChanged: (_) => onSearchChanged(),
                  );
                  final typeSeg = DesktopSeg<_ReaderType>(
                    options: _ReaderType.values,
                    value: type,
                    small: true,
                    subtle: true,
                    labelOf:
                        (value) => switch (value) {
                          _ReaderType.all => l10n.desktopFilterAll,
                          _ReaderType.books => l10n.readerSegmentBooks,
                          _ReaderType.comics => l10n.readerSegmentComics,
                        },
                    onChanged: onTypeChanged,
                  );
                  final batchButton = DesktopButton(
                    label: selecting ? '退出多选' : '批量管理',
                    icon: DesktopIcons.check,
                    variant: DesktopButtonVariant.soft,
                    subtle: !selecting,
                    active: selecting,
                    onPressed: onToggleSelectionMode,
                  );
                  final sortSelect = DesktopSelect<_ReaderSort>(
                    value: sort,
                    width: 132,
                    height: 34,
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
                  final foldButton = _ReaderFilterFoldButton(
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
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            searchField,
                            typeSeg,
                            if (hasAnyFilter)
                              DesktopLink(
                                label: l10n.desktopReaderClearFilters,
                                trailing: false,
                                onPressed: onClearFilters,
                              ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            batchButton,
                            sortSelect,
                            viewToggle,
                            foldButton,
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      searchField,
                      const SizedBox(width: 12),
                      typeSeg,
                      if (hasAnyFilter) ...[
                        const SizedBox(width: 12),
                        DesktopLink(
                          label: l10n.desktopReaderClearFilters,
                          trailing: false,
                          onPressed: onClearFilters,
                        ),
                      ],
                      const Spacer(),
                      batchButton,
                      const SizedBox(width: 8),
                      sortSelect,
                      const SizedBox(width: 8),
                      viewToggle,
                      const SizedBox(width: 8),
                      foldButton,
                    ],
                  );
                },
              ),
            ),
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
                            padding: const EdgeInsets.fromLTRB(18, 11, 18, 13),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ReaderFacetRow(
                                  label: '书单',
                                  children: [
                                    _ReaderIndexFilterItem(
                                      label: l10n.desktopFilterAll,
                                      selected: selectedCollectionId == null,
                                      onTap: () => onSelectCollection(null),
                                    ),
                                    for (final col in collections)
                                      GestureDetector(
                                        onSecondaryTap:
                                            () => onEditCollection(col),
                                        child: _ReaderIndexFilterItem(
                                          label:
                                              '${col.pinned ? '★ ' : ''}${col.name} (${col.itemCount})',
                                          selected:
                                              selectedCollectionId == col.id,
                                          onTap:
                                              () => onSelectCollection(
                                                selectedCollectionId == col.id
                                                    ? null
                                                    : col.id,
                                              ),
                                        ),
                                      ),
                                    _ReaderIndexFilterItem(
                                      label: '+ 新建书单',
                                      selected: false,
                                      onTap: onCreateCollection,
                                    ),
                                    if (selectedCollectionId != null)
                                      ...collections
                                          .where(
                                            (c) => c.id == selectedCollectionId,
                                          )
                                          .map(
                                            (c) => _ReaderIndexFilterItem(
                                              label: '管理「${c.name}」',
                                              selected: false,
                                              onTap: () => onEditCollection(c),
                                            ),
                                          ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _ReaderFacetRow(
                                  label: l10n.desktopMoviesFacetStatus,
                                  children: [
                                    for (final option in statusOptions)
                                      _ReaderIndexFilterItem(
                                        label: option.$2,
                                        selected: status == option.$1,
                                        onTap: () => onStatus(option.$1),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _ReaderFacetRow(
                                  label: '空间',
                                  children: [
                                    for (final opt in spaceOptions)
                                      _ReaderIndexFilterItem(
                                        label: opt.$2,
                                        selected: spaceType == opt.$1,
                                        onTap: () => onSpaceType(opt.$1),
                                      ),
                                  ],
                                ),
                                if (categories.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  _ReaderFacetRow(
                                    label: l10n.desktopReaderFacetCategory,
                                    children: [
                                      _ReaderIndexFilterItem(
                                        label: l10n.desktopFilterAll,
                                        selected: categoryKey == null,
                                        onTap: () => onCategory(null),
                                      ),
                                      for (final category in categories)
                                        _ReaderIndexFilterItem(
                                          label: category.label(
                                            preferZh: preferZh,
                                          ),
                                          selected: categoryKey == category.key,
                                          onTap:
                                              () => onCategory(
                                                categoryKey == category.key
                                                    ? null
                                                    : category.key,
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

class _ReaderFacetRow extends StatelessWidget {
  const _ReaderFacetRow({required this.label, required this.children});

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

/// 无边框编辑级筛选选项（未选中保持通透文字态，悬停微亮、选中亮柔主题底，与影视索引一致）。
class _ReaderIndexFilterItem extends StatelessWidget {
  const _ReaderIndexFilterItem({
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

class _ReaderFilterFoldButton extends StatelessWidget {
  const _ReaderFilterFoldButton({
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
  required bool selectionMode,
  required Set<String> selectedIds,
  required ValueChanged<String> onToggleSelect,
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
                  selectionMode: selectionMode,
                  selected: selectedIds.contains(group.item.id),
                  onToggleSelect: () => onToggleSelect(group.item.id),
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
                selectionMode: selectionMode,
                selected: selectedIds.contains(visible[i].id),
                onToggleSelect: () => onToggleSelect(visible[i].id),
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
    this.selectionMode = false,
    this.selected = false,
    this.onToggleSelect,
  });

  final ReaderItem item;
  final VoidCallback onTap;
  final VoidCallback onRead;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onToggleSelect;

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
        onTap: selectionMode && onToggleSelect != null ? onToggleSelect : onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color:
                selected
                    ? skin.accentWash(skin.isDark ? 0.16 : 0.12)
                    : (tone.onDarkBackdrop ? tone.hoverFill : skin.raise),
            borderRadius: BorderRadius.circular(DesktopMetrics.radiusSmall),
            border: Border.all(
              color:
                  selected
                      ? skin.accent
                      : (tone.onDarkBackdrop ? tone.hairline : skin.line),
            ),
          ),
          child: Row(
            children: [
              if (selectionMode) ...[
                Checkbox(
                  value: selected,
                  onChanged: (_) => onToggleSelect?.call(),
                ),
                const SizedBox(width: 6),
              ],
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

/// 网格/列表轻量双态切换（贴合玻璃索引卡内部 34px 胶囊高度，避免双重毛玻璃叠加）。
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

    Widget btn({
      required IconData icon,
      required String tooltip,
      required bool active,
      required VoidCallback onTap,
    }) {
      return Tooltip(
        message: tooltip,
        child: DesktopHover(
          cursor: SystemMouseCursors.click,
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  width: 30,
                  height: 28,
                  decoration: BoxDecoration(
                    color:
                        active
                            ? skin.accentWash(skin.isDark ? 0.20 : 0.15)
                            : (hovered ? skin.raise2 : Colors.transparent),
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusPill,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      size: 15,
                      color:
                          active
                              ? skin.accent
                              : (hovered ? skin.text : skin.text2),
                    ),
                  ),
                ),
              ),
        ),
      );
    }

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

/// 桌面端多选批量操作浮空玻璃条。
class _DesktopReaderBatchBar extends StatelessWidget {
  const _DesktopReaderBatchBar({
    required this.selectedCount,
    required this.visibleCount,
    required this.busy,
    required this.inCollection,
    required this.isBookshelf,
    required this.canWrite,
    required this.onSelectAll,
    required this.onAddToCollection,
    required this.onRemoveFromCollection,
    required this.onMarkCompleted,
    required this.onMarkUnread,
    required this.onToggleBookshelf,
    required this.onQueueScrape,
    required this.onDelete,
    required this.onCancel,
  });

  final int selectedCount;
  final int visibleCount;
  final bool busy;
  final bool inCollection;
  final bool isBookshelf;
  final bool canWrite;
  final VoidCallback onSelectAll;
  final VoidCallback onAddToCollection;
  final VoidCallback? onRemoveFromCollection;
  final VoidCallback onMarkCompleted;
  final VoidCallback onMarkUnread;
  final VoidCallback onToggleBookshelf;
  final VoidCallback? onQueueScrape;
  final VoidCallback? onDelete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final disabled = busy || selectedCount == 0;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 980),
      child: DesktopGlassSurface(
        borderRadius: BorderRadius.circular(18),
        blur: 24,
        saturation: 1.3,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: skin.panel.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: skin.line2),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '已选 $selectedCount / $visibleCount',
                style: DesktopType.rowTitle(skin.text),
              ),
              DesktopButton(
                label:
                    selectedCount == visibleCount && visibleCount > 0
                        ? '取消全选'
                        : '全选当前页',
                variant: DesktopButtonVariant.soft,
                subtle: true,
                onPressed: busy ? null : onSelectAll,
              ),
              DesktopButton(
                label: '加入书单',
                icon: DesktopIcons.list,
                variant: DesktopButtonVariant.soft,
                onPressed: disabled ? null : onAddToCollection,
              ),
              if (inCollection && onRemoveFromCollection != null)
                DesktopButton(
                  label: '移出书单',
                  icon: DesktopIcons.close,
                  variant: DesktopButtonVariant.soft,
                  onPressed: disabled ? null : onRemoveFromCollection,
                ),
              DesktopButton(
                label: '标为已读完',
                icon: DesktopIcons.check,
                variant: DesktopButtonVariant.soft,
                onPressed: disabled ? null : onMarkCompleted,
              ),
              DesktopButton(
                label: '标为未读',
                icon: DesktopIcons.undo,
                variant: DesktopButtonVariant.soft,
                onPressed: disabled ? null : onMarkUnread,
              ),
              DesktopButton(
                label: isBookshelf ? '移出书架' : '加入书架',
                icon: DesktopIcons.bookmark,
                variant: DesktopButtonVariant.soft,
                onPressed: disabled ? null : onToggleBookshelf,
              ),
              if (canWrite && onQueueScrape != null)
                DesktopButton(
                  label: '在线匹配',
                  icon: DesktopIcons.sparkle,
                  variant: DesktopButtonVariant.soft,
                  onPressed: disabled ? null : onQueueScrape,
                ),
              if (canWrite && onDelete != null)
                DesktopButton(
                  label: '删除',
                  icon: DesktopIcons.trash,
                  variant: DesktopButtonVariant.soft,
                  foregroundOverride: skin.bad,
                  onPressed: disabled ? null : onDelete,
                ),
              DesktopButton(
                label: '完成',
                variant: DesktopButtonVariant.primary,
                busy: busy,
                onPressed: busy ? null : onCancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
