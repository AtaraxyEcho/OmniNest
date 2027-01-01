import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/utils/file_saver.dart';

void main() {
  group('saveDownloadUrlToLocalFile URL 校验', () {
    test('未提供 apiBaseUrl 且传入相对路径时抛出明确 AppException', () async {
      await expectLater(
        () => saveDownloadUrlToLocalFile(
          url: '/api/v1/files/node-1/download',
          fileName: 'report.pdf',
          sizeBytes: 128,
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AppErrorCodes.invalidResponse,
          ),
        ),
      );
    });

    test('拒绝非 HTTP(S) 协议的下载地址', () async {
      await expectLater(
        () => saveDownloadUrlToLocalFile(
          url: 'file:///etc/passwd',
          fileName: 'passwd',
          sizeBytes: 64,
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AppErrorCodes.invalidResponse,
          ),
        ),
      );
    });

    test('拒绝空主机地址', () async {
      await expectLater(
        () => saveDownloadUrlToLocalFile(
          url: 'https:///missing-host.bin',
          fileName: 'missing-host.bin',
          sizeBytes: 64,
        ),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AppErrorCodes.invalidResponse,
          ),
        ),
      );
    });
  });
}
