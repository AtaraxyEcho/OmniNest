import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

void main() {
  testWidgets('玻璃图标钮保持 48dp 圆形命中区', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MobileGlassIconButton(
            tooltip: 'Search',
            icon: Icons.search_rounded,
            onPressed: _noop,
          ),
        ),
      ),
    );

    final button = tester.widget<IconButton>(find.byType(IconButton));
    expect(
      tester.getSize(find.byType(MobileGlassIconButton)),
      const Size(48, 48),
    );
    expect(button.style!.shape!.resolve({}), isA<CircleBorder>());
  });
}

void _noop() {}
