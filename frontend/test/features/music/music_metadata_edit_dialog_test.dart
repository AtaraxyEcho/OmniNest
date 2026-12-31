import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbk_codec/gbk_codec.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/data/music_api.dart';
import 'package:omninest/features/music/data/music_playback_queue_store.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/widgets/music_metadata_edit_dialog.dart';

import '../../support/fake_file_pick.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

const MusicTrack _track = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: 'Raw Filename',
  artistName: 'Unknown Artist',
  albumTitle: 'Unknown Album',
  format: 'flac',
  favorite: false,
);

const MusicScrapeCandidate _candidate = MusicScrapeCandidate(
  provider: 'netease',
  externalId: '199',
  title: 'Matched Title',
  artistName: 'Matched Artist',
  albumTitle: 'Matched Album',
  durationSeconds: 245,
  trackNumber: 3,
  score: 92,
);

const MusicTrack _appliedTrack = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: 'Matched Title',
  artistName: 'Matched Artist',
  albumTitle: 'Matched Album',
  format: 'flac',
  favorite: false,
);

const MusicTrack _trackWithLyrics = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: 'Raw Filename',
  artistName: 'Unknown Artist',
  albumTitle: 'Unknown Album',
  format: 'flac',
  favorite: false,
  lyricsRaw: '[00:01.00] Existing line',
);

const MusicTrack _trackWithCoverAndLyrics = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: 'Raw Filename',
  artistName: 'Unknown Artist',
  albumTitle: 'Unknown Album',
  format: 'flac',
  favorite: false,
  coverUrl: '/api/v1/music/covers/cover-1',
  lyricsRaw: '[00:01.00] Existing line',
);

Future<void> _pumpEditor(
  WidgetTester tester, {
  required ProviderContainer container,
}) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Scaffold(
          body: Builder(
            builder:
                (context) => Center(
                  child: TextButton(
                    onPressed:
                        () => showMusicMetadataEditDialog(
                          context: context,
                          trackId: 'track-1',
                        ),
                    child: const Text('open-editor'),
                  ),
                ),
          ),
        ),
      ),
    ),
  );
  await container.read(musicCenterControllerProvider.future);
  await tester.pumpAndSettle();
  await tester.tap(find.text('open-editor'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('在线匹配展示候选并应用后回填表单', (tester) async {
    final api = _StubMusicApi();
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
    await _pumpEditor(tester, container: container);

    expect(find.text('Raw Filename'), findsWidgets);
    expect(find.text('Matched Title'), findsNothing);

    await tester.tap(find.text('在线匹配'));
    await tester.pumpAndSettle();

    expect(find.text('匹配候选'), findsOneWidget);
    expect(find.text('Matched Title'), findsOneWidget);
    expect(find.text('Matched Artist · Matched Album'), findsOneWidget);

    await tester.ensureVisible(find.text('应用'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('应用'));
    await tester.pumpAndSettle();

    expect(api.appliedScrapeTrackIds, ['track-1']);
    expect(find.text('已应用匹配元数据'), findsOneWidget);
    final titleField = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Matched Title'),
    );
    expect(titleField.controller?.text, 'Matched Title');
  });

  testWidgets('搜索歌词预览后应用并展示成功反馈', (tester) async {
    final api = _StubMusicApi();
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
    await _pumpEditor(tester, container: container);

    await tester.ensureVisible(find.text('搜索歌词'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('搜索歌词'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('应用歌词'), findsOneWidget);
    expect(find.text('[00:01.00] First line'), findsOneWidget);

    await tester.tap(find.text('应用歌词'));
    await tester.pumpAndSettle();

    expect(api.appliedLyricsTrackIds, ['track-1']);
    expect(api.appliedLyricsTexts.single, '[00:01.00] First line');
    expect(find.text('歌词已应用到「Matched Title」'), findsOneWidget);
    // 按钮文件名与歌词状态区各展示一次来源标签。
    expect(find.text('在线歌词'), findsNWidgets(2));
  });

  testWidgets('列表投影缺歌词时补拉详情并预览已有歌词', (tester) async {
    final api = _StubMusicApi()..trackDetailResult = _trackWithLyrics;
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
    await _pumpEditor(tester, container: container);

    expect(api.trackDetailRequests, ['track-1']);
    expect(find.text('已有歌词（可替换）'), findsOneWidget);
    expect(find.textContaining('[00:01.00] Existing line'), findsWidgets);
  });

  testWidgets('移除封面与清空歌词保存时提交 clearCover 与空歌词', (tester) async {
    final api =
        _StubMusicApi()..currentTracks = const [_trackWithCoverAndLyrics];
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
    await _pumpEditor(tester, container: container);

    await tester.ensureVisible(find.text('清空歌词'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空歌词'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('移除封面'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('移除封面'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(api.updatedTrackClearCover, isTrue);
    expect(api.updatedTrackLyricsRaw, '');
    // 保存成功后弹窗关闭。
    expect(find.text('保存'), findsNothing);
  });

  testWidgets('列表投影已带歌词时直接预览且不重复补拉', (tester) async {
    final api =
        _StubMusicApi()
          ..currentTracks = const [_trackWithLyrics]
          ..trackDetailResult = _trackWithLyrics;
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
    await _pumpEditor(tester, container: container);

    expect(api.trackDetailRequests, isEmpty);
    expect(find.text('已有歌词（可替换）'), findsOneWidget);
    expect(find.textContaining('[00:01.00] Existing line'), findsWidgets);
  });

  testWidgets('选择 GBK 歌词文件后按字节容错解码进入待保存预览', (tester) async {
    final guard = installFilePick(
      files: [
        FakePickedPlatformFile(
          name: '夜空中最亮的星.lrc',
          bytes: Uint8List.fromList(gbk_bytes.encode('[02:02.15]夜空中最亮的星')),
        ),
      ],
    );
    addTearDown(guard.restore);
    final api = _StubMusicApi();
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
    await _pumpEditor(tester, container: container);

    final pickButton = find.text('选择歌词文件（LRC / TXT / SRT / VTT）');
    await tester.ensureVisible(pickButton);
    await tester.tap(pickButton);
    await tester.pumpAndSettle();

    // 文件名现在是「选择按钮标题 + 待保存状态」两处回显，确认拾取成功
    // 时两处都要同步，不能只认其中一处。
    expect(find.text('夜空中最亮的星.lrc'), findsNWidgets(2));
    expect(find.text('[02:02.15]夜空中最亮的星'), findsOneWidget);
    expect(find.text('无法读取所选歌词文件'), findsNothing);
  });

  testWidgets('歌词读取抛异常时内联回报而不是漏给全局 Zone', (tester) async {
    final guard = installFilePick(error: StateError('盘已断开'));
    addTearDown(guard.restore);
    final api = _StubMusicApi();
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
    await _pumpEditor(tester, container: container);

    final pickButton = find.text('选择歌词文件（LRC / TXT / SRT / VTT）');
    await tester.ensureVisible(pickButton);
    await tester.tap(pickButton);
    await tester.pumpAndSettle();

    expect(find.text('无法读取所选歌词文件'), findsOneWidget);
  });
}

class _MemoryMusicPlaybackQueueStore implements MusicPlaybackQueueStore {
  final Map<String, MusicPlaybackQueueSnapshot> snapshots =
      <String, MusicPlaybackQueueSnapshot>{};

  @override
  Future<MusicPlaybackQueueSnapshot?> load(String ownerId) async {
    return snapshots[ownerId];
  }

  @override
  Future<void> save(String ownerId, MusicPlaybackQueueSnapshot snapshot) async {
    snapshots[ownerId] = snapshot;
  }
}

class _StubMusicApi implements MusicApi {
  final scrapeCandidateTrackIds = <String>[];
  final appliedScrapeTrackIds = <String>[];
  final trackDetailRequests = <String>[];
  List<MusicTrack> currentTracks = const [_track];
  MusicTrack? trackDetailResult;

  @override
  Future<MusicTrack> trackDetail(String trackId) async {
    trackDetailRequests.add(trackId);
    final detail = trackDetailResult;
    if (detail != null) {
      return detail;
    }
    return currentTracks.firstWhere((track) => track.id == trackId);
  }

  @override
  Future<MusicDashboard> dashboard() async => MusicDashboard.empty();

  @override
  Future<MusicPagedResult<MusicTrack>> tracks({
    int page = 0,
    int size = 100,
    String sort = 'title,asc',
  }) async => MusicPagedResult<MusicTrack>(items: currentTracks);

  @override
  Future<MusicPagedResult<MusicAlbum>> albums({
    int page = 0,
    int size = 100,
    String sort = 'updatedAt,desc',
  }) async => const MusicPagedResult<MusicAlbum>(
    items: <MusicAlbum>[],
    page: 0,
    size: 0,
    totalElements: 0,
  );

  @override
  Future<MusicPagedResult<MusicArtist>> artists({
    int page = 0,
    int size = 100,
    String sort = 'name,asc',
  }) async => const MusicPagedResult<MusicArtist>(
    items: <MusicArtist>[],
    page: 0,
    size: 0,
    totalElements: 0,
  );

  @override
  Future<List<MusicPlaylist>> playlists() async => const <MusicPlaylist>[];

  @override
  Future<List<MusicRecentEntry>> recentItems() async =>
      const <MusicRecentEntry>[];

  @override
  Future<MusicTrack?> lastPlayed() async => null;

  @override
  Future<MusicPlaybackQueueSnapshot> playbackQueue() async =>
      const MusicPlaybackQueueSnapshot();

  @override
  Future<MusicPlaybackQueueSnapshot> savePlaybackQueue(
    MusicPlaybackQueueSnapshot snapshot,
  ) async => snapshot;

  @override
  Future<PlatformUserInfo?> platformInfo(String platform) async => null;

  final appliedLyricsTrackIds = <String>[];
  final appliedLyricsTexts = <String>[];
  bool updatedTrackClearCover = false;
  String? updatedTrackLyricsRaw;

  @override
  Future<void> updateTrack({
    required String trackId,
    String? title,
    String? artistName,
    String? albumTitle,
    String? genre,
    String? lyricsRaw,
    String? coverFileId,
    bool clearCover = false,
    String? coverUrl,
    bool restoreOriginal = false,
    String? lyricsTranslation,
    String? lyricsWords,
  }) async {
    updatedTrackClearCover = clearCover;
    updatedTrackLyricsRaw = lyricsRaw;
  }

  @override
  Future<MusicLyricsResult?> searchLyrics(
    String trackId, {
    String? title,
    String? artist,
    String? album,
    int? durationSeconds,
  }) async => const MusicLyricsResult(
    syncedLyrics: '[00:01.00] First line',
    trackName: 'Raw Filename',
    artistName: 'Unknown Artist',
  );

  @override
  Future<MusicTrack> applyLyrics(
    String trackId,
    String lyrics, {
    String? lyricsTranslation,
  }) async {
    appliedLyricsTrackIds.add(trackId);
    appliedLyricsTexts.add(lyrics);
    return _appliedTrack;
  }

  @override
  Future<List<MusicScrapeCandidate>> scrapeCandidates(
    String trackId, {
    String? query,
    String? artist,
    String? provider,
  }) async {
    scrapeCandidateTrackIds.add(trackId);
    return const [_candidate];
  }

  @override
  Future<MusicTrack> applyScrapeCandidate(
    String trackId,
    MusicScrapeCandidate candidate, {
    Set<String>? fields,
    String? lyricsRaw,
  }) async {
    appliedScrapeTrackIds.add(trackId);
    currentTracks = const [_appliedTrack];
    return _appliedTrack;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
