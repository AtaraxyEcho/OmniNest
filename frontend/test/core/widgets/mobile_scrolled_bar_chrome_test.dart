import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';

class _MountCounterChild extends StatefulWidget {
  const _MountCounterChild({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_MountCounterChild> createState() => _MountCounterChildState();
}

class _MountCounterChildState extends State<_MountCounterChild> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 56, child: Center(child: Text('TopBar')));
  }
}

void main() {
  Widget wrap({
    required Widget child,
    MobileEnvPalette palette = MobileEnvPalette.light,
    bool solidSurface = false,
  }) {
    Widget body = Scaffold(
      body: Align(alignment: Alignment.topCenter, child: child),
    );
    if (solidSurface) {
      body = LowPerfScope(enabled: false, solidSurface: true, child: body);
    }
    return MaterialApp(
      theme: ThemeData(brightness: palette.brightness).withEnvPalette(palette),
      home: body,
    );
  }

  test('MobileScrolledBarChrome.ramp 按滚动区间平滑归一化', () {
    expect(MobileScrolledBarChrome.ramp(-10, start: 4, end: 64), 0.0);
    expect(MobileScrolledBarChrome.ramp(4, start: 4, end: 64), 0.0);
    expect(
      MobileScrolledBarChrome.ramp(34, start: 4, end: 64),
      closeTo(0.5, 1e-6),
    );
    expect(MobileScrolledBarChrome.ramp(64, start: 4, end: 64), 1.0);
    expect(MobileScrolledBarChrome.ramp(200, start: 4, end: 64), 1.0);
    expect(MobileScrolledBarChrome.ramp(10, start: 10, end: 10), 0.0);
    expect(MobileScrolledBarChrome.ramp(11, start: 10, end: 10), 1.0);
  });

  testWidgets('连续滚动进度 0 -> 1 -> 0 全程不重挂子节点且静止态零模糊', (tester) async {
    var initCount = 0;

    Widget buildAt(double progress) => wrap(
      child: MobileScrolledBarChrome(
        scrollProgress: progress,
        child: _MountCounterChild(onInit: () => initCount++),
      ),
    );

    await tester.pumpWidget(buildAt(0.0));
    expect(initCount, 1);
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.pumpWidget(buildAt(0.35));
    expect(initCount, 1, reason: '顶栏背景层必须作为兄弟节点挂载，不得重挂子节点引发闪跳');
    expect(find.byType(BackdropFilter), findsOneWidget);

    await tester.pumpWidget(buildAt(1.0));
    expect(initCount, 1);
    expect(find.byType(BackdropFilter), findsOneWidget);

    await tester.pumpWidget(buildAt(0.0));
    expect(initCount, 1);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('Solid 材质下滚动过渡全程零模糊且不重挂子节点', (tester) async {
    var initCount = 0;

    Widget buildAt(double progress) => wrap(
      solidSurface: true,
      child: MobileScrolledBarChrome(
        scrollProgress: progress,
        child: _MountCounterChild(onInit: () => initCount++),
      ),
    );

    await tester.pumpWidget(buildAt(0.0));
    await tester.pumpWidget(buildAt(0.5));
    await tester.pumpWidget(buildAt(1.0));
    expect(initCount, 1);
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
