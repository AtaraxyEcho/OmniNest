import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_edit_dialog.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 移动资料表单与桌面设置共用编辑窗口：字段预填、规范化保存与内联校验。
void main() {
  Future<void> pumpDialog(
    WidgetTester tester, {
    required Future<bool> Function(String, String) onSave,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => ProfileEditDialog.show(
                        context,
                        initialDisplayName: 'Ataraxy',
                        initialEmail: 'ataraxy@omninest.local',
                        onSave: onSave,
                      ),
                  child: const Text('打开编辑'),
                ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开编辑'));
    await tester.pumpAndSettle();
  }

  testWidgets('编辑资料入口打开窗口并携带修改值保存', (tester) async {
    String? savedName;
    String? savedEmail;
    await pumpDialog(
      tester,
      onSave: (displayName, email) async {
        savedName = displayName;
        savedEmail = email;
        return true;
      },
    );

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), '  New Name  ');
    await tester.enterText(fields.at(1), 'new@example.com');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();

    expect(savedName, 'New Name');
    expect(savedEmail, 'new@example.com');
    expect(find.text('编辑个人资料'), findsNothing, reason: '保存成功后窗口应关闭');
  });

  testWidgets('昵称清空时内联报错且不触发保存', (tester) async {
    var saveCalls = 0;
    await pumpDialog(
      tester,
      onSave: (displayName, email) async {
        saveCalls += 1;
        return true;
      },
    );

    await tester.enterText(find.byType(TextField).at(0), '   ');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();

    expect(saveCalls, 0);
    expect(find.text('显示昵称长度须为 1-120 个字符'), findsOneWidget);
    expect(find.text('编辑个人资料'), findsOneWidget, reason: '校验失败窗口保持打开');
  });
}
