import 'dart:ui' show TextAlign;

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/reader/domain/comic_reader_display_settings.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_handler.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_html_parser.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_tts_controls.dart';

void main() {
  group('Stage 3 — Sentence-chunked TTS engine', () {
    test('splits CJK and English prose into bounded sentence chunks', () {
      const text = '第一句话很短。第二句话也不长！Hello world. Second sentence?';
      final chunks = splitTtsSentences(text);
      expect(chunks.length, 4);
      expect(chunks[0].text, '第一句话很短。');
      expect(chunks[1].text, '第二句话也不长！');
      expect(chunks[2].text, 'Hello world.');
      expect(chunks[3].text, 'Second sentence?');
      for (final chunk in chunks) {
        expect(text.substring(chunk.startOffset, chunk.endOffset), chunk.text);
      }
    });

    test('sub-splits ultra-long paragraphs safely below maxChunkChars', () {
      final longClause = List.generate(40, (i) => '这是一段没有句号的超长文本第$i节，').join();
      final chunks = splitTtsSentences(longClause, maxChunkChars: 200);
      expect(chunks.length, greaterThan(2));
      for (final chunk in chunks) {
        expect(chunk.text.length, lessThanOrEqualTo(200));
      }
    });

    test('normalizes speech rate per platform', () {
      expect(
        normalizeTtsSpeechRate(
          1.0,
          platform: TargetPlatform.android,
          isWebOverride: false,
        ),
        closeTo(0.5, 0.001),
      );
      expect(
        normalizeTtsSpeechRate(
          2.0,
          platform: TargetPlatform.iOS,
          isWebOverride: false,
        ),
        closeTo(1.0, 0.001),
      );
      expect(
        normalizeTtsSpeechRate(
          1.5,
          platform: TargetPlatform.windows,
          isWebOverride: false,
        ),
        closeTo(1.5, 0.001),
      );
      expect(
        normalizeTtsSpeechRate(
          1.5,
          platform: TargetPlatform.android,
          isWebOverride: true,
        ),
        closeTo(1.5, 0.001),
      );
    });
  });

  group('Stage 3 — Comic coverOffset (Shift Spread +1) persistence', () {
    test('persists and merges per-item coverOffset cleanly', () {
      final settings = const ComicReaderDisplaySettings(
        readingMode: 'book',
        dualPage: true,
        coverOffset: true,
      );
      final merged = mergeComicReaderPreferences(
        current: const {
          'comicCoverOffsetByItem': {'other-item': true},
        },
        appliedDisplaySettings: settings,
        itemId: 'comic-1',
      );
      final restored = ComicReaderDisplaySettings.fromPreferences(
        merged,
        defaultReadingMode: 'page',
        itemId: 'comic-1',
      );
      final restoredOther = ComicReaderDisplaySettings.fromPreferences(
        merged,
        defaultReadingMode: 'page',
        itemId: 'other-item',
      );
      expect(restored.coverOffset, isTrue);
      expect(restoredOther.coverOffset, isTrue);
    });
  });

  group('Stage 3 — Smart overlapping highlight union merge', () {
    test(
      'expands union range and preserves prefix/suffix for same color & style',
      () {
        final existing = ReaderAnnotation(
          id: 'a1',
          readerItemId: 'book-1',
          chapterId: 'ch1',
          startOffset: 0,
          endOffset: 10,
          color: '#FFE082',
          style: 'highlight',
          highlightText: '0123456789',
          createdAt: null,
        );
        final merged = mergeOverlappingHighlightSpan(
          selectedText: '56789ABCDE',
          startOffset: 5,
          endOffset: 15,
          color: '#FFE082',
          style: 'highlight',
          overlapping: [existing],
        );
        expect(merged.startOffset, 0);
        expect(merged.endOffset, 15);
        expect(merged.highlightText, '0123456789ABCDE');
      },
    );

    test(
      'does not expand range when user explicitly changes highlight color',
      () {
        final existing = ReaderAnnotation(
          id: 'a1',
          readerItemId: 'book-1',
          chapterId: 'ch1',
          startOffset: 0,
          endOffset: 10,
          color: '#FFE082',
          style: 'highlight',
          highlightText: '0123456789',
          createdAt: null,
        );
        final merged = mergeOverlappingHighlightSpan(
          selectedText: '56789ABCDE',
          startOffset: 5,
          endOffset: 15,
          color: '#84B4D8',
          style: 'highlight',
          overlapping: [existing],
        );
        expect(merged.startOffset, 5);
        expect(merged.endOffset, 15);
        expect(merged.highlightText, '56789ABCDE');
      },
    );
  });

  group('Stage 3 — HTML typography (display:none, ruby/rt, pre left align)', () {
    test(
      'skips inline display:none, CSS display:none, and hidden elements',
      () {
        const html = '''
        <style>.sr-only { display: none; }</style>
        <p>可见正文<span style="display:none">隐藏页码</span><span class="sr-only">隐藏注</span></p>
        <div hidden>整块隐藏</div>
      ''';
        final blocks = parseBlocks(html);
        final fullText =
            blocks
                .whereType<ParagraphBlock>()
                .expand((b) => b.lines)
                .expand((l) => l.spans)
                .map((s) => s.text)
                .join();
        expect(fullText, contains('可见正文'));
        expect(fullText, isNot(contains('隐藏页码')));
        expect(fullText, isNot(contains('隐藏注')));
        expect(fullText, isNot(contains('整块隐藏')));
      },
    );

    test(
      'renders ruby/rt cleanly as parenthesized annotation without duplicate rp',
      () {
        const html = '<p><ruby>漢字<rp>(</rp><rt>かんじ</rt><rp>)</rp></ruby>测试</p>';
        final blocks = parseBlocks(html);
        final spans =
            blocks
                .whereType<ParagraphBlock>()
                .expand((b) => b.lines)
                .expand((l) => l.spans)
                .toList();
        final combined = spans.map((s) => s.text).join();
        expect(combined, '漢字(かんじ)测试');
        expect(
          spans.any((s) => s.text == '(かんじ)' && s.bookFontSizeScale == 0.72),
          isTrue,
        );
      },
    );

    test('keeps pre blocks left-aligned and separate from adjacent prose', () {
      const html = '<p>前文段落</p><pre>const x = 1;\n  return x;</pre><p>后文段落</p>';
      final blocks = parseBlocks(html);
      final preBlocks =
          blocks
              .whereType<ParagraphBlock>()
              .where((b) => b.lines.any((l) => l.spans.any((s) => s.isCode)))
              .toList();
      expect(preBlocks, hasLength(1));
      expect(preBlocks.single.style?.textAlign, TextAlign.left);
    });
  });
}
