import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/reader/application/reader_analytics_providers.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 分面统计查询键：按展示类型、书架模式、书单和空间维度缓存服务端计数与 Top 24 标签。
class ReaderFacetsQuery {
  const ReaderFacetsQuery({
    this.readerType,
    this.bookshelfOnly = false,
    this.collectionId,
    this.spaceType,
  });

  final String? readerType;
  final bool bookshelfOnly;
  final String? collectionId;
  final String? spaceType;

  @override
  bool operator ==(Object other) {
    return other is ReaderFacetsQuery &&
        other.readerType == readerType &&
        other.bookshelfOnly == bookshelfOnly &&
        other.collectionId == collectionId &&
        other.spaceType == spaceType;
  }

  @override
  int get hashCode =>
      Object.hash(readerType, bookshelfOnly, collectionId, spaceType);
}

/// 书库/书架服务端分面统计 Provider。
final readerFacetsProvider = FutureProvider.autoDispose
    .family<ReaderFacets, ReaderFacetsQuery>((ref, query) async {
      ref.watch(sessionEpochProvider);
      ref.watch(readerCollectionsRevisionProvider);
      return ref
          .watch(readerApiProvider)
          .getFacets(
            readerType: query.readerType,
            bookshelfOnly: query.bookshelfOnly,
            collectionId: query.collectionId,
            spaceType: query.spaceType,
          );
    });

/// 书单/阅读状态组织变更版本号：触发分面统计与书单联动刷新。
final readerCollectionsRevisionProvider =
    NotifierProvider<ReaderCollectionsRevision, int>(
      ReaderCollectionsRevision.new,
    );

class ReaderCollectionsRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

/// 用户自定义书单控制器。
final readerCollectionsProvider =
    AsyncNotifierProvider<ReaderCollectionsController, List<ReaderCollection>>(
      ReaderCollectionsController.new,
    );

class ReaderCollectionsController
    extends AsyncNotifier<List<ReaderCollection>> {
  ReaderApi get _api => ref.read(readerApiProvider);

  @override
  Future<List<ReaderCollection>> build() async {
    ref.watch(sessionEpochProvider);
    try {
      return await _api.listCollections();
    } on Object {
      return const <ReaderCollection>[];
    }
  }

  Future<void> refresh() async {
    final fresh = await _api.listCollections();
    if (!ref.mounted) return;
    state = AsyncData(fresh);
  }

  Future<ReaderCollection> createCollection({
    required String name,
    String? description,
    String? icon,
    String? accentColor,
    bool pinned = false,
  }) async {
    final created = await _api.createCollection(
      name: name,
      description: description,
      icon: icon,
      accentColor: accentColor,
      pinned: pinned,
    );
    if (!ref.mounted) return created;
    await refresh();
    if (!ref.mounted) return created;
    ref.read(readerCollectionsRevisionProvider.notifier).bump();
    return created;
  }

  Future<ReaderCollection> updateCollection(
    String collectionId, {
    String? name,
    String? description,
    String? icon,
    String? accentColor,
    int? sortOrder,
    bool? pinned,
  }) async {
    final updated = await _api.updateCollection(
      collectionId,
      name: name,
      description: description,
      icon: icon,
      accentColor: accentColor,
      sortOrder: sortOrder,
      pinned: pinned,
    );
    if (!ref.mounted) return updated;
    await refresh();
    if (!ref.mounted) return updated;
    ref.read(readerCollectionsRevisionProvider.notifier).bump();
    return updated;
  }

  Future<void> deleteCollection(String collectionId) async {
    await _api.deleteCollection(collectionId);
    if (!ref.mounted) return;
    await refresh();
    if (!ref.mounted) return;
    ref.read(readerCollectionsRevisionProvider.notifier).bump();
    if (ref.exists(readerBookshelfControllerProvider)) {
      ref
          .read(readerBookshelfControllerProvider.notifier)
          .clearCollectionIfMatches(collectionId);
    }
    if (ref.exists(readerCenterControllerProvider)) {
      final center = ref.read(readerCenterControllerProvider).asData?.value;
      if (center?.collectionId == collectionId) {
        ref
            .read(readerCenterControllerProvider.notifier)
            .applyServerQuery(collectionId: null, updateCollectionId: true);
      }
    }
    ref.invalidate(readerCenterControllerProvider);
    ref.invalidate(readerBookshelfControllerProvider);
  }

  Future<int> addItems(String collectionId, List<String> itemIds) async {
    final added = await _api.addItemsToCollection(collectionId, itemIds);
    if (!ref.mounted) return added;
    await refresh();
    if (!ref.mounted) return added;
    _invalidateRelated(itemIds);
    return added;
  }

  Future<void> removeItems(String collectionId, List<String> itemIds) async {
    await _api.removeItemsFromCollection(collectionId, itemIds);
    if (!ref.mounted) return;
    await refresh();
    if (!ref.mounted) return;
    _invalidateRelated(itemIds);
  }

  void _invalidateRelated(Iterable<String> itemIds) {
    if (!ref.mounted) return;
    ref.read(readerCollectionsRevisionProvider.notifier).bump();
    for (final id in itemIds) {
      ref.invalidate(readerItemDetailProvider(id));
    }
    unawaited(ref.read(readerCenterControllerProvider.notifier).refresh());
    ref.read(readerBookshelfRevisionProvider.notifier).bump();
  }
}

/// 统一显式状态与批量操作辅助服务。
final readerOrganizationActionsProvider = Provider<ReaderOrganizationActions>(
  ReaderOrganizationActions.new,
);

class ReaderOrganizationActions {
  const ReaderOrganizationActions(this._ref);

  final Ref _ref;

  ReaderApi get _api => _ref.read(readerApiProvider);

  /// 显式设置单书阅读状态（UNREAD / READING / COMPLETED）。
  Future<ReaderProgress?> setReadingStatus(
    String itemId, {
    required String readingStatus,
    bool resetProgress = false,
  }) async {
    final progress = await _api.updateReadingStatus(
      itemId,
      readingStatus: readingStatus,
      resetProgress: resetProgress,
    );
    _invalidateAfterMutation(<String>[itemId]);
    return progress;
  }

  /// 执行批量操作并统一刷新受影响的书库、书架、书单与统计缓存。
  Future<ReaderBatchResult> executeBatch({
    required ReaderBatchAction action,
    required List<String> itemIds,
    String? readingStatus,
    bool? resetProgress,
    String? collectionId,
    bool? deleteSourceFiles,
  }) async {
    final result = await _api.batchExecute(
      action: action,
      itemIds: itemIds,
      readingStatus: readingStatus,
      resetProgress: resetProgress,
      collectionId: collectionId,
      deleteSourceFiles: deleteSourceFiles,
    );
    _invalidateAfterMutation(result.succeededIds);
    if (action == ReaderBatchAction.addToCollection ||
        action == ReaderBatchAction.removeFromCollection ||
        action == ReaderBatchAction.delete) {
      unawaited(
        _ref
            .read(readerCollectionsProvider.notifier)
            .refresh()
            .catchError((Object _) {}),
      );
    }
    return result;
  }

  void _invalidateAfterMutation(Iterable<String> itemIds) {
    _ref.read(readerCollectionsRevisionProvider.notifier).bump();
    _ref.read(readerBookshelfRevisionProvider.notifier).bump();
    for (final id in itemIds) {
      _ref.invalidate(readerItemDetailProvider(id));
    }
    _ref.invalidate(readerDashboardProvider);
    _ref.invalidate(readerStatsProvider);
    _ref.invalidate(readerStatsOverviewProvider);
    _ref.invalidate(readerReadingGoalsProvider);
    _ref.invalidate(readerHeatmapProvider);
    _ref.invalidate(readerSeriesListProvider);
    _ref.invalidate(readerSeriesDetailProvider);
    unawaited(
      _ref
          .read(readerCenterControllerProvider.notifier)
          .refresh()
          .catchError((Object _) {}),
    );
  }
}
