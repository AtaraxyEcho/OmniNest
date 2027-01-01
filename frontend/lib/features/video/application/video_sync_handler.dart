import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/realtime/realtime_models.dart';
import 'package:omninest/core/realtime/realtime_scope_handler.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_watchlist_controller.dart';

/// 影视作用域实时失效刷新处理器。
class VideoSyncHandler implements RealtimeScopeHandler {
  VideoSyncHandler(this.ref);

  final Ref ref;
  final RealtimeRevisionTracker _auxiliaryRevisions = RealtimeRevisionTracker();

  @override
  RealtimeScope get scope => RealtimeScope.video;

  @override
  bool appliesTo(RealtimeInvalidation invalidation) => true;

  @override
  Future<bool> refresh(List<RealtimeInvalidation> invalidations) async {
    final watchlistChanged = invalidations.any(
      (invalidation) => invalidation.resourceType == 'VIDEO_COLLECTION',
    );
    if (watchlistChanged && ref.exists(movieWatchlistProvider)) {
      ref.invalidate(movieWatchlistProvider);
    }
    final auxiliary = _auxiliaryRevisions.pending(invalidations);
    final refreshes = <Future<Object?>>[];
    if (auxiliary.isNotEmpty && ref.exists(movieDashboardProvider)) {
      refreshes.add(ref.refresh(movieDashboardProvider.future));
    }
    if (auxiliary.isNotEmpty) {
      // ref.refresh 会同步触发 onDispose 从原 Set 移除元素，遍历前必须快照避免 ConcurrentModificationError。
      for (final key in ref.read(activeMovieSeasonKeysProvider).toList()) {
        final season = movieSeasonDetailProvider(key);
        if (ref.exists(season)) {
          refreshes.add(ref.refresh(season.future));
        }
      }
    }
    for (final invalidation in auxiliary) {
      final resourceId = invalidation.resourceId;
      if (resourceId == null) continue;
      _refreshMountedDetails(resourceId, refreshes);
    }
    if (auxiliary.any(
      (invalidation) => invalidation.resourceType == 'VIDEO_ITEM',
    )) {
      for (final itemId in ref.read(activeMovieFileIdsProvider).toList()) {
        final files = movieItemFilesProvider(itemId);
        if (ref.exists(files)) {
          refreshes.add(ref.refresh(files.future));
        }
      }
    }
    // 库源配置变更（VIDEO_LIBRARY 事件）时刷新挂载中的库源列表；
    // 该 provider 为 autoDispose，仅在存储管理界面打开期间存在。
    final librarySourcesChanged = auxiliary.any(
      (invalidation) => invalidation.resourceType == 'VIDEO_LIBRARY',
    );
    if (librarySourcesChanged && ref.exists(videoLibrarySourcesProvider)) {
      refreshes.add(ref.refresh(videoLibrarySourcesProvider.future));
    }
    await Future.wait(refreshes);
    _auxiliaryRevisions.markCompleted(auxiliary);
    // 影视中心从未激活时无状态可刷，首次打开自取最新数据。
    if (!ref.exists(movieCenterControllerProvider)) return true;
    await ref.read(movieCenterControllerProvider.future);
    await ref.read(movieCenterControllerProvider.notifier).refreshForRealtime();
    _auxiliaryRevisions.clear(invalidations);
    return true;
  }

  void _refreshMountedDetails(
    String resourceId,
    List<Future<Object?>> refreshes,
  ) {
    final detail = movieDetailProvider(resourceId);
    if (ref.exists(detail)) {
      refreshes.add(ref.refresh(detail.future));
    }
    final versions = movieVersionsProvider(resourceId);
    if (ref.exists(versions)) {
      refreshes.add(ref.refresh(versions.future));
    }
    final subtitles = movieSubtitlesProvider(resourceId);
    if (ref.exists(subtitles)) {
      refreshes.add(ref.refresh(subtitles.future));
    }
    final favorite = videoFavoriteStatusProvider(resourceId);
    if (ref.exists(favorite)) {
      refreshes.add(ref.refresh(favorite.future));
    }
    final legacyFavorite = movieFavoriteProvider(resourceId);
    if (ref.exists(legacyFavorite)) {
      refreshes.add(ref.refresh(legacyFavorite.future));
    }
    final assets = movieItemAssetsProvider(resourceId);
    if (ref.exists(assets)) {
      refreshes.add(ref.refresh(assets.future));
    }
    final files = movieItemFilesProvider(resourceId);
    if (ref.exists(files)) {
      refreshes.add(ref.refresh(files.future));
    }
    final history = movieItemHistoryProvider(resourceId);
    if (ref.exists(history)) {
      refreshes.add(ref.refresh(history.future));
    }
    final series = movieSeriesDetailProvider(resourceId);
    if (ref.exists(series)) {
      refreshes.add(ref.refresh(series.future));
    }
    final seriesPlayIntent = seriesPlayIntentProvider(resourceId);
    if (ref.exists(seriesPlayIntent)) {
      refreshes.add(ref.refresh(seriesPlayIntent.future));
    }
    final seriesFavorite = seriesFavoriteProvider(resourceId);
    if (ref.exists(seriesFavorite)) {
      refreshes.add(ref.refresh(seriesFavorite.future));
    }
    final seriesEpisodes = movieSeriesEpisodesProvider(resourceId);
    if (ref.exists(seriesEpisodes)) {
      refreshes.add(ref.refresh(seriesEpisodes.future));
    }
    final seriesHistory = movieSeriesHistoryProvider(resourceId);
    if (ref.exists(seriesHistory)) {
      refreshes.add(ref.refresh(seriesHistory.future));
    }
  }
}

/// 影视任务实时失效刷新处理器。
class VideoTaskSyncHandler implements RealtimeScopeHandler {
  VideoTaskSyncHandler(this.ref);

  final Ref ref;

  @override
  RealtimeScope get scope => RealtimeScope.tasks;

  @override
  bool appliesTo(RealtimeInvalidation invalidation) {
    return invalidation.resourceType == '*' ||
        const <String>{
          'TASK_VIDEO_TRANSCODE',
          'TASK_AUDIO_EXTRACT',
          'TASK_WEB_OPTIMIZE',
          'TASK_MEDIA_SCAN',
          'TASK_MEDIA_SCRAPE',
          'TASK_LOCAL_VIDEO_LIBRARY_DISCOVERY',
          'TASK_LOCAL_VIDEO_LIBRARY_APPLY',
        }.contains(invalidation.resourceType);
  }

  @override
  Future<bool> refresh(List<RealtimeInvalidation> invalidations) async {
    // 影视中心从未激活时无状态可刷，首次打开自取最新数据。
    if (!ref.exists(movieCenterControllerProvider)) return true;
    await ref.read(movieCenterControllerProvider.future);
    await ref
        .read(movieCenterControllerProvider.notifier)
        .refreshTasksForRealtime();
    return true;
  }
}
