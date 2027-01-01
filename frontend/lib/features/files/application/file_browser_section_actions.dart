part of 'file_browser_controller.dart';

/// 分区内容加载、分页续载与共享/存储列表动作。
extension FileBrowserSectionActions on FileBrowserController {
  /// 按页窗拉取分区分页数据；末页条目被删尽导致请求页越界时，回退到
  /// 新的末页重拉，避免分页条停留并展示空页。
  Future<FileNodePage> _fetchSectionPage(
    Future<FileNodePage> Function(int page, int size) fetch, {
    required int page,
    required int size,
  }) async {
    var result = await fetch(page, size);
    if (result.items.isEmpty &&
        result.page > 0 &&
        result.page >= result.totalPages) {
      final lastPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
      result = await fetch(lastPage, size);
    }
    return result;
  }

  Future<void> showFiles() async {
    final current = _currentState;
    // 若先前处于共享空间分区（如从平板/移动子页切换过来），必须显式复位为 PERSONAL
    // 并清空跨空间残留目录与面包屑，避免「我的文件」继续展示共享空间内容。
    if (current != null &&
        current.section == FileManagerSection.sharedSpace &&
        current.spaceType == 'SHARED') {
      _emitState(
        current.copyWith(
          section: FileManagerSection.allFiles,
          spaceType: 'PERSONAL',
          parentId: null,
          breadcrumbs: const [],
          sharedSpaceBreadcrumbs: const [],
          filePage: 0,
        ),
      );
    } else {
      _applySectionOptimistically(FileManagerSection.allFiles);
    }
    await refreshFiles();
  }

  Future<void> _loadSectionInner(FileManagerSection section) async {
    switch (section) {
      case FileManagerSection.allFiles:
        await showFiles();
      case FileManagerSection.recent:
        await showRecentFiles();
      case FileManagerSection.favorites:
        await showFavoriteFiles();
      case FileManagerSection.recycleBin:
        await showRecycleBin();
      case FileManagerSection.sharedWithMe:
        await showSharedWithMe();
      case FileManagerSection.myShares:
        await showMyShares();
      case FileManagerSection.shareManagement:
        await showShareLinks();
      case FileManagerSection.storageStats:
        await showStorageStats();
      case FileManagerSection.uploadQueue:
        await showUploadQueue();
      case FileManagerSection.sharedSpace:
        await showSharedSpace();
      case FileManagerSection.externalStorage:
        await showExternalStorage();
      case FileManagerSection.importTasks:
        await showImportTasks();
    }
  }

  Future<void> showFavoriteFiles({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.favorites);
    _clearSelection();
    _clearInspection();
    await _runAction(FileOperation.loadFavorites, () async {
      final current = _currentState;
      final meta = current?.favoritesMeta ?? const FilesSubPageMeta();
      final result = await _repository.listFavoriteFilesPage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      _emitState(
        _liveOr(current).copyWith(
          favoriteFiles: result.items,
          favoritesMeta: _metaOfNodePage(result),
        ),
      );
    });
  }

  Future<void> showRecycleBin({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.recycleBin);
    _clearSelection();
    _clearInspection();
    await _runAction(FileOperation.loadRecycleBin, () async {
      final current = _currentState;
      final spaceType = current?.spaceType ?? 'PERSONAL';
      final meta = current?.recycleMeta ?? const FilesSubPageMeta();
      final result = await _repository.listRecycleBinPage(
        spaceType: spaceType,
        page: page ?? 0,
        size: size ?? meta.size,
      );
      _emitState(
        _liveOr(current).copyWith(
          recycleBin: result.items,
          recycleMeta: _metaOfNodePage(result),
        ),
      );
    });
  }

  /// 节点型次分区的滚动续载：取当前页的下一页追加到已载入集合尾部，按节点
  /// id 去重；与主列表 [loadMoreFiles] 同语义。页翻转仍由 `show*` 系列供桌面
  /// 分页条跳页，两种语义并存不互相替换。
  Future<void> _loadMoreNodePage({
    required FileOperation operation,
    required FileManagerSection section,
    required FilesSubPageMeta Function(FileBrowserState state) metaOf,
    required List<FileNode> Function(FileBrowserState state) listOf,
    required Future<FileNodePage> Function(int page, int size) fetch,
    required FileBrowserState Function(
      FileBrowserState state,
      List<FileNode> items,
      FilesSubPageMeta meta,
    )
    emit,
  }) async {
    final current = _currentState;
    if (current == null || current.isBusy || current.section != section) {
      return;
    }
    final meta = metaOf(current);
    // 续载守卫同时看已载入条数与页边界：后者能挡住 totalElements 虚高时
    // 越界请求 page = totalPages, totalPages + 1 的空拉取死循环。
    if (listOf(current).length >= meta.totalElements ||
        meta.page + 1 >= meta.totalPages) {
      return;
    }
    await _runAction(operation, () async {
      final result = await fetch(meta.page + 1, meta.size);
      final latest = _currentState;
      if (latest == null ||
          latest.section != section ||
          metaOf(latest).page != meta.page) {
        return;
      }
      final loaded = listOf(latest);
      final seen = loaded.map((node) => node.id).toSet();
      final merged = <FileNode>[
        ...loaded,
        ...result.items.where((node) => seen.add(node.id)),
      ];
      // 空页说明服务端没有更多可见条目：把总数钳到已载入数量，阻断后续空拉取。
      final effectiveMeta =
          result.items.isEmpty
              ? FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: merged.length,
                totalPages: result.page + 1,
              )
              : _metaOfNodePage(result);
      _emitState(emit(latest, merged, effectiveMeta));
    });
  }

  /// 我的收藏滚动续载。
  Future<void> loadMoreFavoriteFiles() => _loadMoreNodePage(
    operation: FileOperation.loadFavorites,
    section: FileManagerSection.favorites,
    metaOf: (state) => state.favoritesMeta,
    listOf: (state) => state.favoriteFiles,
    fetch:
        (page, size) =>
            _repository.listFavoriteFilesPage(page: page, size: size),
    emit:
        (state, items, meta) =>
            state.copyWith(favoriteFiles: items, favoritesMeta: meta),
  );

  /// 回收站滚动续载：沿用当前空间类型，不跨空间续页。
  Future<void> loadMoreRecycleBin() async {
    final spaceType = _currentState?.spaceType ?? 'PERSONAL';
    await _loadMoreNodePage(
      operation: FileOperation.loadRecycleBin,
      section: FileManagerSection.recycleBin,
      metaOf: (state) => state.recycleMeta,
      listOf: (state) => state.recycleBin,
      fetch:
          (page, size) => _repository.listRecycleBinPage(
            spaceType: spaceType,
            page: page,
            size: size,
          ),
      emit:
          (state, items, meta) =>
              state.copyWith(recycleBin: items, recycleMeta: meta),
    );
  }

  Future<void> showSharedSpace() async {
    final navGen = _beginNavigation();
    final before = _currentState;
    if (before != null) {
      _emitState(
        before.copyWith(
          section: FileManagerSection.sharedSpace,
          spaceType: 'SHARED',
          parentId: null,
          breadcrumbs: const [],
          sharedSpaceBreadcrumbs: const [],
          sharedUploadedByMe: false,
          sharedSort: null,
          filePage: 0,
        ),
      );
    } else {
      _applySectionOptimistically(FileManagerSection.sharedSpace);
    }
    _clearSelection();
    _clearInspection();
    await _runAction(FileOperation.loadSharedSpace, () async {
      final current = _currentState;
      final pageSize = current?.filePageSize ?? 10;
      final usage = await _repository.getSharedSpaceUsage();
      if (_isStaleNavigation(navGen)) return;
      final page = await _repository.listSharedSpaceFilesPage(
        parentId: null,
        page: 0,
        size: pageSize,
      );
      if (_isStaleNavigation(navGen)) return;
      _emitState(
        _liveOr(current).copyWith(
          section: FileManagerSection.sharedSpace,
          spaceType: 'SHARED',
          parentId: null,
          breadcrumbs: const [],
          sharedSpaceBreadcrumbs: const [],
          sharedSpaceUsage: usage,
          files: page.items,
          filePage: page.page,
          filePageSize: page.size,
          fileTotalElements: page.totalElements,
          fileTotalPages: page.totalPages,
          searchQuery: '',
        ),
      );
    });
  }

  Future<void> openSharedSpaceFolder(
    FileNode folder, {
    List<FileNode>? breadcrumbs,
  }) async {
    _clearSelection();
    _clearInspection();
    final navGen = _beginNavigation();
    await _runAction(FileOperation.openSharedFolder, () async {
      final current = _currentState;
      final currentBreadcrumbs = current?.sharedSpaceBreadcrumbs ?? [];
      final page = await _repository.listSharedSpaceFilesPage(
        parentId: folder.id,
        page: 0,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navGen)) return;
      _emitState(
        _liveOr(current).copyWith(
          files: page.items,
          parentId: folder.id,
          sharedSpaceBreadcrumbs:
              breadcrumbs ?? [...currentBreadcrumbs, folder],
          sharedUploadedByMe: false,
          sharedSort: null,
          section:
              current?.section == FileManagerSection.sharedSpace
                  ? FileManagerSection.sharedSpace
                  : FileManagerSection.allFiles,
          searchQuery: '',
          filePage: page.page,
          filePageSize: page.size,
          fileTotalElements: page.totalElements,
          fileTotalPages: page.totalPages,
        ),
      );
    });
  }

  /// 返回共享空间根目录并重新取数；根条目本身不是一个可请求的节点。
  Future<void> goToSharedSpaceRoot() async {
    _clearSelection();
    _clearInspection();
    final navGen = _beginNavigation();
    await _runAction(FileOperation.navigateSharedUp, () async {
      final current = _currentState;
      final page = await _repository.listSharedSpaceFilesPage(
        page: 0,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navGen)) return;
      _emitState(
        _liveOr(current).copyWith(
          files: page.items,
          parentId: null,
          sharedSpaceBreadcrumbs: const [],
          sharedUploadedByMe: false,
          sharedSort: null,
          section:
              current?.section == FileManagerSection.sharedSpace
                  ? FileManagerSection.sharedSpace
                  : FileManagerSection.allFiles,
          searchQuery: '',
          filePage: page.page,
          filePageSize: page.size,
          fileTotalElements: page.totalElements,
          fileTotalPages: page.totalPages,
        ),
      );
    });
  }

  Future<void> goToSharedSpaceBreadcrumb(int index) async {
    _clearSelection();
    _clearInspection();
    final current = _currentState;
    final breadcrumbs = current?.sharedSpaceBreadcrumbs ?? [];
    if (index < 0 || index >= breadcrumbs.length) return;
    final target = breadcrumbs[index];
    final navGen = _beginNavigation();
    await _runAction(FileOperation.navigateSharedUp, () async {
      final page = await _repository.listSharedSpaceFilesPage(
        parentId: target.id,
        page: 0,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navGen)) return;
      _emitState(
        _liveOr(current).copyWith(
          files: page.items,
          parentId: target.id,
          sharedSpaceBreadcrumbs: breadcrumbs.take(index + 1).toList(),
          sharedUploadedByMe: false,
          sharedSort: null,
          section:
              current?.section == FileManagerSection.sharedSpace
                  ? FileManagerSection.sharedSpace
                  : FileManagerSection.allFiles,
          searchQuery: '',
          filePage: page.page,
          filePageSize: page.size,
          fileTotalElements: page.totalElements,
          fileTotalPages: page.totalPages,
        ),
      );
    });
  }

  Future<void> moveToSharedSpace(FileNode file) async {
    await _runAction(FileOperation.moveToSharedSpace, () async {
      await _repository.moveToSharedSpace(file.id);
      await refreshFileNodesForCurrentSection();
    });
  }

  Future<void> moveToPersonalSpace(FileNode file) async {
    await _runAction(FileOperation.moveToPersonalSpace, () async {
      await _repository.moveToPersonalSpace(file.id);
      await refreshFileNodesForCurrentSection();
    });
  }

  Future<void> deleteSharedFile(FileNode file) async {
    await _runAction(FileOperation.deleteSharedFile, () async {
      await _repository.deleteSharedFile(file.id);
      // 删除后必须重拉当前目录，否则已删节点会留在共享空间列表直到手动刷新。
      await refreshFileNodesForCurrentSection();
      final current = _currentState;
      final usage = await _repository.getSharedSpaceUsage();
      _emitState(_liveOr(current).copyWith(sharedSpaceUsage: usage));
    });
  }

  Future<void> showMyShares({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.myShares);
    await _runAction(FileOperation.loadMyShares, () async {
      final current = _currentState;
      final meta = current?.sharesMeta ?? const FilesSubPageMeta();
      final result = await _repository.listMySharesPage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      _emitState(
        _liveOr(current).copyWith(
          myShares: result.items,
          sharesMeta: FilesSubPageMeta(
            page: result.page,
            size: result.size,
            totalElements: result.totalElements,
            totalPages: result.totalPages,
          ),
          shareScopeAll: false,
        ),
      );
    });
  }

  /// 合并分享页的“全部链接”作用域：与我的分享同页共存，
  /// 只切数据域不切 section，避免页面跳转闪烁。
  Future<void> showShareLinks({int? page, int? size}) async {
    _applySectionOptimistically(FileManagerSection.myShares);
    await _runAction(FileOperation.loadShareLinks, () async {
      final current = _currentState;
      final meta = current?.sharesMeta ?? const FilesSubPageMeta();
      // 全部链接与我的分享同端点同 service：直接复用分页查询。
      final result = await _repository.listMySharesPage(
        page: page ?? 0,
        size: size ?? meta.size,
      );
      _emitState(
        _liveOr(current).copyWith(
          shareLinks: result.items,
          sharesMeta: FilesSubPageMeta(
            page: result.page,
            size: result.size,
            totalElements: result.totalElements,
            totalPages: result.totalPages,
          ),
          shareScopeAll: true,
        ),
      );
    });
  }

  Future<void> loadMoreMyShares() =>
      _loadMoreSharePage(operation: FileOperation.loadMyShares, all: false);

  Future<void> loadMoreShareLinks() =>
      _loadMoreSharePage(operation: FileOperation.loadShareLinks, all: true);

  Future<void> _loadMoreSharePage({
    required FileOperation operation,
    required bool all,
  }) async {
    final current = _currentState;
    final meta = current?.sharesMeta;
    if (current == null ||
        meta == null ||
        current.isBusy ||
        current.section != FileManagerSection.myShares ||
        current.shareScopeAll != all ||
        (all ? current.shareLinks : current.myShares).length >=
            meta.totalElements ||
        meta.page + 1 >= meta.totalPages) {
      return;
    }
    await _runAction(operation, () async {
      final result = await _repository.listMySharesPage(
        page: meta.page + 1,
        size: meta.size,
      );
      final latest = _currentState;
      if (latest == null ||
          latest.section != FileManagerSection.myShares ||
          latest.shareScopeAll != all ||
          latest.sharesMeta.page != meta.page) {
        return;
      }
      final loaded = all ? latest.shareLinks : latest.myShares;
      final seen = loaded.map((share) => share.id).toSet();
      final merged = <FileShareLink>[
        ...loaded,
        ...result.items.where((share) => seen.add(share.id)),
      ];
      final effectiveMeta =
          result.items.isEmpty
              ? FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: merged.length,
                totalPages: result.page + 1,
              )
              : FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: result.totalElements,
                totalPages: result.totalPages,
              );
      _emitState(
        all
            ? latest.copyWith(shareLinks: merged, sharesMeta: effectiveMeta)
            : latest.copyWith(myShares: merged, sharesMeta: effectiveMeta),
      );
    });
  }

  Future<void> showStorageStats() async {
    final navGen = _beginNavigation();
    _applySectionOptimistically(FileManagerSection.storageStats);
    await _runAction(FileOperation.loadStorageStats, () async {
      final current = _currentState;
      final stats = await _repository.storageStats();
      if (_isStaleNavigation(navGen)) return;
      _emitState(_liveOr(current).copyWith(storageStats: stats));
    });
  }

  Future<void> showExternalStorage() async {
    final navGen = _beginNavigation();
    _applySectionOptimistically(FileManagerSection.externalStorage);
    await _runAction(FileOperation.loadExternalStorage, () async {
      final current = _currentState;
      final externalAccounts = await _repository.listExternalStorages();
      if (_isStaleNavigation(navGen)) return;
      _emitState(_liveOr(current).copyWith(externalAccounts: externalAccounts));
    });
  }

  /// 共享空间快捷视图：最近更新（按 updatedAt,desc）。
  Future<void> showSharedRecent() async {
    _clearSelection();
    _clearInspection();
    final navGen = _beginNavigation();
    await _runAction(FileOperation.loadSharedSpace, () async {
      final current = _currentState;
      final page = await _repository.listSharedSpaceFilesPage(
        sort: 'updatedAt,desc',
        page: 0,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navGen)) return;
      _emitState(
        _liveOr(current).copyWith(
          files: page.items,
          parentId: null,
          sharedSpaceBreadcrumbs: const [],
          spaceType: 'SHARED',
          section: FileManagerSection.allFiles,
          sharedUploadedByMe: false,
          sharedSort: 'updatedAt,desc',
          searchQuery: '',
          filePage: page.page,
          filePageSize: page.size,
          fileTotalElements: page.totalElements,
          fileTotalPages: page.totalPages,
        ),
      );
    });
  }

  /// 共享空间快捷视图：我上传的（uploadedByMe=true）。
  Future<void> showSharedUploadedByMe() async {
    _clearSelection();
    _clearInspection();
    final navGen = _beginNavigation();
    await _runAction(FileOperation.loadSharedSpace, () async {
      final current = _currentState;
      final page = await _repository.listSharedSpaceFilesPage(
        uploadedByMe: true,
        page: 0,
        size: current?.filePageSize ?? 10,
      );
      if (_isStaleNavigation(navGen)) return;
      _emitState(
        _liveOr(current).copyWith(
          files: page.items,
          parentId: null,
          sharedSpaceBreadcrumbs: const [],
          spaceType: 'SHARED',
          section: FileManagerSection.allFiles,
          sharedUploadedByMe: true,
          sharedSort: null,
          searchQuery: '',
          filePage: page.page,
          filePageSize: page.size,
          fileTotalElements: page.totalElements,
          fileTotalPages: page.totalPages,
        ),
      );
    });
  }

  Future<FileNodePage> _listFilePageForSpace({
    required String spaceType,
    required FileBrowserFileCategory category,
    String? parentId,
    int page = 0,
    int size = 10,
  }) {
    if (spaceType == 'SHARED') {
      final current = _currentState;
      return _repository.listSharedSpaceFilesPage(
        parentId: parentId,
        uploadedByMe: current?.sharedUploadedByMe ?? false,
        sort: current?.sharedSort,
        page: page,
        size: size,
      );
    }
    return _repository.listFilesPage(
      parentId: parentId,
      category: category.apiValue,
      page: page,
      size: size,
    );
  }

  /// 桌面端独立跳页：按目标页码与每页条数替换当前页数据并同步分页元数据，
  /// 不影响移动端既有的 `loadMore*` 滚动续载行为。
  Future<void> goToPage(
    FileManagerSection section, {
    required int page,
    int? size,
  }) async {
    final current = _currentState;
    if (current == null || current.isBusy) {
      return;
    }
    final targetPage = page < 0 ? 0 : page;
    _clearSelection();
    final navigation = _beginNavigation();
    switch (section) {
      case FileManagerSection.allFiles:
        final targetSize = size ?? current.filePageSize;
        await _runAction(FileOperation.refresh, () async {
          final result = await _fetchSectionPage(
            (p, s) => _listFilePageForSpace(
              spaceType: current.spaceType,
              parentId: current.parentId,
              category: current.fileCategory,
              page: p,
              size: s,
            ),
            page: targetPage,
            size: targetSize,
          );
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              files: result.items,
              filePage: result.page,
              filePageSize: result.size,
              fileTotalElements: result.totalElements,
              fileTotalPages: result.totalPages,
            ),
          );
        });
      case FileManagerSection.sharedSpace:
        final targetSize = size ?? current.filePageSize;
        await _runAction(FileOperation.loadSharedSpace, () async {
          final result = await _fetchSectionPage(
            (p, s) => _repository.listSharedSpaceFilesPage(
              parentId: current.parentId,
              uploadedByMe: current.sharedUploadedByMe,
              sort: current.sharedSort,
              page: p,
              size: s,
            ),
            page: targetPage,
            size: targetSize,
          );
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              files: result.items,
              filePage: result.page,
              filePageSize: result.size,
              fileTotalElements: result.totalElements,
              fileTotalPages: result.totalPages,
            ),
          );
        });
      case FileManagerSection.recent:
        final targetSize = size ?? current.recentMeta.size;
        await _runAction(FileOperation.loadRecent, () async {
          final result = await _fetchSectionPage(
            (p, s) => _repository.listRecentFilesPage(page: p, size: s),
            page: targetPage,
            size: targetSize,
          );
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              recentFiles: result.items,
              recentMeta: _metaOfNodePage(result),
            ),
          );
        });
      case FileManagerSection.favorites:
        final targetSize = size ?? current.favoritesMeta.size;
        await _runAction(FileOperation.loadFavorites, () async {
          final result = await _fetchSectionPage(
            (p, s) => _repository.listFavoriteFilesPage(page: p, size: s),
            page: targetPage,
            size: targetSize,
          );
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              favoriteFiles: result.items,
              favoritesMeta: _metaOfNodePage(result),
            ),
          );
        });
      case FileManagerSection.recycleBin:
        final targetSize = size ?? current.recycleMeta.size;
        final spaceType = current.spaceType;
        await _runAction(FileOperation.loadRecycleBin, () async {
          final result = await _fetchSectionPage(
            (p, s) => _repository.listRecycleBinPage(
              spaceType: spaceType,
              page: p,
              size: s,
            ),
            page: targetPage,
            size: targetSize,
          );
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              recycleBin: result.items,
              recycleMeta: _metaOfNodePage(result),
            ),
          );
        });
      case FileManagerSection.sharedWithMe:
        final targetSize = size ?? current.sharedWithMeMeta.size;
        await _runAction(FileOperation.loadShared, () async {
          var result = await _repository.listSharedWithMePage(
            page: targetPage,
            size: targetSize,
          );
          if (result.items.isEmpty &&
              result.page > 0 &&
              result.page >= result.totalPages) {
            final lastPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
            result = await _repository.listSharedWithMePage(
              page: lastPage,
              size: targetSize,
            );
          }
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              sharedWithMe: result.items,
              sharedWithMeMeta: FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: result.totalElements,
                totalPages: result.totalPages,
              ),
            ),
          );
        });
      case FileManagerSection.myShares:
      case FileManagerSection.shareManagement:
        final targetSize = size ?? current.sharesMeta.size;
        final isAllScope =
            section == FileManagerSection.shareManagement ||
            current.shareScopeAll;
        await _runAction(
          isAllScope
              ? FileOperation.loadShareLinks
              : FileOperation.loadMyShares,
          () async {
            var result = await _repository.listMySharesPage(
              page: targetPage,
              size: targetSize,
            );
            if (result.items.isEmpty &&
                result.page > 0 &&
                result.page >= result.totalPages) {
              final lastPage =
                  result.totalPages > 0 ? result.totalPages - 1 : 0;
              result = await _repository.listMySharesPage(
                page: lastPage,
                size: targetSize,
              );
            }
            if (_isStaleNavigation(navigation)) {
              return;
            }
            final meta = FilesSubPageMeta(
              page: result.page,
              size: result.size,
              totalElements: result.totalElements,
              totalPages: result.totalPages,
            );
            _emitState(
              _liveOr(current).copyWith(
                myShares: isAllScope ? current.myShares : result.items,
                shareLinks: isAllScope ? result.items : current.shareLinks,
                sharesMeta: meta,
              ),
            );
          },
        );
      case FileManagerSection.uploadQueue:
        final targetSize = size ?? current.uploadQueueMeta.size;
        await _runAction(FileOperation.loadUploadQueue, () async {
          var result = await _repository.listUploadQueuePage(
            page: targetPage,
            size: targetSize,
          );
          if (result.items.isEmpty &&
              result.page > 0 &&
              result.page >= result.totalPages) {
            final lastPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
            result = await _repository.listUploadQueuePage(
              page: lastPage,
              size: targetSize,
            );
          }
          if (_isStaleNavigation(navigation)) {
            return;
          }
          _emitState(
            _liveOr(current).copyWith(
              uploadQueue: result.items,
              uploadQueueMeta: FilesSubPageMeta(
                page: result.page,
                size: result.size,
                totalElements: result.totalElements,
                totalPages: result.totalPages,
              ),
            ),
          );
        });
      default:
        return;
    }
  }
}
