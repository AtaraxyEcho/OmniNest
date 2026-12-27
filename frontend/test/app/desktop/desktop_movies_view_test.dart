import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/pages/desktop_movies_page.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/features/video/domain/movie_models.dart'
    show MovieStats;
import 'package:omninest/features/video/video_dashboard.dart';

import 'desktop_test_harness.dart';

/// 收藏与历史来自影视中心状态；只覆盖 build，动作仍用真实实现。
class _SeededMovieCenter extends MovieCenterController {
  _SeededMovieCenter(this.seed);

  final MovieCenterState seed;

  @override
  Future<MovieCenterState> build() async => seed;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpMovies(
    WidgetTester tester, {
    bool empty = false,
    DesktopMoviesTab tab = DesktopMoviesTab.forYou,
    List<Override> extra = const <Override>[],
  }) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final overrides = desktopSeedOverrides(empty: empty);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...overrides, ...extra],
        child: wrapDesktop(DesktopMoviesPage(initialTab: tab)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('影院轮播、分页、排序与轨道都读真实门面数据', (tester) async {
    await pumpMovies(tester);

    // 影院首帧：眉标、衬线片名、元信息与两个动作。分辨率徽标随源字段
    // 回落到编码名，种子没有 resolutionWidth，这里不锁它的具体文案。
    // 原型 `Movies.tsx:52`：有进度时眉标换成 Continue · N% · N min left。
    expect(find.textContaining('CONTINUE WATCHING · 36%'), findsWidgets);
    expect(find.text('Aperture'), findsWidgets);
    expect(find.textContaining('★ 8.4'), findsWidgets);
    expect(find.text('Resume'), findsWidgets);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('HD'), findsWidgets);

    // 页头计数来自 stats/continueWatching，而不是写死（去除了眉标改为内联数字）。
    // 影视主页页头合计电影（128）与系列（24）总数（152），确保纯剧集库不误报 0。
    expect(find.text('152'), findsWidgets);

    // 主导航分段与精选轨道。
    expect(find.text('For you'), findsWidgets);
    expect(find.text('Collections'), findsWidgets);
    expect(find.text('Continue watching'), findsWidgets);

    // 继续观看轨道：进度百分比来自真实进度。
    expect(find.textContaining('36%'), findsWidgets);
  });

  testWidgets('切到影视分页后收起轮播并展示搜索、排序与类型筛选栏', (tester) async {
    await pumpMovies(tester, tab: DesktopMoviesTab.movies);

    expect(find.text('Aperture'), findsWidgets);
    // 切离精选后收起影院轮播，展示片库搜索与排序下拉。
    expect(find.text('Continue watching'), findsNothing);
    expect(find.text('Recent'), findsOneWidget);
  });

  testWidgets('收藏分页读影视中心的收藏列表', (tester) async {
    await pumpMovies(
      tester,
      tab: DesktopMoviesTab.favorites,
      extra: [
        movieCenterControllerProvider.overrideWith(
          () => _SeededMovieCenter(
            MovieCenterState(
              dashboard: seededMovieDashboard,
              movies: const [],
              recentItems: const [],
              continueWatching: const [],
              favoriteItems: [seededMovie],
              watchHistory: const [],
              collections: const [],
              tasks: const [],
            ),
          ),
        ),
      ],
    );

    expect(find.text('Aperture'), findsWidgets);
  });

  testWidgets('历史分页给出上次观看与进度', (tester) async {
    await pumpMovies(
      tester,
      tab: DesktopMoviesTab.history,
      extra: [
        movieCenterControllerProvider.overrideWith(
          () => _SeededMovieCenter(
            MovieCenterState(
              dashboard: seededMovieDashboard,
              movies: const [],
              recentItems: const [],
              continueWatching: const [],
              favoriteItems: const [],
              watchHistory: [
                MovieWatchHistory(
                  id: 'h-1',
                  videoItemId: 'v-1',
                  title: 'Aperture',
                  positionSeconds: 2280,
                  durationSeconds: 6360,
                  completed: false,
                  playedAt: DateTime(2026, 11, 14, 9, 30),
                ),
              ],
              collections: const [],
              tasks: const [],
            ),
          ),
        ),
      ],
    );

    expect(find.text('Aperture'), findsWidgets);
    expect(find.byTooltip('For you'), findsOneWidget);
  });

  testWidgets('空库时落到空态而不是空白页', (tester) async {
    await pumpMovies(tester, empty: true, tab: DesktopMoviesTab.movies);

    expect(find.text('Nothing to watch yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('查询参数映射到桌面分页', () {
    expect(desktopMoviesTabFromSection('history'), DesktopMoviesTab.history);
    expect(
      desktopMoviesTabFromSection('favorites'),
      DesktopMoviesTab.favorites,
    );
    expect(
      desktopMoviesTabFromSection('watchlist'),
      DesktopMoviesTab.watchlist,
    );
    expect(desktopMoviesTabFromSection('series'), DesktopMoviesTab.series);
    expect(desktopMoviesTabFromSection('anime'), DesktopMoviesTab.anime);
    expect(desktopMoviesTabFromSection('library'), DesktopMoviesTab.movies);
    expect(desktopMoviesTabFromSection(null), DesktopMoviesTab.forYou);
  });

  test('Seg 档位与样例七档一致，不含 Continue watching', () {
    expect(desktopMoviesSegTabs, <DesktopMoviesTab>[
      DesktopMoviesTab.forYou,
      DesktopMoviesTab.movies,
      DesktopMoviesTab.series,
      DesktopMoviesTab.anime,
      DesktopMoviesTab.favorites,
      DesktopMoviesTab.watchlist,
      DesktopMoviesTab.history,
    ]);
  });

  testWidgets('待看清单分档有独立空态', (tester) async {
    await pumpMovies(tester, tab: DesktopMoviesTab.watchlist);

    expect(find.text('Watchlist'), findsWidgets);
    expect(find.text('Your watchlist is empty'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('纯剧集库在电影分页不平铺分集卡片，Hero 与系列分页正常展示', (tester) async {
    final seriesOnlyCenter = MovieCenterState(
      dashboard: const MovieDashboard(
        stats: MovieStats(
          movieCount: 0,
          episodeCount: 3,
          seriesCount: 1,
          scrapeFailedCount: 0,
          continueWatchingCount: 0,
        ),
        recentlyAdded: [],
        continueWatching: [],
        series: [],
        itemsAddedToday: 0,
      ),
      movies: [
        for (var i = 1; i <= 3; i++)
          MovieVideoItem(
            id: 'ep-$i',
            fileNodeId: 'f-$i',
            mediaType: 'EPISODE',
            title: '仙剑奇侠传',
            seriesId: 's-1',
            seasonNumber: 1,
            episodeNumber: i,
            metadataStatus: 'PENDING',
            nfoStatus: 'MISSING',
            updatedAt: null,
            metadata: const {},
          ),
      ],
      tvSeries: const [
        MovieSeries(
          id: 's-1',
          title: '仙剑奇侠传',
          metadataStatus: 'PENDING',
          metadata: {},
        ),
      ],
      recentItems: const [],
      continueWatching: const [],
      favoriteItems: const [],
      watchHistory: const [],
      collections: const [],
      tasks: const [],
      loadedSections: const {MovieSection.tvShows, MovieSection.collections},
    );
    final overrides = <Override>[
      movieCenterControllerProvider.overrideWith(
        () => _SeededMovieCenter(seriesOnlyCenter),
      ),
    ];

    await pumpMovies(
      tester,
      empty: true,
      tab: DesktopMoviesTab.movies,
      extra: overrides,
    );
    expect(find.text('0'), findsWidgets);
    expect(find.text('Nothing to watch yet'), findsOneWidget);
    expect(find.text('Your library is empty'), findsNothing);
    expect(tester.takeException(), isNull);

    await pumpMovies(
      tester,
      empty: true,
      tab: DesktopMoviesTab.series,
      extra: overrides,
    );
    expect(find.text('仙剑奇侠传'), findsWidgets);
    expect(find.text('No TV shows yet'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('历史分页展示分集季集标签', (tester) async {
    await pumpMovies(
      tester,
      tab: DesktopMoviesTab.history,
      extra: [
        movieCenterControllerProvider.overrideWith(
          () => _SeededMovieCenter(
            MovieCenterState(
              dashboard: seededMovieDashboard,
              movies: const [],
              recentItems: const [],
              continueWatching: const [],
              favoriteItems: const [],
              watchHistory: [
                MovieWatchHistory(
                  id: 'h-ep',
                  videoItemId: 'v-ep-3',
                  title: '仙剑奇侠传',
                  mediaType: 'EPISODE',
                  seriesId: 's-1',
                  seasonNumber: 1,
                  episodeNumber: 3,
                  positionSeconds: 600,
                  durationSeconds: 2400,
                  completed: false,
                  playedAt: DateTime(2026, 11, 20, 21, 0),
                ),
              ],
              collections: const [],
              tasks: const [],
              loadedSections: const {MovieSection.history},
            ),
          ),
        ),
      ],
    );

    expect(find.text('仙剑奇侠传'), findsWidgets);
    expect(find.textContaining('S1E3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('为你推荐 ↔ 电影 ↔ 收藏切换保留主分段实例且个人清单不误高亮为你推荐', (tester) async {
    await pumpMovies(tester);

    final segFinder = find.byType(DesktopSeg<DesktopMoviesTab>);
    expect(segFinder, findsOneWidget);
    final initialState = tester.state(segFinder);
    expect(
      tester.widget<DesktopSeg<DesktopMoviesTab>>(segFinder).value,
      DesktopMoviesTab.forYou,
    );

    // 切到电影页：不卸载重建主分段，滑块平滑切到 movies。
    await tester.tap(
      find.descendant(of: segFinder, matching: find.text('Films')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(identical(tester.state(segFinder), initialState), isTrue);
    expect(
      tester.widget<DesktopSeg<DesktopMoviesTab>>(segFinder).value,
      DesktopMoviesTab.movies,
    );

    // 切到个人收藏：主分段取消选中（value == null），避免双高亮。
    await tester.tap(find.text('Favorites').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(identical(tester.state(segFinder), initialState), isTrue);
    expect(
      tester.widget<DesktopSeg<DesktopMoviesTab>>(segFinder).value,
      isNull,
    );

    // 点主分段「For you」：能准确切回为你推荐并重新点亮。
    await tester.tap(
      find.descendant(of: segFinder, matching: find.text('For you')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(identical(tester.state(segFinder), initialState), isTrue);
    expect(
      tester.widget<DesktopSeg<DesktopMoviesTab>>(segFinder).value,
      DesktopMoviesTab.forYou,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('为你推荐下滑后点查看全部切入电影页：滚动位即刻归零且不重挂滚动容器', (tester) async {
    await pumpMovies(tester);

    final scrollableFinder = find.byType(Scrollable).first;
    final scrollableState = tester.state<ScrollableState>(scrollableFinder);
    scrollableState.position.jumpTo(320);
    await tester.pump();
    expect(scrollableState.position.pixels, greaterThan(100));

    final seeAllFilms = find.text('See all (1)').first;
    await tester.ensureVisible(seeAllFilms);
    await tester.pump();
    await tester.tap(seeAllFilms);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      identical(
        tester.state<ScrollableState>(scrollableFinder),
        scrollableState,
      ),
      isTrue,
    );
    expect(scrollableState.position.pixels, 0.0);
    expect(
      tester
          .widget<DesktopSeg<DesktopMoviesTab>>(
            find.byType(DesktopSeg<DesktopMoviesTab>),
          )
          .value,
      DesktopMoviesTab.movies,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('电影频道无横幅，展示多维筛选矩阵、行内排序与双视图切换，并支持折叠筛选', (tester) async {
    await pumpMovies(tester, tab: DesktopMoviesTab.movies);

    // 确认无冗余横幅，展示结构化筛选矩阵（状态 / 类型 / 年份）与行内排序。
    expect(find.text('Spotlight · Feature films'), findsNothing);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Genre'), findsOneWidget);
    expect(find.text('Year'), findsOneWidget);
    expect(find.text('Unwatched'), findsOneWidget);
    expect(find.text('Watched'), findsOneWidget);
    expect(find.text('8+ Rated'), findsOneWidget);
    expect(find.text('4K UHD'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Rating'), findsOneWidget);

    // 切换到剧照宽卡视图，无布局异常。
    await tester.tap(find.byTooltip('Showcase'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.text('Aperture'), findsWidgets);

    // 激活「8+ Rated」筛选：计数角标出现，一键清除可复位。
    await tester.tap(find.text('8+ Rated'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.text('Filters · 1'), findsOneWidget);
    expect(find.text('Aperture'), findsWidgets);

    // 折叠筛选矩阵：状态行收起，再点击重新展开。
    await tester.tap(find.text('Filters · 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Status'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
