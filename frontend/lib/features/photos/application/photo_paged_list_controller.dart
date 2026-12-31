import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/photos/application/photo_repository_providers.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_repository.dart';

final photoListProvider = AsyncNotifierProvider<PhotoListController, PhotoPage>(
  PhotoListController.new,
);

final photoFavoritesProvider =
    AsyncNotifierProvider<PhotoFavoritesController, PhotoPage>(
      PhotoFavoritesController.new,
    );

abstract base class _PagedPhotoListController extends AsyncNotifier<PhotoPage> {
  int _generation = 0;
  bool _loadingMore = false;

  Future<PhotoPage> loadFirstPage();

  Future<PhotoPage> loadPage({required int page, required int size});

  @override
  Future<PhotoPage> build() {
    ref.watch(sessionEpochProvider);
    _generation++;
    _loadingMore = false;
    return loadFirstPage();
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (_loadingMore || current == null || !current.hasMore) return;
    _loadingMore = true;
    final generation = _generation;
    try {
      final next = await loadPage(page: current.page + 1, size: current.size);
      if (!ref.mounted || generation != _generation) return;
      final live = state.asData?.value;
      if (live == null || next.page <= live.page) return;
      final seen = live.items.map((photo) => photo.id).toSet();
      state = AsyncData(
        PhotoPage(
          items: List<PhotoItem>.unmodifiable([
            ...live.items,
            ...next.items.where((photo) => seen.add(photo.id)),
          ]),
          page: next.page,
          size: next.size,
          totalElements: next.totalElements,
          totalPages: next.totalPages,
        ),
      );
    } finally {
      if (generation == _generation) _loadingMore = false;
    }
  }

  /// 本地零延迟移出已删除照片，保证桌面相册流/收藏页与回收站操作即刻同步。
  void removePhotosLocal(Set<String> ids) {
    if (ids.isEmpty) return;
    final current = state.asData?.value;
    if (current == null) return;
    final remaining = current.items
        .where((photo) => !ids.contains(photo.id))
        .toList(growable: false);
    final removed = current.items.length - remaining.length;
    if (removed == 0) return;
    final nextTotal =
        current.totalElements >= removed ? current.totalElements - removed : 0;
    state = AsyncData(
      PhotoPage(
        items: List<PhotoItem>.unmodifiable(remaining),
        page: current.page,
        size: current.size,
        totalElements: nextTotal,
        totalPages: current.totalPages,
      ),
    );
  }

  /// 封面签名过期或外部变更时静默拉取首页并按 id 合并刷新，保留用户已翻页长度。
  Future<void> refreshSilently() async {
    final current = state.asData?.value;
    if (current == null) return;
    final generation = _generation;
    final refreshed = await loadPage(page: 0, size: current.size);
    if (!ref.mounted || generation != _generation) return;
    final live = state.asData?.value;
    if (live == null) return;
    final byId = <String, PhotoItem>{
      for (final item in refreshed.items) item.id: item,
    };
    final merged = <PhotoItem>[
      ...refreshed.items,
      for (final old in live.items)
        if (!byId.containsKey(old.id)) old,
    ];
    state = AsyncData(
      PhotoPage(
        items: List<PhotoItem>.unmodifiable(merged),
        page: live.page,
        size: live.size,
        totalElements: refreshed.totalElements,
        totalPages: refreshed.totalPages,
      ),
    );
  }
}

final class PhotoListController extends _PagedPhotoListController {
  PhotoRepository get _repository => ref.read(photoRepositoryProvider);

  @override
  Future<PhotoPage> loadFirstPage() =>
      ref.watch(photoRepositoryProvider).listPhotos();

  @override
  Future<PhotoPage> loadPage({required int page, required int size}) =>
      _repository.listPhotos(page: page, size: size);

  /// 本地零延迟乐观更新单张照片的收藏态，避免等待远端往返或全页刷新造成卡顿。
  PhotoItem? applyFavoriteLocal(String photoId, bool favorite) {
    final current = state.asData?.value;
    if (current == null) return null;
    final index = current.items.indexWhere((photo) => photo.id == photoId);
    if (index < 0) return null;
    final previous = current.items[index];
    if (previous.favorite == favorite) return previous;
    final updated = List<PhotoItem>.of(current.items);
    updated[index] = previous.copyWith(favorite: favorite);
    state = AsyncData(
      PhotoPage(
        items: List<PhotoItem>.unmodifiable(updated),
        page: current.page,
        size: current.size,
        totalElements: current.totalElements,
        totalPages: current.totalPages,
      ),
    );
    return previous;
  }
}

final class PhotoFavoritesController extends _PagedPhotoListController {
  PhotoRepository get _repository => ref.read(photoRepositoryProvider);

  @override
  Future<PhotoPage> loadFirstPage() =>
      ref.watch(photoRepositoryProvider).listFavorites();

  @override
  Future<PhotoPage> loadPage({required int page, required int size}) =>
      _repository.listFavorites(page: page, size: size);

  /// 本地零延迟同步收藏页列表：新增时置顶补入、取消时即时移出并维护计数。
  void applyFavoriteLocal(String photoId, bool favorite, {PhotoItem? seed}) {
    final current = state.asData?.value;
    if (current == null) return;
    final existingIndex = current.items.indexWhere(
      (photo) => photo.id == photoId,
    );
    if (favorite) {
      if (existingIndex >= 0) {
        final existing = current.items[existingIndex];
        if (existing.favorite) return;
        final updated = List<PhotoItem>.of(current.items);
        updated[existingIndex] = existing.copyWith(favorite: true);
        state = AsyncData(
          PhotoPage(
            items: List<PhotoItem>.unmodifiable(updated),
            page: current.page,
            size: current.size,
            totalElements: current.totalElements,
            totalPages: current.totalPages,
          ),
        );
        return;
      }
      if (seed == null) return;
      final updated = <PhotoItem>[
        seed.copyWith(favorite: true),
        ...current.items,
      ];
      state = AsyncData(
        PhotoPage(
          items: List<PhotoItem>.unmodifiable(updated),
          page: current.page,
          size: current.size,
          totalElements: current.totalElements + 1,
          totalPages: current.totalPages,
        ),
      );
      return;
    }
    if (existingIndex < 0) return;
    final updated = List<PhotoItem>.of(current.items)..removeAt(existingIndex);
    final nextTotal = current.totalElements > 0 ? current.totalElements - 1 : 0;
    state = AsyncData(
      PhotoPage(
        items: List<PhotoItem>.unmodifiable(updated),
        page: current.page,
        size: current.size,
        totalElements: nextTotal,
        totalPages: current.totalPages,
      ),
    );
  }
}
