import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/files/file_dashboard.dart';
import 'package:omninest/features/music/application/music_portal_integration.dart';
import 'package:omninest/features/photos/photo_dashboard.dart';
import 'package:omninest/features/portal/application/portal_dashboard_providers.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:omninest/features/portal/presentation/widgets/portal_mobile_shell.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('托管首页四模块台账展示真实摘要与阅读连读', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final movie = MovieDashboard.fromJson({
      'stats': {
        'movieCount': 18,
        'seriesCount': 6,
        'episodeCount': 72,
        'scrapeFailedCount': 0,
      },
      'continueWatching': [
        {
          'id': 'video-1',
          'title': 'Film one',
          'positionSeconds': 10,
          'durationSeconds': 100,
          'progressPercent': 10,
        },
        {
          'id': 'video-2',
          'title': 'Film two',
          'positionSeconds': 20,
          'durationSeconds': 100,
          'progressPercent': 20,
        },
      ],
    });
    const music = MusicPortalSnapshot(
      featuredTrack: null,
      featuredAlbum: null,
      activeTrack: null,
      queuePreview: [],
      recentTracks: [],
      recentPlayCount: 0,
      trackCount: 128,
      weekListeningSeconds: 12600,
      itemsAddedToday: 0,
      isPlaying: false,
    );
    const photos = PhotoDashboard(
      totalPhotos: 321,
      totalAlbums: 0,
      totalFavorites: 0,
      itemsAddedToday: 12,
      recentPhotos: [],
      favoritePhotos: [],
    );
    const reader = ReaderDashboard(
      overview: ReaderOverview(totalItems: 45, continueCount: 0),
      continueReading: [],
      recentItems: [],
    );
    const readingStats = ReaderReadingStats(
      totalMinutesToday: 20,
      totalMinutesThisWeek: 80,
      currentStreak: 7,
      longestStreak: 9,
      totalBooksRead: 3,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          portalMovieDashboardProvider.overrideWith((ref) async => movie),
          portalMusicSnapshotProvider.overrideWithValue(AsyncValue.data(music)),
          portalPhotoDashboardProvider.overrideWith(
            () => _SeededPhotoDashboardController(photos),
          ),
          portalReaderDashboardProvider.overrideWith((ref) async => reader),
          portalReaderStatsProvider.overrideWith((ref) async => readingStats),
          fileRecentEntriesProvider.overrideWith((ref) async => []),
          fileStorageStatsProvider.overrideWith(
            (ref) async => const FileStorageStats(
              totalFiles: 10,
              totalFolders: 2,
              usedBytes: 1024 * 1024 * 1024,
              quotaBytes: 4 * 1024 * 1024 * 1024,
              quotaStatus: 'NORMAL',
              typeDistribution: [],
            ),
          ),
          realtimeWeatherProvider.overrideWith(
            (ref) async => WeatherData.fromJson({'updateTime': ''}),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: OmniNestTheme.from(AppThemePalette.dark),
          home: const MobileShellScope(
            hosted: true,
            child: Scaffold(body: PortalMobileShell()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('portal-home-stat-reader')),
      300,
    );
    await tester.pumpAndSettle();

    void expectStat(String module, String value) {
      expect(
        find.descendant(
          of: find.byKey(ValueKey<String>('portal-home-stat-$module')),
          matching: find.text(value),
        ),
        findsOneWidget,
      );
    }

    expectStat('video', '24');
    expectStat('video', 'titles');
    expect(find.textContaining('2 in progress'), findsOneWidget);
    expectStat('music', '128');
    expectStat('photos', '321');
    expectStat('reader', '45');
    expect(find.textContaining('3.5 h this week'), findsOneWidget);
    expect(find.textContaining('+12 today'), findsOneWidget);
    expect(find.textContaining('7-day streak'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('portal-home-storage')),
      300,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('portal-home-storage')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('portal-home-reading')),
      findsOneWidget,
    );
    for (final key in const [
      ValueKey<String>('portal-home-storage'),
      ValueKey<String>('portal-home-reading'),
    ]) {
      final card = tester.widget<Container>(
        find
            .descendant(of: find.byKey(key), matching: find.byType(Container))
            .first,
      );
      final decoration = card.decoration! as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(19));
      expect(decoration.color, MobileEnvPalette.dark.surfaceRaised);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('未配置天气展示轻引导胶囊，同书不重复且保留继续观看与最近听歌入口', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final movie = MovieDashboard.fromJson({
      'stats': {'movieCount': 10, 'seriesCount': 2},
      'continueWatching': [
        {
          'id': 'video-1',
          'title': 'Dune Part Two',
          'positionSeconds': 45,
          'durationSeconds': 100,
          'progressPercent': 45,
        },
      ],
    });
    const music = MusicPortalSnapshot(
      featuredTrack: null,
      featuredAlbum: null,
      activeTrack: null,
      queuePreview: [],
      recentTracks: [
        MusicPortalTrack(
          id: 'track-1',
          title: 'Evening Drift',
          artistName: 'Nujabes',
          albumTitle: 'Modal Soul',
          lyrics: [],
        ),
      ],
      recentPlayCount: 1,
      trackCount: 12,
      weekListeningSeconds: 3600,
      itemsAddedToday: 0,
      isPlaying: false,
    );
    const photos = PhotoDashboard(
      totalPhotos: 0,
      totalAlbums: 0,
      totalFavorites: 0,
      itemsAddedToday: 0,
      recentPhotos: [],
      favoritePhotos: [],
    );
    final singleBook = ReaderItem(
      id: 'book-1',
      title: 'Unique Novel Title',
      itemType: 'EPUB',
      updatedAt: DateTime(2026, 11, 1),
      progressPercent: 0.42,
    );
    final reader = ReaderDashboard(
      overview: const ReaderOverview(totalItems: 1, continueCount: 1),
      continueReading: [singleBook],
      recentItems: [singleBook],
    );
    const readingStats = ReaderReadingStats(
      totalMinutesToday: 10,
      totalMinutesThisWeek: 30,
      currentStreak: 3,
      longestStreak: 5,
      totalBooksRead: 1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          portalMovieDashboardProvider.overrideWith((ref) async => movie),
          portalMusicSnapshotProvider.overrideWithValue(AsyncValue.data(music)),
          portalPhotoDashboardProvider.overrideWith(
            () => _SeededPhotoDashboardController(photos),
          ),
          portalReaderDashboardProvider.overrideWith((ref) async => reader),
          portalReaderStatsProvider.overrideWith((ref) async => readingStats),
          fileRecentEntriesProvider.overrideWith((ref) async => []),
          fileStorageStatsProvider.overrideWith(
            (ref) async => const FileStorageStats(
              totalFiles: 1,
              totalFolders: 0,
              usedBytes: 1024 * 1024 * 1024,
              quotaBytes: 4 * 1024 * 1024 * 1024,
              quotaStatus: 'NORMAL',
              typeDistribution: [],
            ),
          ),
          realtimeWeatherProvider.overrideWith(
            (ref) async => WeatherData.fromJson({'updateTime': ''}),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: OmniNestTheme.from(AppThemePalette.dark),
          home: const MobileShellScope(
            hosted: true,
            child: Scaffold(body: PortalMobileShell()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('portal-weather-setup-pill')),
      findsOneWidget,
    );
    expect(find.text('Unique Novel Title'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('portal-home-resume-video')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('portal-home-resume-music')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('portal-home-reading')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

class _SeededPhotoDashboardController extends PhotoDashboardController {
  _SeededPhotoDashboardController(this.dashboard);

  final PhotoDashboard dashboard;

  @override
  Future<PhotoDashboard> build() async => dashboard;
}
