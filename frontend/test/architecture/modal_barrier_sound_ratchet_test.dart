import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 禁止业务代码出现 `barrierDismissible: false`。
///
/// Flutter 的 `ModalBarrier` 在 `dismissible: false` 时被点击会执行
/// `SystemSound.play(SystemSoundType.alert)`，Windows 引擎把它实现成
/// `MessageBeep(MB_OK)`：用户点一下弹窗外的遮罩（视觉上就是点在页面上）
/// 就会听到一声系统「叮」。管理台的维护确认、日志/会话清理、设置里的
/// 测试邮件弹窗都踩过这个坑（见 `workstation_dialog_barrier_sound_test.dart`）。
///
/// 需要「点遮罩不可关闭」时，用始终可关闭的遮罩 + `PopScope(canPop: false)`
/// 拦下 pop（统一走 [showWorkstationDialog] / [showWorkstationGeneralDialog]），
/// 语义一致但不会发声。
void main() {
  // 三条都指向同一个框架行为：ModalBarrier / ModalBottomSheet 的遮罩一旦
  // 不可关闭，被点击就走 SystemSound.play(alert)。
  const banned = <String>['barrierDismissible: false', 'isDismissible: false'];

  test('业务代码不得声明不可关闭的模态遮罩', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final source = _stripComments(entity.readAsStringSync());
      for (final pattern in banned) {
        if (source.contains(pattern)) {
          offenders.add('${entity.path} → $pattern');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          '不可关闭的遮罩被点击会触发系统 alert 提示音。'
          '改用 PopScope(canPop: false) + 可关闭遮罩：\n${offenders.join('\n')}',
    );
  });
}

/// 去掉注释，避免把「解释为什么不能用」的文档算成违规。
String _stripComments(String source) {
  final withoutBlock = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  return withoutBlock.replaceAll(RegExp(r'//[^\n]*'), '');
}
