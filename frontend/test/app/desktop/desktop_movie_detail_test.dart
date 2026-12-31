import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/pages/desktop_movie_detail_page.dart';
import 'package:omninest/features/video/domain/movie_library_models.dart'
    show MovieCastMember, MovieCrewMember;
import 'package:omninest/features/video/video_dashboard.dart';

import 'desktop_test_harness.dart';

/// 记录详情页动作是否真的打到后端入口。
class _FakeDetailActions implements MovieDetailBackendActions {
  _FakeDetailActions({this.candidates = const <VideoScrapeCandidate>[]});

  final List<VideoScrapeCandidate> candidates;
  final List<String> calls = <String>[];

  @override
  Future<void> reprobe(String videoItemId) async {
    calls.add('probe:$videoItemId');
  }

  @override
  Future<NfoExport> exportNfo(String videoItemId) async {
    calls.add('nfo:$videoItemId');
    return NfoExport(
      videoItemId: videoItemId,
      status: 'EXPORTED',
      exportPath: '/media/Aperture.nfo',
      content: '<movie />',
    );
  }

  @override
  Future<List<VideoScrapeCandidate>> searchCandidates({
    required String fileNodeId,
    String? query,
    int? year,
    String? provider,
  }) async {
    calls.add(
      'search:$fileNodeId:${query ?? ''}:${year ?? ''}:${provider ?? ''}',
    );
    return candidates;
  }

  @override
  Future<Uint8List?> fetchScrapeImagePreview(String imageUrl) async => null;

  @override
  Future<ScrapeTask> matchCandidate({
    required String fileNodeId,
    required String provider,
    required String externalId,
  }) async {
    calls.add('match:$fileNodeId:$provider:$externalId');
    return const ScrapeTask(
      taskId: 't-1',
      status: 'QUEUED',
      message: '刮削任务已进入队列',
    );
  }

  @override
  Future<ScrapeTask> promoteExternalVideo(
    String videoItemId, {
    String? mode,
  }) async {
    calls.add('promote:$videoItemId:${mode ?? ''}');
    return const ScrapeTask(
      taskId: 't-promote-1',
      status: 'QUEUED',
      message: '复制任务已进入队列',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final subtitle = SubtitleTrack(
    id: 'sub-1',
    language: 'zh',
    label: '简体中文',
    kind: 'SRT',
    embedded: false,
  );

  Future<void> pumpDetail(
    WidgetTester tester, {
    MovieWatchHistory? history,
    MovieVideoItem item = seededMovie,
    _FakeDetailActions? actions,
    List<Override> extraOverrides = const [],
  }) async {
    tester.view.physicalSize = kDesktopViewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...desktopSeedOverrides(),
          movieDetailProvider.overrideWith((ref, id) async => item),
          movieSubtitlesProvider.overrideWith(
            (ref, id) async => <SubtitleTrack>[subtitle],
          ),
          movieItemHistoryProvider.overrideWith((ref, id) async => history),
          videoFavoriteStatusProvider.overrideWith((ref, id) async => true),
          if (actions != null)
            movieDetailBackendActionsProvider.overrideWithValue(actions),
          ...extraOverrides,
        ],
        child: wrapDesktop(const DesktopMovieDetailPage(videoItemId: 'v-1')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('英雄区读出标题、评级与完播状态', (tester) async {
    await pumpDetail(tester);

    expect(find.text('Aperture'), findsWidgets);
    expect(find.text('★ 8.4'), findsWidgets);
    expect(find.textContaining('1h 46m'), findsWidgets);
    // 已收藏状态来自 videoFavoriteStatusProvider；原型是纯图标心形。
    expect(find.byTooltip('Favorite'), findsWidgets);
  });

  testWidgets('有观看进度时按钮变续播并展示进度条', (tester) async {
    await pumpDetail(
      tester,
      history: const MovieWatchHistory(
        id: 'h-1',
        videoItemId: 'v-1',
        title: 'Aperture',
        positionSeconds: 2280,
        durationSeconds: 6360,
        completed: false,
      ),
    );

    expect(find.text('Resume'), findsOneWidget);
    expect(find.textContaining('36%'), findsWidgets);
  });

  testWidgets('概览页给简介，字幕页列出轨与内外挂标记', (tester) async {
    await pumpDetail(tester);

    expect(find.textContaining('photographer returns'), findsWidgets);

    await tester.tap(find.text('Subtitles').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('简体中文'), findsOneWidget);
    expect(find.textContaining('External'), findsOneWidget);
    expect(find.text('UPLOAD SUBTITLE'), findsOneWidget);
    expect(find.byTooltip('Delete subtitle'), findsOneWidget);
  });

  testWidgets('概览页动作行四个按钮都在，且探测与 NFO 走应用层入口', (tester) async {
    final actions = _FakeDetailActions();
    await pumpDetail(tester, actions: actions);

    expect(find.text('Edit details'), findsOneWidget);
    expect(find.text('Re-match'), findsOneWidget);
    expect(find.text('Re-probe'), findsOneWidget);
    expect(find.text('Export NFO'), findsOneWidget);

    // 动作行在概览内容下方，桌面 1000 高视口里默认在折叠线以下。
    await tester.ensureVisible(find.text('Re-probe'));
    await tester.pump();

    await tester.tap(find.text('Re-probe'));
    await tester.pump();
    expect(actions.calls, contains('probe:v-1'));

    await tester.ensureVisible(find.text('Export NFO'));
    await tester.pump();
    await tester.tap(find.text('Export NFO'));
    await tester.pump();
    expect(actions.calls, contains('nfo:v-1'));
  });

  testWidgets('短简介不显示阅读更多', (tester) async {
    const shortItem = MovieVideoItem(
      id: 'v-1',
      fileNodeId: 'f-1',
      movieId: 'm-1',
      mediaType: 'MOVIE',
      title: 'Aperture',
      metadataStatus: 'MATCHED',
      nfoStatus: 'PRESENT',
      updatedAt: null,
      metadata: {},
      posterUrl: 'https://example.test/aperture-poster.jpg',
      overview: 'A short synopsis about returning to the coast.',
    );
    await pumpDetail(tester, item: shortItem);
    expect(find.text('Read more'), findsNothing);
  });

  testWidgets('超长简介才给展开入口并可收起', (tester) async {
    final longItem = MovieVideoItem(
      id: 'v-1',
      fileNodeId: 'f-1',
      movieId: 'm-1',
      mediaType: 'MOVIE',
      title: 'Aperture',
      metadataStatus: 'MATCHED',
      nfoStatus: 'PRESENT',
      updatedAt: null,
      metadata: const {},
      posterUrl: 'https://example.test/aperture-poster.jpg',
      overview: List<String>.filled(
        32,
        'A long line of synopsis text.',
      ).join(' '),
    );
    await pumpDetail(tester, item: longItem);
    expect(
      find.textContaining('A long line of synopsis text.'),
      findsOneWidget,
    );
    expect(find.text('Read more'), findsOneWidget);

    await tester.tap(find.text('Read more'));
    await tester.pump();
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('未刮削条目显示徽章且匹配按钮为首次匹配文案', (tester) async {
    await pumpDetail(
      tester,
      item: const MovieVideoItem(
        id: 'v-1',
        fileNodeId: 'f-1',
        mediaType: 'MOVIE',
        title: 'Aperture',
        metadataStatus: 'PENDING',
        nfoStatus: 'MISSING',
        updatedAt: null,
        metadata: {},
        posterUrl: 'https://example.test/aperture-poster.jpg',
        backdropUrl: 'https://example.test/aperture-backdrop.jpg',
      ),
    );

    expect(find.text('Not scraped'), findsOneWidget);
    expect(find.text('Match info'), findsOneWidget);
    expect(find.text('Re-match'), findsNothing);
  });

  testWidgets('匹配工作台列出候选并展示预览，确认后按该条目创建刮削任务', (tester) async {
    final actions = _FakeDetailActions(
      candidates: const [
        VideoScrapeCandidate(
          provider: 'TMDB',
          externalId: '27205',
          title: 'Inception',
          originalTitle: 'Inception',
          year: 2010,
          runtimeMinutes: 148,
          voteAverage: 8.4,
          imdbId: 'tt1375666',
          genres: ['Sci-Fi', 'Action'],
          overview: 'A thief steals corporate secrets through dream-sharing.',
        ),
      ],
    );
    await pumpDetail(tester, actions: actions);

    await tester.ensureVisible(find.text('Re-match'));
    await tester.pump();
    await tester.tap(find.text('Re-match'));
    await tester.pumpAndSettle();

    expect(find.text('Match movie online'), findsOneWidget);
    expect(find.text('Inception'), findsWidgets);
    expect(find.textContaining('dream-sharing'), findsOneWidget);
    expect(find.text('tt1375666'), findsOneWidget);

    await tester.tap(find.text('Confirm & scrape'));
    await tester.pumpAndSettle();

    expect(actions.calls, contains('match:f-1:TMDB:27205'));
  });

  testWidgets('编辑详情弹窗用条目当前值预填标题', (tester) async {
    await pumpDetail(tester);

    await tester.ensureVisible(find.text('Edit details'));
    await tester.pump();
    await tester.tap(find.text('Edit details'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Genre'), findsOneWidget);
    expect(find.text('Aperture'), findsWidgets);
  });

  testWidgets('编辑抽屉给影片完整八个字段，未刮削条目不退化成单集表单', (tester) async {
    await pumpDetail(
      tester,
      item: const MovieVideoItem(
        id: 'v-1',
        fileNodeId: 'f-1',
        mediaType: 'MOVIE',
        title: 'Aperture',
        metadataStatus: 'PENDING',
        nfoStatus: 'MISSING',
        updatedAt: null,
        metadata: {},
        posterUrl: 'https://example.test/aperture-poster.jpg',
      ),
    );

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
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('规格卡片展示后端返回的库源名称与可见性', (tester) async {
    await pumpDetail(
      tester,
      item: const MovieVideoItem(
        id: 'v-1',
        fileNodeId: 'f-1',
        mediaType: 'MOVIE',
        title: 'Aperture',
        metadataStatus: 'MATCHED',
        nfoStatus: 'PRESENT',
        updatedAt: null,
        metadata: {},
        librarySourceName: 'Family Archive',
        libraryVisibility: 'SELECTED',
      ),
    );

    expect(find.text('Family Archive'), findsOneWidget);
    expect(find.text('Selected users'), findsOneWidget);
    expect(find.text('/Library/Movies'), findsNothing);
  });

  testWidgets('单源零重复：类型仅在简介区展示一次，简介区承载制作档案与主创网格，详情卡仅展示技术参数', (tester) async {
    const richMovie = MovieVideoItem(
      id: 'v-1',
      fileNodeId: 'f-1',
      movieId: 'm-1',
      mediaType: 'MOVIE',
      title: 'Night of the Living Dead',
      originalTitle: 'Night of the Living Dead (1968)',
      metadataStatus: 'MATCHED',
      nfoStatus: 'PRESENT',
      updatedAt: null,
      metadata: {
        'provider': 'TMDB',
        'externalId': '10331',
        'studios': ['Image Ten'],
        'countries': ['US'],
        'status': 'Released',
      },
      genres: ['Horror'],
      rating: 7.6,
      runtimeSeconds: 5760,
      videoCodec: 'hevc',
      audioCodec: 'aac',
      containerFormat: 'mkv',
      resolutionWidth: 1920,
      resolutionHeight: 1080,
      castMembers: [MovieCastMember(name: 'Duane Jones', character: 'Ben')],
      crewMembers: [
        MovieCrewMember(
          name: 'George A. Romero',
          job: 'Director',
          department: 'Directing',
        ),
        MovieCrewMember(
          name: 'John A. Russo',
          job: 'Director',
          department: 'Directing',
        ),
        MovieCrewMember(
          name: 'George A. Romero',
          job: 'Writer',
          department: 'Writing',
        ),
        MovieCrewMember(
          name: 'Noise Person',
          job: 'Associate Producer',
          department: 'Production',
        ),
      ],
      overview: 'A group of people hide from bloodthirsty ghouls.',
    );

    await pumpDetail(tester, item: richMovie);

    // 类型胶囊仅在简介区渲染一次，不在顶幕和右侧详情卡重复。
    expect(find.text('Horror'), findsOneWidget);
    // 简介区展示原名、制作公司、国家、上映状态与按职衔归并的主创侧栏（排除 Associate Producer）。
    expect(find.text('Night of the Living Dead (1968)'), findsOneWidget);
    expect(find.text('Image Ten'), findsOneWidget);
    expect(find.text('United States'), findsOneWidget);
    expect(find.text('Released'), findsOneWidget);
    expect(find.text('Duane Jones'), findsOneWidget);
    expect(find.text('Director'), findsOneWidget);
    expect(find.text('George A. Romero · John A. Russo'), findsOneWidget);
    expect(find.text('Writer'), findsOneWidget);
    expect(find.text('George A. Romero'), findsOneWidget);
    expect(find.text('Noise Person'), findsNothing);
    // 右侧详情卡展示专业技术参数与数据源。
    expect(find.text('TMDB #10331'), findsOneWidget);
    expect(find.text('HEVC · 1920×1080 · MKV'), findsOneWidget);
  });

  testWidgets('方案 A 展示剧照与预览画廊，文件页支持按版本播放与设为默认版本', (tester) async {
    const version1080 = MovieVideoItem(
      id: 'v-1',
      fileNodeId: 'f-1',
      movieId: 'm-1',
      mediaType: 'MOVIE',
      title: 'Aperture',
      metadataStatus: 'MATCHED',
      nfoStatus: 'PRESENT',
      updatedAt: null,
      metadata: {},
      versionLabel: '1080p',
      isDefaultVersion: true,
      videoCodec: 'h264',
      resolutionWidth: 1920,
      resolutionHeight: 1080,
    );
    const version4k = MovieVideoItem(
      id: 'v-4k',
      fileNodeId: 'f-4k',
      movieId: 'm-1',
      mediaType: 'MOVIE',
      title: 'Aperture',
      metadataStatus: 'MATCHED',
      nfoStatus: 'PRESENT',
      updatedAt: null,
      metadata: {},
      versionLabel: '4K HDR',
      isDefaultVersion: false,
      videoCodec: 'hevc',
      resolutionWidth: 3840,
      resolutionHeight: 2160,
    );

    await pumpDetail(
      tester,
      item: version1080,
      extraOverrides: [
        movieVersionsProvider.overrideWith(
          (ref, id) async => const [version1080, version4k],
        ),
        movieItemAssetsProvider.overrideWith(
          (ref, id) async => const [
            MovieContentAsset(
              assetType: 'SCREENSHOT',
              primary: false,
              metadata: {},
              url: 'https://example.test/still-1.jpg',
            ),
            MovieContentAsset(
              assetType: 'SCREENSHOT',
              primary: false,
              metadata: {},
              url: 'https://example.test/still-2.jpg',
            ),
          ],
        ),
        movieItemFilesProvider.overrideWith(
          (ref, id) async => const MovieFiles(
            files: [
              MovieVideoFile(
                videoItemId: 'v-1',
                fileNodeId: 'f-1',
                fileName: 'Aperture.1080p.mkv',
                sizeBytes: 4200000000,
                mimeType: 'video/x-matroska',
                versionLabel: '1080p',
                primary: true,
                videoCodec: 'h264',
                audioCodec: 'aac',
                containerFormat: 'mkv',
                resolutionWidth: 1920,
                resolutionHeight: 1080,
              ),
              MovieVideoFile(
                videoItemId: 'v-4k',
                fileNodeId: 'f-4k',
                fileName: 'Aperture.2160p.HDR.mkv',
                sizeBytes: 18400000000,
                mimeType: 'video/x-matroska',
                versionLabel: '4K HDR',
                primary: false,
                videoCodec: 'hevc',
                audioCodec: 'eac3',
                containerFormat: 'mkv',
                resolutionWidth: 3840,
                resolutionHeight: 2160,
              ),
            ],
            transcodingEnabled: false,
          ),
        ),
      ],
    );

    // 概览区展示剧照画廊标题与顶幕版本切换胶囊。
    expect(find.text('STILLS & PREVIEWS'), findsOneWidget);
    expect(find.text('1080p · H264'), findsOneWidget);

    // 切换到文件页：两个版本均提供播放入口，非默认版本提供「设为默认」入口。
    await tester.tap(find.text('Files').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));

    expect(find.text('Aperture.1080p.mkv'), findsOneWidget);
    expect(find.text('Aperture.2160p.HDR.mkv'), findsOneWidget);
    expect(find.text('Set default'), findsOneWidget);
    expect(find.text('Play'), findsAtLeastNWidgets(2));
  });
}
