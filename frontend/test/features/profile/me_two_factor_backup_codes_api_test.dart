import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/l10n/app_localizations_en.dart';
import 'package:omninest/app/l10n/app_localizations_zh.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/profile/data/me_api.dart';

void main() {
  test('备用码状态使用 GET 且只解析启用标记与剩余计数', () async {
    final adapter = _CapturingHttpClientAdapter(
      responseBody: {
        'code': 200,
        'message': 'success',
        'data': {'enabled': true, 'remainingCount': 7, 'totalCount': 10},
      },
    );
    final api = MeApi(_apiClient(adapter));

    final status = await api.twoFactorBackupCodesStatus();

    expect(adapter.requestCount, 1);
    expect(adapter.lastMethod, 'GET');
    expect(adapter.lastPath, '/me/2fa/backup-codes');
    expect(adapter.lastData, isNull);
    expect(status.enabled, isTrue);
    expect(status.remainingCount, 7);
    expect(status.totalCount, 10);
  });

  test('重生备用码发送密码与验证码并解析一次性明文列表', () async {
    final codes = List<String>.generate(
      10,
      (index) => 'TEST-${index.toString().padLeft(2, '0')}-CODE',
    );
    final adapter = _CapturingHttpClientAdapter(
      responseBody: {
        'code': 200,
        'message': 'success',
        'data': {'backupCodes': codes},
      },
    );
    final api = MeApi(_apiClient(adapter));

    final result = await api.regenerateTwoFactorBackupCodes(
      password: 'test-password-value',
      code: '123456',
    );

    expect(adapter.requestCount, 1);
    expect(adapter.lastMethod, 'POST');
    expect(adapter.lastPath, '/me/2fa/backup-codes/regenerate');
    expect(adapter.lastData, {
      'password': 'test-password-value',
      'code': '123456',
    });
    expect(result, orderedEquals(codes));
  });

  test('重生备用码的密码错误保留业务码并映射本地化原因', () async {
    final adapter = _CapturingHttpClientAdapter(
      statusCode: 401,
      responseBody: {
        'code': 401,
        'errorName': 'PASSWORD_INVALID',
        'message': '服务端密码校验失败',
        'data': null,
      },
    );
    final api = MeApi(_apiClient(adapter));

    await expectLater(
      api.regenerateTwoFactorBackupCodes(
        password: 'test-password-value',
        code: '123456',
      ),
      throwsA(
        isA<AppException>()
            .having((error) => error.code, 'code', 'PASSWORD_INVALID')
            .having(
              (error) => error.details['errorName'],
              'errorName',
              'PASSWORD_INVALID',
            )
            .having(
              (error) => errorReason(error, AppLocalizationsZh()),
              'zhMessage',
              '密码错误',
            )
            .having(
              (error) => errorReason(error, AppLocalizationsEn()),
              'enMessage',
              'Incorrect password',
            ),
      ),
    );
    expect(adapter.requestCount, 1, reason: '密码复核失败不得刷新会话后重放');
    expect(adapter.lastMethod, 'POST');
    expect(adapter.lastPath, '/me/2fa/backup-codes/regenerate');
    expect(adapter.lastData, {
      'password': 'test-password-value',
      'code': '123456',
    });
  });

  test('重生备用码的验证码错误保留业务码并映射本地化原因', () async {
    final adapter = _CapturingHttpClientAdapter(
      statusCode: 400,
      responseBody: {
        'code': 400,
        'errorName': 'TWO_FACTOR_INVALID_CODE',
        'message': '服务端验证码校验失败',
        'data': null,
      },
    );
    final api = MeApi(_apiClient(adapter));

    await expectLater(
      api.regenerateTwoFactorBackupCodes(
        password: 'test-password-value',
        code: '000000',
      ),
      throwsA(
        isA<AppException>()
            .having((error) => error.code, 'code', 'TWO_FACTOR_INVALID_CODE')
            .having(
              (error) => errorReason(error, AppLocalizationsZh()),
              'zhMessage',
              '验证码不正确',
            )
            .having(
              (error) => errorReason(error, AppLocalizationsEn()),
              'enMessage',
              'Incorrect verification code',
            ),
      ),
    );
    expect(adapter.requestCount, 1);
    expect(adapter.lastPath, '/me/2fa/backup-codes/regenerate');
    expect(adapter.lastData, {
      'password': 'test-password-value',
      'code': '000000',
    });
  });
}

ApiClient _apiClient(HttpClientAdapter adapter) {
  return ApiClient(
    const AppEnvironment(
      apiBaseUrl: 'http://localhost:8080/api/v1',
      wsBaseUrl: 'ws://localhost:8080/ws',
    ),
    httpClientAdapter: adapter,
  );
}

class _CapturingHttpClientAdapter implements HttpClientAdapter {
  _CapturingHttpClientAdapter({
    this.statusCode = 200,
    this.responseBody = const {'code': 200, 'message': 'success', 'data': null},
  });

  final int statusCode;
  final Map<String, dynamic> responseBody;
  int requestCount = 0;
  String? lastMethod;
  String? lastPath;
  Object? lastData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount += 1;
    lastMethod = options.method;
    lastPath = options.path;
    lastData = options.data;
    return ResponseBody.fromString(
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
