import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

void main() {
  group('Reader Phase A organization models & status rules', () {
    test(
      'ReaderReadingStatus normalizes pure 3-state values and 90% fallback',
      () {
        expect(
          ReaderReadingStatus.normalize('COMPLETED'),
          ReaderReadingStatus.completed,
        );
        expect(
          ReaderReadingStatus.normalize('reading'),
          ReaderReadingStatus.reading,
        );
        expect(
          ReaderReadingStatus.normalize('unread'),
          ReaderReadingStatus.unread,
        );
        // 忽略未知历史值并回退到进度推导
        expect(
          ReaderReadingStatus.normalize('ON_HOLD', progressPercent: 0.5),
          ReaderReadingStatus.reading,
        );
        expect(
          ReaderReadingStatus.normalize(null, progressPercent: 0.90),
          ReaderReadingStatus.completed,
        );
        expect(
          ReaderReadingStatus.normalize(null, progressPercent: 0.0),
          ReaderReadingStatus.unread,
        );
      },
    );

    test(
      'ReaderItem.fromJson parses explicit status, lock flag, and collectionIds',
      () {
        final item = ReaderItem.fromJson(<String, dynamic>{
          'id': 'item-1',
          'title': '三体',
          'itemType': 'EPUB',
          'progressPercent': 0.25,
          'readingStatus': 'COMPLETED',
          'statusManual': true,
          'completedAt': '2026-12-30T10:00:00Z',
          'lastReadAt': '2026-12-30T09:30:00Z',
          'collectionIds': <String>['col-1', 'col-2'],
        });

        expect(item.effectiveReadingStatus, ReaderReadingStatus.completed);
        expect(item.isCompleted, isTrue);
        expect(item.isReading, isFalse);
        expect(item.statusManual, isTrue);
        expect(item.completedAt, isNotNull);
        expect(item.lastReadAt, isNotNull);
        expect(item.collectionIds, <String>['col-1', 'col-2']);
      },
    );

    test(
      'ReaderCollection, ReaderFacets, and ReaderBatchResult deserialize cleanly',
      () {
        final collection = ReaderCollection.fromJson(<String, dynamic>{
          'id': 'col-1',
          'name': '科幻必读',
          'description': '硬科幻清单',
          'pinned': true,
          'itemCount': 7,
          'previewCoverUrls': <String>['/api/v1/reader/items/1/cover'],
        });
        expect(collection.name, '科幻必读');
        expect(collection.pinned, isTrue);
        expect(collection.itemCount, 7);
        expect(collection.previewCoverUrls, hasLength(1));

        final facets = ReaderFacets.fromJson(<String, dynamic>{
          'allCount': 20,
          'unreadCount': 10,
          'readingCount': 6,
          'completedCount': 4,
          'genres': <Map<String, dynamic>>[
            <String, dynamic>{'label': '科幻', 'count': 5},
          ],
        });
        expect(facets.allCount, 20);
        expect(facets.completedCount, 4);
        expect(facets.genres.single.label, '科幻');

        final batch = ReaderBatchResult.fromJson(<String, dynamic>{
          'action': 'ADD_TO_COLLECTION',
          'succeededIds': <String>['item-1'],
          'failedItems': <Map<String, dynamic>>[
            <String, dynamic>{'itemId': 'item-2', 'reason': '无权访问'},
          ],
        });
        expect(batch.succeededIds, <String>['item-1']);
        expect(batch.hasFailures, isTrue);
        expect(batch.failedItems.single.reason, '无权访问');
      },
    );

    test(
      'filterReaderBookshelf honors explicit readingStatus over raw progressPercent',
      () {
        final manuallyCompleted = ReaderItem(
          id: 'manual-done',
          title: '手动已读完',
          itemType: 'EPUB',
          updatedAt: DateTime(2026, 12, 30),
          progressPercent: 0.20,
          readingStatus: ReaderReadingStatus.completed,
          statusManual: true,
        );
        final manuallyUnread = ReaderItem(
          id: 'manual-unread',
          title: '手动未读',
          itemType: 'EPUB',
          updatedAt: DateTime(2026, 12, 30),
          progressPercent: 0.40,
          readingStatus: ReaderReadingStatus.unread,
          statusManual: true,
        );
        final inProgress = ReaderItem(
          id: 'reading-1',
          title: '正在阅读',
          itemType: 'EPUB',
          updatedAt: DateTime(2026, 12, 30),
          progressPercent: 0.35,
          readingStatus: ReaderReadingStatus.reading,
        );
        final all = <ReaderItem>[manuallyCompleted, manuallyUnread, inProgress];

        expect(
          filterReaderBookshelf(
            all,
            const ReaderBookshelfViewState(status: ReaderShelfStatus.completed),
          ).map((e) => e.id),
          <String>['manual-done'],
        );
        expect(
          filterReaderBookshelf(
            all,
            const ReaderBookshelfViewState(status: ReaderShelfStatus.unread),
          ).map((e) => e.id),
          <String>['manual-unread'],
        );
        expect(
          filterReaderBookshelf(
            all,
            const ReaderBookshelfViewState(
              status: ReaderShelfStatus.inProgress,
            ),
          ).map((e) => e.id),
          <String>['reading-1'],
        );
      },
    );
  });
}
