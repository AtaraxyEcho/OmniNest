import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

/// 书架一页的条目数：与服务端默认页尺寸一致。
const int kReaderBookshelfPageSize = 50;

/// 书架分页状态。
///
/// 条目窗口只含已加入书架的条目，`totalElements` 取服务端计数，因此头部数字
/// 不随已加载页数变化。
class ReaderBookshelfState {
  const ReaderBookshelfState({
    this.items = const <ReaderItem>[],
    this.page = 0,
    this.totalElements = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.searchQuery = '',
    this.librarySegment = ReaderLibrarySegment.all,
    this.readingStatus,
    this.collectionId,
    this.genre,
    this.spaceType,
    this.serverSortBy,
    this.serverSortDir,
    this.errorMessage,
  });

  factory ReaderBookshelfState.fromPage(
    ReaderItemPage first, {
    String searchQuery = '',
    ReaderLibrarySegment librarySegment = ReaderLibrarySegment.all,
    String? readingStatus,
    String? collectionId,
    String? genre,
    String? spaceType,
    ReaderServerSortBy? serverSortBy,
    String? serverSortDir,
  }) {
    return ReaderBookshelfState(
      items: first.items,
      page: first.page,
      totalElements: first.totalElements,
      hasMore: first.hasMore,
      searchQuery: searchQuery,
      librarySegment: librarySegment,
      readingStatus: readingStatus,
      collectionId: collectionId,
      genre: genre,
      spaceType: spaceType,
      serverSortBy: serverSortBy,
      serverSortDir: serverSortDir,
    );
  }

  final List<ReaderItem> items;
  final int page;
  final int totalElements;
  final bool hasMore;
  final bool loadingMore;
  final String searchQuery;
  final ReaderLibrarySegment librarySegment;
  final String? readingStatus;
  final String? collectionId;
  final String? genre;
  final String? spaceType;
  final ReaderServerSortBy? serverSortBy;
  final String? serverSortDir;
  final String? errorMessage;

  ReaderBookshelfState copyWith({
    List<ReaderItem>? items,
    int? page,
    int? totalElements,
    bool? hasMore,
    bool? loadingMore,
    String? searchQuery,
    ReaderLibrarySegment? librarySegment,
    String? readingStatus,
    bool clearReadingStatus = false,
    String? collectionId,
    bool clearCollectionId = false,
    String? genre,
    bool clearGenre = false,
    String? spaceType,
    bool clearSpaceType = false,
    ReaderServerSortBy? serverSortBy,
    bool clearServerSortBy = false,
    String? serverSortDir,
    bool clearServerSortDir = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return ReaderBookshelfState(
      items: items ?? this.items,
      page: page ?? this.page,
      totalElements: totalElements ?? this.totalElements,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      searchQuery: searchQuery ?? this.searchQuery,
      librarySegment: librarySegment ?? this.librarySegment,
      readingStatus:
          clearReadingStatus ? null : (readingStatus ?? this.readingStatus),
      collectionId:
          clearCollectionId ? null : (collectionId ?? this.collectionId),
      genre: clearGenre ? null : (genre ?? this.genre),
      spaceType: clearSpaceType ? null : (spaceType ?? this.spaceType),
      serverSortBy:
          clearServerSortBy ? null : (serverSortBy ?? this.serverSortBy),
      serverSortDir:
          clearServerSortDir ? null : (serverSortDir ?? this.serverSortDir),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// 书架分页控制器。
///
/// 与书库共用 `/reader/items/page`，但带上 `bookshelfOnly`：过滤发生在服务端分页
/// 之前，所以一页里不会全是未加架条目、总数也不掺进水书库的书。
final readerBookshelfControllerProvider =
    AsyncNotifierProvider<ReaderBookshelfController, ReaderBookshelfState>(
      ReaderBookshelfController.new,
    );

class ReaderBookshelfController extends AsyncNotifier<ReaderBookshelfState> {
  static const Duration _searchDebounceDelay = Duration(milliseconds: 300);

  int _generation = 0;
  int? _lastSessionEpoch;
  Timer? _searchDebounce;

  ReaderApi get _api => ref.read(readerApiProvider);

  static ({String? readerType, String? query}) _serverFilters({
    required String searchQuery,
    required ReaderLibrarySegment librarySegment,
  }) {
    final trimmed = searchQuery.trim();
    return (
      readerType: switch (librarySegment) {
        ReaderLibrarySegment.all => null,
        ReaderLibrarySegment.books => 'BOOK',
        ReaderLibrarySegment.comics => 'COMICS',
      },
      query: trimmed.isEmpty ? null : trimmed,
    );
  }

  @override
  Future<ReaderBookshelfState> build() {
    // 换号时以依赖变化语义重建，避免渲染上一账号的旧书架或残留上一账号的 collectionId 筛选。
    final epoch = ref.watch(sessionEpochProvider);
    final accountChanged =
        _lastSessionEpoch != null && _lastSessionEpoch != epoch;
    _lastSessionEpoch = epoch;
    // 加架/移架后重取第一页：窗口只含已加架条目，本地增删无法维持分页与总数一致。
    ref.watch(readerBookshelfRevisionProvider);
    ref.onDispose(() => _searchDebounce?.cancel());
    // 重建即作废旧会话在途分页：同一 Notifier 实例的字段不会随 build 自动复位。
    _generation++;
    final prev = accountChanged ? null : state.asData?.value;
    return _loadFirstPage(
      searchQuery: prev?.searchQuery ?? '',
      librarySegment: prev?.librarySegment ?? ReaderLibrarySegment.all,
      readingStatus: prev?.readingStatus,
      collectionId: prev?.collectionId,
      genre: prev?.genre,
      spaceType: prev?.spaceType,
      serverSortBy: prev?.serverSortBy,
      serverSortDir: prev?.serverSortDir,
    );
  }

  /// 外部删除书单后清理残留的 collectionId 筛选，避免书架卡死在空结果页。
  void clearCollectionIfMatches(String collectionId) {
    final current = state.asData?.value;
    if (current == null || current.collectionId != collectionId) {
      return;
    }
    _applyFilters(current.copyWith(clearCollectionId: true));
  }

  Future<ReaderBookshelfState> _loadFirstPage({
    String searchQuery = '',
    ReaderLibrarySegment librarySegment = ReaderLibrarySegment.all,
    String? readingStatus,
    String? collectionId,
    String? genre,
    String? spaceType,
    ReaderServerSortBy? serverSortBy,
    String? serverSortDir,
  }) async {
    final filters = _serverFilters(
      searchQuery: searchQuery,
      librarySegment: librarySegment,
    );
    try {
      // 选中具体自定义书单时查书单条目（不强制要求同时也在默认书架中）。
      final first = await _api.itemsPage(
        bookshelfOnly: collectionId == null,
        readerType: filters.readerType,
        query: filters.query,
        readingStatus: readingStatus,
        collectionId: collectionId,
        genre: genre,
        spaceType: spaceType,
        sortBy: serverSortBy?.apiValue,
        sortDir: serverSortDir,
        size: kReaderBookshelfPageSize,
      );
      return ReaderBookshelfState.fromPage(
        first,
        searchQuery: searchQuery,
        librarySegment: librarySegment,
        readingStatus: readingStatus,
        collectionId: collectionId,
        genre: genre,
        spaceType: spaceType,
        serverSortBy: serverSortBy,
        serverSortDir: serverSortDir,
      );
    } on Exception catch (e) {
      return ReaderBookshelfState(
        searchQuery: searchQuery,
        librarySegment: librarySegment,
        readingStatus: readingStatus,
        collectionId: collectionId,
        genre: genre,
        spaceType: spaceType,
        serverSortBy: serverSortBy,
        serverSortDir: serverSortDir,
        errorMessage: userFacingErrorText(e),
      );
    }
  }

  /// 切换书架类型分段（全部 / 图书 / 漫画）：按服务端查询参数重取首页。
  void selectLibrarySegment(ReaderLibrarySegment segment) {
    final current = state.asData?.value;
    if (current == null || current.librarySegment == segment) {
      return;
    }
    _applyFilters(current.copyWith(librarySegment: segment));
  }

  /// 设置书架服务端检索关键词（带 300ms 去抖），保证超过首页 50 本的书架条目可被搜到。
  void setSearchQuery(String query) {
    final current = state.asData?.value;
    if (current == null || current.searchQuery == query) {
      return;
    }
    state = AsyncData(current.copyWith(searchQuery: query));
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_searchDebounceDelay, () {
      final live = state.asData?.value;
      if (live != null) {
        _applyFilters(live);
      }
    });
  }

  /// 切换当前查看的自定义书单（null 表示默认书架）。
  void selectCollection(String? collectionId) {
    final current = state.asData?.value;
    if (current == null || current.collectionId == collectionId) {
      return;
    }
    _applyFilters(
      current.copyWith(
        collectionId: collectionId,
        clearCollectionId: collectionId == null,
      ),
    );
  }

  /// 一次性同步全套书架/书单服务端筛选与排序参数。
  void applyServerQuery({
    ReaderLibrarySegment? librarySegment,
    String? searchQuery,
    String? readingStatus,
    bool updateReadingStatus = false,
    String? collectionId,
    bool updateCollectionId = false,
    String? genre,
    bool updateGenre = false,
    String? spaceType,
    bool updateSpaceType = false,
    ReaderServerSortBy? serverSortBy,
    bool updateServerSortBy = false,
    String? serverSortDir,
    bool updateServerSortDir = false,
  }) {
    final current = state.asData?.value;
    if (current == null) return;
    final next = current.copyWith(
      librarySegment: librarySegment ?? current.librarySegment,
      searchQuery: searchQuery ?? current.searchQuery,
      readingStatus:
          updateReadingStatus ? readingStatus : current.readingStatus,
      clearReadingStatus: updateReadingStatus && readingStatus == null,
      collectionId: updateCollectionId ? collectionId : current.collectionId,
      clearCollectionId: updateCollectionId && collectionId == null,
      genre: updateGenre ? genre : current.genre,
      clearGenre: updateGenre && genre == null,
      spaceType: updateSpaceType ? spaceType : current.spaceType,
      clearSpaceType: updateSpaceType && spaceType == null,
      serverSortBy: updateServerSortBy ? serverSortBy : current.serverSortBy,
      clearServerSortBy: updateServerSortBy && serverSortBy == null,
      serverSortDir:
          updateServerSortDir ? serverSortDir : current.serverSortDir,
      clearServerSortDir: updateServerSortDir && serverSortDir == null,
    );
    if (next.librarySegment == current.librarySegment &&
        next.searchQuery == current.searchQuery &&
        next.readingStatus == current.readingStatus &&
        next.collectionId == current.collectionId &&
        next.genre == current.genre &&
        next.spaceType == current.spaceType &&
        next.serverSortBy == current.serverSortBy &&
        next.serverSortDir == current.serverSortDir) {
      return;
    }
    _applyFilters(next);
  }

  /// 复位书架服务端筛选（回到总览或清空筛选时调用）。
  void resetFilters() {
    final current = state.asData?.value;
    if (current == null) return;
    if (current.searchQuery.isEmpty &&
        current.librarySegment == ReaderLibrarySegment.all &&
        current.readingStatus == null &&
        current.collectionId == null &&
        current.genre == null &&
        current.spaceType == null &&
        current.serverSortBy == null) {
      return;
    }
    _applyFilters(
      current.copyWith(
        searchQuery: '',
        librarySegment: ReaderLibrarySegment.all,
        clearReadingStatus: true,
        clearCollectionId: true,
        clearGenre: true,
        clearSpaceType: true,
        clearServerSortBy: true,
        clearServerSortDir: true,
      ),
    );
  }

  void _applyFilters(ReaderBookshelfState next) {
    _searchDebounce?.cancel();
    final generation = ++_generation;
    state = AsyncData(next.copyWith(loadingMore: false));
    unawaited(
      _loadFirstPage(
        searchQuery: next.searchQuery,
        librarySegment: next.librarySegment,
        readingStatus: next.readingStatus,
        collectionId: next.collectionId,
        genre: next.genre,
        spaceType: next.spaceType,
        serverSortBy: next.serverSortBy,
        serverSortDir: next.serverSortDir,
      ).then((loaded) {
        if (!ref.mounted || generation != _generation) {
          return;
        }
        state = AsyncData(loaded);
      }),
    );
  }

  /// 重新取第一页；失败时保留已加载窗口，与阅读器其余列表一致不整页失败。
  Future<void> refresh() async {
    final current = state.asData?.value;
    final generation = ++_generation;
    final next = await _loadFirstPage(
      searchQuery: current?.searchQuery ?? '',
      librarySegment: current?.librarySegment ?? ReaderLibrarySegment.all,
      readingStatus: current?.readingStatus,
      collectionId: current?.collectionId,
      genre: current?.genre,
      spaceType: current?.spaceType,
      serverSortBy: current?.serverSortBy,
      serverSortDir: current?.serverSortDir,
    );
    if (!ref.mounted || generation != _generation) {
      return;
    }
    state = AsyncData(next);
  }

  /// 触底续页：以 id 去重追加，失败回滚门闩等待下次触底。
  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.loadingMore) {
      return;
    }
    final generation = _generation;
    final filters = _serverFilters(
      searchQuery: current.searchQuery,
      librarySegment: current.librarySegment,
    );
    state = AsyncData(
      current.copyWith(loadingMore: true, clearErrorMessage: true),
    );
    try {
      final next = await _api.itemsPage(
        bookshelfOnly: current.collectionId == null,
        readerType: filters.readerType,
        query: filters.query,
        readingStatus: current.readingStatus,
        collectionId: current.collectionId,
        genre: current.genre,
        spaceType: current.spaceType,
        sortBy: current.serverSortBy?.apiValue,
        sortDir: current.serverSortDir,
        page: current.page + 1,
        size: kReaderBookshelfPageSize,
      );
      final latest = state.asData?.value;
      if (!ref.mounted || latest == null || generation != _generation) {
        // 取数在飞期间已另起一轮（刷新或换号）：这一页属于旧窗口，不能追加。
        return;
      }
      final seen = latest.items.map((item) => item.id).toSet();
      state = AsyncData(
        latest.copyWith(
          items: <ReaderItem>[
            ...latest.items,
            ...next.items.where((item) => !seen.contains(item.id)),
          ],
          page: next.page,
          totalElements: next.totalElements,
          hasMore: next.hasMore,
          loadingMore: false,
          clearErrorMessage: true,
        ),
      );
    } on Exception catch (error) {
      if (!ref.mounted || generation != _generation) {
        return;
      }
      final latest = state.asData?.value;
      if (latest != null) {
        state = AsyncData(
          latest.copyWith(
            loadingMore: false,
            errorMessage: userFacingErrorText(error),
          ),
        );
      }
    }
  }

  /// 收起错误横幅：保留已加载窗口，只清掉本次的失败提示。
  void clearError() {
    final current = state.asData?.value;
    if (current?.errorMessage == null) {
      return;
    }
    state = AsyncData(current!.copyWith(clearErrorMessage: true));
  }
}
