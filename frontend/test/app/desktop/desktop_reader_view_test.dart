import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_page.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart'
    show ReaderCenterController, ReaderCenterState;
import 'package:omninest/features/reader/reader_dashboard.dart';

import 'desktop_test_harness.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpReader(WidgetTester tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: wrapDesktop(const DesktopReaderPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('总览显示继续阅读卡与洞察计数', (tester) async {
    await pumpReader(tester);

    expect(find.textContaining('42'), findsWidgets);
    expect(find.text('The Quiet Arrival'), findsWidgets);
    expect(find.text('Ines Aoki'), findsWidgets);
    expect(find.textContaining('KYOTO'), findsWidgets);
    expect(find.text('64%'), findsOneWidget);
    // 洞察四卡：藏书 / 在读 / 已读完 / 未读。
    expect(find.text('Books'), findsWidgets);
    expect(find.text('1'), findsWidgets);
  });

  testWidgets('阅读页导入按钮打开样例图书导入窗口', (tester) async {
    await pumpReader(tester);

    await tester.tap(find.text('Import').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Add books and comics'), findsOneWidget);
    expect(find.text('IMPORT TO'), findsOneWidget);
  });

  testWidgets('书库视图按书名搜索并可切列表且提供返回总览入口', (tester) async {
    await pumpReader(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(DesktopPageHead),
        matching: find.text('Library'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(
      find.byKey(const ValueKey<String>('desktop-reader-search')),
      findsOneWidget,
    );
    expect(find.byTooltip('Overview'), findsOneWidget);
    expect(find.text('The Quiet Arrival'), findsWidgets);

    await tester.tap(find.byTooltip('List view'));
    await tester.pump();
    expect(find.byType(DesktopReaderBookCover), findsWidgets);
    expect(find.text('Continue Reading'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('desktop-reader-search')),
      'quiet',
    );
    await tester.pump();
    expect(find.text('The Quiet Arrival'), findsWidgets);

    await tester.enterText(
      find.byKey(const ValueKey<String>('desktop-reader-search')),
      'zzz',
    );
    await tester.pump();
    expect(find.text('Nothing on the shelf yet.'), findsOneWidget);

    await tester.tap(find.byTooltip('Overview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byTooltip('Overview'), findsNothing);
  });

  testWidgets('筛到已读完时落到空态', (tester) async {
    await pumpReader(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(DesktopPageHead),
        matching: find.text('Library'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(find.text('Finished').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Nothing on the shelf yet.'), findsOneWidget);
  });

  testWidgets('在读筛选保留当前书', (tester) async {
    await pumpReader(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(DesktopPageHead),
        matching: find.text('Library'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(find.text('In progress').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('The Quiet Arrival'), findsWidgets);
  });

  testWidgets('书架卡片使用共享封面结构并保留可点击语义', (tester) async {
    await pumpReader(tester);

    expect(
      find.byKey(const ValueKey<String>('desktop-reader-book-card-b-1')),
      findsWidgets,
    );
    expect(find.byType(DesktopReaderBookCover), findsWidgets);
    expect(find.bySemanticsLabel('The Quiet Arrival'), findsWidgets);
  });

  testWidgets('继续阅读按钮进入章节阅读，书籍页按钮保留详情路由', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    late GoRouter router;
    router = GoRouter(
      initialLocation: '/reader',
      routes: [
        GoRoute(
          path: '/reader',
          builder:
              (context, state) => DesktopRouterScope(
                router: router,
                child: const DesktopReaderPage(),
              ),
        ),
        GoRoute(
          path: '/reader/items/:itemId',
          builder: (context, state) => const Text('book-detail-route'),
        ),
        GoRoute(
          path: '/reader/items/:itemId/chapters/:chapterId',
          builder: (context, state) => const Text('chapter-reader-route'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith(
            (ref, id) async => ReaderItemDetail(
              item: seededBook,
              progress: ReaderProgress(
                readerItemId: seededBook.id,
                charOffset: 1200,
                progressPercent: 0.64,
                readingMode: 'page',
                chapterId: 'c-2',
                updatedAt: DateTime(2026, 11, 14),
              ),
            ),
          ),
        ],
        child: MediaQuery(
          data: const MediaQueryData(
            size: kDesktopViewport,
            devicePixelRatio: 1,
          ),
          child: MaterialApp.router(
            routerConfig: router,
            theme: DesktopTheme.resolve(
              isDark: true,
              accent: DesktopAccent.sage,
            ),
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 640));
    debugDefaultTargetPlatformOverride = null;

    await tester.tap(
      find.byKey(const ValueKey<String>('desktop-reader-continue')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 640));
    expect(find.text('chapter-reader-route'), findsOneWidget);

    router.go('/reader');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(
      find.byKey(const ValueKey<String>('desktop-reader-book-page')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('book-detail-route'), findsOneWidget);
  });

  testWidgets('总览书架与书库不再截断为 10 条且横向滚动触底自动续载', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final bookshelfController = _PagedBookshelfController();
    final centerController = _PagedReaderCenterController();

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: ProviderScope(
          overrides: [
            readerBookshelfControllerProvider.overrideWith(
              () => bookshelfController,
            ),
            readerCenterControllerProvider.overrideWith(() => centerController),
          ],
          child: wrapDesktop(const DesktopReaderPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final bookshelfRail = find.byKey(
      const ValueKey<String>('desktop-reader-bookshelf-rail'),
    );
    final libraryRail = find.byKey(
      const ValueKey<String>('desktop-reader-library-rail'),
    );
    expect(bookshelfRail, findsOneWidget);
    expect(libraryRail, findsOneWidget);

    await tester.ensureVisible(bookshelfRail);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('desktop-reader-book-card-shelf-12')),
      420,
      scrollable: find.descendant(
        of: bookshelfRail,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump();
    expect(find.text('Shelf Book 12'), findsWidgets);
    expect(bookshelfController.loadMoreCalls, greaterThanOrEqualTo(1));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('desktop-reader-book-card-shelf-13')),
      420,
      scrollable: find.descendant(
        of: bookshelfRail,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump();
    expect(find.text('Shelf Book 13'), findsWidgets);

    await tester.ensureVisible(libraryRail);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('desktop-reader-book-card-lib-12')),
      420,
      scrollable: find.descendant(
        of: libraryRail,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump();
    expect(find.text('Library Book 12'), findsWidgets);
    expect(centerController.loadMoreCalls, greaterThanOrEqualTo(1));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('desktop-reader-book-card-lib-13')),
      420,
      scrollable: find.descendant(
        of: libraryRail,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump();
    expect(find.text('Library Book 13'), findsWidgets);
  });

  testWidgets('总览书库达到 30 条软上限后停止续载并展示轨尾查看全部卡片', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final centerController = _CappedLibraryReaderCenterController();

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: ProviderScope(
          overrides: [
            readerCenterControllerProvider.overrideWith(() => centerController),
          ],
          child: wrapDesktop(const DesktopReaderPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final libraryRail = find.byKey(
      const ValueKey<String>('desktop-reader-library-rail'),
    );
    expect(libraryRail, findsOneWidget);
    await tester.ensureVisible(libraryRail);
    await tester.pump();

    final seeAllCard = find.byKey(
      const ValueKey<String>('desktop-reader-library-see-all-card'),
    );
    await tester.scrollUntilVisible(
      seeAllCard,
      600,
      scrollable: find.descendant(
        of: libraryRail,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump();

    expect(seeAllCard, findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('desktop-reader-book-card-cap-31')),
      findsNothing,
    );
    expect(centerController.loadMoreCalls, 0);

    await tester.tap(seeAllCard);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(
      find.byKey(const ValueKey<String>('desktop-reader-search')),
      findsOneWidget,
    );
  });

  testWidgets('书库分类栏仅展示标准化一级分类，屏蔽原始众包与主题词标签且支持折叠', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final noisyBooks = <ReaderItem>[
      ReaderItem(
        id: 'b-scifi',
        title: '三体全集',
        authorName: '刘慈欣',
        itemType: 'EPUB',
        genres: const ['三体', '刘慈欣', '科幻', '国产'],
        addedToBookshelf: true,
        updatedAt: DateTime(2026, 12, 29),
      ),
      ReaderItem(
        id: 'b-war',
        title: 'War and Peace',
        authorName: 'Leo Tolstoy',
        itemType: 'EPUB',
        genres: const ['1801-1825--Fiction', 'Napoleonic Wars', 'War stories'],
        addedToBookshelf: true,
        updatedAt: DateTime(2026, 12, 28),
      ),
      ReaderItem(
        id: 'b-lit',
        title: '故事新编',
        authorName: '鲁迅',
        itemType: 'EPUB',
        genres: const ['Literary Criticism', '名著'],
        addedToBookshelf: true,
        updatedAt: DateTime(2026, 12, 27),
      ),
    ];

    final dashboard = ReaderDashboard(
      overview: seededReaderDashboard.overview,
      continueReading: [noisyBooks.first],
      recentItems: noisyBooks,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(readerDashboard: dashboard),
        child: ProviderScope(
          overrides: [
            readerCenterControllerProvider.overrideWith(
              () => _StaticReaderCenterController(
                dashboard: dashboard,
                items: noisyBooks,
              ),
            ),
          ],
          child: wrapDesktop(const DesktopReaderPage(initialLibrary: true)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    // 标准一级分类可见，噪声原始标签绝不出现在分类栏。
    expect(find.text('Sci-Fi & Fantasy'), findsOneWidget);
    expect(find.text('History & War'), findsOneWidget);
    expect(find.text('Literature'), findsOneWidget);
    expect(find.text('1801-1825--Fiction'), findsNothing);
    expect(find.text('Napoleonic Wars'), findsNothing);
    expect(find.text('Literary Criticism'), findsNothing);
    expect(find.text('国产'), findsNothing);

    // 点击「Sci-Fi & Fantasy」后仅保留科幻书籍。
    await tester.tap(find.text('Sci-Fi & Fantasy'));
    await tester.pumpAndSettle();
    expect(find.text('三体全集'), findsWidgets);
    expect(find.text('War and Peace'), findsNothing);
    expect(find.text('故事新编'), findsNothing);

    // 点击「Filters」收起筛选矩阵，确认计数徽章仍在且无溢出。
    await tester.tap(find.textContaining('Filters'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('History & War'), findsNothing);
  });
}

class _StaticReaderCenterController extends ReaderCenterController {
  _StaticReaderCenterController({required this.dashboard, required this.items});

  final ReaderDashboard dashboard;
  final List<ReaderItem> items;

  @override
  Future<ReaderCenterState> build() async => ReaderCenterState(
    dashboard: dashboard,
    items: items,
    itemsPage: 0,
    itemsHasMore: false,
    searchQuery: '',
  );
}

ReaderItem _makeReaderBook(String id, String title, {bool onShelf = false}) {
  return ReaderItem(
    id: id,
    itemType: 'EPUB',
    title: title,
    authorName: 'Author $id',
    addedToBookshelf: onShelf,
    updatedAt: DateTime(2026, 11, 14),
  );
}

class _PagedBookshelfController extends ReaderBookshelfController {
  int loadMoreCalls = 0;

  @override
  Future<ReaderBookshelfState> build() async {
    final initial = [
      for (var i = 1; i <= 12; i++)
        _makeReaderBook('shelf-$i', 'Shelf Book $i', onShelf: true),
    ];
    return ReaderBookshelfState(
      items: initial,
      page: 0,
      totalElements: 14,
      hasMore: true,
    );
  }

  @override
  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    loadMoreCalls++;
    state = AsyncData(
      current.copyWith(
        items: [
          ...current.items,
          _makeReaderBook('shelf-13', 'Shelf Book 13', onShelf: true),
          _makeReaderBook('shelf-14', 'Shelf Book 14', onShelf: true),
        ],
        page: 1,
        hasMore: false,
        loadingMore: false,
      ),
    );
  }
}

class _PagedReaderCenterController extends ReaderCenterController {
  int loadMoreCalls = 0;

  @override
  Future<ReaderCenterState> build() async {
    final initial = [
      for (var i = 1; i <= 12; i++)
        _makeReaderBook('lib-$i', 'Library Book $i'),
    ];
    return ReaderCenterState(
      dashboard: seededReaderDashboard,
      items: initial,
      itemsPage: 0,
      itemsHasMore: true,
      searchQuery: '',
    );
  }

  @override
  Future<void> loadMoreItems() async {
    final current = state.asData?.value;
    if (current == null || !current.itemsHasMore || current.itemsLoadingMore) {
      return;
    }
    loadMoreCalls++;
    state = AsyncData(
      current.copyWith(
        items: [
          ...current.items,
          _makeReaderBook('lib-13', 'Library Book 13'),
          _makeReaderBook('lib-14', 'Library Book 14'),
        ],
        itemsPage: 1,
        itemsHasMore: false,
        itemsLoadingMore: false,
      ),
    );
  }
}

class _CappedLibraryReaderCenterController extends ReaderCenterController {
  int loadMoreCalls = 0;

  @override
  Future<ReaderCenterState> build() async {
    final initial = [
      for (var i = 1; i <= 32; i++) _makeReaderBook('cap-$i', 'Capped Book $i'),
    ];
    return ReaderCenterState(
      dashboard: seededReaderDashboard,
      items: initial,
      itemsPage: 0,
      itemsHasMore: true,
      searchQuery: '',
    );
  }

  @override
  Future<void> loadMoreItems() async {
    loadMoreCalls++;
  }
}
