import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/widgets/metadata_match_modal.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/video_metadata_match_modal.dart';

class _FakeMovieActions implements MovieDetailBackendActions {
  _FakeMovieActions(
    this.candidates, {
    this.failFirstSearch = false,
    this.previewBytes,
  });

  final List<VideoScrapeCandidate> candidates;
  final bool failFirstSearch;
  final Uint8List? previewBytes;
  final List<({String? query, int? year, String? provider})> searchCalls = [];
  final List<String> matchCalls = [];
  final List<String> previewUrls = [];

  @override
  Future<void> reprobe(String videoItemId) async {}

  @override
  Future<NfoExport> exportNfo(String videoItemId) async => NfoExport(
    videoItemId: videoItemId,
    status: 'EXPORTED',
    exportPath: '/media/demo.nfo',
    content: '<movie />',
  );

  @override
  Future<List<VideoScrapeCandidate>> searchCandidates({
    required String fileNodeId,
    String? query,
    int? year,
    String? provider,
  }) async {
    searchCalls.add((query: query, year: year, provider: provider));
    if (failFirstSearch && searchCalls.length == 1) {
      throw StateError('temporary network failure');
    }
    return candidates;
  }

  @override
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl) async {
    previewUrls.add(imageUrl);
    return previewBytes;
  }

  @override
  Future<ScrapeTask> matchCandidate({
    required String fileNodeId,
    required String provider,
    required String externalId,
  }) async {
    matchCalls.add('$fileNodeId:$provider:$externalId');
    return const ScrapeTask(taskId: 't-1', status: 'QUEUED', message: 'ok');
  }

  @override
  Future<ScrapeTask> promoteExternalVideo(
    String videoItemId, {
    String? mode,
  }) async => const ScrapeTask(taskId: 't-2', status: 'QUEUED', message: 'ok');
}

class _FakeSeriesActions implements MovieSeriesBackendActions {
  _FakeSeriesActions(this.candidates);

  final List<VideoScrapeCandidate> candidates;
  final List<String> matchCalls = [];

  @override
  Future<ScrapeTask> createTranscodeTask(String videoItemId) async =>
      const ScrapeTask(taskId: 't-tr', status: 'QUEUED', message: 'ok');

  @override
  Future<void> probeSeries(String seriesId) async {}

  @override
  Future<NfoExport> exportSeriesNfo(String seriesId) async => NfoExport(
    videoItemId: seriesId,
    status: 'EXPORTED',
    exportPath: '/media/tvshow.nfo',
    content: '<tvshow />',
  );

  @override
  Future<List<VideoScrapeCandidate>> searchSeriesCandidates({
    required String seriesId,
    String? query,
    int? year,
    String? provider,
  }) async => candidates;

  @override
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl) async => null;

  @override
  Future<ScrapeTask> matchSeriesCandidate({
    required String seriesId,
    required String provider,
    required String externalId,
  }) async {
    matchCalls.add('$seriesId:$provider:$externalId');
    return const ScrapeTask(taskId: 't-s1', status: 'QUEUED', message: 'ok');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(MetadataMatchProxiedImage.clearPreviewCache);

  testWidgets('平板横屏影片匹配工作台支持关键词与年份重搜并提交刮削', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1180, 820);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final actions = _FakeMovieActions(const [
      VideoScrapeCandidate(
        provider: 'TMDB',
        externalId: '335984',
        title: '银翼杀手 2049',
        originalTitle: 'Blade Runner 2049',
        year: 2017,
        runtimeMinutes: 164,
        voteAverage: 8.0,
        imdbId: 'tt1856101',
        genres: ['科幻', '剧情'],
        tagline: '未来已至，真相深埋沙尘之下。',
        overview: '故事发生在大断电三十年后。',
        posterUrl: 'https://image.tmdb.org/t/p/w500/poster.jpg',
        backdropUrl: 'https://image.tmdb.org/t/p/w1280/backdrop.jpg',
      ),
    ]);
    bool? modalResult;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          movieDetailBackendActionsProvider.overrideWithValue(actions),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => FilledButton(
                    onPressed: () async {
                      modalResult = await showVideoMovieMatchModal(
                        context,
                        const MovieVideoItem(
                          id: 'v-1',
                          fileNodeId: 'f-1',
                          mediaType: 'MOVIE',
                          title: 'Blade.Runner.2049',
                          metadataStatus: 'PENDING',
                          nfoStatus: 'MISSING',
                          updatedAt: null,
                          metadata: {},
                        ),
                      );
                    },
                    child: const Text('OpenMovieMatch'),
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OpenMovieMatch'));
    await tester.pumpAndSettle();

    expect(find.text('在线匹配影片'), findsOneWidget);
    expect(find.text('银翼杀手 2049'), findsWidgets);
    expect(find.text('tt1856101'), findsOneWidget);
    expect(find.text('故事发生在大断电三十年后。'), findsOneWidget);
    expect(
      actions.previewUrls,
      contains('https://image.tmdb.org/t/p/w500/poster.jpg'),
    );

    // 宽屏下年份精修框直接平齐展示，输入年份并点击搜索重搜。
    await tester.enterText(find.byType(TextField).last, '2017');
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();

    expect(actions.searchCalls.last.query, 'Blade.Runner.2049');
    expect(actions.searchCalls.last.year, 2017);

    // 确认并提交刮削任务。
    await tester.tap(find.text('确认并开始刮削'));
    await tester.pumpAndSettle();

    expect(modalResult, isTrue);
    expect(actions.matchCalls, contains('f-1:TMDB:335984'));
  });

  testWidgets('手机端剧集匹配抽屉走两步推入流且进详情自动收起搜索栏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final actions = _FakeSeriesActions(const [
      VideoScrapeCandidate(
        provider: 'TMDB',
        externalId: '110356',
        title: '银翼杀手：黑莲花',
        year: 2021,
        voteAverage: 6.9,
        overview: '背景设定在 2032 年洛杉矶的动画剧集。',
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          movieSeriesBackendActionsProvider.overrideWithValue(actions),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => FilledButton(
                    onPressed: () async {
                      await showVideoSeriesMatchModal(
                        context,
                        const MovieSeries(
                          id: 's-1',
                          title: 'Black Lotus',
                          seriesType: 'ANIME',
                          metadataStatus: 'PENDING',
                          metadata: {},
                          updatedAt: null,
                        ),
                      );
                    },
                    child: const Text('OpenSeriesMatch'),
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OpenSeriesMatch'));
    await tester.pumpAndSettle();

    // Step 1：展示搜索栏与候选列表。
    expect(find.text('在线匹配剧集'), findsOneWidget);
    expect(find.text('点选任一候选以预览并确认写入'), findsOneWidget);

    // 点击候选切入 Step 2：搜索栏收起，展示返回候选与分季范围提示。
    await tester.tap(find.text('银翼杀手：黑莲花').first);
    await tester.pumpAndSettle();

    expect(find.text('返回候选'), findsOneWidget);
    expect(find.text('搜索'), findsNothing);
    expect(find.text('分季与分集信息'), findsOneWidget);

    await tester.tap(find.text('确认并开始刮削'));
    await tester.pumpAndSettle();

    expect(actions.matchCalls, contains('s-1:TMDB:110356'));
  });

  testWidgets('平板竖屏保持两步聚焦流而不强劈窄双栏，且预览图缓存去重同 URL 请求', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(768, 1024);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tinyPng = Uint8List.fromList(const <int>[
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0A,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0D,
      0x0A,
      0x2D,
      0xB4,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ]);
    final actions = _FakeMovieActions(const [
      VideoScrapeCandidate(
        provider: 'TMDB',
        externalId: '335984',
        title: '银翼杀手 2049',
        year: 2017,
        posterUrl: 'https://image.tmdb.org/t/p/w500/cached-poster.jpg',
      ),
    ], previewBytes: tinyPng);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          movieDetailBackendActionsProvider.overrideWithValue(actions),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => FilledButton(
                    onPressed: () async {
                      await showVideoMovieMatchModal(
                        context,
                        const MovieVideoItem(
                          id: 'v-tablet-portrait',
                          fileNodeId: 'f-tablet-portrait',
                          mediaType: 'MOVIE',
                          title: 'Blade Runner 2049',
                          metadataStatus: 'PENDING',
                          nfoStatus: 'MISSING',
                          updatedAt: null,
                          metadata: {},
                        ),
                      );
                    },
                    child: const Text('OpenTabletPortrait'),
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OpenTabletPortrait'));
    await tester.pumpAndSettle();

    // 768px 竖屏不强劈双栏，先展示 Step 1 候选流。
    expect(find.text('点选任一候选以预览并确认写入'), findsOneWidget);
    await tester.tap(find.text('银翼杀手 2049').first);
    await tester.pumpAndSettle();
    expect(find.text('返回候选'), findsOneWidget);

    // 列表与详情 Hero 复用同一张海报 URL，仅发起 1 次代理拉取。
    expect(
      actions.previewUrls
          .where(
            (u) => u == 'https://image.tmdb.org/t/p/w500/cached-poster.jpg',
          )
          .length,
      1,
    );
  });

  testWidgets('手机矮横屏弹起软键盘零溢出，且首次失败点重试保留服务端文件名推导', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    final actions = _FakeMovieActions(const [
      VideoScrapeCandidate(
        provider: 'TMDB',
        externalId: '335984',
        title: '银翼杀手 2049',
        year: 2017,
      ),
    ], failFirstSearch: true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          movieDetailBackendActionsProvider.overrideWithValue(actions),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => FilledButton(
                    onPressed: () async {
                      await showVideoMovieMatchModal(
                        context,
                        const MovieVideoItem(
                          id: 'v-landscape',
                          fileNodeId: 'f-landscape',
                          mediaType: 'MOVIE',
                          title: 'Blade.Runner.2049.2160p.BluRay.x265',
                          metadataStatus: 'PENDING',
                          nfoStatus: 'MISSING',
                          updatedAt: null,
                          metadata: {},
                        ),
                      );
                    },
                    child: const Text('OpenShortLandscape'),
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OpenShortLandscape'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('重试'), findsOneWidget);
    await tester.ensureVisible(find.text('重试'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(actions.searchCalls.length, 2);
    // 用户尚未编辑关键词时点击重试，仍应沿用服务端文件名解析（不传未清洗的原始文件名）。
    expect(actions.searchCalls.last.query, isNull);
    expect(actions.searchCalls.last.year, isNull);
    expect(find.text('银翼杀手 2049'), findsOneWidget);
  });

  testWidgets('暗色移动端强调按钮前景色必须使用反色深墨，不与强调底色同色隐身', (tester) async {
    late MetadataMatchPalette resolved;
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniNestTheme.dark(),
        home: Builder(
          builder: (context) {
            resolved = MetadataMatchPalette.resolve(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(resolved.isDesktop, isFalse);
    expect(resolved.accentInk, isNot(resolved.accent));
    expect(resolved.accentInk.computeLuminance(), lessThan(0.15));
  });
}
