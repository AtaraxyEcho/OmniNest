import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 分段切换只允许一种跟手实现（D4 裁定，2026-10-14）。
///
/// 托管分段面（媒体库/照片/音乐/影视）一律走 `MobileSegmentPager`。
/// 历史遗留的 `MobileSectionSwipe` 已随 Phase 3.2 彻底清退并删除，
/// 本闸门持续守住源码树不再重新引入甩动跳格检测器。
void main() {
  const definition = 'lib/core/widgets/mobile_section_swipe.dart';

  test('MobileSectionSwipe 定义与引用已彻底清退', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue, reason: '应在 frontend/ 下运行');
    expect(
      File(definition).existsSync(),
      isFalse,
      reason: '$definition 已清退，不得重新引入甩动跳格检测器',
    );

    final offenders = <String>[];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final path = entity.path.replaceAll(r'\', '/');
      if (entity.readAsStringSync().contains('MobileSectionSwipe')) {
        offenders.add(path);
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          '分段切换必须用 MobileSegmentPager；下列文件引用了已清退的甩动跳格检测器：'
          '\n${offenders.join('\n')}',
    );
  });
}
