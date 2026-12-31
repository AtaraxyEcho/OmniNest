import 'dart:convert';
import 'dart:typed_data';
import 'package:omninest/app/session/session_epoch.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/files/domain/file_upload_complete_result.dart';
import 'package:omninest/features/video/application/movie_center_state.dart';
import 'package:omninest/features/video/data/movie_api.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

export 'package:omninest/features/video/application/movie_center_state.dart';
import 'package:omninest/features/video/application/movie_providers.dart';

export 'package:omninest/features/video/application/movie_providers.dart';

final latestMediaScanRunProvider = StreamProvider.autoDispose
    .family<MediaScanRun?, String>((ref, sourceId) async* {
      final api = ref.watch(movieApiProvider);
      // 连续网络/服务错误次数，达到阈值后抛出，避免无限重试掩盖真实故障。
      var consecutiveErrors = 0;
      // autoDispose 后必须停下：循环继续会一直打接口，invalidate 也会抛已销毁。
      while (ref.mounted) {
        MediaScanRun? run;
        try {
          run = await api.latestMediaScanRun(sourceId);
          consecutiveErrors = 0;
        } catch (_) {
          if (!ref.mounted) return;
          // 网络抖动或服务临时不可用：短暂退避后重试，避免轮询流直接终止。
          if (++consecutiveErrors >= 3) {
            rethrow;
          }
          await Future<void>.delayed(const Duration(seconds: 3));
          continue;
        }
        if (!ref.mounted) return;
        yield run;
        if (run == null || !run.active) {
          if (run != null) {
            ref.invalidate(videoLibrarySourcesProvider);
            if (run.status == 'COMPLETED' || run.status == 'PARTIAL') {
              // 面板重新挂载会重启轮询流；同一完成 run 只触发一次中心数据
              // 重载，否则管理页每次进入都会全量刷新并在历史缺陷下反复跳回
              // 电影分区。
              final handled = ref.read(handledCompletedScanRunIdsProvider);
              if (handled.add(run.id)) {
                if (handled.length > 128) {
                  handled.clear();
                  handled.add(run.id);
                }
                ref.invalidate(movieCenterControllerProvider);
              }
            }
          }
          return;
        }
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    });

final videoLibrarySourceActionsProvider = Provider<VideoLibrarySourceActions>((
  ref,
) {
  return VideoLibrarySourceActions(ref);
});

class VideoLibrarySourceActions {
  VideoLibrarySourceActions(this.ref);

  final Ref ref;
  final Map<String, Future<Object?>> _inFlightActions = {};

  MovieApi get _api => ref.read(movieApiProvider);

  /// 同键写操作去重，防止双击触发并发建库/扫描/删除请求。
  Future<T> _runLocked<T>(String key, Future<T> Function() action) {
    final existing = _inFlightActions[key];
    if (existing != null) {
      return existing.then((value) => value as T);
    }
    late final Future<T> future;
    future =
        (() async {
          try {
            return await action();
          } finally {
            if (identical(_inFlightActions[key], future)) {
              _inFlightActions.remove(key);
            }
          }
        })();
    _inFlightActions[key] = future;
    return future;
  }

  Future<void> create({
    required String name,
    String? storageLocationId,
    String? mountKey,
    required String relativeRoot,
    required VideoLibraryType libraryType,
    String? importPolicy,
  }) {
    return _runLocked('create:$name:$relativeRoot', () async {
      await _api.createLibrarySource(
        name: name,
        storageLocationId: storageLocationId,
        mountKey: mountKey,
        relativeRoot: relativeRoot,
        libraryType: libraryType,
        importPolicy: importPolicy,
      );
      if (!ref.mounted) return;
      ref.invalidate(videoLibrarySourcesProvider);
      // 挂载直达会在服务端新建存储位置，位置下拉需要同步刷新。
      ref.invalidate(videoStorageLocationsProvider);
    });
  }

  /// 按约定目录开通/更新挂载媒体库（Movie/TV/Anime 三库源）。
  Future<void> provisionMountLibrary({
    required String mountKey,
    required bool enabled,
    required bool autoImport,
  }) {
    return _runLocked('provision:$mountKey', () async {
      await _api.provisionMountLibrary(
        mountKey: mountKey,
        enabled: enabled,
        autoImport: autoImport,
      );
      if (!ref.mounted) return;
      ref.invalidate(videoLibrarySourcesProvider);
      ref.invalidate(videoStorageLocationsProvider);
    });
  }

  Future<void> update({
    required VideoLibrarySource source,
    required String name,
    required String relativeRoot,
    required VideoLibraryType libraryType,
    required bool enabled,
    String? importPolicy,
  }) {
    return _runLocked('update:${source.id}', () async {
      await _api.updateLibrarySource(
        sourceId: source.id,
        name: name,
        relativeRoot: relativeRoot,
        libraryType: libraryType,
        enabled: enabled,
        importPolicy: importPolicy ?? source.importPolicy,
      );
      if (!ref.mounted) return;
      ref.invalidate(videoLibrarySourcesProvider);
    });
  }

  Future<void> delete(String sourceId) {
    return _runLocked('delete:$sourceId', () async {
      await _api.deleteLibrarySource(sourceId);
      if (!ref.mounted) return;
      ref.invalidate(videoLibrarySourcesProvider);
    });
  }

  Future<MediaLibraryAccessSettings> updateAccess({
    required String sourceId,
    required MediaLibraryVisibility visibility,
    required Set<String> userIds,
    required int expectedVersion,
  }) {
    return _runLocked('updateAccess:$sourceId', () async {
      final settings = await _api.updateLibraryAccess(
        sourceId: sourceId,
        visibility: visibility,
        userIds: userIds,
        expectedVersion: expectedVersion,
      );
      if (!ref.mounted) return settings;
      ref.invalidate(mediaLibraryAccessProvider(sourceId));
      ref.invalidate(videoLibrarySourcesProvider);
      return settings;
    });
  }

  Future<ScrapeTask> scan(String sourceId) {
    return _runLocked('scan:$sourceId', () async {
      final task = await _api.discoverLibrarySource(sourceId);
      if (!ref.mounted) return task;
      ref.invalidate(videoLibrarySourcesProvider);
      ref.invalidate(latestMediaScanRunProvider(sourceId));
      return task;
    });
  }

  /// 批量扫描多个库源；返回成功/失败计数与最后一条错误摘要。
  Future<ScanAllResult> scanAll(List<String> sourceIds) async {
    var success = 0;
    var failed = 0;
    String? lastError;
    for (final sourceId in sourceIds) {
      try {
        await scan(sourceId);
        success++;
      } on Exception catch (error) {
        failed++;
        lastError = userFacingErrorText(error);
      }
    }
    return ScanAllResult(
      success: success,
      failed: failed,
      lastError: lastError,
    );
  }

  Future<MediaSelectionSummary> updateSelection({
    required MediaScanRun run,
    required String nodeId,
    required bool selected,
    int? expectedRevision,
  }) async {
    final summary = await _api.updateMediaSelection(
      runId: run.id,
      nodeId: nodeId,
      selected: selected,
      expectedRevision: expectedRevision ?? run.selectionRevision,
    );
    if (!ref.mounted) return summary;
    ref.invalidate(latestMediaScanRunProvider(run.librarySourceId));
    ref.invalidate(mediaScanTreeProvider);
    return summary;
  }

  Future<ScrapeTask> apply(MediaScanRun run, {int? expectedRevision}) {
    return _runLocked('apply:${run.id}', () async {
      final task = await _api.applyMediaSelection(
        runId: run.id,
        expectedRevision: expectedRevision ?? run.selectionRevision,
      );
      if (!ref.mounted) return task;
      ref.invalidate(latestMediaScanRunProvider(run.librarySourceId));
      return task;
    });
  }

  Future<void> pause(MediaScanRun run) {
    return _runLocked('pause:${run.id}', () async {
      await _api.pauseMediaScanRun(run.id);
      if (!ref.mounted) return;
      ref.invalidate(latestMediaScanRunProvider(run.librarySourceId));
    });
  }

  Future<void> cancel(MediaScanRun run) {
    return _runLocked('cancel:${run.id}', () async {
      await _api.cancelMediaScanRun(run.id);
      if (!ref.mounted) return;
      ref.invalidate(latestMediaScanRunProvider(run.librarySourceId));
      ref.invalidate(videoLibrarySourcesProvider);
    });
  }
}

final movieCenterControllerProvider =
    AsyncNotifierProvider<MovieCenterController, MovieCenterState>(
      MovieCenterController.new,
    );

class MovieCenterController extends AsyncNotifier<MovieCenterState> {
  /// `state` 与 `ref` 是受保护成员，拆到 part 的命令段经这两处出口读写。
  AsyncValue<MovieCenterState> get centerState => state;
  set centerState(AsyncValue<MovieCenterState> value) => state = value;

  Ref get centerRef => ref;

  /// 取数或远端动作完成后的回写基准。
  ///
  /// 完成回调不得拿 `await` 之前抓的快照整份发布：那段窗口里发生的写入（分区、视图模式、
  /// 筛选、分页窗口、加载标记）会被旧快照无声覆盖。优先取发布时刻的实况；实况尚未就绪
  /// （错误态、首帧取数）时退回快照，快照缺失由调用点按原有方式兜底。
  MovieCenterState _liveOr(MovieCenterState captured) =>
      state.asData?.value ?? captured;

  int _refreshGeneration = 0;
  int _moviePageGeneration = 0;
  int _episodePageGeneration = 0;
  final Map<MovieSection, int> _sectionLoadGenerations = {};
  Timer? _searchDebounce;
  Future<void>? _realtimeRefreshInFlight;
  bool _realtimeRefreshPending = false;
  Future<void>? _tasksRefreshInFlight;
  bool _tasksRefreshPending = false;

  /// controller 重建期间（实时刷新触发 invalidate）被点击但未生效的分区。
  MovieSection? _pendingSection;

  /// 已提交到数据侧的检索关键词：库内搜索覆盖全库，翻页与刷新都必须带同一
  /// 关键词，否则翻页会带回未过滤条目。
  String _searchKeyword = '';

  MovieApi get _api => ref.read(movieApiProvider);

  @override
  Future<MovieCenterState> build() async {
    // 换号时以依赖变化语义重建，避免渲染上一账号的旧值。
    ref.watch(sessionEpochProvider);
    // 检索词与防抖计时器都属于上一个会话：不清理会让新账号首屏带着旧关键词，
    // 待触发的计时器还会回写旧结果。
    _searchKeyword = '';
    _searchDebounce?.cancel();
    _realtimeRefreshInFlight = null;
    _realtimeRefreshPending = false;
    _tasksRefreshInFlight = null;
    _tasksRefreshPending = false;
    ref.onDispose(() {
      _searchDebounce?.cancel();
      _realtimeRefreshPending = false;
      _tasksRefreshPending = false;
    });
    final loaded = await _loadState();
    final section = _pendingSection ?? ref.read(movieCenterSectionProvider);
    _pendingSection = null;
    final restored =
        section == loaded.section ? loaded : loaded.copyWith(section: section);
    // 恢复非电影分区时主动重载分区数据，避免管理页只显示空任务列表。
    if (restored.section != MovieSection.movies) {
      Future<void>.microtask(() => _loadSection(restored.section));
    }
    return restored;
  }

  Future<void> refresh() async {
    final generation = ++_refreshGeneration;
    _moviePageGeneration++;
    _episodePageGeneration++;
    final current = state.asData?.value;
    final next = await _loadState();
    if (!ref.mounted || generation != _refreshGeneration) {
      return;
    }
    _applyRefreshedState(current, next);
    // 分区以刷新完成时的实况为准（进入页同步切栏/挂起待恢复分区都
    // 可能已改变）：用启动时快照回写会让模块落地旧分区（电影）。
    final liveSection =
        state.asData?.value.section ??
        _pendingSection ??
        current?.section ??
        MovieSection.movies;
    await _loadSection(liveSection, force: true);
  }

  void _applyRefreshedState(MovieCenterState? current, MovieCenterState next) {
    // 分区以回写时刻的实况为准：冷启动时页面在同一帧内先切栏再刷新，
    // 此处 current 是 build 完成前的空快照，沿用会把刚选定的深链分区
    // （或托管首栏 For you）静默退回电影。
    final liveSection =
        state.asData?.value.section ?? current?.section ?? next.section;
    // 回写基准同样以发布时刻的实况为准：`_loadState` 期间页面可能已切视图模式、
    // 改筛选或续页，整份发布 current 会把这些写入打回。
    state = AsyncData(
      _liveOr(
        current ??
            MovieCenterState(
              dashboard: MovieDashboard.empty(),
              movies: const [],
              recentItems: const [],
              continueWatching: const [],
              favoriteItems: const [],
              watchHistory: const [],
              collections: const [],
              tasks: const [],
            ),
      ).copyWith(
        section: liveSection,
        dashboard: next.dashboard,
        movies: next.movies,
        // 带关键词检索时允许空结果生效；非检索实时刷新若 seriesByType 失败则保留旧值，
        // 避免刮削后网络/序列化异常把剧集/动漫分区清空。
        tvSeries:
            (_searchKeyword.isNotEmpty || next.tvSeries.isNotEmpty)
                ? next.tvSeries
                : current?.tvSeries ?? next.tvSeries,
        animeSeries:
            (_searchKeyword.isNotEmpty || next.animeSeries.isNotEmpty)
                ? next.animeSeries
                : current?.animeSeries ?? next.animeSeries,
        tvSeriesPaging: next.tvSeriesPaging,
        animeSeriesPaging: next.animeSeriesPaging,
        recentItems: next.recentItems,
        continueWatching: next.continueWatching,
        // 懒加载分区列表（收藏/历史/合集/任务）保留刷新前旧值：
        // loadedSections 仍重置，重进分区时重新拉取；避免 realtime
        // 高频刷新把未在展示的分区清成空列表。
        moviePage: next.moviePage,
        movieHasMore: next.movieHasMore,
        movieLoadingMore: false,
        episodePage: next.episodePage,
        episodeHasMore: next.episodeHasMore,
        episodeLoadingMore: false,
        loadedSections: next.loadedSections,
        loadingSections: const {},
      ),
    );
  }

  Future<void> scanLibrary({bool incremental = true}) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.scanLibrary(incremental: incremental);
      await refresh();
      // 扫描是长耗时动作：页面退出后不得继续写已销毁的 Notifier 状态。
      if (!ref.mounted) {
        return;
      }
      final refreshed = state.asData?.value ?? current;
      state = AsyncData(refreshed.copyWith(lastTask: task));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> loadNextLibraryPage() async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    if (current.section == MovieSection.movies) {
      await _loadPage(movies: true);
      return;
    }
    if (current.section == MovieSection.management) {
      await Future.wait([
        if (current.movieHasMore) _loadPage(movies: true),
        if (current.episodeHasMore) _loadPage(movies: false),
      ]);
      return;
    }
    if (current.section == MovieSection.tvShows ||
        current.section == MovieSection.anime) {
      await _loadPage(movies: false);
    }
  }

  /// 按类型加载媒体库下一页；[movies] 为 true 加载电影分页，否则加载分集分页。
  /// [firstPage] 为 true 时忽略 hasMore 并从第 0 页开始（分集首次加载）。
  Future<bool> _loadPage({required bool movies, bool firstPage = false}) async {
    final current = state.asData?.value;
    if (current == null) {
      return false;
    }
    if (movies) {
      if (current.movieLoadingMore || (!firstPage && !current.movieHasMore)) {
        return false;
      }
    } else {
      if (current.episodeLoadingMore ||
          (!firstPage && !current.episodeHasMore)) {
        return true;
      }
    }
    final generation =
        movies ? ++_moviePageGeneration : ++_episodePageGeneration;
    final currentPage = movies ? current.moviePage : current.episodePage;
    final nextPage = firstPage || currentPage < 0 ? 0 : currentPage + 1;
    state = AsyncData(
      current.copyWith(
        movieLoadingMore: movies ? true : null,
        episodeLoadingMore: movies ? null : true,
      ),
    );
    try {
      final result = await _api.libraryPage(
        page: nextPage,
        mediaType: movies ? 'MOVIE' : 'EPISODE',
        keyword: _searchKeyword,
      );
      if (!ref.mounted ||
          generation !=
              (movies ? _moviePageGeneration : _episodePageGeneration)) {
        return false;
      }
      final latest = state.asData?.value;
      if (latest == null) {
        return false;
      }
      // 分集首次加载时丢弃旧分集，仅保留电影；其余场景全量合并去重。
      final baseItems =
          (!movies && firstPage)
              ? latest.movies.where((item) => item.mediaType == 'MOVIE')
              : latest.movies;
      final itemsById = {
        for (final item in baseItems) item.id: item,
        for (final item in result.items) item.id: item,
      };
      final hasMore = result.page + 1 < result.totalPages;
      state = AsyncData(
        latest.copyWith(
          movies: itemsById.values.toList(growable: false),
          moviePage: movies ? result.page : null,
          movieHasMore: movies ? hasMore : null,
          movieLoadingMore: movies ? false : null,
          episodePage: movies ? null : result.page,
          episodeHasMore: movies ? null : hasMore,
          episodeLoadingMore: movies ? null : false,
          clearError: true,
        ),
      );
      return true;
    } on Exception catch (error) {
      if (!ref.mounted ||
          generation !=
              (movies ? _moviePageGeneration : _episodePageGeneration)) {
        return false;
      }
      final latest = state.asData?.value;
      if (latest != null) {
        state = AsyncData(
          latest.copyWith(
            movieLoadingMore: movies ? false : null,
            episodeLoadingMore: movies ? null : false,
            errorMessage: userFacingErrorText(error),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _loadSection(MovieSection section, {bool force = false}) async {
    var current = state.asData?.value;
    if (current == null || current.loadingSections.contains(section)) {
      return;
    }
    if (!force && current.loadedSections.contains(section)) {
      return;
    }
    if (section == MovieSection.movies) {
      return;
    }
    if (section == MovieSection.tvShows || section == MovieSection.anime) {
      await _loadSeriesSection(section, force: force);
      return;
    }

    final generation = (_sectionLoadGenerations[section] ?? 0) + 1;
    _sectionLoadGenerations[section] = generation;
    // 首次加载展示骨架；已加载分区的强制刷新静默进行（实时事件高频触发，
    // 不能让影片管理等分区反复整块打回骨架）。
    final firstLoad = !current.loadedSections.contains(section);
    if (firstLoad) {
      final loading = Set<MovieSection>.from(current.loadingSections)
        ..add(section);
      state = AsyncData(current.copyWith(loadingSections: loading));
    }
    try {
      final result = await switch (section) {
        MovieSection.recent => _api.recent(),
        MovieSection.continueWatching => _api.continueWatching(),
        MovieSection.favorites => _loadFavoriteLists(),
        MovieSection.history => _api.historyPage(),
        MovieSection.collections => _api.collections(),
        MovieSection.management => _api.tasks(),
        _ => Future<Object?>.value(null),
      };
      if (!ref.mounted || _sectionLoadGenerations[section] != generation) {
        return;
      }
      final latest = state.asData?.value;
      if (latest == null) {
        return;
      }
      final loaded = Set<MovieSection>.from(latest.loadedSections)
        ..add(section);
      final stillLoading = Set<MovieSection>.from(latest.loadingSections)
        ..remove(section);
      state = AsyncData(switch (section) {
        MovieSection.recent => latest.copyWith(
          recentItems: result as List<MovieVideoItem>,
          loadedSections: loaded,
          loadingSections: stillLoading,
        ),
        MovieSection.continueWatching => latest.copyWith(
          continueWatching: result as List<MovieContinueWatching>,
          loadedSections: loaded,
          loadingSections: stillLoading,
        ),
        MovieSection.favorites => latest.copyWith(
          favoriteItems:
              ((result as List<Object>)[0] as MediaPage<MovieVideoItem>).items,
          favoriteSeries: (result[1] as MediaPage<MovieSeries>).items,
          favoritesPaging: _pagingOf(result[0] as MediaPage<MovieVideoItem>),
          favoriteSeriesPaging: _pagingOf(result[1] as MediaPage<MovieSeries>),
          loadedSections: loaded,
          loadingSections: stillLoading,
        ),
        MovieSection.history => () {
          final historyResult = result as MediaPage<MovieWatchHistory>;
          return latest.copyWith(
            watchHistory: historyResult.items,
            historyPaging: _pagingOf(historyResult),
            loadedSections: loaded,
            loadingSections: stillLoading,
          );
        }(),
        MovieSection.collections => latest.copyWith(
          collections: result as List<MovieCollection>,
          loadedSections: loaded,
          loadingSections: stillLoading,
        ),
        MovieSection.management => latest.copyWith(
          tasks: result as List<MovieTask>,
          loadedSections: loaded,
          loadingSections: stillLoading,
        ),
        _ => latest.copyWith(
          loadedSections: loaded,
          loadingSections: stillLoading,
        ),
      });
    } on Exception catch (error) {
      if (!ref.mounted || _sectionLoadGenerations[section] != generation) {
        return;
      }
      final latest = state.asData?.value;
      if (latest != null) {
        final stillLoading = Set<MovieSection>.from(latest.loadingSections)
          ..remove(section);
        state = AsyncData(
          latest.copyWith(
            loadingSections: stillLoading,
            errorMessage: userFacingErrorText(error),
          ),
        );
      }
    }
  }

  Future<void> _loadSeriesSection(
    MovieSection section, {
    required bool force,
  }) async {
    final current = state.asData?.value;
    if (current == null) {
      return;
    }
    final generation = (_sectionLoadGenerations[section] ?? 0) + 1;
    _sectionLoadGenerations[section] = generation;
    // 同上：首次加载才展示骨架，强制刷新静默合并。
    if (!current.loadedSections.contains(section)) {
      final loading = Set<MovieSection>.from(current.loadingSections)
        ..add(section);
      state = AsyncData(current.copyWith(loadingSections: loading));
    }
    try {
      final seriesPage = await _api.seriesByTypePage(
        seriesType: section == MovieSection.anime ? 'ANIME' : 'TV',
        // 关键词必须下发到 SQL 侧：本地只过滤已缓存的一页，搜不到未加载的剧集。
        keyword: _searchKeyword,
      );
      if (!ref.mounted || _sectionLoadGenerations[section] != generation) {
        return;
      }
      final beforeEpisodes = state.asData?.value;
      var episodesLoaded = true;
      if (beforeEpisodes != null && (force || beforeEpisodes.episodePage < 0)) {
        episodesLoaded = await _loadPage(movies: false, firstPage: true);
      }
      if (!ref.mounted || _sectionLoadGenerations[section] != generation) {
        return;
      }
      final latest = state.asData?.value;
      if (latest == null) {
        return;
      }
      final loaded = Set<MovieSection>.from(latest.loadedSections)
        ..add(section);
      final stillLoading = Set<MovieSection>.from(latest.loadingSections)
        ..remove(section);
      // 剧集/动漫各写独立系列字段，互不覆盖；侧边栏计数与分区网格同源。
      final updated =
          section == MovieSection.tvShows
              ? latest.copyWith(
                tvSeries: seriesPage.items,
                tvSeriesPaging: _pagingOf(seriesPage),
              )
              : latest.copyWith(
                animeSeries: seriesPage.items,
                animeSeriesPaging: _pagingOf(seriesPage),
              );
      state = AsyncData(
        updated.copyWith(
          loadedSections: loaded,
          loadingSections: stillLoading,
          clearError: episodesLoaded,
        ),
      );
    } on Exception catch (error) {
      if (!ref.mounted || _sectionLoadGenerations[section] != generation) {
        return;
      }
      final latest = state.asData?.value;
      if (latest != null) {
        final stillLoading = Set<MovieSection>.from(latest.loadingSections)
          ..remove(section);
        state = AsyncData(
          latest.copyWith(
            loadingSections: stillLoading,
            errorMessage: userFacingErrorText(error),
          ),
        );
      }
    }
  }

  Future<MovieCenterState> _loadState() async {
    // 刷新与实时事件可能并发执行：错误收集必须是本次加载的局部变量，
    // 共享实例字段会互相清空或混入对方的分区错误。
    final partialErrors = <String>[];
    final emptyPage = const MediaPage<MovieVideoItem>(
      items: [],
      page: 0,
      size: 36,
      totalElements: 0,
      totalPages: 0,
    );
    final results = await Future.wait([
      _safe(_api.dashboard, MovieDashboard.empty(), partialErrors),
      _safe(
        () => _api.libraryPage(mediaType: 'MOVIE', keyword: _searchKeyword),
        emptyPage,
        partialErrors,
      ),
      // 分集一并拉取：影片管理需要电影+剧集/动漫全集；电影分区仍按 mediaType 过滤。
      _safe(
        () => _api.libraryPage(mediaType: 'EPISODE', keyword: _searchKeyword),
        emptyPage,
        partialErrors,
      ),
      // 预取两类系列列表：侧边栏计数与剧集/动漫分区首屏即有稳定数据
      // （后端 dashboard 的 series 字段恒为空，不能作为计数来源）。
      _safe(
        () => _api.seriesByTypePage(seriesType: 'TV', keyword: _searchKeyword),
        MediaPage<MovieSeries>(
          items: const <MovieSeries>[],
          page: 0,
          size: 50,
          totalElements: 0,
          totalPages: 0,
        ),
        partialErrors,
      ),
      _safe(
        () =>
            _api.seriesByTypePage(seriesType: 'ANIME', keyword: _searchKeyword),
        MediaPage<MovieSeries>(
          items: const <MovieSeries>[],
          page: 0,
          size: 50,
          totalElements: 0,
          totalPages: 0,
        ),
        partialErrors,
      ),
    ]);
    final dashboard = results[0] as MovieDashboard;
    final moviePage = results[1] as MediaPage<MovieVideoItem>;
    final episodePage = results[2] as MediaPage<MovieVideoItem>;
    final tvSeriesPage = results[3] as MediaPage<MovieSeries>;
    final animePage = results[4] as MediaPage<MovieSeries>;
    final mergedItems = <String, MovieVideoItem>{
      for (final item in moviePage.items) item.id: item,
      for (final item in episodePage.items) item.id: item,
    }.values.toList(growable: false);
    return MovieCenterState(
      dashboard: dashboard,
      movies: mergedItems,
      recentItems: dashboard.recentlyAdded,
      continueWatching: dashboard.continueWatching,
      favoriteItems: const [],
      watchHistory: const [],
      collections: const [],
      tasks: const [],
      tvSeries: tvSeriesPage.items,
      animeSeries: animePage.items,
      tvSeriesPaging: _pagingOf(tvSeriesPage),
      animeSeriesPaging: _pagingOf(animePage),
      moviePage: moviePage.page,
      movieHasMore: moviePage.page + 1 < moviePage.totalPages,
      episodePage: episodePage.page,
      episodeHasMore: episodePage.page + 1 < episodePage.totalPages,
      loadedSections: const {MovieSection.movies},
      errorMessage:
          partialErrors.isEmpty ? null : partialErrors.toSet().join('；'),
    );
  }

  Future<T> _safe<T>(
    Future<T> Function() call,
    T fallback,
    List<String> partialErrors,
  ) async {
    try {
      return await call();
    } on Exception catch (e) {
      partialErrors.add(userFacingErrorText(e));
      return fallback;
    }
  }

  void _setError(String message) {
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData(current.copyWith(errorMessage: message));
    }
  }

  void clearError() {
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData(current.copyWith(clearError: true));
    }
  }
}

/// 影视中心的查询条件与条目、收藏、合集命令段；状态与加载留在主文件。
extension MovieCenterCommands on MovieCenterController {
  /// 桌面 For you 的合集入口只加载合集，不切换影视中心的当前分区。
  Future<void> loadCollections() => _loadSection(MovieSection.collections);

  /// 桌面端按需懒加载指定分区，不切换移动端影视中心当前分区。
  Future<void> ensureSectionLoaded(MovieSection section) =>
      _loadSection(section);

  /// 桌面端独立加载下一页电影，不依赖移动端当前所处分区枚举。
  Future<void> loadMoreMovies() => _loadPage(movies: true);

  void selectSection(MovieSection section) {
    _searchDebounce?.cancel();
    final hadSearchKeyword = _searchKeyword.isNotEmpty;
    _searchKeyword = '';
    centerRef.read(movieCenterSectionProvider.notifier).select(section);
    final current = centerState.asData?.value;
    if (current == null) {
      // controller 正在重建（如 apply 完成后实时刷新）：记录待恢复分区，
      // build() 完成后会从 provider / pending 恢复，避免点击被静默丢弃。
      _pendingSection = section;
      return;
    }
    _pendingSection = null;
    centerState = AsyncData(
      current.copyWith(
        section: section,
        searchQuery: '',
        filter: MovieLibraryFilter.all,
        selectedGenres: {},
        clearYearFrom: true,
        clearYearTo: true,
        clearMinRating: true,
      ),
    );
    if (hadSearchKeyword) {
      // 切栏清空服务端检索词后必须重拉未筛选列表，否则已加载分区仍滞留旧检索结果。
      unawaited(refresh());
    } else {
      unawaited(_loadSection(section));
    }
  }

  void setSearchQuery(String query) {
    // 防抖：避免每键一次触发全库检索与整页重建。
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      final current = centerState.asData?.value;
      if (current == null || current.searchQuery == query) {
        return;
      }
      // 关键词先落到数据侧：结果覆盖全库，不再受客户端已加载分页限制。
      _searchKeyword = query;
      centerState = AsyncData(current.copyWith(searchQuery: query));
      unawaited(refresh());
    });
  }

  void cancelSearchDebounce() {
    _searchDebounce?.cancel();
  }

  void setFilter(MovieLibraryFilter filter) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(current.copyWith(filter: filter));
  }

  void toggleGenre(String genre) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    final genres = Set<String>.from(current.selectedGenres);
    if (genres.contains(genre)) {
      genres.remove(genre);
    } else {
      genres.add(genre);
    }
    centerState = AsyncData(current.copyWith(selectedGenres: genres));
  }

  void setYearRange({int? from, int? to}) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(
      current.copyWith(
        yearFrom: from,
        yearTo: to,
        clearYearFrom: from == null && current.yearFrom != null,
        clearYearTo: to == null && current.yearTo != null,
      ),
    );
  }

  void setMinRating(double? rating) {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(
      current.copyWith(
        minRating: rating,
        clearMinRating: rating == null && current.minRating != null,
      ),
    );
  }

  void clearFilters() {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    centerState = AsyncData(
      current.copyWith(
        selectedGenres: {},
        clearYearFrom: true,
        clearYearTo: true,
        clearMinRating: true,
      ),
    );
  }

  void setSort(MovieSortBy sortBy, {bool? ascending}) {
    final current = centerState.asData?.value;
    if (current == null) return;
    centerState = AsyncData(
      current.copyWith(
        sortBy: sortBy,
        sortAscending:
            ascending ??
            (current.sortBy == sortBy ? !current.sortAscending : false),
      ),
    );
  }

  void setViewMode(MovieViewMode mode) {
    final current = centerState.asData?.value;
    if (current == null) return;
    centerState = AsyncData(current.copyWith(viewMode: mode));
  }

  Future<void> createScrapeTask(MovieVideoItem item) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.createScrapeTask(fileNodeId: item.fileNodeId);
      await refresh();
      final refreshed = centerState.asData?.value ?? current;
      centerState = AsyncData(refreshed.copyWith(lastTask: task));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> createScrapeTaskForFileNodeId(String fileNodeId) async {
    try {
      await _api.createScrapeTask(fileNodeId: fileNodeId);
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> probeItem(MovieVideoItem item) async {
    try {
      await _api.probeItem(item.id);
      await refresh();
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> createTranscodeTask(MovieVideoItem item) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.createTranscodeTask(item.id);
      final tasks = await _api.tasks();
      centerState = AsyncData(
        _liveOr(current).copyWith(lastTask: task, tasks: tasks),
      );
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> createAudioExtractTask(MovieVideoItem item) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    try {
      final task = await _api.createTranscodeTask(item.id, audioOnly: true);
      final tasks = await _api.tasks();
      centerState = AsyncData(
        _liveOr(current).copyWith(lastTask: task, tasks: tasks),
      );
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 复制外部视频到 OmniNest（管理员原地晋升或成员另存到个人网盘）。
  Future<ScrapeTask> promoteExternalVideo(
    MovieVideoItem item, {
    String? mode,
  }) async {
    final current = centerState.asData?.value;
    try {
      final task = await _api.promoteExternalVideo(item.id, mode: mode);
      final tasks = await _api.tasks();
      if (current != null && centerRef.mounted) {
        centerState = AsyncData(
          _liveOr(current).copyWith(lastTask: task, tasks: tasks),
        );
      }
      centerRef.invalidate(activeTaskSummaryProvider);
      return task;
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 严格刷新实时事件涉及的影视数据并保留当前视图状态（并发实时事件单飞合并并在尾部补齐一次）。
  Future<void> refreshForRealtime() async {
    final active = _realtimeRefreshInFlight;
    if (active != null) {
      _realtimeRefreshPending = true;
      return active;
    }
    final loop = _drainRealtimeRefresh();
    _realtimeRefreshInFlight = loop;
    try {
      await loop;
    } finally {
      if (identical(_realtimeRefreshInFlight, loop)) {
        _realtimeRefreshInFlight = null;
      }
    }
  }

  Future<void> _drainRealtimeRefresh() async {
    do {
      _realtimeRefreshPending = false;
      final generation = ++_refreshGeneration;
      _moviePageGeneration++;
      _episodePageGeneration++;
      final current = centerState.asData?.value;
      final next = await _loadState();
      if (!centerRef.mounted || generation != _refreshGeneration) {
        return;
      }
      if (next.errorMessage != null) {
        throw StateError(next.errorMessage!);
      }
      _applyRefreshedState(current, next);
      // 分区同样以回写时刻的实况为准：await 期间页面可能已切栏。
      final liveSection =
          centerState.asData?.value.section ??
          _pendingSection ??
          current?.section ??
          MovieSection.movies;
      await _loadSection(liveSection, force: true);
    } while (_realtimeRefreshPending && centerRef.mounted);
  }

  /// 仅刷新影视任务状态，不重载媒体列表或播放器数据（单飞合并并发调用）。
  Future<void> refreshTasksForRealtime() async {
    final active = _tasksRefreshInFlight;
    if (active != null) {
      _tasksRefreshPending = true;
      return active;
    }
    final loop = _drainTasksRefresh();
    _tasksRefreshInFlight = loop;
    try {
      await loop;
    } finally {
      if (identical(_tasksRefreshInFlight, loop)) {
        _tasksRefreshInFlight = null;
      }
    }
  }

  Future<void> _drainTasksRefresh() async {
    do {
      _tasksRefreshPending = false;
      final current = centerState.asData?.value;
      if (current == null || !centerRef.mounted) return;
      final tasks = await _api.tasks();
      if (!centerRef.mounted) return;
      centerState = AsyncData(_liveOr(current).copyWith(tasks: tasks));
    } while (_tasksRefreshPending && centerRef.mounted);
  }

  Future<void> toggleFavorite(
    MovieVideoItem item, {
    bool favorite = true,
  }) async {
    try {
      await _api.favorite(videoItemId: item.id, favorite: favorite);
      await refresh();
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<TaskSubmission> deleteItem(
    MovieVideoItem item, {
    bool cascade = false,
  }) async {
    try {
      final submission = await _api.deleteItem(item.id, cascade: cascade);
      await refresh();
      centerRef.invalidate(activeTaskSummaryProvider);
      unawaited(centerRef.read(taskListProvider.notifier).load());
      return submission;
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 更新影视条目元数据。
  Future<void> updateMetadata({
    required String videoItemId,
    required String title,
    String? originalTitle,
    DateTime? releaseDate,
    String? overview,
    String? posterFileId,
    String? backdropFileId,
    int? runtimeSeconds,
    String metadataStatus = 'MANUAL',
  }) async {
    try {
      await _api.updateMetadata(
        videoItemId: videoItemId,
        title: title,
        originalTitle: originalTitle,
        releaseDate: releaseDate,
        overview: overview,
        posterFileId: posterFileId,
        backdropFileId: backdropFileId,
        runtimeSeconds: runtimeSeconds,
        metadataStatus: metadataStatus,
      );
      await refresh();
      centerRef.invalidate(movieDetailProvider(videoItemId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 幂等设定剧集收藏状态。
  Future<void> setSeriesFavorite(
    String seriesId, {
    required bool favorite,
  }) async {
    try {
      await _api.setSeriesFavorite(seriesId, favorite: favorite);
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 上传并绑定外挂字幕。
  Future<void> uploadSubtitle({
    required String videoItemId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String language,
  }) async {
    try {
      final session = await _api.createUploadSession(
        fileName: fileName,
        sizeBytes: bytes.length,
        mimeType: mimeType,
      );
      final uploadUrl = session.uploadUrl;
      if (uploadUrl != null && uploadUrl.isNotEmpty) {
        await _api.uploadToPresignedUrl(
          presignedUrl: uploadUrl,
          bytes: bytes,
          mimeType: mimeType,
        );
      }
      final completion = await _api.completeUploadSession(
        uploadId: session.uploadId,
      );
      final fileNodeId = await _awaitSubtitleFileNodeId(completion);
      await _api.uploadSubtitle(
        videoItemId: videoItemId,
        fileNodeId: fileNodeId,
        language: language,
        label: fileName,
      );
      centerRef.invalidate(movieSubtitlesProvider(videoItemId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  /// 等待上传完成后的安全扫描晋升，返回可绑定到影视条目的文件节点。
  ///
  /// 扫描中只有 taskId、没有 fileNodeId；直接拿完成响应里的节点字段会让
  /// 后续绑定恒定收到空 UUID 并返回 400。
  Future<String> _awaitSubtitleFileNodeId(
    FileUploadCompleteResult completion,
  ) async {
    if (!completion.isScanning) {
      final fileNodeId = completion.fileNodeId;
      if (fileNodeId == null || fileNodeId.isEmpty) {
        throw const AppException(
          code: 'INVALID_RESPONSE',
          message: '上传完成但未返回文件节点，请稍后重试',
        );
      }
      return fileNodeId;
    }
    final taskId = completion.taskId;
    if (taskId == null || taskId.isEmpty) {
      throw completion.scanFailedException('安全扫描任务缺失，请稍后重试');
    }
    final task = await centerRef
        .read(taskApiProvider)
        .waitForTerminal(
          taskId,
          timeout: const Duration(minutes: 2),
          interval: const Duration(seconds: 1),
        );
    if (task.status != 'COMPLETED') {
      throw completion.scanFailedException(task.errorMessage);
    }
    final payload =
        task.result == null
            ? const <String, dynamic>{}
            : jsonDecode(task.result!) as Map<String, dynamic>;
    final fileNodeId = payload['fileNodeId']?.toString();
    if (fileNodeId == null || fileNodeId.isEmpty) {
      throw completion.scanFailedException('安全扫描完成但未返回文件节点');
    }
    return fileNodeId;
  }

  /// 删除外挂字幕。
  Future<void> deleteSubtitle({
    required String videoItemId,
    required String subtitleId,
  }) async {
    try {
      await _api.deleteSubtitle(subtitleId);
      centerRef.invalidate(movieSubtitlesProvider(videoItemId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> deleteHistoryItem(MovieWatchHistory entry) async {
    try {
      await _api.deleteHistoryItem(entry.id);
      // 本地移除保持已加载窗口，避免全量重拉清掉滚动累积；当前页被删空
      // 时由下次触底续页自然补齐。
      final current = centerState.asData?.value;
      if (current != null) {
        centerState = AsyncData(
          current.copyWith(
            watchHistory:
                current.watchHistory.where((h) => h.id != entry.id).toList(),
          ),
        );
      }
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> clearHistory() async {
    try {
      await _api.clearHistory();
      final current = centerState.asData?.value;
      if (current != null) {
        centerState = AsyncData(
          current.copyWith(
            watchHistory: const [],
            historyPaging: const ListPaging(),
          ),
        );
      }
      centerRef.invalidate(movieDashboardProvider);
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 按清空前快照重建播放进度，供桌面清空历史后的 Undo 使用。
  Future<void> restoreHistory(List<MovieWatchHistory> snapshot) async {
    try {
      for (final entry in snapshot) {
        await _api.updateProgress(
          videoItemId: entry.videoItemId,
          positionSeconds: entry.positionSeconds,
          durationSeconds: entry.durationSeconds,
          completed: entry.completed,
          requireWritePermission: true,
        );
      }
      await refresh();
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> createCollection({
    required String name,
    String? description,
    String? coverFileId,
  }) async {
    await _api.createCollection(
      name: name,
      description: description,
      coverFileId: coverFileId,
    );
    await refresh();
  }

  Future<List<MovieVideoItem>> collectionItems(String collectionId) async {
    return _api.collectionItems(collectionId);
  }

  /// 拉取合集添加选择器的电影候选列表（最近更新前 100 部）。
  ///
  /// 剧集/动漫为系列实体，后端合集条目仅支持视频条目，故只返回电影。
  Future<List<MovieVideoItem>> loadMovieCandidates() async {
    final page = await _api.libraryPage(mediaType: 'MOVIE', page: 0, size: 100);
    return page.items.where((item) => item.mediaType == 'MOVIE').toList();
  }

  /// 收藏分区同时拉取影片收藏与系列（剧集/动漫）收藏首页：滚动加载续页。
  Future<List<Object>> _loadFavoriteLists() async {
    final favorites = await Future.wait([
      _api.favoritesPage(),
      _api.favoriteSeriesPage(),
    ]);
    return [favorites[0], favorites[1]];
  }

  /// 更新系列（剧集/动漫）的可编辑元数据。
  Future<void> updateSeriesMetadata({
    required String seriesId,
    required String title,
    String? overview,
    String? seriesType,
    DateTime? firstAirDate,
    double? rating,
    List<String>? genres,
    List<String>? cast,
    String? runtime,
    String? posterUrl,
    List<int>? posterBytes,
    String? posterFileName,
    String? posterFileId,
    bool clearPoster = false,
    bool restoreOriginal = false,
  }) async {
    try {
      final uploadedPosterId =
          posterBytes == null
              ? posterFileId
              : await _api.uploadPoster(
                bytes: posterBytes,
                fileName: posterFileName ?? 'poster.jpg',
              );
      await _api.updateSeriesMetadata(
        seriesId: seriesId,
        title: title,
        overview: overview,
        seriesType: seriesType,
        firstAirDate: firstAirDate,
        rating: rating,
        genres: genres,
        cast: cast,
        runtime: runtime,
        posterUrl: uploadedPosterId != null ? null : posterUrl,
        posterFileId: uploadedPosterId,
        clearPoster: clearPoster && uploadedPosterId == null,
        restoreOriginal: restoreOriginal,
      );
      await refresh();
      centerRef.invalidate(movieSeriesDetailProvider(seriesId));
    } on Exception catch (error) {
      _setError(userFacingErrorText(error));
      rethrow;
    }
  }

  Future<void> addCollectionItem({
    required String collectionId,
    required String videoItemId,
  }) async {
    try {
      await _api.addCollectionItem(
        collectionId: collectionId,
        videoItemId: videoItemId,
      );
      await refresh();
      centerRef.invalidate(collectionItemsProvider(collectionId));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> removeCollectionItem({
    required String collectionId,
    required String videoItemId,
  }) async {
    try {
      await _api.removeCollectionItem(
        collectionId: collectionId,
        videoItemId: videoItemId,
      );
      await refresh();
      centerRef.invalidate(collectionItemsProvider(collectionId));
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  Future<void> deleteCollection(String collectionId) async {
    try {
      await _api.deleteCollection(collectionId);
      await refresh();
    } on Exception catch (e) {
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }
}

/// 库源策略更新复用来源元数据，避免桌面卡片直接调用网络层。
extension VideoLibrarySourcePolicyActions on VideoLibrarySourceActions {
  Future<void> updateImportPolicy({
    required VideoLibrarySource source,
    required String importPolicy,
  }) async {
    await _api.updateLibrarySource(
      sourceId: source.id,
      name: source.name,
      relativeRoot: source.relativeRoot,
      libraryType: source.libraryType,
      enabled: source.enabled,
      importPolicy: importPolicy,
    );
    ref.invalidate(videoLibrarySourcesProvider);
  }
}

/// 分页页对象到滚动加载状态的映射。
ListPaging _pagingOf<T>(MediaPage<T> page) => ListPaging(
  page: page.page,
  hasMore: page.page + 1 < page.totalPages,
  total: page.totalElements,
);

/// 影视中心的分页续载段；状态读写经 centerState/centerRef 出口。
extension MovieCenterPaging on MovieCenterController {
  /// 通用续页：拉取 page+1 追加去重；门闩经 [onPaging] 回写状态，
  /// 失败回滚等待下次触底。
  Future<void> _appendPage<T>({
    required List<T> currentItems,
    required ListPaging paging,
    required String Function(T item) keyOf,
    required Future<MediaPage<T>> Function(int page) fetch,
    required void Function(ListPaging paging) onPaging,
    required void Function(List<T> items, ListPaging paging) apply,
  }) async {
    if (!paging.hasMore || paging.isLoadingMore) {
      return;
    }
    final generation = _refreshGeneration;
    onPaging(paging.copyWith(isLoadingMore: true));
    try {
      final next = await fetch(paging.page + 1);
      if (!centerRef.mounted || generation != _refreshGeneration) {
        return;
      }
      final seen = currentItems.map(keyOf).toSet();
      apply(<T>[
        ...currentItems,
        ...next.items.where((item) => !seen.contains(keyOf(item))),
      ], _pagingOf(next));
    } on Exception {
      if (centerRef.mounted && generation == _refreshGeneration) {
        onPaging(paging);
      }
    }
  }

  /// 观看历史续页。
  Future<void> loadMoreHistory() async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    await _appendPage(
      currentItems: current.watchHistory,
      paging: current.historyPaging,
      keyOf: (item) => item.id,
      fetch: (page) => _api.historyPage(page: page),
      onPaging: (paging) => _setHistoryPaging(paging),
      apply: (items, paging) {
        final latest = centerState.asData?.value;
        if (latest != null) {
          centerState = AsyncData(
            latest.copyWith(watchHistory: items, historyPaging: paging),
          );
        }
      },
    );
  }

  /// 确保收藏条目已加载。
  ///
  /// 收藏 chip 是电影分区内的本地视图，而收藏列表只在进入收藏分区时取数：
  /// 从未访问过收藏分区时 [favoritesPaging] 的 page 仍是 -1，直接切视图只会
  /// 得到空网格，且续页门闩为 false 永远不再请求。
  Future<void> ensureFavoritesLoaded() async {
    final current = centerState.asData?.value;
    if (current == null || current.favoritesPaging.page >= 0) {
      return;
    }
    await _loadSection(MovieSection.favorites);
  }

  /// 收藏视频续页。
  Future<void> loadMoreFavorites() async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    await _appendPage(
      currentItems: current.favoriteItems,
      paging: current.favoritesPaging,
      keyOf: (item) => item.id,
      fetch: (page) => _api.favoritesPage(page: page),
      onPaging: (paging) => _setFavoritesPaging(paging),
      apply: (items, paging) {
        final latest = centerState.asData?.value;
        if (latest != null) {
          centerState = AsyncData(
            latest.copyWith(favoriteItems: items, favoritesPaging: paging),
          );
        }
      },
    );
  }

  /// 收藏系列续页。
  Future<void> loadMoreFavoriteSeries() async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    await _appendPage(
      currentItems: current.favoriteSeries,
      paging: current.favoriteSeriesPaging,
      keyOf: (item) => item.id,
      fetch: (page) => _api.favoriteSeriesPage(page: page),
      onPaging: (paging) => _setFavoriteSeriesPaging(paging),
      apply: (items, paging) {
        final latest = centerState.asData?.value;
        if (latest != null) {
          centerState = AsyncData(
            latest.copyWith(
              favoriteSeries: items,
              favoriteSeriesPaging: paging,
            ),
          );
        }
      },
    );
  }

  /// 剧集/动漫系列网格续页。
  Future<void> loadMoreSeries({required bool anime}) async {
    final current = centerState.asData?.value;
    if (current == null) {
      return;
    }
    await _appendPage(
      currentItems: anime ? current.animeSeries : current.tvSeries,
      paging: anime ? current.animeSeriesPaging : current.tvSeriesPaging,
      keyOf: (item) => item.id,
      fetch:
          (page) => _api.seriesByTypePage(
            seriesType: anime ? 'ANIME' : 'TV',
            keyword: _searchKeyword,
            page: page,
          ),
      onPaging: (paging) => _setSeriesPaging(anime: anime, paging: paging),
      apply: (items, paging) {
        final latest = centerState.asData?.value;
        if (latest != null) {
          centerState = AsyncData(
            anime
                ? latest.copyWith(animeSeries: items, animeSeriesPaging: paging)
                : latest.copyWith(tvSeries: items, tvSeriesPaging: paging),
          );
        }
      },
    );
  }

  void _setHistoryPaging(ListPaging paging) {
    final latest = centerState.asData?.value;
    if (latest != null) {
      centerState = AsyncData(latest.copyWith(historyPaging: paging));
    }
  }

  void _setFavoritesPaging(ListPaging paging) {
    final latest = centerState.asData?.value;
    if (latest != null) {
      centerState = AsyncData(latest.copyWith(favoritesPaging: paging));
    }
  }

  void _setFavoriteSeriesPaging(ListPaging paging) {
    final latest = centerState.asData?.value;
    if (latest != null) {
      centerState = AsyncData(latest.copyWith(favoriteSeriesPaging: paging));
    }
  }

  void _setSeriesPaging({required bool anime, required ListPaging paging}) {
    final latest = centerState.asData?.value;
    if (latest != null) {
      centerState = AsyncData(
        anime
            ? latest.copyWith(animeSeriesPaging: paging)
            : latest.copyWith(tvSeriesPaging: paging),
      );
    }
  }
}

/// 批量扫描结果：成功/失败计数与最后一条错误摘要。
class ScanAllResult {
  const ScanAllResult({
    required this.success,
    required this.failed,
    this.lastError,
  });

  final int success;
  final int failed;
  final String? lastError;
}

extension VideoLibrarySourceReclassify on VideoLibrarySourceActions {
  Future<void> reclassify({
    required String sourceId,
    required VideoLibraryType libraryType,
  }) async {
    await _api.reclassifyLibrarySource(
      sourceId: sourceId,
      libraryType: libraryType,
    );
    ref.invalidate(videoLibrarySourcesProvider);
    ref.invalidate(latestMediaScanRunProvider(sourceId));
    ref.invalidate(movieDashboardProvider);
    ref.invalidate(movieCenterControllerProvider);
  }
}
