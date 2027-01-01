import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_playback_service.dart';
import 'package:omninest/features/video/application/movie_progress_sync_service.dart';
import 'package:omninest/features/video/data/movie_api.dart';
import 'package:omninest/features/video/data/movie_playback_repository_impl.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/domain/movie_playback_repository.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';

final movieApiProvider = Provider<MovieApi>((ref) {
  return MovieApi(ref.watch(apiClientProvider));
});

/// 播放会话仓储依赖注入入口。
final moviePlaybackRepositoryProvider = Provider<MoviePlaybackRepository>((
  ref,
) {
  return MoviePlaybackRepositoryImpl(ref.watch(movieApiProvider));
});

/// 播放页面应用服务依赖注入入口。
final moviePlaybackServiceProvider = Provider<MoviePlaybackService>((ref) {
  return MoviePlaybackService(ref.watch(moviePlaybackRepositoryProvider));
});

/// 管理任务进度弹窗的轮询器：定时器收敛在 application 层，随弹窗卸载自动停止。
/// 全部任务进入终态后停止继续轮询，避免对话框开启期间产生无效请求。
final movieAdminTasksPollerProvider = Provider.autoDispose<void>((ref) {
  Timer? timer;

  bool isTerminal(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'FAILED' || 'CANCELLED' => true,
      _ => false,
    };
  }

  timer = Timer.periodic(const Duration(seconds: 2), (_) {
    if (!ref.mounted) {
      timer?.cancel();
      timer = null;
      return;
    }
    final tasks = ref.read(movieCenterControllerProvider).asData?.value.tasks;
    if (tasks != null && tasks.every((task) => isTerminal(task.status))) {
      timer?.cancel();
      timer = null;
      return;
    }
    ref.read(movieCenterControllerProvider.notifier).refreshTasksForRealtime();
  });

  ref.onDispose(() {
    timer?.cancel();
    timer = null;
  });
});

/// 播放进度周期同步服务：定时器由服务持有，Provider dispose 时取消。
final movieProgressSyncServiceProvider =
    Provider.autoDispose<MovieProgressSyncService>((ref) {
      final service = MovieProgressSyncService(
        ref.watch(moviePlaybackServiceProvider),
      );
      ref.onDispose(service.stop);
      return service;
    });

/// 提供影视模块的首页摘要只读视图。
final movieDashboardProvider = FutureProvider<MovieDashboard>((ref) {
  ref.watch(sessionEpochProvider);
  return ref.watch(movieApiProvider).dashboard();
});

// autoDispose：Admin 存储管理添加挂载位置后回到本模块时强制重新拉取，
// 避免 Keep-alive 缓存让「新建库源」按钮按旧的空列表持续置灰。
final videoStorageLocationsProvider =
    FutureProvider.autoDispose<List<VideoStorageLocation>>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(movieApiProvider).accessibleStorageLocations();
    });

final videoLibrarySourcesProvider =
    FutureProvider.autoDispose<List<VideoLibrarySource>>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(movieApiProvider).librarySources();
    });

final mediaLibraryAccessProvider = FutureProvider.autoDispose
    .family<MediaLibraryAccessSettings, String>((ref, sourceId) {
      ref.watch(sessionEpochProvider);
      return ref.watch(movieApiProvider).libraryAccess(sourceId);
    });

typedef MediaLibraryUsersKey = ({String query, int page});

final mediaLibraryAccessUsersProvider = FutureProvider.autoDispose
    .family<MediaPage<MediaLibraryUserCandidate>, MediaLibraryUsersKey>((
      ref,
      key,
    ) {
      ref.watch(sessionEpochProvider);
      return ref
          .watch(movieApiProvider)
          .libraryAccessUsers(query: key.query, page: key.page);
    });

typedef VideoDirectoryKey = ({String locationId, String? parent});

final videoStorageDirectoriesProvider = FutureProvider.autoDispose
    .family<MediaPage<VideoStorageDirectory>, VideoDirectoryKey>((ref, key) {
      ref.watch(sessionEpochProvider);
      return ref
          .watch(movieApiProvider)
          .storageDirectories(locationId: key.locationId, parent: key.parent);
    });

/// 部署可信挂载列表；仅在用户同时持有媒体库管理与系统配置读/管权限时消费。
final videoTrustedMountsProvider =
    FutureProvider.autoDispose<List<VideoTrustedMount>>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(movieApiProvider).trustedMounts();
    });

typedef VideoMountDirectoryKey = ({String mountKey, String? parent});

final videoMountDirectoriesProvider = FutureProvider.autoDispose
    .family<MediaPage<VideoStorageDirectory>, VideoMountDirectoryKey>((
      ref,
      key,
    ) {
      ref.watch(sessionEpochProvider);
      return ref
          .watch(movieApiProvider)
          .trustedMountDirectories(mountKey: key.mountKey, parent: key.parent);
    });

/// 已触发过中心数据刷新的完成态扫描 run ID，用于跨面板重挂载去重；切换会话自动清空。
final handledCompletedScanRunIdsProvider = Provider<Set<String>>((ref) {
  ref.watch(sessionEpochProvider);
  return <String>{};
});

typedef MediaTreeKey =
    ({String runId, String? parentNodeId, int page, String scope});

final mediaScanTreeProvider = FutureProvider.autoDispose
    .family<MediaPage<MediaScanTreeNode>, MediaTreeKey>((ref, key) {
      ref.watch(sessionEpochProvider);
      return ref
          .watch(movieApiProvider)
          .mediaScanTree(
            runId: key.runId,
            parentNodeId: key.parentNodeId,
            scope: key.scope,
            page: key.page,
          );
    });

/// 影视中心当前分区。独立于 [MovieCenterController] 持久保存，
/// 避免实时刷新（invalidate 重建）时把当前分区重置回电影页。
final movieCenterSectionProvider =
    NotifierProvider<MovieCenterSectionNotifier, MovieSection>(
      MovieCenterSectionNotifier.new,
    );

class MovieCenterSectionNotifier extends Notifier<MovieSection> {
  @override
  MovieSection build() => MovieSection.movies;

  void select(MovieSection section) {
    state = section;
  }
}

/// 新版详情抽屉当前展示的条目；为空时抽屉关闭。
/// 抽屉是页内覆盖层，不承载路由跳转；外部 deep-link 仍走 /video/:id 详情页。
final movieRedesignDetailProvider =
    NotifierProvider<MovieRedesignDetailNotifier, MovieVideoItem?>(
      MovieRedesignDetailNotifier.new,
    );

class MovieRedesignDetailNotifier extends Notifier<MovieVideoItem?> {
  @override
  MovieVideoItem? build() => null;

  void open(MovieVideoItem item) {
    state = item;
  }

  void close() {
    state = null;
  }
}

/// 在当前会话内缓存成功的异步详情请求：退出详情页或切走子页签后再次进入时
/// 直接命中内存态，不再重复弹出加载骨架；在途取消或失败不保活，换号随会话失效。
Future<T> _keepAliveOnSuccess<T>(Ref ref, Future<T> Function() load) async {
  ref.watch(sessionEpochProvider);
  final result = await load();
  if (ref.mounted) {
    ref.keepAlive();
  }
  return result;
}

final movieDetailProvider = FutureProvider.autoDispose
    .family<MovieVideoItem, String>((ref, videoItemId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).detail(videoItemId),
      );
    });

final movieVersionsProvider = FutureProvider.autoDispose
    .family<List<MovieVideoItem>, String>((ref, videoItemId) {
      return ref.watch(movieApiProvider).versions(videoItemId);
    });

final moviePlaybackPlanProvider = FutureProvider.autoDispose
    .family<PlaybackPlan, String>((ref, videoItemId) {
      return ref.watch(movieApiProvider).playbackPlan(videoItemId);
    });

final movieSubtitlesProvider = FutureProvider.autoDispose
    .family<List<SubtitleTrack>, String>((ref, videoItemId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).listSubtitles(videoItemId),
      );
    });

final movieNfoPreviewProvider = FutureProvider.autoDispose
    .family<NfoExport, String>((ref, videoItemId) {
      return ref.watch(movieApiProvider).nfoPreview(videoItemId);
    });

/// 刮削候选：按文件节点 ID 取回提供器搜索结果，供用户挑选具体条目。
final movieScrapeCandidatesProvider = FutureProvider.autoDispose
    .family<List<VideoScrapeCandidate>, String>((ref, fileNodeId) {
      return ref.watch(movieApiProvider).scrapeCandidates(fileNodeId);
    });

final movieSeriesEpisodesProvider = FutureProvider.autoDispose
    .family<List<MovieVideoItem>, String>((ref, seriesId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).seriesEpisodes(seriesId),
      );
    });

final movieFavoriteProvider = FutureProvider.autoDispose
    .family<MovieFavoriteState, String>((ref, videoItemId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).favoriteStatus(videoItemId),
      );
    });

final movieSeriesDetailProvider = FutureProvider.autoDispose
    .family<MovieSeriesDetail, String>((ref, seriesId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).seriesDetail(seriesId),
      );
    });

/// 系列 PLAY 意图（续播 / 下一集 / 首集），供详情页按钮文案与跳转使用。
///
/// continue 与 history 任一失败时按空列表降级，回落为首集行为。
final seriesPlayIntentProvider = FutureProvider.autoDispose
    .family<SeriesPlayIntent, String>((ref, seriesId) {
      return _keepAliveOnSuccess(ref, () async {
        final api = ref.watch(movieApiProvider);
        List<MovieContinueWatching> continues;
        List<MovieWatchHistory> history;
        try {
          continues = await api.continueWatching();
        } on Exception {
          continues = const [];
        }
        try {
          history = await api.seriesHistory(seriesId);
        } on Exception {
          history = const [];
        }
        return resolveSeriesPlayIntent(
          seriesId: seriesId,
          continueWatching: continues,
          history: history,
        );
      });
    });

final activeMovieSeasonKeysProvider = Provider<Set<SeasonKey>>((ref) {
  ref.watch(sessionEpochProvider);
  return <SeasonKey>{};
});

final movieSeasonDetailProvider = FutureProvider.autoDispose
    .family<MovieSeasonDetail, SeasonKey>((ref, key) {
      final activeKeys = ref.read(activeMovieSeasonKeysProvider);
      activeKeys.add(key);
      ref.onDispose(() => activeKeys.remove(key));
      return _keepAliveOnSuccess(
        ref,
        () => ref
            .watch(movieApiProvider)
            .seasonDetail(key.seriesId, key.seasonNumber),
      );
    });

final movieItemAssetsProvider = FutureProvider.autoDispose
    .family<List<MovieContentAsset>, String>((ref, itemId) async {
      try {
        return await ref.watch(movieApiProvider).itemAssets(itemId);
      } on Exception {
        return const <MovieContentAsset>[];
      }
    });

/// 影片场景预览帧（用于详情页剧照画廊降级补齐，失败静默返回空）。
final movieItemPreviewFramesProvider = FutureProvider.autoDispose
    .family<VideoPreviewFrames?, String>((ref, itemId) {
      return _keepAliveOnSuccess(ref, () async {
        try {
          return await ref
              .watch(movieApiProvider)
              .itemPreviewFrames(itemId, count: 8);
        } on Exception {
          return null;
        }
      });
    });

/// 剧集代表性场景预览帧（用于剧集详情页剧照画廊降级补齐，失败静默返回空）。
final movieSeriesPreviewFramesProvider = FutureProvider.autoDispose
    .family<VideoPreviewFrames?, String>((ref, seriesId) {
      return _keepAliveOnSuccess(ref, () async {
        try {
          return await ref
              .watch(movieApiProvider)
              .seriesPreviewFrames(seriesId, count: 8);
        } on Exception {
          return null;
        }
      });
    });

final movieItemFilesProvider = FutureProvider.autoDispose
    .family<MovieFiles, String>((ref, itemId) {
      final activeItems = ref.read(activeMovieFileIdsProvider);
      activeItems.add(itemId);
      ref.onDispose(() => activeItems.remove(itemId));
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).files(itemId),
      );
    });

final activeMovieFileIdsProvider = Provider<Set<String>>((ref) {
  ref.watch(sessionEpochProvider);
  return <String>{};
});

final collectionItemsProvider = FutureProvider.autoDispose
    .family<List<MovieVideoItem>, String>((ref, collectionId) {
      return ref.watch(movieApiProvider).collectionItems(collectionId);
    });

final movieItemHistoryProvider = FutureProvider.autoDispose
    .family<MovieWatchHistory?, String>((ref, videoItemId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref.watch(movieApiProvider).itemHistory(videoItemId),
      );
    });

final videoFavoriteStatusProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, videoItemId) {
      return _keepAliveOnSuccess(
        ref,
        () => ref
            .watch(movieApiProvider)
            .favoriteStatus(videoItemId)
            .then((state) => state.favorite),
      );
    });

final seriesFavoriteProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  seriesId,
) {
  return _keepAliveOnSuccess(
    ref,
    () => ref.watch(movieApiProvider).seriesFavoriteStatus(seriesId),
  );
});

final movieSeriesHistoryProvider = FutureProvider.autoDispose
    .family<List<MovieWatchHistory>, String>((ref, seriesId) {
      return _keepAliveOnSuccess(ref, () async {
        try {
          return await ref.watch(movieApiProvider).seriesHistory(seriesId);
        } on Exception {
          return const <MovieWatchHistory>[];
        }
      });
    });

/// 系列级刮削候选：按 seriesId 获取提供器候选列表。
final seriesScrapeCandidatesProvider = FutureProvider.autoDispose
    .family<List<VideoScrapeCandidate>, String>((ref, seriesId) {
      return ref.watch(movieApiProvider).seriesScrapeCandidates(seriesId);
    });
