import 'dart:async';
import 'package:omninest/app/session/session_epoch.dart';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/photos/application/photo_center_models.dart';
import 'package:omninest/features/photos/application/photo_detail_memory_cache.dart';
import 'package:omninest/features/photos/application/photo_paged_list_controller.dart';
import 'package:omninest/features/photos/application/photo_repository_providers.dart';
import 'package:omninest/features/photos/application/photo_viewer_providers.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/domain/photo_batch_download_ticket.dart';
import 'package:omninest/features/photos/domain/photo_batch_task.dart';
import 'package:omninest/features/photos/domain/photo_edit_version.dart';
import 'package:omninest/features/photos/domain/photo_group.dart';
import 'package:omninest/features/photos/domain/photo_repository.dart';
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/domain/photo_timeline.dart';
import 'package:omninest/features/photos/platform/photo_save_channel.dart';
import 'package:omninest/features/tasks/application/task_controller.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

export 'package:omninest/features/photos/application/photo_album_picker_controller.dart';
export 'package:omninest/features/photos/application/photo_browse_scope.dart';
export 'package:omninest/features/photos/application/photo_center_models.dart';
export 'package:omninest/features/photos/application/photo_detail_memory_cache.dart';
export 'package:omninest/features/photos/application/photo_paged_list_controller.dart';
export 'package:omninest/features/photos/application/photo_period_controller.dart';
export 'package:omninest/features/photos/application/photo_repository_providers.dart';
export 'package:omninest/features/photos/platform/photo_save_channel.dart';
export 'package:omninest/features/photos/application/photo_viewer_providers.dart';

part 'photo_controller_commands.dart';

part 'photo_center_providers.dart';

enum _ImportTaskPollOutcome { completed, failed, pending, unavailable }

final photoAlbumsProvider = FutureProvider<List<PhotoAlbum>>((ref) async {
  ref.watch(sessionEpochProvider);
  final page = await ref
      .watch(photoRepositoryProvider)
      .listAlbumsPage(size: 100);
  return page.items;
});

/// Frame 地点视图的分组来源：服务端按城市聚合地点与张数。
///
/// 不能由已加载照片在前端分组：窗口之外的地点根本不出现，张数也只反映已加载部分。
final photoLocationGroupsProvider = FutureProvider<List<PhotoGroup>>((ref) {
  return _loadPhotoLocationGroups(ref);
});

typedef PhotoLocationDateRange = ({DateTime start, DateTime end});

Future<List<PhotoGroup>> _loadPhotoLocationGroups(
  Ref ref, {
  DateTime? startDate,
  DateTime? endDate,
}) async {
  ref.watch(sessionEpochProvider);
  final repository = ref.watch(photoRepositoryProvider);
  final first = await repository.getGroups(
    GroupBy.location.value,
    size: 100,
    startDate: startDate,
    endDate: endDate,
  );
  final groups = <PhotoGroup>[...first.items];
  var page = first.page;
  var totalPages = first.totalPages;
  while (page + 1 < totalPages) {
    final next = await repository.getGroups(
      GroupBy.location.value,
      page: page + 1,
      size: 100,
      startDate: startDate,
      endDate: endDate,
    );
    groups.addAll(next.items);
    page = next.page;
    totalPages = next.totalPages;
    if (next.items.isEmpty) break;
  }
  return groups;
}

final photoLocationGroupsForRangeProvider = FutureProvider.autoDispose
    .family<List<PhotoGroup>, PhotoLocationDateRange?>((ref, range) {
      if (range == null) {
        return ref.watch(photoLocationGroupsProvider.future);
      }
      return _loadPhotoLocationGroups(
        ref,
        startDate: range.start,
        endDate: range.end,
      );
    });

final photoDetailProvider = FutureProvider.autoDispose
    .family<PhotoItem, String>((ref, photoId) async {
      ref.watch(sessionEpochProvider);
      final link = ref.keepAlive();
      Timer? expireTimer;
      // 仅在无监听后短时保活（短于签名 URL 有效期），避免无界内存泄漏与长期缓存过期签名。
      ref.onCancel(() {
        expireTimer?.cancel();
        expireTimer = Timer(const Duration(minutes: 4), link.close);
      });
      ref.onResume(() {
        expireTimer?.cancel();
        expireTimer = null;
      });
      ref.onDispose(() {
        expireTimer?.cancel();
      });
      try {
        final photo = await ref
            .watch(photoRepositoryProvider)
            .getPhoto(photoId);
        ref.read(photoDetailMemoryCacheProvider).put(photo);
        return photo;
      } catch (_) {
        link.close();
        rethrow;
      }
    });

final photoAlbumDetailProvider = FutureProvider.autoDispose
    .family<PhotoAlbumDetail, String>((ref, albumId) async {
      ref.watch(sessionEpochProvider);
      final link = ref.keepAlive();
      Timer? expireTimer;
      ref.onCancel(() {
        expireTimer?.cancel();
        expireTimer = Timer(const Duration(minutes: 4), link.close);
      });
      ref.onResume(() {
        expireTimer?.cancel();
        expireTimer = null;
      });
      ref.onDispose(() {
        expireTimer?.cancel();
      });
      try {
        return await ref.watch(photoRepositoryProvider).getAlbumDetail(albumId);
      } catch (_) {
        link.close();
        rethrow;
      }
    });

/// 照片中心控制器
class PhotoCenterController extends AsyncNotifier<PhotoCenterState>
    with PhotoCenterControllerCommands, PhotoCenterCollectionLoaders {
  @override
  PhotoRepository get _repo => ref.read(photoRepositoryProvider);

  @override
  int get requestGeneration => _refreshGeneration;
  Timer? _searchDebounce;
  Future<void>? _realtimeRefreshInFlight;

  @override
  Future<PhotoCenterState> build() async {
    // 换号时以依赖变化语义重建，避免渲染上一账号的旧值。
    ref.watch(sessionEpochProvider);
    // 依赖重建不一定触发 onDispose；显式推进世代，作废上一会话的在途刷新。
    _importRefreshEpoch++;
    _refreshGeneration++;
    ref.onDispose(() {
      _searchDebounce?.cancel();
      _importRefreshEpoch++;
      _refreshGeneration++;
      _importRefreshInFlight = null;
      _realtimeRefreshInFlight = null;
    });
    // 会话重建时状态里仍是上一账号的数据（回收站、时间线、选中项、检索词）：
    // 首屏必须从空状态起步，同会话刷新才允许沿用。
    return _loadState(baseState: PhotoCenterState.empty());
  }

  Future<PhotoCenterState> _loadState({PhotoCenterState? baseState}) async {
    final partialErrors = <String>[];
    final previous = baseState ?? state.asData?.value;
    final results = await Future.wait([
      _safe(_repo.dashboard, PhotoDashboard.empty(), partialErrors),
      _safe(_repo.listPhotos, PhotoPage.empty(), partialErrors),
      _safe(_repo.listFavorites, PhotoPage.empty(), partialErrors),
      _safe(
        () => _repo.listAlbumsPage(),
        PhotoAlbumPage.empty(),
        partialErrors,
      ),
    ]);
    final photoPage = results[1] as PhotoPage;
    final favoritePage = results[2] as PhotoPage;
    final albumPage = results[3] as PhotoAlbumPage;
    return PhotoCenterState(
      dashboard: results[0] as PhotoDashboard,
      photos: photoPage.items,
      favorites: favoritePage.items,
      albums: albumPage.items,
      albumsHasMore: albumPage.hasMore,
      albumsPage: albumPage.page,
      tab: previous?.tab ?? PhotoTab.all,
      libraryView: previous?.libraryView ?? PhotoLibraryView.gridDay,
      frameView: previous?.frameView ?? FrameView.grid,
      selectedPhotoIds: previous?.selectedPhotoIds ?? const {},
      isSelectionMode: previous?.isSelectionMode ?? false,
      groupBy: previous?.groupBy ?? GroupBy.date,
      searchQuery: previous?.searchQuery ?? '',
      timeline: previous?.timeline,
      timelinePage: previous?.timelinePage ?? 0,
      timelineTotalElements: previous?.timelineTotalElements ?? 0,
      trashPhotos: previous?.trashPhotos ?? const [],
      trashTotalElements: previous?.trashTotalElements ?? 0,
      photoPage: photoPage.page,
      favoritePage: favoritePage.page,
      photoTotalElements: photoPage.totalElements,
      favoriteTotalElements: favoritePage.totalElements,
      errorMessage:
          partialErrors.isEmpty ? null : partialErrors.toSet().join('；'),
    );
  }

  /// 取数或远端动作完成后的回写基准。
  ///
  /// 完成回调不得拿 `await` 之前抓的快照整份发布：那段窗口里发生的写入（多选、图库形态、
  /// 续载门闩、已追加的分页窗口、回收站与时间线）会被旧快照无声覆盖，表现为列表闪回旧
  /// 数据或选中态丢失。优先取发布时刻的实况；实况尚未就绪时才退回快照兜底。
  /// 命令 mixin 以抽象成员声明同一个助手，实现只保留本处一份。
  @override
  PhotoCenterState _liveOr(PhotoCenterState? captured) =>
      state.asData?.value ?? captured ?? PhotoCenterState.empty();

  /// 刷新全部数据
  @override
  Future<void> refresh() async {
    _importRefreshEpoch++;
    final generation = ++_refreshGeneration;
    final current = state.asData?.value ?? PhotoCenterState.empty();
    final partialErrors = <String>[];
    final results = await Future.wait([
      _safe(_repo.dashboard, PhotoDashboard.empty(), partialErrors),
      _safe(
        () => _repo.listPhotos(
          query: current.tab == PhotoTab.all ? current.searchQuery : null,
        ),
        PhotoPage.empty(),
        partialErrors,
      ),
      _safe(
        () => _repo.listFavorites(
          query: current.tab == PhotoTab.favorites ? current.searchQuery : null,
        ),
        PhotoPage.empty(),
        partialErrors,
      ),
      _safe(
        () => _repo.listAlbumsPage(),
        PhotoAlbumPage.empty(),
        partialErrors,
      ),
    ]);
    final photoPage = results[1] as PhotoPage;
    final favoritePage = results[2] as PhotoPage;
    final albumPage = results[3] as PhotoAlbumPage;
    if (!ref.mounted || generation != _refreshGeneration) {
      _listRefreshSuperseded = true;
      return;
    }
    final live = _liveOr(current);
    state = AsyncData(
      live.copyWith(
        dashboard: results[0] as PhotoDashboard,
        photos: photoPage.items,
        favorites: favoritePage.items,
        albums: albumPage.items,
        albumsHasMore: albumPage.hasMore,
        albumsPage: albumPage.page,
        photoPage: photoPage.page,
        favoritePage: favoritePage.page,
        photoTotalElements: photoPage.totalElements,
        favoriteTotalElements: favoritePage.totalElements,
        photoRefreshVersion: live.photoRefreshVersion + 1,
        favoriteRefreshVersion: live.favoriteRefreshVersion + 1,
        isLoadingMorePhotos: false,
        isLoadingMoreFavorites: false,
        isLoadingMoreTimeline: false,
        isLoadingGroups: false,
        isLoadingMoreGroups: false,
        isLoadingRelationGraph: false,
        clearPhotoPageError: true,
        clearFavoritePageError: true,
        // copyWith 把 errorMessage 的 null 当作「不修改」，只传 null 清不掉上一轮的
        // 局部错误横幅（会话被吊销后重新登录，仍会显示「已在其他设备登录」）。
        clearError: partialErrors.isEmpty,
        errorMessage:
            partialErrors.isEmpty ? null : partialErrors.toSet().join('；'),
      ),
    );
    // 时间线在移入回收站/恢复后计数会变化：已加载过则强制重载，保证徽章与列表一致。
    if (live.timeline != null) {
      unawaited(loadTimeline(force: true));
    }
  }

  /// 严格刷新实时事件涉及的核心照片数据。
  Future<void> refreshForRealtime() {
    final active = _realtimeRefreshInFlight;
    if (active != null) return active;
    _importRefreshEpoch++;
    final generation = ++_refreshGeneration;
    late final Future<void> future;
    future = _refreshForRealtime(generation);
    _realtimeRefreshInFlight = future;
    unawaited(
      future.then(
        (_) {
          if (identical(_realtimeRefreshInFlight, future)) {
            _realtimeRefreshInFlight = null;
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (identical(_realtimeRefreshInFlight, future)) {
            _realtimeRefreshInFlight = null;
          }
        },
      ),
    );
    return future;
  }

  Future<void> _refreshForRealtime(int generation) async {
    final current = state.asData?.value ?? PhotoCenterState.empty();
    final results = await Future.wait([
      _repo.dashboard(),
      _repo.listPhotos(
        query: current.tab == PhotoTab.all ? current.searchQuery : null,
      ),
      _repo.listFavorites(
        query: current.tab == PhotoTab.favorites ? current.searchQuery : null,
      ),
      _repo.listAlbumsPage(),
    ]);
    if (!ref.mounted || generation != _refreshGeneration) return;
    final photoPage = results[1] as PhotoPage;
    final favoritePage = results[2] as PhotoPage;
    final live = _liveOr(current);
    state = AsyncData(
      live.copyWith(
        dashboard: results[0] as PhotoDashboard,
        photos: _mergeRefreshedPage(
          live.photos,
          photoPage.items,
          photoPage.totalElements,
        ),
        favorites: _mergeRefreshedPage(
          live.favorites,
          favoritePage.items,
          favoritePage.totalElements,
        ),
        albums: (results[3] as PhotoAlbumPage).items,
        albumsHasMore: (results[3] as PhotoAlbumPage).hasMore,
        albumsPage: (results[3] as PhotoAlbumPage).page,
        photoTotalElements: photoPage.totalElements,
        favoriteTotalElements: favoritePage.totalElements,
        photoRefreshVersion: live.photoRefreshVersion + 1,
        favoriteRefreshVersion: live.favoriteRefreshVersion + 1,
        isLoadingMorePhotos: false,
        isLoadingMoreFavorites: false,
        isLoadingMoreTimeline: false,
        isLoadingGroups: false,
        isLoadingMoreGroups: false,
        isLoadingRelationGraph: false,
        clearError: true,
      ),
    );
    if (live.timeline != null) {
      if (!ref.mounted || generation != _refreshGeneration) return;
      await loadTimeline(force: true);
    }
    if (live.groups != null) {
      if (!ref.mounted || generation != _refreshGeneration) return;
      await loadGroups(live.groupBy, force: true);
    }
    // 永久删除由 Worker 异步落库；回收站已加载或当前在回收站视图时必须补查。
    final latest = state.asData?.value;
    final shouldReloadTrash =
        latest != null &&
        (latest.trashPhotos.isNotEmpty ||
            latest.frameView == FrameView.trash ||
            current.frameView == FrameView.trash ||
            current.trashPhotos.isNotEmpty);
    if (shouldReloadTrash) {
      if (!ref.mounted || generation != _refreshGeneration) return;
      await loadTrashPage(force: true);
    }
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

  @override
  void _setError(String message) {
    if (!ref.mounted) return;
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

  /// 切换 Tab
  void selectTab(PhotoTab tab) {
    final current = state.asData?.value;
    if (current == null) return;
    _importRefreshEpoch++;
    _refreshGeneration++;
    state = AsyncData(
      current.copyWith(
        tab: tab,
        searchQuery: '',
        isLoadingMorePhotos: false,
        isLoadingMoreFavorites: false,
      ),
    );
    _searchDebounce?.cancel();
    if (current.searchQuery.isNotEmpty &&
        (tab == PhotoTab.all || tab == PhotoTab.favorites)) {
      unawaited(_reloadVisiblePage(tab, ''));
    }
  }

  /// 切换图库内容形态；时间线与分组视图按需懒加载。
  void setLibraryView(PhotoLibraryView view) {
    final current = state.asData?.value;
    if (current == null || current.libraryView == view) return;
    state = AsyncData(current.copyWith(libraryView: view));
    switch (view) {
      case PhotoLibraryView.timeline:
        if (current.timeline == null) {
          unawaited(loadTimeline());
        }
      case PhotoLibraryView.groups:
        unawaited(loadGroups(current.groupBy));
      case PhotoLibraryView.gridDay || PhotoLibraryView.gridMonth:
        break;
    }
  }

  /// 切换 Frame 设计稿的图库视图；切出当前视图时退出多选模式。
  ///
  /// 收藏视图与图库数据源联动：进入收藏视图切换到收藏 Tab，
  /// 切回其他视图恢复全部照片 Tab。
  void setFrameView(FrameView view) {
    final current = state.asData?.value;
    if (current == null || current.frameView == view) return;
    PhotoTab? targetTab;
    if (view == FrameView.favorites && current.tab != PhotoTab.favorites) {
      targetTab = PhotoTab.favorites;
    }
    if (view != FrameView.favorites && current.tab == PhotoTab.favorites) {
      targetTab = PhotoTab.all;
    }
    final hadQuery = current.searchQuery.trim().isNotEmpty;
    state = AsyncData(
      current.copyWith(
        frameView: view,
        isSelectionMode: false,
        selectedPhotoIds: const {},
        tab: targetTab ?? current.tab,
        searchQuery: targetTab != null ? '' : null,
        isLoadingMorePhotos: false,
        isLoadingMoreFavorites: false,
        isLoadingMoreTimeline: false,
        isLoadingGroups: false,
        isLoadingMoreGroups: false,
        isLoadingRelationGraph: false,
      ),
    );
    _importRefreshEpoch++;
    _refreshGeneration++;
    _searchDebounce?.cancel();
    final tab = targetTab ?? current.tab;
    if (targetTab != null || hadQuery) {
      unawaited(_reloadVisiblePage(tab, ''));
    }
    if (view == FrameView.trash) {
      unawaited(loadTrashPage());
    }
    if (view == FrameView.timeline && current.timeline == null) {
      unawaited(loadTimeline());
    }
    if (view == FrameView.locations) {
      // 每次进入地点视图重取服务端分组：删除或移动照片后卡片计数不能停在旧快照。
      ref.invalidate(photoLocationGroupsProvider);
      ref.invalidate(photoLocationGroupsForRangeProvider);
    }
    _maybeReissueSupersededRefresh();
  }

  /// refresh 结果被切视图/搜索/实时失效作废后，列表可能停留在旧快照
  /// （封面短签名过期即表现为网格空白）；在用户下一次交互时补发一次
  /// 刷新。补发本身再被作废则不再级联，避免事件风暴下死循环。
  void _maybeReissueSupersededRefresh() {
    if (!_listRefreshSuperseded) {
      return;
    }
    _listRefreshSuperseded = false;
    unawaited(refresh());
  }

  /// 全选/取消全选当前视图可见照片；已全选时清空选择。
  void toggleSelectAllVisible() {
    final current = state.asData?.value;
    if (current == null) return;
    final visibleIds = current.visiblePhotos.map((photo) => photo.id).toSet();
    final allSelected =
        visibleIds.isNotEmpty &&
        visibleIds.every(current.selectedPhotoIds.contains);
    final next =
        allSelected
            ? const <String>{}
            : <String>{...current.selectedPhotoIds, ...visibleIds};
    state = AsyncData(current.copyWith(selectedPhotoIds: next));
  }

  /// 批量设定指定照片集合的选中态（用于按日全选与长按拖选）。
  void setPhotosSelected(Iterable<String> photoIds, {required bool selected}) {
    final current = state.asData?.value;
    if (current == null) return;
    final ids = Set<String>.from(current.selectedPhotoIds);
    var changed = false;
    for (final id in photoIds) {
      if (selected) {
        changed = ids.add(id) || changed;
      } else {
        changed = ids.remove(id) || changed;
      }
    }
    if (!changed) return;
    state = AsyncData(current.copyWith(selectedPhotoIds: ids));
  }

  /// 切换分组浏览的维度。
  void setGroupBy(GroupBy groupBy) {
    final current = state.asData?.value;
    if (current == null || current.groupBy == groupBy) return;
    state = AsyncData(current.copyWith(groupBy: groupBy));
    if (current.libraryView == PhotoLibraryView.groups) {
      unawaited(loadGroups(groupBy));
    }
  }

  /// 设置搜索关键字
  void setSearchQuery(String query) {
    final current = state.asData?.value;
    if (current == null) return;
    _importRefreshEpoch++;
    _refreshGeneration++;
    state = AsyncData(
      current.copyWith(
        searchQuery: query,
        isLoadingMorePhotos: false,
        isLoadingMoreFavorites: false,
      ),
    );
    if (current.tab != PhotoTab.all && current.tab != PhotoTab.favorites) {
      return;
    }
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      final latest = state.asData?.value;
      if (latest == null) {
        return;
      }
      final latestQuery = latest.searchQuery;
      if (latestQuery != query) {
        return;
      }
      unawaited(_reloadVisiblePage(latest.tab, latestQuery));
    });
  }

  /// 本地乐观同步中心态的单张收藏标记（由桌面端分页列表或自身调用）。
  void applyFavoriteLocal(
    String photoId,
    bool nextFavorite, {
    PhotoItem? fallbackItem,
  }) {
    final current = state.asData?.value;
    if (current == null) return;
    PhotoItem? seed;
    for (final photo in current.photos) {
      if (photo.id == photoId) {
        seed = photo;
        break;
      }
    }
    seed ??= () {
      for (final photo in current.favorites) {
        if (photo.id == photoId) {
          return photo;
        }
      }
      return fallbackItem;
    }();
    if (seed == null) return;
    final seedWasInFavorites = current.favorites.any(
      (photo) => photo.id == photoId,
    );
    final updated = seed.copyWith(favorite: nextFavorite);
    state = AsyncData(
      current.copyWith(
        photos: [
          for (final photo in current.photos)
            photo.id == photoId ? updated : photo,
        ],
        favorites:
            nextFavorite
                ? [
                  for (final photo in current.favorites)
                    photo.id == photoId ? updated : photo,
                  if (!seedWasInFavorites) updated,
                ]
                : [
                  for (final photo in current.favorites)
                    if (photo.id != photoId) photo,
                ],
      ),
    );
  }

  /// 切换收藏状态。
  ///
  /// [currentFavorite] 必须由调用方传入照片的真实当前值（如详情页持有的
  /// photo.favorite），避免分页快照缺失或过期时把取消收藏误判为收藏。
  ///
  /// 采用乐观更新：同步修补中心态、分页图库、分页收藏与详情缓存，失败按实时状态回滚；
  /// 即使中心控制器尚未加载完成也正常发出远端请求，不再静默丢弃点击。
  Future<void> toggleFavorite(
    String photoId, {
    required bool currentFavorite,
    PhotoItem? fallbackItem,
  }) async {
    final current = state.asData?.value;
    final nextFavorite = !currentFavorite;
    PhotoItem? seed;
    if (current != null) {
      for (final photo in current.photos) {
        if (photo.id == photoId) {
          seed = photo;
          break;
        }
      }
      seed ??= () {
        for (final photo in current.favorites) {
          if (photo.id == photoId) {
            return photo;
          }
        }
        return null;
      }();
    }
    final seedWasInFavorites =
        current?.favorites.any((photo) => photo.id == photoId) ?? false;
    final listSeed =
        ref.exists(photoListProvider)
            ? ref
                .read(photoListProvider.notifier)
                .applyFavoriteLocal(photoId, nextFavorite)
            : null;
    final effectiveSeed = seed ?? listSeed ?? fallbackItem;
    if (ref.exists(photoFavoritesProvider)) {
      ref
          .read(photoFavoritesProvider.notifier)
          .applyFavoriteLocal(photoId, nextFavorite, seed: effectiveSeed);
    }
    if (current != null && seed != null) {
      applyFavoriteLocal(photoId, nextFavorite, fallbackItem: seed);
    }
    final cache = ref.read(photoDetailMemoryCacheProvider);
    final cached = cache.get(photoId);
    if (cached != null) {
      cache.put(cached.copyWith(favorite: nextFavorite));
    } else if (effectiveSeed != null) {
      cache.put(effectiveSeed.copyWith(favorite: nextFavorite));
    }
    try {
      if (currentFavorite) {
        await _repo.removeFavorite(photoId);
      } else {
        await _repo.addFavorite(photoId);
      }
      if (!ref.mounted) return;
      if (ref.exists(photoDetailProvider(photoId))) {
        ref.invalidate(photoDetailProvider(photoId));
      }
    } on Exception catch (e) {
      if (ref.mounted) {
        if (ref.exists(photoListProvider)) {
          ref
              .read(photoListProvider.notifier)
              .applyFavoriteLocal(photoId, currentFavorite);
        }
        if (ref.exists(photoFavoritesProvider)) {
          ref
              .read(photoFavoritesProvider.notifier)
              .applyFavoriteLocal(
                photoId,
                currentFavorite,
                seed: effectiveSeed,
              );
        }
        if (current != null && seed != null) {
          _revertFavoriteOptimistic(
            captured: current,
            photoId: photoId,
            seed: seed,
            seedWasInFavorites: seedWasInFavorites,
          );
        }
        final liveCached = cache.get(photoId);
        if (liveCached != null) {
          cache.put(liveCached.copyWith(favorite: currentFavorite));
        }
      }
      _setError(userFacingErrorText(e));
      rethrow;
    }
  }

  /// 收藏乐观写失败后的收敛。
  ///
  /// 失败回滚只还原这一张照片，发布基准取发布时刻的实况；整份回滚 `await` 前的快照会
  /// 连带丢掉请求窗口内的多选、视图切换与续载写入。seed 缺失时乐观写从未发生，无需回滚。
  void _revertFavoriteOptimistic({
    required PhotoCenterState captured,
    required String photoId,
    required PhotoItem seed,
    required bool seedWasInFavorites,
  }) {
    final live = _liveOr(captured);
    final stillInFavorites = live.favorites.any((photo) => photo.id == photoId);
    state = AsyncData(
      live.copyWith(
        photos: [
          for (final photo in live.photos) photo.id == photoId ? seed : photo,
        ],
        favorites: [
          for (final photo in live.favorites)
            if (photo.id != photoId) photo else if (seedWasInFavorites) seed,
          if (seedWasInFavorites && !stillInFavorites) seed,
        ],
      ),
    );
  }

  /// 提交外部编辑器产出的整图字节，保存为新编辑版本。
  Future<void> applyEditedImage(String photoId, Uint8List bytes) async {
    try {
      await _repo.applyEditedImage(photoId, bytes);
      if (!ref.mounted) return;
      ref.read(photoDetailMemoryCacheProvider).invalidate(photoId);
      ref.invalidate(photoDetailProvider(photoId));
    } on Exception catch (e) {
      if (ref.mounted) {
        _setError(userFacingErrorText(e));
      }
      rethrow;
    }
  }

  /// 为有 GPS 坐标但缺少地名的照片补充逆地理编码。
  Future<void> backfillGeocode(String photoId) async {
    try {
      await _repo.backfillGeocode(photoId);
    } on Exception catch (e) {
      if (ref.mounted) {
        _setError(userFacingErrorText(e));
      }
      rethrow;
    }
  }
}

final photoCenterControllerProvider =
    AsyncNotifierProvider<PhotoCenterController, PhotoCenterState>(
      PhotoCenterController.new,
    );

/// 照片中心各集合加载统一使用的分页大小。
const int _photoCenterPageSize = 50;

typedef _PhotoRequestScope = ({int sessionEpoch, int generation});

_PhotoRequestScope _capturePhotoRequestScope(Ref ref, int generation) => (
  sessionEpoch: ref.read(sessionEpochProvider),
  generation: generation,
);

bool _isCurrentPhotoRequest(
  Ref ref,
  _PhotoRequestScope scope,
  int currentGeneration,
) =>
    ref.mounted &&
    scope.sessionEpoch == ref.read(sessionEpochProvider) &&
    scope.generation == currentGeneration;

/// 照片中心的分页、时间线、分组与关系图谱加载命令。
mixin PhotoCenterCollectionLoaders on AsyncNotifier<PhotoCenterState> {
  PhotoRepository get _repo;
  int get requestGeneration;

  /// 按错误来源重试：首屏重载失败回到第 0 页，续页失败才继续追加。
  Future<void> retryVisiblePage() {
    final current = state.asData?.value;
    if (current == null) return Future<void>.value();
    final errorPage =
        current.tab == PhotoTab.favorites
            ? current.favoritePageErrorPage
            : current.photoPageErrorPage;
    if (errorPage == 0 || errorPage == null) {
      return _reloadVisiblePage(current.tab, current.searchQuery);
    }
    return loadMoreVisiblePhotos();
  }

  /// 加载当前照片页签的下一页。
  Future<void> loadMoreVisiblePhotos() async {
    final current = state.asData?.value;
    if (current == null) return;
    switch (current.tab) {
      case PhotoTab.all:
        await _loadMorePhotos(favorites: false);
        return;
      case PhotoTab.favorites:
        await _loadMorePhotos(favorites: true);
        return;
    }
  }

  Future<void> _loadMorePhotos({required bool favorites}) async {
    final current = state.asData?.value;
    if (current == null) return;
    final loading =
        favorites
            ? current.isLoadingMoreFavorites
            : current.isLoadingMorePhotos;
    final hasMore =
        favorites ? current.hasMoreFavorites : current.hasMorePhotos;
    if (loading || !hasMore) return;
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    final expectedQuery = current.searchQuery.trim();
    final expectedTab = current.tab;
    final nextPage =
        favorites ? current.favoritePage + 1 : current.photoPage + 1;
    state = AsyncData(
      current.copyWith(
        isLoadingMoreFavorites: favorites ? true : null,
        isLoadingMorePhotos: favorites ? null : true,
        clearFavoritePageError: favorites,
        clearPhotoPageError: !favorites,
      ),
    );
    try {
      final page =
          favorites
              ? await _repo.listFavorites(
                query: expectedQuery,
                page: nextPage,
                size: _photoCenterPageSize,
              )
              : await _repo.listPhotos(
                query: expectedQuery,
                page: nextPage,
                size: _photoCenterPageSize,
              );
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.tab != expectedTab ||
          latest.searchQuery.trim() != expectedQuery) {
        return;
      }
      state = AsyncData(
        favorites
            ? latest.copyWith(
              favorites: _appendUnique(latest.favorites, page.items),
              favoritePage: page.page,
              favoriteTotalElements: page.totalElements,
              isLoadingMoreFavorites: false,
            )
            : latest.copyWith(
              photos: _appendUnique(latest.photos, page.items),
              photoPage: page.page,
              photoTotalElements: page.totalElements,
              isLoadingMorePhotos: false,
            ),
      );
    } on Exception catch (error) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null) {
        return;
      }
      final message = userFacingErrorText(error);
      state = AsyncData(
        favorites
            ? latest.copyWith(
              isLoadingMoreFavorites: false,
              favoritePageError: message,
              favoritePageErrorPage: nextPage,
            )
            : latest.copyWith(
              isLoadingMorePhotos: false,
              photoPageError: message,
              photoPageErrorPage: nextPage,
            ),
      );
    }
  }

  Future<void> _reloadVisiblePage(PhotoTab tab, String query) async {
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    try {
      final page =
          tab == PhotoTab.favorites
              ? await _repo.listFavorites(
                query: query,
                size: _photoCenterPageSize,
              )
              : await _repo.listPhotos(
                query: query,
                size: _photoCenterPageSize,
              );
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.tab != tab ||
          latest.searchQuery != query) {
        return;
      }
      state = AsyncData(
        tab == PhotoTab.favorites
            ? latest.copyWith(
              favorites: page.items,
              favoritePage: page.page,
              favoriteTotalElements: page.totalElements,
              favoriteRefreshVersion: latest.favoriteRefreshVersion + 1,
              clearFavoritePageError: true,
            )
            : latest.copyWith(
              photos: page.items,
              photoPage: page.page,
              photoTotalElements: page.totalElements,
              photoRefreshVersion: latest.photoRefreshVersion + 1,
              clearPhotoPageError: true,
            ),
      );
    } on Exception catch (error) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.tab != tab ||
          latest.searchQuery != query) {
        return;
      }
      final message = userFacingErrorText(error);
      state = AsyncData(
        tab == PhotoTab.favorites
            ? latest.copyWith(
              favoritePageError: message,
              favoritePageErrorPage: 0,
            )
            : latest.copyWith(photoPageError: message, photoPageErrorPage: 0),
      );
    }
  }

  List<PhotoItem> _appendUnique(
    List<PhotoItem> existing,
    List<PhotoItem> incoming,
  ) {
    final seen = existing.map((item) => item.id).toSet();
    return <PhotoItem>[
      ...existing,
      ...incoming.where((item) => seen.add(item.id)),
    ];
  }

  List<PhotoItem> _mergeRefreshedPage(
    List<PhotoItem> existing,
    List<PhotoItem> firstPage,
    int totalElements,
  ) {
    final merged = _appendUnique(firstPage, existing);
    var targetLength =
        existing.length > firstPage.length ? existing.length : firstPage.length;
    if (targetLength > totalElements) {
      targetLength = totalElements;
    }
    return merged.take(targetLength).toList(growable: false);
  }

  Future<void> retryTimeline() {
    final current = state.asData?.value;
    if (current == null) return Future<void>.value();
    return current.timelinePageErrorPage == 0 ||
            current.timelinePageErrorPage == null
        ? loadTimeline(force: true)
        : loadMoreTimeline();
  }

  /// 加载首个时间线月份页。
  Future<void> loadTimeline({bool force = false}) async {
    final current = state.asData?.value;
    if (current == null) return;
    if (current.timeline != null && !force) return;
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    try {
      final page = await _repo.getTimeline(size: _photoCenterPageSize);
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null) {
        return;
      }
      final entries =
          force && latest.timeline != null
              ? _mergeRefreshedTimeline(
                latest.timeline!.monthEntries,
                page.items,
                page.totalElements,
              )
              : page.items;
      state = AsyncData(
        latest.copyWith(
          timeline: PhotoTimeline.fromMonthEntries(entries),
          timelinePage: force ? latest.timelinePage : page.page,
          timelineTotalElements: page.totalElements,
          clearTimelinePageError: true,
        ),
      );
    } on Exception catch (e) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          timelinePageError: userFacingErrorText(e),
          timelinePageErrorPage: 0,
        ),
      );
    }
  }

  /// 加载下一页时间线月份，并保留当前滚动位置。
  Future<void> loadMoreTimeline() async {
    final current = state.asData?.value;
    if (current == null ||
        current.timeline == null ||
        current.isLoadingMoreTimeline ||
        !current.hasMoreTimeline) {
      return;
    }
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    state = AsyncData(
      current.copyWith(
        isLoadingMoreTimeline: true,
        clearTimelinePageError: true,
      ),
    );
    try {
      final page = await _repo.getTimeline(
        page: current.timelinePage + 1,
        size: _photoCenterPageSize,
      );
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.timeline == null) {
        return;
      }
      final entries = _appendUniqueTimeline(
        latest.timeline!.monthEntries,
        page.items,
      );
      state = AsyncData(
        latest.copyWith(
          timeline: PhotoTimeline.fromMonthEntries(entries),
          timelinePage: page.page,
          timelineTotalElements: page.totalElements,
          isLoadingMoreTimeline: false,
          clearTimelinePageError: true,
        ),
      );
    } on Exception catch (e) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          isLoadingMoreTimeline: false,
          timelinePageError: userFacingErrorText(e),
          timelinePageErrorPage: current.timelinePage + 1,
        ),
      );
    }
  }

  List<PhotoTimelineMonthEntry> _appendUniqueTimeline(
    List<PhotoTimelineMonthEntry> existing,
    List<PhotoTimelineMonthEntry> incoming,
  ) {
    final seen = existing.map((item) => item.key).toSet();
    return [...existing, ...incoming.where((item) => seen.add(item.key))];
  }

  List<PhotoTimelineMonthEntry> _mergeRefreshedTimeline(
    List<PhotoTimelineMonthEntry> existing,
    List<PhotoTimelineMonthEntry> firstPage,
    int totalElements,
  ) {
    final seen = firstPage.map((item) => item.key).toSet();
    final merged = [
      ...firstPage,
      ...existing.where((item) => seen.add(item.key)),
    ];
    var targetLength =
        existing.length > firstPage.length ? existing.length : firstPage.length;
    if (targetLength > totalElements) targetLength = totalElements;
    return merged.take(targetLength).toList(growable: false);
  }

  /// 加载关系图谱节点与边（自洽数据，不依赖分页列表）。
  Future<void> loadRelationGraph({bool force = false}) async {
    final current = state.asData?.value;
    if (current == null) return;
    if (!force && current.relationGraph.nodes.isNotEmpty) return;
    if (current.isLoadingRelationGraph) return;
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    state = AsyncData(
      current.copyWith(
        isLoadingRelationGraph: true,
        clearRelationGraphError: true,
      ),
    );
    try {
      final graph = await _repo.getRelationGraph();
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          relationGraph: graph,
          isLoadingRelationGraph: false,
          clearRelationGraphError: true,
        ),
      );
    } on Exception catch (e) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          isLoadingRelationGraph: false,
          relationGraphError: userFacingErrorText(e),
        ),
      );
    }
  }

  /// 加载指定维度的首个分组页。
  Future<void> loadGroups(GroupBy by, {bool force = false}) async {
    final current = state.asData?.value;
    if (current == null) return;
    if (current.groups != null && current.groupBy == by && !force) return;
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    state = AsyncData(
      current.copyWith(
        groups: current.groupBy == by ? current.groups : const [],
        groupBy: by,
        isLoadingGroups: true,
        isLoadingMoreGroups: false,
        clearGroupPageError: true,
      ),
    );
    try {
      final page = await _repo.getGroups(by.value, size: _photoCenterPageSize);
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.groupBy != by) {
        return;
      }
      final groups =
          force && latest.groups != null
              ? _mergeRefreshedGroups(
                latest.groups!,
                page.items,
                page.totalElements,
              )
              : page.items;
      state = AsyncData(
        latest.copyWith(
          groups: groups,
          groupBy: by,
          groupPage: force ? latest.groupPage : page.page,
          groupTotalElements: page.totalElements,
          isLoadingGroups: false,
          clearGroupPageError: true,
        ),
      );
    } on Exception catch (e) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.groupBy != by) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          isLoadingGroups: false,
          groupPageError: userFacingErrorText(e),
        ),
      );
    }
  }

  /// 加载当前维度的下一页分组。
  Future<void> loadMoreGroups() async {
    final current = state.asData?.value;
    if (current == null ||
        current.groups == null ||
        current.isLoadingGroups ||
        current.isLoadingMoreGroups ||
        !current.hasMoreGroups) {
      return;
    }
    final requestScope = _capturePhotoRequestScope(ref, requestGeneration);
    state = AsyncData(
      current.copyWith(isLoadingMoreGroups: true, clearGroupPageError: true),
    );
    try {
      final page = await _repo.getGroups(
        current.groupBy.value,
        page: current.groupPage + 1,
        size: _photoCenterPageSize,
      );
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.groupBy != current.groupBy) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          groups: _appendUniqueGroups(latest.groups ?? const [], page.items),
          groupPage: page.page,
          groupTotalElements: page.totalElements,
          isLoadingMoreGroups: false,
          clearGroupPageError: true,
        ),
      );
    } on Exception catch (e) {
      final latest = state.asData?.value;
      if (!_isCurrentPhotoRequest(ref, requestScope, requestGeneration) ||
          latest == null ||
          latest.groupBy != current.groupBy) {
        return;
      }
      state = AsyncData(
        latest.copyWith(
          isLoadingMoreGroups: false,
          groupPageError: userFacingErrorText(e),
        ),
      );
    }
  }

  List<PhotoGroup> _appendUniqueGroups(
    List<PhotoGroup> existing,
    List<PhotoGroup> incoming,
  ) {
    final seen = existing.map((group) => group.groupKey).toSet();
    return [
      ...existing,
      ...incoming.where((group) => seen.add(group.groupKey)),
    ];
  }

  List<PhotoGroup> _mergeRefreshedGroups(
    List<PhotoGroup> existing,
    List<PhotoGroup> firstPage,
    int totalElements,
  ) {
    final seen = firstPage.map((group) => group.groupKey).toSet();
    final merged = [
      ...firstPage,
      ...existing.where((group) => seen.add(group.groupKey)),
    ];
    var targetLength =
        existing.length > firstPage.length ? existing.length : firstPage.length;
    if (targetLength > totalElements) targetLength = totalElements;
    return merged.take(targetLength).toList(growable: false);
  }
}
