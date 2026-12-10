import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/application/reader_progress_sync_service.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 把书籍整体标为已读/未读。
///
/// 进度口径与服务端同步一致：已读落到末章、进度 100%，未读清空本地记录并回到首章。
/// 详情页动作排与「更多」面板共用这一条路径，避免两处各写一份同步逻辑。
Future<void> setReaderItemReadStatus(
  WidgetRef ref, {
  required ReaderItem item,
  required List<ReaderChapter> chapters,
  required bool completed,
}) async {
  final isPdf = item.itemType.toUpperCase() == 'PDF';
  final mode = item.isComic || isPdf ? 'page' : 'scroll';
  final chapterId =
      isPdf
          ? 'pdf'
          : (chapters.isEmpty
              ? null
              : (completed ? chapters.last.id : chapters.first.id));
  final now = DateTime.now().toUtc();
  await ref
      .read(readerProgressSyncServiceProvider)
      .sync(
        itemId: item.id,
        charOffset: 0,
        progressPercent: completed ? 1.0 : 0.0,
        readingMode: mode,
        chapterId: chapterId,
        clientUpdatedAt: now,
      );
  if (ReaderLocalProgress.isInitialized) {
    if (completed) {
      await ReaderLocalProgress.save(
        itemId: item.id,
        chapterProgress: 1.0,
        bookProgress: 1.0,
        mode: mode,
        chapterId: chapterId,
        updatedAt: now,
      );
    } else {
      await ReaderLocalProgress.clear(item.id);
    }
  }
  ref.invalidate(readerItemDetailProvider(item.id));
  ref.invalidate(readerCenterControllerProvider);
  ref.invalidate(readerBookshelfControllerProvider);
  ref.invalidate(readerStatsProvider);
}
