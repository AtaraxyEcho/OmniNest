import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/pages/desktop_files_page.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/widgets/hosted_touch_canvas.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_repository.dart';
import 'package:omninest/features/files/presentation/pages/file_browser_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

import '../../app/desktop/desktop_test_harness.dart';

/// 主列表分页：桌面独立跳页，托管端滚动近底追加。
void main() {
  testWidgets('桌面主列表渲染 DesktopPager 并跳转目标页', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _PagingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          fileRepositoryProvider.overrideWithValue(repository),
          fileBrowserControllerProvider.overrideWith(
            () => _PagedMainListController(100),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: false,
            child: DesktopFilesPage(
              initialSection: FileManagerSection.allFiles,
            ),
          ),
          viewport: const Size(1440, 900),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(DesktopPager), findsOneWidget);
    expect(find.text('Showing 1–100 of 3,000'), findsOneWidget);
    final pager = tester.widget<DesktopPager>(find.byType(DesktopPager));
    expect(pager.pageSize, 100);
    expect(pager.totalItems, 3000);

    final pagerRect = tester.getRect(find.byType(DesktopPager));
    final table = find.ancestor(
      of: find.text('f0.txt'),
      matching: find.byType(CustomScrollView),
    );
    final tableRect = tester.getRect(table.first);
    expect(pagerRect.left, greaterThanOrEqualTo(tableRect.left - 1));
    expect(pagerRect.right, lessThanOrEqualTo(tableRect.right + 1));

    tester.widget<DesktopPager>(find.byType(DesktopPager)).onPageChanged(2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
    expect(repository.visitedPages, [2], reason: '跳到第 3 页回调 0 基页码 2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面语义开启下连续翻页不产生语义树异常', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semanticsHandle = tester.ensureSemantics();
    final repository = _PagingRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          fileRepositoryProvider.overrideWithValue(repository),
          fileBrowserControllerProvider.overrideWith(
            () => _PagedMainListController(100),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: false,
            child: DesktopFilesPage(
              initialSection: FileManagerSection.allFiles,
            ),
          ),
          viewport: const Size(1440, 900),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(repository.visitedPages, [1, 2]);
    semanticsHandle.dispose();
    expect(tester.takeException(), isNull, reason: '语义更新不得抛框架异常');
  });

  testWidgets('桌面单页目录常驻分页条且每页条数不含旧档位', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _PagingRepository(totalElements: 8, pageSize: 10);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          fileRepositoryProvider.overrideWithValue(repository),
          fileBrowserControllerProvider.overrideWith(
            () => _SinglePageMainListController(repository.pageSize),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: false,
            child: DesktopFilesPage(
              initialSection: FileManagerSection.allFiles,
            ),
          ),
          viewport: const Size(1440, 900),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(DesktopPager), findsOneWidget);
    expect(find.text('Showing 1–8 of 8'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await tester.tap(find.text('10'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('20'), findsOneWidget);
    expect(find.text('200'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('托管平板宽度下内容画布贴屏幕左缘，不随画布居中', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer.test(
      overrides: [
        fileBrowserControllerProvider.overrideWith(
          () => _PagedMainListController(100),
        ),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder:
              (context, state) => const FileBrowserPage(
                initialSection: FileManagerSection.allFiles,
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MobileShellScope(
        hosted: true,
        child: UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            theme: OmniNestTheme.light(),
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('加载更多'), findsNothing);
    expect(find.byType(HostedTouchCanvas), findsOneWidget);
    final canvasLeft = tester.getTopLeft(find.byType(HostedTouchCanvas)).dx;
    expect(canvasLeft, 0, reason: '托管宽画布须左对齐封顶，不居中');
    expect(tester.takeException(), isNull);
  });

  testWidgets('托管最近分区滚动近底自动翻页', (tester) async {
    final visitedPages = <int>[];
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer.test(
      overrides: [
        fileBrowserControllerProvider.overrideWith(
          () => _RecentSectionController(visitedPages),
        ),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder:
              (context, state) => const FileBrowserPage(
                initialSection: FileManagerSection.recent,
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: OmniNestTheme.light(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          builder:
              (context, child) => MobileShellScope(hosted: true, child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('最近使用'), findsNWidgets(2));
    expect(find.text('加载更多'), findsNothing);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(visitedPages, contains(1), reason: '滚动近底 = 自动追加第 2 页');
    expect(tester.takeException(), isNull);
  });
}

class _PagingRepository implements FileRepository {
  _PagingRepository({this.totalElements = 3000, this.pageSize = 100});

  final int totalElements;
  final int pageSize;
  final visitedPages = <int>[];

  @override
  Future<FileNodePage> listFilesPage({
    String? parentId,
    String? category,
    bool onlyFolders = false,
    int page = 0,
    int size = 10,
  }) async {
    visitedPages.add(page);
    final effectiveSize = size == 10 && pageSize == 100 ? pageSize : size;
    return FileNodePage(
      items: [for (var i = 0; i < effectiveSize; i++) _file('f$i')],
      page: page,
      size: effectiveSize,
      totalElements: totalElements,
      totalPages: (totalElements / effectiveSize).ceil(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PagedMainListController extends FileBrowserController {
  _PagedMainListController(this.count);

  final int count;

  @override
  Future<FileBrowserState> build() async {
    return FileBrowserState(
      section: FileManagerSection.allFiles,
      files: [for (var i = 0; i < count; i++) _file('f$i')],
      recycleBin: const [],
      filePage: 0,
      filePageSize: 100,
      fileTotalElements: 3000,
      fileTotalPages: 3,
    );
  }

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {}

  @override
  Future<void> refreshForRealtime() async {}
}

class _SinglePageMainListController extends FileBrowserController {
  _SinglePageMainListController(this.pageSize);

  final int pageSize;

  @override
  Future<FileBrowserState> build() async {
    return FileBrowserState(
      section: FileManagerSection.allFiles,
      files: [for (var i = 0; i < 8; i++) _file('f$i')],
      recycleBin: const [],
      filePage: 0,
      filePageSize: pageSize,
      fileTotalElements: 8,
      fileTotalPages: 1,
    );
  }

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {}

  @override
  Future<void> refreshForRealtime() async {}
}

class _RecentSectionController extends FileBrowserController {
  _RecentSectionController(this.visitedPages);

  final List<int> visitedPages;

  @override
  Future<FileBrowserState> build() async {
    return FileBrowserState(
      section: FileManagerSection.recent,
      files: const [],
      recentFiles: [for (var i = 0; i < 7; i++) _file('r$i')],
      recycleBin: const [],
      recentMeta: FilesSubPageMeta(
        page: 0,
        size: 10,
        totalElements: 25,
        totalPages: 3,
      ),
    );
  }

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {}

  @override
  Future<void> refreshForRealtime() async {}

  @override
  Future<void> loadMoreRecentFiles() async {
    visitedPages.add((state.asData?.value.recentMeta.page ?? 0) + 1);
  }
}

FileNode _file(String id) => FileNode(
  id: id,
  parentId: null,
  name: '$id.txt',
  isFolder: false,
  nodeType: 'FILE',
  normalizedPath: '/$id.txt',
  sizeBytes: 1024,
  updatedAt: null,
);
