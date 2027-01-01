import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/domain/parsed_book.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_opds_and_duplicates_section.dart';
import 'package:omninest/features/reader/reader_dashboard.dart';

import '../../app/desktop/desktop_test_harness.dart';

class _SeededOpdsController extends ReaderOpdsOverviewController {
  @override
  Future<ReaderOpdsOverview> build() async => ReaderOpdsOverview(
    enabled: true,
    pageSize: 50,
    tokens: [
      ReaderOpdsToken(
        id: 'tok-1',
        label: 'KOReader Kindle',
        tokenPrefix: 'on_opds_abc12345',
        createdAt: DateTime(2026, 12, 30),
      ),
    ],
  );
}

class _SeededDuplicatesController extends ReaderDuplicatesController {
  @override
  Future<List<ReaderDuplicateGroup>> build() async => const [
    ReaderDuplicateGroup(
      groupKey: 'isbn:9787536692930',
      matchReason: 'ISBN',
      displayLabel: '三体 (ISBN 9787536692930)',
      items: [
        ReaderDuplicateCandidate(
          itemId: 'item-epub',
          title: '三体',
          authorName: '刘慈欣',
          itemType: 'EPUB',
          contentKind: 'TEXT',
          spaceType: 'PERSONAL',
          fileSizeBytes: 2 * 1024 * 1024,
          progressPercent: 45,
          readingStatus: 'READING',
          annotationCount: 5,
          bookmarkCount: 2,
        ),
        ReaderDuplicateCandidate(
          itemId: 'item-pdf',
          title: '三体（扫描版）',
          authorName: '刘慈欣',
          itemType: 'PDF',
          contentKind: 'TEXT',
          spaceType: 'PERSONAL',
          fileSizeBytes: 18 * 1024 * 1024,
          progressPercent: 0,
          readingStatus: 'UNREAD',
          annotationCount: 0,
          bookmarkCount: 0,
        ),
      ],
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase C models & extended formats', () {
    test('canReuseParsedBookMetadata and cache keys support MD/MOBI/AZW3', () {
      const ch = ParsedChapter(
        number: 1,
        title: 'Chapter 1',
        chapterKey: 'chapter_0',
        xhtmlContent: '',
        charCount: 1200,
      );
      const book = ParsedBook(chapters: [ch]);
      expect(canReuseParsedBookMetadata('MD', book), isTrue);
      expect(canReuseParsedBookMetadata('MOBI', book), isTrue);
      expect(canReuseParsedBookMetadata('AZW3', book), isTrue);
      expect(readerChapterCacheKey(ch), equals('derived/chapter_0.xhtml'));
    });

    test('ReaderOpdsOverview and ReaderDuplicateGroup JSON parsing', () {
      final overview = ReaderOpdsOverview.fromJson({
        'enabled': true,
        'pageSize': 40,
        'opdsV12Path': '/api/v1/reader/opds/v1.2',
        'opdsV20Path': '/api/v1/reader/opds/v2',
        'tokens': [
          {
            'id': 't-1',
            'label': 'Panels iPad',
            'tokenPrefix': 'on_opds_12345678',
          },
        ],
      });
      expect(overview.enabled, isTrue);
      expect(overview.tokens.single.label, equals('Panels iPad'));

      final merge = ReaderDuplicateMergeResult.fromJson({
        'keepItemId': 'k-1',
        'removedItemIds': ['r-1', 'r-2'],
        'migratedAnnotations': 4,
        'migratedBookmarks': 1,
        'migratedCollections': 2,
      });
      expect(merge.removedItemIds.length, equals(2));
      expect(merge.migratedAnnotations, equals(4));
    });
  });

  group('Phase C admin widgets', () {
    testWidgets(
      'ReaderOpdsTokensSection & ReaderDuplicatesSection render cleanly',
      (tester) async {
        tester.view.physicalSize = kDesktopViewport;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ...desktopSeedOverrides(),
              readerOpdsOverviewProvider.overrideWith(
                _SeededOpdsController.new,
              ),
              readerDuplicatesProvider.overrideWith(
                _SeededDuplicatesController.new,
              ),
            ],
            child: wrapDesktop(
              const DesktopShellScope(
                hosted: true,
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      ReaderOpdsTokensSection(isDesktop: true),
                      SizedBox(height: 24),
                      ReaderDuplicatesSection(isDesktop: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
        expect(find.text('KOReader Kindle'), findsOneWidget);
        expect(find.textContaining('/api/v1/reader/opds/v1.2'), findsOneWidget);
        expect(find.text('三体 (ISBN 9787536692930)'), findsOneWidget);
        expect(find.text('Keep Selected & Merge'), findsOneWidget);
      },
    );
  });
}
