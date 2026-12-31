import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 所有跨端偏好作用域常量必须在 PreferenceSyncHandler 中登记刷新目标。
///
/// 遗漏登记会导致多端修改偏好后实时失效事件到达本端被静默丢弃，
/// 必须重启应用才生效（曾出现在 backdropPreferenceScope）。
void main() {
  test('所有 *PreferenceScope 常量都必须接入 PreferenceSyncHandler', () {
    final scopePattern = RegExp(
      r"const\s+(\w+PreferenceScope)\s*=\s*'([^']+)';",
    );
    final declaredScopes = <String, String>{};

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final content = entity.readAsStringSync();
      for (final match in scopePattern.allMatches(content)) {
        declaredScopes[match.group(1)!] = match.group(2)!;
      }
    }

    expect(declaredScopes, isNotEmpty);

    final handlerSource =
        File('lib/app/sync/preference_sync_handler.dart').readAsStringSync();
    final missing = <String>[];
    for (final entry in declaredScopes.entries) {
      if (!handlerSource.contains(entry.key) ||
          !handlerSource.contains('case ${entry.key}:')) {
        missing.add('${entry.key} (${entry.value})');
      }
    }

    expect(
      missing,
      isEmpty,
      reason:
          '以下偏好作用域未在 lib/app/sync/preference_sync_handler.dart 中登记并处理实时刷新：\n'
          '${missing.join('\n')}',
    );
  });
}
