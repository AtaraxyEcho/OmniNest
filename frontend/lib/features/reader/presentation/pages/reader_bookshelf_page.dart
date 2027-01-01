import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/core/widgets/infinite_scroll.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/control_tokens.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/app/theme/feature/reader_colors.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/features/files/media_import_ui.dart'
    show ImportButtonStyle;
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/core/widgets/tablet_topbar.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_collections_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_read_status.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_cover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_bookshelf_controls.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_collection_dialogs.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_empty_state.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_library_import_action.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_parse_feedback.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shelf_row.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_series_group.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_snack_bar.dart';

/// 书架页：已加入书架的条目编号列表。
class ReaderBookshelfPage extends ConsumerStatefulWidget {
  const ReaderBookshelfPage({super.key});

  @override
  ConsumerState<ReaderBookshelfPage> createState() =>
      _ReaderBookshelfPageState();
}

class _ReaderBookshelfPageState extends ConsumerState<ReaderBookshelfPage> {
  final Set<String> _selectedIds = <String>{};
  bool _selecting = false;
  bool _batchBusy = false;

  void _toggleSelectionMode() {
    setState(() {
      _selecting = !_selecting;
      _selectedIds.clear();
    });
  }

  void _toggleItemSelection(String itemId) {
    setState(() {
      if (!_selectedIds.add(itemId)) _selectedIds.remove(itemId);
    });
  }

  void _toggleGroupSelection(ReaderSeriesGroup group) {
    setState(() {
      final ids = group.volumes.map((item) => item.id).toSet();
      final alreadySelected = ids.every(_selectedIds.contains);
      if (alreadySelected) {
        _selectedIds.removeAll(ids);
      } else {
        _selectedIds.addAll(ids);
      }
    });
  }

  Future<void> _markSelectedRead(List<ReaderItem> items) async {
    if (_batchBusy || _selectedIds.isEmpty) return;
    setState(() => _batchBusy = true);
    try {
      await ref
          .read(readerOrganizationActionsProvider)
          .executeBatch(
            action: ReaderBatchAction.setStatus,
            itemIds: _selectedIds.toList(growable: false),
            readingStatus: ReaderReadingStatus.completed,
          );
      if (!mounted) return;
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).desktopBookMarkedRead,
      );
    } on Exception {
      if (!mounted) return;
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerOperationFailed,
      );
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Future<void> _addSelectedToCollection(Set<String> itemIds) async {
    if (itemIds.isEmpty) return;
    final ok = await showReaderCollectionPickerDialog(
      context,
      ref,
      itemIds: itemIds.toList(growable: false),
    );
    if (ok && mounted) {
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
      showReaderSnackBar(context, '已加入自定义书单');
    }
  }

  Future<void> _removeSelected() async {
    if (_batchBusy || _selectedIds.isEmpty) return;
    setState(() => _batchBusy = true);
    final activeCollectionId =
        ref.read(readerBookshelfControllerProvider).asData?.value.collectionId;
    try {
      if (activeCollectionId != null) {
        await ref
            .read(readerOrganizationActionsProvider)
            .executeBatch(
              action: ReaderBatchAction.removeFromCollection,
              itemIds: _selectedIds.toList(growable: false),
              collectionId: activeCollectionId,
            );
      } else {
        await ref
            .read(readerOrganizationActionsProvider)
            .executeBatch(
              action: ReaderBatchAction.removeFromBookshelf,
              itemIds: _selectedIds.toList(growable: false),
            );
      }
      if (!mounted) return;
      setState(() {
        _selectedIds.clear();
        _selecting = false;
      });
      showReaderSnackBar(
        context,
        activeCollectionId != null
            ? '已移出当前书单'
            : AppLocalizations.of(context).readerRemovedFromBookshelf,
      );
    } on Exception {
      if (!mounted) return;
      showReaderSnackBar(
        context,
        AppLocalizations.of(context).readerOperationFailed,
      );
    } finally {
      if (mounted) setState(() => _batchBusy = false);
    }
  }

  Widget _buildCollectionsStrip(ReaderBookshelfState? shelf, bool hosted) {
    final collections =
        ref.watch(readerCollectionsProvider).asData?.value ??
        const <ReaderCollection>[];
    final selectedId = shelf?.collectionId;
    final env = hosted ? context.env : null;
    final scheme = Theme.of(context).colorScheme;

    Widget chip({
      required String label,
      required bool active,
      required VoidCallback onTap,
      VoidCallback? onLongPress,
    }) {
      return GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color:
                active
                    ? (hosted ? env!.accent : scheme.primary)
                    : (hosted
                        ? env!.segmentBg
                        : scheme.surfaceContainerHighest),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color:
                  active
                      ? (hosted ? env!.accent : scheme.primary)
                      : (hosted ? env!.line13 : scheme.outlineVariant),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppTypography.labelMedium,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color:
                  active
                      ? (hosted ? env!.onAccent : scheme.onPrimary)
                      : (hosted ? env!.ink : scheme.onSurface),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.only(bottom: hosted ? 4 : 12),
      child: Row(
        children: [
          chip(
            label: '全部书架',
            active: selectedId == null,
            onTap:
                () => ref
                    .read(readerBookshelfControllerProvider.notifier)
                    .selectCollection(null),
          ),
          for (final col in collections) ...[
            const SizedBox(width: 8),
            chip(
              label: '${col.pinned ? '★ ' : ''}${col.name} (${col.itemCount})',
              active: selectedId == col.id,
              onTap:
                  () => ref
                      .read(readerBookshelfControllerProvider.notifier)
                      .selectCollection(selectedId == col.id ? null : col.id),
              onLongPress:
                  () => unawaited(
                    showReaderCollectionEditorDialog(
                      context,
                      ref,
                      existing: col,
                    ).then((_) {
                      if (!mounted) return;
                      if (selectedId == col.id) {
                        final exists =
                            ref
                                .read(readerCollectionsProvider)
                                .asData
                                ?.value
                                .any((c) => c.id == col.id) ??
                            false;
                        if (!exists) {
                          ref
                              .read(readerBookshelfControllerProvider.notifier)
                              .selectCollection(null);
                        }
                      }
                    }),
                  ),
            ),
          ],
          const SizedBox(width: 8),
          chip(
            label: '+ 新建书单',
            active: false,
            onTap: () {
              unawaited(
                showReaderCollectionEditorDialog(context, ref).then((created) {
                  if (created != null && mounted) {
                    showReaderSnackBar(context, '已创建书单「${created.name}」');
                  }
                }),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hosted = MobileShellScope.isHosted(context);
    final rc = context.readerColors;
    final borderColor =
        hosted ? context.env.line13 : rc.outlineVariant.withValues(alpha: 0.6);
    final primaryBg = hosted ? context.env.accent : rc.primary;
    final primaryFg = hosted ? context.env.onAccent : rc.surface;
    final stateAsync = ref.watch(readerBookshelfControllerProvider);
    final shelf = stateAsync.asData?.value;
    final shelved = shelf?.items ?? const <ReaderItem>[];
    final viewAsync = ref.watch(readerBookshelfViewProvider);
    final view = viewAsync.asData?.value ?? const ReaderBookshelfViewState();
    final filtered = filterReaderBookshelf(shelved, view);
    final layout =
        view.layout ??
        (MobileShellScope.isHosted(context) ||
                MediaQuery.sizeOf(context).width < 600
            ? ReaderShelfLayout.grid
            : ReaderShelfLayout.list);
    final displayView = view.copyWith(layout: layout);
    final displayGroups =
        layout == ReaderShelfLayout.grid &&
                !_selecting &&
                view.search.trim().isEmpty
            ? groupReaderSeries(filtered)
            : [
              for (final item in filtered)
                ReaderSeriesGroup(item: item, volumes: <ReaderItem>[item]),
            ];
    final viewController = ref.read(readerBookshelfViewProvider.notifier);
    final needsFullWindow =
        view.search.trim().isNotEmpty ||
        view.status != ReaderShelfStatus.all ||
        view.type != null ||
        view.genre != null ||
        view.sort != ReaderShelfSort.recent;
    if (needsFullWindow &&
        (shelf?.hasMore ?? false) &&
        !(shelf?.loadingMore ?? false) &&
        shelf?.errorMessage == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(
          ref.read(readerBookshelfControllerProvider.notifier).loadMore(),
        );
      });
    }
    if (hosted) {
      if (shelf == null) {
        final l10n = AppLocalizations.of(context);
        return ReaderPageScaffold(
          target: ReaderPageTarget.bookshelf,
          hostedSurface: true,
          header: MobileModuleHeader(
            title: l10n.readerNavBookshelf,
            subtitle: l10n.readerNavBookshelf,
            onBack: () => exitDetailRoute(context, fallbackRoute: '/reader'),
          ),
          child:
              stateAsync.hasError
                  ? AppErrorView(
                    message: userFacingErrorText(stateAsync.error!, l10n: l10n),
                    onRetry:
                        () => ref.invalidate(readerBookshelfControllerProvider),
                  )
                  : const SizedBox(height: 160, child: AppLoading()),
        );
      }
      return _buildHostedBookshelf(
        shelf: shelf,
        shelved: shelved,
        filtered: filtered,
        displayView: displayView,
        layout: layout,
        viewController: viewController,
      );
    }
    final contentPadding = ReaderPageScaffold.contentPaddingOf(context);
    return ReaderPageScaffold(
      target: ReaderPageTarget.bookshelf,
      // 书架自带滚动体：外层若是页级 SingleChildScrollView，列表的
      // builder 惰性会失效（需按内容固有高度全量布局）。
      childOwnScroll: true,
      headerPadding: EdgeInsets.zero,
      onRefresh:
          () => ref.read(readerBookshelfControllerProvider.notifier).refresh(),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                AppLocalizations.of(context).readerNavBookshelf,
                style: TextStyle(
                  color: rc.onSurface,
                  fontSize: MediaQuery.sizeOf(context).width >= 1024 ? 36 : 30,
                  height: 1.15,
                  fontFamily: kReaderSerifFamily,
                  fontStyle: FontStyle.italic,
                  letterSpacing: -0.5,
                ),
              ),
              const Spacer(),
              Text(
                '${shelf?.totalElements ?? 0}',
                style: TextStyle(
                  color: rc.onSurfaceVariant,
                  fontSize: AppTypography.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: rc.outlineVariant.withValues(alpha: 0.6)),
        ],
      ),
      child: ReaderParseFeedback(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: InfiniteScrollTrigger(
                enabled:
                    (shelf?.hasMore ?? false) &&
                    !(shelf?.loadingMore ?? false) &&
                    shelf?.errorMessage == null,
                onLoadMore:
                    () =>
                        ref
                            .read(readerBookshelfControllerProvider.notifier)
                            .loadMore(),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: contentPadding.left,
                          right: contentPadding.right,
                          bottom: 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildCollectionsStrip(shelf, false),
                            ReaderBookshelfControls(
                              view: displayView,
                              items: shelved,
                              onSearch: viewController.setSearch,
                              onStatus: viewController.setStatus,
                              onType: viewController.setType,
                              onGenre: viewController.setGenre,
                              onSort: viewController.setSort,
                              onToggleLayout:
                                  () => viewController.toggleLayout(layout),
                              isSelecting: _selecting,
                              onToggleSelection: _toggleSelectionMode,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (shelf?.errorMessage != null)
                      SliverToBoxAdapter(
                        child: MaterialBanner(
                          content: Text(shelf!.errorMessage!),
                          actions: [
                            TextButton(
                              onPressed:
                                  shelved.isEmpty
                                      ? () => ref.invalidate(
                                        readerBookshelfControllerProvider,
                                      )
                                      : () =>
                                          ref
                                              .read(
                                                readerBookshelfControllerProvider
                                                    .notifier,
                                              )
                                              .loadMore(),
                              child: Text(
                                AppLocalizations.of(context).readerRetry,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (shelved.isEmpty && !(shelf?.hasMore ?? false))
                      SliverFillRemaining(
                        hasScrollBody: false,
                        // 与书库空态一致：贴内容区顶部、水平居中，不在剩余高度里垂直居中。
                        child: Padding(
                          padding: const EdgeInsets.only(top: 32),
                          child: ReaderEmptyState(
                            title:
                                AppLocalizations.of(context).readerShelfEmpty,
                            subtitle:
                                AppLocalizations.of(
                                  context,
                                ).readerShelfEmptyHint,
                            icon: Icons.auto_stories_outlined,
                            action: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => context.go('/reader'),
                                  icon: const Icon(
                                    Icons.library_books_outlined,
                                    size: AppControlTokens.buttonIconSize,
                                  ),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    ).readerGoToLibrary,
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primaryBg,
                                    foregroundColor: primaryFg,
                                  ),
                                ),
                                ReaderLibraryImportAction(
                                  style: ImportButtonStyle.outlinedButton,
                                  label:
                                      AppLocalizations.of(
                                        context,
                                      ).readerImportBooks,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else if (filtered.isEmpty &&
                        needsFullWindow &&
                        (shelf?.hasMore ?? false) &&
                        shelf?.errorMessage == null)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: AppLoading()),
                      )
                    else if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 32),
                          child: ReaderEmptyState(
                            title:
                                AppLocalizations.of(
                                  context,
                                ).readerNoSearchResults,
                            subtitle:
                                AppLocalizations.of(context).readerSearchHint,
                            icon: Icons.search_off_rounded,
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          MediaQuery.sizeOf(context).width >= 1024 ? 32 : 24,
                          0,
                          MediaQuery.sizeOf(context).width >= 1024 ? 32 : 24,
                          _selecting
                              ? (contentPadding.bottom > 112
                                  ? contentPadding.bottom
                                  : 112)
                              : (contentPadding.bottom > 40
                                  ? contentPadding.bottom
                                  : 40),
                        ),
                        // 托管/紧凑档为纸封网格（样例两页签书架），桌面宽档保持行式。
                        sliver:
                            layout == ReaderShelfLayout.grid
                                ? SliverGrid(
                                  gridDelegate:
                                      SliverGridDelegateWithMaxCrossAxisExtent(
                                        maxCrossAxisExtent: 220,
                                        mainAxisSpacing: 18,
                                        crossAxisSpacing: 14,
                                        childAspectRatio: 0.52,
                                      ),
                                  delegate: SliverChildBuilderDelegate((
                                    context,
                                    index,
                                  ) {
                                    final group = displayGroups[index];
                                    final item = group.item;
                                    final groupSelected = group.volumes.every(
                                      (volume) =>
                                          _selectedIds.contains(volume.id),
                                    );
                                    return _BookshelfCoverTile(
                                      item: item,
                                      volumeCount: group.volumes.length,
                                      selected: groupSelected,
                                      onTap:
                                          _selecting
                                              ? () =>
                                                  _toggleGroupSelection(group)
                                              : () => context.push(
                                                '/reader/items/${item.id}',
                                              ),
                                    );
                                  }, childCount: displayGroups.length),
                                )
                                : SliverList(
                                  delegate: SliverChildBuilderDelegate((
                                    context,
                                    index,
                                  ) {
                                    final item = filtered[index];
                                    return Container(
                                      decoration: BoxDecoration(
                                        border: Border(
                                          bottom: BorderSide(
                                            color: borderColor,
                                          ),
                                        ),
                                      ),
                                      child: ReaderShelfRow(
                                        index: index,
                                        item: item,
                                        selectionMode: _selecting,
                                        selected: _selectedIds.contains(
                                          item.id,
                                        ),
                                        onTap:
                                            _selecting
                                                ? () => _toggleItemSelection(
                                                  item.id,
                                                )
                                                : () => context.push(
                                                  '/reader/items/${item.id}',
                                                ),
                                      ),
                                    );
                                  }, childCount: filtered.length),
                                ),
                      ),
                    if (needsFullWindow &&
                        filtered.isNotEmpty &&
                        (shelf?.loadingMore ?? false))
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 24),
                          child: Center(child: AppLoading()),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_selecting)
              Positioned(
                left: 16,
                right: 16,
                bottom:
                    (MobileShellScope.isHosted(context)
                        ? MobileShellScope.overlayInsetsOf(context).bottom
                        : 0) +
                    12,
                child: _BookshelfBulkBar(
                  count: _selectedIds.length,
                  busy: _batchBusy,
                  onMarkRead: () => _markSelectedRead(shelved),
                  onAddToCollection:
                      () => unawaited(_addSelectedToCollection(_selectedIds)),
                  onRemove: _removeSelected,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHostedBookshelf({
    required ReaderBookshelfState? shelf,
    required List<ReaderItem> shelved,
    required List<ReaderItem> filtered,
    required ReaderBookshelfViewState displayView,
    required ReaderShelfLayout layout,
    required ReaderBookshelfViewController viewController,
  }) {
    final l10n = AppLocalizations.of(context);
    void goLibrary() {
      unawaited(viewController.setSearch(''));
      // 保留当前状态筛选（对齐 READER-PLAN.md:41 / 首页进书库语义），避免切换页签意外丢失筛选。
      unawaited(viewController.setType(null));
      unawaited(viewController.setGenre(null));
      ref.read(readerCenterControllerProvider.notifier).resetLibraryFilters();
      context.go('/reader?view=library');
    }

    Future<void> markItemStatus(ReaderItem item, {required bool read}) async {
      try {
        await setReaderItemReadingStatus(
          ref,
          item: item,
          readingStatus:
              read ? ReaderReadingStatus.completed : ReaderReadingStatus.unread,
          resetProgress: !read,
        );
        if (!mounted) return;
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
      isShelfPage: true,
      title: l10n.readerNavBookshelf,
      allItems: shelved,
      filteredItems: filtered,
      view: displayView,
      topBanner: _buildCollectionsStrip(shelf, true),
      headerAction:
          MediaQuery.sizeOf(context).shortestSide >= 700
              ? TabletTopbarActionButton(
                tooltip: l10n.readerGoToLibrary,
                icon: OmniIcons.plus,
                onTap: goLibrary,
              )
              : MobileGlassIconButton(
                tooltip: l10n.readerGoToLibrary,
                vector: OmniIcons.plus,
                onPressed: goLibrary,
              ),
      onBack: () => context.go('/reader'),
      onRefresh:
          () => ref.read(readerBookshelfControllerProvider.notifier).refresh(),
      onSearch: (v) => unawaited(viewController.setSearch(v)),
      onStatus: (v) => unawaited(viewController.setStatus(v)),
      onType: (v) => unawaited(viewController.setType(v)),
      onGenre: (v) => unawaited(viewController.setGenre(v)),
      onSort: (v) => unawaited(viewController.setSort(v)),
      onSelectLayout: (target) {
        if (target != layout) {
          unawaited(viewController.toggleLayout(layout));
        }
      },
      onClearFilters: () {
        unawaited(viewController.setSearch(''));
        unawaited(viewController.setStatus(ReaderShelfStatus.all));
        unawaited(viewController.setType(null));
        unawaited(viewController.setGenre(null));
      },
      onOpenItem: (item) => context.push('/reader/items/${item.id}'),
      onToggleBookshelf: (item) async {
        try {
          await ref
              .read(readerCenterControllerProvider.notifier)
              .setBookshelf(item.id, onBookshelf: !item.addedToBookshelf);
          if (!mounted) return;
          showReaderSnackBar(
            context,
            item.addedToBookshelf
                ? l10n.readerRemovedFromBookshelf
                : l10n.readerAddedToBookshelf,
          );
        } on Exception {
          if (!mounted) return;
          showReaderSnackBar(context, l10n.readerOperationFailed);
        }
      },
      onMarkReadSingle: (item) => markItemStatus(item, read: true),
      onMarkUnreadSingle: (item) => markItemStatus(item, read: false),
      onMarkSelectedRead: (ids) async {
        _selectedIds
          ..clear()
          ..addAll(ids);
        await _markSelectedRead(shelved);
      },
      onBulkShelfAction: (ids) async {
        _selectedIds
          ..clear()
          ..addAll(ids);
        await _removeSelected();
      },
      onBulkAddToCollection: _addSelectedToCollection,
      onBrowseLibrary: goLibrary,
      hasMore: (shelf?.hasMore ?? false) && shelf?.errorMessage == null,
      loadingMore: shelf?.loadingMore ?? false,
      onLoadMore:
          () => unawaited(
            ref.read(readerBookshelfControllerProvider.notifier).loadMore(),
          ),
      errorBanner:
          shelf?.errorMessage == null
              ? null
              : MaterialBanner(
                content: Text(shelf!.errorMessage!),
                actions: [
                  TextButton(
                    onPressed:
                        shelved.isEmpty
                            ? () => ref.invalidate(
                              readerBookshelfControllerProvider,
                            )
                            : () =>
                                ref
                                    .read(
                                      readerBookshelfControllerProvider
                                          .notifier,
                                    )
                                    .loadMore(),
                    child: Text(l10n.readerRetry),
                  ),
                ],
              ),
    );
  }
}

/// 书架纸封网格瓦片（样例 shelf-cover）：封面 + 题名 + 类型/进度微行。
class _BookshelfCoverTile extends StatelessWidget {
  const _BookshelfCoverTile({
    required this.item,
    required this.onTap,
    this.volumeCount = 1,
    this.selected = false,
  });

  final ReaderItem item;
  final VoidCallback onTap;
  final int volumeCount;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final percent = normalizeReaderProgressPercent(item.progressPercent);
    final titleColor =
        hosted ? context.env.ink : Theme.of(context).colorScheme.onSurface;
    final subColor =
        hosted
            ? context.env.inkMuted
            : Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius:
                        hosted
                            ? const BorderRadius.horizontal(
                              left: Radius.circular(3),
                              right: Radius.circular(10),
                            )
                            : const BorderRadius.vertical(
                              top: Radius.circular(6),
                              bottom: Radius.circular(3),
                            ),
                    boxShadow:
                        hosted
                            ? [
                              BoxShadow(
                                color: context.env.readerCoverSpine,
                                offset: const Offset(-3, 0),
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.24),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ]
                            : null,
                  ),
                  child: ClipRRect(
                    borderRadius:
                        hosted
                            ? const BorderRadius.horizontal(
                              left: Radius.circular(3),
                              right: Radius.circular(10),
                            )
                            : const BorderRadius.vertical(
                              top: Radius.circular(6),
                              bottom: Radius.circular(3),
                            ),
                    child: ReaderBookCover(
                      item: item,
                      size: ReaderCoverSize.large,
                      thumbnailWidth: 300,
                    ),
                  ),
                ),
                if (volumeCount > 1)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: _BookshelfCoverBadge(
                      label: l10n.readerSeriesVolumeCount(volumeCount),
                    ),
                  ),
                if (selected)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Icon(
                      Icons.check_circle_rounded,
                      color:
                          hosted
                              ? context.env.accent
                              : Theme.of(context).colorScheme.primary,
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTypography.bodySmall,
                fontWeight: FontWeight.w600,
                color: titleColor,
              ),
            ),
          ),
          if (percent > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                l10n.readerReadingProgress(percent.round()),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTypography.labelSmall,
                  color: subColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BookshelfBulkBar extends StatelessWidget {
  const _BookshelfBulkBar({
    required this.count,
    required this.busy,
    required this.onMarkRead,
    required this.onAddToCollection,
    required this.onRemove,
  });

  final int count;
  final bool busy;
  final VoidCallback onMarkRead;
  final VoidCallback onAddToCollection;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hosted = MobileShellScope.isHosted(context);
    final color =
        hosted
            ? context.env.stage.withValues(alpha: 0.96)
            : Theme.of(context).colorScheme.surfaceContainerHigh;
    final ink =
        hosted ? context.env.ink : Theme.of(context).colorScheme.onSurface;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      elevation: hosted ? 3 : 2,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                hosted
                    ? context.env.line13
                    : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Text(
                l10n.filesSelectedCount(count),
                style: TextStyle(
                  color: ink,
                  fontSize: AppTypography.bodySmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: busy || count == 0 ? null : onMarkRead,
              icon:
                  busy
                      ? const SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.done_all_rounded, size: 17),
              label: Text(l10n.desktopBookMarkRead),
            ),
            TextButton.icon(
              onPressed: busy || count == 0 ? null : onAddToCollection,
              icon: const Icon(Icons.playlist_add_rounded, size: 17),
              label: const Text('加入书单'),
            ),
            TextButton.icon(
              onPressed: busy || count == 0 ? null : onRemove,
              icon: const Icon(Icons.bookmark_remove_outlined, size: 17),
              label: Text(l10n.readerRemoveFromBookshelf),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookshelfCoverBadge extends StatelessWidget {
  const _BookshelfCoverBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: AppTypography.labelMicro,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
