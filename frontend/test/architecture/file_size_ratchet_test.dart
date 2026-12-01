import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'source_size_baseline.dart';

/// 源码行数棘轮：存量长文件只能缩小，不能继续变大。
///
/// 行数只是可观测指标，不是拆分的理由；拆分只按职责边界决定。硬上限见
/// `dart_source_size_test.dart`，本用例仅锁定已登记文件的当前行数。
void main() {
  test('已登记长文件不得超过棘轮基线', () {
    final violations = <String>[];
    for (final entry in sourceLineCaps.entries) {
      final file = File(entry.key);
      if (!file.existsSync()) {
        violations.add('${entry.key} 已不存在，请从基线删除');
        continue;
      }
      final lines = file.readAsLinesSync().length;
      if (lines > entry.value) {
        violations.add('${entry.key} lines=$lines cap=${entry.value}');
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          '已登记长文件继续变大，请先按职责拆分再提交；拆分后同步收紧基线：\n'
          '${violations.join('\n')}',
    );
  });
}
