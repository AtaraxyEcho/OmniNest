import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_series_detail_page.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';
import 'package:omninest/features/video/video_dashboard.dart';

import 'desktop_test_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final series = MovieSeries(
    id: 's-1',
    title: 'The Quiet Coast',
    metadataStatus: 'MATCHED',
    metadata: const {},
    firstAirDate: DateTime(2024),
    overview: 'A coast guard traces a summer of missing lights.',
    seriesType: 'SERIES',
    rating: 8.1,
    genres: const ['Drama'],
  );
  final detail = MovieSeriesDetail(
    series: series,
    seasons: const [],
    cast: const [],
    crew: const [],
  );

  Future<void> pumpSeries(WidgetTester tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          movieSeriesDetailProvider.overrideWith((ref, id) async => detail),
          seriesFavoriteProvider.overrideWith((ref, id) async => false),
        ],
        child: wrapDesktop(const DesktopSeriesDetailPage(seriesId: 's-1')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('剧集详情在内容区渲染圆角英雄区与四个分页', (tester) async {
    await pumpSeries(tester);

    expect(find.text('The Quiet Coast'), findsWidgets);
    expect(find.text('Movies'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Episodes'), findsOneWidget);
    expect(find.text('Files'), findsOneWidget);
    expect(find.text('Subtitles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('剧集编辑抽屉提供与样例一致的手填字段', (tester) async {
    await pumpSeries(tester);

    await tester.ensureVisible(find.text('Edit details'));
    await tester.pump();
    await tester.tap(find.text('Edit details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    for (final label in const <String>[
      'Title',
      'Genre',
      'Year',
      'Runtime',
      'Rating',
      'Cast',
      'Poster image URL',
      'Synopsis',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('剧集列表优先显示单集标题，无单集标题时回退集数标签', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const season1 = MovieSeason(
      id: 'sn-1',
      seasonNumber: 1,
      title: 'Season 1',
      episodeCount: 2,
    );
    const episodes = [
      MovieVideoItem(
        id: 'ep-1',
        fileNodeId: 'fn-1',
        mediaType: 'EPISODE',
        title: 'The Quiet Coast',
        episodeTitle: '初遇灵儿',
        seriesId: 's-1',
        seasonNumber: 1,
        episodeNumber: 1,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: {},
      ),
      MovieVideoItem(
        id: 'ep-2',
        fileNodeId: 'fn-2',
        mediaType: 'EPISODE',
        title: 'The Quiet Coast',
        seriesId: 's-1',
        seasonNumber: 1,
        episodeNumber: 2,
        metadataStatus: 'PENDING',
        nfoStatus: 'MISSING',
        updatedAt: null,
        metadata: {},
      ),
    ];
    final detailWithSeason = MovieSeriesDetail(
      series: series,
      seasons: const [season1],
      cast: const [],
      crew: const [],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          movieSeriesDetailProvider.overrideWith(
            (ref, id) async => detailWithSeason,
          ),
          seriesFavoriteProvider.overrideWith((ref, id) async => false),
          movieSeasonDetailProvider.overrideWith(
            (ref, key) async =>
                const MovieSeasonDetail(season: season1, episodes: episodes),
          ),
          movieSeriesEpisodesProvider.overrideWith((ref, id) async => episodes),
        ],
        child: wrapDesktop(const DesktopSeriesDetailPage(seriesId: 's-1')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.ensureVisible(find.text('Episodes'));
    await tester.tap(find.text('Episodes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('初遇灵儿'), findsOneWidget);
    expect(find.text('Episode 2'), findsOneWidget);
    expect(find.text('Season 1'), findsOneWidget);
    expect(find.text('Season 1 · Season 1'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('多季剧集去除重复季标题并支持概览直跳与意图默认选季', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const seasons = [
      MovieSeason(id: 'sn-0', seasonNumber: 0, title: '特别篇', episodeCount: 1),
      MovieSeason(id: 'sn-1', seasonNumber: 1, title: '第 1 季', episodeCount: 2),
      MovieSeason(id: 'sn-2', seasonNumber: 2, title: '第 2 季', episodeCount: 1),
    ];
    const epS1 = [
      MovieVideoItem(
        id: 'ep-s1-1',
        fileNodeId: 'fn-s1-1',
        mediaType: 'EPISODE',
        title: 'The Quiet Coast',
        episodeTitle: '第一季开篇',
        seriesId: 's-1',
        seasonNumber: 1,
        episodeNumber: 1,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: {},
      ),
    ];
    const epS2 = [
      MovieVideoItem(
        id: 'ep-s2-1',
        fileNodeId: 'fn-s2-1',
        mediaType: 'EPISODE',
        title: 'The Quiet Coast',
        episodeTitle: '第二季重逢',
        seriesId: 's-1',
        seasonNumber: 2,
        episodeNumber: 1,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: {},
      ),
    ];
    final multiSeasonDetail = MovieSeriesDetail(
      series: series,
      seasons: seasons,
      cast: const [],
      crew: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          movieSeriesDetailProvider.overrideWith(
            (ref, id) async => multiSeasonDetail,
          ),
          seriesFavoriteProvider.overrideWith((ref, id) async => false),
          seriesPlayIntentProvider.overrideWith(
            (ref, id) async => const SeriesPlayIntent(
              kind: SeriesPlayIntentKind.resume,
              videoItemId: 'ep-s2-1',
              seasonNumber: 2,
            ),
          ),
          movieSeasonDetailProvider.overrideWith((ref, key) async {
            return switch (key.seasonNumber) {
              2 => MovieSeasonDetail(season: seasons[2], episodes: epS2),
              _ => MovieSeasonDetail(season: seasons[1], episodes: epS1),
            };
          }),
          movieSeriesEpisodesProvider.overrideWith(
            (ref, id) async => [...epS1, ...epS2],
          ),
        ],
        child: wrapDesktop(const DesktopSeriesDetailPage(seriesId: 's-1')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 概览内已展示分季胶囊且无「Season 2 · 第 2 季」类重复标题。
    expect(find.text('Specials'), findsOneWidget);
    expect(find.text('Season 1'), findsOneWidget);
    expect(find.text('Season 2'), findsOneWidget);
    expect(find.text('Season 2 · 第 2 季'), findsNothing);

    // 切换到剧集栏目：自动跟随续播意图落到 Season 2，而非 Season 0 / Season 1。
    await tester.ensureVisible(find.text('Episodes'));
    await tester.tap(find.text('Episodes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('第二季重逢'), findsOneWidget);

    // 通过折叠季卡点击展开 Season 1，切换到 Files 再切回 Episodes 保持所选季。
    await tester.ensureVisible(find.text('Season 1'));
    await tester.pump();
    await tester.tap(find.text('Season 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('第一季开篇'), findsOneWidget);

    await tester.tap(find.text('Files'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.tap(find.text('Episodes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('第一季开篇'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('支持路由参数直达剧集栏目指定季并高亮单集', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const seasons = [
      MovieSeason(id: 'sn-1', seasonNumber: 1, title: '第 1 季', episodeCount: 1),
      MovieSeason(id: 'sn-2', seasonNumber: 2, title: '第 2 季', episodeCount: 1),
    ];
    const epS2 = [
      MovieVideoItem(
        id: 'ep-s2-1',
        fileNodeId: 'fn-s2-1',
        mediaType: 'EPISODE',
        title: 'The Quiet Coast',
        episodeTitle: '路由直达集',
        seriesId: 's-1',
        seasonNumber: 2,
        episodeNumber: 1,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: {},
      ),
    ];
    final multiSeasonDetail = MovieSeriesDetail(
      series: series,
      seasons: seasons,
      cast: const [],
      crew: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          movieSeriesDetailProvider.overrideWith(
            (ref, id) async => multiSeasonDetail,
          ),
          seriesFavoriteProvider.overrideWith((ref, id) async => false),
          movieSeasonDetailProvider.overrideWith(
            (ref, key) async =>
                MovieSeasonDetail(season: seasons[1], episodes: epS2),
          ),
          movieSeriesEpisodesProvider.overrideWith((ref, id) async => epS2),
        ],
        child: wrapDesktop(
          const DesktopSeriesDetailPage(
            seriesId: 's-1',
            initialTab: 'episodes',
            initialSeasonNumber: 2,
            initialEpisodeId: 'ep-s2-1',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('路由直达集'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('季卡片支持点击折叠与再次点击展开', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const seasons = [
      MovieSeason(id: 'sn-1', seasonNumber: 1, title: '第 1 季', episodeCount: 1),
      MovieSeason(id: 'sn-2', seasonNumber: 2, title: '第 2 季', episodeCount: 1),
    ];
    const epS2 = [
      MovieVideoItem(
        id: 'ep-s2-1',
        fileNodeId: 'fn-s2-1',
        mediaType: 'EPISODE',
        title: 'The Quiet Coast',
        episodeTitle: '折叠验证单集',
        seriesId: 's-1',
        seasonNumber: 2,
        episodeNumber: 1,
        metadataStatus: 'MATCHED',
        nfoStatus: 'DISABLED',
        updatedAt: null,
        metadata: {},
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          movieSeriesDetailProvider.overrideWith(
            (ref, id) async => MovieSeriesDetail(
              series: series,
              seasons: seasons,
              cast: const [],
              crew: const [],
            ),
          ),
          seriesFavoriteProvider.overrideWith((ref, id) async => false),
          movieSeasonDetailProvider.overrideWith(
            (ref, key) async =>
                MovieSeasonDetail(season: seasons[1], episodes: epS2),
          ),
          movieSeriesEpisodesProvider.overrideWith((ref, id) async => epS2),
        ],
        child: wrapDesktop(
          const DesktopSeriesDetailPage(
            seriesId: 's-1',
            initialTab: 'episodes',
            initialSeasonNumber: 2,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('折叠验证单集'), findsOneWidget);

    await tester.ensureVisible(find.text('Season 2'));
    await tester.pump();
    await tester.tap(find.text('Season 2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('折叠验证单集'), findsNothing);

    await tester.tap(find.text('Season 2'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('折叠验证单集'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
