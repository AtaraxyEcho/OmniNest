import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_highlight_color_bar.dart';

void main() {
  Future<void> pumpBar(
    WidgetTester tester, {
    required String? selected,
    required ValueChanged<String> onSelect,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: const [Locale('zh'), Locale('en')],
        home: Scaffold(
          body: ReaderHighlightColorBar(
            selectedColor: selected,
            onSelect: onSelect,
          ),
        ),
      ),
    );
  }

  testWidgets('五个高亮色点均为 36dp 热区并回传颜色', (tester) async {
    String? picked;
    await pumpBar(
      tester,
      selected: '#F2D36B',
      onSelect: (color) => picked = color,
    );

    expect(find.byTooltip('黄色高亮'), findsOneWidget);
    expect(find.byTooltip('绿色高亮'), findsOneWidget);
    expect(find.byTooltip('蓝色高亮'), findsOneWidget);
    expect(find.byTooltip('粉色高亮'), findsOneWidget);
    expect(find.byTooltip('紫色高亮'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);

    final blue = find.byTooltip('蓝色高亮');
    expect(tester.getSize(blue).width, greaterThanOrEqualTo(36));
    await tester.tap(blue);
    await tester.pump();
    expect(picked, '#84B4D8');

    final green = find.byTooltip('绿色高亮');
    expect(tester.getSize(green).width, greaterThanOrEqualTo(36));
    await tester.tap(green);
    await tester.pump();
    expect(picked, '#8CC5B2');
  });

  testWidgets('已有选中色时显示选中环与对勾', (tester) async {
    await pumpBar(tester, selected: '#A99BD8', onSelect: (_) {});

    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
