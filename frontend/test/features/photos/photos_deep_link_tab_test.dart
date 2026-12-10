// 深链分栏回归：`/photos?tab=` 必须落到对应分栏。
//
// 曾经页面在挂载首帧从全局 routeInformationProvider 读查询参数，而 push 之后
// 该值已被回写成上一条路由，`tab` 恒为空，于是「查看更多」永远落在「全部」。
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/pages/photos_page.dart';
import 'package:omninest/features/photos/presentation/widgets/frame_locations_view.dart';

class _FakePhotoCenter extends PhotoCenterController {
  _FakePhotoCenter(this.loadDelay);

  /// 首屏加载耗时：模拟「进入模块时控制器还没有数据」。
  final Duration loadDelay;

  @override
  Future<PhotoCenterState> build() async {
    if (loadDelay > Duration.zero) {
      await Future<void>.delayed(loadDelay);
    }
    return PhotoCenterState(
      dashboard: PhotoDashboard.empty(),
      photos: [
        PhotoItem(
          id: 'p1',
          fileNodeId: 'p1',
          title: 'West Lake dusk',
          format: 'IMAGE',
          fileSize: 2400000,
          metadataStatus: 'READY',
          favorite: false,
          createdAt: DateTime.now(),
        ),
      ],
      favorites: const [],
      albums: const [],
      tab: PhotoTab.all,
      photoTotalElements: 1,
    );
  }

  @override
  Future<void> refresh() async {}

  @override
  Future<void> loadTimeline({bool force = false}) async {}
}

const _caps = UserCapabilities(
  canBrowseContent: true,
  canContributeContent: true,
  canManageOwnActivity: true,
  canManagePreferences: true,
  canManageAccount: true,
  canUseBackdropLibrary: true,
  canUploadBackdrop: true,
  canViewOwnTasks: true,
  canAdminTasks: true,
  canManageMediaLibrary: true,
  canManagePhotos: true,
  canAdminUsers: true,
  canReadSystemConfig: true,
  canManageSystemConfig: true,
  canAccessAdminConsole: true,
  canSharedBrowse: true,
  canSharedUpload: true,
  canReadWeather: true,
  canReportLocation: true,
  canManageTwoFactor: true,
  canReadActivity: true,
);

/// 挂载与 app/router.dart 移动分支同口径的路由，并从媒体库 push 目标地址。
Future<ProviderContainer> _pushFromLibrary(
  WidgetTester tester,
  String location, {
  Duration loadDelay = Duration.zero,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [
      authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
      userCapabilitiesProvider.overrideWithValue(_caps),
      photoCenterControllerProvider.overrideWith(
        () => _FakePhotoCenter(loadDelay),
      ),
    ],
  );
  addTearDown(container.dispose);

  final router = GoRouter(
    initialLocation: '/library',
    routes: [
      GoRoute(
        path: '/library',
        builder:
            (context, state) =>
                const Scaffold(body: Center(child: Text('library-home'))),
      ),
      GoRoute(
        path: '/photos',
        builder:
            (context, state) => MobileShellScope(
              hosted: true,
              child: Scaffold(
                backgroundColor: const Color(0xFF0B1110),
                body: photosPageFromRoute(state),
              ),
            ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        routerConfig: router,
      ),
    ),
  );
  // 页内存在常驻动画，pumpAndSettle 不收敛：一律用固定时长推进。
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  await settle();
  // push 返回的 Future 要等路由弹出才完成，不能 await。
  // ignore: unawaited_futures
  router.push(location);
  await settle();
  return container;
}

FrameView? _frameViewOf(ProviderContainer container) =>
    container.read(photoCenterControllerProvider).asData?.value.frameView;

void main() {
  testWidgets('地点「查看更多」深链落到地点分栏', (tester) async {
    final container = await _pushFromLibrary(tester, '/photos?tab=locations');

    expect(_frameViewOf(container), FrameView.locations);
    expect(find.byType(FrameLocationsView), findsOneWidget);
  });

  testWidgets('控制器仍在加载时深链同样落到地点分栏', (tester) async {
    final container = await _pushFromLibrary(
      tester,
      '/photos?tab=locations',
      loadDelay: const Duration(milliseconds: 400),
    );

    expect(_frameViewOf(container), FrameView.locations);
    expect(find.byType(FrameLocationsView), findsOneWidget);
  });

  testWidgets('地点卡片深链把地点名交给地点页', (tester) async {
    await _pushFromLibrary(
      tester,
      '/photos?tab=locations&location=${Uri.encodeQueryComponent('杭州, 中国')}',
    );

    final view = tester.widget<FrameLocationsView>(
      find.byType(FrameLocationsView),
    );
    expect(view.initialLocationKey, '杭州, 中国');
  });

  testWidgets('不带 tab 参数时落到全部分栏', (tester) async {
    final container = await _pushFromLibrary(tester, '/photos');

    expect(_frameViewOf(container), FrameView.grid);
  });

  testWidgets('用户点选页签后不被深链顶回', (tester) async {
    final container = await _pushFromLibrary(tester, '/photos?tab=locations');
    final l10n = await AppLocalizations.delegate.load(const Locale('zh'));

    await tester.tap(find.text(l10n.photosAlbums).first);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    expect(_frameViewOf(container), FrameView.albums);
  });
}
