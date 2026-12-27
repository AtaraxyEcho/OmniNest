import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_page.dart';
import 'package:omninest/app/desktop/pages/desktop_book_metadata_dialog.dart';
import 'package:omninest/app/desktop/pages/desktop_book_related_rail.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/domain/parsed_book.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

import 'desktop_test_harness.dart';

final ReaderItemDetail _detail = ReaderItemDetail(
  item: ReaderItem(
    id: 'b-1',
    itemType: 'EPUB',
    title: 'The Quiet Arrival',
    authorName: 'Ines Aoki',
    description: 'Essays on staying still while everything moves.',
    progressPercent: 64,
    genres: const ['Essays', 'Nature'],
    createdAt: DateTime(2026, 9, 12),
    updatedAt: DateTime(2026, 11, 14),
  ),
  progress: ReaderProgress(
    readerItemId: 'b-1',
    charOffset: 1200,
    progressPercent: 64,
    readingMode: 'page',
    chapterId: 'c-2',
    updatedAt: DateTime(2026, 11, 14),
  ),
  chapters: const [
    ReaderChapter(id: 'c-1', title: 'Foreword', chapterNumber: 1),
    ReaderChapter(id: 'c-2', title: 'Kyoto, Winter', chapterNumber: 2),
    ReaderChapter(id: 'c-3', title: 'Sitting Still', chapterNumber: 3),
  ],
);

/// 后端 `ReaderItemDetailDto` 不下发 chapters；桌面书详必须能只用文本清单
/// 把目录与阅读入口撑起来。
final ParsedBook _parsedBook = ParsedBook(
  chapters: [
    ParsedChapter(
      number: 1,
      title: 'Foreword',
      xhtmlContent: '<p>A</p>',
      charCount: 1,
      chapterKey: 'c-1',
    ),
    ParsedChapter(
      number: 2,
      title: 'Kyoto, Winter',
      xhtmlContent: '<p>B</p>',
      charCount: 2,
      chapterKey: 'c-2',
    ),
  ],
);

final ReaderItemDetail _detailNoChapters = ReaderItemDetail(
  item: _detail.item,
  progress: _detail.progress,
  chapters: const [],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('桌面书籍详情：英雄区 + 统计条 + 章节分页', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 1,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(tester.takeException(), isNull);
    expect(find.text('The Quiet Arrival'), findsWidgets);
    expect(find.text('Ines Aoki'), findsWidgets);
    expect(find.text('PROGRESS'), findsOneWidget);
    expect(find.text('CHAPTERS'), findsOneWidget);
    expect(find.textContaining('Essays on staying still'), findsOneWidget);
    // 四页签与 About 的 spec 卡
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('DETAILS'), findsOneWidget);
    expect(find.text('Publisher'), findsOneWidget);

    await tester.tap(find.text('Notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(
      find.textContaining('Highlights, notes and bookmarks'),
      findsOneWidget,
    );

    await tester.tap(find.text('Chapters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Kyoto, Winter'), findsOneWidget);
    expect(find.text('Sitting Still'), findsOneWidget);
  });

  testWidgets('detail 无 chapters 时目录与阅读入口由文本清单补齐', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith(
            (ref, id) async => _detailNoChapters,
          ),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 1,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(tester.takeException(), isNull);
    // 阅读按钮不能再因为 chapters 恒空而置灰。
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DesktopButton &&
            widget.label == 'Continue Reading' &&
            widget.onPressed != null,
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Chapters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Kyoto, Winter'), findsOneWidget);
    expect(find.text('Foreword'), findsWidgets);
  });

  testWidgets('详情页相关书卡复用统一 Reader 封面组件', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final related = ReaderItem(
      id: 'b-2',
      title: 'A Small Weather',
      authorName: 'Mina Ito',
      itemType: 'EPUB',
      contentKind: 'TEXT',
      updatedAt: DateTime(2026, 11, 13),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(
            readerDashboard: ReaderDashboard(
              overview: seededReaderDashboard.overview,
              continueReading: [_detail.item],
              recentItems: [_detail.item, related],
            ),
          ),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 2,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.scrollUntilVisible(
      find.byType(DesktopBookRelatedRail),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(DesktopBookRelatedRail),
        matching: find.byType(DesktopReaderBookCover),
      ),
      findsOneWidget,
    );
    expect(find.text('A Small Weather'), findsWidgets);
  });

  testWidgets('编辑元数据打开右侧抽屉而不是居中弹窗', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 1,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('Edit metadata'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(DesktopBookMetadataDrawer), findsOneWidget);
    expect(find.byType(DesktopDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('书名清空后保存禁用，并给出字段级错误', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 1,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('Edit metadata'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final drawer = find.byType(DesktopBookMetadataDrawer);
    final title =
        find.descendant(of: drawer, matching: find.byType(TextField)).first;
    DesktopButton save() => tester.widget<DesktopButton>(
      find.widgetWithText(DesktopButton, 'Save'),
    );

    expect(save().onPressed, isNotNull);

    // 纯空白按空处理（样例 `!v.title.trim()`）。
    await tester.enterText(title, '   ');
    await tester.pump();

    expect(find.text('A title is required'), findsOneWidget);
    expect(save().onPressed, isNull);

    await tester.enterText(title, 'A quieter arrival');
    await tester.pump();

    expect(find.text('A title is required'), findsNothing);
    expect(save().onPressed, isNotNull);
  });

  testWidgets('桌面书籍详情移除按钮使用 dangerGhost 红色反馈变体', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 1,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final removeButton = tester.widget<DesktopButton>(
      find.widgetWithText(DesktopButton, 'Remove'),
    );
    expect(removeButton.variant, DesktopButtonVariant.dangerGhost);
  });

  testWidgets('漫画详情改走漫画清单，完整展示目录章节、画页预览、来源与从头阅读按钮', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final comicDetail = ReaderItemDetail(
      item: ReaderItem(
        id: 'comic-1',
        itemType: 'EPUB',
        contentKind: 'COMIC',
        readerType: 'MANGA',
        title: 'Chainsaw Man (Serialized)',
        authorName: 'Tatsuki Fujimoto',
        progressPercent: 15,
        createdAt: DateTime(2026, 11, 27),
        updatedAt: DateTime(2026, 11, 27),
      ),
      progress: ReaderProgress(
        readerItemId: 'comic-1',
        charOffset: 0,
        pageId: 'pg-2',
        pageIndex: 1,
        progressPercent: 15,
        readingMode: 'page',
        updatedAt: DateTime(2026, 11, 27),
      ),
      chapters: const [],
    );

    const comicManifest = ComicManifest(
      itemId: 'comic-1',
      importStatus: 'READY',
      readingDirection: 'RTL',
      sources: [
        ComicSource(
          id: 'src-1',
          fileFormat: 'EPUB',
          sourceName: 'chainsaw-man-001-005.epub',
          pageCount: 2,
          status: 'READY',
        ),
      ],
      catalog: [
        ComicCatalogNode(
          id: 'cat-root',
          nodeType: 'ROOT',
          title: 'Root',
          sortOrder: 0,
          pageCount: 2,
        ),
        ComicCatalogNode(
          id: 'cat-ch1',
          parentId: 'cat-root',
          sourceId: 'src-1',
          nodeType: 'CHAPTER',
          title: 'Ch. 1: Dog & Chainsaw',
          sortOrder: 1,
          pageCount: 2,
          pageStartIndex: 0,
          pageEndIndex: 1,
        ),
      ],
      pages: [
        ComicPage(
          id: 'pg-1',
          sourceId: 'src-1',
          catalogNodeId: 'cat-ch1',
          pageIndex: 0,
          sourcePageIndex: 0,
          sourcePath: 'images/001.jpg',
        ),
        ComicPage(
          id: 'pg-2',
          sourceId: 'src-1',
          catalogNodeId: 'cat-ch1',
          pageIndex: 1,
          sourcePageIndex: 1,
          sourcePath: 'images/002.jpg',
        ),
      ],
    );

    var parsedBookCalled = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => comicDetail),
          parsedBookProvider.overrideWith((ref, id) async {
            parsedBookCalled = true;
            return const ParsedBook(chapters: []);
          }),
          comicManifestMonitorProvider.overrideWith(
            (ref, id) => Stream<ComicManifestMonitorState>.value(
              const ComicManifestMonitorState(manifest: comicManifest),
            ),
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => const ReaderStatsOverview(
              dailyMinutes: [],
              completedCount: 0,
              inProgressCount: 1,
              totalItems: 1,
              inProgressItems: [],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'comic-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 漫画严禁再误调纯文本 parsedBookProvider。
    expect(parsedBookCalled, isFalse);
    expect(find.text('Chainsaw Man (Serialized)'), findsWidgets);
    expect(find.text('Read from start'), findsOneWidget);
    expect(find.text('RTL'), findsOneWidget);
    // 首屏直接呈现画页预览横带与真实页码。
    expect(find.text('Page 1'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);

    // 切到 Chapters 标签：展示漫画目录树节点而不是「尚未解析出章节」。
    await tester.tap(find.text('Chapters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Ch. 1: Dog & Chainsaw'), findsOneWidget);

    // 切到 Sources 标签：展示来源文件。
    await tester.tap(find.text('Sources'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('chainsaw-man-001-005.epub'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('活动页签展示阅读统计概览、7/14 天趋势切换、本作记录与同时在读', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final daily = [
      for (var i = 0; i < 14; i++)
        ReaderDailyMinutes(
          date: DateTime(2026, 12, 14 + i),
          minutes: i == 13 ? 35 : (i % 3 == 0 ? 20 : 0),
        ),
    ];
    final otherBook = ReaderItem(
      id: 'b-other',
      title: 'The Left Hand of Darkness',
      authorName: 'Ursula K. Le Guin',
      itemType: 'EPUB',
      progressPercent: 0.42,
      updatedAt: DateTime(2026, 12, 26),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith(
            (ref, id) async => const <ReaderAnnotation>[],
          ),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => const <ReaderBookmark>[],
          ),
          readerStatsProvider.overrideWith(
            (ref) async => const ReaderReadingStats(
              totalMinutesToday: 35,
              totalMinutesThisWeek: 115,
              currentStreak: 4,
              longestStreak: 9,
              totalBooksRead: 3,
            ),
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => ReaderStatsOverview(
              dailyMinutes: daily,
              completedCount: 3,
              inProgressCount: 2,
              totalItems: 8,
              inProgressItems: [_detail.item, otherBook],
            ),
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            child: DesktopBookDetailPage(itemId: 'b-1'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('Activity'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('35m'), findsWidgets);
    expect(find.text('1h 55m'), findsOneWidget);
    expect(find.text('4d'), findsOneWidget);
    expect(find.text('3 / 8'), findsOneWidget);
    expect(find.text('This title'), findsOneWidget);
    expect(find.text('Kyoto, Winter'), findsOneWidget);
    expect(find.text('Also reading'), findsOneWidget);
    expect(find.text('The Left Hand of Darkness'), findsOneWidget);

    await tester.tap(find.text('7 days'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.takeException(), isNull);
  });
}
