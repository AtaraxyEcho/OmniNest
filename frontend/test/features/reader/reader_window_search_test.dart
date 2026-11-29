import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_find_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  group('章内搜索的下标域（R10）', () {
    testWidgets('小写化会变长的字符不推走后续命中下标', (tester) async {
      // `İ`(U+0130) 小写化是 i + 组合点两个码元。旧实现先 toLowerCase 整串再
      // indexOf，得到的下标属于"变长之后的串"，拿去切原串就整体偏一位：
      // 高亮框住的是别人的字，跳转也落到错的位置。
      const plainText = 'İstanbul yolda İstanbul 见路不止';
      final selected = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 420,
              height: 640,
              child: ReaderFindPanel(
                plainText: plainText,
                settings: ReaderViewSettings(),
                onSelect: selected.add,
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'İstanbul');
      await tester.pump();

      expect(find.byType(ListTile), findsNWidgets(2));
      await tester.tap(find.byType(ListTile).last);
      await tester.pump();

      expect(selected, [15], reason: '第二个 İstanbul 在原串的第 15 个码元，不在变长后的 16/17');
    });
  });
}
