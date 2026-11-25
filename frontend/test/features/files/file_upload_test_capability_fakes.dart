part of 'file_browser_controller_upload_test.dart';

/// 外部存储、导入、复制、重新处理与分享转存的能力 fake 和测试从上传主仓储拆出。
mixin _NewFileCapabilityFakes
    implements
        FileRepository,
        FileReprocessRepository,
        FileShareTransferRepository {
  abstract List<ExternalStorageAccount> externalAccounts;
  abstract List<ExternalFileItem> externalFiles;
  abstract Completer<List<ExternalFileItem>>? externalBrowseCompleter;
  abstract Object? externalBrowseError;

  final copyRequests =
      <({String fileId, String? targetParentId, String? spaceType})>[];
  final reprocessedFileIds = <String>[];
  final createdExternalRequests =
      <({String provider, String displayName, String encryptedCredentials})>[];
  final updatedExternalRequests =
      <({String accountId, String displayName, String encryptedCredentials})>[];
  final oauthRequests = <({String connectorCode, String accountId})>[];
  final externalBrowseRequests =
      <({String accountId, String path, int page, int size})>[];
  final importRequests =
      <
        ({
          String accountId,
          String sourcePath,
          String sourceKind,
          String? targetParentId,
          String? spaceType,
        })
      >[];
  final transferRequests = <({String shareId, String? targetParentId})>[];
  final failingTransferShareIds = <String>{};
  Completer<void>? firstTransferStarted;
  Completer<void>? transferGate;
  int activeTransferCount = 0;
  int maxActiveTransferCount = 0;

  final externalPages = <int, List<ExternalFileItem>>{};
  List<ImportTask> importTasks = const [];

  @override
  Future<ExternalStorageAccount> createExternalStorage({
    required String provider,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    createdExternalRequests.add((
      provider: provider,
      displayName: displayName,
      encryptedCredentials: encryptedCredentials,
    ));
    final account = ExternalStorageAccount(
      id: 'created-storage',
      provider: provider,
      displayName: displayName,
      credentialsConfigured: encryptedCredentials.isNotEmpty,
      status: 'ACTIVE',
    );
    externalAccounts = [...externalAccounts, account];
    return account;
  }

  @override
  Future<String> startExternalOAuth({
    required String connectorCode,
    required String accountId,
  }) async {
    oauthRequests.add((connectorCode: connectorCode, accountId: accountId));
    return 'https://example.com/oauth?account=$accountId';
  }

  @override
  Future<FileNode> copyFile({
    required String fileId,
    String? targetParentId,
    String? spaceType,
  }) async {
    copyRequests.add((
      fileId: fileId,
      targetParentId: targetParentId,
      spaceType: spaceType,
    ));
    return _fileNode('copy-$fileId', fileId);
  }

  @override
  Future<FileNode> reprocessFile(String fileId) async {
    reprocessedFileIds.add(fileId);
    return _fileNode(fileId, fileId);
  }

  @override
  Future<ExternalStorageAccount> updateExternalStorage({
    required String accountId,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    updatedExternalRequests.add((
      accountId: accountId,
      displayName: displayName,
      encryptedCredentials: encryptedCredentials,
    ));
    final updated = ExternalStorageAccount(
      id: accountId,
      provider: 'GDRIVE',
      displayName: displayName,
      credentialsConfigured: encryptedCredentials.isNotEmpty,
      status: 'ACTIVE',
    );
    externalAccounts = [
      for (final account in externalAccounts)
        if (account.id == accountId) updated else account,
    ];
    return updated;
  }

  @override
  Future<({List<ExternalFileItem> items, FilesSubPageMeta meta})>
  browseExternalStoragePage(
    String accountId,
    String path, {
    int page = 0,
    int size = 10,
  }) async {
    externalBrowseRequests.add((
      accountId: accountId,
      path: path,
      page: page,
      size: size,
    ));
    final error = externalBrowseError;
    if (error != null) {
      throw error;
    }
    if (externalPages.isNotEmpty) {
      return (
        items: externalPages[page] ?? const [],
        meta: FilesSubPageMeta(
          page: page,
          size: size,
          totalElements:
              externalPages.values
                  .expand((items) => items)
                  .map((item) => item.path)
                  .toSet()
                  .length,
          totalPages: externalPages.length,
        ),
      );
    }
    final completer = externalBrowseCompleter;
    if (completer != null) {
      return (items: await completer.future, meta: _externalMeta(page, size));
    }
    return (items: externalFiles, meta: _externalMeta(page, size));
  }

  FilesSubPageMeta _externalMeta(int page, int size) => FilesSubPageMeta(
    page: page,
    size: size,
    totalElements: externalFiles.length,
    totalPages: externalFiles.isEmpty ? 0 : 1,
  );

  @override
  Future<ImportTask> createImportTask(
    String accountId, {
    required String sourcePath,
    required String sourceKind,
    String? targetParentId,
    String? spaceType,
    String? asVersionOfFileId,
  }) async {
    importRequests.add((
      accountId: accountId,
      sourcePath: sourcePath,
      sourceKind: sourceKind,
      targetParentId: targetParentId,
      spaceType: spaceType,
    ));
    final task = ImportTask(
      id: 'import-${importRequests.length}',
      externalAccountId: accountId,
      sourcePath: sourcePath,
      sourceKind: sourceKind,
      status: 'QUEUED',
      fileName: sourcePath.split('/').last,
    );
    importTasks = [task, ...importTasks];
    return task;
  }

  @override
  Future<List<ImportTask>> listImportTasks() async => importTasks;

  @override
  Future<FilesSubPage<ImportTask>> listImportTasksPage({
    int page = 0,
    int size = 10,
  }) async => FilesSubPage(
    items: importTasks,
    page: page,
    size: size,
    totalElements: importTasks.length,
    totalPages: importTasks.isEmpty ? 0 : 1,
  );

  @override
  Future<ShareTransferResult> transferShare({
    required String shareId,
    String? targetParentId,
  }) async {
    transferRequests.add((shareId: shareId, targetParentId: targetParentId));
    activeTransferCount++;
    if (activeTransferCount > maxActiveTransferCount) {
      maxActiveTransferCount = activeTransferCount;
    }
    try {
      if (transferRequests.length == 1) {
        firstTransferStarted?.complete();
        await transferGate?.future;
      }
      await Future<void>.delayed(Duration.zero);
      if (failingTransferShareIds.contains(shareId)) {
        throw const AppException(code: '409', message: '同名文件已存在');
      }
      return ShareTransferResult(
        targetNodeId: 'copy-$shareId',
        name: '$shareId.bin',
        nodeType: 'FILE',
        sizeBytes: 4,
      );
    } finally {
      activeTransferCount--;
    }
  }
}

void _registerNewFileCapabilityTests() {
  test('外部存储新建、保存与重复 OAuth 授权都走 controller 仓储契约', () async {
    final repository = _FakeFileRepository();
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);

    final created = await controller.createExternalStorage(
      provider: 'GDRIVE',
      displayName: '家庭云盘',
      encryptedCredentials: '{}',
    );
    await controller.updateExternalStorage(
      accountId: created.id,
      displayName: '重授权后的云盘',
      encryptedCredentials: '{}',
    );
    final firstUrl = await controller.startExternalOAuth(
      connectorCode: 'GDRIVE',
      accountId: created.id,
    );
    final secondUrl = await controller.startExternalOAuth(
      connectorCode: 'GDRIVE',
      accountId: created.id,
    );

    expect(repository.createdExternalRequests.single.provider, 'GDRIVE');
    expect(repository.updatedExternalRequests.single.accountId, created.id);
    expect(repository.updatedExternalRequests.single.displayName, '重授权后的云盘');
    expect(repository.oauthRequests, hasLength(2));
    expect(
      repository.oauthRequests.every(
        (request) => request.accountId == created.id,
      ),
      isTrue,
    );
    expect(firstUrl, contains(created.id));
    expect(secondUrl, contains(created.id));
    final state = container.read(fileBrowserControllerProvider).value!;
    expect(state.section, FileManagerSection.externalStorage);
    expect(state.externalAccounts.single.displayName, '重授权后的云盘');
  });

  test('外部存储分页浏览保留路径并按路径去重续载', () async {
    final repository =
        _FakeFileRepository()
          ..externalPages[0] = [
            const ExternalFileItem(
              name: 'a.jpg',
              path: '/media/a.jpg',
              isDir: false,
            ),
          ]
          ..externalPages[1] = [
            const ExternalFileItem(
              name: 'a.jpg',
              path: '/media/a.jpg',
              isDir: false,
            ),
            const ExternalFileItem(
              name: 'b.jpg',
              path: '/media/b.jpg',
              isDir: false,
            ),
            const ExternalFileItem(
              name: 'c.jpg',
              path: '/media/c.jpg',
              isDir: false,
            ),
          ];
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);
    await controller.showExternalStorage();

    await controller.browseExternalStorage(
      'storage-1',
      path: '/media',
      size: 1,
    );
    await controller.loadMoreExternalBrowse();

    expect(repository.externalBrowseRequests, [
      (accountId: 'storage-1', path: '/media', page: 0, size: 1),
      (accountId: 'storage-1', path: '/media', page: 1, size: 1),
    ]);
    final state = container.read(fileBrowserControllerProvider).value!;
    expect(state.externalFiles.map((item) => item.name), [
      'a.jpg',
      'b.jpg',
      'c.jpg',
    ]);
    expect(state.externalBrowsePath, '/media');
    expect(state.externalMeta.page, 1);
    expect(state.externalMeta.totalElements, 3);
    expect(state.isExternalBrowseLoading, isFalse);
  });

  test('外部导入固定个人空间并禁止跨空间复用当前目录', () async {
    final repository = _FakeFileRepository();
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);
    await controller.openFolder(_folderNode('personal-folder', '个人目录'));

    await controller.createImportTask(
      'storage-1',
      '/media/a.jpg',
      sourceKind: 'FILE',
    );

    expect(repository.importRequests.single.targetParentId, 'personal-folder');
    expect(repository.importRequests.single.spaceType, 'PERSONAL');
    await controller.switchSpace('SHARED');
    await controller.openSharedSpaceFolder(
      _folderNode('shared-folder', '共享目录'),
    );
    await controller.createImportTask(
      'storage-1',
      '/media/b.jpg',
      sourceKind: 'FILE',
      spaceType: 'PERSONAL',
    );

    expect(repository.importRequests.last.targetParentId, isNull);
    expect(repository.importRequests.last.spaceType, 'PERSONAL');
    final state = container.read(fileBrowserControllerProvider).value!;
    expect(state.section, FileManagerSection.importTasks);
    expect(state.importTasks.map((task) => task.id), ['import-2', 'import-1']);
  });

  test('普通复制与批量个人副本都显式传递 PERSONAL', () async {
    final repository = _FakeFileRepository();
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);

    await controller.copyFile(
      _fileNode('source-1', 'a.bin'),
      'target-folder',
      spaceType: 'PERSONAL',
    );
    final result = await controller.copyFilesToPersonal([
      _fileNode('source-2', 'b.bin'),
      _fileNode('source-3', 'c.bin'),
    ]);

    expect(repository.copyRequests, [
      (
        fileId: 'source-1',
        targetParentId: 'target-folder',
        spaceType: 'PERSONAL',
      ),
      (fileId: 'source-2', targetParentId: null, spaceType: 'PERSONAL'),
      (fileId: 'source-3', targetParentId: null, spaceType: 'PERSONAL'),
    ]);
    expect(result.completed, 2);
    expect(result.failed, 0);
  });

  test('重新处理只提交原文件 ID 并刷新当前分区', () async {
    final repository = _FakeFileRepository();
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);

    await controller.reprocessFile(_fileNode('movie-1', 'movie.mkv'));

    expect(repository.reprocessedFileIds, ['movie-1']);
    expect(repository.copyRequests, isEmpty);
    expect(
      container.read(fileBrowserControllerProvider).value!.isBusy,
      isFalse,
    );
  });

  test('定向分享批量转存串行执行且部分失败不阻断后续项', () async {
    final started = Completer<void>();
    final gate = Completer<void>();
    final repository =
        _FakeFileRepository()
          ..firstTransferStarted = started
          ..transferGate = gate
          ..failingTransferShareIds.add('share-2');
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);

    final future = controller.transferShares([
      _sharedItem('share-1'),
      _sharedItem('share-2'),
      _sharedItem('share-3'),
    ], targetParentId: 'target-folder');
    await started.future;
    expect(repository.transferRequests.map((request) => request.shareId), [
      'share-1',
    ]);
    gate.complete();
    final result = await future;

    expect(result.completed, 2);
    expect(result.failed, 1);
    expect(repository.maxActiveTransferCount, 1);
    expect(repository.transferRequests.map((request) => request.shareId), [
      'share-1',
      'share-2',
      'share-3',
    ]);
    expect(
      repository.transferRequests.every(
        (request) => request.targetParentId == 'target-folder',
      ),
      isTrue,
    );
    expect(
      container.read(fileBrowserControllerProvider).value!.lastActionError,
      isNotNull,
    );
  });

  test('过期或缺少分享标识的转存请求在仓储调用前被拒绝', () async {
    final repository = _FakeFileRepository();
    final container = ProviderContainer.test(
      overrides: [fileRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(fileBrowserControllerProvider.notifier);
    await container.read(fileBrowserControllerProvider.future);
    final expired = _sharedItem('expired', expiresAt: DateTime(2020));

    await expectLater(
      controller.transferShare(expired),
      throwsA(
        isA<AppException>().having(
          (error) => error.code,
          'code',
          AppErrorCodes.forbidden,
        ),
      ),
    );
    final result = await controller.transferShares([
      expired,
      _sharedItem(''),
      _sharedItem('valid'),
    ]);

    expect(result.completed, 1);
    expect(result.failed, 2);
    expect(repository.transferRequests.map((request) => request.shareId), [
      'valid',
    ]);
  });
}

SharedFileItem _sharedItem(String shareId, {DateTime? expiresAt}) {
  return SharedFileItem(
    shareId: shareId,
    file: _fileNode('file-$shareId', '$shareId.bin'),
    ownerUserId: 'owner-1',
    sharedAt: DateTime(2026, 1, 1),
    expiresAt: expiresAt,
  );
}
