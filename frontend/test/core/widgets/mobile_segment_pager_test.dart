import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';

/// 受控分段页的交互约定：不响应横向拖动，外部选段能同步落页。
void main() {
  const sections = <String>['a', 'b', 'c'];

  Widget page(String section) =>
      Center(child: Text('page-$section', textDirection: TextDirection.ltr));

  Widget harness({
    required String current,
    required ValueChanged<String> onChanged,
    bool interactionEnabled = true,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: MobileSegmentPager<String>(
          sections: sections,
          current: current,
          onChanged: onChanged,
          interactionEnabled: interactionEnabled,
          pageBuilder: (context, section) => page(section),
        ),
      ),
    );
  }

  testWidgets('横向拖动不切换分段', (tester) async {
    final reported = <String>[];
    await tester.pumpWidget(harness(current: 'a', onChanged: reported.add));
    await tester.pumpAndSettle();
    expect(find.text('page-a'), findsOneWidget);

    await tester.dragFrom(const Offset(300, 300), const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(reported, isEmpty);
    expect(find.text('page-a'), findsOneWidget);
  });

  testWidgets('外部改选切换到指定分段', (tester) async {
    await tester.pumpWidget(harness(current: 'a', onChanged: (_) {}));
    await tester.pumpAndSettle();
    await tester.pumpWidget(harness(current: 'c', onChanged: (_) {}));
    await tester.pump(const Duration(milliseconds: 210));
    final reveal = find.descendant(
      of: find.byType(MobileSegmentPager<String>),
      matching: find.byType(Opacity),
    );
    final midwayOpacity = tester.widget<Opacity>(reveal).opacity;
    expect(midwayOpacity, greaterThan(0));
    expect(midwayOpacity, lessThan(1));
    await tester.pumpAndSettle();

    expect(find.text('page-c'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('旧关闭标志兼容且外部改选仍能落页', (tester) async {
    final reported = <String>[];
    await tester.pumpWidget(
      harness(current: 'a', onChanged: reported.add, interactionEnabled: false),
    );
    await tester.pumpAndSettle();

    await tester.dragFrom(const Offset(300, 300), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(reported, isEmpty, reason: '关闭态下横滑必须完全不生效');
    expect(find.text('page-a'), findsOneWidget);

    // 同一状态下外部改选必须还能落页：证明关掉的是手势，不是滚动本身。
    await tester.pumpWidget(
      harness(current: 'b', onChanged: reported.add, interactionEnabled: false),
    );
    await tester.pumpAndSettle();
    expect(find.text('page-b'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('减少动效时外部改选直接落页', (tester) async {
    Widget reduced({required String current}) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(
          body: MobileSegmentPager<String>(
            sections: sections,
            current: current,
            onChanged: (_) {},
            pageBuilder: (context, section) => page(section),
          ),
        ),
      ),
    );

    await tester.pumpWidget(reduced(current: 'a'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(reduced(current: 'c'));
    // jumpToPage 当帧生效，不会向 animateToPage 传零时长。
    await tester.pump();
    expect(find.text('page-c'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宿主接管与交还分页控制器都不悬空', (tester) async {
    Widget withController(PageController? controller) => MaterialApp(
      home: Scaffold(
        body: MobileSegmentPager<String>(
          sections: sections,
          current: 'a',
          controller: controller,
          onChanged: (_) {},
          pageBuilder: (context, section) => page(section),
        ),
      ),
    );

    await tester.pumpWidget(withController(null));
    await tester.pumpAndSettle();
    final hostController = PageController();
    addTearDown(hostController.dispose);

    await tester.pumpWidget(withController(hostController));
    await tester.pumpAndSettle();
    expect(find.text('page-a'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 宿主交还控制权：组件必须补建内建控制器而不是继续持有已释放的实例。
    await tester.pumpWidget(withController(null));
    await tester.pumpAndSettle();
    expect(find.text('page-a'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
