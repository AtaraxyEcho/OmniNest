import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/features/profile/application/two_factor_controller.dart';
import 'package:omninest/features/profile/presentation/widgets/profile_two_factor_backup_codes_dialog.dart';

class _MockTwoFactorController extends Mock implements TwoFactorController {}

void main() {
  late _MockTwoFactorController controller;

  setUp(() {
    controller = _MockTwoFactorController();
    when(() => controller.backupCodesStatus()).thenAnswer(
      (_) async => const TwoFactorBackupCodesData(
        enabled: true,
        remainingCount: 7,
        totalCount: 10,
      ),
    );
  });

  Future<void> pumpDialogHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [twoFactorControllerProvider.overrideWithValue(controller)],
        child: MaterialApp(
          theme: DesktopTheme.resolve(isDark: true),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => Center(
                    child: TextButton(
                      onPressed: () {
                        showTwoFactorBackupCodesDialog(context);
                      },
                      child: const Text('open'),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('桌面备用码弹层展示剩余数量与总数', (tester) async {
    await pumpDialogHost(tester);
    await openDialog(tester);

    expect(find.text('剩余 7 / 共 10 个'), findsOneWidget);
    expect(find.text('重生备份码'), findsOneWidget);
    verify(() => controller.backupCodesStatus()).called(1);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
  });

  testWidgets('重生备用码清理验证输入、一次性展示且关闭后不残留', (tester) async {
    final codes = List<String>.generate(
      10,
      (index) => 'TEST-${index.toString().padLeft(2, '0')}-CODE',
    );
    var statusCalls = 0;
    when(() => controller.backupCodesStatus()).thenAnswer((_) async {
      statusCalls += 1;
      return TwoFactorBackupCodesData(
        enabled: true,
        remainingCount: statusCalls == 1 ? 7 : 10,
        totalCount: 10,
      );
    });
    when(
      () => controller.regenerateBackupCodes(
        password: any(named: 'password'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) async => codes);
    await pumpDialogHost(tester);
    await openDialog(tester);

    await tester.tap(find.text('重生备份码'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('profileTwoFactorBackupPasswordField')),
      'test-password-value',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('profileTwoFactorBackupCodeField')),
      ' 123456 ',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('profileTwoFactorRegenerateButton')),
    );
    await tester.pumpAndSettle();

    verify(
      () => controller.regenerateBackupCodes(
        password: 'test-password-value',
        code: '123456',
      ),
    ).called(1);
    expect(
      find.byKey(const ValueKey<String>('profileTwoFactorBackupPasswordField')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('profileTwoFactorBackupCodeField')),
      findsNothing,
    );
    for (final code in codes) {
      expect(
        find.byWidgetPredicate(
          (widget) => widget is SelectableText && widget.data == code,
        ),
        findsOneWidget,
      );
    }
    final doneButton = tester.widget<DesktopButton>(
      find.byKey(
        const ValueKey<String>('profileTwoFactorBackupCodesDoneButton'),
      ),
    );
    expect(doneButton.onPressed, isNull, reason: '确认已保存前不得完成');

    await tester.tap(
      find.byKey(
        const ValueKey<String>('profileTwoFactorBackupCodesSavedCheck'),
      ),
    );
    await tester.pump();
    expect(
      tester
          .widget<DesktopButton>(
            find.byKey(
              const ValueKey<String>('profileTwoFactorBackupCodesDoneButton'),
            ),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(
      find.byKey(
        const ValueKey<String>('profileTwoFactorBackupCodesDoneButton'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNothing);

    await openDialog(tester);
    expect(find.text('剩余 10 / 共 10 个'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
  });
}
