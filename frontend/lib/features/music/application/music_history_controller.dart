import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/features/music/data/music_api.dart';
import 'package:omninest/features/music/domain/music_models.dart';

/// 播放历史页状态：按日聚合的分组列表与分页游标。
class MusicHistoryState {
  const MusicHistoryState({
    this.groups = const <MusicHistoryDayGroup>[],
    this.totalElements = 0,
    this.loadedCount = 0,
    this.nextPage = 0,
    this.loading = false,
    this.loadingMore = false,
    this.errorMessage,
  });

  final List<MusicHistoryDayGroup> groups;
  final int totalElements;
  final int loadedCount;

  /// 下一次请求的页码（分页计数与条目数解耦）。
  final int nextPage;
  final bool loading;
  final bool loadingMore;
  final String? errorMessage;

  bool get hasMore => loadedCount < totalElements;

  MusicHistoryState copyWith({
    List<MusicHistoryDayGroup>? groups,
    int? totalElements,
    int? loadedCount,
    int? nextPage,
    bool? loading,
    bool? loadingMore,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MusicHistoryState(
      groups: groups ?? this.groups,
      totalElements: totalElements ?? this.totalElements,
      loadedCount: loadedCount ?? this.loadedCount,
      nextPage: nextPage ?? this.nextPage,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// 单日播放历史分组。
class MusicHistoryDayGroup {
  const MusicHistoryDayGroup({
    required this.dayKey,
    required this.label,
    required this.entries,
  });

  final DateTime dayKey;
  final String label;
  final List<MusicPlayHistoryEntry> entries;
}

final musicHistoryControllerProvider =
    AsyncNotifierProvider<MusicHistoryController, MusicHistoryState>(
      MusicHistoryController.new,
    );

/// 分页加载播放历史并按日分组。
class MusicHistoryController extends AsyncNotifier<MusicHistoryState> {
  static const int _pageSize = 50;

  int get _nextPage => state.asData?.value.nextPage ?? 0;

  @override
  Future<MusicHistoryState> build() async {
    ref.watch(sessionEpochProvider);
    try {
      final page = await _api().playHistory(page: 0, size: _pageSize);
      final next = _mergeGroups(const [], page.items);
      return MusicHistoryState(
        groups: next,
        totalElements: page.totalElements,
        loadedCount: page.items.length,
        nextPage: page.page + 1,
      );
    } on Exception catch (error) {
      return const MusicHistoryState().copyWith(
        errorMessage: userFacingErrorText(error),
      );
    }
  }

  /// 按 id 取曲目详情。
  ///
  /// 历史行只存播放快照，点播前需要一次完整详情；失败按不可播放处理，
  /// 由页面给出提示，不把异常抛进 UI 的事件回调。
  Future<MusicTrack?> trackDetail(String trackId) async {
    try {
      return await _api().trackDetail(trackId);
    } on Exception {
      return null;
    }
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.loadingMore) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    final page = _nextPage;
    try {
      final result = await _api().playHistory(page: page, size: _pageSize);
      final latest = state.asData?.value;
      if (latest == null) {
        return;
      }
      final knownKeys = <String>{};
      for (final group in latest.groups) {
        for (final entry in group.entries) {
          knownKeys.add('${entry.playableKey}:${entry.playedAt}');
        }
      }
      final fresh = result.items
          .where(
            (entry) => knownKeys.add('${entry.playableKey}:${entry.playedAt}'),
          )
          .toList(growable: false);
      final merged = _mergeGroups(latest.groups, fresh);
      // 服务端返回空页或整页都与已加载数据重复时，继续按 totalElements 判定 hasMore
      // 会让界面无限补页；把总数收敛到已加载数，明确结束续载。
      final exhausted = result.items.isEmpty || fresh.isEmpty;
      state = AsyncData(
        latest.copyWith(
          groups: merged,
          totalElements: exhausted ? latest.loadedCount : result.totalElements,
          loadedCount: latest.loadedCount + fresh.length,
          nextPage: result.page + 1,
          loadingMore: false,
        ),
      );
    } on Exception catch (error) {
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

  /// 重进历史页与播放历史实时事件触发的保数据刷新：后台拉取第一页，
  /// 成功后整体替换并回到首页游标；失败时保留已渲染数据不打断页面。
  /// 首次构建仍在加载时跳过，避免与初始请求叠加。
  Future<void> refresh() async {
    if (state.isLoading) {
      return;
    }
    try {
      final page = await _api().playHistory(page: 0, size: _pageSize);
      if (!ref.mounted) {
        return;
      }
      final next = _mergeGroups(const [], page.items);
      state = AsyncData(
        MusicHistoryState(
          groups: next,
          totalElements: page.totalElements,
          loadedCount: page.items.length,
          nextPage: page.page + 1,
        ),
      );
    } on Exception {
      return;
    }
  }

  /// 清空当前历史视图并返回快照以支持撤销（对齐原型 App.tsx:762-773）。
  MusicHistoryState? clearDisplayedHistory() {
    final snapshot = state.asData?.value;
    state = const AsyncData(MusicHistoryState());
    return snapshot;
  }

  /// 恢复清空前的播放历史快照。
  void restoreHistorySnapshot(MusicHistoryState snapshot) {
    state = AsyncData(snapshot);
  }

  List<MusicHistoryDayGroup> _mergeGroups(
    List<MusicHistoryDayGroup> existing,
    List<MusicPlayHistoryEntry> additions,
  ) {
    final byDay = <String, List<MusicPlayHistoryEntry>>{};
    final order = <String>[];
    void addEntry(MusicPlayHistoryEntry entry) {
      final local = entry.playedAt.toLocal();
      final key =
          '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
      byDay.putIfAbsent(key, () => []).add(entry);
      if (!order.contains(key)) {
        order.add(key);
      }
    }

    for (final group in existing) {
      for (final entry in group.entries) {
        addEntry(entry);
      }
    }
    for (final entry in additions) {
      addEntry(entry);
    }
    final now = DateTime.now();
    final todayLocal = DateTime(now.year, now.month, now.day);
    return [
      for (final key in order)
        MusicHistoryDayGroup(
          // dayKey 使用本地日零点，避免 DateTime.parse 按 UTC 解析导致日期标签错位。
          dayKey: DateTime.parse('${key}T00:00:00').toLocal(),
          label: _dayLabel(key, todayLocal),
          entries:
              byDay[key]!..sort((a, b) => b.playedAt.compareTo(a.playedAt)),
        ),
    ];
  }

  String _dayLabel(String dayKey, DateTime todayLocal) {
    final day = DateTime.parse('${dayKey}T00:00:00').toLocal();
    final diff =
        todayLocal.difference(DateTime(day.year, day.month, day.day)).inDays;
    if (diff == 0) {
      return dayKey;
    }
    return dayKey;
  }

  MusicApi _api() => ref.read(musicApiProvider);
}
