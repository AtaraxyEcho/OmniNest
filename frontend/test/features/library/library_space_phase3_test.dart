import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/mobile_shell/mobile_environment_scope.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/backdrop/application/app_backdrop_controller.dart';
import 'package:omninest/features/backdrop/domain/app_backdrop.dart';
import 'package:omninest/features/library/presentation/pages/library_space_page.dart';
import 'package:omninest/features/library/presentation/widgets/library_space_widgets.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';

void main() {
  testWidgets('LibraryFeatureBanner 浅色模式副标题保持固定浅色且无嵌套按钮语义重复', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        theme: OmniNestTheme.from(AppThemePalette.light),
        home: Scaffold(
          body: MobileEnvironmentScope(
            child: LibraryFeatureBanner(
              imageUrl: null,
              eyebrow: '精选回忆',
              title: '西湖周末',
              detail: '24 张照片',
              actionLabel: '打开相册',
              onTap: () => tapped++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final detailText = tester.widget<Text>(find.text('24 张照片'));
    expect(detailText.style?.color?.computeLuminance(), greaterThan(0.8));
    expect(
      find.descendant(
        of: find.byType(LibraryFeatureBanner),
        matching: find.byType(FilledButton),
      ),
      findsNothing,
    );

    await tester.tap(find.text('打开相册'));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('照片马赛克在 2/3/4 张时不显示 +0/+1 遮罩，超过 4 张才在第 4 格显示 +N', (tester) async {
    Future<void> pumpMosaic(int count) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            theme: OmniNestTheme.from(AppThemePalette.dark),
            home: Scaffold(
              body: MobileEnvironmentScope(
                child: LibraryPhotoMosaic(
                  photos: _photos(count),
                  onOpenModule: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final count in [2, 3, 4]) {
      await pumpMosaic(count);
      expect(find.text('+0'), findsNothing, reason: 'total=$count 不应出现 +0');
      expect(find.text('+1'), findsNothing, reason: 'total=$count 不应出现 +1');
    }

    await pumpMosaic(5);
    expect(find.text('+1'), findsOneWidget);

    await pumpMosaic(7);
    expect(find.text('+3'), findsOneWidget);
  });

  testWidgets('LibraryRail 使用 ClampingScrollPhysics 释放边缘横向滑动', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        theme: OmniNestTheme.from(AppThemePalette.dark),
        home: Scaffold(
          body: MobileEnvironmentScope(
            child: LibraryRail(
              height: 120,
              children: const [SizedBox(width: 80, height: 80)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final listView = tester.widget<ListView>(
      find.descendant(
        of: find.byType(LibraryRail),
        matching: find.byType(ListView),
      ),
    );
    expect(listView.physics, isA<ClampingScrollPhysics>());
    expect(listView.physics?.parent, isNull);
  });

  testWidgets('继续观看海报带 Hero 且点击进详情页，角标小播放钮直接进播放器', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pushed = <String>[];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const LibrarySpacePage(),
        ),
        GoRoute(
          path: '/video/:videoId',
          builder: (context, state) {
            pushed.add('/video/${state.pathParameters['videoId']}');
            return const Scaffold(body: Text('movie-detail'));
          },
        ),
        GoRoute(
          path: '/video/series/:seriesId',
          builder: (context, state) {
            pushed.add('/video/series/${state.pathParameters['seriesId']}');
            return const Scaffold(body: Text('series-detail'));
          },
        ),
        GoRoute(
          path: '/video/:videoId/play',
          builder: (context, state) {
            pushed.add('/video/${state.pathParameters['videoId']}/play');
            return const Scaffold(body: Text('movie-player'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appBackdropControllerProvider.overrideWith(
            _EmptyBackdropController.new,
          ),
          photoDashboardProvider.overrideWith(_FakePhotoDashboard.new),
          photoAlbumsProvider.overrideWith((ref) async => const <PhotoAlbum>[]),
          movieDashboardProvider.overrideWith((ref) async => _movieDashboard),
          musicCenterControllerProvider.overrideWith(_SpyMusicCenter.new),
        ],
        child: MaterialApp.router(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.from(AppThemePalette.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 验证 Hero 标签对接详情页。
    final heroes = tester.widgetList<Hero>(find.byType(Hero)).toList();
    expect(
      heroes.map((h) => h.tag),
      containsAll(['movie-poster-movie-1', 'movie-poster-series-9']),
    );

    // 点电影海报标题 → 进电影详情页。
    await tester.tap(find.text('光圈'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/video/movie-1');
    router.pop();
    await tester.pumpAndSettle();

    // 点剧集海报标题 → 进剧集详情页。
    await tester.tap(find.text('星际迷航'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/video/series/series-9');
    router.pop();
    await tester.pumpAndSettle();

    // 点角标小播放钮 → 直接进播放器。
    await tester.tap(find.bySemanticsLabel('播放 光圈'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/video/movie-1/play');
  });

  testWidgets('点击音乐专辑进音乐页专辑详情，角标小播放钮直接起播', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final musicSpy = _SpyMusicCenter();
    final portalActions = _SpyMusicPortalActions();
    final pushed = <String>[];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const LibrarySpacePage(),
        ),
        GoRoute(
          path: '/music',
          builder: (context, state) {
            pushed.add('/music');
            return const Scaffold(body: Text('music-page'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appBackdropControllerProvider.overrideWith(
            _EmptyBackdropController.new,
          ),
          photoDashboardProvider.overrideWith(_FakePhotoDashboard.new),
          photoAlbumsProvider.overrideWith((ref) async => const <PhotoAlbum>[]),
          movieDashboardProvider.overrideWith((ref) async => _movieDashboard),
          musicCenterControllerProvider.overrideWith(() => musicSpy),
          musicPortalActionsProvider.overrideWithValue(portalActions),
        ],
        child: MaterialApp.router(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.from(AppThemePalette.dark),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 点专辑标题 → 打开专辑详情并跳转 /music，不直接起播。
    await tester.tap(find.text('Evening Drift'));
    await tester.pumpAndSettle();
    expect(musicSpy.state.value?.selectedAlbum?.id, 'album-1');
    expect(portalActions.playedAlbumIds, isEmpty);
    expect(pushed, ['/music']);

    router.pop();
    await tester.pumpAndSettle();

    // 点角标小播放钮 → 就地起播整张专辑，不再跳转 /music。
    await tester.tap(find.bySemanticsLabel('播放 Evening Drift'));
    await tester.pumpAndSettle();
    expect(portalActions.playedAlbumIds, ['album-1']);
    expect(pushed, ['/music']);
  });

  testWidgets('顶部加载线与下拉刷新仅作用于当前分段', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final photosCompleter = Completer<PhotoDashboard>();
    var photoReloads = 0;
    var movieLoads = 0;
    final musicSpy = _SpyMusicCenter();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appBackdropControllerProvider.overrideWith(
            _EmptyBackdropController.new,
          ),
          photoDashboardProvider.overrideWith(
            () => _PendingPhotoDashboard(
              completer: photosCompleter,
              onReload: () => photoReloads++,
            ),
          ),
          photoAlbumsProvider.overrideWith((ref) async => const <PhotoAlbum>[]),
          movieDashboardProvider.overrideWith((ref) async {
            movieLoads++;
            return _movieDashboard;
          }),
          musicCenterControllerProvider.overrideWith(() => musicSpy),
        ],
        child: MaterialApp.router(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.from(AppThemePalette.dark),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const LibrarySpacePage(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // All 分段：照片仍在加载，不渲染顶部进度线，原地以静态骨架块占位。
    expect(find.byType(MobileLoadingLine), findsNothing);
    expect(find.byType(MobileSkeletonBlock), findsWidgets);

    // 切到影视分段：影视已就绪，同样不渲染顶部进度线。
    // 分段文案按原型 `tr("Movies")`（zh 合并链后为「电影」），不是门户底栏的「媒体」。
    final barL10n = AppLocalizations.of(
      tester.element(find.byType(LibrarySegmentBar)),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(LibrarySegmentBar),
        matching: find.text(barL10n.libraryStatsMovies),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MobileLoadingLine), findsNothing);

    final moviesBeforeRefresh = movieLoads;
    final musicBeforeRefresh = musicSpy.refreshCalls;
    final photosBeforeRefresh = photoReloads;

    // 在影视分段下拉刷新：只刷新影视，不刷新照片或音乐。
    final refresh = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await refresh.onRefresh();
    await tester.pumpAndSettle();

    expect(movieLoads, moviesBeforeRefresh + 1);
    expect(photoReloads, photosBeforeRefresh);
    expect(musicSpy.refreshCalls, musicBeforeRefresh);

    photosCompleter.complete(PhotoDashboard.empty());
    await tester.pumpAndSettle();
  });
}

List<PhotoItem> _photos(int count) => [
  for (var i = 0; i < count; i++)
    PhotoItem(
      id: 'photo-$i',
      fileNodeId: 'node-$i',
      title: 'photo-$i.jpg',
      format: 'JPEG',
      fileSize: 100,
      metadataStatus: 'READY',
      favorite: false,
      createdAt: DateTime(2026, 10, 1),
    ),
];

MovieDashboard get _movieDashboard => MovieDashboard(
  stats: MovieStats(
    movieCount: 2,
    episodeCount: 1,
    seriesCount: 1,
    scrapeFailedCount: 0,
  ),
  recentlyAdded: const <MovieVideoItem>[],
  continueWatching: const <MovieContinueWatching>[
    MovieContinueWatching(
      id: 'movie-1',
      title: '光圈',
      positionSeconds: 600,
      durationSeconds: 6000,
      progressPercent: 10,
    ),
    MovieContinueWatching(
      id: 'episode-9',
      seriesId: 'series-9',
      title: '星际迷航',
      positionSeconds: 300,
      durationSeconds: 3000,
      progressPercent: 10,
    ),
  ],
  series: const <MovieSeries>[],
);

class _FakePhotoDashboard extends PhotoDashboardController {
  @override
  Future<PhotoDashboard> build() async => PhotoDashboard.empty();
}

class _PendingPhotoDashboard extends PhotoDashboardController {
  _PendingPhotoDashboard({required this.completer, required this.onReload});

  final Completer<PhotoDashboard> completer;
  final VoidCallback onReload;

  @override
  Future<PhotoDashboard> build() => completer.future;

  @override
  Future<void> reload() async {
    onReload();
  }
}

class _SpyMusicCenter extends MusicCenterController {
  int refreshCalls = 0;

  @override
  Future<MusicCenterState> build() async => MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: const <MusicTrack>[_sampleTrack],
    albums: const <MusicAlbum>[
      MusicAlbum(
        id: 'album-1',
        title: 'Evening Drift',
        artistName: 'Marconi Union',
        trackCount: 8,
      ),
    ],
    artists: const <MusicArtist>[],
    playlists: const <MusicPlaylist>[],
  );

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }
}

const MusicTrack _sampleTrack = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: 'Slow Tide',
  artistName: 'Lea Sen',
  albumTitle: 'Evening Drift',
  format: 'FLAC',
  favorite: false,
  durationSeconds: 200,
);

class _EmptyBackdropController extends AppBackdropController {
  @override
  Future<AppBackdropState> build() async => const AppBackdropState();
}

class _SpyMusicPortalActions implements MusicPortalActions {
  final List<String> playedAlbumIds = <String>[];

  @override
  Future<void> playAlbum(MusicAlbum album) async {
    playedAlbumIds.add(album.id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}
