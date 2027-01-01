part of 'desktop_files_page.dart';

/// 文件页的动作层：取数切片、选中派生、上传/下载/删除/分享。
///
/// 拆成扩展只为让页面文件留在 800 行闸门内——这些方法读写的是同一份
/// State，拆类反而要新建一套转发。
extension _FilesPageActions on _DesktopFilesPageState {
  // ── 数据 ────────────────────────────────────────────────────────────

  List<FileNode> _itemsForSection(
    FileBrowserState? state,
    FileManagerSection section,
    String query,
  ) {
    if (state == null) {
      return const <FileNode>[];
    }
    final pool = switch (section) {
      FileManagerSection.recent => state.recentFiles,
      FileManagerSection.favorites => state.favoriteFiles,
      FileManagerSection.recycleBin => state.recycleBin,
      _ => state.files,
    };
    // 共享空间、最近、收藏、回收站以及「文件夹」分类在内存列表上就地过滤，
    // 确保点击任意分类筛选片都能即时生效。
    final clientSideCategory =
        state.fileCategory == FileBrowserFileCategory.folders ||
        section != FileManagerSection.allFiles ||
        state.spaceType == 'SHARED';
    final scoped =
        !clientSideCategory || state.fileCategory == FileBrowserFileCategory.all
            ? pool
            : pool
                .where((node) => _matchesFileCategory(node, state.fileCategory))
                .toList(growable: false);
    final keyword = query.trim().toLowerCase();
    final filtered =
        keyword.isEmpty
            ? scoped
            : scoped
                .where((node) => node.name.toLowerCase().contains(keyword))
                .toList(growable: false);
    final isServerRecentMode =
        section == FileManagerSection.recent ||
        (state.spaceType == 'SHARED' && state.sharedSort == 'updatedAt,desc');
    if (isServerRecentMode && !_userOverrodeRecentSort) {
      return filtered;
    }
    final sorted = [...filtered];
    sorted.sort((a, b) {
      if (a.isFolder != b.isFolder) {
        return a.isFolder ? -1 : 1;
      }
      final result = switch (state.sortBy) {
        FileBrowserSortBy.name => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
        FileBrowserSortBy.size => a.sizeBytes.compareTo(b.sizeBytes),
        FileBrowserSortBy.updatedAt => (a.updatedAt ?? DateTime(0)).compareTo(
          b.updatedAt ?? DateTime(0),
        ),
      };
      return state.sortAscending ? result : -result;
    });
    return sorted;
  }

  List<FileNode> _selectedNodes(FileBrowserState state) => [
    for (final node in _itemsForSection(state, state.section, ''))
      if (state.selectedFileIds.contains(node.id)) node,
  ];

  FileBrowserState _latestFileState(FileBrowserState fallback) =>
      ref.read(fileBrowserControllerProvider).asData?.value ?? fallback;

  void _purgeSelectedOrNode(
    FileBrowserController controller,
    FileBrowserState fallback,
    FileNode node,
  ) {
    final targets = _selectedNodes(_latestFileState(fallback));
    _showPurgeDialog(context, controller, targets.isEmpty ? [node] : targets);
  }

  FileBrowserSortBy _effectiveSortBy(
    FileBrowserState? state,
    FileManagerSection section,
  ) {
    final isServerRecentMode =
        state != null &&
        (section == FileManagerSection.recent ||
            (state.spaceType == 'SHARED' &&
                state.sharedSort == 'updatedAt,desc'));
    if (isServerRecentMode && !_userOverrodeRecentSort) {
      return FileBrowserSortBy.updatedAt;
    }
    return state?.sortBy ?? FileBrowserSortBy.name;
  }

  bool _effectiveSortAscending(
    FileBrowserState? state,
    FileManagerSection section,
  ) {
    final isServerRecentMode =
        state != null &&
        (section == FileManagerSection.recent ||
            (state.spaceType == 'SHARED' &&
                state.sharedSort == 'updatedAt,desc'));
    if (isServerRecentMode && !_userOverrodeRecentSort) {
      return false;
    }
    return state?.sortAscending ?? true;
  }

  bool _isPagedSection(FileManagerSection section) => switch (section) {
    FileManagerSection.allFiles ||
    FileManagerSection.sharedSpace ||
    FileManagerSection.recent ||
    FileManagerSection.favorites ||
    FileManagerSection.recycleBin ||
    FileManagerSection.sharedWithMe ||
    FileManagerSection.myShares ||
    FileManagerSection.shareManagement ||
    FileManagerSection.uploadQueue => true,
    _ => false,
  };

  int _currentPage(FileBrowserState state, FileManagerSection section) =>
      switch (section) {
        FileManagerSection.allFiles ||
        FileManagerSection.sharedSpace => state.filePage,
        FileManagerSection.recent => state.recentMeta.page,
        FileManagerSection.favorites => state.favoritesMeta.page,
        FileManagerSection.recycleBin => state.recycleMeta.page,
        FileManagerSection.myShares ||
        FileManagerSection.shareManagement => state.sharesMeta.page,
        FileManagerSection.uploadQueue => state.uploadQueueMeta.page,
        _ => state.sharedWithMeMeta.page,
      };

  int _pageSize(FileBrowserState state, FileManagerSection section) =>
      switch (section) {
        FileManagerSection.allFiles ||
        FileManagerSection.sharedSpace => state.filePageSize,
        FileManagerSection.recent => state.recentMeta.size,
        FileManagerSection.favorites => state.favoritesMeta.size,
        FileManagerSection.recycleBin => state.recycleMeta.size,
        FileManagerSection.myShares ||
        FileManagerSection.shareManagement => state.sharesMeta.size,
        FileManagerSection.uploadQueue => state.uploadQueueMeta.size,
        _ => state.sharedWithMeMeta.size,
      };

  int _totalCount(FileBrowserState state, FileManagerSection section) =>
      switch (section) {
        FileManagerSection.allFiles ||
        FileManagerSection.sharedSpace => state.fileTotalElements,
        FileManagerSection.recent => state.recentMeta.totalElements,
        FileManagerSection.favorites => state.favoritesMeta.totalElements,
        FileManagerSection.recycleBin => state.recycleMeta.totalElements,
        FileManagerSection.myShares ||
        FileManagerSection.shareManagement => state.sharesMeta.totalElements,
        FileManagerSection.uploadQueue => state.uploadQueueMeta.totalElements,
        _ => state.sharedWithMeMeta.totalElements,
      };

  List<FileUploadClientTask> _transfers(FileBrowserState state) =>
      state.inlineUploadTasks;

  // ── 动作 ────────────────────────────────────────────────────────────

  void _runNavAction(Future<void> Function() action) {
    unawaited(
      action().catchError((Object error) {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        showDesktopToast(
          context,
          errorReason(error, l10n),
          kind: DesktopToastKind.error,
          icon: DesktopIcons.close,
        );
      }),
    );
  }

  void _applyInitialSection(FileManagerSection current) {
    final oauthStatus = widget.initialOAuthStatus?.trim();
    if (oauthStatus != null &&
        oauthStatus.isNotEmpty &&
        _appliedOAuthStatus != oauthStatus) {
      _appliedOAuthStatus = oauthStatus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final l10n = AppLocalizations.of(context);
        final ok = oauthStatus.toLowerCase() == 'success';
        showDesktopToast(
          context,
          ok ? l10n.filesExternalOAuthSuccess : l10n.filesExternalOAuthFailed,
          kind: ok ? DesktopToastKind.success : DesktopToastKind.error,
          icon: ok ? DesktopIcons.check : DesktopIcons.info,
        );
        final controller = ref.read(fileBrowserControllerProvider.notifier);
        _runNavAction(
          () => controller.loadSection(FileManagerSection.externalStorage),
        );
      });
      return;
    }
    final folderId = widget.initialFolderId;
    if (folderId != null &&
        folderId.isNotEmpty &&
        _appliedFolderId != folderId) {
      _appliedFolderId = folderId;
      _openInitialFolderById(
        mountedCheck: () => mounted,
        ref: ref,
        folderId: folderId,
        folderName: widget.initialFolderName,
      );
      return;
    }
    final target = widget.initialSection;
    if (target == null || _appliedSection == target) {
      return;
    }
    _appliedSection = target;
    if (current == target) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final controller = ref.read(fileBrowserControllerProvider.notifier);
      _runNavAction(
        () =>
            target == FileManagerSection.sharedSpace
                ? controller.switchSpace('SHARED')
                : controller.loadSection(target),
      );
    });
  }

  void _goSection(FileBrowserController controller, FileManagerSection value) {
    _userOverrodeRecentSort = false;
    _search.clear();
    controller.setSearchQuery('');
    ref.read(desktopShellProvider.notifier).clearDetail();
    // 点击左侧「我的文件」始终回到根节点，避免停留在子目录时重复 loadSection 无法返回根目录。
    if (value == FileManagerSection.allFiles) {
      final spaceType =
          ref.read(fileBrowserControllerProvider).asData?.value.spaceType;
      _runNavAction(
        () =>
            spaceType == 'SHARED'
                ? controller.goToSharedSpaceRoot()
                : controller.goToRoot(),
      );
      return;
    }
    _runNavAction(() => controller.loadSection(value));
  }

  /// 原型侧栏的 Personal / Shared space 分段切换使用同一个工作区列表，
  /// 不能只切换一个导航分区，否则树、面包屑和拖放目标仍停留在旧空间。
  void _switchSpace(FileBrowserController controller, String spaceType) {
    _userOverrodeRecentSort = false;
    _search.clear();
    controller.setSearchQuery('');
    ref.read(desktopShellProvider.notifier).clearDetail();
    _runNavAction(() => controller.switchSpace(spaceType));
  }

  void _beginNewFolder(
    FileBrowserController controller,
    FileBrowserState? state,
  ) {
    if (state == null || state.draftFolderName != null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    controller.beginFolderCreation(
      dedupeFolderName(l10n.filesNewFolderDefault, state.files),
    );
  }

  void _openFolder(
    FileBrowserController controller,
    FileNode folder, {
    bool shared = false,
    List<FileNode>? breadcrumbs,
  }) {
    _search.clear();
    controller.setSearchQuery('');
    ref.read(desktopShellProvider.notifier).clearDetail();
    _runNavAction(
      () =>
          shared
              ? controller.openSharedSpaceFolder(
                folder,
                breadcrumbs: breadcrumbs,
              )
              : controller.openFolder(folder, breadcrumbs: breadcrumbs),
    );
  }

  DesktopDetailData _buildFileDetailData(
    AppLocalizations l10n,
    FileNode node, {
    required bool sharedSpace,
    FileBrowserController? controller,
    bool recycle = false,
  }) {
    final isShared = sharedSpace || node.spaceType == SpaceType.shared;
    final FileBrowserController activeController =
        controller ?? ref.read(fileBrowserControllerProvider.notifier);
    final updatedAt = node.updatedAt?.toLocal();
    final modifiedText =
        updatedAt == null
            ? '—'
            : '${updatedAt.year}-${updatedAt.month.toString().padLeft(2, '0')}-${updatedAt.day.toString().padLeft(2, '0')} '
                '${updatedAt.hour.toString().padLeft(2, '0')}:${updatedAt.minute.toString().padLeft(2, '0')}';

    final extraActions = <DesktopDetailAction>[
      ..._copyDetailActions(
        l10n,
        node,
        activeController,
        recycle: recycle,
        isShared: isShared,
      ),
      if (!recycle && !node.isFolder && !isShared)
        DesktopDetailAction(
          label: l10n.filesDownload,
          icon: DesktopIcons.download,
          onPressed: (_, _) => unawaited(_openDownload(activeController, node)),
        ),
      if (!recycle && !node.isFolder && !isShared)
        DesktopDetailAction(
          label: l10n.filesUploadNewVersion,
          icon: DesktopIcons.upload,
          onPressed:
              (_, _) => unawaited(_uploadNewVersion(activeController, node)),
        ),
      if (!recycle && !isShared)
        DesktopDetailAction(
          label:
              node.favorited ? l10n.filesRemoveFavorite : l10n.filesAddFavorite,
          icon: node.favorited ? DesktopIcons.starFilled : DesktopIcons.star,
          onPressed:
              (_, _) => unawaited(_toggleFavorite(activeController, node)),
        ),
      if (!recycle)
        DesktopDetailAction(
          label: l10n.filesRename,
          icon: DesktopIcons.edit,
          onPressed: (ctx, _) => _showRenameDialog(ctx, activeController, node),
        ),
    ];

    return DesktopDetailData(
      id: 'file:${node.id}',
      kind: 'file',
      title: node.name,
      subtitle:
          node.isFolder
              ? l10n.desktopFilesKindFolder
              : formatFileSize(node.sizeBytes),
      isFolder: node.isFolder,
      fallbackIcon: _fileIcon(node),
      badge: isShared ? l10n.desktopFilesSharedBadge : null,
      squareArt: true,
      customPreview: _FileInspectorPreview(node: node),
      factsLabel: l10n.desktopFileSection,
      facts: [
        MapEntry(
          l10n.filesColumnType,
          node.isFolder
              ? l10n.desktopFilesKindFolder
              : (node.mimeType ?? node.nodeType),
        ),
        MapEntry(
          l10n.desktopFilesSize,
          node.isFolder ? '—' : formatFileSize(node.sizeBytes),
        ),
        MapEntry(l10n.desktopFilesModified, modifiedText),
        MapEntry(
          l10n.desktopFilesFullPath,
          node.normalizedPath.isEmpty ? '/' : node.normalizedPath,
        ),
        MapEntry(
          l10n.filesGroupSharing,
          isShared ? l10n.desktopFilesSharedBadge : l10n.desktopFilesPrivate,
        ),
      ],
      primary:
          recycle
              ? DesktopDetailAction(
                label: l10n.filesRestore,
                icon: DesktopIcons.undo,
                onPressed: (ctx, _) {
                  _runNavAction(() async {
                    await activeController.restoreFile(node);
                    if (!ctx.mounted) return;
                    ref.read(desktopShellProvider.notifier).clearDetail();
                    showDesktopToast(
                      ctx,
                      l10n.desktopFilesRestored,
                      icon: DesktopIcons.undo,
                    );
                  });
                },
              )
              : DesktopDetailAction(
                label: l10n.desktopFilesOpen,
                icon: node.isFolder ? DesktopIcons.folder : DesktopIcons.eye,
                onPressed: (ctx, r) {
                  if (node.isFolder) {
                    _search.clear();
                    final ctrl = r.read(fileBrowserControllerProvider.notifier);
                    ctrl.setSearchQuery('');
                    r.read(desktopShellProvider.notifier).clearDetail();
                    _runNavAction(
                      () =>
                          isShared
                              ? ctrl.openSharedSpaceFolder(node)
                              : ctrl.openFolder(node),
                    );
                    return;
                  }
                  desktopPush(ctx, DesktopRoutes.filePreview(node.id));
                },
              ),
      secondary:
          recycle
              ? DesktopDetailAction(
                label: l10n.filesPurge,
                icon: DesktopIcons.trash,
                onPressed:
                    (ctx, _) => _showPurgeDialog(ctx, activeController, [node]),
              )
              : !isShared
              ? DesktopDetailAction(
                label: l10n.filesShare,
                icon: DesktopIcons.share,
                onPressed:
                    (ctx, _) => _showShareDialog(ctx, activeController, node),
              )
              : !node.isFolder
              ? DesktopDetailAction(
                label: l10n.filesDownload,
                icon: DesktopIcons.download,
                onPressed:
                    (_, _) => unawaited(_openDownload(activeController, node)),
              )
              : null,
      extraActions: extraActions,
      extraSection:
          recycle
              ? null
              : _FileInspectorExtraSection(
                key: ValueKey<String>('file-inspector-extra-${node.id}'),
                node: node,
                controller: activeController,
                sharedSpace: isShared,
              ),
    );
  }

  DesktopDetailData _buildMultiSelectionDetailData(
    AppLocalizations l10n,
    List<FileNode> nodes, {
    required FileBrowserState state,
    required FileBrowserController controller,
  }) {
    final recycle = state.section == FileManagerSection.recycleBin;
    final sharedSpace =
        state.spaceType == 'SHARED' ||
        state.section == FileManagerSection.sharedSpace;
    final folderCount = nodes.where((n) => n.isFolder).length;
    final fileCount = nodes.length - folderCount;
    final totalBytes = nodes.fold<int>(
      0,
      (sum, node) => sum + (node.isFolder ? 0 : node.sizeBytes),
    );

    final extraActions = <DesktopDetailAction>[
      if (!recycle)
        DesktopDetailAction(
          label:
              sharedSpace ? l10n.filesMoveToPersonal : l10n.filesMoveToShared,
          icon: DesktopIcons.moveRight,
          onPressed:
              (_, _) => unawaited(
                _moveSelectedToSpace(controller, state, toShared: !sharedSpace),
              ),
        ),
      if (!recycle)
        DesktopDetailAction(
          label: l10n.desktopFilesMoveToRecycle,
          icon: DesktopIcons.trash,
          danger: true,
          onPressed: (_, _) => unawaited(_deleteSelected(controller, state)),
        ),
    ];

    return DesktopDetailData(
      id: 'files-multi:${nodes.map((n) => n.id).join(",")}',
      kind: 'file',
      title: l10n.desktopSelectedItemsCount(nodes.length),
      subtitle: l10n.desktopSelectedTotalSize(formatFileSize(totalBytes)),
      fallbackIcon: DesktopIcons.check,
      badge: '${nodes.length}',
      squareArt: true,
      factsLabel: l10n.desktopSelectionSummary,
      facts: [
        MapEntry(l10n.desktopFilesFilterFolders, '$folderCount'),
        MapEntry(l10n.desktopFilesFilesGroup, '$fileCount'),
        MapEntry(l10n.desktopFilesSize, formatFileSize(totalBytes)),
        MapEntry(
          l10n.filesGroupSharing,
          sharedSpace ? l10n.importToSharedSpace : l10n.importToPersonalSpace,
        ),
      ],
      primary:
          recycle
              ? DesktopDetailAction(
                label: l10n.filesRestore,
                icon: DesktopIcons.undo,
                onPressed: (_, _) => unawaited(_restoreSelected(controller)),
              )
              : fileCount > 0
              ? DesktopDetailAction(
                label: l10n.filesDownload,
                icon: DesktopIcons.download,
                onPressed:
                    (_, _) => unawaited(_downloadSelected(state, controller)),
              )
              : null,
      secondary:
          recycle
              ? DesktopDetailAction(
                label: l10n.desktopFilesDeleteForever,
                icon: DesktopIcons.trash,
                danger: true,
                onPressed: (ctx, _) => _showPurgeDialog(ctx, controller, nodes),
              )
              : DesktopDetailAction(
                label: l10n.filesCancel,
                icon: DesktopIcons.close,
                onPressed: (_, r) {
                  controller.clearSelection();
                  r.read(desktopShellProvider.notifier).clearDetail();
                },
              ),
      extraActions: extraActions,
    );
  }

  void _syncSelectionDetail({FileNode? fallbackNode}) {
    if (!mounted) {
      return;
    }
    final state = ref.read(fileBrowserControllerProvider).asData?.value;
    if (state == null) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final selectedNodes = _selectedNodes(state);
    final shell = ref.read(desktopShellProvider.notifier);
    if (selectedNodes.isEmpty) {
      if (fallbackNode != null &&
          state.selectedFileIds.contains(fallbackNode.id)) {
        final sharedSpace =
            state.spaceType == 'SHARED' ||
            state.section == FileManagerSection.sharedSpace;
        shell.selectDetail(
          _buildFileDetailData(
            l10n,
            fallbackNode,
            sharedSpace: sharedSpace,
            controller: controller,
            recycle: state.section == FileManagerSection.recycleBin,
          ),
        );
        return;
      }
      shell.clearDetail();
      return;
    }
    if (selectedNodes.length == 1) {
      final sharedSpace =
          state.spaceType == 'SHARED' ||
          state.section == FileManagerSection.sharedSpace;
      shell.selectDetail(
        _buildFileDetailData(
          l10n,
          selectedNodes.first,
          sharedSpace: sharedSpace,
          controller: controller,
          recycle: state.section == FileManagerSection.recycleBin,
        ),
      );
      return;
    }
    shell.selectDetail(
      _buildMultiSelectionDetailData(
        l10n,
        selectedNodes,
        state: state,
        controller: controller,
      ),
    );
  }

  void _select(
    FileBrowserController controller,
    FileNode node, {
    List<FileNode>? orderedItems,
  }) {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isShiftPressed &&
        _selectionAnchorId != null &&
        orderedItems != null &&
        orderedItems.isNotEmpty) {
      controller.selectRange(
        orderedItems.map((item) => item.id).toList(growable: false),
        _selectionAnchorId!,
        node.id,
      );
      _syncSelectionDetail(fallbackNode: node);
      return;
    }
    if (keyboard.isControlPressed || keyboard.isMetaPressed) {
      controller.toggleSelection(node.id);
      _selectionAnchorId = node.id;
      _syncSelectionDetail(fallbackNode: node);
      return;
    }
    controller.clearSelection();
    controller.toggleSelection(node.id);
    _selectionAnchorId = node.id;
    _syncSelectionDetail(fallbackNode: node);
  }

  void _toggleSelect(FileBrowserController controller, FileNode node) {
    controller.toggleSelection(node.id);
    _selectionAnchorId = node.id;
    _syncSelectionDetail(fallbackNode: node);
  }

  void _toggleSelectAll(
    FileBrowserController controller,
    List<FileNode> items,
    Set<String> selected,
  ) {
    if (items.isEmpty) {
      return;
    }
    final allSelected = items.every((node) => selected.contains(node.id));
    if (allSelected) {
      controller.clearSelection();
      _selectionAnchorId = null;
      _syncSelectionDetail();
      return;
    }
    controller.selectAll(items.map((node) => node.id));
    _selectionAnchorId = items.first.id;
    _syncSelectionDetail();
  }

  void _activate(
    FileBrowserController controller,
    FileNode node, {
    bool shared = false,
  }) {
    if (node.isFolder) {
      _search.clear();
      controller.setSearchQuery('');
      ref.read(desktopShellProvider.notifier).clearDetail();
      _runNavAction(
        () =>
            shared
                ? controller.openSharedSpaceFolder(node)
                : controller.openFolder(node),
      );
      return;
    }
    desktopPush(context, DesktopRoutes.filePreview(node.id));
  }

  void _sortBy(
    FileBrowserController controller,
    FileBrowserState? state,
    FileBrowserSortBy value,
  ) {
    final isServerRecentMode =
        state != null &&
        (state.section == FileManagerSection.recent ||
            (state.spaceType == 'SHARED' &&
                state.sharedSort == 'updatedAt,desc'));
    if (isServerRecentMode && !_userOverrodeRecentSort) {
      _setUserOverrodeRecentSort(true);
      if (value == FileBrowserSortBy.updatedAt) {
        // 默认是更新时间倒序；再点一次更新时间切为正序。
        if (state.sortBy != FileBrowserSortBy.updatedAt) {
          controller.setSortBy(FileBrowserSortBy.updatedAt);
        }
        if (!state.sortAscending) {
          controller.toggleSortAscending();
        }
        return;
      }
      if (state.sortBy == value) {
        // 例如默认内部是 (name, asc) 但未启用；点「名称」应生效 A→Z 升序而非直接翻转。
        if (!state.sortAscending) {
          controller.toggleSortAscending();
        }
        return;
      }
      controller.setSortBy(value);
      return;
    }
    if (state?.sortBy == value) {
      controller.toggleSortAscending();
      return;
    }
    controller.setSortBy(value);
  }

  Future<void> _downloadSelected(
    FileBrowserState state,
    FileBrowserController controller,
  ) async {
    final nodes = _selectedNodes(
      state,
    ).where((n) => !n.isFolder).toList(growable: false);
    if (nodes.isEmpty) {
      return;
    }
    if (nodes.length == 1) {
      await _openDownload(controller, nodes.first);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final fileIds = nodes.map((node) => node.id).toList(growable: false);
    final zipName = 'omninest-files-${nodes.length}.zip';
    try {
      final LocalFileSaveResult result;
      if (kIsWeb) {
        final bytes = await controller.batchDownloadBytes(fileIds);
        if (!mounted) {
          return;
        }
        result = await saveBytesToLocalFile(bytes: bytes, fileName: zipName);
      } else {
        // 原生平台先选保存路径再流式落盘，避免大批量 ZIP 整包缓冲进 UI isolate 内存。
        final targetPath = await resolveLocalSavePath(suggestedName: zipName);
        if (!mounted || targetPath == null) {
          return;
        }
        await controller.batchDownloadToFile(fileIds, targetPath);
        if (!mounted) {
          return;
        }
        result = await deliverLocalFile(path: targetPath, fileName: zipName);
      }
      if (!mounted || result is LocalFileSaveCancelled) {
        return;
      }
      showDesktopToast(
        context,
        l10n.filesDownloadSaved,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesDownload, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _copyShareLink(
    FileBrowserController controller,
    FileShareLink link,
  ) async {
    final messenger = AppLocalizations.of(context);
    String baseUrl;
    try {
      baseUrl = await ref.read(webShareBaseUrlResolverProvider).resolve();
    } on Object {
      if (!mounted) {
        return;
      }
      showDesktopToast(
        context,
        messenger.desktopFilesShareUnavailable,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.info,
      );
      return;
    }
    if (!mounted) {
      return;
    }
    if (link.shareCode.isEmpty) {
      showDesktopToast(
        context,
        messenger.desktopFilesShareUnavailable,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.info,
      );
      return;
    }
    final copied = await copyTextToClipboard('$baseUrl/#/s/${link.shareCode}');
    if (!mounted) {
      return;
    }
    showDesktopToast(
      context,
      copied ? messenger.desktopFilesLinkCopied : messenger.filesCopyLink,
      icon: DesktopIcons.copy,
      kind: copied ? DesktopToastKind.success : DesktopToastKind.warn,
    );
  }
}

/// 文件页的多选批量动作与上传异常收敛层。
///
/// `FileBrowserController._runAction` 与 `uploadFiles` 均会向调用方 `rethrow`：
/// 桌面端按钮回调经 `unawaited(...)` 触发时必须在页面动作层统一捕获并弹错，
/// 避免未捕获异步异常逃逸到 Zone 且让后续 `lastActionError` 分支不可达。
extension _FilesPageBatchActions on _DesktopFilesPageState {
  void _toastActionFailure(Object error) {
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    showDesktopToast(
      context,
      errorReason(error, l10n),
      kind: DesktopToastKind.warn,
      icon: DesktopIcons.info,
    );
  }

  Future<void> _pickAndUpload(
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    try {
      final files = await FilePick.openMultipleFiles();
      if (files.isNotEmpty) {
        await _upload(files, controller, state);
      }
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _upload(
    List<XFile> files,
    FileBrowserController controller,
    FileBrowserState? state,
  ) async {
    if (state == null) return;
    try {
      final result = await controller.uploadFiles(
        files,
        target: UploadTarget.of(state),
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        l10n.desktopFilesUploadDone(result.completed, result.total),
        kind:
            result.failed > 0
                ? DesktopToastKind.warn
                : DesktopToastKind.success,
        icon: result.failed > 0 ? DesktopIcons.info : DesktopIcons.upload,
      );
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _deleteSelected(
    FileBrowserController controller,
    FileBrowserState state,
  ) async {
    if (state.section == FileManagerSection.recycleBin) {
      return;
    }
    final shared =
        state.spaceType == 'SHARED' ||
        state.section == FileManagerSection.sharedSpace;
    final nodes = _selectedNodes(state);
    if (nodes.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDesktopDialog<bool>(
      context,
      builder:
          (dialogContext) => DesktopDialog(
            eyebrow: l10n.filesFileActions,
            title:
                shared
                    ? l10n.filesRemoveSharedConfirmTitle
                    : l10n.filesDeleteConfirmTitle(nodes.first.name),
            lead: Icon(DesktopIcons.trash, size: 20, color: DesktopPalette.bad),
            content: Text(
              shared
                  ? l10n.filesRemoveSharedConfirmMessage
                  : l10n.filesDeleteConfirmMessage(nodes.first.name),
              style: DesktopType.dense(DesktopSkin.of(context).text2),
            ),
            actions: [
              DesktopButton(
                label: l10n.filesCancel,
                onPressed: () => closeDesktopModal(dialogContext, false),
              ),
              DesktopButton(
                label:
                    shared
                        ? l10n.filesRemoveSharedConfirmAction
                        : l10n.filesMoveToRecycleBin,
                icon: DesktopIcons.trash,
                variant: DesktopButtonVariant.danger,
                onPressed: () => closeDesktopModal(dialogContext, true),
              ),
            ],
          ),
    );
    if (confirmed != true) {
      return;
    }
    // 删除前留一份 id 快照：批量接口会清空选中集，Undo 拿不到原节点。
    var deletedIds = nodes.map((node) => node.id).toList();
    Object? firstError;
    var succeeded = 0;
    if (shared) {
      // 共享空间没有批量删除接口：逐项移出并累计成败，单项失败不中断其余项。
      for (final node in nodes) {
        try {
          await controller.deleteSharedFile(node);
          succeeded++;
        } on Object catch (error) {
          firstError ??= error;
        }
      }
    } else {
      try {
        deletedIds = await controller.batchDeleteFiles();
        succeeded = deletedIds.length;
      } on Object catch (error) {
        firstError = error;
      }
    }
    if (!mounted) {
      return;
    }
    if (firstError != null && succeeded == 0) {
      _toastActionFailure(firstError);
      return;
    }
    if (ref.read(fileBrowserControllerProvider).asData?.value.lastActionError !=
            null &&
        succeeded == 0) {
      return;
    }
    ref.read(desktopShellProvider.notifier).clearDetail();
    if (firstError != null) {
      _toastActionFailure(firstError);
      return;
    }
    showDesktopToast(
      context,
      shared
          ? l10n.desktopFilesRemovedFromSharedSpace
          : l10n.desktopFilesMovedToRecycle,
      icon: DesktopIcons.trash,
      // 移出共享空间不进回收站，没有可还原的对象，别给假 Undo。
      actionLabel: shared ? null : l10n.desktopUndo,
      onAction:
          shared
              ? null
              : () => unawaited(_undoDeleteSafely(controller, deletedIds)),
    );
  }

  Future<void> _undoDeleteSafely(
    FileBrowserController controller,
    List<String> deletedIds,
  ) async {
    try {
      await controller.undoDelete(deletedIds);
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _restoreSelected(FileBrowserController controller) async {
    final messenger = AppLocalizations.of(context);
    try {
      await controller.batchRestoreFiles();
    } on Object catch (error) {
      _toastActionFailure(error);
      return;
    }
    if (!mounted) {
      return;
    }
    if (ref.read(fileBrowserControllerProvider).asData?.value.lastActionError !=
        null) {
      return;
    }
    ref.read(desktopShellProvider.notifier).clearDetail();
    showDesktopToast(
      context,
      messenger.desktopFilesRestored,
      icon: DesktopIcons.undo,
    );
  }

  Future<void> _favoriteSelected(
    FileBrowserState state,
    FileBrowserController controller,
  ) async {
    final nodes = _selectedNodes(state);
    if (nodes.isEmpty) {
      return;
    }
    final allFavorited = nodes.every((node) => node.favorited);
    try {
      if (allFavorited) {
        await controller.batchRemoveFavorites();
      } else {
        await controller.batchAddFavorites();
      }
    } on Object catch (error) {
      _toastActionFailure(error);
    }
  }

  Future<void> _moveSelectedToSpace(
    FileBrowserController controller,
    FileBrowserState state, {
    required bool toShared,
  }) async {
    final nodes = _selectedNodes(state);
    if (nodes.isEmpty) {
      return;
    }
    Object? firstError;
    var succeeded = 0;
    for (final node in nodes) {
      try {
        if (toShared) {
          await controller.moveToSharedSpace(node);
        } else {
          await controller.moveToPersonalSpace(node);
        }
        succeeded++;
      } on Object catch (error) {
        firstError ??= error;
      }
    }
    if (!mounted) {
      return;
    }
    if (firstError != null && succeeded == 0) {
      _toastActionFailure(firstError);
      return;
    }
    if (firstError != null) {
      _toastActionFailure(firstError);
      return;
    }
    final l10n = AppLocalizations.of(context);
    showDesktopToast(
      context,
      toShared
          ? l10n.filesMoveToSharedSuccess
          : l10n.filesMoveToPersonalSuccess,
      icon: DesktopIcons.moveRight,
    );
  }
}

extension _DesktopFileCopyActions on _DesktopFilesPageState {
  List<DesktopDetailAction> _copyDetailActions(
    AppLocalizations l10n,
    FileNode node,
    FileBrowserController controller, {
    required bool recycle,
    required bool isShared,
  }) => [
    if (!recycle)
      DesktopDetailAction(
        label: l10n.filesSaveToMyFiles,
        icon: DesktopIcons.copy,
        onPressed: (_, _) => unawaited(_saveCopyToMyFiles(controller, node)),
      ),
    if (!recycle && !isShared && !node.isFolder)
      DesktopDetailAction(
        label: l10n.filesOpImportMedia,
        icon: DesktopIcons.retry,
        onPressed: (_, _) => unawaited(_reprocessNode(controller, node)),
      ),
  ];

  Future<void> _saveCopyToMyFiles(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await controller.copyFile(node, null, spaceType: 'PERSONAL');
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.filesSavedToMyFiles,
        icon: DesktopIcons.copy,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesSaveToMyFiles, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _reprocessNode(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      await controller.reprocessFile(node);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.desktopMediaImportQueued(1),
        icon: DesktopIcons.retry,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesOpImportMedia, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _openDownload(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final messenger = AppLocalizations.of(context);
    try {
      final url = await controller.downloadUrl(node);
      if (!mounted) return;
      if (kIsWeb) {
        if (openDownloadUrl(url)) {
          showDesktopToast(
            context,
            messenger.filesDownloadOpened,
            icon: DesktopIcons.download,
          );
          return;
        }
        final copied = await copyTextToClipboard(url);
        if (!mounted) return;
        showDesktopToast(
          context,
          copied
              ? messenger.filesDownloadLinkCopied
              : messenger.clipboardCopyFailed,
          kind: copied ? DesktopToastKind.info : DesktopToastKind.error,
          icon: DesktopIcons.copy,
        );
        return;
      }
      final result = await saveDownloadUrlToLocalFile(
        url: url,
        fileName: node.name,
        sizeBytes: node.sizeBytes,
      );
      if (!mounted || result is LocalFileSaveCancelled) return;
      showDesktopToast(
        context,
        messenger.filesDownloadSaved,
        kind: DesktopToastKind.success,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(messenger, messenger.filesDownload, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }
}

Future<void> _saveSharedItemToMyFiles(
  BuildContext context,
  FileBrowserController controller,
  SharedFileItem item,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    await controller.transferShare(item);
    if (!context.mounted) return;
    showDesktopToast(
      context,
      l10n.filesSavedToMyFiles,
      kind: DesktopToastKind.success,
      icon: DesktopIcons.copy,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.filesSaveToMyFiles, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

Future<void> _saveSharedItemsToMyFiles(
  BuildContext context,
  FileBrowserController controller,
  List<SharedFileItem> items,
) async {
  if (items.isEmpty) return;
  final l10n = AppLocalizations.of(context);
  try {
    final result = await controller.transferShares(items);
    if (!context.mounted) return;
    showDesktopToast(
      context,
      result.hasFailures
          ? '${l10n.filesMetricCompleted}: ${result.completed} · ${l10n.filesMetricFailed}: ${result.failed}'
          : l10n.filesSavedToMyFiles,
      kind:
          result.hasFailures ? DesktopToastKind.warn : DesktopToastKind.success,
      icon: DesktopIcons.copy,
    );
  } on Object catch (error) {
    if (!context.mounted) return;
    showDesktopToast(
      context,
      failureToast(l10n, l10n.filesSaveToMyFiles, error),
      kind: DesktopToastKind.error,
      icon: DesktopIcons.info,
    );
  }
}

void _openInitialFolderById({
  required bool Function() mountedCheck,
  required WidgetRef ref,
  required String folderId,
  String? folderName,
}) {
  final trimmed = folderName?.trim();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mountedCheck()) return;
    final controller = ref.read(fileBrowserControllerProvider.notifier);
    final node = FileNode(
      id: folderId,
      parentId: null,
      name: (trimmed == null || trimmed.isEmpty) ? folderId : trimmed,
      isFolder: true,
      nodeType: 'FOLDER',
      normalizedPath: '/$folderId',
      sizeBytes: 0,
      updatedAt: null,
    );
    unawaited(controller.openFolderFromShortcut(node));
  });
}

Future<void> _showRenameDialog(
  BuildContext context,
  FileBrowserController controller,
  FileNode node,
) async {
  final l10n = AppLocalizations.of(context);
  final name = await showDesktopDialog<String>(
    context,
    builder:
        (dialogContext) => _NameDialog(
          eyebrow: l10n.filesRename,
          title: node.name,
          hint: l10n.desktopFilesRenameHint,
          confirmLabel: l10n.desktopFilesSave,
          initial: node.name,
          icon: node.isFolder ? DesktopIcons.folder : DesktopIcons.file,
        ),
  );
  if (name == null || name == node.name) {
    return;
  }
  try {
    await controller.renameFile(node, name);
  } on Object catch (error) {
    if (context.mounted) {
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesRename, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }
}

/// 永久删除确认：先算清"会失去什么"，再让用户按下不可撤销的那颗键。
Future<void> _showPurgeDialog(
  BuildContext context,
  FileBrowserController controller,
  List<FileNode> nodes,
) async {
  if (nodes.isEmpty) {
    return;
  }
  final l10n = AppLocalizations.of(context);
  final skin = DesktopSkin.of(context);
  final totalBytes = nodes.fold<int>(
    0,
    (sum, node) => sum + (node.isFolder ? 0 : node.sizeBytes),
  );
  final confirmed = await showDesktopDialog<bool>(
    context,
    builder:
        (dialogContext) => DesktopDialog(
          width: 460,
          eyebrow: l10n.filesRecycleBin,
          title: l10n.desktopFilesDeleteForever,
          lead: Icon(DesktopIcons.trash, size: 20, color: DesktopPalette.bad),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.desktopFilesRecycleNoticeBody,
                style: DesktopType.dense(skin.text2),
              ),
              const SizedBox(height: 16),
              DesktopKeyValues(
                entries: [
                  MapEntry(l10n.desktopFilesItemsGroup, '${nodes.length}'),
                  MapEntry(l10n.desktopFilesSize, formatFileSize(totalBytes)),
                ],
              ),
            ],
          ),
          actions: [
            DesktopButton(
              label: l10n.filesCancel,
              onPressed: () => closeDesktopModal(dialogContext, false),
            ),
            DesktopButton(
              label: l10n.desktopFilesDeleteForever,
              icon: DesktopIcons.trash,
              variant: DesktopButtonVariant.danger,
              onPressed: () => closeDesktopModal(dialogContext, true),
            ),
          ],
        ),
  );
  if (confirmed != true) {
    return;
  }
  try {
    if (nodes.length == 1) {
      await controller.purgeFile(nodes.first);
    } else {
      await controller.batchPurgeFiles(
        fileIds: nodes.map((node) => node.id).toList(growable: false),
      );
    }
    if (context.mounted) {
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(desktopShellProvider.notifier).clearDetail();
    }
  } on Object catch (error) {
    if (context.mounted) {
      showDesktopToast(
        context,
        failureToast(l10n, l10n.desktopFilesDeleteForever, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }
}

Future<void> _showShareDialog(
  BuildContext context,
  FileBrowserController controller,
  FileNode node,
) async {
  await showDesktopDialog<void>(
    context,
    builder:
        (dialogContext) => _ShareLinkDialog(controller: controller, node: node),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.eyebrow,
    required this.title,
    required this.hint,
    required this.confirmLabel,
    required this.icon,
    this.initial = '',
  });

  final String eyebrow;
  final String title;
  final String hint;
  final String confirmLabel;
  final IconData icon;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  late final ValueNotifier<bool> _valid = ValueNotifier<bool>(
    widget.initial.trim().isNotEmpty,
  );

  @override
  void dispose() {
    _controller.dispose();
    _valid.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      return;
    }
    closeDesktopModal(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return DesktopDialog(
      width: 460,
      eyebrow: widget.eyebrow,
      title: widget.title,
      content: DesktopTextField(
        keyName: 'desktop-files-name-field',
        controller: _controller,
        hint: widget.hint,
        autofocus: true,
        selectAllOnFocus: true,
        height: 40,
        prefixIcon: widget.icon,
        onChanged: (value) => _valid.value = value.trim().isNotEmpty,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        DesktopButton(
          label: AppLocalizations.of(context).filesCancel,
          onPressed: () => closeDesktopModal(context),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _valid,
          builder:
              (context, valid, _) => DesktopButton(
                label: widget.confirmLabel,
                variant: DesktopButtonVariant.primary,
                onPressed: valid ? _submit : null,
              ),
        ),
      ],
    );
  }
}

/// 分享链接创建表单与原型访问策略保持一致，设置由服务端保存并同步。
class _ShareLinkDialog extends ConsumerStatefulWidget {
  const _ShareLinkDialog({required this.controller, required this.node});

  final FileBrowserController controller;
  final FileNode node;

  @override
  ConsumerState<_ShareLinkDialog> createState() => _ShareLinkDialogState();
}

class _ShareLinkDialogState extends ConsumerState<_ShareLinkDialog> {
  final List<FileShareLink> _links = <FileShareLink>[];
  final TextEditingController _password = TextEditingController();
  final TextEditingController _recipientQuery = TextEditingController();
  final List<FileShareRecipient> _recipients = <FileShareRecipient>[];
  List<FileShareRecipient> _recipientSuggestions = const [];
  Timer? _recipientSearchTimer;
  int _recipientSearchGeneration = 0;
  bool _busy = false;
  bool _loadingLinks = true;
  FileShareLink? _editingLink;
  String? _baseUrl;
  _ShareAccessMode _accessMode = _ShareAccessMode.anyone;
  int _expiryDays = 7;
  int _maxAccess = 0;
  bool _allowDownloads = true;
  bool _originalQuality = false;
  bool _includeLocation = false;

  bool get _hasMediaPolicies {
    if (widget.node.isFolder) return false;
    final mimeType = widget.node.mimeType?.toLowerCase() ?? '';
    return mimeType.startsWith('image/') || mimeType.startsWith('video/');
  }

  @override
  void initState() {
    super.initState();
    unawaited(_resolveBaseUrl());
    unawaited(_loadExistingLinks());
  }

  @override
  void dispose() {
    _password.dispose();
    _recipientQuery.dispose();
    _recipientSearchTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadExistingLinks() async {
    try {
      final links = await widget.controller.listShareLinksForResource(
        widget.node,
      );
      if (!mounted) return;
      setState(() {
        _links
          ..clear()
          ..addAll(links);
        _loadingLinks = false;
      });
    } on Object {
      if (mounted) setState(() => _loadingLinks = false);
    }
  }

  void _searchRecipients(String query) {
    _recipientSearchTimer?.cancel();
    final needle = query.trim();
    if (needle.length < 2) {
      setState(() => _recipientSuggestions = const []);
      return;
    }
    final generation = ++_recipientSearchGeneration;
    _recipientSearchTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(() async {
        try {
          final users = await widget.controller.searchShareRecipients(needle);
          if (!mounted || generation != _recipientSearchGeneration) return;
          setState(
            () =>
                _recipientSuggestions = users
                    .where(
                      (user) => !_recipients.any((item) => item.id == user.id),
                    )
                    .toList(growable: false),
          );
        } on Object {
          if (!mounted || generation != _recipientSearchGeneration) return;
          setState(() => _recipientSuggestions = const []);
        }
      }());
    });
  }

  void _addRecipient(FileShareRecipient recipient) {
    if (_recipients.any((item) => item.id == recipient.id)) return;
    setState(() {
      _recipients.add(recipient);
      _recipientSuggestions = const [];
      _recipientQuery.clear();
    });
  }

  Future<void> _resolveBaseUrl() async {
    try {
      final url = await ref.read(webShareBaseUrlResolverProvider).resolve();
      if (mounted) {
        setState(() => _baseUrl = url);
      }
    } on Object {
      // 基址缺失时只是不给复制入口，链接本身仍可创建。
    }
  }

  void _startEditing(FileShareLink link) {
    final daysLeft =
        link.expiresAt == null
            ? 0
            : link.expiresAt!.difference(DateTime.now()).inDays;
    final snappedDays =
        daysLeft <= 0
            ? 0
            : daysLeft <= 2
            ? 1
            : daysLeft <= 14
            ? 7
            : 30;
    setState(() {
      _editingLink = link;
      _accessMode =
          (link.generatedPassword?.isNotEmpty ?? false)
              ? _ShareAccessMode.passcode
              : _ShareAccessMode.anyone;
      _password.clear();
      _expiryDays = snappedDays;
      _maxAccess = link.maxAccessCount ?? 0;
      _allowDownloads = link.allowDownloads;
      _originalQuality = link.originalQuality;
      _includeLocation = link.includeLocation;
    });
  }

  Future<void> _create() async {
    if (_loadingLinks) return;
    setState(() => _busy = true);
    try {
      if (_accessMode == _ShareAccessMode.off) {
        for (final link in List<FileShareLink>.of(_links)) {
          await widget.controller.revokeShare(link);
        }
        if (!mounted) return;
        setState(() {
          _links.clear();
          _editingLink = null;
        });
        showDesktopToast(
          context,
          AppLocalizations.of(context).filesSharingDisabled,
          icon: DesktopIcons.close,
        );
        return;
      }
      final editing = _editingLink;
      if (editing != null) {
        final updated = await widget.controller.updateShareLink(
          shareId: editing.id,
          password:
              _accessMode == _ShareAccessMode.passcode &&
                      _password.text.trim().isNotEmpty
                  ? _password.text.trim()
                  : null,
          clearPassword: _accessMode == _ShareAccessMode.anyone,
          expiresAt:
              _expiryDays <= 0
                  ? null
                  : DateTime.now().add(Duration(days: _expiryDays)),
          clearExpiry: _expiryDays <= 0,
          maxAccessCount: _maxAccess <= 0 ? null : _maxAccess,
          clearMaxAccessCount: _maxAccess <= 0,
          allowDownloads: _allowDownloads,
          originalQuality: _originalQuality,
          includeLocation: _includeLocation,
        );
        if (!mounted) {
          return;
        }
        setState(() {
          final index = _links.indexWhere((item) => item.id == updated.id);
          if (index >= 0) {
            _links[index] = updated;
          }
          _editingLink = null;
          _password.clear();
        });
        showDesktopToast(
          context,
          AppLocalizations.of(context).desktopFilesSave,
          kind: DesktopToastKind.success,
          icon: DesktopIcons.check,
        );
        return;
      }
      final link = await widget.controller.createShareLink(
        widget.node,
        password:
            _accessMode == _ShareAccessMode.passcode &&
                    _password.text.trim().isNotEmpty
                ? _password.text.trim()
                : null,
        generatePassword:
            _accessMode == _ShareAccessMode.passcode &&
            _password.text.trim().isEmpty,
        expiresAt:
            _expiryDays <= 0
                ? null
                : DateTime.now().add(Duration(days: _expiryDays)),
        maxAccessCount: _maxAccess <= 0 ? null : _maxAccess,
        allowDownloads: _allowDownloads,
        originalQuality: _originalQuality,
        includeLocation: _includeLocation,
        recipientUserIds: _recipients.map((user) => user.id).toList(),
      );
      if (!mounted) {
        return;
      }
      setState(() => _links.insert(0, link));
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesCreateShareLink, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _revoke(FileShareLink link) async {
    try {
      await widget.controller.revokeShare(link);
      if (!mounted) {
        return;
      }
      setState(() => _links.removeWhere((item) => item.id == link.id));
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.desktopFilesRevoke, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  Future<void> _copy(FileShareLink link) async {
    if (_baseUrl == null || link.shareCode.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final copied = await copyTextToClipboard('$_baseUrl/#/s/${link.shareCode}');
    if (!mounted) {
      return;
    }
    showDesktopToast(
      context,
      copied ? l10n.desktopFilesLinkCopied : l10n.filesCopyLink,
      icon: DesktopIcons.copy,
      kind: copied ? DesktopToastKind.success : DesktopToastKind.warn,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final skin = DesktopSkin.of(context);
    return DesktopDialog(
      eyebrow: l10n.filesShare,
      title: widget.node.name,
      lead: Icon(DesktopIcons.share, size: 20, color: skin.accent),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _shareOptionRow(l10n.filesShareAccess, [
            DesktopChipButton(
              label: l10n.filesShareOff,
              selected: _accessMode == _ShareAccessMode.off,
              onTap: () => setState(() => _accessMode = _ShareAccessMode.off),
            ),
            DesktopChipButton(
              label: l10n.filesSharePublic,
              selected: _accessMode == _ShareAccessMode.anyone,
              onTap:
                  () => setState(() => _accessMode = _ShareAccessMode.anyone),
            ),
            DesktopChipButton(
              label: l10n.filesShareExtract,
              selected: _accessMode == _ShareAccessMode.passcode,
              onTap:
                  () => setState(() => _accessMode = _ShareAccessMode.passcode),
            ),
          ], skin),
          if (_accessMode != _ShareAccessMode.off) ...[
            if (_accessMode == _ShareAccessMode.passcode) ...[
              const SizedBox(height: 10),
              DesktopTextField(
                keyName: 'desktop-files-share-passcode',
                controller: _password,
                label: l10n.filesSharePasscode,
                hint: l10n.filesSharePasscodeHint,
                maxLength: 128,
              ),
            ],
            const SizedBox(height: 10),
            DesktopTextField(
              keyName: 'desktop-files-share-recipient-search',
              controller: _recipientQuery,
              label: l10n.filesShareRecipients,
              hint: l10n.filesShareRecipientsHint,
              prefixIcon: DesktopIcons.search,
              onChanged: _searchRecipients,
            ),
            if (_recipients.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final recipient in _recipients)
                      InputChip(
                        label: Text(recipient.label),
                        onDeleted:
                            () => setState(() => _recipients.remove(recipient)),
                      ),
                  ],
                ),
              ),
            if (_recipientSuggestions.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: skin.panelSolid,
                  border: Border.all(color: skin.line),
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusSmall,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final recipient in _recipientSuggestions)
                      TextButton(
                        onPressed: () => _addRecipient(recipient),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${recipient.label} · @${recipient.username}',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            _shareOptionRow(l10n.filesShareExpires, [
              for (final days in const [1, 7, 30])
                DesktopChipButton(
                  label: l10n.filesShareExpiryDays(days),
                  selected: _expiryDays == days,
                  onTap: () => setState(() => _expiryDays = days),
                ),
              DesktopChipButton(
                label: l10n.filesSharePermanent,
                selected: _expiryDays == 0,
                onTap: () => setState(() => _expiryDays = 0),
              ),
            ], skin),
            const SizedBox(height: 10),
            _shareOptionRow(l10n.filesShareRemaining, [
              DesktopChipButton(
                label: l10n.filesShareUnlimited,
                selected: _maxAccess == 0,
                onTap: () => setState(() => _maxAccess = 0),
              ),
              for (final limit in const [10, 50, 100])
                DesktopChipButton(
                  label: '$limit',
                  selected: _maxAccess == limit,
                  onTap: () => setState(() => _maxAccess = limit),
                ),
            ], skin),
            const SizedBox(height: 10),
            _sharePolicyRow(
              title: l10n.filesAllowDownloads,
              subtitle: l10n.filesAllowDownloadsSubtitle,
              value: _allowDownloads,
              onChanged: (value) => setState(() => _allowDownloads = value),
              skin: skin,
            ),
            if (_hasMediaPolicies) ...[
              _sharePolicyRow(
                title: l10n.filesOriginalQuality,
                subtitle: l10n.filesOriginalQualitySubtitle,
                value: _originalQuality,
                onChanged: (value) => setState(() => _originalQuality = value),
                skin: skin,
              ),
              _sharePolicyRow(
                title: l10n.filesIncludeLocation,
                subtitle: l10n.filesIncludeLocationSubtitle,
                value: _includeLocation,
                onChanged: (value) => setState(() => _includeLocation = value),
                skin: skin,
              ),
            ],
          ],
          const SizedBox(height: 12),
          if (_links.isEmpty)
            Text(
              l10n.filesSharesEmptyMessage,
              style: DesktopType.caption(skin.text3),
            ),
          for (final link in _links)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: skin.raise,
                  borderRadius: BorderRadius.circular(
                    DesktopMetrics.radiusSmall,
                  ),
                  border: Border.all(color: skin.line),
                ),
                child: Row(
                  children: [
                    Icon(DesktopIcons.link, size: 14, color: skin.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _baseUrl == null
                                ? link.shareCode
                                : '$_baseUrl/#/s/${link.shareCode}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DesktopType.mono(skin.text2),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.desktopFilesShareVisits(link.accessCount),
                            style: DesktopType.nano(skin.text3),
                          ),
                          if (link.generatedPassword?.isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                l10n.filesSharePasswordLabel(
                                  link.generatedPassword!,
                                ),
                                style: DesktopType.nano(skin.accent),
                              ),
                            ),
                        ],
                      ),
                    ),
                    DesktopButton(
                      label: l10n.filesCopyLink,
                      icon: DesktopIcons.copy,
                      variant: DesktopButtonVariant.ghost,
                      onPressed:
                          _baseUrl == null || link.shareCode.isEmpty
                              ? null
                              : () => unawaited(_copy(link)),
                    ),
                    const SizedBox(width: 6),
                    DesktopButton(
                      label: l10n.filesEdit,
                      icon: DesktopIcons.edit,
                      variant:
                          _editingLink?.id == link.id
                              ? DesktopButtonVariant.soft
                              : DesktopButtonVariant.ghost,
                      onPressed: () => _startEditing(link),
                    ),
                    const SizedBox(width: 6),
                    DesktopButton(
                      label: l10n.desktopFilesRevoke,
                      icon: DesktopIcons.close,
                      variant: DesktopButtonVariant.ghost,
                      onPressed: () => unawaited(_revoke(link)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      actions: [
        if (_editingLink != null)
          DesktopButton(
            label: l10n.filesCancel,
            onPressed:
                () => setState(() {
                  _editingLink = null;
                  _password.clear();
                }),
          ),
        DesktopButton(
          label: l10n.filesClose,
          onPressed: () => closeDesktopModal(context),
        ),
        DesktopButton(
          label:
              _accessMode == _ShareAccessMode.off
                  ? l10n.filesShareOff
                  : _editingLink != null
                  ? l10n.desktopFilesSave
                  : l10n.desktopFilesCreateLink,
          icon:
              _accessMode == _ShareAccessMode.off
                  ? DesktopIcons.close
                  : _editingLink != null
                  ? DesktopIcons.check
                  : DesktopIcons.link,
          variant:
              _accessMode == _ShareAccessMode.off
                  ? DesktopButtonVariant.danger
                  : DesktopButtonVariant.primary,
          busy: _busy,
          onPressed: _busy || _loadingLinks ? null : () => unawaited(_create()),
        ),
      ],
    );
  }
}

enum _ShareAccessMode { off, anyone, passcode }

Widget _sharePolicyRow({
  required String title,
  required String subtitle,
  required bool value,
  required ValueChanged<bool> onChanged,
  required DesktopSkin skin,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: DesktopType.caption(skin.text2)),
              const SizedBox(height: 2),
              Text(subtitle, style: DesktopType.nano(skin.text3)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        DesktopToggle(value: value, onChanged: onChanged, label: title),
      ],
    ),
  );
}

Widget _shareOptionRow(String label, List<Widget> options, DesktopSkin skin) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      SizedBox(
        width: 96,
        child: Text(label, style: DesktopType.caption(skin.text3)),
      ),
      Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: options)),
    ],
  );
}

extension _FilesVersionUploadAction on _DesktopFilesPageState {
  Future<void> _uploadNewVersion(
    FileBrowserController controller,
    FileNode node,
  ) async {
    final picked = await FilePick.openSingleFile();
    if (picked == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    try {
      await controller.replaceFileWithNewVersion(node, picked);
      if (!mounted) return;
      showDesktopToast(
        context,
        l10n.filesUploadNewVersionSuccess,
        icon: DesktopIcons.check,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showDesktopToast(
        context,
        failureToast(l10n, l10n.filesUploadNewVersion, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }
}

/// 面包屑单段：全程使用 26px Newsreader 衬线，支持拖放文件直接移动至该祖先目录。
class _BreadcrumbSegment extends StatelessWidget {
  const _BreadcrumbSegment({
    required this.label,
    required this.current,
    this.onTap,
    this.onDropFiles,
  });

  final String label;
  final bool current;
  final VoidCallback? onTap;
  final ValueChanged<List<String>>? onDropFiles;

  @override
  Widget build(BuildContext context) {
    final skin = DesktopSkin.of(context);
    final clickable = onTap != null;
    Widget body({required bool drop}) => DesktopHover(
      enabled: clickable,
      builder:
          (context, hovered) => GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color:
                    drop
                        ? skin.accentWash(0.18)
                        : hovered && clickable
                        ? skin.raise2
                        : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: drop ? skin.accent : Colors.transparent,
                ),
              ),
              child: Text(
                label,
                style: DesktopType.crumbTitle(
                  drop
                      ? skin.accent
                      : current || hovered
                      ? skin.text
                      : skin.text2,
                ),
              ),
            ),
          ),
    );
    if (onDropFiles == null) return body(drop: false);
    return DragTarget<List<String>>(
      onWillAcceptWithDetails: (d) => d.data.isNotEmpty,
      onAcceptWithDetails: (d) => onDropFiles!(d.data),
      builder: (context, c, _) => body(drop: c.isNotEmpty),
    );
  }
}
