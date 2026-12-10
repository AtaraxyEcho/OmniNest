import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/environment.dart';
import 'package:omninest/app/environment_providers.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_feature_bindings.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/version/app_version_api.dart';
import 'package:omninest/core/version/app_version_controller.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:omninest/features/backdrop/presentation/mobile_backdrop_controls.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_scan_job_controller.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/profile/application/mobile_settings_controllers.dart';
import 'package:omninest/features/profile/presentation/pages/profile_page.dart';
import 'package:omninest/features/portal/application/weather_preferences_controller.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AuthedSession extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'u1',
      username: 'alex',
      displayName: 'Alex',
      email: 'alex@example.test',
      role: 'MEMBER',
    ),
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );
}

class _StubWeatherLocation extends WeatherLocationController {
  @override
  Future<String?> build() async => 'Hangzhou';
}

class _StubMusicCenter extends MusicCenterController {
  @override
  Future<MusicCenterState> build() async => MusicCenterState(
    dashboard: const MusicDashboard(
      trackCount: 42,
      albumCount: 5,
      artistCount: 4,
      playHistoryCount: 10,
      weekListeningSeconds: 3600,
      itemsAddedToday: 1,
      recentTracks: [],
      recentAlbums: [],
      featuredArtists: [],
    ),
    tracks: [],
    albums: [],
    artists: [],
    playlists: [],
  );
}

class _StubBackdrop extends AppBackdropController {
  @override
  Future<AppBackdropState> build() async => const AppBackdropState();
}

class _FakeDuplicateScan implements MobileDuplicateScan {
  _FakeDuplicateScan(this.summary, {this.groupsPage, this.trashedIds});

  final FileDuplicateSummary summary;
  final FileDuplicateGroupPage? groupsPage;
  final List<String>? trashedIds;

  @override
  Future<FileDuplicateSummary> scan() async => summary;

  @override
  Future<FileDuplicateGroupPage> listGroups({
    int page = 0,
    int size = 20,
  }) async =>
      groupsPage ??
      const FileDuplicateGroupPage(
        items: <FileDuplicateGroup>[],
        page: 0,
        size: 20,
        totalElements: 0,
        totalPages: 0,
      );

  @override
  Future<List<FileDuplicateTrashItemResult>> trashDuplicates(
    List<String> fileIds,
  ) async {
    trashedIds?.addAll(fileIds);
    return [
      for (final id in fileIds)
        FileDuplicateTrashItemResult(id: id, status: 'SUCCESS'),
    ];
  }
}

class _FakeVersionController implements AppVersionController {
  @override
  Future<AppVersionInfo?> checkForUpdate() async => const AppVersionInfo(
    latestVersion: '9.9.9',
    downloadUrl: 'https://example.test/download',
  );
}

class _FakeUpdateLink implements ProfileUpdateLink {
  String? opened;

  @override
  Future<bool> open(String rawUrl) async {
    opened = rawUrl;
    return true;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<GoRouter> pumpProfile(
    WidgetTester tester, {
    required String section,
    Brightness brightness = Brightness.dark,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/profile?section=$section',
      routes: [
        GoRoute(
          path: '/profile',
          builder:
              (context, state) => MobileHostedRoute(
                child: Scaffold(
                  body: ProfilePage(
                    initialSection: state.uri.queryParameters['section'],
                  ),
                ),
              ),
        ),
        GoRoute(
          path: '/files',
          builder:
              (context, state) =>
                  const Scaffold(body: Text('storage-management')),
        ),
        GoRoute(
          path: '/music/scan',
          builder:
              (context, state) =>
                  const Scaffold(body: Text('music-scan-route')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionProvider.overrideWith(_AuthedSession.new),
          mobileShellLocalBackdropActiveProvider.overrideWithValue(false),
          appEnvironmentProvider.overrideWithValue(
            const AppEnvironment(
              apiBaseUrl: 'http://localhost:8080',
              wsBaseUrl: 'ws://localhost:8080',
            ),
          ),
          ...overrides,
        ],
        child: MaterialApp.router(
          theme:
              brightness == Brightness.dark
                  ? OmniNestTheme.dark()
                  : OmniNestTheme.light(),
          locale: const Locale('zh'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    return router;
  }

  testWidgets('存储分布、扫描结果与重复文件清理面板可用', (tester) async {
    final trashed = <String>[];
    final summary = const FileDuplicateSummary(
      duplicateFileCount: 4,
      duplicateGroupCount: 2,
      reclaimableBytes: 2048,
      filesWithoutVerifiedHash: 1,
    );
    final groups = const FileDuplicateGroupPage(
      items: [
        FileDuplicateGroup(
          sha256: 'abc123',
          fileCount: 2,
          singleFileBytes: 1024,
          reclaimableBytes: 1024,
          items: [
            FileDuplicateItem(
              id: 'f1',
              name: 'photo.jpg',
              path: '/Photos/photo.jpg',
              sizeBytes: 1024,
              recommendedKeep: true,
            ),
            FileDuplicateItem(
              id: 'f2',
              name: 'photo_copy.jpg',
              path: '/Downloads/photo_copy.jpg',
              sizeBytes: 1024,
              recommendedKeep: false,
            ),
          ],
        ),
      ],
      page: 0,
      size: 20,
      totalElements: 1,
      totalPages: 1,
    );
    final router = await pumpProfile(
      tester,
      section: 'storage',
      overrides: [
        fileStorageStatsProvider.overrideWith(
          (ref) async => const FileStorageStats(
            totalFiles: 5,
            totalFolders: 1,
            usedBytes: 4096,
            quotaBytes: 8192,
            quotaStatus: 'OK',
            typeDistribution: [
              FileTypeStats(category: 'VIDEO', count: 1, sizeBytes: 2048),
              FileTypeStats(category: 'IMAGE', count: 2, sizeBytes: 2048),
            ],
          ),
        ),
        mobileDuplicateScanProvider.overrideWithValue(
          _FakeDuplicateScan(summary, groupsPage: groups, trashedIds: trashed),
        ),
      ],
    );
    expect(find.text('OMNICLOUD'), findsOneWidget);
    expect(find.text('查找重复文件'), findsNWidgets(2));
    await tester.tap(find.widgetWithText(TextButton, '查找重复文件'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2.0 KB'), findsWidgets);
    expect(find.widgetWithText(TextButton, '重复文件清理'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '重复文件清理'));
    await tester.pumpAndSettle();
    expect(find.text('保留原件'), findsOneWidget);
    expect(find.text('photo_copy.jpg'), findsOneWidget);
    await tester.tap(find.text('photo_copy.jpg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('移入回收站 (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('移入回收站').last);
    await tester.pumpAndSettle();
    expect(trashed, ['f2']);

    await tester.ensureVisible(find.text('文件'));
    await tester.pumpAndSettle();
    tester
        .widget<TextButton>(find.widgetWithText(TextButton, '文件'))
        .onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('storage-management'), findsOneWidget);
    expect(router.state.uri.path, '/files');
    expect(router.state.uri.queryParameters['section'], 'storageStats');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('服务展示本地曲目数并保留扫描页导航入口', (tester) async {
    final router = await pumpProfile(
      tester,
      section: 'services',
      overrides: [
        musicCenterControllerProvider.overrideWith(_StubMusicCenter.new),
        musicScanJobControllerProvider.overrideWith(
          () => MusicScanJobController(),
        ),
      ],
    );
    expect(find.text('网易云音乐'), findsOneWidget);
    expect(find.textContaining('42 曲目'), findsOneWidget);
    await tester.ensureVisible(find.text('本地曲库'));
    await tester.pumpAndSettle();
    tester
        .widget<InkWell>(
          find.ancestor(of: find.text('本地曲库'), matching: find.byType(InkWell)),
        )
        .onTap!();
    await tester.pumpAndSettle();
    expect(find.text('music-scan-route'), findsOneWidget);
    expect(router.state.uri.path, '/music/scan');
  });

  testWidgets('天气提供城市、设备位置、刷新与温标控制', (tester) async {
    await pumpProfile(
      tester,
      section: 'weather',
      overrides: [
        weatherLocationProvider.overrideWith(_StubWeatherLocation.new),
        realtimeWeatherProvider.overrideWith(
          (ref) async => WeatherData.empty(),
        ),
      ],
    );
    await tester.scrollUntilVisible(
      find.text('刷新天气'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Hangzhou'), findsOneWidget);
    expect(find.text('使用设备位置'), findsOneWidget);
    expect(find.text('刷新天气'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('°F'),
      160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('°C'), findsOneWidget);
    expect(find.text('°F'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('背景分区包含完整显示控制与分类筛选且两极性可渲染', (tester) async {
    for (final brightness in Brightness.values) {
      await pumpProfile(
        tester,
        section: 'backdrop',
        brightness: brightness,
        overrides: [
          appBackdropControllerProvider.overrideWith(_StubBackdrop.new),
        ],
      );
      expect(find.byType(MobileBackdropControls), findsOneWidget);
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('静态'), findsOneWidget);
      expect(find.text('动态'), findsOneWidget);
      expect(find.text('我的'), findsOneWidget);
      expect(find.text('显示方式'), findsWidgets);
      expect(find.text('自适应文字对比度'), findsOneWidget);
      expect(find.text('视频静音'), findsWidgets);
      expect(find.text('重置'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('关于显示真实版本、常驻最新状态并复用更新控制器与链接入口', (tester) async {
    final link = _FakeUpdateLink();
    await pumpProfile(
      tester,
      section: 'about',
      overrides: [
        profileAppVersionProvider.overrideWith((ref) async => '1.2.3 (42)'),
        appVersionControllerProvider.overrideWithValue(
          _FakeVersionController(),
        ),
        profileUpdateLinkProvider.overrideWithValue(link),
      ],
    );
    expect(find.text('v1.2.3 (42)'), findsOneWidget);
    expect(find.text('已是最新版本'), findsOneWidget);
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.textContaining('9.9.9'), findsWidgets);
    await tester.tap(find.text('打开下载页'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(link.opened, 'https://example.test/download');
  });

  testWidgets('外观扩展强调色、紧凑密度与减少动效写入共享偏好', (tester) async {
    await pumpProfile(tester, section: 'appearance');
    expect(find.text('紧凑密度'), findsOneWidget);
    expect(find.text('减弱动效'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProfilePage)),
    );
    await tester.tap(find.bySemanticsLabel('Iris'));
    await tester.pump();
    expect(
      container.read(desktopAppearanceProvider).accent,
      DesktopAccent.iris,
    );
    final compact = tester.widget<MobileEnvSwitch>(
      find.descendant(
        of: find.ancestor(
          of: find.text('紧凑密度'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(MobileEnvSwitch),
      ),
    );
    compact.onChanged!(true);
    await tester.pump();
    expect(container.read(desktopAppearanceProvider).compact, isTrue);
  });
}
