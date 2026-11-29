import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_activity_chart.dart';

ReaderItem _book(
  String id,
  String title, {
  String type = 'EPUB',
  double? progress,
  List<String>? genres,
  String? author,
}) => ReaderItem(
  id: id,
  title: title,
  itemType: type,
  updatedAt: DateTime(2026, 11, 29),
  progressPercent: progress,
  genres: genres,
  authorName: author,
);

void main() {
  test('书架筛选与排序只处理已加载窗口', () {
    final items = [
      _book('1', 'Zulu', progress: 0.2, genres: const ['科幻'], author: 'Ada'),
      _book('2', 'Alpha', type: 'PDF', progress: 1, genres: const ['历史']),
      _book('3', 'Beta', type: 'CBZ', progress: 0.8, genres: const ['科幻']),
    ];
    expect(
      filterReaderBookshelf(
        items,
        const ReaderBookshelfViewState(search: 'ADA', genre: '科幻'),
      ).map((item) => item.id),
      ['1'],
    );
    expect(
      filterReaderBookshelf(
        items,
        const ReaderBookshelfViewState(
          status: ReaderShelfStatus.inProgress,
          sort: ReaderShelfSort.title,
        ),
      ).map((item) => item.id),
      ['3', '1'],
    );
    expect(
      filterReaderBookshelf(
        items,
        const ReaderBookshelfViewState(status: ReaderShelfStatus.completed),
      ).map((item) => item.id),
      ['2'],
    );
  });

  test('十四日活动序列左侧补零并截取最近十四日', () {
    final days = [
      for (var index = 0; index < 20; index++)
        ReaderDailyMinutes(date: DateTime(2026, 11, index + 1), minutes: index),
    ];
    final padded = readerActivityDays(days.take(3));
    expect(padded, hasLength(14));
    expect(padded.take(11).every((day) => day.minutes == 0), isTrue);
    expect(padded.skip(11).map((day) => day.minutes), [0, 1, 2]);
    expect(
      readerActivityDays(days).map((day) => day.minutes),
      List.generate(14, (index) => index + 6),
    );
  });

  testWidgets('书架筛选偏好写入 SharedPreferences 并可恢复', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(readerBookshelfViewProvider.future);
    final controller = container.read(readerBookshelfViewProvider.notifier);
    await controller.setSearch('Dune');
    await controller.setStatus(ReaderShelfStatus.inProgress);
    await controller.setType('PDF');
    await controller.setGenre('科幻');
    await controller.setSort(ReaderShelfSort.title);
    await controller.toggleLayout(ReaderShelfLayout.grid);
    await controller.setType(null);
    await controller.setGenre(null);

    final restored = await ProviderContainer().read(
      readerBookshelfViewProvider.future,
    );
    expect(restored.search, 'Dune');
    expect(restored.status, ReaderShelfStatus.inProgress);
    expect(restored.type, isNull);
    expect(restored.genre, isNull);
    expect(restored.sort, ReaderShelfSort.title);
    expect(restored.layout, ReaderShelfLayout.list);
  });
}
