import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/pages/desktop_files_page.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';

import '../../app/desktop/desktop_test_harness.dart';

/// 桌面子页工作区冒烟：旧 FileBrowserPage 非托管分支已退场，统一直测
/// DesktopFilesPage 的真实分区载体。
void main() {
  late ProviderContainer container;

  Future<void> pumpSection(
    WidgetTester tester,
    FileManagerSection section,
    Size surface,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = surface;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    container = ProviderContainer(
      overrides: [
        ...desktopSeedOverrides(),
        fileBrowserControllerProvider.overrideWith(
          () => _SeededController(_seededState(section)),
        ),
        realtimeCoordinatorProvider.overrideWith((ref) => null),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: wrapDesktop(
          DesktopShellScope(
            hosted: false,
            child: DesktopFilesPage(initialSection: section),
          ),
          viewport: surface,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
  }

  for (final entry in const <(FileManagerSection, String, Size)>[
    (FileManagerSection.sharedWithMe, 'shared-note.txt', Size(1440, 900)),
    (FileManagerSection.myShares, 'AB12CD34', Size(1440, 900)),
    (FileManagerSection.shareManagement, 'AB12CD34', Size(1440, 900)),
    (FileManagerSection.uploadQueue, 'local-upload.bin', Size(1440, 900)),
    (FileManagerSection.importTasks, 'external-album.zip', Size(1440, 900)),
    (FileManagerSection.recent, 'recent-note.txt', Size(1440, 900)),
    (FileManagerSection.favorites, 'fav-photo.jpg', Size(1440, 900)),
    (FileManagerSection.recycleBin, 'trashed.zip', Size(1440, 900)),
    (FileManagerSection.myShares, 'AB12CD34', Size(1100, 900)),
    (FileManagerSection.importTasks, 'external-album.zip', Size(1100, 900)),
    (FileManagerSection.uploadQueue, 'local-upload.bin', Size(1100, 900)),
  ]) {
    final (section, rowDatum, surface) = entry;
    testWidgets('$section @ ${surface.width}px 渲染无异常', (tester) async {
      await pumpSection(tester, section, surface);

      expect(tester.takeException(), isNull, reason: '$section 不得抛布局断言');
      final l10n = AppLocalizations.of(
        tester.element(find.byType(DesktopFilesPage)),
      );
      final title = switch (section) {
        FileManagerSection.sharedWithMe => l10n.filesSharedWithMe,
        FileManagerSection.myShares => l10n.desktopFilesSharedByMe,
        FileManagerSection.shareManagement => l10n.filesShareManagement,
        FileManagerSection.uploadQueue => l10n.filesUploadQueue,
        FileManagerSection.importTasks => l10n.filesImportTasks,
        FileManagerSection.recent => l10n.filesRecent,
        FileManagerSection.favorites => l10n.filesFavorites,
        FileManagerSection.recycleBin => l10n.filesRecycleBin,
        _ => throw StateError('unexpected section'),
      };
      expect(find.text(title), findsAtLeastNWidgets(1));
      expect(find.text(rowDatum), findsAtLeastNWidgets(1));
    });
  }

  testWidgets('共享给我桌面行展示可读上传者与文件操作', (tester) async {
    await pumpSection(
      tester,
      FileManagerSection.sharedWithMe,
      const Size(1440, 900),
    );
    expect(find.textContaining('ataraxy'), findsOneWidget);
    expect(find.text('admin'), findsNothing);
    expect(find.byTooltip('Download'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('上传队列桌面行展示真实进度且宽屏不溢出', (tester) async {
    await pumpSection(
      tester,
      FileManagerSection.uploadQueue,
      const Size(1600, 900),
    );
    expect(find.text('local-upload.bin'), findsOneWidget);
    expect(find.byType(DesktopProgress), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('超宽视口下导入任务桌面行保持有界', (tester) async {
    await pumpSection(
      tester,
      FileManagerSection.importTasks,
      const Size(2560, 1200),
    );
    expect(find.text('external-album.zip'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

FileBrowserState _seededState(FileManagerSection section) {
  return FileBrowserState(
    section: section,
    files: const <FileNode>[],
    recycleBin: const [
      FileNode(
        id: 'file-trashed',
        parentId: null,
        name: 'trashed.zip',
        isFolder: false,
        nodeType: 'FILE',
        normalizedPath: '/trashed.zip',
        sizeBytes: 512,
        updatedAt: null,
      ),
    ],
    recentFiles: const [
      FileNode(
        id: 'file-recent',
        parentId: null,
        name: 'recent-note.txt',
        isFolder: false,
        nodeType: 'FILE',
        normalizedPath: '/docs/recent-note.txt',
        sizeBytes: 256,
        updatedAt: null,
      ),
    ],
    favoriteFiles: const [
      FileNode(
        id: 'file-fav',
        parentId: null,
        name: 'fav-photo.jpg',
        isFolder: false,
        nodeType: 'FILE',
        normalizedPath: '/pics/fav-photo.jpg',
        sizeBytes: 5120,
        mimeType: 'image/jpeg',
        updatedAt: null,
      ),
    ],
    sharedWithMe: [
      SharedFileItem(
        shareId: 'share-1',
        ownerUserId: 'ataraxy',
        sharedAt: null,
        expiresAt: DateTime(2026, 12, 31, 8, 30),
        file: FileNode(
          id: 'file-shared',
          parentId: null,
          name: 'shared-note.txt',
          isFolder: false,
          nodeType: 'FILE',
          normalizedPath: '/shared-note.txt',
          sizeBytes: 2048,
          updatedAt: null,
          uploaderName: 'ataraxy',
        ),
      ),
    ],
    myShares: [_seedShare()],
    shareLinks: [_seedShare()],
    uploadQueue: const [
      FileUploadQueueItem(
        id: 'uq-1',
        uploadId: 'upload-1',
        fileName: 'queue-upload.zip',
        sizeBytes: 4096,
        partSizeBytes: 1024,
        totalParts: 4,
        uploadedParts: 2,
        status: 'UPLOADING',
      ),
    ],
    localUploadTasks: const [
      FileUploadClientTask(
        id: 'local-1',
        fileName: 'local-upload.bin',
        sizeBytes: 8192,
        uploadedBytes: 4096,
        status: 'RUNNING',
      ),
    ],
    externalAccounts: const [
      ExternalStorageAccount(
        id: 'ext-1',
        provider: 'webdav',
        displayName: 'NAS',
        status: 'CONNECTED',
      ),
    ],
    importTasks: const [
      ImportTask(
        id: 'imp-1',
        externalAccountId: 'ext-1',
        sourcePath: '/media/external-album.zip',
        fileName: 'external-album.zip',
        status: 'RUNNING',
        totalBytes: 1000,
        transferredBytes: 500,
      ),
    ],
  );
}

FileShareLink _seedShare() {
  return const FileShareLink(
    id: 'share-seed',
    resourceType: 'FILE',
    resourceId: 'file-1',
    resourceName: 'share-target.mkv',
    shareCode: 'AB12CD34',
    status: 'ACTIVE',
    accessCount: 0,
    createdAt: null,
  );
}

class _SeededController extends FileBrowserController {
  _SeededController(this.initialState);

  final FileBrowserState initialState;

  @override
  Future<FileBrowserState> build() async => initialState;

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {}

  @override
  Future<void> refreshForRealtime() async {}
}
