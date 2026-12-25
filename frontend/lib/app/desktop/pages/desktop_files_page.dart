import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:omninest/app/desktop/desktop_backdrop_layer.dart';
import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_import_filter.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_view.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/desktop/widgets/desktop_select.dart';
import 'package:omninest/app/desktop/widgets/desktop_skeleton.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/errors/error_code_l10n.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/utils/clipboard_writer.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/files/application/file_download_url_provider.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart'
    show ExternalFileItem, ExternalStorageConnector;
import 'package:omninest/features/files/domain/file_preview_target.dart';
import 'package:omninest/features/files/presentation/pages/external_file_preview_page.dart';
import 'package:omninest/features/files/presentation/widgets/file_thumbnail.dart';
import 'package:omninest/platform/browser_file_drop_target.dart';
import 'package:omninest/platform/file_pick.dart';
import 'package:omninest/platform/platform_capabilities.dart';

part 'desktop_files_actions.dart';
part 'desktop_files_batch_actions.dart';
part 'desktop_files_dialogs.dart';
part 'desktop_files_rail.dart';
part 'desktop_files_rail_tree.dart';
part 'desktop_files_rail_storage.dart';
part 'desktop_files_grid.dart';
part 'desktop_files_rows.dart';
part 'desktop_files_rows_drag.dart';
part 'desktop_files_sections.dart';
part 'desktop_files_table.dart';
part 'desktop_files_copy_actions.dart';
part 'desktop_files_drop.dart';
part 'desktop_files_external.dart';
part 'desktop_files_external_account.dart';

/// 桌面文件页（样例 `Files.tsx`）。
class DesktopFilesPage extends ConsumerStatefulWidget {
  const DesktopFilesPage({
    this.initialSection,
    this.initialFolderId,
    this.initialFolderName,
    super.key,
  });

  /// `?section=` 深链（工具总入口按分区直达）。
  final FileManagerSection? initialSection;
  final String? initialFolderId;
  final String? initialFolderName;

  @override
  ConsumerState<DesktopFilesPage> createState() => _DesktopFilesPageState();
}

class _DesktopFilesPageState extends ConsumerState<DesktopFilesPage> {
  final TextEditingController _search = TextEditingController();
  final FocusNode _pageFocus = FocusNode(debugLabel: 'desktop-files');

  static const double _defaultRailWidth = 244.0;
  double _railWidth = _defaultRailWidth;
  FileManagerSection? _appliedSection;
  String? _appliedFolderId;
  String? _selectionAnchorId;
  bool _dragging = false;
  String? _externalHoverId;
  String? _renamingNodeId;
  Timer? _expandTimer;
  final Map<String, GlobalKey> _folderKeys = <String, GlobalKey>{};

  void _beginRename(
    FileBrowserController controller,
    FileBrowserState? state,
    FileNode node,
  ) {
    if (state != null && state.viewMode != FileBrowserViewMode.grid) {
      setState(() => _renamingNodeId = node.id);
      return;
    }
    unawaited(_showRenameDialog(context, controller, node));
  }

  void _cancelInlineRename() {
    if (_renamingNodeId != null) {
      setState(() => _renamingNodeId = null);
    }
  }

  Future<void> _commitInlineRename(
    FileBrowserController controller,
    FileNode node,
    String rawName,
  ) async {
    final nextName = rawName.trim();
    setState(() => _renamingNodeId = null);
    if (nextName.isEmpty || nextName == node.name) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    try {
      await controller.renameFile(node, nextName);
    } on Object catch (error) {
      if (mounted) {
        showDesktopToast(
          context,
          failureToast(l10n, l10n.filesRename, error),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.info,
        );
      }
    }
  }

  @override
  void dispose() {
    _expandTimer?.cancel();
    _search.dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  void _setDragging(bool value) {
    if (!mounted || _dragging == value) {
      return;
    }
    setState(() => _dragging = value);
  }

  GlobalKey _folderKey(String id) {
    if (_folderKeys.length > 120) {
      _folderKeys.removeWhere(
        (keyId, key) => keyId != id && key.currentContext == null,
      );
    }
    return _folderKeys.putIfAbsent(id, GlobalKey.new);
  }

  String? _folderAt(Offset globalPosition) {
    for (final entry in _folderKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) {
        continue;
      }
      final origin = box.localToGlobal(Offset.zero);
      if ((origin & box.size).contains(globalPosition)) {
        return entry.key;
      }
    }
    return null;
  }

  void _trackExternalHover(
    Offset globalPosition,
    FileBrowserController controller,
  ) {
    final id = _folderAt(globalPosition);
    if (id == _externalHoverId) {
      return;
    }
    _expandTimer?.cancel();
    _expandTimer = null;
    if (mounted) {
      setState(() => _externalHoverId = id);
    }
    if (id == null) {
      return;
    }
    _expandTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _externalHoverId != id) {
        return;
      }
      final state = ref.read(fileBrowserControllerProvider).asData?.value;
      final folder = state?.files.where((node) => node.id == id).firstOrNull;
      if (folder != null && folder.isFolder) {
        _clearExternalHover();
        unawaited(
          state?.spaceType == 'SHARED'
              ? controller.openSharedSpaceFolder(folder)
              : controller.openFolder(folder),
        );
      }
    });
  }

  void _clearExternalHover() {
    _expandTimer?.cancel();
    _expandTimer = null;
    if (!mounted || _externalHoverId == null) {
      return;
    }
    setState(() => _externalHoverId = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    final controller = ref.read(fileBrowserControllerProvider.notifier);

    // 拆分订阅：将传输进度等高频状态隔离至局部 Consumer，避免无关字段触发整页重建。
    final loadPhase = ref.watch(
      fileBrowserControllerProvider.select((async) {
        return (
          hasValue: async.hasValue,
          isLoading: async.isLoading && !async.hasValue,
          hasError: async.hasError && !async.hasValue,
          error: async.hasError && !async.hasValue ? async.error : null,
        );
      }),
    );
    final section = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.section ?? FileManagerSection.allFiles,
      ),
    );
    final grid = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.viewMode == FileBrowserViewMode.grid,
      ),
    );
    final spaceType = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.spaceType,
      ),
    );
    final selected = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.selectedFileIds ?? const <String>{},
      ),
    );
    final lastActionError = ref.watch(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.lastActionError,
      ),
    );
    final contentSignature = ref.watch(
      fileBrowserControllerProvider.select((async) {
        final value = async.asData?.value;
        if (value == null) return null;
        return (
          isBusy: value.isBusy,
          draftFolderName: value.draftFolderName,
          searchQuery: value.searchQuery,
          fileCategory: value.fileCategory,
          sortBy: value.sortBy,
          sortAscending: value.sortAscending,
          files: value.files,
          favoriteFiles: value.favoriteFiles,
          recentFiles: value.recentFiles,
          recycleBin: value.recycleBin,
          parentId: value.parentId,
          breadcrumbs: value.breadcrumbs,
          sharedSpaceBreadcrumbs: value.sharedSpaceBreadcrumbs,
          sharedSpaceUsage: value.sharedSpaceUsage,
          sharedUploadedByMe: value.sharedUploadedByMe,
          sharedSort: value.sharedSort,
          totalCount: _totalCount(value, value.section),
          currentPage: _currentPage(value, value.section),
          pageSize: _pageSize(value, value.section),
          // 仅在对应子分区活跃时订阅该分区列表，其余分区交由独立悬浮卡订阅传输进度。
          sectionPayload: switch (value.section) {
            FileManagerSection.uploadQueue => _transfers(value),
            FileManagerSection.externalStorage => (
              value.externalAccounts,
              value.externalFiles,
              value.externalBrowseAccountId,
              value.externalBrowseError,
              value.externalMeta,
              value.externalSpace,
              value.isExternalBrowseLoading,
              value.externalBrowsePath,
            ),
            FileManagerSection.myShares || FileManagerSection.shareManagement =>
              (value.myShares, value.shareLinks, value.shareScopeAll),
            FileManagerSection.sharedWithMe => value.sharedWithMe,
            FileManagerSection.importTasks => value.importTasks,
            FileManagerSection.storageStats => value.storageStats,
            _ => null,
          },
        );
      }),
    );
    final state =
        loadPhase.hasValue
            ? ref.read(fileBrowserControllerProvider).asData?.value
            : null;
    final stats = ref.watch(
      fileStorageStatsProvider.select((async) => async.asData?.value),
    );
    final backdropActive =
        DesktopShellScope.isHosted(context)
            ? DesktopShellScope.isBackdropActive(context)
            : desktopBackdropVisibleForRoute(ref, DesktopRoutes.files);

    if (state != null) {
      _applyInitialSection(section);
    }

    final items = _itemsForSection(state, section, _search.text);
    final showTree = MediaQuery.sizeOf(context).width > 1180;
    final canUpload =
        section == FileManagerSection.allFiles ||
        section == FileManagerSection.sharedSpace;
    final isBusy = contentSignature?.isBusy ?? false;
    final draftFolderName = contentSignature?.draftFolderName;

    final solidSurface = LowPerfScope.isSolidSurface(context);
    final cardRadius = BorderRadius.circular(18);
    final mainCardBody = Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        // 对齐原型 surface.css:25-29 & legible.css:112-118：
        // Solid 模式严格不透明 panelSolid；Glass 模式深色半透舱、浅色壁纸水晶面。
        color:
            solidSurface
                ? skin.panelSolid
                : skin.isDark
                ? skin.card
                : (backdropActive
                    ? Colors.white.withValues(alpha: 0.60)
                    : skin.panelSolid),
        borderRadius: cardRadius,
        border: Border.all(
          color:
              solidSurface
                  ? skin.line
                  : (skin.isDark
                      ? skin.line
                      : (backdropActive
                          ? Colors.white.withValues(alpha: 0.46)
                          : skin.line2)),
        ),
        boxShadow:
            skin.isDark
                ? const <BoxShadow>[]
                : [
                  BoxShadow(
                    color: DesktopPalette.shadowLight,
                    blurRadius: 30,
                    spreadRadius: -18,
                    offset: const Offset(0, 10),
                  ),
                ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FilesToolbar(
            controller: controller,
            section: section,
            state: state,
            search: _search,
            onSearch: controller.setSearchQuery,
            grid: grid,
            canUpload: canUpload,
            onOpenRailDrawer:
                showTree
                    ? null
                    : () => unawaited(
                      showDesktopDrawer<void>(
                        context,
                        width: 300,
                        builder:
                            (drawerContext) => Padding(
                              padding: const EdgeInsets.all(14),
                              child: _FilesRail(
                                state: state,
                                section: section,
                                stats: state?.storageStats ?? stats,
                                onSection: (value) {
                                  closeDesktopModal(drawerContext);
                                  _goSection(controller, value);
                                },
                                onSharedRoot: () {
                                  closeDesktopModal(drawerContext);
                                  unawaited(controller.goToSharedSpaceRoot());
                                },
                                onSharedRecent: () {
                                  closeDesktopModal(drawerContext);
                                  unawaited(controller.showSharedRecent());
                                },
                                onSharedUploadedByMe: () {
                                  closeDesktopModal(drawerContext);
                                  unawaited(
                                    controller.showSharedUploadedByMe(),
                                  );
                                },
                                onNewFolder: () {
                                  closeDesktopModal(drawerContext);
                                  _beginNewFolder(controller, state);
                                },
                                onSpaceChanged: (spaceType) {
                                  closeDesktopModal(drawerContext);
                                  _switchSpace(controller, spaceType);
                                },
                                onOpenFolder: (folder, path) {
                                  closeDesktopModal(drawerContext);
                                  _openFolder(
                                    controller,
                                    folder,
                                    shared: spaceType == 'SHARED',
                                    breadcrumbs: path,
                                  );
                                },
                                onMoveFiles:
                                    (ids, target) =>
                                        controller.moveFilesTo(ids, target),
                              ),
                            ),
                      ),
                    ),
            onNewFolder: () => _beginNewFolder(controller, state),
            onUpload: () => _pickAndUpload(controller, state),
            onEmptyRecycle:
                () => _showPurgeDialog(
                  context,
                  controller,
                  state?.recycleBin ?? const <FileNode>[],
                ),
          ),
          if (state != null && lastActionError != null) ...[
            const SizedBox(height: 10),
            _ActionErrorBanner(
              message: lastActionError.displayMessage,
              onDismiss: controller.clearActionError,
            ),
          ],
          const SizedBox(height: 12),
          _SectionNotices(section: section, state: state),
          if (state != null && selected.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SelectionBar(
              section: section,
              state: state,
              onClear: () {
                controller.clearSelection();
                ref.read(desktopShellProvider.notifier).clearDetail();
              },
              onDownload: () => _downloadSelected(state, controller),
              onDelete: () => _deleteSelected(controller, state),
              onRestore: () => _restoreSelected(controller),
              onPurge:
                  () => _showPurgeDialog(
                    context,
                    controller,
                    _selectedNodes(state),
                  ),
              onFavorite: () => _favoriteSelected(state, controller),
              onMoveToShared:
                  () => _moveSelectedToSpace(controller, state, toShared: true),
              onMoveToPersonal:
                  () =>
                      _moveSelectedToSpace(controller, state, toShared: false),
              onShare:
                  () => _showShareDialog(
                    context,
                    controller,
                    _selectedNodes(state).first,
                  ),
              onRename:
                  () => _beginRename(
                    controller,
                    state,
                    _selectedNodes(state).first,
                  ),
            ),
          ],
          if (section == FileManagerSection.externalStorage) ...[
            const SizedBox(height: 12),
            Expanded(
              child: _ExternalSection(state: state, controller: controller),
            ),
          ] else if (section == FileManagerSection.myShares ||
              section == FileManagerSection.shareManagement) ...[
            const SizedBox(height: 12),
            Expanded(
              child: _SharesSection(
                state: state,
                controller: controller,
                onCopy: (link) => _copyShareLink(controller, link),
              ),
            ),
          ] else if (section == FileManagerSection.sharedWithMe) ...[
            const SizedBox(height: 12),
            Expanded(
              child: _WithMeSection(
                state: state,
                controller: controller,
                onDownload:
                    (node) => unawaited(_openDownload(controller, node)),
              ),
            ),
          ] else if (section == FileManagerSection.uploadQueue) ...[
            const SizedBox(height: 12),
            Expanded(
              child: _UploadQueueSection(state: state, controller: controller),
            ),
          ] else if (section == FileManagerSection.importTasks) ...[
            const SizedBox(height: 12),
            Expanded(child: _ImportTasksSection(state: state)),
          ] else if (section == FileManagerSection.storageStats) ...[
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: _StorageSection(stats: state?.storageStats ?? stats),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Expanded(
              child:
                  state == null && loadPhase.isLoading
                      ? SingleChildScrollView(
                        child:
                            grid
                                ? const _FileGridSkeleton()
                                : const DesktopSkeletonRows(count: 8),
                      )
                      : state == null && loadPhase.hasError
                      ? DesktopErrorView(
                        message: errorReason(loadPhase.error!, l10n),
                        onRetry:
                            () => ref.invalidate(fileBrowserControllerProvider),
                        minHeightFactor: 0.24,
                      )
                      : grid
                      ? (items.isEmpty &&
                              (section != FileManagerSection.allFiles ||
                                  draftFolderName == null)
                          ? SingleChildScrollView(
                            child: _FilesEmpty(
                              section: section,
                              shared: spaceType == 'SHARED',
                              filtered:
                                  (state?.searchQuery.isNotEmpty ?? false) ||
                                  state?.fileCategory !=
                                      FileBrowserFileCategory.all,
                              onClear: () {
                                _search.clear();
                                controller.setSearchQuery('');
                                controller.setFileCategory(
                                  FileBrowserFileCategory.all,
                                );
                              },
                            ),
                          )
                          : _FileGrid(
                            items: items,
                            draftFolderName:
                                section == FileManagerSection.allFiles
                                    ? draftFolderName
                                    : null,
                            onDraftSubmit: controller.commitFolderCreation,
                            onDraftCancel: controller.cancelFolderCreation,
                            selected: selected,
                            draggable: section != FileManagerSection.recycleBin,
                            externalHoverId: _externalHoverId,
                            folderKeyBuilder: _folderKey,
                            onDropFiles:
                                (ids, targetId) => unawaited(
                                  controller.moveFilesTo(ids, targetId),
                                ),
                            onTap:
                                (node) => _activate(
                                  controller,
                                  node,
                                  shared: spaceType == 'SHARED',
                                ),
                            onSelect:
                                (node) => _select(
                                  controller,
                                  node,
                                  orderedItems: items,
                                ),
                            onToggleSelect:
                                (node) => _toggleSelect(controller, node),
                            onMenu:
                                (node, position) => _openRowMenu(
                                  context,
                                  controller,
                                  state,
                                  node,
                                  position,
                                ),
                            onFavorite:
                                section == FileManagerSection.recycleBin ||
                                        spaceType == 'SHARED'
                                    ? null
                                    : (node) => unawaited(
                                      node.favorited
                                          ? controller.removeFavorite(node)
                                          : controller.addFavorite(node),
                                    ),
                            onShare:
                                section == FileManagerSection.recycleBin ||
                                        spaceType == 'SHARED'
                                    ? null
                                    : (node) => _showShareDialog(
                                      context,
                                      controller,
                                      node,
                                    ),
                          ))
                      : CustomScrollView(
                        shrinkWrap: false,
                        slivers: [
                          if (items.isNotEmpty)
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyFileTableHead(
                                sort: state?.sortBy ?? FileBrowserSortBy.name,
                                ascending: state?.sortAscending ?? true,
                                onSort:
                                    (value) =>
                                        _sortBy(controller, state, value),
                                allSelected:
                                    items.isNotEmpty &&
                                    items.every(
                                      (node) => selected.contains(node.id),
                                    ),
                                someSelected: items.any(
                                  (node) => selected.contains(node.id),
                                ),
                                onToggleSelectAll:
                                    () => _toggleSelectAll(
                                      controller,
                                      items,
                                      selected,
                                    ),
                              ),
                            ),
                          if (section == FileManagerSection.allFiles &&
                              draftFolderName != null)
                            SliverToBoxAdapter(
                              child: _DesktopDraftFolderRow(
                                defaultName: draftFolderName,
                                onSubmit: controller.commitFolderCreation,
                                onCancel: controller.cancelFolderCreation,
                              ),
                            ),
                          () {
                            final entries = _buildFileRowEntries(
                              state,
                              items,
                              selected,
                            );
                            if (state != null && entries.isNotEmpty) {
                              return SliverList.builder(
                                itemCount: entries.length,
                                itemBuilder:
                                    (context, index) => _buildFileRowWidget(
                                      state: state,
                                      controller: controller,
                                      orderedItems: items,
                                      selected: selected,
                                      entry: entries[index],
                                    ),
                              );
                            }
                            if (state != null &&
                                !isBusy &&
                                items.isEmpty &&
                                (section != FileManagerSection.allFiles ||
                                    draftFolderName == null)) {
                              return SliverToBoxAdapter(
                                child: _FilesEmpty(
                                  section: section,
                                  shared: spaceType == 'SHARED',
                                  filtered:
                                      (state.searchQuery.isNotEmpty) ||
                                      state.fileCategory !=
                                          FileBrowserFileCategory.all,
                                  onClear: () {
                                    _search.clear();
                                    controller.setSearchQuery('');
                                    controller.setFileCategory(
                                      FileBrowserFileCategory.all,
                                    );
                                  },
                                ),
                              );
                            }
                            return const SliverToBoxAdapter(
                              child: SizedBox.shrink(),
                            );
                          }(),
                        ],
                      ),
            ),
          ],
          if (state != null &&
              _isPagedSection(section) &&
              _totalCount(state, section) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: DesktopPager(
                page: _currentPage(state, section),
                pageSize: _pageSize(state, section),
                totalItems: _totalCount(state, section),
                pageSizeOptions: const [10, 20, 50],
                onPageChanged:
                    (nextPage) =>
                        unawaited(controller.goToPage(section, page: nextPage)),
                onPageSizeChanged:
                    (nextSize) => unawaited(
                      controller.goToPage(section, page: 0, size: nextSize),
                    ),
              ),
            ),
        ],
      ),
    );

    final page = DesktopPage(
      maxWidth: double.infinity,
      topPadding: DesktopMetrics.pageTopPaddingCompact,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showTree) ...[
                SizedBox(
                  width: _railWidth,
                  child: _FilesRail(
                    state: state,
                    section: section,
                    stats: state?.storageStats ?? stats,
                    onSection: (value) => _goSection(controller, value),
                    onSharedRoot:
                        () => unawaited(controller.goToSharedSpaceRoot()),
                    onSharedRecent:
                        () => unawaited(controller.showSharedRecent()),
                    onSharedUploadedByMe:
                        () => unawaited(controller.showSharedUploadedByMe()),
                    onNewFolder: () => _beginNewFolder(controller, state),
                    onSpaceChanged:
                        (spaceType) => _switchSpace(controller, spaceType),
                    onOpenFolder:
                        (folder, path) => _openFolder(
                          controller,
                          folder,
                          shared: spaceType == 'SHARED',
                          breadcrumbs: path,
                        ),
                    onMoveFiles:
                        (ids, target) => controller.moveFilesTo(ids, target),
                  ),
                ),
                _RailResizeHandle(
                  width: _railWidth,
                  onChanged: (next) => setState(() => _railWidth = next),
                  onReset: () => setState(() => _railWidth = _defaultRailWidth),
                ),
              ],
              Expanded(
                child: DesktopSurfaceContext(
                  onCardSurface: true,
                  child:
                      backdropActive && !solidSurface
                          ? DesktopGlassSurface(
                            borderRadius: cardRadius,
                            blur: 28,
                            saturation: 1.25,
                            child: mainCardBody,
                          )
                          : mainCardBody,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final content = Stack(
      children: [
        _PageFocus(
          focusNode: _pageFocus,
          onKey: (event) => _handleKey(event, controller, state, section),
          child: page,
        ),
        Consumer(
          builder: (context, ref, _) {
            final transferState = ref.watch(
              fileBrowserControllerProvider.select((async) {
                final value = async.asData?.value;
                if (value == null) return null;
                return _transfers(value).isNotEmpty ? value : null;
              }),
            );
            if (transferState == null) {
              return const SizedBox.shrink();
            }
            return Positioned(
              right: 28,
              bottom: DesktopMetrics.playerBarClearance,
              child: _TransfersCard(
                state: transferState,
                controller: controller,
              ),
            );
          },
        ),
        if (_dragging)
          Positioned.fill(
            child: _DropVeil(
              target: () {
                final crumbs =
                    spaceType == 'SHARED'
                        ? state?.sharedSpaceBreadcrumbs
                        : state?.breadcrumbs;
                if (crumbs != null && crumbs.isNotEmpty) {
                  return crumbs.last.name;
                }
                return spaceType == 'SHARED'
                    ? AppLocalizations.of(context).filesSharedSpace
                    : _sectionTitle(AppLocalizations.of(context), section);
              }(),
            ),
          ),
      ],
    );

    return _uploadDropTarget(
      content,
      canUpload: canUpload,
      controller: controller,
      state: state,
    );
  }
}

class _PageFocus extends StatelessWidget {
  const _PageFocus({
    required this.focusNode,
    required this.onKey,
    required this.child,
  });

  final FocusNode focusNode;
  final KeyEventResult Function(KeyEvent event) onKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: focusNode,
      autofocus: true,
      onKeyEvent: (node, event) => onKey(event),
      child: child,
    );
  }
}
