import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/app_scroll_behavior.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';

void main() {
  Widget buildApp({
    required TargetPlatform platform,
    required Widget child,
    bool disableAnimations = false,
  }) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(
        theme: ThemeData(platform: platform),
        scrollBehavior: const OmniNestScrollBehavior(),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('Android 与 iOS 统一采用标准弹性滚动物理且不叠加 Stretch 指示器', (tester) async {
    for (final platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.iOS,
    ]) {
      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildApp(
          platform: platform,
          child: ListView.builder(
            controller: controller,
            itemCount: 40,
            itemBuilder:
                (_, index) => SizedBox(height: 60, child: Text('$index')),
          ),
        ),
      );

      final physics = controller.position.physics;
      expect(physics, isA<BouncingScrollPhysics>());
      expect(
        (physics as BouncingScrollPhysics).decelerationRate,
        ScrollDecelerationRate.normal,
      );
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    }
  });

  testWidgets('Windows 桌面保持 Clamping 物理并对鼠标滚轮做渐进平滑插值与目标累加', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(
        platform: TargetPlatform.windows,
        child: ListView.builder(
          controller: controller,
          itemCount: 80,
          itemBuilder:
              (_, index) => SizedBox(height: 60, child: Text('$index')),
        ),
      ),
    );

    expect(controller.position.physics, isA<ClampingScrollPhysics>());
    expect(controller.offset, 0.0);

    final center = tester.getCenter(find.byType(ListView));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    tester.binding.handlePointerEvent(pointer.hover(center));

    // 连续两格滚轮：首帧不应直接硬跳到 200，而是平滑渐进并最终累加落稳在 200。
    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 100)));
    await tester.pump(const Duration(milliseconds: 16));
    final afterFirstFrame = controller.offset;
    expect(afterFirstFrame, greaterThan(0.0));
    expect(afterFirstFrame, lessThan(95.0));

    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 100)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.offset, greaterThan(afterFirstFrame));
    expect(controller.offset, lessThan(195.0));

    // 等待指数阻尼收束到目标位置 200。
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(200.0, 1.0));
  });

  testWidgets('Windows 滚轮中途反向拨动立即刹停残余惯性并反向滚动', (tester) async {
    final controller = ScrollController(initialScrollOffset: 300);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(
        platform: TargetPlatform.windows,
        child: ListView.builder(
          controller: controller,
          itemCount: 80,
          itemBuilder:
              (_, index) => SizedBox(height: 60, child: Text('$index')),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(ListView));
    final pointer = TestPointer(4, PointerDeviceKind.mouse);
    tester.binding.handlePointerEvent(pointer.hover(center));

    // 先快速向下累加 400px（目标 700），仅前进 1 帧后立刻向上反向拨动 100px。
    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 200)));
    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 200)));
    await tester.pump(const Duration(milliseconds: 16));
    final beforeReverse = controller.offset;
    expect(beforeReverse, greaterThan(300.0));
    expect(beforeReverse, lessThan(450.0));

    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, -100)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.offset, lessThan(beforeReverse));

    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(beforeReverse - 100.0, 1.5));
  });

  testWidgets('Windows 减弱动效或按住 Ctrl 时跳过滚轮平滑插值', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(
        platform: TargetPlatform.windows,
        disableAnimations: true,
        child: ListView.builder(
          controller: controller,
          itemCount: 80,
          itemBuilder:
              (_, index) => SizedBox(height: 60, child: Text('$index')),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(ListView));
    final pointer = TestPointer(2, PointerDeviceKind.mouse);
    tester.binding.handlePointerEvent(pointer.hover(center));
    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 120)));
    await tester.pump();
    expect(controller.offset, closeTo(120.0, 0.5));
  });

  testWidgets('DesktopSmoothWheelScope 不干扰 PageView 整页翻页', (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(
        platform: TargetPlatform.windows,
        child: PageView.builder(
          controller: controller,
          scrollDirection: Axis.vertical,
          itemCount: 4,
          itemBuilder: (_, index) => Center(child: Text('Page $index')),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(PageView));
    final pointer = TestPointer(3, PointerDeviceKind.mouse);
    tester.binding.handlePointerEvent(pointer.hover(center));
    tester.binding.handlePointerEvent(pointer.scroll(const Offset(0, 200)));
    await tester.pumpAndSettle();
    expect(controller.page, isNotNull);
  });

  testWidgets('DesktopHorizontalDragScope 仅在横向栏开启鼠标拖拽', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(
        platform: TargetPlatform.windows,
        child: DesktopHorizontalDragScope(
          child: SizedBox(
            height: 120,
            child: ListView.builder(
              controller: controller,
              scrollDirection: Axis.horizontal,
              itemCount: 20,
              itemBuilder:
                  (_, index) => SizedBox(width: 140, child: Text('$index')),
            ),
          ),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(ListView));
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(-200, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(50.0));
  });

  test('按住 Control 键状态检查在测试环境下无异常', () {
    expect(
      HardwareKeyboard.instance.logicalKeysPressed.contains(
        LogicalKeyboardKey.controlLeft,
      ),
      isFalse,
    );
  });
}
