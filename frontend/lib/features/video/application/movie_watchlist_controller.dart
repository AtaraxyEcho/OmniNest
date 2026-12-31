import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/video/application/movie_engagement_actions.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _legacyWatchlistKey = 'desktop.movies.watchlist';

/// 用户的影片 Watchlist；变更由视频同步事件传播到其他登录设备。
final movieWatchlistProvider = NotifierProvider.autoDispose<
  MovieWatchlistController,
  List<MovieVideoItem>
>(MovieWatchlistController.new);

class MovieWatchlistController extends Notifier<List<MovieVideoItem>> {
  int _stateRevision = 0;
  bool _initialLoadInFlight = false;
  final Set<String> _inFlightIds = <String>{};
  Future<void> _initialLoad = Future<void>.value();

  @override
  List<MovieVideoItem> build() {
    ref.watch(sessionEpochProvider);
    ref.keepAlive();
    _inFlightIds.clear();
    _initialLoad = _load(++_stateRevision);
    unawaited(_initialLoad);
    return const <MovieVideoItem>[];
  }

  Future<void> _load(int revision) async {
    _initialLoadInFlight = true;
    try {
      var items =
          await ref.read(movieEngagementActionsProvider).watchlistItems();
      if (!ref.mounted || revision != _stateRevision) {
        return;
      }
      state = items;
      final preferences = await SharedPreferences.getInstance();
      final legacyIds = preferences.getStringList(_legacyWatchlistKey);
      if (legacyIds == null || legacyIds.isEmpty) {
        return;
      }
      // 先清除遗留无账号隔离的本地键，避免某条 403/404 中断后在切换账号时串味导入另一用户。
      await preferences.remove(_legacyWatchlistKey);
      if (!ref.mounted || revision != _stateRevision) {
        return;
      }
      final knownIds = items.map((item) => item.id).toSet();
      final actions = ref.read(movieEngagementActionsProvider);
      var migratedAny = false;
      for (final id in legacyIds.toSet()) {
        if (!ref.mounted || revision != _stateRevision) {
          return;
        }
        if (knownIds.contains(id)) {
          continue;
        }
        try {
          await actions.setWatchlist(id, watchlisted: true);
          migratedAny = true;
        } on Object {
          // 跳过已删除或无权限的旧条目，继续迁移剩余项。
        }
      }
      if (migratedAny && ref.mounted && revision == _stateRevision) {
        items = await actions.watchlistItems();
        if (ref.mounted && revision == _stateRevision) {
          state = items;
        }
      }
    } on Object {
      // 首次加载失败保留当前值，后续用户动作会显示可见的失败反馈。
    } finally {
      if (revision == _stateRevision) {
        _initialLoadInFlight = false;
      }
    }
  }

  bool contains(String id) => state.any((item) => item.id == id);

  /// 目标状态落到服务端后返回 true（加入）或 false（移除）。
  Future<bool?> toggle(MovieVideoItem item) async {
    if (_initialLoadInFlight) {
      await _initialLoad;
    }
    if (!ref.mounted || _inFlightIds.contains(item.id)) {
      return null;
    }
    _inFlightIds.add(item.id);
    ++_stateRevision;
    final added = !contains(item.id);
    state =
        added
            ? [...state, item]
            : state
                .where((entry) => entry.id != item.id)
                .toList(growable: false);
    var succeeded = false;
    try {
      await ref
          .read(movieEngagementActionsProvider)
          .setWatchlist(item.id, watchlisted: added);
      succeeded = true;
      return added;
    } on Object {
      // 并发切换多条目时仅回滚当前失败条目的差量，避免覆盖其他在途条目的乐观状态。
      if (ref.mounted) {
        state =
            added
                ? state
                    .where((entry) => entry.id != item.id)
                    .toList(growable: false)
                : (contains(item.id) ? state : [...state, item]);
      }
      rethrow;
    } finally {
      _inFlightIds.remove(item.id);
      if (succeeded && ref.mounted && _inFlightIds.isEmpty) {
        final syncRevision = _stateRevision;
        try {
          final refreshed =
              await ref.read(movieEngagementActionsProvider).watchlistItems();
          if (ref.mounted &&
              syncRevision == _stateRevision &&
              _inFlightIds.isEmpty) {
            state = refreshed;
          }
        } on Object {
          // 服务端已写入成功且本地乐观态已一致，静默忽略后台刷新失败。
        }
      }
    }
  }
}
