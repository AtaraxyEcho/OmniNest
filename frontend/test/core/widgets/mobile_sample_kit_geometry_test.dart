import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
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
      BorderRadius.circular(16),
    );
  });

  // 首页聆听/照片轨的专辑卡按字号缩放后的轨高排版（Home 两处定高轨曾
  // 在默认字号下溢出 1px、大字号下溢出 9px），此处守住缩放链路不回退。
  for (final entry in [
    (baseHeight: 192.0, titleFontSize: 13.0, gap: 9.0),
    (baseHeight: 176.0, titleFontSize: 12.0, gap: 8.0),
  ]) {
    for (final scale in [1.0, 1.25, 1.6]) {
      testWidgets('专辑卡轨高 ${entry.baseHeight} 在 ${scale}x 字号下不溢出', (
        tester,
      ) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder:
                      (context) => SampleRail(
                        height: MobileLayoutTokens.scaleHeight(
                          context,
                          entry.baseHeight,
                        ),
                        children: [
                          SampleAlbumCard(
                            imageUrl: null,
                            title: 'Title',
                            subtitle: 'Subtitle',
                            titleFontSize: entry.titleFontSize,
                            artToTitleGap: entry.gap,
                          ),
                        ],
                      ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
