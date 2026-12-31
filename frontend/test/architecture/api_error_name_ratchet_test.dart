import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// API 客户端层抛出 AppException 时必须优先使用稳定符号错误名（如 BACKDROP_UNSUPPORTED_FORMAT），
/// 严禁硬编码 4 位数字错误码（如 '8002'、'4002'），避免跨端本地化映射漂移。
void main() {
  final numericCodePattern = RegExp(
    r"AppException\s*\([\s\S]{0,160}?code\s*:\s*'[1-9]\d{3}'",
  );

  test('data/*_api.dart 抛出的 AppException 禁止硬编码 4 位数字错误码', () {
    final violations = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('_api.dart')) {
        continue;
      }
      final path = entity.path.replaceAll('\\', '/');
      final content = entity.readAsStringSync();
      for (final match in numericCodePattern.allMatches(content)) {
        final line = content.substring(0, match.start).split('\n').length;
        violations.add('$path:$line');
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          'API 层请使用语义化错误名（优先取 envelope.errorName 或 AppErrorCodes 常量），'
          '禁止硬编码 4 位数字码：\n${violations.join('\n')}',
    );
  });
}
