part of 'file_browser_page.dart';

class _FileSectionBody extends StatelessWidget {
  const _FileSectionBody({super.key, required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context) {
    return switch (state.section) {
      FileManagerSection.allFiles ||
      FileManagerSection.sharedSpace ||
      FileManagerSection.recent ||
      FileManagerSection.favorites ||
      FileManagerSection.recycleBin => _FileNodeWorkspace(state: state),
      FileManagerSection.sharedWithMe => _SharedWithMeWorkspace(state: state),
      // 合并分享页：我的创建 / 全部链接（管理员）双作用域；
      // shareManagement 旧入口重定向到同一页面。
      FileManagerSection.myShares ||
      FileManagerSection.shareManagement => _ShareWorkspace(
        shares: state.shareScopeAll ? state.shareLinks : state.myShares,
        state: state,
      ),
      FileManagerSection.storageStats => _HostedStorageStatsPage(
        stats: state.storageStats,
      ),
      FileManagerSection.uploadQueue => _UploadQueueWorkspace(state: state),
      FileManagerSection.externalStorage => _ExternalStorageWorkspace(
        state: state,
      ),
      FileManagerSection.importTasks => _ImportTasksWorkspace(state: state),
    };
  }
}

class _FileNodeWorkspace extends ConsumerWidget {
  const _FileNodeWorkspace({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final recycle = state.section == FileManagerSection.recycleBin;
    final actionsEnabled = !state.isBusy;
    final narrow = MediaQuery.sizeOf(context).width < 900;

    return Stack(
      children: [
        FileDropUploadSurface(
          enabled:
              state.section == FileManagerSection.allFiles && actionsEnabled,
          onFilesDropped: (files) => _uploadFiles(context, controller, files),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.section == FileManagerSection.allFiles &&
                  state.inlineUploadTasks.isNotEmpty) ...[
                const SizedBox(height: 10),
                _InlineUploadQueueCard(
                  tasks: state.inlineUploadTasks,
                  onOpenQueue:
                      () => unawaited(
                        _runFileAction(
                          context,
                          () => controller.loadSection(
                            FileManagerSection.uploadQueue,
                          ),
                        ),
                      ),
                ),
              ],
              // 样例 FeaturePage 四页（最近/收藏）的计数在页头副题，正文
              // 不再挂工位计数眉标条；目录与回收站等分区保留计数条。
              if (narrow && !state.section.isSampleFeaturePage)
                Builder(
                  builder: (context) {
                    final total = _sectionTotalCount(state);
                    if (total == null) {
                      return const SizedBox.shrink();
                    }
                    return _HostedSectionMetaRow(
                      text: AppLocalizations.of(
                        context,
                      ).filesHostedItemCount(total),
                    );
                  },
                ),
              Expanded(
                child: _FileViewSwitcher(
                  state: state,
                  narrow: narrow,
                  actionsEnabled: actionsEnabled,
                  recycle: recycle,
                ),
              ),
            ],
          ),
        ),
        if (state.hasSelection)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _MobileStickyBatchBar(state: state),
          ),
      ],
    );
  }
}

/// 托管窄屏分区的计数（总数），供眉标行本地化。
int? _sectionTotalCount(FileBrowserState state) {
  return switch (state.section) {
    FileManagerSection.allFiles ||
    FileManagerSection.sharedSpace => state.fileTotalElements,
    FileManagerSection.recent => state.recentMeta.totalElements,
    FileManagerSection.favorites => state.favoritesMeta.totalElements,
    FileManagerSection.recycleBin => state.recycleMeta.totalElements,
    _ => null,
  };
}

/// 视图切换容器：页面切换淡入微移，起点 0.35 opacity 消除黑白闪现。
class _FileViewSwitcher extends ConsumerWidget {
  const _FileViewSwitcher({
    required this.state,
    required this.narrow,
    required this.actionsEnabled,
    required this.recycle,
  });

  final FileBrowserState state;
  final bool narrow;
  final bool actionsEnabled;
  final bool recycle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    // 后台（实时触发）刷新不切换 loading 占位符：内容原地换新，
    // 消除自操作与他端变更带来的“闪烁刷新”。
    final showLoading =
        state.isBusy &&
        !state.backgroundRefresh &&
        state.section == FileManagerSection.allFiles;
    final child =
        showLoading
            ? KeyedSubtree(
              key: const ValueKey('_loading'),
              child: _buildLoadingPlaceholder(context),
            )
            : KeyedSubtree(
              key: ValueKey(
                '${state.spaceType}_${state.parentId}_${state.viewMode.name}_$narrow',
              ),
              child: _buildFileView(context, ref, controller),
            );
    return AnimatedSwitcher(
      duration: MotionToken.resolve(context, MotionToken.pageSwitch),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: Tween(begin: 0.35, end: 1.0).animate(animation),
          alwaysIncludeSemantics: true,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.012),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: _withFilePagination(context, controller, child),
    );
  }

  /// 加载占位符，空间切换时显示。
  Widget _buildLoadingPlaceholder(BuildContext context) {
    final c = context.filesColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: c.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              AppLocalizations.of(context).importUploading,
              style: TextStyle(
                fontSize: AppTypography.bodyMedium,
                color: c.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileView(
    BuildContext context,
    WidgetRef ref,
    FileBrowserController controller,
  ) {
    // 最近使用与我的收藏是样例里的 FeaturePage：正文只有 `.feature-list` 一种行。
    if (state.section.isSampleFeaturePage) {
      return _HostedFeatureFileList(
        state: state,
        actionsEnabled: actionsEnabled,
      );
    }
    final favorites = state.section == FileManagerSection.favorites;
    final actions = _buildFileNodeActions(
      context,
      ref,
      controller,
      recycle: recycle,
      favorites: favorites,
    );
    // 托管平板保留表格能力，手机使用触屏行列表；旧网格只存在于桌面页。
    if (!narrow) {
      return FileTableView(
        files: state.visibleNodes,
        showingRecycleBin: recycle,
        enabled: actionsEnabled,
        actions: actions,
        sortBy: state.sortBy,
        sortAscending: state.sortAscending,
        onSortByChanged: actionsEnabled ? controller.setSortBy : null,
        onToggleSortAscending:
            actionsEnabled ? controller.toggleSortAscending : null,
        selectedFileIds: state.selectedFileIds,
        inspectedFileId: state.inspectedFileId,
        selectionActive: state.hasSelection,
        showingFavorites: favorites,
        favoriteIds: state.favoriteIdSet,
        draftFolderName: state.draftFolderName,
        onDraftFolderSubmit:
            actionsEnabled ? controller.commitFolderCreation : null,
        onDraftFolderCancel: controller.cancelFolderCreation,
        onToggleSelectAll:
            actionsEnabled && state.visibleNodes.isNotEmpty
                ? () {
                  state.selectedFileIds.length >= state.visibleNodes.length
                      ? controller.clearSelection()
                      : controller.selectAll();
                }
                : null,
      );
    }
    return FileList(
      files: state.visibleNodes,
      showingRecycleBin: recycle,
      enabled: actionsEnabled,
      actions: actions,
      selectedFileIds: state.selectedFileIds,
      inspectedFileId: state.inspectedFileId,
      selectionActive: state.hasSelection,
      favoriteIds: state.favoriteIdSet,
      showingFavorites: favorites,
      draftFolderName: state.draftFolderName,
      onDraftFolderSubmit:
          actionsEnabled ? controller.commitFolderCreation : null,
      onDraftFolderCancel: controller.cancelFolderCreation,
    );
  }

  Widget _withFilePagination(
    BuildContext context,
    FileBrowserController controller,
    Widget child,
  ) {
    // 主列表与最近/收藏/回收站各自携带分页元数据。托管态使用追加语义，
    // 滚动近底自动加载下一页，不渲染旧工位分页条。
    final (meta, loadedCount) = switch (state.section) {
      FileManagerSection.allFiles || FileManagerSection.sharedSpace => (
        FilesSubPageMeta(
          page: state.filePage,
          size: state.filePageSize,
          totalElements: state.fileTotalElements,
          totalPages: state.fileTotalPages,
        ),
        state.files.length,
      ),
      FileManagerSection.recent => (state.recentMeta, state.recentFiles.length),
      FileManagerSection.favorites => (
        state.favoritesMeta,
        state.favoriteFiles.length,
      ),
      FileManagerSection.recycleBin => (
        state.recycleMeta,
        state.recycleBin.length,
      ),
      _ => (null, 0),
    };
    if (meta == null) {
      return child;
    }
    final Future<void> Function() loadNextPage = switch (state.section) {
      FileManagerSection.allFiles ||
      FileManagerSection.sharedSpace => () => controller.loadMoreFiles(),
      FileManagerSection.recent => () => controller.loadMoreRecentFiles(),
      FileManagerSection.favorites => () => controller.loadMoreFavoriteFiles(),
      _ => () => controller.loadMoreRecycleBin(),
    };
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0 ||
            notification.metrics.axis != Axis.vertical ||
            notification.metrics.extentAfter >= 420 ||
            loadedCount >= meta.totalElements ||
            meta.page + 1 >= meta.totalPages ||
            state.isBusy) {
          return false;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) {
            return;
          }
          unawaited(_runFileAction(context, loadNextPage));
        });
        return false;
      },
      child: child,
    );
  }
}

/// 带 fade 过渡的 section 包装器：分区切换时主区微淡入。
class _AnimatedSectionBody extends StatelessWidget {
  const _AnimatedSectionBody({required this.state});

  final FileBrowserState state;

  @override
  Widget build(BuildContext context) {
    final child = _FileSectionBody(key: ValueKey(state.section), state: state);
    return AnimatedSwitcher(
      duration: MotionToken.resolve(context, MotionToken.pageSwitch),
      switchInCurve: MotionToken.curve,
      switchOutCurve: MotionToken.curveIn,
      layoutBuilder: excludeExitingSemanticsStack,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          alwaysIncludeSemantics: true,
          child: child,
        );
      },
      child: child,
    );
  }
}

/// 构造表格、列表与 Inspector 共用的节点操作回调集合。
FileNodeActionCallbacks _buildFileNodeActions(
  BuildContext context,
  WidgetRef ref,
  FileBrowserController controller, {
  required bool recycle,
  required bool favorites,
}) {
  final l10n = AppLocalizations.of(context);
  final isShared =
      ref.read(fileBrowserControllerProvider).asData?.value.spaceType ==
      'SHARED';
  final canManageActivity =
      ref.watch(userCapabilitiesProvider).canManageOwnActivity;
  final favoriteIds =
      ref.read(fileBrowserControllerProvider).asData?.value.favoriteIdSet ??
      const <String>{};
  return FileNodeActionCallbacks(
    onOpen:
        (file) => unawaited(
          _runFileAction(context, () => controller.openFolder(file)),
        ),
    onRename:
        (file) => _showNameDialog(
          context: context,
          title: l10n.filesRename,
          actionLabel: l10n.filesSave,
          labelText: l10n.filesFileName,
          initialValue: file.name,
          onSubmit: (name) => controller.renameFile(file, name),
        ),
    onDelete:
        (file) => _confirmAndRun(
          context,
          title: l10n.filesDeleteConfirmTitle(file.name),
          message: l10n.filesDeleteConfirmMessage(file.name),
          confirmLabel: l10n.filesMoveToRecycleBin,
          action: () async {
            await controller.deleteFile(file);
            if (!context.mounted) return;
            final isZh = Localizations.localeOf(context).languageCode == 'zh';
            showOmniFeedback(
              context,
              isZh
                  ? '已将「${file.name}」移入回收站'
                  : 'Moved "${file.name}" to recycle bin',
              severity: OmniFeedbackSeverity.success,
              actionLabel: isZh ? '撤销' : 'Undo',
              onAction: () => unawaited(controller.undoDelete([file.id])),
            );
          },
        ),
    onPurge:
        (file) => _confirmTypedAndRun(
          context,
          title: l10n.filesPurgeConfirmTitle(file.name),
          message: l10n.filesPurgeConfirmMessage(file.name),
          confirmPhrase: file.name,
          confirmLabel: l10n.filesPurge,
          action: () => controller.purgeFile(file),
        ),
    onRestore:
        (file) => unawaited(
          _runFileAction(context, () => controller.restoreFile(file)),
        ),
    onCopy:
        recycle || isShared
            ? null
            : (file) => _showCopyDialog(
              context: context,
              controller: controller,
              file: file,
            ),
    onShowVersions:
        recycle || isShared
            ? null
            : (file) => _showVersionsDialog(
              context: context,
              controller: controller,
              file: file,
            ),
    // 版本恢复与"查看版本"同源：回收站/共享空间不提供版本历史。
    // 恢复会覆盖当前内容，属于破坏性动作，必须先确认。
    onRestoreVersion:
        recycle || isShared
            ? null
            : (file, version) async => unawaited(
              _confirmAndRun(
                context,
                title: l10n.filesVersionRestoreConfirmTitle(version.versionNo),
                message: l10n.filesVersionRestoreConfirmMessage(file.name),
                confirmLabel: l10n.filesVersionRestore,
                action: () => controller.restoreFileVersion(file, version.id),
              ),
            ),
    onMove:
        recycle
            ? null
            : (file) => _showMoveDialog(
              context: context,
              controller: controller,
              file: file,
              shared: isShared,
            ),
    onMoveToSharedSpace:
        recycle || isShared
            ? null
            : (file) => _confirmAndRun(
              context,
              title: l10n.filesMoveToSharedConfirm,
              message: l10n.filesMoveToSharedMessage(file.name),
              confirmLabel: l10n.filesMoveToShared,
              action: () => controller.moveToSharedSpace(file),
            ),
    onMoveToPersonalSpace:
        recycle || !isShared
            ? null
            : (file) => _confirmAndRun(
              context,
              title: l10n.filesMoveToPersonalConfirm,
              message: l10n.filesMoveToPersonalMessage(file.name),
              confirmLabel: l10n.filesMoveToPersonalLabel,
              action: () => controller.moveToPersonalSpace(file),
            ),
    onDownload:
        recycle
            ? null
            : (file) => unawaited(_downloadFile(context, controller, file)),
    onShare:
        recycle ? null : (file) => ShareLinkSheet.show(context, file: file),
    onToggleFavorite:
        recycle || !canManageActivity
            ? null
            : (file) => unawaited(() async {
              // 按实际收藏态切换，而非分区：全部文件里已收藏的行再点
              // 必须走取消收藏，分区判断会让二次点击永远重复收藏。
              final removing = favoriteIds.contains(file.id);
              final ok = await _runFileAction(
                context,
                removing
                    ? () => controller.removeFavorite(file)
                    : () => controller.addFavorite(file),
              );
              if (!ok || !context.mounted) {
                return;
              }
              showOmniFeedback(
                context,
                removing ? l10n.favoriteRemoved : l10n.favoriteAdded,
                severity: OmniFeedbackSeverity.success,
              );
            }()),
    onPreview: recycle ? null : (file) => _openFilePreview(context, file),
    onToggleSelection: controller.toggleSelection,
    onInspect: controller.inspectNode,
  );
}

/// 托管文件预览保持全屏页面，使用根导航器避免被壳层顶栏或平板底部播放条遮挡。
void _openFilePreview(BuildContext context, FileNode file) {
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute(builder: (_) => FilePreviewPage(file: file)));
}
