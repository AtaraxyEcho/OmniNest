import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/preferences/app_bootstrap_data.dart';
import 'package:omninest/core/network/session_gate.dart';
import 'package:omninest/core/auth/auth_client.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_session_store.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/security/offline_data_lifecycle.dart';
import 'package:omninest/core/server/server_config_controller.dart';
import 'package:omninest/core/storage/local_database_provider.dart';
import 'package:omninest/core/utils/bounded_async_step.dart';
import 'package:omninest/core/log/dev_log.dart';

final authSessionStoreProvider = Provider<AuthSessionStore>((ref) {
  return createAuthSessionStore();
});

final offlineDataLifecycleProvider = Provider<OfflineDataLifecycle>((ref) {
  return createOfflineDataLifecycle(database: ref.watch(localDatabaseProvider));
});

final offlineDataInitializationProvider = FutureProvider<void>((ref) {
  return initializeOfflineDataLifecycle();
});

final authClientProvider = Provider<AuthClient>((ref) {
  final environment = ref.watch(appEnvironmentProvider);
  if (environment == null) {
    throw StateError('服务器地址未配置');
  }
  final dio = Dio(
    BaseOptions(
      baseUrl: environment.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      validateStatus: (status) => status != null && status < 500,
    ),
  );
  final deviceId = ref.watch(
    appBootstrapDataProvider.select((data) => data.deviceId),
  );
  ref.onDispose(() => dio.close(force: true));
  return AuthClient(dio, deviceId: deviceId);
});

final authSessionProvider =
    AsyncNotifierProvider<AuthSessionNotifier, AuthSessionState>(
      AuthSessionNotifier.new,
    );

/// 会话刷新结果分级。
enum SessionRefreshGrade {
  /// 刷新成功。
  success,

  /// 服务端明确拒绝（4xx）：会话或凭据确定失效。
  invalid,

  /// 网络等瞬时故障：会话有效性未知，不得清除本地会话与凭据。
  transient,
}

/// 单次会话刷新的结果。
class SessionRefreshResult {
  const SessionRefreshResult.ok(AuthSessionState this.session)
    : grade = SessionRefreshGrade.success;
  const SessionRefreshResult.invalid()
    : session = null,
      grade = SessionRefreshGrade.invalid;
  const SessionRefreshResult.transient()
    : session = null,
      grade = SessionRefreshGrade.transient;

  final AuthSessionState? session;
  final SessionRefreshGrade grade;
}

class AuthSessionState {
  const AuthSessionState({this.user, this.expiresAt});

  const AuthSessionState.unauthenticated() : user = null, expiresAt = null;

  final UserProfile? user;
  final DateTime? expiresAt;

  bool get isAuthenticated => user != null;
}

/// 用户资料实时事件的目标标识（后端头像/资料变更按 PREFERENCES 作用域
/// 发出，resourceId 固定为该值）。
const userProfileSyncTarget = 'USER_PROFILE';

class AuthSessionNotifier extends AsyncNotifier<AuthSessionState> {
  static const _refreshCheckInterval = Duration(seconds: 30);
  static const _refreshAhead = Duration(minutes: 2);

  /// 冷启动会话恢复的总超时：Cookie 刷新悬挂时按未登录处理，避免
  /// 启动门控永久停留在引导页。
  static const _restoreTimeout = Duration(seconds: 12);

  /// 安全存储单步预算：覆盖 Android KeyStore 首次冷启动解包（通常 3–6 秒），
  /// 避免在合法令牌尚未读出前被误判超时。
  static const _storageStepTimeout = Duration(seconds: 8);

  /// 回到前台时的临期续约阈值：剩余有效期短于该值才触发刷新，避免切后台数秒就高频轮换。
  static const _foregroundRefreshThreshold = Duration(minutes: 5);

  /// 登出清理单步超时。存储读写、离线数据清理或吊销接口悬挂时不得
  /// 拖死退出流程，也不得让单飞标记永久占住后续登出。
  @visibleForTesting
  static Duration cleanupStepTimeout = const Duration(seconds: 5);

  Timer? _refreshTimer;

  /// 跨入口的刷新单飞：30 秒定时器、401 重放与后台恢复都会调用刷新，
  /// 而刷新令牌是一次性轮换的；并发携带同一枚令牌会被服务端按重放踢下线。
  Future<SessionRefreshResult>? _inFlightRefresh;

  /// 登出意图标记：置位后禁止在途刷新、资料重拉和存储写入把状态写回
  /// 已登录。clearSession 先落地未认证再清理，窗口变长，必须挡住竞态。
  bool _rejectSessionWrites = false;

  /// 标记启动期因瞬时故障（断网/后端暂不可达/存储抖动）未能恢复会话：
  /// 网络恢复或切回前台时自动静默重试，不必强迫用户重输密码与 2FA。
  bool _pendingTransientRecovery = false;

  @override
  Future<AuthSessionState> build() async {
    ref.onDispose(() => _refreshTimer?.cancel());
    final generation = _sessionGeneration;
    var restored = await _restoreWithRetry();
    // 冷启动恢复（最长 12s）可能慢于 8s BootGate：期间若已触发登出、新登录或销毁，
    // 严禁重新激活 SessionGate、调度旧定时刷新或覆盖新会话状态。
    if (!ref.mounted ||
        _rejectSessionWrites ||
        _sessionGeneration != generation) {
      return state.value ?? const AuthSessionState.unauthenticated();
    }
    if (restored.session != null) {
      _pendingTransientRecovery = false;
      ref.read(sessionGateProvider).markActive();
      _scheduleRefresh(restored.session!.expiresAt);
      return restored.session!;
    }
    _pendingTransientRecovery = restored.grade == SessionRefreshGrade.transient;
    return const AuthSessionState.unauthenticated();
  }

  /// 恢复期瞬时故障自动重试：真实运行时带 600ms 短退避避开冷启动网络栈/KeyStore 尚未就绪窗口；
  /// 测试的 fake async 环境（`!boundedAsyncStepsEnabled`）保持零延迟重试，不留 pending Timer。
  Future<SessionRefreshResult> _restoreWithRetry() async {
    try {
      final first = await _refreshWithStoredToken();
      if (first.grade != SessionRefreshGrade.transient) {
        return first;
      }
      if (isBoundedAsyncStepActive) {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        if (!ref.mounted || _rejectSessionWrites) {
          return const SessionRefreshResult.transient();
        }
      }
      return await _refreshWithStoredToken();
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('会话恢复超时或失败: ${error.runtimeType}');
      }
      return const SessionRefreshResult.transient();
    }
  }

  /// 其他设备变更资料（头像/显示名）后经 PREFERENCES 实时事件重拉并
  /// 就地更新会话资料；令牌与过期时间保持不变，瞬时失败静默保留旧值。
  Future<void> reloadProfile() async {
    // 读 value 而不是 asData：重载过渡期状态是带旧值的 AsyncLoading，asData 会变 null，
    // 就地刷新会静默跳过，会话资料停在旧值上。
    final current = state.value;
    if (current == null || current.user == null) {
      return;
    }
    final generation = _sessionGeneration;
    try {
      // authClientProvider 是刻意不带拦截器的裸客户端（登录/刷新不能被会话
      // 拦截器改写），因此这里必须显式附带当前访问令牌。
      final token = ref.read(authSessionStoreProvider).readAccessToken();
      final profile = await ref
          .read(authClientProvider)
          .currentUser(accessToken: token);
      if (!ref.mounted ||
          _rejectSessionWrites ||
          _sessionGeneration != generation) {
        return;
      }
      state = AsyncData(
        AuthSessionState(user: profile, expiresAt: current.expiresAt),
      );
    } on Exception {
      return;
    }
  }

  /// 密码登录：正常返回并建立会话；需要两步验证时返回挑战结果。
  ///
  /// 表单提交中与失败态由 `LoginPageController` 独立持有，不再把密码错误写入全局
  /// `authSessionProvider` 的 `AsyncLoading/AsyncError`，避免每次输错口令都引发路由守卫震荡。
  Future<AuthLoginResult> signInWithCredentials({
    required String username,
    required String password,
  }) async {
    final result = await ref
        .read(authClientProvider)
        .login(username: username, password: password);
    final session = result.token;
    if (session != null) {
      await _applySession(session);
    }
    return result;
  }

  /// 完成管理员创建账户后的首次改密，并进入账户启用的后续验证阶段。
  Future<AuthLoginResult> completeRequiredPasswordChange({
    required String challengeToken,
    required String newPassword,
  }) async {
    final result = await ref
        .read(authClientProvider)
        .completeRequiredPasswordChange(
          challengeToken: challengeToken,
          newPassword: newPassword,
        );
    final session = result.token;
    if (session != null) {
      await _applySession(session);
    } else {
      state = const AsyncData(AuthSessionState.unauthenticated());
    }
    return result;
  }

  /// 两步验证登录第二步：验证码或备份码换取并建立会话。
  Future<void> signInWithTwoFactor({
    required String challengeToken,
    required String code,
  }) async {
    await _applyRemoteSession(() {
      return ref
          .read(authClientProvider)
          .verifyTwoFactor(challengeToken: challengeToken, code: code);
    });
  }

  /// 注册引导完成：备份码确认保存后换取并建立会话。
  Future<void> completeTwoFactorEnrollment({
    required String finalizeToken,
  }) async {
    await _applyRemoteSession(() {
      return ref
          .read(authClientProvider)
          .completeTwoFactorEnrollment(finalizeToken: finalizeToken);
    });
  }

  Future<void> _applyRemoteSession(
    Future<AuthTokenResponse> Function() fetch,
  ) async {
    await _applySession(await fetch());
  }

  Future<void> _applySession(AuthTokenResponse session) async {
    final loginGeneration = ++_sessionGeneration;
    // 若同账号刚刚登出且本地离线库仍在异步清理，必须等该清理收尾再落盘与激活新会话，
    // 防止旧登出的 clearUser 把刚建立的新会话离线库与密钥抹掉。
    final pendingClear = _pendingClearFuture;
    if (pendingClear != null && _clearingUserId == session.user.id) {
      try {
        await pendingClear.timeout(cleanupStepTimeout);
      } catch (error) {
        if (kDebugMode) {
          devLog('等待同账号在途登出清理超时: ${error.runtimeType}');
        }
      }
      if (!ref.mounted || _sessionGeneration != loginGeneration) {
        return;
      }
    }
    if (!ref.mounted) {
      return;
    }
    // 登录建立新会话：放行后续写入，并撤销可能仍在途的登出拒绝。
    _rejectSessionWrites = false;
    _pendingTransientRecovery = false;
    final previousUserId = state.value?.user?.id;
    if (previousUserId != null && previousUserId != session.user.id) {
      // 直接换号（未经登出）时，上一账号的本地离线数据与密钥必须立刻清除，
      // 否则新账号会看到上一账号的缓存正文。
      try {
        await ref
            .read(offlineDataLifecycleProvider)
            .clearUser(previousUserId)
            .timeout(cleanupStepTimeout);
      } catch (error) {
        if (kDebugMode) {
          devLog('换号清理上一账号离线数据失败: ${error.runtimeType}');
        }
      }
      if (!ref.mounted || _sessionGeneration != loginGeneration) {
        return;
      }
    }
    if (!ref.mounted) {
      return;
    }
    await _saveSession(session, expectedGeneration: loginGeneration);
    if (_sessionGeneration != loginGeneration) {
      return;
    }
    final authState = _toState(session);
    _scheduleRefresh(authState.expiresAt);
    // 会话闸门只由认证状态机开启：ApiClient 看到残余令牌字符串不能自行放行，
    // 否则登出清理窗口内读到旧令牌就会把已关闭的闸门重新打开。
    ref.read(sessionGateProvider).markActive();
    state = AsyncData(authState);
  }

  /// 按需确保当前会话处于新鲜可用态（供前台恢复与实时同步重连调用）。
  ///
  /// - 已登录且距离 Access Token 过期仍大于 [threshold] 时直接返回 `true`，
  ///   避免用户切后台数秒即触发无谓的 Refresh Token 轮换与 KeyStore 写入；
  /// - 临期或已过期时执行一次单飞刷新；
  /// - 若当前因冷启动瞬时网络/存储故障处于未认证但本地保留令牌，自动尝试恢复会话。
  Future<bool> ensureFreshSession({
    Duration threshold = _foregroundRefreshThreshold,
  }) async {
    if (_rejectSessionWrites) {
      return false;
    }
    final current = state.value;
    if (current == null || !current.isAuthenticated) {
      if (_pendingTransientRecovery) {
        return tryRecoverSession();
      }
      return false;
    }
    final expiresAt = current.expiresAt;
    if (expiresAt != null && expiresAt.difference(DateTime.now()) > threshold) {
      return true;
    }
    return refreshSession();
  }

  /// 在网络恢复、回到前台或重连同一服务器后尝试静默恢复因瞬时故障挂起的会话。
  Future<bool> tryRecoverSession() async {
    if (_rejectSessionWrites) {
      return false;
    }
    final current = state.value;
    if (current != null && current.isAuthenticated) {
      _pendingTransientRecovery = false;
      return true;
    }
    final generation = _sessionGeneration;
    final result = await _refreshWithStoredToken();
    if (!ref.mounted ||
        _rejectSessionWrites ||
        _sessionGeneration != generation) {
      return false;
    }
    final session = result.session;
    if (session != null) {
      _pendingTransientRecovery = false;
      ref.read(sessionGateProvider).markActive();
      _scheduleRefresh(session.expiresAt);
      state = AsyncData(session);
      return true;
    }
    if (result.grade == SessionRefreshGrade.invalid) {
      _pendingTransientRecovery = false;
    } else {
      _pendingTransientRecovery = true;
    }
    return false;
  }

  /// 刷新当前会话并按结果分级处理：成功续期；服务端明确拒绝才清除
  /// 会话；瞬时网络故障保留本地会话与凭据，避免抖动被放大为登出。
  Future<bool> refreshSession() async {
    if (_rejectSessionWrites) {
      return false;
    }
    final generation = _sessionGeneration;
    final result = await _refreshWithStoredToken();
    if (!ref.mounted ||
        _rejectSessionWrites ||
        _sessionGeneration != generation) {
      return false;
    }
    final session = result.session;
    if (session != null) {
      state = AsyncData(session);
      _scheduleRefresh(session.expiresAt);
      return true;
    }
    if (result.grade == SessionRefreshGrade.invalid) {
      await clearSession();
      return false;
    }
    if (kDebugMode) {
      devLog('会话刷新瞬时失败，保留本地会话等待下个周期');
    }
    return false;
  }

  bool _clearingSession = false;
  int? _clearingGeneration;
  int _sessionGeneration = 0;
  Future<void>? _pendingClearFuture;
  String? _clearingUserId;

  Future<void> clearSession() async {
    // 按会话代数单飞去重：同一代登出的级联重复调用直接跳过，
    // 但若期间已切到新会话（A 登出中 B 登录再登出），新会话必须能够正常发起登出。
    if (_clearingSession && _clearingGeneration == _sessionGeneration) {
      return;
    }
    final clearGeneration = ++_sessionGeneration;
    _clearingSession = true;
    _clearingGeneration = clearGeneration;
    final future = _clearSessionInternal(clearGeneration);
    _pendingClearFuture = future;
    try {
      await future;
    } finally {
      if (identical(_pendingClearFuture, future)) {
        _pendingClearFuture = null;
        _clearingUserId = null;
        _clearingSession = false;
        _clearingGeneration = null;
      }
    }
  }

  Future<void> _clearSessionInternal(int clearGeneration) async {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    // 先拒绝在途写入并落地未认证：后续吊销与本地清理不得阻塞退出登录的
    // 界面切换，也不得被并发刷新写回已登录。
    _rejectSessionWrites = true;
    _pendingTransientRecovery = false;
    _inFlightRefresh = null;
    // 读 .value 而不是 asData：重载过渡期状态是带前值的 AsyncLoading，asData 为 null
    // 会让 userId 取不到，离线库与密钥的清理被整段跳过——登出看似成功但数据还在设备上。
    final wasAuthenticated = state.value?.isAuthenticated ?? false;
    final userId = state.value?.user?.id;
    _clearingUserId = userId;
    final store = ref.read(authSessionStoreProvider);
    final accessToken = store.readAccessToken();
    // 在切换未认证跳转到登录页之前快照刷新令牌，防止随后新账号登录落盘的新令牌被旧清理误读并吊销。
    String? storedRefreshToken;
    try {
      storedRefreshToken = await store.readRefreshToken().timeout(
        cleanupStepTimeout,
      );
    } catch (error) {
      if (kDebugMode) {
        devLog('读取刷新令牌失败: ${error.runtimeType}');
      }
    }
    // 立即摘掉内存访问令牌：后续吊销与离线清理各自最多 5 秒，这期间任何
    // provider 重建都不得再读到已登出用户的 JWT（刷新令牌保留给吊销请求）。
    if (_sessionGeneration == clearGeneration) {
      try {
        await store.saveAccessToken(null).timeout(cleanupStepTimeout);
      } catch (error) {
        if (kDebugMode) {
          devLog('清空内存访问令牌失败: ${error.runtimeType}');
        }
      }
      // 先关掉客户端侧的身份通道：随后的 provider 级联重建不得再向服务端
      // 发出注定 401 的请求。闸门独立于 ApiClient 实例，重建后的客户端同样生效。
      ref.read(sessionGateProvider).markEnded();
      state = const AsyncData(AuthSessionState.unauthenticated());
    }

    // 吊销服务端会话（Web 端同时清 HttpOnly Cookie），失败不阻断本地清理；
    // 若期间已有新账号登录进入新代数，严禁再发 logout 请求（Web 端带 Cookie 会误清 B 的新会话）。
    if (_sessionGeneration == clearGeneration &&
        (wasAuthenticated || (storedRefreshToken ?? '').isNotEmpty)) {
      try {
        await ref
            .read(authClientProvider)
            .logout(refreshToken: storedRefreshToken, accessToken: accessToken)
            .timeout(cleanupStepTimeout);
      } catch (error) {
        if (kDebugMode) {
          devLog('服务端会话吊销失败: ${error.runtimeType}');
        }
      }
    }
    // 无论期间是否切换了其他账号，旧账号的离线库与本地密钥都必须清完。
    if (userId != null) {
      try {
        await ref
            .read(offlineDataLifecycleProvider)
            .clearUser(userId)
            .timeout(cleanupStepTimeout);
      } catch (error) {
        if (kDebugMode) {
          devLog('离线数据清理失败: ${error.runtimeType}');
        }
      }
    }
    // 若在途登出期间用户已重新登录进入新会话代数，严禁再调用 store.clear() 擦掉新会话凭据。
    if (_sessionGeneration != clearGeneration) {
      return;
    }
    try {
      await store.clear().timeout(cleanupStepTimeout);
    } catch (error) {
      if (kDebugMode) {
        devLog('认证存储清理失败: ${error.runtimeType}');
      }
    }
  }

  void _scheduleRefresh(DateTime? expiresAt) {
    _refreshTimer?.cancel();
    if (expiresAt == null) return;

    _refreshTimer = Timer.periodic(_refreshCheckInterval, (_) async {
      final remaining = expiresAt.difference(DateTime.now());
      if (remaining > _refreshAhead) return;

      _refreshTimer?.cancel();
      final ok = await refreshSession();
      if (ok) return;
      // 刷新是异步边界：容器可能已在 await 期间随页面销毁，
      // 此后读 state 与重排定时器都不再安全。
      if (!ref.mounted) {
        return;
      }
      // 明确失效时 refreshSession 内部已清会话并取消排程；
      // 瞬时故障保留会话，按原过期时间继续排程等待下个周期。
      final stillAuthenticated = state.value?.isAuthenticated ?? false;
      if (stillAuthenticated) {
        _scheduleRefresh(expiresAt);
      }
    });
  }

  Future<SessionRefreshResult> _refreshWithStoredToken() {
    final existing = _inFlightRefresh;
    if (existing != null) {
      return existing;
    }
    final future = _performStoredTokenRefresh();
    _inFlightRefresh = future;
    // 完成即释放；只清自己那一枚，避免把后来者刚建立的在途刷新抹掉。
    unawaited(
      future.then<void>(
        (_) {
          if (identical(_inFlightRefresh, future)) {
            _inFlightRefresh = null;
          }
        },
        onError: (Object _) {
          if (identical(_inFlightRefresh, future)) {
            _inFlightRefresh = null;
          }
        },
      ),
    );
    return future;
  }

  Future<SessionRefreshResult> _performStoredTokenRefresh() async {
    final generation = _sessionGeneration;
    final store = ref.read(authSessionStoreProvider);
    try {
      final refreshToken = await boundedAsyncStep(
        ref,
        store.readRefreshToken(),
        _storageStepTimeout,
      );
      if (refreshToken == null || refreshToken.isEmpty) {
        if (kIsWeb) {
          // Web 端内存中无 token 时（如页面刷新），复用统一环境就绪逻辑以
          // HttpOnly cookie 兜底，避免跳过 serverConfigProvider 等待直接读 client。
          final session = await _refreshOnReadyEnvironment(
            refreshToken: null,
          ).timeout(_restoreTimeout);
          if (session == null) {
            return const SessionRefreshResult.transient();
          }
          try {
            await boundedAsyncStep(
              ref,
              _saveSession(session, expectedGeneration: generation),
              _storageStepTimeout,
            );
          } on Object catch (error) {
            if (kDebugMode) {
              devLog('Web 刷新后持久化令牌失败，已保留内存新令牌等待下次续约回写: ${error.runtimeType}');
            }
          }
          return SessionRefreshResult.ok(_toState(session));
        }
        // 无凭据且非 Web：确定无会话，不视为故障。
        return const SessionRefreshResult.invalid();
      }
      final session = await _refreshOnReadyEnvironment(
        refreshToken: refreshToken,
      ).timeout(_restoreTimeout);
      if (session == null) {
        return const SessionRefreshResult.transient();
      }
      // 服务端已轮换 jti 且 SecureAuthSessionStore 已在 saveSession 入口同步更新内存；
      // 若磁盘写入偶发超时，不得把已拿到的新会话丢弃，否则下次仍带旧 jti 会触发重放踢下线。
      try {
        await boundedAsyncStep(
          ref,
          _saveSession(session, expectedGeneration: generation),
          _storageStepTimeout,
        );
      } on Object catch (error) {
        if (kDebugMode) {
          devLog('刷新后持久化令牌失败，已保留内存新令牌等待下次续约回写: ${error.runtimeType}');
        }
      }
      return SessionRefreshResult.ok(_toState(session));
    } on AppException catch (error) {
      return _gradeApiRefreshFailure(error);
    } on DioException catch (error) {
      return _gradeRefreshFailure(error);
    } catch (error) {
      if (kDebugMode) {
        devLog('会话刷新失败: ${error.runtimeType}');
      }
      return const SessionRefreshResult.transient();
    }
  }

  /// 按服务端业务码分级刷新失败。
  ///
  /// 只有 401/403 表示凭据确实不可用。刷新接口另有每分钟限流（429）与超时（408），
  /// 把这些一并当作凭据失效会直接清会话并清空离线数据库与加密缓存——用户只是网络抖动
  /// 或多组件并发刷新撞到限流，却被踢出登录并丢掉本地内容。
  SessionRefreshResult _gradeApiRefreshFailure(AppException error) {
    final errorCode = int.tryParse(error.code);
    final errorName = error.details['errorName']?.toString();
    final credentialRejected =
        errorCode == 401 ||
        errorCode == 403 ||
        errorName == 'UNAUTHORIZED' ||
        errorName == 'FORBIDDEN';
    if (credentialRejected) {
      if (kDebugMode) {
        devLog('会话刷新被服务端拒绝: ${error.code}');
      }
      return const SessionRefreshResult.invalid();
    }
    if (kDebugMode) {
      devLog('会话刷新失败但不影响凭据: ${error.code}（保留本地会话）');
    }
    return const SessionRefreshResult.transient();
  }

  /// 按响应分级刷新失败：仅 401/403 为服务端明确拒绝（凭据确定失效）；
  /// 连接层故障、408/429 与 5xx 视为瞬时，不清除本地会话与 Cookie。
  SessionRefreshResult _gradeRefreshFailure(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == 401 || statusCode == 403) {
      if (kDebugMode) {
        devLog('会话刷新被服务端拒绝: HTTP $statusCode');
      }
      return const SessionRefreshResult.invalid();
    }
    if (kDebugMode) {
      devLog('会话刷新网络故障: ${error.type}（保留本地会话与凭据）');
    }
    return const SessionRefreshResult.transient();
  }

  /// 持有令牌的刷新前先等服务器配置就绪：自定义配置仍在加载时环境
  /// 为空或为预置，贸然刷新会把回访用户误判为未登录并清掉会话。
  /// 若服务器配置仍未就绪（null），温和返回 null 交由上层按 transient 保留令牌，
  /// 避免直接读取 authClientProvider 抛出未捕获的 ProviderException。
  Future<AuthTokenResponse?> _refreshOnReadyEnvironment({
    required String? refreshToken,
  }) async {
    try {
      await ref.read(serverConfigProvider.future);
    } catch (_) {
      // 与 _refreshWithStoredToken 相同的容错口径。
    }
    if (!ref.mounted) {
      return null;
    }
    final AuthClient client;
    try {
      client = ref.read(authClientProvider);
    } on Object {
      // 服务器地址尚未就绪（ProviderException / StateError）时按瞬时态返回 null，
      // 既兼容单测直接覆写 authClientProvider，又避免冷启动配置缺席时抛未捕获异常。
      return null;
    }
    return client.refresh(refreshToken: refreshToken);
  }

  Future<void> _saveSession(
    AuthTokenResponse session, {
    int? expectedGeneration,
  }) {
    if (_rejectSessionWrites ||
        (expectedGeneration != null &&
            _sessionGeneration != expectedGeneration)) {
      return Future<void>.value();
    }
    return ref.read(authSessionStoreProvider).saveSession(session);
  }

  AuthSessionState _toState(AuthTokenResponse session) {
    return AuthSessionState(user: session.user, expiresAt: session.expiresAt);
  }
}
