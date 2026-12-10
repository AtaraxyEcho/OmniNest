import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 加载动画门禁（M10）。
///
/// 项目规则是「一屏至多一处**加载**动画」，骨架块必须静态。这条规则此前只写在
/// 约定里、没有任何判据，所以新增转圈没人拦。这里钉两条：
///
/// 1. 同一个文件不得同时出现整屏 `AppLoading()` 与区级 `MobileLoadingLine`——
///    这两类一旦同屏就是两处加载动画。2026-10-14 实测违例为 0，所以这条是
///    常驻闸门而不是存量登记。
/// 2. `CircularProgressIndicator` 总数只降不升。基线取实测值，新增必须走
///    "接完一个面就把常数降到新值"的棘轮口径，和字号/时长棘轮同一形态。
///
/// 分档说明：整屏档 `AppLoading()`、区级档 `MobileLoadingLine` 与内联档
/// `CircularProgressIndicator` 分开计数。2026-11-26 将 17 处整块加载收敛到
/// `AppLoading` 后，内联构造器实测 118 处；注释中的名称不计入。
/// 2026-12-09 抬到 119：认证屏新建的 `core/auth/auth_screen_chrome.dart` 在
/// `AuthPrimaryButton` 与 `AuthGhostButton` 各加了一枚 18×18 提交态转圈。
/// 两者都是按钮内联反馈（原型登录/连接按钮提交时的忙碌态），不是页面级加载，
/// 同屏也不存在第二处，因此按本闸门自己的口径登记而非回退。
void main() {
  const inlineSpinnerCeiling = 119;

  List<File> dartFiles() {
    return Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
  }

  test('同一文件不得同时使用整屏与区级加载动画', () {
    final offenders = <String>[];
    for (final file in dartFiles()) {
      final source = file.readAsStringSync();
      if (source.contains('AppLoading()') &&
          source.contains('MobileLoadingLine')) {
        offenders.add(file.path);
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          '一屏至多一处加载动画，以下文件同时挂了整屏与区级两种：'
          '\n${offenders.join('\n')}',
    );
  });

  test('内联转圈总数不再增长', () {
    var total = 0;
    final constructor = RegExp(
      r'\bCircularProgressIndicator(?:\.adaptive)?\s*\(',
    );
    for (final file in dartFiles()) {
      total += constructor.allMatches(file.readAsStringSync()).length;
    }
    expect(
      total,
      lessThanOrEqualTo(inlineSpinnerCeiling),
      reason:
          '当前 $total 处。接完一个面请把基线降到新值；'
          '要新增内联转圈，先确认它不是页面级反馈（页面级走 MobileLoadingLine，'
          '且同屏不得有第二处）。',
    );
  });
}
