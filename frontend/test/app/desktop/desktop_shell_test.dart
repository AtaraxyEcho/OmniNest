import 'dart:ui' show ImageByteFormat, PointerDeviceKind, Tristate;

import 'package:flutter/rendering.dart'
    show RenderRepaintBoundary, ShaderMaskLayer;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/appearance_controller.dart';
import 'package:omninest/app/desktop/desktop_panels.dart';
import 'package:omninest/app/desktop/desktop_shell.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_player_bar.dart';
import 'package:omninest/app/desktop/desktop_sidebar.dart';
import 'package:omninest/app/desktop/desktop_title_bar.dart';
import 'package:omninest/app/desktop_smooth_scroll.dart';
import 'package:omninest/app/route/app_route_surface.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/desktop/widgets/desktop_error_boundary.dart';
import 'package:omninest/app/desktop/widgets/desktop_fields.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop_test_harness.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 记录全局播放键是否真的打到播放器上。
class _CountingActions implements MusicPortalActions {
  int toggles = 0;
  int syncCalls = 0;

  @override
  Future<void> togglePlayback() async {
    toggles++;
  }

  @override
  Future<void> refresh() async {}
  @override
  Future<void> previousTrack() async {}
  @override
  Future<void> nextTrack() async {}
  @override
  Future<void> playRecentTrack(String trackId) async {}
  @override
  Future<void> playTrackById(String trackId) async {}
  @override
  Future<void> playQueueAt(int index) async {}
  @override
  Future<void> playAlbum(MusicAlbum album) async {}
  @override
  Future<void> syncPlayback() async {
    syncCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  GoRouter buildRouter() => GoRouter(
    initialLocation: '/portal',
    routes: [
      for (final path in const [
        '/portal',
        '/video',
        '/photos',
        '/music',
        '/reader',
        '/files',
        '/admin',
        '/profile',
        '/notifications',
        '/music/now-playing',
        '/photos/p-1',
        '/reader/items/book-1',
        '/video/v-1',
        '/video/series/s-1',
        '/video/v-1/play',
      ])
        GoRoute(
          path: path,
          builder:
              (context, state) =>
                  Center(child: Text('route:${state.uri.path}')),
        ),
    ],
  );

  Future<ProviderContainer> pumpShell(
    WidgetTester tester, {
    Size viewport = kDesktopViewport,
    GoRouter? customRouter,
    MusicPortalActions? musicActions,
    List<Override> extraOverrides = const [],
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = customRouter ?? buildRouter();
    if (customRouter == null) {
      addTearDown(router.dispose);
    }
    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(musicActions: musicActions),
          ...extraOverrides,
        ],
        child: Builder(
          builder: (context) {
            return MaterialApp.router(
              debugShowCheckedModeBanner: false,
              routerConfig: router,
              localizationsDelegates: kOmniNestLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('en'),
              builder: (context, child) {
                container = ProviderScope.containerOf(context);
                return MediaQuery(
                  data: MediaQueryData(size: viewport, devicePixelRatio: 1),
                  child: DesktopShellHost(
                    router: router,
                    child: child ?? const SizedBox.shrink(),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
    return container;
  }

  double sidebarWidth(WidgetTester tester) =>
      tester.getSize(find.byType(DesktopSidebar)).width;

  testWidgets('工作区常驻标题栏 / 侧栏 / 播放条，内容区只放当前路由', (tester) async {
    await pumpShell(tester);

    expect(find.text('OmniNest'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Movies'), findsOneWidget);
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('Music'), findsWidgets);
    expect(find.text('Reader'), findsOneWidget);
    expect(find.text('Files'), findsOneWidget);
    expect(find.text('route:/portal'), findsOneWidget);
    // 播放条读的是真实曲目，不是占位；侧栏 PINNED 演示条目与曲目同名，
    // 所以曲目断言限定在播放条子树内。
    expect(
      find.descendant(
        of: find.byType(DesktopPlayerBar),
        matching: find.text('Evening Drift'),
      ),
      findsOneWidget,
    );
    expect(find.text('Aoi Trio'), findsOneWidget);
  });

  testWidgets('矮窗口与大字体下侧栏内容可滚动且不溢出', (tester) async {
    const viewport = Size(737, 647);
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: wrapDesktop(
          MediaQuery(
            data: MediaQueryData(
              size: viewport,
              devicePixelRatio: 1.5,
              textScaler: TextScaler.linear(2),
            ),
            child: const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 232,
                height: 647,
                child: DesktopSidebar(path: '/portal'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final scrollable = find.descendant(
      of: find.byType(DesktopSidebar),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(scrollable, const Offset(0, -600));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.getBottomLeft(find.text('Settings')).dy, lessThan(647));
  });

  testWidgets('账户菜单按样例提供背景库入口，不显示额外 Appearance 项', (tester) async {
    await pumpShell(tester);

    await tester.tap(
      find.byKey(const ValueKey<String>('desktop-account-button')),
    );
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Backdrop library'), findsOneWidget);
    expect(find.text('Appearance'), findsNothing);
  });

  testWidgets('宽屏标题栏搜索胶囊按样例三栏网格保持窗口居中', (tester) async {
    await pumpShell(tester);

    final search = find.byKey(
      const ValueKey<String>('desktop-titlebar-search'),
    );
    final rect = tester.getRect(search);
    expect(rect.width, 420);
    // `quiet.css:18` `.titlebar` 左内距 26px，搜索胶囊上限 420px。
    expect(rect.center.dx, closeTo((26 + kDesktopViewport.width) / 2, 1));
  });

  testWidgets('播放条只有一层玻璃：按 playerctl.css 锚定主舞台居中 900×84', (tester) async {
    await pumpShell(tester);

    final player = find.byType(DesktopPlayerBar);
    final glass = find.byKey(const ValueKey('desktop-player-bar-glass'));
    final panel = find.byKey(const ValueKey('desktop-player-bar-panel'));
    expect(
      find.descendant(of: player, matching: find.byType(DesktopGlassSurface)),
      findsOneWidget,
      reason: 'playerbar 自己就是一层玻璃，不能再垫第二层',
    );
    expect(glass, findsOneWidget);
    expect(panel, findsOneWidget);
    expect(tester.getSize(glass), const Size(900, 84));
    expect(tester.getRect(panel), tester.getRect(glass));
    // 1600 宽窗口减 204 侧栏 = 1396 主舞台，900 宽播放岛在主舞台水平居中：204 + (1396 - 900)/2 = 452。
    expect(tester.getRect(glass).left, closeTo(452, 0.5));
    expect(tester.getRect(glass).bottom, closeTo(984, 0.5));
  });

  testWidgets('窄屏播放条在主舞台内留出对称边距并自适应缩窄', (tester) async {
    await pumpShell(tester, viewport: const Size(1100, 800));

    final glass = find.byKey(const ValueKey('desktop-player-bar-glass'));
    final rect = tester.getRect(glass);
    // 1100 <= 1180 侧栏为 184，主舞台 916，3.5% 边距 = 38.5，可用宽 = 839。
    expect(rect.width, closeTo(839, 1));
    expect(rect.height, 84);
    expect(rect.left, closeTo(184 + 38.5, 1));
    expect(rect.right, closeTo(1100 - 38.5, 1));
  });

  testWidgets('播放条保留样例的完整控件组，点击音量键弹出垂直音量胶囊，队列键可收起坞', (tester) async {
    final container = await pumpShell(tester);
    final player = find.byType(DesktopPlayerBar);

    for (final key in const <String>[
      'desktop-player-favorite',
      'desktop-player-mode',
      'desktop-player-previous',
      'desktop-player-play',
      'desktop-player-next',
      'desktop-player-queue',
      'desktop-player-volume',
      'desktop-player-expand',
    ]) {
      expect(
        find.descendant(of: player, matching: find.byKey(ValueKey(key))),
        findsOneWidget,
        reason: key,
      );
    }
    expect(
      find.descendant(of: player, matching: find.byTooltip('Open Now Playing')),
      findsOneWidget,
      reason: '样例 .pb-track 的 title 挂在整个按钮上',
    );

    // 点击音量按钮打开向上垂直胶囊浮层，内含静音钮。
    await tester.tap(find.byKey(const ValueKey('desktop-player-volume')));
    await tester.pump();
    await tester.pump(
      DesktopMotion.volumePop + const Duration(milliseconds: 50),
    );
    expect(
      find.byKey(const ValueKey('desktop-player-volume-popover')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('desktop-player-mute')), findsOneWidget);

    // 打开队列坞会自动收起音量浮层，再点一次队列键可收起坞。
    final queue = find.byKey(const ValueKey('desktop-player-queue'));
    expect(container.read(desktopShellProvider).dockOpen, isFalse);
    await tester.tap(queue);
    await tester.pump();
    await tester.pump(DesktopMotion.fast + const Duration(milliseconds: 50));
    expect(container.read(desktopShellProvider).dockOpen, isTrue);
    expect(container.read(desktopShellProvider).dockTab, DesktopDockTab.queue);
    expect(
      find.byKey(const ValueKey('desktop-player-volume-popover')),
      findsNothing,
    );
    await tester.tap(queue);
    await tester.pump();
    expect(container.read(desktopShellProvider).dockOpen, isFalse);
  });

  testWidgets('壳层为路由内容提供 Material 祖先：TextField 不再报 No Material', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder:
              (context, state) => Padding(
                padding: const EdgeInsets.all(24),
                child: DesktopTextField(
                  controller: controller,
                  hint: 'Search all files',
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await pumpShell(tester, customRouter: router);

    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsOneWidget);
    // 最近的 Material 祖先必须存在，否则 TextField 的断言会再次触发。
    expect(
      find.ancestor(
        of: find.byType(TextField),
        matching: find.byType(Material),
      ),
      findsWidgets,
    );
  });

  testWidgets('侧栏条目是键盘可达的按钮：Enter 打开对应页面', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpShell(tester);

    // 样例侧栏条目是 `<button class="nav-item">`：Tab 能停、Enter/Space 能激活。
    // 命令面板按样例不再收录管理台/外观，键盘路径因此只能靠这里。
    final admin = find.text('Admin');
    expect(admin, findsOneWidget);
    expect(
      find.ancestor(of: admin, matching: find.byType(FocusableActionDetector)),
      findsWidgets,
    );
    // v10 把整行语义收敛到外层 Semantics(label:, button:, excludeSemantics:
    // true)，文字节点本身不再带 button 语义，改查最近的按钮语义行。
    final navRow =
        find
            .ancestor(
              of: admin,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics && widget.properties.button == true,
              ),
            )
            .first;
    // 直接校验行内 Semantics 的声明：`excludeSemantics` 会把文字节点并进这一层，
    // 再查 getSemantics 拿到的是合并后的普通节点，读不到按钮标记。
    final navSemantics = tester.widget<Semantics>(navRow);
    expect(navSemantics.properties.button, isTrue);
    // 外显 label 与行内文字合并后只能是一份，不能重复播报。
    expect(navSemantics.properties.label, 'Admin');

    Focus.of(tester.element(admin)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('route:/admin'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('Ctrl+B 折叠侧栏，再按一次展开', (tester) async {
    final container = await pumpShell(tester);
    expect(sidebarWidth(tester), DesktopMetrics.sidebarWidth);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);
    expect(sidebarWidth(tester), DesktopMetrics.sidebarSlimWidth);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(sidebarWidth(tester), DesktopMetrics.sidebarWidth);
  });

  testWidgets('2K 高分屏与 1.25x DPI 缩放下折叠侧栏无 RenderFlex 溢出', (tester) async {
    final container = await pumpShell(tester);
    tester.view.physicalSize = const Size(2560, 1440);
    tester.view.devicePixelRatio = 1.25;
    await tester.pump();

    container.read(desktopShellProvider.notifier).toggleSidebar();
    // 覆盖动画中段与稳定态，避免亚像素过渡帧出现 0.6px 级溢出。
    for (final step in const [40, 80, 120, 180, 320]) {
      await tester.pump(Duration(milliseconds: step));
      expect(tester.takeException(), isNull);
    }
    expect(sidebarWidth(tester), DesktopMetrics.sidebarSlimWidth);
  });

  testWidgets('Ctrl+. 打开详情坞，Esc 逐层收束', (tester) async {
    final container = await pumpShell(tester);
    expect(container.read(desktopShellProvider).dockOpen, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.period);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 320));
    expect(container.read(desktopShellProvider).dockOpen, isTrue);
    // 严格按原型收敛为 Queue-only 队列坞，打开后展示 Queue 标题与空态或队列项。
    expect(find.text('Queue'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 320));
    expect(container.read(desktopShellProvider).dockOpen, isFalse);
  });

  testWidgets('Alt+2 切到影视空间，壳层不重建', (tester) async {
    await pumpShell(tester);
    final shellElement = tester.element(find.byType(DesktopShellHost));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('route:/video'), findsOneWidget);
    expect(tester.element(find.byType(DesktopShellHost)), same(shellElement));
    expect(find.text('OmniNest'), findsOneWidget);
  });

  testWidgets('通知面板列出真实通知并可全部已读', (tester) async {
    final container = await pumpShell(tester);
    container
        .read(desktopShellProvider.notifier)
        .setPanel(DesktopPanel.notifications);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Import finished'), findsOneWidget);
    expect(find.text('Transcode ready'), findsOneWidget);
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
  });

  testWidgets('点通知行只标已读，不关面板也不跳转', (tester) async {
    final container = await pumpShell(tester);
    container
        .read(desktopShellProvider.notifier)
        .setPanel(DesktopPanel.notifications);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('Import finished'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 样例 `Shell.tsx:129`：行点击只 markNotifRead，面板保持打开，
    // 跳转属于行内那条独立动作链接。
    expect(find.text('1 unread'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
    expect(find.text('Transcode ready'), findsOneWidget);
  });

  testWidgets('Clear all 是全部标已读，不删记录', (tester) async {
    final container = await pumpShell(tester);
    container
        .read(desktopShellProvider.notifier)
        .setPanel(DesktopPanel.notifications);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('Clear all'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('0 unread'), findsOneWidget);
    // 伪清空：行还在，只是没有未读了。
    expect(find.text('Import finished'), findsOneWidget);
  });

  testWidgets('通知面板采用无底槽发丝底线 Tab 栏并支持全部/未读切换', (tester) async {
    final container = await pumpShell(tester);
    container
        .read(desktopShellProvider.notifier)
        .setPanel(DesktopPanel.notifications);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 不再使用被拉满整行宽度的胶囊 DesktopSeg 轨道。
    expect(
      find.descendant(
        of: find.byType(NotificationsPanel),
        matching: find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString().startsWith('DesktopSeg'),
        ),
      ),
      findsNothing,
    );
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Unread'), findsOneWidget);

    // 切到「Unread」并标一条已读，剩余 1 条未读；全部标已读后落到空态。
    await tester.tap(find.text('Unread'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(find.text('Import finished'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Import finished'), findsNothing);
    expect(find.text('Transcode ready'), findsOneWidget);

    await tester.tap(find.text('Mark all read'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Transcode ready'), findsNothing);
  });

  testWidgets('命令面板跨模块聚合内容并支持范围筛选', (tester) async {
    final container = await pumpShell(tester);
    container.read(desktopShellProvider.notifier).setCommandPalette(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 结果列表是懒加载的，视口外的分组头不会被构建。
    expect(find.text('GO TO'), findsOneWidget);
    expect(find.text('Home'), findsWidgets);

    await tester.enterText(find.byType(TextField).first, 'Aperture');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Aperture'), findsWidgets);
  });

  testWidgets('沉浸路由里全局键仍然生效：Alt+2 能切回来', (tester) async {
    await pumpShell(tester);
    final router = GoRouter.of(tester.element(find.text('route:/portal')));
    router.go('/video/v-1/play');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('route:/video/v-1/play'), findsOneWidget);

    // 样例只有一处 window keydown，导航键在任何页面都要能用。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('route:/video'), findsOneWidget);

    // Ctrl+B 同样不受沉浸页限制。
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DesktopShellHost)),
    );
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);
  });

  testWidgets('桌面壳把音乐中心状态同步到播放会话', (tester) async {
    final actions = _CountingActions();
    final container = await pumpShell(tester, musicActions: actions);
    await container.read(musicCenterControllerProvider.future);
    await tester.pump();
    final before = actions.syncCalls;

    await container
        .read(musicCenterControllerProvider.notifier)
        .setPlaying(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));

    // 桌面没有移动 MiniPlayerSlot 的常驻监听；壳层必须补上这一段，
    // 否则播放条只翻图标，音频引擎不会收到 play/pause。
    expect(actions.syncCalls, greaterThan(before));
  });

  testWidgets('Space 在常规页切播放，在沉浸页让位给页面', (tester) async {
    final actions = _CountingActions();
    await pumpShell(tester, musicActions: actions);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(actions.toggles, 1);

    final router = GoRouter.of(tester.element(find.text('route:/portal')));
    router.go('/video/v-1/play');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    // 播放页自己吃 Space（暂停/继续），全局通道不再抢。
    expect(actions.toggles, 1);
  });

  testWidgets('命令面板 scope 行是互斥 tab，选中态交给语义', (tester) async {
    final handle = tester.ensureSemantics();
    final container = await pumpShell(tester);
    container.read(desktopShellProvider.notifier).setCommandPalette(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final all = tester.getSemantics(find.text('All')).getSemanticsData();
    expect(all.flagsCollection.isSelected, Tristate.isTrue);
    expect(all.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    handle.dispose();
  });

  testWidgets('右键菜单按实测尺寸钳进视口，滚动与失焦都会收起', (tester) async {
    final container = await pumpShell(tester);
    final viewport = tester.view.physicalSize / tester.view.devicePixelRatio;

    void openAt(Offset position) {
      container.read(desktopShellProvider.notifier).openMenu(position, const [
        DesktopMenuItem(label: 'Open'),
        DesktopMenuItem(label: 'Rename'),
        DesktopMenuItem.separator(),
        DesktopMenuItem(label: 'Download'),
        DesktopMenuItem(label: 'Share'),
        DesktopMenuItem(label: 'Delete', danger: true),
      ]);
    }

    // 靠右下角弹出：按 34px/行估算会低估分隔线与内边距，实测尺寸才不会越界。
    openAt(Offset(viewport.width - 12, viewport.height - 12));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final menu = tester.getRect(find.text('Delete'));
    expect(menu.right, lessThanOrEqualTo(viewport.width));
    expect(menu.bottom, lessThanOrEqualTo(viewport.height));

    // 样例 `Shell.tsx:299`：滚动（capture）收起菜单。
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(const Offset(400, 300)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 24)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Delete'), findsNothing);

    // 窗口失焦同样收起。
    openAt(const Offset(300, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('Delete'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('普通路由切换不再强制播顶部进度条', (tester) async {
    await pumpShell(tester);
    final router = GoRouter.of(tester.element(find.text('route:/portal')));

    router.go('/video');
    // 壳层把 location 变化放到帧后记录，这里两帧才走完一次 path 更新。
    await tester.pump();
    await tester.pump();
    // 样例只在真实异步懒加载挂起时显示 `.route-load`，普通切页不再假加载。
    expect(find.byType(DesktopRouteProgressBar), findsNothing);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byType(DesktopRouteProgressBar), findsNothing);
    expect(find.text('route:/video'), findsOneWidget);
  });

  testWidgets('沉浸路由全屏覆盖：隐藏标题栏、侧栏、播放条和窗口控件', (tester) async {
    await pumpShell(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(DesktopShellHost)),
    );
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);

    final router = GoRouter.of(tester.element(find.text('route:/portal')));
    for (final path in const [
      '/video/v-1/play',
      '/photos/p-1',
      '/music/now-playing',
    ]) {
      router.go(path);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));

      expect(find.text('route:$path'), findsOneWidget, reason: path);
      expect(find.byType(DesktopTitleBar), findsNothing, reason: path);
      expect(find.byType(DesktopSidebar), findsNothing, reason: path);
      expect(find.byType(DesktopPlayerBar), findsNothing, reason: path);
      expect(find.text('OmniNest'), findsNothing, reason: path);
    }
  });

  testWidgets('影视与剧集详情保留壳层：标题栏、侧栏与播放条都在', (tester) async {
    await pumpShell(tester);
    final router = GoRouter.of(tester.element(find.text('route:/portal')));

    for (final path in const [
      '/video/v-1',
      '/video/series/s-1',
      '/reader/items/book-1',
    ]) {
      router.go(path);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.text('route:$path'), findsOneWidget, reason: path);
      expect(find.byType(DesktopTitleBar), findsOneWidget, reason: path);
      expect(find.byType(DesktopSidebar), findsOneWidget, reason: path);
      expect(find.byType(DesktopPlayerBar), findsOneWidget, reason: path);
    }
  });

  test('路由 → 壳层姿态的判定覆盖公开页、沉浸页与常规页', () {
    expect(desktopShellModeForPath('/portal'), DesktopShellMode.chrome);
    expect(desktopShellModeForPath('/files'), DesktopShellMode.chrome);
    expect(desktopShellModeForPath('/admin/users'), DesktopShellMode.chrome);
    expect(desktopShellModeForPath('/login'), DesktopShellMode.standalone);
    expect(desktopShellModeForPath('/setup'), DesktopShellMode.standalone);
    expect(
      desktopShellModeForPath('/shared/photos/abc'),
      DesktopShellMode.standalone,
    );
    expect(desktopShellModeForPath('/s/token'), DesktopShellMode.standalone);
    expect(
      desktopShellModeForPath('/music/now-playing'),
      DesktopShellMode.immersive,
    );
    expect(
      desktopShellModeForPath('/reader/items/book-1'),
      DesktopShellMode.chrome,
    );
    expect(
      desktopShellModeForPath('/reader/items/book-1/chapters/chapter-1'),
      DesktopShellMode.immersive,
    );
    expect(desktopShellModeForPath('/video/v-1'), DesktopShellMode.chrome);
    expect(
      desktopShellModeForPath('/video/series/s-1'),
      DesktopShellMode.chrome,
    );
    expect(
      desktopShellModeForPath('/video/v-1/play'),
      DesktopShellMode.immersive,
    );
    expect(
      desktopShellModeForPath('/reader/items/b-1/chapters/c-1'),
      DesktopShellMode.immersive,
    );
    expect(
      desktopShellModeForPath('/reader/comics/b-1/read'),
      DesktopShellMode.immersive,
    );
    expect(
      desktopShellModeForPath('/photos/p-1/edit'),
      DesktopShellMode.immersive,
    );
  });

  test('历史栈支持前进后退，且程序化导航不重复入栈', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final history = container.read(desktopHistoryProvider.notifier);

    history.record('/portal');
    history.record('/video');
    history.record('/photos');
    expect(container.read(desktopHistoryProvider).canGoForward, isFalse);

    expect(history.back(), '/video');
    // 模拟 go 触发的路由回调：不得把回退目标再追加一次。
    history.record('/video');
    expect(container.read(desktopHistoryProvider).entries, [
      '/portal',
      '/video',
      '/photos',
    ]);
    expect(history.forward(), '/photos');
    history.record('/photos');
    expect(history.back(), '/video');
    expect(history.back(), '/portal');
    expect(history.back(), isNull);
  });

  testWidgets('Quiet 双椭圆光池不溢出画布中央并避免深浅双圆环色带', (tester) async {
    final container = await pumpShell(
      tester,
      extraOverrides: [
        appBackdropControllerProvider.overrideWith(
          () => _StubShellBackdropController(const AppBackdropState()),
        ),
      ],
    );
    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    await tester.pump();
    await tester.pump(
      DesktopMotion.themeFade + const Duration(milliseconds: 80),
    );

    final ambientFinder = find.byKey(const ValueKey('quiet-ambient'));
    expect(ambientFinder, findsOneWidget);
    expect(
      find.descendant(of: ambientFinder, matching: find.byType(CustomPaint)),
      findsOneWidget,
    );

    Future<int> sampleAlpha(int x, int y) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        ambientFinder,
      );
      final image = await boundary.toImage(pixelRatio: 1.0);
      try {
        final bytes =
            (await image.toByteData(format: ImageByteFormat.rawRgba))!;
        return bytes.getUint8(((y * image.width) + x) * 4 + 3);
      } finally {
        image.dispose();
      }
    }

    final darkCenterA = await tester.runAsync(() => sampleAlpha(600, 400));
    final darkTopRightA = await tester.runAsync(() => sampleAlpha(1550, 20));
    final darkBottomLeftA = await tester.runAsync(() => sampleAlpha(20, 980));
    expect(darkCenterA, 0);
    expect(darkTopRightA, inInclusiveRange(1, 64));
    expect(darkBottomLeftA, inInclusiveRange(1, 64));

    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.light);
    await tester.pump();
    await tester.pump(
      DesktopMotion.themeFade + const Duration(milliseconds: 80),
    );

    final lightCenterA = await tester.runAsync(() => sampleAlpha(600, 400));
    expect(lightCenterA, 0);
  });

  BoxDecoration findShellChromeBox(
    WidgetTester tester,
    Type hostType, {
    required bool isTitleBar,
  }) {
    return tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(hostType),
            matching: find.byType(Container),
          ),
        )
        .map((widget) => widget.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((decoration) {
          final border = decoration.border;
          if (border is! Border) {
            return false;
          }
          return isTitleBar
              ? border.bottom.width == 1 && border.top == BorderSide.none
              : border.right.width == 1 && border.left == BorderSide.none;
        });
  }

  testWidgets('开启壁纸时深浅 Glass 模式均保持标题栏与侧栏磨砂透底', (tester) async {
    final asset = AppBackdropAsset(
      id: 'bundled-mountain',
      path: bundledDefaultWallpaperAssetPath,
      title: 'Mountain Fog',
      mediaType: AppBackdropMediaType.image,
      sourceType: AppBackdropSourceType.bundled,
      fileSize: 0,
      modifiedAt: DateTime(2026),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final activeState = AppBackdropState(
      backdrops: <AppBackdropAsset>[asset],
      settings: AppBackdropSettings(
        enabled: true,
        selectedBackdropId: asset.id,
      ),
    );
    final container = await pumpShell(
      tester,
      extraOverrides: [
        appBackdropControllerProvider.overrideWith(
          () => _StubShellBackdropController(activeState),
        ),
      ],
    );

    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    await tester.pump();
    await tester.pump(
      DesktopMotion.themeFade + const Duration(milliseconds: 80),
    );

    expect(
      find.descendant(
        of: find.byType(DesktopTitleBar),
        matching: find.byType(DesktopGlassSurface),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DesktopSidebar),
        matching: find.byType(DesktopGlassSurface),
      ),
      findsOneWidget,
    );
    // 深色壁纸态：标题栏与侧栏使用 legible.css 超清半透水晶渐变（非不透明实色）。
    final darkTitleGrad =
        findShellChromeBox(tester, DesktopTitleBar, isTitleBar: true).gradient
            as LinearGradient?;
    final darkSidebarGrad =
        findShellChromeBox(tester, DesktopSidebar, isTitleBar: false).gradient
            as LinearGradient?;
    expect(darkTitleGrad, isNotNull);
    expect(darkSidebarGrad, isNotNull);
    expect(darkTitleGrad!.colors.first.a, lessThan(0.5));
    expect(darkSidebarGrad!.colors.first.a, lessThan(0.5));

    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.light);
    await tester.pump();
    await tester.pump(
      DesktopMotion.themeFade + const Duration(milliseconds: 80),
    );

    expect(
      find.descendant(
        of: find.byType(DesktopTitleBar),
        matching: find.byType(DesktopGlassSurface),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(DesktopSidebar),
        matching: find.byType(DesktopGlassSurface),
      ),
      findsOneWidget,
    );
    // 浅色壁纸态：切换为浅色超清水晶渐变（高透亮白渐变色阶）。
    final lightTitleGrad =
        findShellChromeBox(tester, DesktopTitleBar, isTitleBar: true).gradient
            as LinearGradient?;
    final lightSidebarGrad =
        findShellChromeBox(tester, DesktopSidebar, isTitleBar: false).gradient
            as LinearGradient?;
    expect(lightTitleGrad, isNotNull);
    expect(lightSidebarGrad, isNotNull);
    expect(lightTitleGrad!.colors.first.r, greaterThan(0.9));
    expect(lightSidebarGrad!.colors.first.r, greaterThan(0.9));
  });

  testWidgets('深浅切换在 themeFade 结束帧侧栏与标题栏同步到位无滞后', (tester) async {
    final container = await pumpShell(tester);
    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.dark);
    await tester.pump();
    await tester.pump(
      DesktopMotion.themeFade + const Duration(milliseconds: 80),
    );

    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.light);
    await tester.pump();
    await tester.pump(DesktopMotion.themeFade);

    final lightSidebarBox = findShellChromeBox(
      tester,
      DesktopSidebar,
      isTitleBar: false,
    );
    final lightTitleBox = findShellChromeBox(
      tester,
      DesktopTitleBar,
      isTitleBar: true,
    );
    final lightSkin = DesktopSkin.resolve(
      isDark: false,
      accent: DesktopAccent.sage,
    );
    // 无壁纸走原生磨砂色，开启壁纸走浅色水晶渐变：二者都在结束帧同步切到浅色。
    if (lightSidebarBox.gradient is LinearGradient) {
      expect(
        (lightSidebarBox.gradient! as LinearGradient).colors.first.r,
        greaterThan(0.9),
      );
      expect(
        (lightTitleBox.gradient! as LinearGradient).colors.first.r,
        greaterThan(0.9),
      );
    } else {
      expect(
        lightSidebarBox.color,
        lightSkin.shellChromeSurfaceFor(solid: false),
      );
      expect(
        lightTitleBox.color,
        lightSkin.shellChromeSurfaceFor(solid: false),
      );
    }
  });

  testWidgets('浅色壁纸态收起侧栏全程零溢出且底部播放条挂载音质徽章', (tester) async {
    final asset = AppBackdropAsset(
      id: 'bundled-mountain',
      path: bundledDefaultWallpaperAssetPath,
      title: 'Mountain Fog',
      mediaType: AppBackdropMediaType.image,
      sourceType: AppBackdropSourceType.bundled,
      fileSize: 0,
      modifiedAt: DateTime(2026),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final activeState = AppBackdropState(
      backdrops: <AppBackdropAsset>[asset],
      settings: AppBackdropSettings(
        enabled: true,
        selectedBackdropId: asset.id,
      ),
    );
    final container = await pumpShell(
      tester,
      extraOverrides: [
        appBackdropControllerProvider.overrideWith(
          () => _StubShellBackdropController(activeState),
        ),
      ],
    );
    await container
        .read(appearanceControllerProvider.notifier)
        .setThemeMode(ThemeMode.light);
    await tester.pump();
    await tester.pump(
      DesktopMotion.themeFade + const Duration(milliseconds: 80),
    );

    expect(
      find.byKey(const ValueKey('desktop-music-quality-badge')),
      findsOneWidget,
      reason: '播放音质入口应常驻底部播放条，不再占用音乐页顶部 Tab 栏',
    );

    container.read(desktopShellProvider.notifier).toggleSidebar();
    for (final step in const <int>[80, 160, 260, 380, 520]) {
      await tester.pump(Duration(milliseconds: step));
      expect(tester.takeException(), isNull);
    }
    await tester.pump(DesktopMotion.sidebar);
    expect(tester.takeException(), isNull);
  });

  testWidgets('浅色模式下按壁纸明暗采样切换画布裸字极性且亮壁纸保持原深色字', (tester) async {
    late DesktopCanvasTextTone darkTone;
    late DesktopCanvasTextTone brightTone;

    Future<void> pumpTone(BackdropVisualTone backdropTone) async {
      await tester.pumpWidget(
        wrapDesktop(
          DesktopShellScope(
            hosted: true,
            backdropActive: true,
            backdropTone: backdropTone,
            child: Builder(
              builder: (context) {
                final resolved = DesktopCanvasTextTone.of(context);
                if (backdropTone.isOverallDark) {
                  darkTone = resolved;
                } else {
                  brightTone = resolved;
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          dark: false,
        ),
      );
      await tester.pump();
    }

    await pumpTone(BackdropVisualTone.darkDefault);
    await pumpTone(BackdropVisualTone.lightDefault);

    expect(darkTone.onDarkBackdrop, isTrue);
    expect(darkTone.text, DesktopPalette.quietWindowInk);
    expect(darkTone.accent, DesktopPalette.sageDark);

    expect(brightTone.onDarkBackdrop, isFalse);
    expect(brightTone.text, DesktopPalette.textLight);
    expect(brightTone.accent, DesktopPalette.sageLight);
  });

  testWidgets('桌面壳内路由过渡不铺实底白幕覆盖壁纸', (tester) async {
    await tester.pumpWidget(
      wrapDesktop(
        const DesktopShellScope(
          hosted: true,
          backdropActive: true,
          child: RouteEnvironmentSurface(
            environmentVisible: true,
            child: Text('route-body'),
          ),
        ),
        dark: false,
      ),
    );
    await tester.pump();

    expect(find.text('route-body'), findsOneWidget);
    // 桌面壳托管时直接透出活壁纸，不叠一层实色 ColoredBox 幕布。
    expect(
      find.descendant(
        of: find.byType(RouteEnvironmentSurface),
        matching: find.byType(ColoredBox),
      ),
      findsNothing,
    );
  });

  testWidgets('播放队列抽屉精简纯净，不再展示拖拽提示词与底部播放详情入口', (tester) async {
    await pumpShell(tester);
    await tester.tap(find.byKey(const ValueKey('desktop-player-queue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(DesktopPlayerBar)),
    );
    expect(find.text(l10n.desktopQueueHint), findsNothing);
    expect(find.text(l10n.desktopOpenNowPlaying), findsNothing);
    expect(find.text(l10n.desktopDockQueue), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DesktopTextField 窗口失焦时暂停光标闪烁，恢复聚焦后重新显示', (tester) async {
    final singleController = TextEditingController();
    final multiController = TextEditingController();
    addTearDown(singleController.dispose);
    addTearDown(multiController.dispose);

    await tester.pumpWidget(
      wrapDesktop(
        Scaffold(
          body: Column(
            children: [
              DesktopTextField(controller: singleController, hint: 'Single'),
              DesktopTextField(
                controller: multiController,
                hint: 'Multi',
                maxLines: 3,
              ),
            ],
          ),
        ),
        dark: true,
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    expect(tester.widget<TextField>(fields.at(0)).showCursor, isTrue);
    expect(tester.widget<TextField>(fields.at(1)).showCursor, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(0)).showCursor, isFalse);
    expect(tester.widget<TextField>(fields.at(1)).showCursor, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(0)).showCursor, isTrue);
    expect(tester.widget<TextField>(fields.at(1)).showCursor, isTrue);

    // 即使 Windows 冷启动阶段 AppLifecycleState 未变化，window_manager 失焦信号也必须立刻暂停光标。
    desktopWindowFocusedNotifier.value = false;
    addTearDown(() => desktopWindowFocusedNotifier.value = true);
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(0)).showCursor, isFalse);
    expect(tester.widget<TextField>(fields.at(1)).showCursor, isFalse);

    desktopWindowFocusedNotifier.value = true;
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(0)).showCursor, isTrue);
    expect(tester.widget<TextField>(fields.at(1)).showCursor, isTrue);
  });

  testWidgets('桌面弹层打开期间递增 desktopModalOpenCountNotifier 并在关闭后归零', (
    tester,
  ) async {
    expect(desktopModalOpenCountNotifier.value, 0);
    await pumpShell(tester);

    final shellContext = tester.element(find.byType(DesktopPlayerBar));
    final dialogFuture = showDesktopDialog<void>(
      shellContext,
      builder:
          (dialogContext) => Center(
            child: ElevatedButton(
              onPressed: () => closeDesktopModal(dialogContext),
              child: const Text('close-modal-test'),
            ),
          ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(desktopModalOpenCountNotifier.value, 1);
    expect(hasOpenDesktopModal, isTrue);

    await tester.tap(find.text('close-modal-test'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await dialogFuture;

    expect(desktopModalOpenCountNotifier.value, 0);
    expect(hasOpenDesktopModal, isFalse);
  });

  testWidgets('播放条在页面滚动期间维持连续磨砂且不卸载重建内部状态', (tester) async {
    final router = GoRouter(
      initialLocation: '/reader',
      routes: [
        GoRoute(
          path: '/reader',
          builder:
              (context, state) => DesktopSmoothWheelScope(
                child: ListView.builder(
                  itemCount: 40,
                  itemBuilder:
                      (context, index) => SizedBox(
                        height: 80,
                        child: Center(child: Text('scroll-row-$index')),
                      ),
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await pumpShell(tester, customRouter: router);

    final playerFinder = find.byType(DesktopPlayerBar);
    final glassFinder = find.byKey(const ValueKey('desktop-player-bar-glass'));
    final glass = tester.widget<DesktopGlassSurface>(glassFinder);
    expect(glass.pauseBlurDuringScroll, isFalse);

    final filterFinder = find.descendant(
      of: glassFinder,
      matching: find.byType(BackdropFilter),
    );
    expect(tester.widget<BackdropFilter>(filterFinder).enabled, isTrue);

    final panelFinder = find.byKey(const ValueKey('desktop-player-bar-panel'));
    final panelElementBefore = tester.element(panelFinder);

    // 模拟真实垂直拖拽滚动（触发 ScrollStart -> ScrollUpdate，令 wheelScrollingListenable 为 true）。
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('scroll-row-2')),
    );
    await gesture.moveBy(const Offset(0, -180));
    await tester.pump();

    expect(DesktopScrollMotion.isWheelScrolling, isTrue);
    expect(
      tester.widget<BackdropFilter>(filterFinder).enabled,
      isTrue,
      reason: '滚动期间底部播放条必须保持磨砂滤镜启用，禁止透穿清晰文字与封面',
    );
    expect(
      identical(panelElementBefore, tester.element(panelFinder)),
      isTrue,
      reason: '滚动期间不得销毁重建播放条内部 Element 子树',
    );
    expect(
      find.descendant(of: playerFinder, matching: glassFinder),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(DesktopScrollMotion.isWheelScrolling, isFalse);
    expect(tester.widget<BackdropFilter>(filterFinder).enabled, isTrue);
    expect(
      identical(panelElementBefore, tester.element(panelFinder)),
      isTrue,
      reason: '停滚落稳后不得销毁重建播放条内部 Element 子树',
    );
  });

  testWidgets('DesktopGlassSurface 启用 pauseBlurDuringScroll 切换模糊时不重建子状态', (
    tester,
  ) async {
    var initCount = 0;
    var disposeCount = 0;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DesktopSmoothWheelScope(
          child: Stack(
            children: [
              ListView.builder(
                itemCount: 30,
                itemBuilder:
                    (context, index) => SizedBox(
                      height: 80,
                      child: Text('glass-scroll-row-$index'),
                    ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: DesktopGlassSurface(
                  borderRadius: BorderRadius.circular(16),
                  grouped: false,
                  pauseBlurDuringScroll: true,
                  child: _LifecycleProbe(
                    onInit: () => initCount += 1,
                    onDispose: () => disposeCount += 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final filterFinder = find.byType(BackdropFilter);
    expect(initCount, 1);
    expect(disposeCount, 0);
    expect(tester.widget<BackdropFilter>(filterFinder).enabled, isTrue);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('glass-scroll-row-2')),
    );
    await gesture.moveBy(const Offset(0, -160));
    await tester.pump();

    expect(DesktopScrollMotion.isWheelScrolling, isTrue);
    expect(tester.widget<BackdropFilter>(filterFinder).enabled, isFalse);
    expect(initCount, 1, reason: '动态暂停模糊时严禁重建子树');
    expect(disposeCount, 0, reason: '动态暂停模糊时严禁卸载子树');

    await gesture.up();
    await tester.pumpAndSettle();

    expect(DesktopScrollMotion.isWheelScrolling, isFalse);
    expect(tester.widget<BackdropFilter>(filterFinder).enabled, isTrue);
    expect(initCount, 1);
    expect(disposeCount, 0);
  });

  testWidgets('壁纸态滚动后不在滚动内容外层套 ShaderMaskLayer，避免卡片磨砂透明化，仅挂载顶边羽化带', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'desktop.backdrop.scope': 'everywhere',
    });
    final asset = AppBackdropAsset(
      id: 'bundled-mountain',
      path: bundledDefaultWallpaperAssetPath,
      title: 'Mountain Fog',
      mediaType: AppBackdropMediaType.image,
      sourceType: AppBackdropSourceType.bundled,
      fileSize: 0,
      modifiedAt: DateTime(2026),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final activeState = AppBackdropState(
      backdrops: <AppBackdropAsset>[asset],
      settings: AppBackdropSettings(
        enabled: true,
        selectedBackdropId: asset.id,
      ),
    );

    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    final router = GoRouter(
      initialLocation: '/reader',
      routes: [
        GoRoute(
          path: '/reader',
          builder:
              (context, state) => DesktopScrollTopFade(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Column(
                    children: [
                      for (var i = 0; i < 12; i++)
                        DesktopCard(
                          key: ValueKey<String>('fade-test-card-$i'),
                          child: SizedBox(
                            height: 160,
                            child: Text('card-item-$i'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await pumpShell(
      tester,
      customRouter: router,
      extraOverrides: [
        appBackdropControllerProvider.overrideWith(
          () => _StubShellBackdropController(activeState),
        ),
      ],
    );

    final scrollViewFinder = find.byType(SingleChildScrollView);
    final scrollElementBefore = tester.element(scrollViewFinder);
    final cardFinder = find.byKey(const ValueKey<String>('fade-test-card-1'));

    // 静止零点时：不挂载顶边壁纸羽化带，卡片拥有 BackdropFilter。
    expect(
      find.byKey(const ValueKey<String>('desktop-top-fade-backdrop-veil')),
      findsNothing,
    );
    expect(
      find.descendant(of: cardFinder, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );

    // 滚动离开零点并停稳：顶边仅挂载同源壁纸羽化带，滚动视口祖先不含任何 ShaderMaskLayer。
    scrollController.jumpTo(120);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      identical(scrollElementBefore, tester.element(scrollViewFinder)),
      isTrue,
      reason: '滚动起停不得重建滚动容器子树',
    );
    expect(
      find.byKey(const ValueKey<String>('desktop-top-fade-backdrop-veil')),
      findsOneWidget,
      reason: '壁纸态滚动后应在顶部挂载同源壁纸羽化带',
    );
    expect(
      find.descendant(of: cardFinder, matching: find.byType(BackdropFilter)),
      findsOneWidget,
    );

    // 校验卡片 RenderObject 到根节点的祖先链上不存在 ShaderMaskLayer，确保 BackdropFilter 穿透采样真实壁纸。
    RenderObject? cursor = tester.renderObject(cardFinder).parent;
    var foundShaderMaskAncestor = false;
    while (cursor != null) {
      if (cursor.debugLayer is ShaderMaskLayer) {
        foundShaderMaskAncestor = true;
        break;
      }
      cursor = cursor.parent;
    }
    expect(
      foundShaderMaskAncestor,
      isFalse,
      reason: '滚动内容外层绝不能挂 ShaderMaskLayer，否则内部所有卡片磨砂采样透明缓冲而透明化',
    );

    // 回滚到零点：顶边羽化带自动卸载且不重建滚动容器。
    scrollController.jumpTo(0);
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('desktop-top-fade-backdrop-veil')),
      findsNothing,
    );
    expect(
      identical(scrollElementBefore, tester.element(scrollViewFinder)),
      isTrue,
    );
  });
}

class _LifecycleProbe extends StatefulWidget {
  const _LifecycleProbe({required this.onInit, required this.onDispose});

  final VoidCallback onInit;
  final VoidCallback onDispose;

  @override
  State<_LifecycleProbe> createState() => _LifecycleProbeState();
}

class _LifecycleProbeState extends State<_LifecycleProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 120, height: 48);
}

class _StubShellBackdropController extends AppBackdropController {
  _StubShellBackdropController(this._state);

  final AppBackdropState _state;

  @override
  Future<AppBackdropState> build() async => _state;

  @override
  Future<void> ensureFreshServerUrls({bool force = false}) async {}
}
