import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_chapters.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_comic.dart';
import 'package:omninest/app/desktop/pages/desktop_book_detail_page.dart';
import 'package:omninest/app/desktop/pages/desktop_book_metadata_dialog.dart';
import 'package:omninest/app/desktop/pages/desktop_book_related_rail.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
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

    // 切到 Chapters 标签：展示漫画目录树节点，且页面预览横带不再常驻重复。
    await tester.tap(find.text('Chapters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Ch. 1: Dog & Chainsaw'), findsOneWidget);
    expect(find.byType(DesktopComicPageStrip), findsNothing);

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

  test('书籍章节树支持多级父子结构、保层级倒序与跨折叠搜索', () {
    const chapters = <ReaderChapter>[
      ReaderChapter(id: 'v1', title: '第一卷 启程', chapterNumber: 1, level: 0),
      ReaderChapter(id: 'c1', title: '第一章 晨雾', chapterNumber: 2, level: 1),
      ReaderChapter(id: 's1', title: '第一节 驿站', chapterNumber: 3, level: 2),
      ReaderChapter(id: 'c2', title: '第二章 渡口', chapterNumber: 4, level: 1),
      ReaderChapter(id: 'v2', title: '第二卷 远行', chapterNumber: 5, level: 0),
      ReaderChapter(id: 'c3', title: '第三章 山径', chapterNumber: 6, level: 1),
    ];
    final tree = DesktopBookChapterTree.build(chapters);
    expect(tree.hasHierarchy, isTrue);
    expect(tree.roots.length, 2);
    expect(tree.roots.first.descendantCount, 3);

    // 折叠第一卷后，其下所有子孙章节不可见。
    final collapsed = tree.flatten(
      collapsedIds: const {'v1'},
      descending: false,
      query: '',
    );
    expect(collapsed.map((r) => r.node.chapter.id).toList(), [
      'v1',
      'v2',
      'c3',
    ]);

    // 倒序必须在每一层同级内反转，父节点仍统领其子章节。
    final desc = tree.flatten(
      collapsedIds: const <String>{},
      descending: true,
      query: '',
    );
    expect(desc.map((r) => r.node.chapter.id).toList(), [
      'v2',
      'c3',
      'v1',
      'c2',
      'c1',
      's1',
    ]);

    // 跨折叠搜索「驿站」时自动展开并保留祖先链（v1 -> c1 -> s1）。
    final searched = tree.flatten(
      collapsedIds: const {'v1', 'c1'},
      descending: false,
      query: '驿站',
    );
    expect(searched.map((r) => r.node.chapter.id).toList(), ['v1', 'c1', 's1']);
  });

  testWidgets('书籍嵌套父子章节支持折叠、折叠态当前阅读提示与排序切换', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ReaderChapter? opened;
    const nestedChapters = <ReaderChapter>[
      ReaderChapter(
        id: 'v1',
        title: 'Part I: Dawn',
        chapterNumber: 1,
        level: 0,
      ),
      ReaderChapter(
        id: 'c1',
        title: 'Chapter 1: Mist',
        chapterNumber: 2,
        level: 1,
      ),
      ReaderChapter(
        id: 'c2',
        title: 'Chapter 2: Harbor',
        chapterNumber: 3,
        level: 1,
      ),
      ReaderChapter(
        id: 'v2',
        title: 'Part II: Dusk',
        chapterNumber: 4,
        level: 0,
      ),
      ReaderChapter(
        id: 'c3',
        title: 'Chapter 3: Ridge',
        chapterNumber: 5,
        level: 1,
      ),
    ];

    await tester.pumpWidget(
      wrapDesktop(
        SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: DesktopBookChaptersSection(
            chapters: nestedChapters,
            currentChapterId: 'c2',
            progressPercent: 50,
            onOpenChapter: (ch) => opened = ch,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Part I: Dawn'), findsOneWidget);
    expect(find.text('Chapter 1: Mist'), findsOneWidget);
    expect(find.text('Chapter 2: Harbor'), findsOneWidget);
    expect(find.text('Part II: Dusk'), findsOneWidget);
    expect(find.text('Reading'), findsOneWidget);

    // 点击父级卷头收起 Part I：其下子章隐藏，但卷头保留「Reading」提示。
    await tester.tap(find.text('Part I: Dawn'));
    await tester.pumpAndSettle();
    expect(find.text('Chapter 1: Mist'), findsNothing);
    expect(find.text('Chapter 2: Harbor'), findsNothing);
    expect(find.text('Reading'), findsOneWidget);

    // 点击「Expand all」恢复展开，再点击子章触发打开回调。
    await tester.tap(find.text('Expand all'));
    await tester.pumpAndSettle();
    expect(find.text('Chapter 2: Harbor'), findsOneWidget);

    await tester.tap(find.text('Chapter 3: Ridge'));
    await tester.pump();
    expect(opened?.id, 'c3');
    expect(tester.takeException(), isNull);
  });

  testWidgets('漫画嵌套目录支持分卷折叠、树/卡片双视图切换与倒序排序', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ComicCatalogNode? openedNode;
    const nestedManifest = ComicManifest(
      itemId: 'comic-tree-1',
      importStatus: 'READY',
      readingDirection: 'RTL',
      sources: [
        ComicSource(
          id: 'src-1',
          fileFormat: 'CBZ',
          sourceName: 'frieren-vol1-2.cbz',
          pageCount: 4,
          status: 'READY',
        ),
      ],
      catalog: [
        ComicCatalogNode(
          id: 'root',
          nodeType: 'ROOT',
          title: 'Root',
          sortOrder: 0,
        ),
        ComicCatalogNode(
          id: 'vol-1',
          parentId: 'root',
          sourceId: 'src-1',
          nodeType: 'VOLUME',
          title: 'Volume 1',
          sortOrder: 1,
        ),
        ComicCatalogNode(
          id: 'ch-1',
          parentId: 'vol-1',
          sourceId: 'src-1',
          nodeType: 'CHAPTER',
          title: 'Episode 1: Journey End',
          sortOrder: 1,
          pageCount: 2,
          pageStartIndex: 0,
          pageEndIndex: 1,
        ),
        ComicCatalogNode(
          id: 'ex-1',
          parentId: 'vol-1',
          sourceId: 'src-1',
          nodeType: 'EXTRA',
          title: 'Omake: Campfire',
          sortOrder: 2,
          pageCount: 1,
          pageStartIndex: 2,
          pageEndIndex: 2,
        ),
        ComicCatalogNode(
          id: 'vol-2',
          parentId: 'root',
          sourceId: 'src-1',
          nodeType: 'VOLUME',
          title: 'Volume 2',
          sortOrder: 2,
        ),
        ComicCatalogNode(
          id: 'ch-2',
          parentId: 'vol-2',
          sourceId: 'src-1',
          nodeType: 'CHAPTER',
          title: 'Episode 2: Northern Plateau',
          sortOrder: 1,
          pageCount: 1,
          pageStartIndex: 3,
          pageEndIndex: 3,
        ),
      ],
      pages: [
        ComicPage(
          id: 'p1',
          sourceId: 'src-1',
          catalogNodeId: 'ch-1',
          pageIndex: 0,
          sourcePageIndex: 0,
          sourcePath: '001.jpg',
        ),
        ComicPage(
          id: 'p2',
          sourceId: 'src-1',
          catalogNodeId: 'ch-1',
          pageIndex: 1,
          sourcePageIndex: 1,
          sourcePath: '002.jpg',
        ),
        ComicPage(
          id: 'p3',
          sourceId: 'src-1',
          catalogNodeId: 'ex-1',
          pageIndex: 2,
          sourcePageIndex: 2,
          sourcePath: '003.jpg',
        ),
        ComicPage(
          id: 'p4',
          sourceId: 'src-1',
          catalogNodeId: 'ch-2',
          pageIndex: 3,
          sourcePageIndex: 3,
          sourcePath: '004.jpg',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: wrapDesktop(
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: DesktopComicCatalogSection(
              manifest: nestedManifest,
              currentPageId: 'p2',
              onOpenCatalogNode: (node) => openedNode = node,
              onOpenPage: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('Volume 1'), findsOneWidget);
    expect(find.text('Episode 1: Journey End'), findsOneWidget);
    expect(find.text('Omake: Campfire'), findsOneWidget);
    expect(find.text('Volume 2'), findsOneWidget);
    expect(find.text('Episode 2: Northern Plateau'), findsOneWidget);

    // 折叠 Volume 1，其下两话收起。
    await tester.tap(find.text('Volume 1'));
    await tester.pumpAndSettle();
    expect(find.text('Episode 1: Journey End'), findsNothing);
    expect(find.text('Omake: Campfire'), findsNothing);

    // 切换到「Cards」按卷分组卡片视图并展开。
    await tester.tap(find.text('Cards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expand all'));
    await tester.pumpAndSettle();
    expect(find.text('Episode 1: Journey End'), findsOneWidget);
    expect(find.text('Episode 2: Northern Plateau'), findsOneWidget);

    // 点击卡片触发章节打开回调。
    await tester.tap(find.text('Episode 2: Northern Plateau'));
    await tester.pump();
    expect(openedNode?.id, 'ch-2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('简介短文本不冗余展示阅读更多、详情与活动枚举全部本地化，且笔记支持筛选', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final marks = [
      ReaderAnnotation(
        id: 'ann-1',
        readerItemId: 'b-1',
        chapterId: 'c-1',
        startOffset: 10,
        endOffset: 24,
        highlightText: 'Stillness is a discipline.',
        note: 'Key passage',
        color: '#8fb89d',
        createdAt: DateTime(2026, 12, 1),
      ),
    ];
    final bookmarks = [
      ReaderBookmark(
        id: 'bm-1',
        readerItemId: 'b-1',
        chapterId: 'c-2',
        chapterTitle: 'Kyoto, Winter',
        charOffset: 120,
        progressPercent: 45,
        note: 'Bookmark note',
        createdAt: DateTime(2026, 12, 2),
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => _detail),
          parsedBookProvider.overrideWith((ref, id) async => _parsedBook),
          readerItemAnnotationsProvider.overrideWith((ref, id) async => marks),
          readerItemBookmarksProvider.overrideWith(
            (ref, id) async => bookmarks,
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

    // 短简介不应强行显示 Read more；详情区不再裸露 TEXT 原文。
    expect(find.text('Read more'), findsNothing);
    expect(find.text('TEXT'), findsNothing);
    expect(find.text('Book'), findsWidgets);

    // 切到 Notes 标签验证筛选切换（批注 / 书签）。
    await tester.tap(find.text('Notes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Stillness is a discipline.'), findsOneWidget);
    expect(find.text('Bookmark note'), findsOneWidget);

    await tester.tap(find.text('Bookmarks 1'));
    await tester.pump();
    expect(find.text('Stillness is a discipline.'), findsNothing);
    expect(find.text('Bookmark note'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('漫画图版网格支持 48 页分段加载，避免长篇一次性全量渲染', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pages = [
      for (var i = 0; i < 60; i++)
        ComicPage(
          id: 'pg-$i',
          sourceId: 'src-1',
          pageIndex: i,
          sourcePageIndex: i,
          sourcePath: 'p$i.jpg',
        ),
    ];
    final manifest = ComicManifest(
      itemId: 'comic-big',
      importStatus: 'READY',
      sources: const [
        ComicSource(
          id: 'src-1',
          fileFormat: 'CBZ',
          sourceName: 'big.cbz',
          pageCount: 60,
          status: 'READY',
        ),
      ],
      catalog: const [],
      pages: pages,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: wrapDesktop(
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: DesktopComicPagesGridPanel(
              manifest: manifest,
              currentPageId: 'pg-0',
              onOpenPage: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    // 首屏展示 48 页，剩余 12 页通过「Show more (12 left)」按需加载。
    expect(find.text('Show more (12 left)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('简介页签空简介时不重复渲染匹配按钮、左右卡片等高且过滤 und 占位语言', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final emptyDescDetail = ReaderItemDetail(
      item: ReaderItem(
        id: 'b-empty',
        itemType: 'EPUB',
        title: 'Stories Old and New',
        authorName: 'Lu Xun',
        publisher: 'Tianjin People Press',
        language: 'und',
        description: '',
        progressPercent: 1,
        createdAt: DateTime(2026, 12, 27),
        updatedAt: DateTime(2026, 12, 28),
      ),
      progress: _detail.progress,
      chapters: _detail.chapters,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith(
            (ref, id) async => emptyDescDetail,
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
            child: DesktopBookDetailPage(itemId: 'b-empty'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(tester.takeException(), isNull);
    // 空简介下「在线匹配」仅在空态引导区出现一次，底部操作栏不再重复。
    expect(find.text('Online match'), findsOneWidget);
    expect(find.text('Re-extract local info'), findsOneWidget);
    expect(find.text('und'), findsNothing);

    final aboutPanel = find.ancestor(
      of: find.text('ABOUT THIS BOOK'),
      matching: find.byType(DesktopDetailPanel),
    );
    final detailsPanel = find.ancestor(
      of: find.text('DETAILS'),
      matching: find.byType(DesktopDetailPanel),
    );
    final aboutSize = tester.getSize(aboutPanel.first);
    final detailsSize = tester.getSize(detailsPanel.first);
    expect((aboutSize.height - detailsSize.height).abs(), lessThan(0.5));
  });

  testWidgets('活动页签左右卡片等高，柱状图连续悬停横扫无闪烁回落', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final daily = [
      for (var i = 0; i < 14; i++)
        ReaderDailyMinutes(
          date: DateTime(2026, 12, 16 + i),
          minutes: i == 12 ? 360 : (i == 11 ? 65 : 0),
        ),
    ];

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
              totalMinutesToday: 0,
              totalMinutesThisWeek: 425,
              currentStreak: 2,
              longestStreak: 4,
              totalBooksRead: 1,
            ),
          ),
          readerStatsOverviewProvider.overrideWith(
            (ref) async => ReaderStatsOverview(
              dailyMinutes: daily,
              completedCount: 1,
              inProgressCount: 2,
              totalItems: 3,
              inProgressItems: [_detail.item],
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
    expect(tester.takeException(), isNull);

    // 1. 两侧主卡片高度完全一致。
    final chartPanel = find.ancestor(
      of: find.text('Reading Activity'),
      matching: find.byType(DesktopDetailPanel),
    );
    final titlePanel = find.ancestor(
      of: find.text('This title'),
      matching: find.byType(DesktopDetailPanel),
    );
    final chartRect = tester.getRect(chartPanel.first);
    final titleRect = tester.getRect(titlePanel.first);
    expect((chartRect.height - titleRect.height).abs(), lessThan(0.5));

    // 2. Y 轴紧凑刻度完整显示 6h / 3h，无省略号截断。
    expect(find.text('6h'), findsOneWidget);
    expect(find.text('3h'), findsOneWidget);

    // 3. 鼠标在柱图区连续横扫，读数持续命中对应日期而不闪回总览汇总。
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    final plotY = chartRect.top + 140;
    final plotLeft = chartRect.left + 22;
    final plotWidth = chartRect.width - 22 - 22 - 52;
    final bar11X = plotLeft + plotWidth * (11.5 / 14);
    final bar12X = plotLeft + plotWidth * (12.5 / 14);

    await gesture.moveTo(Offset(bar11X, plotY));
    await tester.pump();
    expect(find.textContaining('12/27'), findsWidgets);

    // 跨过第 11/12 柱边界横扫：任一步都不会闪回空悬停态。
    for (var step = 1; step <= 6; step++) {
      final x = bar11X + (bar12X - bar11X) * (step / 6);
      await gesture.moveTo(Offset(x, plotY));
      await tester.pump();
      expect(
        find.descendant(
          of: chartPanel.first,
          matching: find.textContaining('2/14 active'),
        ),
        findsNothing,
      );
    }
    expect(
      find.descendant(
        of: chartPanel.first,
        matching: find.textContaining('12/28'),
      ),
      findsWidgets,
    );
  });

  testWidgets('简介页签超长简介与多标签在双栏等高及展开全文下零溢出', (tester) async {
    tester.view.physicalSize = const Size(1180, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final longOverview =
        List.filled(24, '文化大革命如火如荼进行的同时，军方探寻外星文明的绝秘计划“红岸工程”取得了突破性进展。').join();
    final longDetail = ReaderItemDetail(
      item: ReaderItem(
        id: 'b-long',
        itemType: 'EPUB',
        title: '三体全集（共3册）',
        authorName: '刘慈欣',
        publisher: '重庆出版社',
        description: longOverview,
        progressPercent: 12,
        genres: const [
          '科幻',
          '刘慈欣',
          '三体',
          '硬科幻',
          '小说',
          '国产科幻',
          '地球往事三部曲',
          '雨果奖',
        ],
        createdAt: DateTime(2026, 12, 27),
        updatedAt: DateTime(2026, 12, 29),
      ),
      progress: _detail.progress,
      chapters: _detail.chapters,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          readerItemDetailProvider.overrideWith((ref, id) async => longDetail),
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
            child: DesktopBookDetailPage(itemId: 'b-long'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(tester.takeException(), isNull);

    // 滚动使「展开全文」进入视口并点击，确认双栏 IntrinsicHeight 在有限宽度约束下同样零溢出。
    final readMore = find.text('Read more');
    expect(readMore, findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(readMore);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Show less'), findsOneWidget);
  });
}
