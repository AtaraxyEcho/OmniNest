// 搜索结果跳转的栈语义守卫：移动覆盖页退出后 push 根级详情，
// 系统返回仍落回起点页，不能因 go 替换整条栈而直接退出应用。
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/search/scoped_search_registry.dart';
import 'package:omninest/core/search/scoped_search_source.dart';
import 'package:omninest/features/search/presentation/pages/mobile_search_page.dart';

class _FakeSource extends ScopedSearchSource {
  const _FakeSource(this.scope, this.route);

  @override
  final ScopedSearchId scope;

  final String route;

  @override
  Future<List<ScopedSearchResult>> search(
    Ref ref,
    String query, {
    int page = 0,
    CancelToken? cancelToken,
  }) async {
    return <ScopedSearchResult>[
      ScopedSearchResult(
        title: '样本',
        subtitle: '类型 $scope',
        detailRoute: route,
        scope: scope,
      ),
    ];
  }
}

Future<GoRouter> _pumpSearch(
  WidgetTester tester, {
  required _FakeSource source,
  required Map<String, String> markers,
}) async {
  ScopedSearchRegistry.clearForTest();
  ScopedSearchRegistry.register(source);
  addTearDown(ScopedSearchRegistry.clearForTest);

  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    initialLocation: '/portal',
    routes: <RouteBase>[
      GoRoute(
        path: '/portal',
        builder: (context, state) => const Scaffold(body: Text('起点页')),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const MobileSearchPage(),
      ),
      for (final entry in markers.entries)
        GoRoute(
          path: entry.key,
          builder: (context, state) => Scaffold(body: Text(entry.value)),
        ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        theme: OmniNestTheme.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
      ),
    ),
  );
  router.push('/search');
  await tester.pumpAndSettle();
  return router;
}

Future<void> _typeQuery(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'mirage');
  // 搜索防抖窗口为 300ms，留 100ms 余量。
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

void main() {
  for (final (scope, route, marker) in <(ScopedSearchId, String, String)>[
    (ScopedSearchId.photo, '/photos/x-1', 'land-photo'),
    (ScopedSearchId.video, '/video/x-1', 'land-video'),
    (ScopedSearchId.book, '/reader/items/x-1', 'land-book'),
    (ScopedSearchId.music, '/music', 'land-music'),
  ]) {
    testWidgets('$scope 根级详情保留起点弹层，系统返回不退出应用', (tester) async {
      final router = await _pumpSearch(
        tester,
        source: _FakeSource(scope, route),
        markers: <String, String>{route: marker},
      );

      await _typeQuery(tester);
      await tester.tap(find.text('样本'));
      await tester.pumpAndSettle();

      expect(find.text(marker), findsOneWidget);
      expect(router.canPop(), isTrue, reason: 'go 会换掉整条栈，返回时直接退出应用');

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text(marker), findsNothing);
      expect(find.text('起点页'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
