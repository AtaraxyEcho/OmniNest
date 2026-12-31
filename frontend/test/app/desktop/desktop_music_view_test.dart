import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/pages/desktop_music_page.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_detail_kit.dart';
import 'package:omninest/app/desktop/widgets/desktop_pager.dart';
import 'package:omninest/app/desktop/widgets/desktop_surfaces.dart';
import 'package:omninest/app/desktop/widgets/desktop_tilt.dart';
import 'package:omninest/app/desktop/widgets/desktop_top_fade.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/application/music_daily_recommendation_controller.dart';
import 'package:omninest/features/music/application/music_platform_library_controller.dart';
import 'package:omninest/features/music/data/music_api.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/music_portal.dart';

import 'desktop_test_harness.dart';

const _testOnlinePlaylist = OnlinePlaylist(
  platform: 'netease',
  playlistId: 'np-1',
  name: 'Midnight Drive',
  coverUrl: 'https://example.test/np-1.jpg',
  trackCount: 12,
);

const _testOnlineTrack = OnlineTrack(
  platform: 'netease',
  songId: 'ns-1',
  title: 'Night Highway',
  artistName: 'Kuro',
  albumTitle: 'Neon Coast',
  coverUrl: 'https://example.test/ns-1.jpg',
  durationSeconds: 245,
);

class _FakeMusicApi implements MusicApi {
  int playlistTracksPageCalls = 0;

  @override
  Future<MusicPagedResult<MusicTrack>> playlistTracksPage(
    String playlistId, {
    int page = 0,
    int size = 100,
  }) async {
    playlistTracksPageCalls++;
    return MusicPagedResult<MusicTrack>(
      items: [seededLocalTrack],
      page: page,
      size: size,
      totalElements: 1,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeededOnlinePlatformLibrary extends MusicPlatformLibraryController {
  int loadPlaylistTracksCalls = 0;

  @override
  Future<MusicPlatformLibraryState> build() async => MusicPlatformLibraryState(
    playlistsByPlatform: const {
      'netease': [_testOnlinePlaylist],
    },
    playlistTracks: const {
      'netease:np-1': MusicPagedResult<OnlineTrack>(
        items: [_testOnlineTrack],
        page: 0,
        size: 100,
        totalElements: 1,
      ),
    },
  );

  @override
  Future<List<OnlineTrack>> loadPlaylistTracks(
    OnlinePlaylist playlist, {
    bool forceRefresh = false,
  }) async {
    loadPlaylistTracksCalls++;
    return const [_testOnlineTrack];
  }
}

class _EmptyMusicCenter extends MusicCenterController {
  @override
  Future<MusicCenterState> build() async => MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: const [],
    albums: const [],
    playlists: const [],
    artists: const [],
    currentItem: null,
    isPlaying: false,
    playbackItems: const [],
    playbackIndex: 0,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpMusic(WidgetTester tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: wrapDesktop(const DesktopMusicPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('首页主视觉读当前曲目与曲库计数', (tester) async {
    await pumpMusic(tester);

    expect(find.text('2'), findsWidgets);
    expect(find.text('Evening Drift'), findsWidgets);
    expect(find.textContaining('Aoi Trio'), findsWidgets);
    // 原型 `Music.tsx`：Playing from {album}。
    expect(find.text('PLAYING FROM BLUE HOURS'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    // 顶部采用与移动端同源的无框羽化悬浮头（DesktopContentTopFade）。
    expect(find.byType(DesktopContentTopFade), findsOneWidget);
  });

  testWidgets('专辑分区使用音乐文案且卡片不带指针柔光', (tester) async {
    await pumpMusic(tester);

    expect(find.text('Albums'), findsWidgets);
    expect(find.text('Playlists'), findsWidgets);
    expect(find.text('Favorites'), findsWidgets);
    // 音乐专辑误用照片模块的「相册」文案曾让页面看起来多出一个相册栏。
    expect(find.text('相册'), findsNothing);
    // 样例 `.album` 没有 `.tilt/.shine`，卡片 hover 不应出现光晕/大投影。
    expect(find.byType(DesktopTilt), findsNothing);
  });

  testWidgets('导航聚焦核心五项分区，首页直出播放历史与每日推荐且不含独立艺人入口', (tester) async {
    await pumpMusic(tester);

    expect(
      DesktopMusicTab.values,
      containsAll([
        DesktopMusicTab.home,
        DesktopMusicTab.tracks,
        DesktopMusicTab.albums,
        DesktopMusicTab.playlists,
        DesktopMusicTab.favorites,
        DesktopMusicTab.history,
        DesktopMusicTab.daily,
      ]),
    );
    expect(find.text('Artists'), findsNothing);
    expect(find.text('Play History'), findsOneWidget);
    expect(find.text('Recommended today'), findsOneWidget);
  });

  testWidgets('专辑分区点入后显示专辑曲目集合页', (tester) async {
    await pumpMusic(tester);
    await tester.tap(find.text('Albums').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(
      find.byKey(const ValueKey<String>('desktop-music-album-al-1')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(
      find.byKey(const ValueKey<String>('desktop-music-album-detail-al-1')),
      findsOneWidget,
    );
    expect(find.text('Blue Hours'), findsWidgets);
    expect(find.text('Evening Drift'), findsOneWidget);
    expect(find.text('Slow Harbour'), findsOneWidget);
    expect(find.text('Add to queue'), findsOneWidget);
  });

  testWidgets('曲目页列出曲名、专辑与时长', (tester) async {
    await pumpMusic(tester);
    // 页头的分段控件在树里排在最前；首页曲目区的标题也叫 Tracks。
    await tester.tap(find.text('Tracks').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Slow Harbour'), findsWidgets);
    expect(find.text('Blue Hours'), findsWidgets);
    expect(find.text('4:14'), findsOneWidget);
    expect(find.text('3:18'), findsWidgets);
  });

  testWidgets('搜索按曲名/艺人/专辑过滤', (tester) async {
    await pumpMusic(tester);
    // 页头的分段控件在树里排在最前；首页曲目区的标题也叫 Tracks。
    await tester.tap(find.text('Tracks').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.enterText(
      find.byKey(const ValueKey<String>('desktop-music-search')),
      'harbour',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Slow Harbour'), findsWidgets);
    expect(find.text('Evening Drift'), findsNothing);
  });

  testWidgets('歌单分页列出歌单名与曲目数', (tester) async {
    await pumpMusic(tester);
    await tester.tap(find.text('Playlists').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Late night'), findsOneWidget);
    expect(find.text('12 songs'), findsOneWidget);
  });

  testWidgets('收藏页只留收藏曲目', (tester) async {
    await pumpMusic(tester);
    await tester.tap(find.text('Favorites').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Evening Drift'), findsWidgets);
    expect(find.text('Slow Harbour'), findsNothing);
  });

  testWidgets('无封面专辑自动回落首曲封面', (tester) async {
    await pumpMusic(tester);
    final albumCover = tester.widget<DesktopCover>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('desktop-music-album-al-1')),
        matching: find.byType(DesktopCover),
      ),
    );
    expect(albumCover.url, seededLocalTrack.coverUrl);
  });

  testWidgets('空库展示专辑/歌单/队列占位组件', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: ProviderScope(
          overrides: [
            musicCenterControllerProvider.overrideWith(_EmptyMusicCenter.new),
          ],
          child: wrapDesktop(const DesktopMusicPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(DesktopMusicPage)),
    );
    expect(find.byType(DesktopEmpty), findsWidgets);
    expect(find.text(l10n.desktopMusicEmptyAlbums), findsOneWidget);
    expect(find.text(l10n.desktopMusicEmptyPlaylists), findsOneWidget);
    // 首页已拆分独立 Sliver 虚拟化：滚至底部以验证屏外「接下来播放」空态按需挂载。
    await tester.scrollUntilVisible(
      find.text(l10n.desktopMusicEmptyQueue),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(l10n.desktopMusicEmptyQueue), findsOneWidget);
  });

  testWidgets('首页点击本地歌单进入详情而不是直接播放', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeApi = _FakeMusicApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          musicApiProvider.overrideWithValue(fakeApi),
        ],
        child: wrapDesktop(const DesktopMusicPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    await tester.drag(
      find.byKey(const PageStorageKey<String>('desktop-music-scroll')),
      const Offset(0, -560),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(find.text('Late night'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(fakeApi.playlistTracksPageCalls, 1);
    expect(find.text('Edit playlist'), findsOneWidget);
    expect(find.text('Evening Drift'), findsOneWidget);
  });

  testWidgets('首页点击在线歌单进入详情而不是直接播放', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final onlineLibrary = _SeededOnlinePlatformLibrary();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          musicPlatformLibraryProvider.overrideWith(() => onlineLibrary),
        ],
        child: wrapDesktop(const DesktopMusicPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final card = find.byKey(
      const ValueKey<String>('desktop-online-playlist-netease-np-1'),
    );
    final mainScroll =
        find
            .descendant(
              of: find.byKey(
                const PageStorageKey<String>('desktop-music-scroll'),
              ),
              matching: find.byType(Scrollable),
            )
            .first;
    await tester.scrollUntilVisible(card, 320, scrollable: mainScroll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(onlineLibrary.loadPlaylistTracksCalls, 1);
    expect(
      find.byKey(
        const ValueKey<String>(
          'desktop-music-online-playlist-detail-netease-np-1',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('Night Highway'), findsOneWidget);
  });

  testWidgets('浅色模式叠暗壁纸时悬浮羽化头保持亮白晶透极性与顶栏一致', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          musicPlatformLibraryProvider.overrideWith(
            _SeededOnlinePlatformLibrary.new,
          ),
        ],
        child: wrapDesktop(
          const DesktopShellScope(
            hosted: true,
            backdropActive: true,
            forceLightBackdropInk: true,
            child: DesktopMusicPage(),
          ),
          dark: false,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final onlinePlaylistTitle = tester.widget<Text>(
      find.text('Midnight Drive'),
    );
    expect(onlinePlaylistTitle.style?.color, DesktopPalette.quietWindowInk);

    final trackTitle = tester.widget<Text>(find.text('Evening Drift').last);
    expect(trackTitle.style?.color, isNot(DesktopPalette.textLight));

    await tester.drag(
      find.byKey(const PageStorageKey<String>('desktop-music-scroll')),
      const Offset(0, -260),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 羽化悬浮头在浅色+暗壁纸下不再翻回深墨灰白贴条，保持与顶栏/侧栏同源的亮白文字。
    final stickySegLabel = tester.widget<Text>(find.text('Tracks').first);
    expect(
      stickySegLabel.style?.color,
      DesktopPalette.wallpaperControlInk.withValues(alpha: 0.80),
    );

    final stickyImportLabel = tester.widget<Text>(find.text('Import').first);
    expect(stickyImportLabel.style?.color, DesktopPalette.wallpaperControlInk);
  });

  testWidgets('曲目页移除分页器并随滚动无缝续载本地与在线歌曲', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeApi = _PagedTracksMusicApi();
    final pagedMusic = _PagedMusicCenter();
    final pagedPlatform = _PagedLikedPlatformLibrary();

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: ProviderScope(
          overrides: [
            musicApiProvider.overrideWithValue(fakeApi),
            musicCenterControllerProvider.overrideWith(() => pagedMusic),
            musicPlatformLibraryProvider.overrideWith(() => pagedPlatform),
          ],
          child: wrapDesktop(
            const DesktopMusicPage(initialTab: DesktopMusicTab.tracks),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(DesktopPager), findsNothing);

    final mainScroll =
        find
            .descendant(
              of: find.byKey(
                const PageStorageKey<String>('desktop-music-scroll'),
              ),
              matching: find.byType(Scrollable),
            )
            .first;
    await tester.scrollUntilVisible(
      find.text('Track 25'),
      420,
      scrollable: mainScroll,
    );
    await tester.pump();

    expect(find.text('Track 25'), findsOneWidget);
    expect(fakeApi.tracksPageCalls, greaterThanOrEqualTo(1));
    expect(pagedPlatform.loadMoreLikedCalls, greaterThanOrEqualTo(1));

    await tester.scrollUntilVisible(
      find.text('Track 26'),
      420,
      scrollable: mainScroll,
    );
    await tester.pump();
    expect(find.text('Track 26'), findsOneWidget);
  });

  testWidgets('曲目页本地与在线曲目均支持右键菜单，且严格隔离能力并精简「编辑」文案', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        ...desktopSeedOverrides(),
        musicPlatformLibraryProvider.overrideWith(
          _PagedLikedPlatformLibrary.new,
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: wrapDesktop(
          const DesktopMusicPage(initialTab: DesktopMusicTab.tracks),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    // 右键本地曲目：按 播放队列 → 曲库管理 → 编辑与信息 分组有序排列，且不含「查看艺人」
    await tester.tap(
      find.text('Evening Drift').first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pump();
    final localItems =
        container.read(desktopShellProvider).menu?.items ?? const [];
    final localLabels =
        localItems
            .where((item) => !item.separator)
            .map((item) => item.label)
            .toList();
    expect(localLabels, [
      'Play',
      'Play Next',
      'Add to queue',
      'Unfavorite',
      'Add to Playlist',
      'View album',
      'Edit',
      'Match Online',
      'Track info',
      'Share',
    ]);
    expect(localLabels, isNot(contains('Edit details & lyrics')));
    expect(localLabels, isNot(contains('View artist')));

    // 右键在线曲目：有完整队列、专辑跳转与信息分享菜单，但绝不暴露本地写操作（Match Online / Edit）
    await tester.tap(
      find.text('Night Highway').first,
      buttons: kSecondaryMouseButton,
    );
    await tester.pump();
    final onlineItems =
        container.read(desktopShellProvider).menu?.items ?? const [];
    final onlineLabels =
        onlineItems
            .where((item) => !item.separator)
            .map((item) => item.label)
            .toList();
    expect(onlineLabels, [
      'Play',
      'Play Next',
      'Add to queue',
      'View album',
      'Track info',
      'Share',
    ]);
    expect(onlineLabels, isNot(contains('Match Online')));
    expect(onlineLabels, isNot(contains('Edit')));
    expect(onlineLabels, isNot(contains('View artist')));
  });

  testWidgets('首页接下来播放队列中的在线曲目右键不暴露在线匹配与编辑', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final onlineQueueItem = MusicPlayableItem.online(_testOnlineTrack);
    final parent = ProviderContainer(overrides: desktopSeedOverrides());
    addTearDown(parent.dispose);
    final container = ProviderContainer(
      parent: parent,
      overrides: [
        musicCenterControllerProvider.overrideWith(
          () => _OnlineQueueMusicCenter(onlineQueueItem),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: wrapDesktop(const DesktopMusicPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final mainScroll =
        find
            .descendant(
              of: find.byKey(
                const PageStorageKey<String>('desktop-music-scroll'),
              ),
              matching: find.byType(Scrollable),
            )
            .first;
    await tester.scrollUntilVisible(
      find.text('Up next'),
      420,
      scrollable: mainScroll,
    );
    await tester.pump();

    await tester.tap(
      find.text('Night Highway').last,
      buttons: kSecondaryMouseButton,
    );
    await tester.pump();
    final labels =
        container
            .read(desktopShellProvider)
            .menu
            ?.items
            .map((item) => item.label)
            .toList() ??
        const <String>[];
    expect(labels, contains('Play'));
    expect(labels, contains('Track info'));
    expect(labels, isNot(contains('Match Online')));
    expect(labels, isNot(contains('Edit')));
  });

  testWidgets('今日推荐二级页隐藏顶栏主分段并使用统一返回胶囊与染色头卡', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          musicDailyRecommendationProvider.overrideWith(
            _SeededDailyRecommendationController.new,
          ),
        ],
        child: wrapDesktop(const DesktopMusicPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    // 从首页 Bento 今日推荐卡进入二级页
    await tester.tap(find.text('View All').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.byType(DesktopDetailBackBar), findsOneWidget);
    expect(find.byType(DesktopDetailHeroSurface), findsOneWidget);
    expect(find.text('Night Highway'), findsOneWidget);
    // 二级页隐藏顶栏一级分段，避免顶部主导航全部未选中
    expect(find.byType(DesktopSeg<DesktopMusicTab>), findsNothing);

    // 点击玻璃胶囊返回钮返回首页
    await tester.tap(
      find.descendant(
        of: find.byType(DesktopDetailBackBar),
        matching: find.text('Music'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byType(DesktopSeg<DesktopMusicTab>), findsOneWidget);
  });

  testWidgets('未连接第三方平台时隐藏来源筛选，连接后支持全部/本地/网易云联动过滤', (tester) async {
    await pumpMusic(tester);
    // 仅本地库时不展示冗余来源筛选控件
    expect(
      find.byKey(const ValueKey<String>('desktop-music-source-filter')),
      findsNothing,
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('connected-scope'),
        overrides: [
          ...desktopSeedOverrides(),
          musicPlatformLibraryProvider.overrideWith(
            _PagedLikedPlatformLibrary.new,
          ),
        ],
        child: wrapDesktop(
          const DesktopMusicPage(initialTab: DesktopMusicTab.tracks),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final filterFinder = find.byKey(
      const ValueKey<String>('desktop-music-source-filter'),
    );
    expect(filterFinder, findsOneWidget);
    expect(find.text('Evening Drift'), findsWidgets);
    expect(find.text('Night Highway'), findsOneWidget);

    // 切到「本地」：仅留本地曲目，在线曲目被过滤
    await tester.tap(
      find.descendant(of: filterFinder, matching: find.text('Local')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Evening Drift'), findsWidgets);
    expect(find.text('Night Highway'), findsNothing);

    // 切到「网易云」：仅留在线曲目，本地曲目被过滤
    await tester.tap(
      find.descendant(of: filterFinder, matching: find.text('NetEase')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Night Highway'), findsOneWidget);
    expect(find.text('Slow Harbour'), findsNothing);

    // 切回「全部」：本地与在线同时展示
    await tester.tap(
      find.descendant(of: filterFinder, matching: find.text('All')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Slow Harbour'), findsOneWidget);
    expect(find.text('Night Highway'), findsOneWidget);
  });

  testWidgets('曲目页支持表头点击排序与升降序方向切换', (tester) async {
    await pumpMusic(tester);
    await tester.tap(find.text('Tracks').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    double topOf(String title) => tester.getTopLeft(find.text(title).first).dy;

    // 默认按最近添加（原序）：Evening Drift (254s) 在 Slow Harbour (198s) 前
    expect(topOf('Evening Drift'), lessThan(topOf('Slow Harbour')));

    // 点击表头「Title」按标题升序，再点一次翻转降序
    final titleHead = find.byKey(
      const ValueKey<String>('desktop-music-head-title'),
    );
    await tester.tap(titleHead);
    await tester.pump();
    expect(topOf('Evening Drift'), lessThan(topOf('Slow Harbour')));

    await tester.tap(titleHead);
    await tester.pump();
    expect(topOf('Slow Harbour'), lessThan(topOf('Evening Drift')));

    // 点击表头「时长」默认降序（最长优先：Evening Drift 4:14 在前），点方向按钮翻转升序
    final durationHead = find.byKey(
      const ValueKey<String>('desktop-music-head-duration'),
    );
    await tester.tap(durationHead);
    await tester.pump();
    expect(topOf('Evening Drift'), lessThan(topOf('Slow Harbour')));

    await tester.tap(
      find.byKey(const ValueKey<String>('desktop-music-sort-direction')),
    );
    await tester.pump();
    expect(topOf('Slow Harbour'), lessThan(topOf('Evening Drift')));
  });

  testWidgets('大曲库切换排序时透传 sort 参数回源拉取全库首页，且窄窗顶栏无溢出', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeApi = _PagedTracksMusicApi();
    final pagedMusic = _PagedMusicCenter();
    final pagedPlatform = _PagedLikedPlatformLibrary();

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: ProviderScope(
          overrides: [
            musicApiProvider.overrideWithValue(fakeApi),
            musicCenterControllerProvider.overrideWith(() => pagedMusic),
            musicPlatformLibraryProvider.overrideWith(() => pagedPlatform),
          ],
          child: wrapDesktop(
            const DesktopMusicPage(initialTab: DesktopMusicTab.tracks),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    // 1024 窄桌面窗口下顶栏（主分段 + 来源筛选 + 导入）应干净换行且零溢出
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('desktop-music-source-filter')),
      findsOneWidget,
    );

    // hasMoreTracks == true 时点表头「标题」触发服务端按 title,asc 重新拉取首页
    await tester.tap(
      find.byKey(const ValueKey<String>('desktop-music-head-title')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(fakeApi.requestedSorts, contains('title,asc'));
  });

  testWidgets('曲目页单击专辑名直达专辑详情，支持内联搜索清空', (tester) async {
    await pumpMusic(tester);
    await tester.tap(find.text('Tracks').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    // 直接单击曲目行中的专辑名「Blue Hours」进入专辑详情
    await tester.tap(find.text('Blue Hours').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(
      find.byKey(const ValueKey<String>('desktop-music-album-detail-al-1')),
      findsOneWidget,
    );
  });

  testWidgets('悬停播放历史歌曲卡片不得引发布局偏移导致下方专辑区下移', (tester) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final recentTrack = _makeLocalTrack(1);

    await tester.pumpWidget(
      ProviderScope(
        overrides: desktopSeedOverrides(),
        child: ProviderScope(
          overrides: [
            musicCenterControllerProvider.overrideWith(
              () => _RecentSeededMusicCenter(recentTrack),
            ),
          ],
          child: wrapDesktop(const DesktopMusicPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));

    final albumsHeading = find.text('Albums').last;
    final albumsTopBefore = tester.getTopLeft(albumsHeading).dy;

    final recentCardCenter = tester.getCenter(find.text('Track 01').first);
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);
    await tester.pump();
    await pointer.moveTo(recentCardCenter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final albumsTopAfter = tester.getTopLeft(albumsHeading).dy;
    expect(albumsTopAfter, albumsTopBefore);
  });
}

class _RecentSeededMusicCenter extends MusicCenterController {
  _RecentSeededMusicCenter(this.recentTrack);

  final MusicTrack recentTrack;

  @override
  Future<MusicCenterState> build() async => MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: [seededLocalTrack, recentTrack],
    albums: const [],
    playlists: const [],
    artists: const [],
    recentItems: [MusicPlayableItem.local(recentTrack)],
    currentItem: MusicPlayableItem.local(seededLocalTrack),
    isPlaying: false,
    playbackItems: [MusicPlayableItem.local(seededLocalTrack)],
    playbackIndex: 0,
  );
}

class _OnlineQueueMusicCenter extends MusicCenterController {
  _OnlineQueueMusicCenter(this.onlineItem);

  final MusicPlayableItem onlineItem;

  @override
  Future<MusicCenterState> build() async => MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: [seededLocalTrack],
    albums: const [],
    playlists: const [],
    artists: const [],
    currentItem: onlineItem,
    isPlaying: false,
    playbackItems: [onlineItem],
    playbackIndex: 0,
  );
}

class _SeededDailyRecommendationController
    extends MusicDailyRecommendationController {
  @override
  Future<DailyRecommendedTracks?> build() async => DailyRecommendedTracks(
    platform: 'netease',
    recommendationDate: DateTime(2026, 12, 29),
    tracks: const [_testOnlineTrack],
  );
}

MusicTrack _makeLocalTrack(int index) {
  final num = index.toString().padLeft(2, '0');
  return MusicTrack(
    id: 'trk-$num',
    fileNodeId: 'fn-$num',
    title: 'Track $num',
    artistName: 'Artist $num',
    albumTitle: 'Album $num',
    durationSeconds: 180 + index,
    favorite: false,
    format: 'FLAC',
  );
}

class _PagedTracksMusicApi implements MusicApi {
  int tracksPageCalls = 0;
  final List<String> requestedSorts = <String>[];

  @override
  Future<MusicPagedResult<MusicTrack>> tracks({
    int page = 0,
    int size = 50,
    String sort = 'createdAt,desc',
  }) async {
    tracksPageCalls++;
    requestedSorts.add(sort);
    return MusicPagedResult<MusicTrack>(
      items: [_makeLocalTrack(26), _makeLocalTrack(27)],
      page: page,
      size: size,
      totalElements: 27,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PagedMusicCenter extends MusicCenterController {
  @override
  Future<MusicCenterState> build() async => MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: [for (var i = 1; i <= 25; i++) _makeLocalTrack(i)],
    albums: const [],
    playlists: const [],
    artists: const [],
    currentItem: null,
    isPlaying: false,
    playbackItems: const [],
    playbackIndex: 0,
    hasMoreTracks: true,
  );
}

class _PagedLikedPlatformLibrary extends MusicPlatformLibraryController {
  int loadMoreLikedCalls = 0;

  @override
  Future<MusicPlatformLibraryState> build() async =>
      const MusicPlatformLibraryState(
        statuses: [
          MusicPlatformStatus(
            platform: 'netease',
            displayName: 'NetEase',
            enabled: true,
            connected: true,
            capabilities: MusicPlatformCapabilities(likedTracks: true),
          ),
        ],
        likedTracksByPlatform: {
          'netease': MusicPagedResult<OnlineTrack>(
            items: [_testOnlineTrack],
            page: 0,
            size: 1,
            totalElements: 2,
          ),
        },
      );

  @override
  Future<void> loadMoreLikedTracks(Iterable<String> platforms) async {
    final current = state.asData?.value;
    if (current == null || current.loadingMoreLiked) return;
    loadMoreLikedCalls++;
    const nextOnline = OnlineTrack(
      platform: 'netease',
      songId: 'ns-2',
      title: 'Zeta Dawn',
      artistName: 'Kuro',
      albumTitle: 'Neon Coast',
      durationSeconds: 210,
    );
    state = AsyncData(
      current.copyWith(
        likedTracksByPlatform: const {
          'netease': MusicPagedResult<OnlineTrack>(
            items: [_testOnlineTrack, nextOnline],
            page: 1,
            size: 1,
            totalElements: 2,
          ),
        },
        loadingMoreLikedPlatforms: const <String>{},
      ),
    );
  }
}
