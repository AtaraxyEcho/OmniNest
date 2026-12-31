import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/preferences/app_bootstrap_data.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/server/server_config.dart';
import 'package:omninest/core/server/server_config_store.dart';
import 'package:omninest/core/utils/bounded_async_step.dart';
import 'package:shared_preferences/shared_preferences.dart';

final serverConfigStoreProvider = Provider<ServerConfigStore>((ref) {
  return createServerConfigStore();
});

/// 用户自定义的服务器配置；null 表示未自定义（回落构建期预置或进入引导页）。
final serverConfigProvider =
    AsyncNotifierProvider<ServerConfigController, ServerConfig?>(
      ServerConfigController.new,
    );

/// 安全存储读取预算：覆盖 Android KeyStore 首次冷启动解包（通常 3–6 秒），
/// 防止合法配置因 3 秒过短超时而误判为未配置。
const Duration _configReadBudget = Duration(seconds: 8);

/// 进程内上次成功读取/写入的服务器配置兜底：防止单次存储读取失败把已有配置覆盖为 null。
class ServerConfigController extends AsyncNotifier<ServerConfig?> {
  @override
  Future<ServerConfig?> build() async {
    final store = ref.watch(serverConfigStoreProvider);
    // 1. 优先消费 bootstrap 阶段已同步预读好的 SharedPreferences 镜像（0ms，不碰 KeyStore）。
    final bootstrapRaw = ref.watch(
      appBootstrapDataProvider.select((data) => data.serverConfigMirrorJson),
    );
    final bootstrapMirrored = _decodeConfig(bootstrapRaw);
    if (bootstrapMirrored != null) {
      return bootstrapMirrored;
    }

    // 2. 回退安全存储主源（含老版本升级首次迁移），读出后异步回写镜像供下次冷启动 0ms 命中。
    try {
      final stored = await boundedAsyncStep(
        ref,
        store.read(),
        _configReadBudget,
      );
      if (stored != null) {
        unawaited(_writeMirror(stored));
      }
      return stored;
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('服务器配置读取失败，尝试镜像回落: ${error.runtimeType}');
      }
      // 3. 安全存储瞬时超时或密钥失配时，最后兜底直接查一次镜像。
      return _readMirrorFallback();
    }
  }

  /// 保存新的服务器配置；调用方需先完成探活确认地址可达。
  ///
  /// 仅在目标服务器真正发生变化时注销旧会话：若用户重连的是同一台服务器
  /// （如异常退回配置页后重输原地址），保留本地刷新令牌并尝试恢复会话，
  /// 避免把仍然有效的 30 天登录态误吊销。
  Future<void> apply(ServerConfig config) async {
    final current = await _resolveExistingConfigForComparison();
    if (!ref.mounted) {
      return;
    }
    final sameServer = current != null && _isSameServer(current, config);
    if (current != null && !sameServer) {
      await _clearSessionBeforeSwitchingServer();
      if (!ref.mounted) {
        return;
      }
    }
    try {
      await boundedAsyncStep(
        ref,
        ref.read(serverConfigStoreProvider).write(config),
        _configReadBudget,
      );
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('服务器配置写入安全存储失败，保留镜像与运行态: ${error.runtimeType}');
      }
    }
    if (!ref.mounted) {
      return;
    }
    await _writeMirror(config);
    if (!ref.mounted) {
      return;
    }
    state = AsyncData(config);
    if (sameServer) {
      unawaited(ref.read(authSessionProvider.notifier).tryRecoverSession());
    }
  }

  /// 清除自定义配置并回落构建期预置。
  Future<void> clear() async {
    await _clearSessionBeforeSwitchingServer();
    if (!ref.mounted) {
      return;
    }
    try {
      await boundedAsyncStep(
        ref,
        ref.read(serverConfigStoreProvider).clear(),
        _configReadBudget,
      );
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('清除安全存储中的服务器配置失败: ${error.runtimeType}');
      }
    }
    if (!ref.mounted) {
      return;
    }
    await _clearMirror();
    if (!ref.mounted) {
      return;
    }
    state = const AsyncData(null);
  }

  Future<ServerConfig?> _resolveExistingConfigForComparison() async {
    final current = state.asData?.value;
    if (current != null) {
      return current;
    }
    final bootstrapMirrored = _decodeConfig(
      ref.read(appBootstrapDataProvider).serverConfigMirrorJson,
    );
    if (bootstrapMirrored != null) {
      return bootstrapMirrored;
    }
    try {
      return await boundedAsyncStep(
        ref,
        ref.read(serverConfigStoreProvider).read(),
        const Duration(seconds: 2),
      );
    } on Object {
      return null;
    }
  }

  static bool _isSameServer(ServerConfig left, ServerConfig right) {
    return left.apiBaseUrl.toLowerCase() == right.apiBaseUrl.toLowerCase() &&
        (left.wsBaseUrl ?? '').toLowerCase() ==
            (right.wsBaseUrl ?? '').toLowerCase() &&
        (left.webBaseUrl ?? '').toLowerCase() ==
            (right.webBaseUrl ?? '').toLowerCase();
  }

  /// 换服前必须先把当前会话注销到旧服务器：直接改写 baseUrl 会把旧服务器的
  /// JWT 与 Refresh Token 发给新服务器，既登不进去也会泄露凭据。
  Future<void> _clearSessionBeforeSwitchingServer() async {
    await ref.read(authSessionProvider.notifier).clearSession();
  }

  static ServerConfig? _decodeConfig(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      return ServerConfig.fromJson(decoded);
    } on Object {
      return null;
    }
  }

  Future<ServerConfig?> _readMirrorFallback() async {
    if (kIsWeb || !isBoundedAsyncStepActive) {
      return null;
    }
    try {
      final prefs = await boundedAsyncStep(
        ref,
        SharedPreferences.getInstance(),
        const Duration(seconds: 2),
      );
      return _decodeConfig(prefs.getString(serverConfigMirrorPrefsKey));
    } on Object {
      return null;
    }
  }

  Future<void> _writeMirror(ServerConfig config) async {
    if (kIsWeb || !isBoundedAsyncStepActive) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        serverConfigMirrorPrefsKey,
        jsonEncode(config.toJson()),
      );
    } on Object {
      // 镜像写入失败不影响主存储与当前运行态。
    }
  }

  Future<void> _clearMirror() async {
    if (kIsWeb || !isBoundedAsyncStepActive) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(serverConfigMirrorPrefsKey);
    } on Object {
      // 镜像清理失败不影响主存储与当前运行态。
    }
  }
}
