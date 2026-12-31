import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_keyboard_scope.dart';
import 'package:omninest/app/desktop/desktop_workspace_keep_alive.dart';

class _StatefulProbe extends StatefulWidget {
  const _StatefulProbe({
    required this.name,
    required this.onMount,
    required this.onKeyboardCheckReady,
    this.section,
    this.sectionToken = 0,
  });

  final String name;
  final VoidCallback onMount;
  final ValueChanged<bool> onKeyboardCheckReady;
  final String? section;
  final int sectionToken;

  @override
  State<_StatefulProbe> createState() => _StatefulProbeState();
}

class _StatefulProbeState extends State<_StatefulProbe> {
  int _counter = 0;
  late String _activeSection = widget.section ?? 'default';

  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  void didUpdateWidget(covariant _StatefulProbe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.sectionToken != oldWidget.sectionToken &&
        widget.section != null) {
      _activeSection = widget.section!;
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.onKeyboardCheckReady(isDesktopWorkspaceKeyboardReady(context));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${widget.name}:count=$_counter:section=$_activeSection'),
        TextButton(
          onPressed: () => setState(() => _counter++),
          child: Text('inc:${widget.name}'),
        ),
      ],
    );
  }
}

void main() {
  testWidgets('桌面 /music 与 /photos 懒挂载保活：切离再切回不重建，离屏屏蔽快捷键，切账号重置', (
    tester,
  ) async {
    var musicMounts = 0;
    var photosMounts = 0;
    var musicKeyboardReady = false;
    var photosKeyboardReady = false;

    final builders = <String, DesktopKeepAliveBuilder>{
      '/music':
          (context, uri, sectionToken) => _StatefulProbe(
            name: 'music',
            onMount: () => musicMounts++,
            onKeyboardCheckReady: (ready) => musicKeyboardReady = ready,
            section: uri.queryParameters['section'],
            sectionToken: sectionToken,
          ),
      '/photos':
          (context, uri, sectionToken) => _StatefulProbe(
            name: 'photos',
            onMount: () => photosMounts++,
            onKeyboardCheckReady: (ready) => photosKeyboardReady = ready,
            section: uri.queryParameters['section'],
            sectionToken: sectionToken,
          ),
    };

    Future<void> pumpAt(String path, {int sessionEpoch = 1}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DesktopWorkspaceKeepAliveHost(
            path: path,
            sessionEpoch: sessionEpoch,
            builders: builders,
            child: Center(child: Text('nav:$path')),
          ),
        ),
      );
      await tester.pump();
    }

    // 1. 初始在 /portal：/music 与 /photos 尚未访问，零预挂载开销。
    await pumpAt('/portal');
    expect(musicMounts, 0);
    expect(photosMounts, 0);
    expect(find.text('nav:/portal'), findsOneWidget);

    // 2. 首次进入 /music：挂载并修改页内状态。
    await pumpAt('/music');
    expect(musicMounts, 1);
    expect(musicKeyboardReady, isTrue);
    await tester.tap(find.text('inc:music'));
    await tester.pump();
    expect(find.text('music:count=1:section=default'), findsOneWidget);

    // 3. 切到 /photos：/music 进入离屏休眠（快捷键守卫返回 false），/photos 首次挂载。
    await pumpAt('/photos');
    expect(musicMounts, 1);
    expect(photosMounts, 1);
    expect(musicKeyboardReady, isFalse);
    expect(photosKeyboardReady, isTrue);
    await tester.tap(find.text('inc:photos'));
    await tester.pump();
    expect(find.text('photos:count=1:section=default'), findsOneWidget);

    // 4. 切回 /portal 再切回 /music 与 /photos：零冷重建，页内计数状态完整保留。
    await pumpAt('/portal');
    expect(photosKeyboardReady, isFalse);
    await pumpAt('/music');
    expect(musicMounts, 1);
    expect(musicKeyboardReady, isTrue);
    expect(find.text('music:count=1:section=default'), findsOneWidget);

    // 5. 带 ?section=favorites 深链切入已保活的 /photos：不重建但切换目标分区。
    await pumpAt('/photos?section=favorites');
    expect(photosMounts, 1);
    expect(find.text('photos:count=1:section=favorites'), findsOneWidget);

    // 6. 普通回到 /photos（无 ?section=）：保留上次分区与状态。
    await pumpAt('/portal');
    await pumpAt('/photos');
    expect(photosMounts, 1);
    expect(find.text('photos:count=1:section=favorites'), findsOneWidget);

    // 7. 切换账号（sessionEpoch 递增）：彻底销毁旧保活实例并按新会话重建。
    await pumpAt('/photos', sessionEpoch: 2);
    expect(photosMounts, 2);
    expect(find.text('photos:count=0:section=default'), findsOneWidget);
  });

  testWidgets('无保活宿主作用域时 DesktopWorkspaceKeepAliveAnchor 回退渲染 fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DesktopWorkspaceKeepAliveAnchor(
          routePath: '/music',
          fallback: Text('fallback-music'),
        ),
      ),
    );
    expect(find.text('fallback-music'), findsOneWidget);
  });
}
