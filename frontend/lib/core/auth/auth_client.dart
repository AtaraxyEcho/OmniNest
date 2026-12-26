import 'dart:convert';
import 'dart:ui' show Size;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/core/widgets/responsive_breakpoints.dart';

class AuthClient {
  AuthClient(
    Object client, {
    String? clientPlatform,
    String? deviceId,
    String? deviceName,
  }) : _dio = client is ApiClient ? client.dio : client as Dio,
       _clientPlatformOverride = clientPlatform,
       _deviceId = deviceId,
       _deviceNameOverride = deviceName;

  final Dio _dio;
  final String? _clientPlatformOverride;
  final String? _deviceId;
  final String? _deviceNameOverride;

  /// 每次请求动态解析平台标识，避免冷启动首帧前 `physicalSize == Size.zero` 将平板永久错判为手机。
  String get _clientPlatform => _clientPlatformOverride ?? _defaultPlatform();

  String get _deviceName =>
      _deviceNameOverride ?? _defaultDeviceName(_clientPlatform);

  static String _defaultDeviceName(String platform) {
    return switch (platform) {
      'android-tablet' => 'OmniNest Android Tablet',
      'android' => 'OmniNest Android',
      'ios-tablet' => 'OmniNest iPad',
      'ios' => 'OmniNest iPhone',
      'windows' => 'OmniNest Windows',
      'macos' => 'OmniNest macOS',
      'linux' => 'OmniNest Linux',
      'web' => 'OmniNest Web',
      _ => 'OmniNest Device',
    };
  }

  /// 检测当前平台标识，用于后端同平台会话互斥。
  /// Web 使用 "web"，手机与平板分别上报 android/android-tablet、ios/ios-tablet，
  /// 使手机和平板作为独立设备互不踢下线。
  static String _defaultPlatform() {
    return resolvePlatformFor(
      isWeb: kIsWeb,
      targetPlatform: defaultTargetPlatform,
      isTablet: _isTabletDevice(),
    );
  }

  /// 按运行形态解析上报给后端的 `X-Client-Platform` 标识。
  @visibleForTesting
  static String resolvePlatformFor({
    required bool isWeb,
    required TargetPlatform targetPlatform,
    required bool isTablet,
  }) {
    if (isWeb) return 'web';
    return switch (targetPlatform) {
      TargetPlatform.android => isTablet ? 'android-tablet' : 'android',
      TargetPlatform.iOS => isTablet ? 'ios-tablet' : 'ios',
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      _ => 'native',
    };
  }

  static bool _isTabletDevice() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return false;
    final view = views.first;
    return isTabletViewport(
      displaySize: view.display.size,
      displayDpr: view.display.devicePixelRatio,
      physicalSize: view.physicalSize,
      viewDpr: view.devicePixelRatio,
    );
  }

  /// 优先采用硬件显示屏逻辑尺寸（冷启动第 0 帧即有值），缺失时回退窗口物理尺寸。
  /// 与 UI 壳层平板断点 [ResponsiveBreakpoints.tabletRailStart]（700dp）保持统一口径。
  @visibleForTesting
  static bool isTabletViewport({
    required Size displaySize,
    required double displayDpr,
    required Size physicalSize,
    required double viewDpr,
  }) {
    if (!displaySize.isEmpty && displayDpr > 0) {
      return (displaySize / displayDpr).shortestSide >=
          ResponsiveBreakpoints.tabletRailStart;
    }
    if (!physicalSize.isEmpty && viewDpr > 0) {
      return (physicalSize / viewDpr).shortestSide >=
          ResponsiveBreakpoints.tabletRailStart;
    }
    return false;
  }

  Future<AuthLoginResult> login({
    required String username,
    required String password,
  }) async {
    final data = await _postUnwrapped('/auth/login', {
      'username': username,
      'password': password,
    });
    return AuthLoginResult.fromJson(_resolveAuthData(data));
  }

  /// 两步验证登录第二步：验证码或备份码换取令牌。
  Future<AuthTokenResponse> verifyTwoFactor({
    required String challengeToken,
    required String code,
  }) async {
    final data = await _postUnwrapped('/auth/login/2fa', {
      'challengeToken': challengeToken,
      'code': code,
    });
    return AuthTokenResponse.fromJson(_resolveAuthData(data));
  }

  /// 管理员创建账户后的首次登录改密；成功后返回登录令牌或后续 2FA 挑战。
  Future<AuthLoginResult> completeRequiredPasswordChange({
    required String challengeToken,
    required String newPassword,
  }) async {
    final data = await _postUnwrapped('/auth/login/password-change', {
      'challengeToken': challengeToken,
      'newPassword': newPassword,
    });
    return AuthLoginResult.fromJson(_resolveAuthData(data));
  }

  /// 注册引导：用 enroll 挑战令牌生成 TOTP 秘钥。
  Future<TwoFactorSetupData> bootstrapTwoFactorSetup({
    required String challengeToken,
    required String password,
  }) async {
    final data = await _postUnwrapped('/auth/login/2fa/setup', {
      'challengeToken': challengeToken,
      'password': password,
    });
    return TwoFactorSetupData.fromJson(data);
  }

  /// 注册引导：确认验证码启用，返回备份码与完成令牌。
  Future<TwoFactorBootstrapEnableData> bootstrapTwoFactorEnable({
    required String challengeToken,
    required String code,
  }) async {
    final data = await _postUnwrapped('/auth/login/2fa/enable', {
      'challengeToken': challengeToken,
      'code': code,
    });
    return TwoFactorBootstrapEnableData.fromJson(data);
  }

  /// 注册引导：确认保存备份码后完成登录。
  Future<AuthTokenResponse> completeTwoFactorEnrollment({
    required String finalizeToken,
  }) async {
    final data = await _postUnwrapped('/auth/login/2fa/complete', {
      'finalizeToken': finalizeToken,
    });
    return AuthTokenResponse.fromJson(_resolveAuthData(data));
  }

  Future<AuthTokenResponse> refresh({String? refreshToken}) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/refresh',
      data:
          refreshToken == null || refreshToken.isEmpty
              ? null
              : {'refreshToken': refreshToken},
      options: _credentialOptions(),
    );

    return parseAuthResponse(response.data);
  }

  /// 退出登录：吊销服务端刷新会话；Web 端由后端清除 HttpOnly Cookie。
  /// 原生端传入本地保存的刷新令牌，Web 端留空走 Cookie 通道。
  /// [accessToken] 用于刷新令牌丢失时按 sid 吊销当前会话。
  Future<void> logout({String? refreshToken, String? accessToken}) async {
    final credentialOptions = _credentialOptions();
    await _dio.post<Map<String, dynamic>>(
      '/auth/logout',
      data:
          refreshToken == null || refreshToken.isEmpty
              ? null
              : {'refreshToken': refreshToken},
      options: Options(
        headers: {
          ...?credentialOptions.headers,
          // 过期 Access Token 会被资源服务器在控制器前直接拒绝为 401，
          // 导致 Cookie 与服务端刷新会话都清不掉；过期时只依赖刷新令牌/Cookie。
          if (_shouldAttachAccessToken(accessToken))
            'Authorization': 'Bearer $accessToken',
        },
        extra: credentialOptions.extra,
      ),
    );
  }

  bool _shouldAttachAccessToken(String? accessToken) {
    if (accessToken == null || accessToken.isEmpty) {
      return false;
    }
    final parts = accessToken.split('.');
    if (parts.length < 2) {
      return false;
    }
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map<String, dynamic>) {
        return false;
      }
      final exp = payload['exp'];
      if (exp is! num) {
        return true;
      }
      return DateTime.now().millisecondsSinceEpoch < exp.toInt() * 1000;
    } catch (_) {
      return false;
    }
  }

  AuthTokenResponse parseAuthResponse(Map<String, dynamic>? body) {
    return AuthTokenResponse.fromJson(_resolveAuthData(_unwrap(body)));
  }

  /// 拉取当前用户资料；头像/显示名在其他设备变更后的实时重拉入口。
  ///
  /// [accessToken] 用于已登录后经无拦截器客户端读取资料；登录/刷新路径不传。
  Future<UserProfile> currentUser({String? accessToken}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/me',
      options:
          accessToken == null || accessToken.isEmpty
              ? null
              : Options(headers: {'Authorization': 'Bearer $accessToken'}),
    );
    return UserProfile.fromJson(_resolveUserJson(_unwrap(response.data)));
  }

  Map<String, dynamic> _resolveUserJson(Map<String, dynamic> json) {
    final rawAvatar = json['avatarUrl']?.toString();
    if (rawAvatar == null || rawAvatar.isEmpty) {
      return json;
    }
    final resolved = resolveServerApiUrl(_dio.options.baseUrl, rawAvatar);
    if (resolved == rawAvatar) {
      return json;
    }
    return {...json, 'avatarUrl': resolved};
  }

  Map<String, dynamic> _resolveAuthData(Map<String, dynamic> data) {
    final rawUser = data['user'];
    if (rawUser is! Map<String, dynamic>) {
      return data;
    }
    final resolvedUser = _resolveUserJson(rawUser);
    if (identical(resolvedUser, rawUser)) {
      return data;
    }
    return {...data, 'user': resolvedUser};
  }

  Future<Map<String, dynamic>> _postUnwrapped(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      path,
      data: body,
      options: _credentialOptions(),
    );
    return _unwrap(response.data);
  }

  Map<String, dynamic> _unwrap(Map<String, dynamic>? body) {
    if (body == null) {
      throw const AppException(code: 'EMPTY_RESPONSE', message: '服务端没有返回认证结果');
    }
    final code = body['code'];
    final errorName = body['errorName']?.toString();
    final message = body['message']?.toString() ?? '认证失败';
    if (code != 200) {
      throw AppException(
        code: errorName ?? code?.toString() ?? 'AUTH_ERROR',
        message: message,
        details: {
          if (errorName != null) 'errorName': errorName,
          if (code != null) 'code': code.toString(),
        },
      );
    }
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const AppException(code: 'INVALID_RESPONSE', message: '认证结果格式不正确');
    }
    return data;
  }

  /// 认证请求公共选项。携带凭据 Cookie（Web 端 HttpOnly 刷新令牌通道）。
  /// 自定义请求头必须与后端 CORS allowedHeaders 白名单保持一致：
  /// 新增头若不在白名单内，跨源预检会被浏览器拦截，表现为刷新必失败。
  Options _credentialOptions() {
    final deviceId = _deviceId?.trim();
    return Options(
      headers: {
        'X-Client-Platform': _clientPlatform,
        if (deviceId != null && deviceId.isNotEmpty) 'X-Device-Id': deviceId,
        'X-Device-Name': _deviceName,
      },
      extra: {'withCredentials': true},
    );
  }
}
