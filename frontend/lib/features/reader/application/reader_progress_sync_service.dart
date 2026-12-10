import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/data/reader_sync_queue.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 阅读进度远端同步与离线降级服务。
class ReaderProgressSyncService {
  const ReaderProgressSyncService(this._api);

  final ReaderApi _api;

  /// 标记单本已读，同时更新本机续读快照，保持离线时详情状态一致。
  Future<void> markRead(ReaderItem item) => _setProgress(item, progress: 1);

  /// 重置单本为未读，同时清零本机续读快照。
  Future<void> markUnread(ReaderItem item) => _setProgress(item, progress: 0);

  Future<void> _setProgress(ReaderItem item, {required double progress}) async {
    final now = DateTime.now().toUtc();
    final isPdf = item.itemType.toUpperCase() == 'PDF';
    final mode = item.isComic || isPdf ? 'page' : 'scroll';
    final chapterId = isPdf ? 'pdf' : null;
    await sync(
      itemId: item.id,
      charOffset: 0,
      progressPercent: progress,
      readingMode: mode,
      chapterId: chapterId,
      clientUpdatedAt: now,
    );
    if (ReaderLocalProgress.isInitialized) {
      await ReaderLocalProgress.save(
        itemId: item.id,
        chapterProgress: progress,
        bookProgress: progress,
        mode: mode,
        chapterId: chapterId,
        updatedAt: now,
      );
    }
  }

  /// 同步阅读进度，远端失败时写入离线队列。
  Future<void> sync({
    required String itemId,
    required int charOffset,
    required double progressPercent,
    required String readingMode,
    String? chapterId,
    String? pageId,
    int? pageIndex,
    String? pageFingerprint,
    String? sourceId,
    int? sourcePageIndex,
    String? catalogKey,
    int? manifestVersion,
    double? intraPageOffset,
    DateTime? clientUpdatedAt,
  }) async {
    try {
      await _api.updateProgress(
        itemId: itemId,
        charOffset: charOffset,
        progressPercent: progressPercent,
        readingMode: readingMode,
        chapterId: chapterId,
        pageId: pageId,
        pageIndex: pageIndex,
        pageFingerprint: pageFingerprint,
        sourceId: sourceId,
        sourcePageIndex: sourcePageIndex,
        catalogKey: catalogKey,
        manifestVersion: manifestVersion,
        intraPageOffset: intraPageOffset,
        clientUpdatedAt: clientUpdatedAt,
      );
      // 在线直传绕过了队列：同书积压的、记录时刻不晚于本次的进度行必须一并作废，
      // 否则下一轮 flush 会把更旧的位置再发一次。带更新时刻的行由围栏拒绝，
      // 这里同样不删。
      await ReaderSyncQueue.clearSupersededProgress(
        itemId,
        reportedAt: clientUpdatedAt,
      );
    } on Exception {
      await ReaderSyncQueue.enqueueProgress(
        itemId: itemId,
        charOffset: charOffset,
        progressPercent: progressPercent,
        readingMode: readingMode,
        chapterId: chapterId,
        pageId: pageId,
        pageIndex: pageIndex,
        pageFingerprint: pageFingerprint,
        sourceId: sourceId,
        sourcePageIndex: sourcePageIndex,
        catalogKey: catalogKey,
        manifestVersion: manifestVersion,
        intraPageOffset: intraPageOffset,
        clientUpdatedAt: clientUpdatedAt,
      );
    }
  }
}

/// 阅读进度同步服务 Provider。
final readerProgressSyncServiceProvider = Provider<ReaderProgressSyncService>((
  ref,
) {
  return ReaderProgressSyncService(ref.read(readerApiProvider));
});
