import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/widgets/mobile_sample_kit.dart';

void main() {
  testWidgets('续播进度条跟随海报底部圆角裁切', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SamplePosterCard(
            imageUrl: null,
            title: 'Poster',
            subtitle: 'Progress',
            progress: 0.5,
          ),
        ),
      ),
    );

    final progress = find.descendant(
      of: find.byType(SamplePosterCard),
      matching: find.byType(FractionallySizedBox),
    );
    final clip =
        find.ancestor(of: progress, matching: find.byType(ClipRRect)).first;
    expect(
      tester.widget<ClipRRect>(clip).borderRadius,
      BorderRadius.circular(17),
    );
  });
}
