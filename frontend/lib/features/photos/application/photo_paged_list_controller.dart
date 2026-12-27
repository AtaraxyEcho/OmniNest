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
