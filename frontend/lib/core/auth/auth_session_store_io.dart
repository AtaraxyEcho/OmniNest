import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/log/dev_log.dart';

AuthSessionStore createAuthSessionStore() {
  return SecureAuthSessionStore();
}

class SecureAuthSessionStore implements AuthSessionStore {
  SecureAuthSessionStore({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _refreshTokenKey = 'omninest.refreshToken';

  final FlutterSecureStorage _secureStorage;
  String? _accessToken;

  /// 内存镜像最新刷新令牌：服务端轮换成功后先同步更新内存，再异步落盘，
  /// 彻底避免磁盘写超时导致下周期携带旧 jti 触发服务端重放踢下线。
  String? _refreshToken;

  @override
  String? readAccessToken() {
    return _accessToken;
  }

  @override
  Future<String?> readRefreshToken() async {
    final cached = _refreshToken;
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    try {
      final stored = await _secureStorage.read(key: _refreshTokenKey);
      if (stored != null && stored.isNotEmpty) {
        _refreshToken = stored;
      }
      return stored;
    } on PlatformException catch (error) {
      if (_isKeyStoreCorruption(error)) {
        if (kDebugMode) {
          devLog('安全存储密文与密钥失配，清理损坏条目以恢复可写状态: ${error.code}');
        }
        try {
          await _secureStorage.delete(key: _refreshTokenKey);
        } on Object {
          // 清理失败不阻断上层降级为未登录态。
        }
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> saveSession(AuthTokenResponse session) async {
    _accessToken = session.accessToken;
    final refreshToken = session.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _refreshToken = refreshToken;
      await _secureStorage.write(key: _refreshTokenKey, value: refreshToken);
    }
  }

  @override
  Future<void> saveAccessToken(String? accessToken) async {
    _accessToken = accessToken;
  }

  @override
  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    await _secureStorage.delete(key: _refreshTokenKey);
  }

  static bool _isKeyStoreCorruption(PlatformException error) {
    final detail =
        '${error.code} ${error.message ?? ''} ${error.details ?? ''}';
    return detail.contains('BadPaddingException') ||
        detail.contains('AEADBadTagException') ||
        detail.contains('InvalidKeyException') ||
        detail.contains('KeyStoreException');
  }
}
