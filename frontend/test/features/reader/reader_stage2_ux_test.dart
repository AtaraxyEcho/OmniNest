import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/features/reader/application/reader_notes_exporter_io.dart';
import 'package:omninest/features/reader/domain/comic_reader_display_settings.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_block_text.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_annotations.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_find_panel.dart';

void main() {
  group('Stage 2 — bookmarkAtPosition page-level & scroll isolation', () {
    ReaderBookmark bm(String id, String chapterId, int offset) {
      return ReaderBookmark(
        id: id,
        readerItemId: 'book-1',
        chapterId: chapterId,
        charOffset: offset,
        progressPercent: 0.25,
        createdAt: null,
      );
    }

    test('page mode isolates bookmarks per page range within same chapter', () {
      final page1Bm = bm('b1', 'ch1', 120);
      final page2Bm = bm('b2', 'ch1', 540);

      expect(
        bookmarkAtPosition(
          page1Bm,
          chapterId: 'ch1',
          charOffset: 100,
          rangeStartOffset: 0,
          rangeEndOffset: 400,
        ),
        isTrue,
      );
      expect(
        bookmarkAtPosition(
          page1Bm,
          chapterId: 'ch1',
          charOffset: 450,
          rangeStartOffset: 400,
          rangeEndOffset: 800,
        ),
        isFalse,
      );
      expect(
        bookmarkAtPosition(
          page2Bm,
          chapterId: 'ch1',
          charOffset: 450,
          rangeStartOffset: 400,
          rangeEndOffset: 800,
        ),
        isTrue,
      );
    });

    test(
      'scroll mode matches within offset tolerance and separates distant bookmarks',
      () {
        final topBm = bm('b1', 'ch1', 100);
        expect(
          bookmarkAtPosition(
            topBm,
            chapterId: 'ch1',
            charOffset: 180,
            scrollTolerance: 160,
          ),
          isTrue,
        );
        expect(
          bookmarkAtPosition(
            topBm,
            chapterId: 'ch1',
            charOffset: 1200,
            scrollTolerance: 160,
          ),
          isFalse,
        );
      },
    );
  });

  group(
    'Stage 2 — nested/overlapping annotations & CJK single-char search',
    () {
      test(
        'nested inner annotation is preserved inside outer annotation range',
        () {
          final block = ParagraphBlock(
            lines: [
              LineData(
                spans: [ReaderInlineSpan(text: 'ABCDEFGHIJ', startOffset: 0)],
              ),
            ],
          );
          final outer = ReaderAnnotation(
            id: 'outer',
            readerItemId: 'book-1',
            chapterId: 'ch1',
            startOffset: 0,
            endOffset: 10,
            color: '#FFE082',
            highlightText: 'ABCDEFGHIJ',
            createdAt: null,
          );
          final inner = ReaderAnnotation(
            id: 'inner',
            readerItemId: 'book-1',
            chapterId: 'ch1',
            startOffset: 3,
            endOffset: 7,
            color: '#84B4D8',
            highlightText: 'DEFG',
            createdAt: null,
          );

          final result = ReaderContentAnnotationProjector.apply(
            [block],
            [outer, inner],
          );
          final spans = (result.single as ParagraphBlock).lines.single.spans;
          expect(spans.map((s) => s.text).toList(), ['ABC', 'DEFG', 'HIJ']);
          expect(spans[0].annotation?.id, 'outer');
          expect(spans[1].annotation?.id, 'inner');
          expect(spans[2].annotation?.id, 'outer');
        },
      );

      test(
        'isValidBookSearchQuery allows 1-char CJK and rejects 1-char ASCII',
        () {
          expect(isValidBookSearchQuery('月'), isTrue);
          expect(isValidBookSearchQuery('光'), isTrue);
          expect(isValidBookSearchQuery('a'), isFalse);
          expect(isValidBookSearchQuery('1'), isFalse);
          expect(isValidBookSearchQuery('ai'), isTrue);
          expect(isValidBookSearchQuery('   '), isFalse);
        },
      );

      test('single-char CJK search highlights spans in projector', () {
        final block = ParagraphBlock(
          lines: [
            LineData(spans: [ReaderInlineSpan(text: '床前明月光', startOffset: 0)]),
          ],
        );
        final result = ReaderContentAnnotationProjector.apply(
          [block],
          const [],
          searchQuery: '月',
          searchHighlightColor: const Color(0xFFFFD54F),
        );
        final spans = (result.single as ParagraphBlock).lines.single.spans;
        expect(spans.map((s) => s.text).toList(), ['床前明', '月', '光']);
        expect(spans[1].backgroundColor, const Color(0xFFFFD54F));
      });
    },
  );

  group('Stage 2 — matchCorpusRange beyond 24 occurrences', () {
    test('finds closest occurrence past the 24th hit', () {
      final segments = List.generate(
        40,
        (i) => '目标词${i.toString().padLeft(2, '0')}，',
      );
      final text = segments.join();
      final block = ParagraphBlock(
        lines: [
          LineData(spans: [ReaderInlineSpan(text: text, startOffset: 0)]),
        ],
      );
      final corpus = ChapterSearchCorpus.fromBlocks([block]);
      final targetIndex = text.indexOf('目标词35');
      expect(targetIndex, greaterThan(0));

      final matched = matchCorpusRange(
        corpus,
        '目标词',
        anchorCharOffset: targetIndex,
      );
      expect(matched, isNotNull);
      expect(matched!.$1, targetIndex);
      expect(matched.$2, targetIndex + 3);
    });
  });

  group(
    'Stage 2 — comic spread threshold, completion & export sanitization',
    () {
      test(
        'supportsSpreadViewport unifies 600dp tablet and desktop thresholds',
        () {
          // Portrait 7-8" tablet (600x960)
          expect(
            ComicReaderDisplaySettings.supportsSpreadViewport(
              viewportWidth: 600,
              viewportHeight: 960,
            ),
            isTrue,
          );
          // Landscape tablet (1024x680)
          expect(
            ComicReaderDisplaySettings.supportsSpreadViewport(
              viewportWidth: 1024,
              viewportHeight: 680,
            ),
            isTrue,
          );
          // Short phone landscape (844x390)
          expect(
            ComicReaderDisplaySettings.supportsSpreadViewport(
              viewportWidth: 844,
              viewportHeight: 390,
            ),
            isFalse,
          );
          // Phone portrait (390x844)
          expect(
            ComicReaderDisplaySettings.supportsSpreadViewport(
              viewportWidth: 390,
              viewportHeight: 844,
            ),
            isFalse,
          );
          // Desktop window (960x640)
          expect(
            ComicReaderDisplaySettings.supportsSpreadViewport(
              viewportWidth: 960,
              viewportHeight: 640,
            ),
            isTrue,
          );
        },
      );

      test('isReaderProgressCompleted uses unified 90% threshold', () {
        expect(isReaderProgressCompleted(0.89), isFalse);
        expect(isReaderProgressCompleted(0.90), isTrue);
        expect(isReaderProgressCompleted(1.0), isTrue);
        expect(isReaderProgressCompleted(89.9), isFalse);
        expect(isReaderProgressCompleted(90.0), isTrue);
      });

      test(
        'sanitizeExportFileName removes Windows-illegal filename characters',
        () {
          expect(
            sanitizeExportFileName('三体: 死神永生 / 笔记?.md'),
            '三体_ 死神永生 _ 笔记_.md',
          );
          expect(sanitizeExportFileName('   ...  '), 'reader-notes.txt');
          expect(sanitizeExportFileName('a<b>c"d|e*f.txt'), 'a_b_c_d_e_f.txt');
        },
      );
    },
  );
}
