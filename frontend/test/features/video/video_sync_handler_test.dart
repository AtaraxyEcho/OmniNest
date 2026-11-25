import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/realtime/realtime_models.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/video_sync_handler.dart';

/// 捕获容器级 Ref，供直接构造同步 handler 使用。
final refHolderProvider = Provider<Ref>((ref) => ref);

void main() {
  test('库源事件刷新挂载中的库源列表', () async {
    var builds = 0;
    final container = ProviderContainer(
      overrides: [
        videoLibrarySourcesProvider.overrideWith((ref) async {
          builds += 1;
          return const [];
        }),
      ],
    );
    addTearDown(container.dispose);
    // autoDispose 需要监听保活。
    final subscription = container.listen(
      videoLibrarySourcesProvider,
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    await container.read(videoLibrarySourcesProvider.future);
    expect(builds, 1);

    final handler = VideoSyncHandler(container.read(refHolderProvider));
    final consumed = await handler.refresh([
      RealtimeInvalidation(
        key: 'video-library-source',
        scope: RealtimeScope.video,
        resourceType: 'VIDEO_LIBRARY',
        resourceId: 'source-1',
        revision: 1,
        createdAt: DateTime.utc(2026, 9, 20),
      ),
    ]);

    expect(consumed, isTrue);
    expect(builds, 2);
  });

  test('本地媒体库发现与入库任务进入影视任务白名单', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final handler = VideoTaskSyncHandler(container.read(refHolderProvider));

    bool appliesToTask(String resourceType) {
      return handler.appliesTo(
        RealtimeInvalidation(
          key: 'task-$resourceType',
          scope: RealtimeScope.tasks,
          resourceType: resourceType,
          revision: 1,
          createdAt: DateTime.utc(2026, 9, 20),
        ),
      );
    }

    expect(appliesToTask('TASK_LOCAL_VIDEO_LIBRARY_DISCOVERY'), isTrue);
    expect(appliesToTask('TASK_LOCAL_VIDEO_LIBRARY_APPLY'), isTrue);
    expect(appliesToTask('TASK_UNRELATED'), isFalse);
  });

  test('剧集失效事件刷新已挂载的剧集收藏、分集与历史详情', () async {
    var favBuilds = 0;
    var episodeBuilds = 0;
    var historyBuilds = 0;
    final container = ProviderContainer(
      overrides: [
        seriesFavoriteProvider('series-1').overrideWith((ref) async {
          favBuilds += 1;
          return false;
        }),
        movieSeriesEpisodesProvider('series-1').overrideWith((ref) async {
          episodeBuilds += 1;
          return const [];
        }),
        movieSeriesHistoryProvider('series-1').overrideWith((ref) async {
          historyBuilds += 1;
          return const [];
        }),
      ],
    );
    addTearDown(container.dispose);

    final favSub = container.listen(
      seriesFavoriteProvider('series-1'),
      (_, _) {},
      fireImmediately: true,
    );
    final epSub = container.listen(
      movieSeriesEpisodesProvider('series-1'),
      (_, _) {},
      fireImmediately: true,
    );
    final histSub = container.listen(
      movieSeriesHistoryProvider('series-1'),
      (_, _) {},
      fireImmediately: true,
    );
    addTearDown(favSub.close);
    addTearDown(epSub.close);
    addTearDown(histSub.close);

    await Future.wait([
      container.read(seriesFavoriteProvider('series-1').future),
      container.read(movieSeriesEpisodesProvider('series-1').future),
      container.read(movieSeriesHistoryProvider('series-1').future),
    ]);
    expect(favBuilds, 1);
    expect(episodeBuilds, 1);
    expect(historyBuilds, 1);

    final handler = VideoSyncHandler(container.read(refHolderProvider));
    await handler.refresh([
      RealtimeInvalidation(
        key: 'series-updated',
        scope: RealtimeScope.video,
        resourceType: 'VIDEO_SERIES',
        resourceId: 'series-1',
        revision: 2,
        createdAt: DateTime.utc(2026, 9, 20),
      ),
    ]);

    expect(favBuilds, 2);
    expect(episodeBuilds, 2);
    expect(historyBuilds, 2);
  });
}
