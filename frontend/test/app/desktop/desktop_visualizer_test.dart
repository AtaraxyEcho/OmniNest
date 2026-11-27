import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';

/// 播放态频谱逐帧计算出的柱高必须真正触发重绘，且不依赖 60fps 重建 Widget 树。
///
/// 回归点：
/// 1. `_tick` 原地修改 `_value` 时，必须通过 `CustomPainter(repaint: ...)` 派发重绘通知，
///    否则画布会保持静止；
/// 2. 暂停播放后应平滑回落，完全静止后停表不再触发多余重绘。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('播放时频谱通过 repaint 通知每帧重绘且不重建 painter', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 120,
            child: DesktopVisualizer(
              playing: true,
              color: Colors.white,
              bars: 14,
              seed: 3,
            ),
          ),
        ),
      ),
    );

    final visualizer = find.byType(DesktopVisualizer);
    final paint = find.descendant(
      of: visualizer,
      matching: find.byType(CustomPaint),
    );

    final first = tester.widget<CustomPaint>(paint).painter!;
    var repaintCount = 0;
    void onRepaint() => repaintCount++;
    first.addListener(onRepaint);
    addTearDown(() => first.removeListener(onRepaint));

    await tester.pump(const Duration(milliseconds: 32));
    final afterFirstFrame = repaintCount;
    expect(afterFirstFrame, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 32));
    final second = tester.widget<CustomPaint>(paint).painter!;
    expect(second, same(first));
    expect(repaintCount, greaterThan(afterFirstFrame));
  });

  testWidgets('暂停后频谱平滑回落并在静止后停止重绘', (tester) async {
    Widget buildVisualizer(bool playing) {
      return MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 120,
            child: DesktopVisualizer(
              playing: playing,
              color: Colors.white,
              bars: 14,
              seed: 3,
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildVisualizer(true));
    final paint = find.descendant(
      of: find.byType(DesktopVisualizer),
      matching: find.byType(CustomPaint),
    );
    final painter = tester.widget<CustomPaint>(paint).painter!;
    var repaintCount = 0;
    void onRepaint() => repaintCount++;
    painter.addListener(onRepaint);
    addTearDown(() => painter.removeListener(onRepaint));

    await tester.pump(const Duration(milliseconds: 160));
    expect(repaintCount, greaterThan(0));

    await tester.pumpWidget(buildVisualizer(false));
    final countOnPause = repaintCount;
    await tester.pump(const Duration(milliseconds: 48));
    expect(repaintCount, greaterThan(countOnPause));

    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 32));
    }
    final countAfterSettled = repaintCount;
    await tester.pump(const Duration(milliseconds: 64));
    expect(repaintCount, equals(countAfterSettled));
  });
}
