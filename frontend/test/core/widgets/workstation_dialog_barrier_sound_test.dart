import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/widgets/workstation_dialog.dart';

/// 不可关闭弹窗的遮罩不能发声。
///
/// Flutter 的 `ModalBarrier` 在 `dismissible: false` 时被点击会走
/// `SystemSound.play(SystemSoundType.alert)`，Windows 引擎把它实现成
/// `MessageBeep(MB_OK)`：管理台的高危确认、日志清理、会话清理和设置里的
/// 测试邮件等弹窗，点在遮罩上（看上去就是点在页面上）就会「叮」一声。
/// 这里把「不发声 + 不可关闭」固化成断言。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> alerts;

  setUp(() {
    alerts = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          // 只收 alert：测试环境默认 Android 平台，按钮点击本身会发 click 音，
          // 与 Windows 上的 MessageBeep 无关。
          if (call.method == 'SystemSound.play' &&
              '${call.arguments}' == 'SystemSoundType.alert') {
            alerts.add('${call.arguments}');
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pumpHost(
    WidgetTester tester, {
    required bool dismissible,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder:
                (context) => Center(
                  child: TextButton(
                    onPressed:
                        () => showWorkstationDialog<bool>(
                          context: context,
                          dismissible: dismissible,
                          builder:
                              (dialogContext) => const WorkstationDialogFrame(
                                title: 'Cleanup',
                                body: Text('DialogBody'),
                              ),
                        ),
                    child: const Text('open'),
                  ),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // 打开动作本身也不应发声。
    expect(alerts, isEmpty);
  }

  /// 弹窗居中、遮罩铺满：左上角一定落在遮罩上。
  const barrierPoint = Offset(8, 8);

  testWidgets('不可关闭弹窗：点遮罩不发声且保持打开', (tester) async {
    await pumpHost(tester, dismissible: false);
    expect(find.text('DialogBody'), findsOneWidget);

    await tester.tapAt(barrierPoint);
    await tester.pumpAndSettle();

    expect(alerts, isEmpty);
    expect(find.text('DialogBody'), findsOneWidget);
  });

  testWidgets('可关闭弹窗：点遮罩关闭且不发声', (tester) async {
    await pumpHost(tester, dismissible: true);

    await tester.tapAt(barrierPoint);
    await tester.pumpAndSettle();

    expect(alerts, isEmpty);
    expect(find.text('DialogBody'), findsNothing);
  });

  testWidgets('Escape 仍按 dismissible 决定是否关闭', (tester) async {
    await pumpHost(tester, dismissible: false);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('DialogBody'), findsOneWidget);
    expect(alerts, isEmpty);
  });

  testWidgets('对照组：裸 ModalBarrier(dismissible: false) 确实会发 alert', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            const ModalBarrier(dismissible: false, color: Color(0x88000000)),
            const Center(child: Text('Under')),
          ],
        ),
      ),
    );

    await tester.tapAt(barrierPoint);
    await tester.pump();

    // 证明上面的用例有能力捕捉到这个提示音，而不是断言写空。
    expect(alerts, ['SystemSoundType.alert']);
  });
}
