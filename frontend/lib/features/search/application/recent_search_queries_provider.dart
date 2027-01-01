import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 移动端持久化最近搜索记录（按用户隔离 SharedPreferences 键，账号切换时自动重置）。
class RecentSearchQueriesNotifier extends Notifier<List<String>> {
  static const String _prefsKeyPrefix = 'omninest.mobile.recent_searches';

  int _mutationEpoch = 0;

  String _keyForUser(String? userId) {
    final trimmed = userId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return '$_prefsKeyPrefix.anonymous';
    }
    return '$_prefsKeyPrefix.$trimmed';
  }

  @override
  List<String> build() {
    ref.watch(sessionEpochProvider);
    final userId = ref.watch(
      authSessionProvider.select((async) => async.asData?.value.user?.id),
    );
    // 单调递增代际而非归零：防止账号切换期间在途的旧 _hydrate(keyA, 0) 命中 0 == 0 污染新账号历史。
    final expectedEpoch = ++_mutationEpoch;
    final key = _keyForUser(userId);
    unawaited(_hydrate(key, expectedEpoch));
    return const [];
  }

  Future<void> _hydrate(String key, int expectedEpoch) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted || _mutationEpoch != expectedEpoch) {
        return;
      }
      final currentUserId =
          ref.read(authSessionProvider).asData?.value.user?.id;
      if (_keyForUser(currentUserId) != key) {
        return;
      }
      final saved = prefs.getStringList(key);
      if (saved != null && saved.isNotEmpty && state.isEmpty) {
        state = saved.take(8).toList(growable: false);
      }
    } on Exception {
      // 测试环境或存储不可用时静默回退内存态。
    }
  }

  Future<void> _persist(String key, List<String> next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(key, next);
    } on Exception {
      // 忽略本地写入异常，不阻塞搜索体验。
    }
  }

  String _currentKey() {
    final userId = ref.read(authSessionProvider).asData?.value.user?.id;
    return _keyForUser(userId);
  }

  void commit(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _mutationEpoch++;
    final next = <String>[
      trimmed,
      ...state.where((item) => item != trimmed),
    ].take(8).toList(growable: false);
    state = next;
    unawaited(_persist(_currentKey(), next));
  }

  void clear() {
    _mutationEpoch++;
    state = const [];
    unawaited(_persist(_currentKey(), const []));
  }
}

final recentSearchQueriesProvider =
    NotifierProvider<RecentSearchQueriesNotifier, List<String>>(
      RecentSearchQueriesNotifier.new,
    );
