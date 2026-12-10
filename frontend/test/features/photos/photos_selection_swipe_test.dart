// 托管照片页通过标签切换视图，选择模式与普通浏览均不响应横向分页手势。
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/presentation/pages/photos_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

class _FakePhotoCenter extends PhotoCenterController {
  @override
  Future<PhotoCenterState> build() async {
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

void main() {
  testWidgets('照片视图通过标签切换且任何状态都不响应横滑', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 页内存在常驻动画，pumpAndSettle 不收敛：一律固定时长推进。
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    // 挂载形态与 router.dart 一致：照片页需要真实 GoRouter 祖先，
    // 用 MaterialApp(home:) 少挂一层会让页面在取路由时抛 No GoRouter。
    final router = GoRouter(
      initialLocation: '/photos',
      routes: [
        GoRoute(
          path: '/photos',
          builder:
              (context, state) => const MobileShellScope(
                hosted: true,
                child: Scaffold(
                  backgroundColor: Color(0xFF0B1110),
                  body: PhotosPage(),
                ),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          userCapabilitiesProvider.overrideWithValue(_caps),
          photoCenterControllerProvider.overrideWith(() => _FakePhotoCenter()),
        ],
        child: MaterialApp.router(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          routerConfig: router,
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PhotosPage)),
    );
    PhotoCenterController notifier() =>
        container.read(photoCenterControllerProvider.notifier);
    FrameView frameView() =>
        container.read(photoCenterControllerProvider).requireValue.frameView;
    MobileSegmentPager<FrameView> pager() =>
        tester.widget<MobileSegmentPager<FrameView>>(
          find.byType(MobileSegmentPager<FrameView>),
        );

    await settle();
    expect(find.byType(PhotosPage), findsOneWidget);
    expect(frameView(), FrameView.grid);
    expect(pager().interactionEnabled, isTrue, reason: '旧标志仅为调用兼容');

    // 普通浏览态也不能通过手势横向切段。
    await tester.dragFrom(const Offset(300, 500), const Offset(-260, 0));
    await settle();
    expect(frameView(), FrameView.grid);

    final l10n = AppLocalizations.of(tester.element(find.byType(PhotosPage)));
    await tester.tap(find.text(l10n.photosAlbums).first);
    await settle();
    expect(frameView(), FrameView.albums, reason: '点选标签切换到影集');

    notifier().toggleSelectionMode();
    await settle();
    expect(
      container
          .read(photoCenterControllerProvider)
          .requireValue
          .isSelectionMode,
      isTrue,
    );
    expect(pager().interactionEnabled, isTrue, reason: '旧标志不再控制分页手势');

    // 选择模式下同样不能通过横滑换段。
    await tester.dragFrom(const Offset(300, 500), const Offset(-260, 0));
    await settle();
    expect(frameView(), FrameView.albums);

    notifier().toggleSelectionMode();
    await settle();
    await tester.tap(find.text(l10n.photosFrameNavLocations).first);
    await settle();
    expect(frameView(), FrameView.locations, reason: '退出选择后仍通过标签切换');

    await tester.dragFrom(const Offset(300, 500), const Offset(-260, 0));
    await settle();
    expect(frameView(), FrameView.locations);
    expect(tester.takeException(), isNull);
  });
}
