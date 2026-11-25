import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';

/// `showResponsiveDialog` 的宿主分流契约。
///
/// 托管桌面壳内必须走自绘 Overlay（`DesktopModalResultScope`，无
/// `ModalBarrier`）；其余形态继续走工位弹窗路由。这条契约决定了管理台
/// 弹窗会不会把 `ModalBarrier` 一起拖进来。
void main() {
  Widget host({required bool hosted}) {
    return MaterialApp(
      theme: DesktopTheme.resolve(isDark: true),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      home: DesktopShellScope(
        hosted: hosted,
        child: Scaffold(
          body: Builder(
            builder:
                (context) => Center(
                  child: TextButton(
                    onPressed:
                        () => showResponsiveDialog<void>(
                          context: context,
                          builder: (_) => const Text('DIALOG_BODY'),
                        ),
                    child: const Text('open'),
                  ),
                ),
          ),
        ),
      ),
    );
  }

  testWidgets('托管桌面：走自绘 Overlay，不产生新的 ModalBarrier', (tester) async {
    await tester.pumpWidget(host(hosted: true));
    final barriersBefore = find.byType(ModalBarrier).evaluate().length;

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(DesktopModalResultScope), findsOneWidget);
    expect(find.text('DIALOG_BODY'), findsOneWidget);
    expect(find.byType(ModalBarrier).evaluate().length, barriersBefore);
  });

  testWidgets('非托管：继续走工位弹窗路由', (tester) async {
    await tester.pumpWidget(host(hosted: false));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('DIALOG_BODY'), findsOneWidget);
    expect(find.byType(DesktopModalResultScope), findsNothing);
  });
}
