import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 禁止在 lib/ 中使用相对 import（`../` / `./`）以及裸 `print(` 调用。
///
/// 统一使用 `package:omninest/...` 可避免文件迁移时路径失效与重复导入同一库，
/// 日志统一走 `devLog` / `debugPrint` 以防生产构建泄漏敏感信息。
void main() {
  final relativeImportPattern = RegExp(
    r"^\s*import\s+'\.{1,2}/",
    multiLine: true,
  );
  final barePrintPattern = RegExp(r'(^|[^\w.])print\s*\(');

  test('lib/ 下禁止相对 import 与裸 print() 调用', () {
    final relativeViolations = <String>[];
    final printViolations = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final path = entity.path.replaceAll('\\', '/');
      if (path.contains('/app/l10n/') || path.endsWith('.g.dart')) {
        continue;
      }
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final trimmed = line.trimLeft();
        if (trimmed.startsWith('//') || trimmed.startsWith('///')) {
          continue;
        }
        if (relativeImportPattern.hasMatch(line)) {
          relativeViolations.add('$path:${i + 1}: ${trimmed.trim()}');
        }
        if (barePrintPattern.hasMatch(line) &&
            !trimmed.startsWith('debugPrint(')) {
          printViolations.add('$path:${i + 1}: ${trimmed.trim()}');
        }
      }
    }

    expect(
      relativeViolations,
      isEmpty,
      reason: '请改用 package:omninest/... 导入：\n${relativeViolations.join('\n')}',
    );
    expect(
      printViolations,
      isEmpty,
      reason: '禁止裸 print()，请改用 devLog：\n${printViolations.join('\n')}',
    );
  });
}
