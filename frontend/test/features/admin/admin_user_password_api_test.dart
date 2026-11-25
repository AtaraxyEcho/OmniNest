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
import 'package:omninest/features/admin/data/admin_user_api.dart';

void main() {
  for (final requirePasswordChange in [true, false]) {
    test(
      '管理员重置密码发送 PUT 与完整 body（requirePasswordChange=$requirePasswordChange）',
      () async {
        final adapter = _CapturingHttpClientAdapter();
        final api = AdminUserApi(_apiClient(adapter));

        await api.resetUserPassword(
          userId: 'user-2',
          newPassword: 'test-new-password-value',
          requirePasswordChange: requirePasswordChange,
        );

        expect(adapter.requestCount, 1);
        expect(adapter.lastMethod, 'PUT');
        expect(adapter.lastPath, '/admin/users/user-2/password');
        expect(adapter.lastData, {
          'newPassword': 'test-new-password-value',
          'requirePasswordChange': requirePasswordChange,
        });
      },
    );
  }

  test('管理员重置密码保留 FORBIDDEN 业务码并映射本地化原因', () async {
    final adapter = _CapturingHttpClientAdapter(
      statusCode: 403,
      responseBody: {
        'code': 403,
        'errorName': 'FORBIDDEN',
        'message': '不能通过管理端重置自己的密码',
        'data': null,
      },
    );
    final api = AdminUserApi(_apiClient(adapter));

    await expectLater(
      api.resetUserPassword(
        userId: 'user-2',
        newPassword: 'test-new-password-value',
        requirePasswordChange: true,
      ),
      throwsA(
        isA<AppException>()
            .having((error) => error.code, 'code', 'FORBIDDEN')
            .having(
              (error) => error.details['errorName'],
              'errorName',
              'FORBIDDEN',
            )
            .having(
              (error) => errorReason(error, AppLocalizationsZh()),
              'zhMessage',
              '没有权限执行该操作',
            )
            .having(
              (error) => errorReason(error, AppLocalizationsEn()),
              'enMessage',
              'Not allowed to perform this action',
            ),
      ),
    );
    expect(adapter.requestCount, 1);
    expect(adapter.lastMethod, 'PUT');
    expect(adapter.lastPath, '/admin/users/user-2/password');
    expect(adapter.lastData, {
      'newPassword': 'test-new-password-value',
      'requirePasswordChange': true,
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
