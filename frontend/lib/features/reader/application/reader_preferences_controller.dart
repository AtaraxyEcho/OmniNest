import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/preferences/preference_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const readerPreferenceScope = 'reader';

final readerPreferencesProvider =
    AsyncNotifierProvider<ReaderPreferencesController, Map<String, dynamic>>(
      ReaderPreferencesController.new,
    );

class ReaderPreferencesController extends AsyncNotifier<Map<String, dynamic>> {
  static const _legacyLocalKey = 'reader_view_settings';
  static const _syncDebounce = Duration(milliseconds: 250);

  static String _scopedLocalKey(String userId) => '${_legacyLocalKey}_$userId';

  String? _userId;
  Timer? _syncDebounceTimer;
  final Map<String, dynamic> _pendingRemoteChanges = <String, dynamic>{};

  /// 远端写入返回后的回写基准。
  ///
  /// 完成回调不得拿 `await` 之前合并的旧图整份发布：那段窗口里发生的其他偏好写入
  /// 会被无声覆盖，表现为连拖两个滑块时后一次设置被前一次回包顶掉。优先取发布时刻
  /// 的实况；仅在状态尚未就绪（首帧读取、错误态）时退回本次合并结果。
  Map<String, dynamic> _liveOr(Map<String, dynamic> captured) =>
      state.asData?.value ?? captured;

  @override
  Future<Map<String, dynamic>> build() async {
    ref.onDispose(() {
      _syncDebounceTimer?.cancel();
      _syncDebounceTimer = null;
      _pendingRemoteChanges.clear();
    });
    Future<AuthSessionState>? sessionFuture;
    try {
      sessionFuture = ref.watch(authSessionProvider.future);
    } on Object {
      sessionFuture = null;
    }
    if (sessionFuture == null) {
      _userId = null;
      return const {};
    }
    AuthSessionState session;
    try {
      session = await sessionFuture;
    } on Object {
      _userId = null;
      return const {};
    }
    if (!ref.mounted) {
      return const {};
    }
    _userId = session.user?.id;
    final userId = _userId;
    if (userId == null || userId.isEmpty) {
      return const {};
    }
    var local = await _readLocalForUser(userId);
    if (!ref.mounted) {
      return local;
    }
    // 兼容升级：旧版未分账号键仅在当前账号首次登录且尚无本地副本时一次性迁移并移除，
    // 杜绝退出登录后把上一个账号的阅读设置泄露给同设备下一个账号。
    var migratedFromLegacy = false;
    if (local.isEmpty) {
      final legacy = await _readKey(_legacyLocalKey);
      if (!ref.mounted) {
        return local;
      }
      if (legacy.isNotEmpty) {
        local = legacy;
        migratedFromLegacy = true;
      }
    }
    final service = _tryReadSyncService();
    if (service == null) {
      if (migratedFromLegacy) {
        await _writeLocalForUser(userId, local);
        await _removeLegacyKey();
      }
      return local;
    }
    try {
      var snapshot = await service.load(
        userId: userId,
        scope: readerPreferenceScope,
      );
      if (!ref.mounted) {
        return local;
      }
      if (snapshot.preferences.isEmpty && local.isNotEmpty) {
        snapshot = await service.patch(
          userId: userId,
          scope: readerPreferenceScope,
          changes: local,
        );
        if (!ref.mounted) {
          return local;
        }
      }
      final resolved =
          snapshot.preferences.isEmpty ? local : snapshot.preferences;
      if (resolved.isNotEmpty) {
        await _writeLocalForUser(userId, resolved);
      }
      if (migratedFromLegacy) {
        await _removeLegacyKey();
      }
      return resolved;
    } on Object {
      if (migratedFromLegacy) {
        await _writeLocalForUser(userId, local);
        await _removeLegacyKey();
      }
      return local;
    }
  }

  Future<void> save(Map<String, dynamic> preferences) async {
    if (!ref.mounted) {
      return;
    }
    final merged = <String, dynamic>{...?state.asData?.value, ...preferences};
    state = AsyncData(merged);
    final userId = _userId;
    if (userId == null || userId.isEmpty) {
      return;
    }
    await _writeLocalForUser(userId, merged);
    if (!ref.mounted) {
      return;
    }
    _pendingRemoteChanges.addAll(preferences);
    _syncDebounceTimer?.cancel();
    _syncDebounceTimer = Timer(_syncDebounce, () {
      if (!ref.mounted) {
        return;
      }
      unawaited(_flushRemotePatch(userId, merged));
    });
  }

  /// 从远端重新同步阅读偏好，并保留本地待提交变更。
  Future<void> refreshFromRemote() async {
    if (!ref.mounted) {
      return;
    }
    final userId = _userId;
    final service = _tryReadSyncService();
    if (userId == null || userId.isEmpty || service == null) return;
    try {
      final snapshot = await service.synchronize(
        userId: userId,
        scope: readerPreferenceScope,
      );
      if (!ref.mounted || _userId != userId) return;
      state = AsyncData(snapshot.preferences);
      await _writeLocalForUser(userId, snapshot.preferences);
    } on Object {
      // 离线或远端不可用时静默保留本地偏好。
    }
  }

  Future<void> _flushRemotePatch(
    String userId,
    Map<String, dynamic> fallbackMerged,
  ) async {
    if (!ref.mounted || _userId != userId || _pendingRemoteChanges.isEmpty) {
      return;
    }
    final service = _tryReadSyncService();
    if (service == null) {
      _pendingRemoteChanges.clear();
      return;
    }
    final payload = Map<String, dynamic>.from(_pendingRemoteChanges);
    _pendingRemoteChanges.clear();
    try {
      final snapshot = await service.patch(
        userId: userId,
        scope: readerPreferenceScope,
        changes: payload,
      );
      if (!ref.mounted || _userId != userId) return;
      final merged = <String, dynamic>{
        ..._liveOr(fallbackMerged),
        ...snapshot.preferences,
      };
      state = AsyncData(merged);
      await _writeLocalForUser(userId, merged);
    } on Object {
      // 离线或远端不可用时静默保留本地偏好，由 pending 与下次同步收敛。
    }
  }

  PreferenceSyncService? _tryReadSyncService() {
    if (!ref.mounted) {
      return null;
    }
    try {
      return ref.read(preferenceSyncServiceProvider);
    } on Object {
      return null;
    }
  }

  Future<Map<String, dynamic>> _readLocalForUser(String userId) {
    return _readKey(_scopedLocalKey(userId));
  }

  Future<Map<String, dynamic>> _readKey(String key) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(key);
    if (raw == null || raw.isEmpty) {
      return const {};
    }
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      return const {};
    }
  }

  Future<void> _writeLocalForUser(
    String userId,
    Map<String, dynamic> preferences,
  ) async {
    final store = await SharedPreferences.getInstance();
    await store.setString(_scopedLocalKey(userId), jsonEncode(preferences));
  }

  Future<void> _removeLegacyKey() async {
    final store = await SharedPreferences.getInstance();
    await store.remove(_legacyLocalKey);
  }
}
