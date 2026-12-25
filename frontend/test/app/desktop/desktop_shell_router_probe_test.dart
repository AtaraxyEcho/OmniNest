import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/desktop_player_bar.dart';
import 'package:omninest/app/desktop/desktop_shell.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_sidebar.dart';
import 'package:omninest/app/desktop/desktop_title_bar.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop_test_harness.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 还原真实 `appRouterProvider` 的 StatefulShellRoute + 顶层 push 结构。
///
/// 简单路由测试里 `currentConfiguration.uri.path` 会正常变成详情路径；
/// 真实结构下它仍停在 branch，只有 `matches.last` 是压入的详情。
GoRouter _router() => GoRouter(
  initialLocation: '/portal',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => navigationShell,
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/portal',
              builder: (context, state) => const SizedBox.shrink(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/photos/:photoId',
      builder: (context, state) => const SizedBox.shrink(),
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('push 详情时 active route 取栈顶而不是 branch', (tester) async {
    final router = _router();
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/portal');

    router.push<void>('/photos/p-1');
    await tester.pump();
    await tester.pump();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/portal');
    expect(desktopActiveRoutePath(router), '/photos/p-1');
    expect(
      desktopShellModeForPath(desktopActiveRoutePath(router)),
      DesktopShellMode.immersive,
    );
  });

  test('Library 内的单张照片详情切换桌面壳层到沉浸状态', () {
    expect(
      desktopShellModeForPath('/library/photo/p-1'),
      DesktopShellMode.immersive,
    );
  });

  testWidgets('真实 shell 路由下 push 照片详情后隐藏全部工作区 chrome', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = _router();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => DesktopShellHost(
                router: router,
                child: child ?? const SizedBox.shrink(),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byType(DesktopTitleBar), findsOneWidget);
    expect(find.byType(DesktopSidebar), findsOneWidget);
    expect(find.byType(DesktopPlayerBar), findsOneWidget);

    router.push<void>('/photos/p-1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(DesktopTitleBar), findsNothing);
    expect(find.byType(DesktopSidebar), findsNothing);
    expect(find.byType(DesktopPlayerBar), findsNothing);
  });

  testWidgets('窄桌面视口下 ShellRoute 内 push 影视/剧集/书籍详情时左侧导航栏自动收缩，退出后恢复', (
    tester,
  ) async {
    // 对齐原型 DesktopApp.tsx:56-96：视口宽 < 1240px（且 > 1180px 保持 204px 常规侧栏）时进入详情页自动折叠，退出后恢复。
    tester.view.physicalSize = const Size(1220, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/video',
      routes: [
        ShellRoute(
          builder: (context, state, child) => child,
          routes: [
            GoRoute(
              path: '/video',
              builder: (context, state) => const SizedBox.shrink(),
            ),
            GoRoute(
              path: '/video/:videoId',
              builder: (context, state) => const SizedBox.shrink(),
            ),
            GoRoute(
              path: '/video/series/:seriesId',
              builder: (context, state) => const SizedBox.shrink(),
            ),
            GoRoute(
              path: '/reader/items/:itemId',
              builder: (context, state) => const SizedBox.shrink(),
            ),
          ],
        ),
        GoRoute(
          path: '/video/:videoId/play',
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(overrides: desktopSeedOverrides());
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => DesktopShellHost(
                router: router,
                child: child ?? const SizedBox.shrink(),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);

    router.push<void>('/video/m-1');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(desktopActiveRoutePath(router), '/video/m-1');
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);

    router.pop();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(desktopActiveRoutePath(router), '/video');
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);

    router.push<void>('/video/series/s-1');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(desktopActiveRoutePath(router), '/video/series/s-1');
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);

    router.pop();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);

    router.push<void>('/reader/items/b-1');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(desktopActiveRoutePath(router), '/reader/items/b-1');
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);

    router.pop();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);

    // 详情页进入全屏视频播放再退回详情页时，不提前展开；最终退出详情页才恢复展开。
    router.push<void>('/video/series/s-1');
    await tester.pump();
    await tester.pump();
    // 500ms 缓出过渡中段（150ms）应处于平滑过渡区间，而不是瞬间收死。
    await tester.pump(const Duration(milliseconds: 150));
    final midWidth =
        tester.renderObject<RenderBox>(find.byType(DesktopSidebar)).size.width;
    expect(midWidth, greaterThan(72));
    expect(midWidth, lessThan(190));
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);
    // 收缩态侧栏宽 68px（扣 28px 边距与 1px 边框后内宽 39px，选中高亮胶囊不被裁边）。
    final sidebarBox = tester.renderObject<RenderBox>(
      find.byType(DesktopSidebar),
    );
    expect(sidebarBox.size.width, closeTo(68, 0.5));
    final moviesNavFinder = find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == 'Movies',
    );
    final activeNavBox = tester.renderObject<RenderBox>(moviesNavFinder);
    expect(activeNavBox.size.width, closeTo(39, 1.0));

    router.push<void>('/video/ep-1/play');
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    router.pop();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(container.read(desktopShellProvider).sidebarExpanded, isFalse);

    router.pop();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 550));
    expect(container.read(desktopShellProvider).sidebarExpanded, isTrue);
    expect(
      tester.renderObject<RenderBox>(find.byType(DesktopSidebar)).size.width,
      closeTo(204, 0.5),
    );
    expect(
      tester.renderObject<RenderBox>(moviesNavFinder).size.width,
      closeTo(175, 1.0),
    );
  });
}
