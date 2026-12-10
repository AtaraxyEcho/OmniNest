import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 移动端持久化最近搜索记录（本地 SharedPreferences，账号切换时随 sessionEpoch 重置）。
class RecentSearchQueriesNotifier extends Notifier<List<String>> {
  static const String _prefsKey = 'omninest.mobile.recent_searches';

  @override
  List<String> build() {
    ref.watch(sessionEpochProvider);
    unawaited(_hydrate());
    return const [];
  }

  Future<void> _hydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_prefsKey);
      if (saved != null && saved.isNotEmpty && state.isEmpty) {
        state = saved.take(8).toList(growable: false);
      }
    } on Exception {
      // 测试环境或存储不可用时静默回退内存态。
    }
  }

  Future<void> _persist(List<String> next) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, next);
    } on Exception {
      // 忽略本地写入异常，不阻塞搜索体验。
    }
  }

  void commit(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final next = <String>[
      trimmed,
      ...state.where((item) => item != trimmed),
    ].take(8).toList(growable: false);
    state = next;
    unawaited(_persist(next));
  }

  void clear() {
    state = const [];
    unawaited(_persist(const []));
  }
}

final recentSearchQueriesProvider =
    NotifierProvider<RecentSearchQueriesNotifier, List<String>>(
      RecentSearchQueriesNotifier.new,
    );
