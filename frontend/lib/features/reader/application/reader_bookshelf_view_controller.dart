import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:omninest/app/desktop/pages/desktop_reader_progress.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/features/reader/domain/reader_category_normalizer.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';

String _bookshelfPreferenceScope(Ref ref) =>
    ref.read(authSessionProvider).value?.user?.id ?? 'anonymous';

enum ReaderShelfStatus { all, inProgress, completed, unread }

enum ReaderShelfSort { recent, title, author, progress, added }

enum ReaderShelfLayout { grid, list }

/// 书架视图偏好仅持久化本地，不改变服务端分页窗口与总数。
class ReaderBookshelfViewState {
  const ReaderBookshelfViewState({
    this.search = '',
    this.status = ReaderShelfStatus.all,
    this.type,
    this.genre,
    this.sort = ReaderShelfSort.recent,
    this.layout,
  });

  final String search;
  final ReaderShelfStatus status;
  final String? type;
  final String? genre;
  final ReaderShelfSort sort;
  final ReaderShelfLayout? layout;

  ReaderBookshelfViewState copyWith({
    String? search,
    ReaderShelfStatus? status,
    String? type,
    String? genre,
    bool clearType = false,
    bool clearGenre = false,
    ReaderShelfSort? sort,
    ReaderShelfLayout? layout,
  }) => ReaderBookshelfViewState(
    search: search ?? this.search,
    status: status ?? this.status,
    type: clearType ? null : (type ?? this.type),
    genre: clearGenre ? null : (genre ?? this.genre),
    sort: sort ?? this.sort,
    layout: layout ?? this.layout,
  );
}

final readerBookshelfViewProvider = AsyncNotifierProvider<
  ReaderBookshelfViewController,
  ReaderBookshelfViewState
>(ReaderBookshelfViewController.new);

class ReaderBookshelfViewController
    extends AsyncNotifier<ReaderBookshelfViewState> {
  String? _scope;

  @override
  Future<ReaderBookshelfViewState> build() async {
    ref.watch(authSessionProvider);
    final scope = _bookshelfPreferenceScope(ref);
    _scope = scope;
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted || _bookshelfPreferenceScope(ref) != scope) {
      return const ReaderBookshelfViewState();
    }
    final prefix = 'reader.bookshelf.$scope.';
    return ReaderBookshelfViewState(
      search: prefs.getString('${prefix}search') ?? '',
      status: ReaderShelfStatus.values.firstWhere(
        (value) => value.name == prefs.getString('${prefix}status'),
        orElse: () => ReaderShelfStatus.all,
      ),
      type: prefs.getString('${prefix}type'),
      genre: prefs.getString('${prefix}genre'),
      sort: ReaderShelfSort.values.firstWhere(
        (value) => value.name == prefs.getString('${prefix}sort'),
        orElse: () => ReaderShelfSort.recent,
      ),
      layout: switch (prefs.getString('${prefix}layout')) {
        'grid' => ReaderShelfLayout.grid,
        'list' => ReaderShelfLayout.list,
        _ => null,
      },
    );
  }

  Future<void> _persist(ReaderBookshelfViewState next) async {
    final scope = _scope;
    if (!ref.mounted || scope != _bookshelfPreferenceScope(ref)) return;
    final prefix = 'reader.bookshelf.$scope.';
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted || scope != _bookshelfPreferenceScope(ref)) return;
    await prefs.setString('${prefix}search', next.search);
    await prefs.setString('${prefix}status', next.status.name);
    if (next.type == null) {
      await prefs.remove('${prefix}type');
    } else {
      await prefs.setString('${prefix}type', next.type!);
    }
    if (next.genre == null) {
      await prefs.remove('${prefix}genre');
    } else {
      await prefs.setString('${prefix}genre', next.genre!);
    }
    await prefs.setString('${prefix}sort', next.sort.name);
    if (next.layout == null) {
      await prefs.remove('${prefix}layout');
    } else {
      await prefs.setString('${prefix}layout', next.layout!.name);
    }
  }

  Future<void> setSearch(String value) => _persist(
    (state.asData?.value ?? const ReaderBookshelfViewState()).copyWith(
      search: value,
    ),
  );

  Future<void> setStatus(ReaderShelfStatus value) => _persist(
    (state.asData?.value ?? const ReaderBookshelfViewState()).copyWith(
      status: value,
    ),
  );

  Future<void> setType(String? value) => _persist(
    (state.asData?.value ?? const ReaderBookshelfViewState()).copyWith(
      type: value,
      clearType: value == null,
    ),
  );

  Future<void> setGenre(String? value) => _persist(
    (state.asData?.value ?? const ReaderBookshelfViewState()).copyWith(
      genre: value,
      clearGenre: value == null,
    ),
  );

  Future<void> setSort(ReaderShelfSort value) => _persist(
    (state.asData?.value ?? const ReaderBookshelfViewState()).copyWith(
      sort: value,
    ),
  );

  Future<void> toggleLayout(ReaderShelfLayout current) => _persist(
    (state.asData?.value ?? const ReaderBookshelfViewState()).copyWith(
      layout:
          current == ReaderShelfLayout.grid
              ? ReaderShelfLayout.list
              : ReaderShelfLayout.grid,
    ),
  );
}

/// 只过滤已加载窗口；头部总数与触底续页仍以服务端状态为准。
List<ReaderItem> filterReaderBookshelf(
  Iterable<ReaderItem> items,
  ReaderBookshelfViewState view,
) {
  final query = view.search.trim().toLowerCase();
  final filtered =
      items.where((item) {
        if (query.isNotEmpty &&
            !'${item.title} ${item.authorName ?? ''} ${item.seriesName ?? ''} ${(item.genres ?? const <String>[]).join(' ')}'
                .toLowerCase()
                .contains(query)) {
          return false;
        }
        final status = item.effectiveReadingStatus;
        if (view.status == ReaderShelfStatus.inProgress &&
            status != ReaderReadingStatus.reading) {
          return false;
        }
        if (view.status == ReaderShelfStatus.completed &&
            status != ReaderReadingStatus.completed) {
          return false;
        }
        if (view.status == ReaderShelfStatus.unread &&
            status != ReaderReadingStatus.unread) {
          return false;
        }
        if ((view.type == 'BOOKS' && item.isDisplayedAsComic) ||
            (view.type == 'COMICS' && !item.isDisplayedAsComic)) {
          return false;
        }
        if (!matchesReaderCategoryFilter(item, view.genre)) {
          return false;
        }
        return true;
      }).toList();
  return switch (view.sort) {
    ReaderShelfSort.recent => filtered,
    ReaderShelfSort.title =>
      filtered..sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      ),
    ReaderShelfSort.author =>
      filtered..sort((a, b) {
        final byAuthor = (a.authorName ?? '').toLowerCase().compareTo(
          (b.authorName ?? '').toLowerCase(),
        );
        if (byAuthor != 0) return byAuthor;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }),
    ReaderShelfSort.progress =>
      filtered..sort(
        (a, b) => normalizeReaderProgressPercent(
          b.progressPercent,
        ).compareTo(normalizeReaderProgressPercent(a.progressPercent)),
      ),
    ReaderShelfSort.added =>
      filtered..sort((a, b) {
        final timeA =
            a.createdAt ??
            a.updatedAt ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final timeB =
            b.createdAt ??
            b.updatedAt ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return timeB.compareTo(timeA);
      }),
  };
}
