import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_dock.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/widgets/desktop_chart_tooltip.dart';

import 'desktop_test_harness.dart';

/// 详情浮层回归：图表悬停气泡与右侧详情坞都挂在 `Overlay` / 零宽容器上，
/// 这两处历史上分别踩过 `StackParentData` 强转崩溃与收起态模糊常驻，
/// 这里用最小装配钉住行为，避免同类改动再次退化。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('图表悬停气泡反复显隐不抛 StackParentData 异常', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      var visible = false;
      late StateSetter setVisible;

      await tester.pumpWidget(
        wrapDesktop(
          StatefulBuilder(
            builder: (context, setState) {
              setVisible = setState;
              return Center(
                child: DesktopBarTipOverlay(
                  visible: visible,
                  title: 'Jan',
                  value: '1.2k',
                  child: const SizedBox(width: 48, height: 120),
                ),
              );
            },
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      setVisible(() => visible = true);
      await tester.pumpAndSettle();
      expect(find.text('1.2k'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 鼠标在多根柱子之间快速滑动：连续显隐是崩溃的原始触发路径。
      for (var i = 0; i < 5; i++) {
        setVisible(() => visible = !visible);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('1.2k'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('详情坞收起后卸载毛玻璃子树', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: wrapDesktop(const SizedBox(width: 348, child: DesktopDock())),
        ),
      );
      await tester.pump();

      expect(
        find.byType(BackdropFilter),
        findsNothing,
        reason: '收起态不应常驻 BackdropFilter(26)，否则每帧都在做 GPU 模糊合成。',
      );

      container
          .read(desktopShellProvider.notifier)
          .showDetail(
            const DesktopDetailData(
              id: 'film:test',
              kind: 'film',
              title: 'Dune',
              subtitle: '2021',
              factsLabel: 'Media',
              facts: [MapEntry('Year', '2021')],
            ),
          );
      await tester.pumpAndSettle();
      expect(find.text('Dune'), findsOneWidget);

      container.read(desktopShellProvider.notifier).setDock(false);
      await tester.pumpAndSettle();
      expect(
        find.text('Dune'),
        findsNothing,
        reason: '收起动画结束后必须卸载详情坞子树，避免隐藏态继续参与布局与语义树。',
      );
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('柱状图在相邻柱与柱间距间往返悬停气泡持续平滑不闪烁', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await tester.pumpWidget(
        wrapDesktop(
          const Center(
            child: SizedBox(
              width: 320,
              child: DesktopInteractiveBarChart(
                animateHeight: false,
                barSpacing: 8,
                items: [
                  DesktopChartBarItem(
                    fraction: 0.4,
                    color: Colors.green,
                    tipTitle: '5/1',
                    tipValue: '12 min',
                  ),
                  DesktopChartBarItem(
                    fraction: 0.8,
                    color: Colors.green,
                    tipTitle: '5/2',
                    tipValue: '45 min',
                  ),
                  DesktopChartBarItem(
                    fraction: 0.6,
                    color: Colors.green,
                    tipTitle: '5/3',
                    tipValue: '28 min',
                  ),
                  DesktopChartBarItem(
                    fraction: 0.9,
                    color: Colors.green,
                    tipTitle: '5/4',
                    tipValue: '60 min',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chartRect = tester.getRect(find.byType(DesktopInteractiveBarChart));
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      // 悬停第 1 根柱子
      await gesture.moveTo(Offset(chartRect.left + 30, chartRect.center.dy));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('12 min'), findsOneWidget);

      // 滑过第 1/2 柱间的 8px 缝隙：气泡不得消失
      await gesture.moveTo(Offset(chartRect.left + 78, chartRect.center.dy));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('12 min'), findsOneWidget);

      // 滑入第 2 根柱子并往返两次：单浮层平滑切换文案且无异常
      await gesture.moveTo(Offset(chartRect.left + 110, chartRect.center.dy));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('45 min'), findsOneWidget);

      await gesture.moveTo(Offset(chartRect.left + 30, chartRect.center.dy));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('12 min'), findsOneWidget);

      await gesture.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(find.text('12 min'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
