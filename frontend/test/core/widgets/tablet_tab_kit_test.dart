import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/tablet_v2_tokens.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/tablet_tab_kit.dart';

void main() {
  testWidgets('TabletSegmentedTabs 在 Glass/Solid/亮暗/卡片内五态材质下无异常且响应切换', (
    tester,
  ) async {
    final configs = <({Brightness brightness, bool solid, bool onCard})>[
      (brightness: Brightness.dark, solid: false, onCard: false),
      (brightness: Brightness.light, solid: false, onCard: false),
      (brightness: Brightness.dark, solid: true, onCard: false),
      (brightness: Brightness.light, solid: true, onCard: false),
      (brightness: Brightness.light, solid: false, onCard: true),
    ];

    for (final cfg in configs) {
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme:
              cfg.brightness == Brightness.dark
                  ? OmniNestTheme.dark()
                  : OmniNestTheme.light(),
          home: LowPerfScope(
            enabled: false,
            solidSurface: cfg.solid,
            child: BackdropVisualScope(
              data: const BackdropVisualData(active: true),
              child: TabletSurfaceContext(
                onCardSurface: cfg.onCard,
                child: Scaffold(
                  body: StatefulBuilder(
                    builder:
                        (context, setState) => TabletSegmentedTabs(
                          selectedIndex: selected,
                          onSelected: (i) => setState(() => selected = i),
                          items: const [
                            TabletTabItem(label: '歌曲', count: 12),
                            TabletTabItem(label: '专辑', count: 4),
                            TabletTabItem(label: '艺人', count: 3),
                          ],
                        ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('艺人'));
      await tester.pumpAndSettle();

      expect(selected, 2, reason: '配置 $cfg 下应成功切换到艺人分段');
      expect(tester.takeException(), isNull, reason: '配置 $cfg 不应抛出渲染异常');
    }
  });

  testWidgets('TabletFilterChipRow 响应筛选并暴露选中语义', (tester) async {
    final handle = tester.ensureSemantics();
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniNestTheme.dark(),
        home: Scaffold(
          body: StatefulBuilder(
            builder:
                (context, setState) => TabletFilterChipRow(
                  selectedIndex: selected,
                  onSelected: (i) => setState(() => selected = i),
                  items: const [
                    TabletTabItem(label: '全部', count: 20),
                    TabletTabItem(label: '本地', count: 12),
                    TabletTabItem(label: '在线', count: 8),
                  ],
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('本地'));
    await tester.pumpAndSettle();

    expect(selected, 1);
    final selectedSemantics = tester.getSemantics(find.text('本地')).toString();
    expect(selectedSemantics, contains('isSelected'));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
