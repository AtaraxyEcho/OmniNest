import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/preferences/app_bootstrap_data.dart';
import 'package:omninest/core/auth/auth_client.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/security/offline_data_lifecycle.dart';
import 'package:omninest/core/server/server_config.dart';
import 'package:omninest/core/server/server_config_controller.dart';
import 'package:omninest/core/server/server_config_store_base.dart';

class _NoopOfflineDataLifecycle implements OfflineDataLifecycle {
  @override
  Future<void> clearUser(String userId) async {}
}

class _FakeAuthClient extends AuthClient {
  _FakeAuthClient({this.onRefresh, this.onLogin})
    : super(Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080/api/v1')));

  final Future<AuthTokenResponse> Function(String? refreshToken)? onRefresh;
  final Future<AuthLoginResult> Function(String username, String password)?
  onLogin;

  int refreshCalls = 0;
  int logoutCalls = 0;
  final List<String?> presentedRefreshTokens = <String?>[];

  @override
  Future<AuthTokenResponse> refresh({String? refreshToken}) async {
    refreshCalls++;
    presentedRefreshTokens.add(refreshToken);
    final handler = onRefresh;
    if (handler != null) {
      return handler(refreshToken);
    }
    return _token(
      accessToken: 'access-$refreshCalls',
      refreshToken: 'refresh-$refreshCalls',
      expiresAt: DateTime.now().add(const Duration(minutes: 30)),
    );
  }

  @override
  Future<AuthLoginResult> login({
    required String username,
    required String password,
  }) async {
    final handler = onLogin;
    if (handler != null) {
      return handler(username, password);
    }
    return AuthLoginResult(
      token: _token(
        accessToken: 'login-access',
        refreshToken: 'login-refresh',
        expiresAt: DateTime.now().add(const Duration(minutes: 30)),
      ),
    );
  }

  @override
  Future<void> logout({String? refreshToken, String? accessToken}) async {
    logoutCalls++;
  }
}

class _FlakyWriteSessionStore implements AuthSessionStore {
  _FlakyWriteSessionStore({String? initialRefreshToken})
    : _refreshToken = initialRefreshToken;

  String? _accessToken;
  String? _refreshToken;
  bool failNextDiskWrite = false;
  int clearCalls = 0;

  @override
  String? readAccessToken() => _accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> saveAccessToken(String? accessToken) async {
    _accessToken = accessToken;
  }

  @override
  Future<void> saveSession(AuthTokenResponse session) async {
    _accessToken = session.accessToken;
    if (session.refreshToken != null && session.refreshToken!.isNotEmpty) {
      _refreshToken = session.refreshToken;
    }
    if (failNextDiskWrite) {
      failNextDiskWrite = false;
      throw TimeoutException('KeyStore write timeout');
    }
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    _accessToken = null;
    _refreshToken = null;
  }
}

class _HangingServerConfigStore implements ServerConfigStore {
  @override
  Future<ServerConfig?> read() => Completer<ServerConfig?>().future;

  @override
  Future<void> write(ServerConfig config) async {}

  @override
  Future<void> clear() async {}
}

class _CapturingHttpAdapter implements HttpClientAdapter {
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      jsonEncode({
        'code': 200,
        'data': {
          'tokenType': 'Bearer',
          'accessToken': 'acc',
          'expiresAt':
              DateTime.now()
                  .add(const Duration(minutes: 30))
                  .toUtc()
                  .toIso8601String(),
          'refreshToken': 'ref',
          'user': {'id': 'u1', 'username': 'alice', 'role': 'MEMBER'},
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

AuthTokenResponse _token({
  required String accessToken,
  required String refreshToken,
  required DateTime expiresAt,
}) {
  return AuthTokenResponse(
    tokenType: 'Bearer',
    accessToken: accessToken,
    refreshToken: refreshToken,
    expiresAt: expiresAt,
    user: UserProfile(id: 'u1', username: 'alice', role: 'MEMBER'),
  );
}

void main() {
  test('冷启动从 bootstrap 镜像即时恢复服务器配置，不阻塞于慢安全存储', () async {
    final expected = ServerConfig.tryParse('http://192.168.1.206:9090')!;
    final container = ProviderContainer(
      overrides: [
        serverConfigStoreProvider.overrideWithValue(
          _HangingServerConfigStore(),
        ),
        appBootstrapDataProvider.overrideWithValue(
          AppBootstrapData(
            serverConfigMirrorJson: jsonEncode(expected.toJson()),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final loaded = await container.read(serverConfigProvider.future);
    expect(loaded?.apiBaseUrl, expected.apiBaseUrl);
  });

  test('apply 相同服务器不吊销现有会话；切换不同服务器才清理旧会话', () async {
    final serverA = ServerConfig.tryParse('http://192.168.1.206:9090')!;
    final serverB = ServerConfig.tryParse('http://192.168.1.207:9090')!;
    final configStore = MemoryServerConfigStore();
    await configStore.write(serverA);
    final sessionStore = _FlakyWriteSessionStore(
      initialRefreshToken: 'valid-refresh-1',
    );
    final fakeClient = _FakeAuthClient();

    final container = ProviderContainer(
      overrides: [
        serverConfigStoreProvider.overrideWithValue(configStore),
        authSessionStoreProvider.overrideWithValue(sessionStore),
        authClientProvider.overrideWithValue(fakeClient),
        offlineDataLifecycleProvider.overrideWithValue(
          _NoopOfflineDataLifecycle(),
        ),
      ],
    );
    addTearDown(container.dispose);

    final initial = await container.read(authSessionProvider.future);
    expect(initial.isAuthenticated, isTrue);

    // 重新应用同一服务器：保留令牌，不调用 logout/clear
    await container.read(serverConfigProvider.notifier).apply(serverA);
    expect(fakeClient.logoutCalls, 0);
    expect(sessionStore.clearCalls, 0);
    expect(container.read(authSessionProvider).value?.isAuthenticated, isTrue);

    // 切换到另一台服务器：必须吊销旧会话并清理本地凭据
    await container.read(serverConfigProvider.notifier).apply(serverB);
    expect(fakeClient.logoutCalls, 1);
    expect(sessionStore.clearCalls, 1);
    expect(container.read(authSessionProvider).value?.isAuthenticated, isFalse);
  });

  test('ensureFreshSession 在令牌充裕时不盲目轮换，临期时才触发刷新', () async {
    final store = _FlakyWriteSessionStore(initialRefreshToken: 'ref-init');
    var nextExpiry = DateTime.now().add(const Duration(minutes: 25));
    final fakeClient = _FakeAuthClient(
      onRefresh:
          (_) async => _token(
            accessToken: 'acc-fresh',
            refreshToken: 'ref-rotated',
            expiresAt: nextExpiry,
          ),
    );
    final container = ProviderContainer(
      overrides: [
        presetAppEnvironmentProvider.overrideWithValue(
          AppEnvironment.resolve(
            configuredApiBaseUrl: 'http://127.0.0.1:8080/api/v1',
          ),
        ),
        serverConfigStoreProvider.overrideWithValue(MemoryServerConfigStore()),
        authSessionStoreProvider.overrideWithValue(store),
        authClientProvider.overrideWithValue(fakeClient),
        offlineDataLifecycleProvider.overrideWithValue(
          _NoopOfflineDataLifecycle(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authSessionProvider.future);
    expect(fakeClient.refreshCalls, 1);

    // 剩余 25 分钟 > 5 分钟阈值：回到前台不触发无谓轮换
    final fresh =
        await container.read(authSessionProvider.notifier).ensureFreshSession();
    expect(fresh, isTrue);
    expect(fakeClient.refreshCalls, 1);

    // 阈值扩大到 30 分钟模拟临期：触发刷新
    final renewed = await container
        .read(authSessionProvider.notifier)
        .ensureFreshSession(threshold: const Duration(minutes: 30));
    expect(renewed, isTrue);
    expect(fakeClient.refreshCalls, 2);
  });

  test('冷启动断网瞬时失败保留令牌，网络恢复调用 tryRecoverSession 自动恢复登录', () async {
    final store = _FlakyWriteSessionStore(initialRefreshToken: 'ref-offline');
    var offline = true;
    final fakeClient = _FakeAuthClient(
      onRefresh: (_) async {
        if (offline) {
          throw DioException(
            requestOptions: RequestOptions(path: '/auth/refresh'),
            type: DioExceptionType.connectionError,
          );
        }
        return _token(
          accessToken: 'acc-recovered',
          refreshToken: 'ref-recovered',
          expiresAt: DateTime.now().add(const Duration(minutes: 30)),
        );
      },
    );
    final container = ProviderContainer(
      overrides: [
        presetAppEnvironmentProvider.overrideWithValue(
          AppEnvironment.resolve(
            configuredApiBaseUrl: 'http://127.0.0.1:8080/api/v1',
          ),
        ),
        serverConfigStoreProvider.overrideWithValue(MemoryServerConfigStore()),
        authSessionStoreProvider.overrideWithValue(store),
        authClientProvider.overrideWithValue(fakeClient),
        offlineDataLifecycleProvider.overrideWithValue(
          _NoopOfflineDataLifecycle(),
        ),
      ],
    );
    addTearDown(container.dispose);

    final initial = await container.read(authSessionProvider.future);
    expect(initial.isAuthenticated, isFalse);
    expect(await store.readRefreshToken(), 'ref-offline');

    // 网络恢复后静默恢复会话
    offline = false;
    final recovered =
        await container.read(authSessionProvider.notifier).tryRecoverSession();
    expect(recovered, isTrue);
    expect(container.read(authSessionProvider).value?.isAuthenticated, isTrue);
  });

  test('刷新成功但磁盘持久化超时时保留内存新 jti，避免下周期重放旧令牌被踢下线', () async {
    final store = _FlakyWriteSessionStore(initialRefreshToken: 'jti-1')
      ..failNextDiskWrite = true;
    final fakeClient = _FakeAuthClient(
      onRefresh:
          (presented) async => _token(
            accessToken: 'acc-after-$presented',
            refreshToken: presented == 'jti-1' ? 'jti-2' : 'jti-3',
            expiresAt: DateTime.now().add(const Duration(minutes: 30)),
          ),
    );
    final container = ProviderContainer(
      overrides: [
        presetAppEnvironmentProvider.overrideWithValue(
          AppEnvironment.resolve(
            configuredApiBaseUrl: 'http://127.0.0.1:8080/api/v1',
          ),
        ),
        serverConfigStoreProvider.overrideWithValue(MemoryServerConfigStore()),
        authSessionStoreProvider.overrideWithValue(store),
        authClientProvider.overrideWithValue(fakeClient),
        offlineDataLifecycleProvider.overrideWithValue(
          _NoopOfflineDataLifecycle(),
        ),
      ],
    );
    addTearDown(container.dispose);

    // 首次刷新磁盘写抛超时，但内存已保存 jti-2 且保持已认证
    final restored = await container.read(authSessionProvider.future);
    expect(restored.isAuthenticated, isTrue);

    // 下次刷新必须携带内存中的 jti-2，而不是旧的 jti-1
    final ok =
        await container.read(authSessionProvider.notifier).refreshSession();
    expect(ok, isTrue);
    expect(fakeClient.presentedRefreshTokens, ['jti-1', 'jti-2']);
  });

  test('登录密码错误不会污染全局 authSessionProvider 为 AsyncError', () async {
    final store = _FlakyWriteSessionStore();
    final fakeClient = _FakeAuthClient(
      onLogin: (_, _) async {
        throw DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/auth/login'),
            statusCode: 401,
            data: const {'code': 401, 'message': '用户名或密码错误'},
          ),
        );
      },
    );
    final container = ProviderContainer(
      overrides: [
        presetAppEnvironmentProvider.overrideWithValue(
          AppEnvironment.resolve(
            configuredApiBaseUrl: 'http://127.0.0.1:8080/api/v1',
          ),
        ),
        serverConfigStoreProvider.overrideWithValue(MemoryServerConfigStore()),
        authSessionStoreProvider.overrideWithValue(store),
        authClientProvider.overrideWithValue(fakeClient),
        offlineDataLifecycleProvider.overrideWithValue(
          _NoopOfflineDataLifecycle(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authSessionProvider.future);
    await expectLater(
      container
          .read(authSessionProvider.notifier)
          .signInWithCredentials(username: 'alice', password: 'wrong'),
      throwsA(isA<DioException>()),
    );
    final state = container.read(authSessionProvider);
    expect(state.hasError, isFalse);
    expect(state.value?.isAuthenticated, isFalse);
  });

  test(
    'AuthClient 认证请求上报 X-Client-Platform、X-Device-Id 与 X-Device-Name',
    () async {
      final adapter = _CapturingHttpAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8080/api/v1'))
        ..httpClientAdapter = adapter;
      final client = AuthClient(
        dio,
        clientPlatform: 'android-tablet',
        deviceId: 'dev-tablet-001',
      );

      await client.login(username: 'alice', password: 'secret');

      expect(
        adapter.lastRequest?.headers['X-Client-Platform'],
        'android-tablet',
      );
      expect(adapter.lastRequest?.headers['X-Device-Id'], 'dev-tablet-001');
      expect(
        adapter.lastRequest?.headers['X-Device-Name'],
        'OmniNest Android Tablet',
      );
    },
  );
}
