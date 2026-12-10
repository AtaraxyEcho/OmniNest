import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart';
import 'package:omninest/features/video/domain/series_play_target.dart';
import 'package:omninest/features/video/presentation/pages/series_detail_page.dart';

/// 原型 `SeriesDetail` 的 `mx-view` / `mx-ranges` / `mx-epgrid`：
/// 超过 10 集才出现列表↔网格切换，列表态按 10 集一页出页签，网格态不分页。
void main() {
  testWidgets('超过 10 集时出现列表↔网格切换与分页页签', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host());
    await tester.pumpAndSettle();

    // 列表态：页签「1–10」「11–12」两页，当前页只渲染 10 行。
    // 「第 1 集」同时出现在「接下来看」卡里，所以按出现次数断言。
    expect(find.text('1–10'), findsOneWidget);
    expect(find.text('11–12'), findsOneWidget);
    expect(find.text('第 1 集'), findsNWidgets(2));
    expect(find.text('第 11 集'), findsNothing);

    // 原型 `.mx-ranges { margin: 12px -20px 0; padding: 0 20px }`：行盒每侧宽出
    // 一个页边距出血到屏幕边；祖先 `.mx-collapse > div { overflow: hidden }` 再裁掉。
    final rangesScroll =
        find
            .ancestor(
              of: find.text('1–10'),
              matching: find.byType(SingleChildScrollView),
            )
            .first;
    final rangesRect = tester.getRect(rangesScroll);
    expect(rangesRect.left, lessThanOrEqualTo(2));
    expect(rangesRect.right, greaterThanOrEqualTo(388));
    // 页签与列表行都贴着页面内容带左缘（原型 `.mx-ep-main { padding: 11px 0 }`
    // 没有水平内衬，卡片也已去掉）：页签容器左缘 = 20，列表行标题左缘 = 20+104+12。
    expect(tester.getRect(find.text('1–10')).left - 13, closeTo(20, 1.5));
    expect(tester.getRect(find.text('第 1 集').last).left, closeTo(136, 1.5));

    // 切到第二页：列表行只剩 11、12 两集。
    await tester.tap(find.text('11–12'));
    await tester.pumpAndSettle();
    expect(find.text('第 11 集'), findsOneWidget);
    expect(find.text('第 1 集'), findsOneWidget);
    expect(find.text('第 5 集'), findsNothing);

    // 切到网格态：页签消失，12 集全部以集号出现。
    final gridButton = find.byWidgetPredicate(
      (widget) => widget is OmniIcon && widget.icon == OmniIcons.grid,
    );
    expect(gridButton, findsOneWidget);
    await tester.tap(gridButton);
    await tester.pumpAndSettle();
    expect(find.text('1–10'), findsNothing);
    expect(find.text('11–12'), findsNothing);
    for (var index = 1; index <= 12; index++) {
      expect(find.text('$index'), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('不超过 10 集时不出现切换与页签', (tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(episodeCount: 4));
    await tester.pumpAndSettle();

    expect(find.text('1–10'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is OmniIcon && widget.icon == OmniIcons.grid,
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

Widget _host({int episodeCount = 12}) {
  final episodes = <MovieVideoItem>[
    for (var index = 1; index <= episodeCount; index++)
      MovieVideoItem(
        id: 'ep-$index',
        fileNodeId: 'file-$index',
        mediaType: 'EPISODE',
        title: '第 $index 集',
        metadataStatus: 'READY',
        nfoStatus: 'READY',
        updatedAt: DateTime(2026, 1, index),
        metadata: const <String, dynamic>{},
        seriesId: 'series-1',
        seasonNumber: 1,
        episodeNumber: index,
      ),
  ];
  return ProviderScope(
    overrides: [
      movieSeriesDetailProvider(
        'series-1',
      ).overrideWith((ref) async => _detail),
      seriesFavoriteProvider('series-1').overrideWith((ref) async => false),
      seriesPlayIntentProvider('series-1').overrideWith(
        (ref) async => const SeriesPlayIntent(kind: SeriesPlayIntentKind.first),
      ),
      movieSeriesEpisodesProvider(
        'series-1',
      ).overrideWith((ref) async => episodes),
      movieSeriesHistoryProvider(
        'series-1',
      ).overrideWith((ref) async => const <MovieWatchHistory>[]),
      movieSeasonDetailProvider(
        const SeasonKey(seriesId: 'series-1', seasonNumber: 1),
      ).overrideWith(
        (ref) async => MovieSeasonDetail(season: _season, episodes: episodes),
      ),
      authSessionProvider.overrideWith(() => _AdminSessionNotifier()),
    ],
    child: MaterialApp(
      theme: ThemeData.dark(),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      home: const SeriesDetailPage(seriesId: 'series-1'),
    ),
  );
}

final MovieSeries _series = MovieSeries(
  id: 'series-1',
  title: '长剧集',
  metadataStatus: 'MATCHED',
  overview: '简介',
  metadata: const <String, dynamic>{},
);

final MovieSeason _season = MovieSeason(
  id: 'season-1',
  seasonNumber: 1,
  episodeCount: 12,
);

final MovieSeriesDetail _detail = MovieSeriesDetail(
  series: _series,
  seasons: [_season],
  cast: const [],
  crew: const [],
);

class _AdminSessionNotifier extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(
    user: UserProfile(
      id: 'user-1',
      username: 'admin',
      role: 'ADMIN',
      permissions: const <String>{'media:write'},
    ),
  );
}
