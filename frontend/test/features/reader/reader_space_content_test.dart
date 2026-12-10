import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_space_content.dart';
import 'package:omninest/features/reader/presentation/theme/reader_space_metrics.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

ReaderItem _item(String id, String title, String author, {double? progress}) {
  return ReaderItem(
    id: id,
    itemType: 'EPUB',
    title: title,
    updatedAt: DateTime(2026, 10, 1),
    authorName: author,
    progressPercent: progress,
  );
}

Widget _host(
  ReaderSpaceContent content, {
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return MaterialApp(
    localizationsDelegates: kOmniNestLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(padding: padding, child: content),
      ),
    ),
  );
}

void main() {
  test('Reader 首页列数按原型区分手机与平板朝向', () {
    expect(ReaderSpaceMetrics.recentColumnsFor(const Size(390, 844)), 3);
    expect(ReaderSpaceMetrics.recentColumnsFor(const Size(844, 390)), 4);
    expect(ReaderSpaceMetrics.recentColumnsFor(const Size(800, 1100)), 5);
    expect(ReaderSpaceMetrics.recentColumnsFor(const Size(1100, 800)), 6);
    expect(ReaderSpaceMetrics.railColumnsFor(const Size(390, 844)), 3);
    expect(ReaderSpaceMetrics.railColumnsFor(const Size(844, 390)), 5);
    expect(ReaderSpaceMetrics.railColumnsFor(const Size(800, 1100)), 5);
    expect(ReaderSpaceMetrics.railColumnsFor(const Size(1100, 800)), 7);
  });

  testWidgets('手机书轨的封面与文字在不同像素比下不溢出', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final (width, pixelRatio) in [(360.0, 1.0), (390.0, 3.0)]) {
      tester.view.devicePixelRatio = pixelRatio;
      tester.view.physicalSize = Size(width * pixelRatio, 800 * pixelRatio);
      await tester.pumpWidget(
        _host(
          ReaderSpaceContent(
            featureItem: null,
            shelfItems: [_item('shelf', 'A Shelf Book', 'An Author')],
            libraryItems: const [],
            notes: const [],
            bookTitles: const {},
            insightInProgress: 0,
            insightFinished: 0,
            onResume: (_) {},
            onOpenItem: (_) {},
            onOpenBookshelf: () {},
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
      );

      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Reader 空间四段齐备：特写/洞察/书轨/最近笔记', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var resumed = false;
    await tester.pumpWidget(
      _host(
        ReaderSpaceContent(
          featureItem: _item(
            'a',
            'The Art of Stillness',
            'Pico Iyer',
            progress: 0.64,
          ),
          railItems: [
            _item('b', 'Designing for Calm', 'John Maeda', progress: 0.38),
            _item('c', 'Norwegian Wood', 'Haruki Murakami'),
          ],
          notes: const [
            ReaderSpaceNote(
              annotationId: 'n1',
              itemId: 'a',
              quote: 'Attention is the rarest form of generosity.',
            ),
          ],
          bookTitles: const {'a': 'The Art of Stillness'},
          insightInProgress: 3,
          insightFinished: 2,
          dailyMinutes: [
            ReaderDailyMinutes(date: DateTime(2026, 11, 29), minutes: 36),
          ],
          onResume: (_) => resumed = true,
          onOpenItem: (_) {},
          onOpenBookshelf: () {},
        ),
      ),
    );

    // 特写：眉标 + 进度百分比 + 续读按钮。
    expect(find.text('CONTINUE READING'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    // 原型按钮文案是 tr("Continue")，不带「本章」。
    expect(find.text('Continue'), findsOneWidget);

    // 洞察摘要与原型一致：本周眉标、阅读动态标题、在读和已读完数量。
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('Reading activity'), findsOneWidget);
    expect(find.text('3 in progress · 2 finished'), findsOneWidget);

    // Activity：概览日分钟直接进入十四日柱图。
    expect(find.text('READING ACTIVITY'), findsOneWidget);
    expect(find.text('Last 14 days'), findsOneWidget);

    // 书轨：标题（纸封 + 标签行各一处）与作者。
    expect(find.text('Designing for Calm'), findsNWidgets(2));
    expect(find.text('John Maeda'), findsOneWidget);

    final sectionTitle = tester.widget<Text>(find.text('Recently read'));
    expect(sectionTitle.style?.fontSize, AppTypography.headlineSection);
    expect(sectionTitle.style?.fontWeight, FontWeight.w400);
    final authorLabel = tester.widget<Text>(find.text('John Maeda'));
    expect(authorLabel.style?.fontSize, AppTypography.labelSmall);

    // 最近笔记：引用 + 书名副文案（纸封/特写标题/笔记副文案共三处同名）。
    expect(
      find.text('"Attention is the rarest form of generosity."'),
      findsOneWidget,
    );
    expect(find.text('The Art of Stillness'), findsNWidgets(3));

    // 续读按钮回调。
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(resumed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('无续读条目时特写退让最近条目且不渲染进度', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var shelfOpened = false;
    await tester.pumpWidget(
      _host(
        ReaderSpaceContent(
          featureItem: _item('a', 'Norwegian Wood', 'Haruki Murakami'),
          railItems: const [],
          notes: const [],
          bookTitles: const {},
          insightInProgress: 0,
          insightFinished: 0,
          onResume: (_) {},
          onOpenItem: (_) {},
          onOpenBookshelf: () => shelfOpened = true,
        ),
      ),
    );

    // 特写标题与纸封书名同名（封面 + 拷贝各一处）。
    expect(find.text('Norwegian Wood'), findsNWidgets(2));
    // 无进度数据时不渲染百分比。
    expect(find.text('0%'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is OmniIcon && widget.icon == OmniIcons.sparkle,
      ),
      findsOneWidget,
    );
    // 书架小节和「View all」入口常驻，即使空书架也能进入完整书架。
    expect(find.text('Bookshelf'), findsOneWidget);
    expect(find.text('View all'), findsOneWidget);
    await tester.tap(find.text('View all'));
    await tester.pump();
    expect(shelfOpened, isTrue);
    expect(tester.takeException(), isNull);
  });
}
