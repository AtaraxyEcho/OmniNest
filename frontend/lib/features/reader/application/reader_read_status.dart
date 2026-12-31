import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/reader/application/reader_collections_controller.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 显式设定单书阅读状态（纯 3 态：UNREAD / READING / COMPLETED）。
///
/// 走服务端用户级状态接口，共享空间成员状态彼此隔离；设为 COMPLETED 时自动开启
/// status_manual 防止回翻参考页误降级，设为 UNREAD 可选清零阅读进度。
Future<void> setReaderItemReadingStatus(
  WidgetRef ref, {
  required ReaderItem item,
  required String readingStatus,
  bool resetProgress = false,
  List<ReaderChapter> chapters = const <ReaderChapter>[],
}) async {
  final normalized = ReaderReadingStatus.normalize(readingStatus);
  await ref
      .read(readerOrganizationActionsProvider)
      .setReadingStatus(
        item.id,
        readingStatus: normalized,
        resetProgress: resetProgress,
      );
  if (ReaderLocalProgress.isInitialized) {
    final isPdf = item.itemType.toUpperCase() == 'PDF';
    final mode = item.isComic || isPdf ? 'page' : 'scroll';
    final now = DateTime.now().toUtc();
    if (normalized == ReaderReadingStatus.completed) {
      final chapterId =
          isPdf ? 'pdf' : (chapters.isEmpty ? null : chapters.last.id);
      await ReaderLocalProgress.save(
        itemId: item.id,
        chapterProgress: 1.0,
        bookProgress: 1.0,
        mode: mode,
        chapterId: chapterId,
        updatedAt: now,
      );
    } else if (normalized == ReaderReadingStatus.unread && resetProgress) {
      await ReaderLocalProgress.clear(item.id);
    }
  }
}

/// 兼容旧入口：把书籍整体标为已读/未读。
Future<void> setReaderItemReadStatus(
  WidgetRef ref, {
  required ReaderItem item,
  required List<ReaderChapter> chapters,
  required bool completed,
}) async {
  await setReaderItemReadingStatus(
    ref,
    item: item,
    readingStatus:
        completed ? ReaderReadingStatus.completed : ReaderReadingStatus.unread,
    resetProgress: !completed,
    chapters: chapters,
  );
}
