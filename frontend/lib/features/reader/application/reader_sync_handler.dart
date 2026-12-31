import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/realtime/realtime_models.dart';
import 'package:omninest/core/realtime/realtime_scope_handler.dart';
import 'package:omninest/features/reader/application/reader_analytics_providers.dart';
import 'package:omninest/features/reader/application/reader_collections_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';

/// 阅读作用域实时失效刷新处理器。
class ReaderSyncHandler implements RealtimeScopeHandler {
  ReaderSyncHandler(this.ref);

  final Ref ref;
  final RealtimeRevisionTracker _auxiliaryRevisions = RealtimeRevisionTracker();

  @override
  RealtimeScope get scope => RealtimeScope.reader;

  @override
  bool appliesTo(RealtimeInvalidation invalidation) => true;

  @override
  Future<bool> refresh(List<RealtimeInvalidation> invalidations) async {
    final auxiliary = _auxiliaryRevisions.pending(invalidations);
    final refreshes = <Future<Object?>>[];
    if (auxiliary.isNotEmpty) {
      ref.read(readerCollectionsRevisionProvider.notifier).bump();
      ref.read(readerBookshelfRevisionProvider.notifier).bump();
      if (ref.exists(readerCollectionsProvider)) {
        refreshes.add(ref.refresh(readerCollectionsProvider.future));
      }
    }
    if (auxiliary.isNotEmpty && ref.exists(readerDashboardProvider)) {
      refreshes.add(ref.refresh(readerDashboardProvider.future));
    }
    if (auxiliary.isNotEmpty && ref.exists(readerStatsProvider)) {
      refreshes.add(ref.refresh(readerStatsProvider.future));
    }
    if (auxiliary.isNotEmpty && ref.exists(readerStatsOverviewProvider)) {
      refreshes.add(ref.refresh(readerStatsOverviewProvider.future));
    }
    if (auxiliary.isNotEmpty) {
      if (ref.exists(readerReadingGoalsProvider)) {
        refreshes.add(ref.refresh(readerReadingGoalsProvider.future));
      }
      ref.invalidate(readerHeatmapProvider);
      ref.invalidate(readerSeriesListProvider);
      ref.invalidate(readerSeriesDetailProvider);
    }
    for (final invalidation in auxiliary) {
      final resourceId = invalidation.resourceId;
      if (resourceId == null) continue;
      final detail = readerItemDetailProvider(resourceId);
      if (ref.exists(detail)) {
        refreshes.add(ref.refresh(detail.future));
      }
      final annotations = readerItemAnnotationsProvider(resourceId);
      if (ref.exists(annotations)) {
        refreshes.add(ref.refresh(annotations.future));
      }
      final bookmarks = readerItemBookmarksProvider(resourceId);
      if (ref.exists(bookmarks)) {
        refreshes.add(ref.refresh(bookmarks.future));
      }
    }
    await Future.wait(refreshes);
    _auxiliaryRevisions.markCompleted(auxiliary);
    // 阅读模块未激活时直接消费失效记录，首次打开自取最新。
    if (!ref.exists(readerCenterControllerProvider)) return true;
    await ref.read(readerCenterControllerProvider.future);
    await ref
        .read(readerCenterControllerProvider.notifier)
        .refreshForRealtime();
    _auxiliaryRevisions.clear(invalidations);
    return true;
  }
}
