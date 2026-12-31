import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/widgets/metadata_match_modal.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/data/music_api.dart';
import 'package:omninest/features/music/data/music_playback_queue_store.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_match_modal.dart';

const MusicTrack _sampleTrack = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: '03. 晴天 [FLAC]',
  artistName: 'Unknown Artist',
  albumTitle: 'Unknown Album',
  durationSeconds: 269,
  format: 'flac',
  bitrate: 980,
  sampleRate: 44100,
  favorite: false,
);

final MusicScrapeCandidate _itunesCandidate = MusicScrapeCandidate(
  provider: 'iTunes',
  externalId: '1001',
  title: '晴天',
  artistName: '周杰伦',
  albumTitle: '叶惠美',
  releaseDate: DateTime(2003, 7, 31),
  durationSeconds: 269,
  trackNumber: 3,
  discNumber: 1,
  coverUrl:
      'https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a/b/c/600x600bb.jpg',
  score: 96,
  genre: 'Mandopop',
);

final MusicScrapeCandidate _mbCandidate = MusicScrapeCandidate(
  provider: 'MusicBrainz',
  externalId: 'mb-rec-1',
  title: '晴天',
  artistName: '周杰伦',
  albumTitle: '叶惠美',
  releaseDate: DateTime(2003, 7, 31),
  durationSeconds: 270,
  trackNumber: 3,
  discNumber: 1,
  coverUrl: 'https://coverartarchive.org/release/rel-1/front-500',
  score: 88,
  genre: 'Pop',
);

class _MemoryMusicPlaybackQueueStore implements MusicPlaybackQueueStore {
  @override
  Future<MusicPlaybackQueueSnapshot?> load(String ownerId) async => null;

  @override
  Future<void> save(
    String ownerId,
    MusicPlaybackQueueSnapshot snapshot,
  ) async {}
}

class _FakeMatchMusicApi implements MusicApi {
  _FakeMatchMusicApi(this.candidates, {this.lyricsResult, this.searchError});

  final List<MusicScrapeCandidate> candidates;
  final MusicLyricsResult? lyricsResult;
  final Object? searchError;

  final List<({String? query, String? artist, String? provider})> searchCalls =
      [];
  final List<
    ({String? title, String? artist, String? album, int? durationSeconds})
  >
  lyricsCalls = [];
  final List<({Set<String>? fields, String? lyricsRaw, String provider})>
  applyCalls = [];
  final List<String> coverPreviewCalls = [];

  @override
  Future<MusicDashboard> dashboard() async => MusicDashboard.empty();

  @override
  Future<MusicPagedResult<MusicTrack>> tracks({
    int page = 0,
    int size = 100,
    String sort = 'title,asc',
  }) async => const MusicPagedResult<MusicTrack>(
    items: [_sampleTrack],
    page: 0,
    size: 100,
    totalElements: 1,
  );

  @override
  Future<MusicTrack> trackDetail(String trackId) async => _sampleTrack;

  @override
  Future<MusicPagedResult<MusicAlbum>> albums({
    int page = 0,
    int size = 100,
    String sort = 'updatedAt,desc',
  }) async => const MusicPagedResult<MusicAlbum>(items: []);

  @override
  Future<MusicPagedResult<MusicArtist>> artists({
    int page = 0,
    int size = 100,
    String sort = 'name,asc',
  }) async => const MusicPagedResult<MusicArtist>(items: []);

  @override
  Future<List<MusicPlaylist>> playlists() async => const [];

  @override
  Future<List<MusicRecentEntry>> recentItems() async => const [];

  @override
  Future<MusicTrack?> lastPlayed() async => null;

  @override
  Future<MusicPlaybackQueueSnapshot> playbackQueue() async =>
      const MusicPlaybackQueueSnapshot();

  @override
  Future<PlatformUserInfo?> platformInfo(String platform) async => null;

  @override
  Future<List<MusicScrapeCandidate>> scrapeCandidates(
    String trackId, {
    String? query,
    String? artist,
    String? provider,
  }) async {
    searchCalls.add((query: query, artist: artist, provider: provider));
    if (searchError != null) {
      throw searchError!;
    }
    if (provider != null && provider.isNotEmpty) {
      return candidates
          .where((c) => c.provider.toLowerCase() == provider.toLowerCase())
          .toList();
    }
    return candidates;
  }

  @override
  Future<Uint8List?> fetchScrapeCoverPreview(String url) async {
    coverPreviewCalls.add(url);
    return null;
  }

  @override
  Future<MusicLyricsResult?> searchLyrics(
    String trackId, {
    String? title,
    String? artist,
    String? album,
    int? durationSeconds,
  }) async {
    lyricsCalls.add((
      title: title,
      artist: artist,
      album: album,
      durationSeconds: durationSeconds,
    ));
    return lyricsResult;
  }

  @override
  Future<MusicTrack> applyScrapeCandidate(
    String trackId,
    MusicScrapeCandidate candidate, {
    Set<String>? fields,
    String? lyricsRaw,
  }) async {
    applyCalls.add((
      fields: fields,
      lyricsRaw: lyricsRaw,
      provider: candidate.provider,
    ));
    return _sampleTrack.copyWith(lyricsRaw: lyricsRaw);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(MetadataMatchProxiedImage.clearPreviewCache);

  test('defaultsFor 将 Unknown Artist/Album 视为缺失并保守保留已有标题', () {
    final selection = MusicScrapeFieldSelection.defaultsFor(
      _sampleTrack,
      _itunesCandidate,
      lyrics: const MusicLyricsResult(
        syncedLyrics: '[00:01.00] 故事的小黄花\n[00:05.00] 从出生那年就飘着',
      ),
    );
    expect(selection.cover, isTrue);
    expect(selection.title, isFalse);
    expect(selection.artist, isTrue);
    expect(selection.album, isTrue);
    expect(selection.releaseDate, isTrue);
    expect(selection.genre, isTrue);
    expect(selection.trackDisc, isTrue);
    expect(selection.lyrics, isTrue);
  });

  testWidgets('桌面端双栏工作台展示 iTunes/MusicBrainz 候选、异步加载 LRCLIB 同步歌词并按勾选字段应用', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = _FakeMatchMusicApi(
      [_itunesCandidate, _mbCandidate],
      lyricsResult: const MusicLyricsResult(
        syncedLyrics: '[00:01.00] 故事的小黄花\n[00:05.00] 从出生那年就飘着',
        trackName: '晴天',
        artistName: '周杰伦',
      ),
    );
    final container = ProviderContainer.test(
      overrides: [
        musicApiProvider.overrideWithValue(api),
        musicPlaybackQueueOwnerIdProvider.overrideWith((ref) async => 'user-a'),
        musicPlaybackQueueStoreProvider.overrideWithValue(
          _MemoryMusicPlaybackQueueStore(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(musicCenterControllerProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: [
              DesktopSkin.resolve(isDark: true, accent: DesktopAccent.sage),
            ],
          ),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const DesktopShellScope(
            hosted: true,
            child: Scaffold(
              body: Center(child: MusicMetadataMatchModal(track: _sampleTrack)),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    // 越过 LRCLIB 200ms 防抖计时器
    await tester.pump(const Duration(milliseconds: 260));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('在线匹配曲目'), findsOneWidget);
    expect(find.text('iTunes'), findsWidgets);
    expect(find.text('MusicBrainz'), findsWidgets);
    expect(api.lyricsCalls.length, 1);
    expect(api.lyricsCalls.first.durationSeconds, 269);

    // 滚动右侧检视器到底部以核对异步加载的 LRCLIB 同步歌词行
    await tester.scrollUntilVisible(
      find.textContaining('已匹配同步 LRC · 2 行'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('已匹配同步 LRC · 2 行'), findsOneWidget);

    // 切换提供方过滤到 MusicBrainz
    await tester.tap(find.text('MusicBrainz').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(api.searchCalls.last.provider, 'musicbrainz');

    // 应用当前已勾选的缺省字段（按钮应展示已选字段数）
    expect(find.text('应用所选 (7)'), findsOneWidget);
    await tester.tap(find.text('应用所选 (7)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(api.applyCalls, hasLength(1));
    expect(api.applyCalls.first.fields, contains('lyrics'));
    expect(api.applyCalls.first.fields, contains('artist'));
    expect(api.applyCalls.first.fields, isNot(contains('title')));
    expect(api.applyCalls.first.lyricsRaw, contains('故事的小黄花'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('手机端窄屏两步流：候选列表点选进入字段核对并支持返回候选', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = _FakeMatchMusicApi([_itunesCandidate]);
    final container = ProviderContainer.test(
      overrides: [
        musicApiProvider.overrideWithValue(api),
        musicPlaybackQueueOwnerIdProvider.overrideWith((ref) async => 'user-a'),
        musicPlaybackQueueStoreProvider.overrideWithValue(
          _MemoryMusicPlaybackQueueStore(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(musicCenterControllerProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: OmniNestTheme.from(AppThemePalette.dark),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const Scaffold(
            body: MusicMetadataMatchModal(track: _sampleTrack),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    expect(find.text('晴天'), findsOneWidget);
    await tester.tap(find.text('晴天'));
    await tester.pumpAndSettle();

    expect(find.text('返回候选'), findsOneWidget);
    expect(find.text('专辑封面'), findsOneWidget);

    await tester.tap(find.text('返回候选'));
    await tester.pumpAndSettle();

    expect(find.text('在线匹配曲目'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('配置中心未开启刮削源时展示专属配置引导态（区分于红叉故障态）', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = _FakeMatchMusicApi(
      const [],
      searchError: const AppException(
        code: AppErrorCodes.mediaProviderConfigInvalid,
        message: '音乐在线刮削尚未开启，请在配置中心启用 iTunes 或 MusicBrainz 元数据提供方',
      ),
    );
    final container = ProviderContainer.test(
      overrides: [
        musicApiProvider.overrideWithValue(api),
        musicPlaybackQueueOwnerIdProvider.overrideWith((ref) async => 'user-a'),
        musicPlaybackQueueStoreProvider.overrideWithValue(
          _MemoryMusicPlaybackQueueStore(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(musicCenterControllerProvider.future);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: [
              DesktopSkin.resolve(isDark: true, accent: DesktopAccent.sage),
            ],
          ),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const DesktopShellScope(
            hosted: true,
            child: Scaffold(
              body: Center(child: MusicMetadataMatchModal(track: _sampleTrack)),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('刮削源尚未启用或配置'), findsOneWidget);
    expect(find.textContaining('请在配置中心启用'), findsOneWidget);
    expect(find.text('重新检测'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('拦截在线平台虚拟曲目打开刮削弹窗且不发后端请求', (tester) async {
    final onlineTrack =
        MusicPlayableItem.online(
          const OnlineTrack(
            platform: 'netease',
            songId: '234016',
            title: '日落大道',
            artistName: '梁博',
            albumTitle: '迷藏',
            durationSeconds: 275,
          ),
        ).track;
    expect(isScrapeableLocalMusicTrack(onlineTrack), isFalse);
    expect(isScrapeableLocalMusicTrack(_sampleTrack), isTrue);

    final api = _FakeMatchMusicApi([_itunesCandidate]);
    final container = ProviderContainer.test(
      overrides: [
        musicApiProvider.overrideWithValue(api),
        musicPlaybackQueueOwnerIdProvider.overrideWith((ref) async => 'user-a'),
        musicPlaybackQueueStoreProvider.overrideWithValue(
          _MemoryMusicPlaybackQueueStore(),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark().copyWith(
            extensions: [
              DesktopSkin.resolve(isDark: true, accent: DesktopAccent.sage),
            ],
          ),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => ElevatedButton(
                    onPressed:
                        () => showMusicMetadataMatchModal(
                          context: context,
                          track: onlineTrack,
                        ),
                    child: const Text('open'),
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    expect(find.byType(MusicMetadataMatchModal), findsNothing);
    expect(api.searchCalls, isEmpty);
  });
}
