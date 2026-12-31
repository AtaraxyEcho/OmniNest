import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/desktop/pages/desktop_photos_page.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/widgets/mobile_segment_pager.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/files/media_import_ui.dart';
import 'package:omninest/features/photos/domain/photo_repository.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/photos/presentation/pages/photos_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePhotoCenterController extends PhotoCenterController {
  _FakePhotoCenterController(this.initialState);

  final PhotoCenterState initialState;
  int loadMoreCalls = 0;
  int retryCalls = 0;

  @override
  Future<PhotoCenterState> build() async => initialState;

  @override
  Future<void> refresh() async {}

  @override
  Future<void> retryVisiblePage() async {
    retryCalls += 1;
  }

  @override
  Future<void> loadMoreVisiblePhotos() async {
    loadMoreCalls += 1;
  }

  @override
  Future<void> loadTimeline({bool force = false}) async {}
}

class _DesktopPhotoRepository implements PhotoRepository {
  @override
  Future<PhotoDashboard> dashboard() async => PhotoDashboard(
    totalPhotos: 1,
    totalAlbums: 0,
    totalFavorites: 0,
    recentPhotos: [_photo(0)],
    favoritePhotos: const [],
  );

  @override
  Future<PhotoPage> listPhotos({
    int page = 0,
    String? query,
    int size = 50,
    String sort = 'dateTaken,desc',
  }) async => PhotoPage(
    items: [_photo(0)],
    page: 0,
    size: 50,
    totalElements: 1,
    totalPages: 1,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _DesktopPhotoDashboard extends PhotoDashboardController {
  @override
  Future<PhotoDashboard> build() async => PhotoDashboard(
    totalPhotos: 1,
    totalAlbums: 0,
    totalFavorites: 0,
    recentPhotos: [_photo(0)],
    favoritePhotos: const [],
  );
}

PhotoItem _photo(int index) => PhotoItem(
  id: 'photo-$index',
  fileNodeId: 'file-$index',
  title: 'Photo $index',
  format: 'JPEG',
  fileSize: 1024,
  metadataStatus: 'READY',
  favorite: false,
  createdAt: DateTime(2026, 7, 13),
);

Future<ProviderContainer> _pumpHostedPhotos(
  WidgetTester tester, {
  PhotoCenterState? initialState,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    initialLocation: '/photos',
    routes: [
      GoRoute(
        path: '/photos',
        builder:
            (context, state) =>
                const MobileShellScope(hosted: true, child: PhotosPage()),
      ),
      GoRoute(
        path: '/library',
        builder:
            (context, state) => const SizedBox(key: Key('library-destination')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
        presetAppEnvironmentProvider.overrideWithValue(
          const AppEnvironment(
            apiBaseUrl: 'http://localhost:8080/api/v1',
            wsBaseUrl: 'ws://localhost:8080/ws',
          ),
        ),
        photoCenterControllerProvider.overrideWith(
          () => _FakePhotoCenterController(
            initialState ?? PhotoCenterState.empty(),
          ),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: OmniNestTheme.from(AppThemePalette.dark),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(PhotosPage)));
}

void main() {
  group('PhotosPage', () {
    testWidgets('托管页只渲染规范模块头、六段页签和横滑内容', (tester) async {
      await _pumpHostedPhotos(tester);

      expect(find.byType(PhotosPage), findsOneWidget);
      expect(find.byType(MobileModuleHeader), findsOneWidget);
      expect(find.byType(MobileSegmentedControl<FrameView>), findsOneWidget);
      expect(find.byType(MobileSegmentPager<FrameView>), findsOneWidget);
      expect(find.byType(MediaImportButton), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('续页失败显示错误条并可明确重试', (tester) async {
      final state = PhotoCenterState.empty().copyWith(
        photos: [_photo(0)],
        photoTotalElements: 2,
        photoPageError: 'page failed',
        photoPageErrorPage: 1,
      );
      final container = await _pumpHostedPhotos(tester, initialState: state);

      expect(find.byType(MaterialBanner), findsOneWidget);
      expect(find.text('page failed'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(
        (container.read(photoCenterControllerProvider.notifier)
                as _FakePhotoCenterController)
            .retryCalls,
        1,
      );
    });

    testWidgets('桌面宽窗由 DesktopPhotosPage 渲染分组图库', (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionStoreProvider.overrideWithValue(
              MemoryAuthSessionStore(),
            ),
            presetAppEnvironmentProvider.overrideWithValue(
              const AppEnvironment(
                apiBaseUrl: 'http://localhost:8080/api/v1',
                wsBaseUrl: 'ws://localhost:8080/ws',
              ),
            ),
            photoRepositoryProvider.overrideWithValue(
              _DesktopPhotoRepository(),
            ),
            photoDashboardProvider.overrideWith(() => _DesktopPhotoDashboard()),
          ],
          child: MaterialApp(
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: DesktopTheme.resolve(
              isDark: true,
              accent: DesktopAccent.sage,
            ),
            home: const Scaffold(body: DesktopPhotosPage()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pump(const Duration(milliseconds: 320));

      expect(find.byType(DesktopPhotosPage), findsOneWidget);
      expect(find.text('Library'), findsWidgets);
      expect(find.text('Albums'), findsWidgets);
      expect(find.text('Photo 0'), findsWidgets);
      expect(find.byType(PhotosPage), findsNothing);
    });

    testWidgets('系统返回按退出多选、回图库、离开模块处理', (tester) async {
      final container = await _pumpHostedPhotos(tester);
      final notifier = container.read(photoCenterControllerProvider.notifier);
      notifier.setFrameView(FrameView.timeline);
      notifier.toggleSelectionMode();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 400));
      var state = container.read(photoCenterControllerProvider).requireValue;
      expect(state.isSelectionMode, isFalse);
      expect(state.frameView, FrameView.timeline);

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 1200));
      state = container.read(photoCenterControllerProvider).requireValue;
      expect(state.frameView, FrameView.grid);
      expect(find.byType(PhotosPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        container.read(photoCenterControllerProvider).requireValue.frameView,
        FrameView.grid,
      );
      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.byKey(const Key('library-destination')), findsOneWidget);
    });

    testWidgets('托管批量标签弹窗可通过取消关闭', (tester) async {
      final container = await _pumpHostedPhotos(
        tester,
        initialState: PhotoCenterState.empty().copyWith(photos: [_photo(1)]),
      );
      final notifier = container.read(photoCenterControllerProvider.notifier);
      notifier.toggleSelectionMode();
      notifier.togglePhotoSelection('photo-1');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('1 selected'), findsWidgets);

      await tester.ensureVisible(find.byTooltip('Tag'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byTooltip('Tag'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsOneWidget);

      await tester.ensureVisible(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('托管选择工具支持全选与清空选择', (tester) async {
      final photos = List<PhotoItem>.generate(6, _photo);
      final container = await _pumpHostedPhotos(
        tester,
        initialState: PhotoCenterState.empty().copyWith(photos: photos),
      );
      final notifier = container.read(photoCenterControllerProvider.notifier);
      notifier.toggleSelectionMode();
      notifier.togglePhotoSelection('photo-0');
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('1 selected'), findsWidgets);

      await tester.tap(find.text('Select all'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('6 selected'), findsWidgets);

      await tester.tap(find.text('Deselect all'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('6 selected'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
