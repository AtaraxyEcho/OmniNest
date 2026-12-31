import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/reader/domain/reader_category_normalizer.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

ReaderItem _item(
  String id,
  String title, {
  String itemType = 'EPUB',
  String contentKind = 'TEXT',
  String readerType = 'BOOK',
  List<String>? genres,
}) {
  return ReaderItem(
    id: id,
    title: title,
    itemType: itemType,
    contentKind: contentKind,
    readerType: readerType,
    genres: genres,
    updatedAt: DateTime(2026, 12, 29),
  );
}

void main() {
  group('ReaderCategoryNormalizer', () {
    test(
      'maps noisy LC headings and crowd tags into canonical categories only',
      () {
        final items = <ReaderItem>[
          _item(
            'war',
            'War and Peace',
            genres: const [
              '1801-1825--Fiction',
              'Historical fiction',
              'Napoleonic Wars',
              'War stories',
            ],
          ),
          _item(
            'three-body',
            '三体全集',
            genres: const ['三体', '刘慈欣', '科幻', '硬科幻', '国产', '地球往事三部曲'],
          ),
          _item('gushi', '故事新编', genres: const ['Literary Criticism', '名著']),
          _item(
            'csm',
            '电锯人',
            itemType: 'CBZ',
            contentKind: 'COMIC',
            genres: const ['周刊少年JUMP', '黑暗奇幻', '漫画'],
          ),
        ];

        final categories = collectReaderBookCategories(items);
        final keys = categories.map((c) => c.key).toList();
        final zhLabels =
            categories.map((c) => c.label(preferZh: true)).toList();

        expect(
          keys,
          equals(const [
            'literature',
            'fiction',
            'scifi_fantasy',
            'history_war',
            'comics_manga',
          ]),
        );
        expect(zhLabels, equals(const ['文学名著', '小说', '科幻奇幻', '历史军事', '漫画绘本']));
        // 任何原始书名/作者/期刊/年份主题词绝不泄漏到顶层分类。
        for (final noise in const [
          '1801-1825--Fiction',
          'Napoleonic Wars',
          'Literary Criticism',
          '三体',
          '刘慈欣',
          '周刊少年JUMP',
          '国产',
        ]) {
          expect(zhLabels, isNot(contains(noise)));
        }
      },
    );

    test(
      'hides redundant comics_manga category when scoped to comics type',
      () {
        final comic = _item(
          'csm',
          '电锯人',
          itemType: 'CBZ',
          contentKind: 'COMIC',
          genres: const ['漫画', '黑暗奇幻'],
        );
        final categories = collectReaderBookCategories([
          comic,
        ], excludeComicCategory: true);
        expect(categories.map((c) => c.key), equals(const ['scifi_fantasy']));
      },
    );

    test('matches canonical key and legacy raw genre string seamlessly', () {
      final scifiBook = _item('1', '三体', genres: const ['硬科幻']);
      final historyBook = _item('2', '南明史', genres: const ['古代史']);

      expect(matchesReaderCategoryFilter(scifiBook, 'scifi_fantasy'), isTrue);
      expect(matchesReaderCategoryFilter(scifiBook, '科幻'), isTrue);
      expect(matchesReaderCategoryFilter(scifiBook, 'history_war'), isFalse);
      expect(matchesReaderCategoryFilter(historyBook, 'history_war'), isTrue);
    });

    test('handles comic items with null genres without mutating const set', () {
      final comicWithoutGenres = _item(
        'comic-null-genres',
        'Untitled Manga',
        itemType: 'CBZ',
        contentKind: 'COMIC',
        readerType: 'COMIC',
        genres: null,
      );

      expect(comicWithoutGenres.isDisplayedAsComic, isTrue);
      expect(
        resolveReaderCategoryKeys(comicWithoutGenres),
        equals(const {'comics_manga'}),
      );
      expect(
        collectReaderBookCategories([comicWithoutGenres]).map((c) => c.key),
        equals(const ['comics_manga']),
      );
    });
  });
}
