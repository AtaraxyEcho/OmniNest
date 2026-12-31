import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/presentation/pages/admin_operations_pages.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_detail_text_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_metadata_scrape_dialog.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_metadata_section.dart';

class _FakeReaderLocalProgressStore implements ReaderLocalProgressStore {
  @override
  Future<void> save({
    required String itemId,
    required double chapterProgress,
    required String mode,
    String? chapterId,
    int charOffset = 0,
    double? bookProgress,
    String? pageId,
    int? pageIndex,
    String? pageFingerprint,
    String? sourceId,
    int? sourcePageIndex,
    String? catalogKey,
    int? manifestVersion,
    double? intraPageOffset,
    DateTime? updatedAt,
  }) async {}

  @override
  Future<Map<String, dynamic>?> load(String itemId, String chapterId) async =>
      null;

  @override
  Future<Map<String, dynamic>?> loadLatest(String itemId) async => null;

  @override
  Future<void> clear(String itemId) async {}
}

class _FakeReaderCenterController extends ReaderCenterController {
  _FakeReaderCenterController(this.candidates, {this.coverPreviewBytes});

  final List<ReaderScrapeCandidate> candidates;
  final Uint8List? coverPreviewBytes;
  String? lastSearchQuery;
  String? lastSearchIsbn;
  String? lastSearchProvider;
  final List<String> requestedCoverUrls = <String>[];
  Map<String, Object?>? lastApplyCall;

  @override
  Future<ReaderCenterState> build() async => ReaderCenterState.empty();

  @override
  Future<Uint8List?> fetchScrapeCoverPreview(String coverUrl) async {
    requestedCoverUrls.add(coverUrl);
    return coverPreviewBytes;
  }

  @override
  Future<List<ReaderScrapeCandidate>> searchScrapeCandidates(
    String itemId, {
    String? query,
    String? isbn,
    String? provider,
  }) async {
    lastSearchQuery = query;
    lastSearchIsbn = isbn;
    lastSearchProvider = provider;
    return candidates;
  }

  @override
  Future<ReaderItem> applyScrapeCandidate({
    required String itemId,
    required ReaderScrapeCandidate candidate,
    bool applyTitle = false,
    bool applyAuthor = false,
    bool applyDescription = true,
    bool applyPublisher = true,
    bool applyLanguage = true,
    bool applyReleaseDate = true,
    bool applyRating = true,
    bool applyGenres = true,
    bool applyIsbn = true,
    bool applySeries = true,
    bool applyCover = false,
  }) async {
    lastApplyCall = {
      'itemId': itemId,
      'provider': candidate.provider,
      'externalId': candidate.externalId,
      'applyTitle': applyTitle,
      'applyAuthor': applyAuthor,
      'applyDescription': applyDescription,
      'applyPublisher': applyPublisher,
      'applyGenres': applyGenres,
      'applyIsbn': applyIsbn,
      'applyCover': applyCover,
    };
    return ReaderItem(
      id: itemId,
      title: candidate.title,
      itemType: 'EPUB',
      updatedAt: null,
      description: candidate.description,
      metadataStatus: 'MATCHED',
      metadataSource: candidate.provider,
    );
  }
}

void main() {
  setUp(() => ReaderLocalProgress.init(_FakeReaderLocalProgressStore()));

  group('Reader metadata scrape domain models', () {
    test('ReaderItem parses metadataStatus and metadataSource', () {
      final item = ReaderItem.fromJson({
        'id': 'book-1',
        'title': '故事新编',
        'itemType': 'EPUB',
        'metadataStatus': 'MATCHED',
        'metadataSource': 'BANGUMI',
      });
      expect(item.metadataStatus, 'MATCHED');
      expect(item.metadataSource, 'BANGUMI');
    });

    test('ReaderScrapeCandidate and batch result parse fields safely', () {
      final candidate = ReaderScrapeCandidate.fromJson({
        'provider': 'BANGUMI',
        'externalId': '12345',
        'title': '故事新编',
        'authorName': '鲁迅',
        'description': '鲁迅历史小说集。',
        'publisher': '人民文学出版社',
        'language': 'zh-CN',
        'releaseDate': '1936-01-01',
        'rating': 9.2,
        'genres': ['小说', '现代文学'],
        'isbn': '9787020002207',
        'seriesName': '鲁迅全集',
        'volumeNumber': 2,
        'matchScore': 95,
      });
      expect(candidate.provider, 'BANGUMI');
      expect(candidate.rating, 9.2);
      expect(candidate.genres, ['小说', '现代文学']);
      expect(candidate.volumeNumber, 2);
      expect(candidate.matchScore, 95);

      final batch = ReaderScrapeBatchResult.fromJson({
        'taskId': 'task-99',
        'mode': 'LOCAL_ONLY',
        'status': 'QUEUED',
      });
      expect(batch.taskId, 'task-99');
      expect(batch.mode, 'LOCAL_ONLY');
      expect(batch.status, 'QUEUED');
    });

    test('defaultsFor pre-selects only missing local fields', () {
      const localItem = ReaderItem(
        id: 'book-1',
        title: '本地书名',
        itemType: 'EPUB',
        authorName: '鲁迅',
        language: 'und',
        coverUrl: '/api/v1/reader/items/book-1/cover',
        updatedAt: null,
      );
      const candidate = ReaderScrapeCandidate(
        provider: 'BANGUMI',
        externalId: '1',
        title: '线上书名',
        authorName: '周树人',
        description: '补充的简介内容',
        publisher: '人民文学出版社',
        language: 'zh-CN',
        releaseDate: '1936-01-01',
        rating: 9.1,
        genres: ['短篇小说'],
        isbn: '9787020002207',
        seriesName: '鲁迅作品集',
        volumeNumber: 1,
        coverUrl: 'https://example.com/cover.jpg',
        matchScore: 92,
      );

      final defaults = ReaderScrapeFieldSelection.defaultsFor(
        localItem,
        candidate,
      );
      expect(defaults.title, isFalse);
      expect(defaults.author, isFalse);
      expect(defaults.cover, isFalse);
      expect(defaults.description, isTrue);
      expect(defaults.publisher, isTrue);
      expect(defaults.language, isTrue);
      expect(defaults.releaseDate, isTrue);
      expect(defaults.rating, isTrue);
      expect(defaults.genres, isTrue);
      expect(defaults.isbn, isTrue);
      expect(defaults.series, isTrue);
    });
  });

  group('ReaderMetadataScrapeDialog widget', () {
    testWidgets('auto-searches on open and applies selected fields', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const candidate = ReaderScrapeCandidate(
        provider: 'BANGUMI',
        externalId: 'bgm-42',
        title: '故事新编',
        authorName: '鲁迅',
        description: '以古代神话传说为题材创作的历史小说集。',
        publisher: '人民文学出版社',
        genres: ['文学', '经典'],
        isbn: '9787020002207',
        coverUrl: 'https://lain.bgm.tv/pic/cover/l/test.jpg',
        matchScore: 96,
      );
      // 1x1 透明 PNG，验证代理封面预览能通过 Image.memory 正常渲染。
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
      final fakeController = _FakeReaderCenterController(const [
        candidate,
      ], coverPreviewBytes: tinyPng);
      bool? dialogResult;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionStoreProvider.overrideWithValue(
              MemoryAuthSessionStore(),
            ),
            readerCenterControllerProvider.overrideWith(() => fakeController),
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
                        dialogResult = await showReaderMetadataScrapeDialog(
                          context,
                          const ReaderItem(
                            id: 'item-1',
                            title: '故事新编',
                            itemType: 'EPUB',
                            authorName: '鲁迅',
                            updatedAt: null,
                          ),
                        );
                      },
                      child: const Text('Open'),
                    ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(fakeController.lastSearchQuery, '故事新编');
      expect(fakeController.lastSearchProvider, isNull);
      expect(
        fakeController.requestedCoverUrls,
        contains('https://lain.bgm.tv/pic/cover/l/test.jpg'),
      );
      expect(find.byType(Image), findsWidgets);
      expect(find.text('以古代神话传说为题材创作的历史小说集。'), findsWidgets);
      expect(find.textContaining('应用所选'), findsOneWidget);

      await tester.tap(find.textContaining('应用所选'));
      await tester.pumpAndSettle();

      expect(dialogResult, isTrue);
      expect(fakeController.lastApplyCall?['itemId'], 'item-1');
      expect(fakeController.lastApplyCall?['provider'], 'BANGUMI');
      expect(fakeController.lastApplyCall?['applyDescription'], isTrue);
      expect(fakeController.lastApplyCall?['applyGenres'], isTrue);
      expect(fakeController.lastApplyCall?['applyAuthor'], isFalse);
      expect(fakeController.lastApplyCall?['applyTitle'], isFalse);
    });

    testWidgets('adapts cleanly to compact/narrow window without overflow', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(440, 460);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const candidate = ReaderScrapeCandidate(
        provider: 'BANGUMI',
        externalId: 'bgm-42',
        title: '三体',
        authorName: '刘慈欣',
        description: '外星文明探索故事。',
        publisher: '重庆出版社',
        matchScore: 90,
      );
      final fakeController = _FakeReaderCenterController(const [candidate]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionStoreProvider.overrideWithValue(
              MemoryAuthSessionStore(),
            ),
            readerCenterControllerProvider.overrideWith(() => fakeController),
          ],
          child: MaterialApp(
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            theme: OmniNestTheme.dark(),
            home: const Scaffold(
              body: Center(
                child: ReaderMetadataScrapeDialog(
                  item: ReaderItem(
                    id: 'item-small',
                    title: '三体',
                    itemType: 'EPUB',
                    updatedAt: null,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // 紧凑窗/手机端走两步推入流：Step 1 展示搜索与候选列表，点击候选进入 Step 2 自动收起搜索栏并展示字段 Diff。
      expect(find.text('点选任一候选以预览并确认写入'), findsOneWidget);
      await tester.tap(find.text('三体').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('返回候选'), findsOneWidget);
      expect(find.textContaining('重庆出版社'), findsWidgets);
      await tester.drag(find.byType(ListView).last, const Offset(0, -140));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('外星文明探索故事。'), findsOneWidget);
      // 点击返回候选退回 Step 1。
      await tester.tap(find.text('返回候选'));
      await tester.pumpAndSettle();
      expect(find.text('点选任一候选以预览并确认写入'), findsOneWidget);
    });

    testWidgets('桌面壁纸态在线匹配书目窗不叠加双层 DesktopGlassSurface 且失焦时暂停输入框光标闪烁', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 820);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeController = _FakeReaderCenterController(const []);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionStoreProvider.overrideWithValue(
              MemoryAuthSessionStore(),
            ),
            readerCenterControllerProvider.overrideWith(() => fakeController),
          ],
          child: MaterialApp(
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            theme: OmniNestTheme.dark(),
            home: const DesktopShellScope(
              hosted: true,
              backdropActive: true,
              child: Scaffold(
                body: Center(
                  child: ReaderMetadataScrapeDialog(
                    item: ReaderItem(
                      id: 'item-desktop-flicker',
                      title: '三体',
                      itemType: 'EPUB',
                      updatedAt: null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 桌面端外层弹层遮罩已有全窗 BackdropFilter，工作台卡片自身不得再嵌套 DesktopGlassSurface。
      expect(find.byType(DesktopGlassSurface), findsNothing);

      final queryFieldFinder = find.byType(TextField).first;
      expect(tester.widget<TextField>(queryFieldFinder).showCursor, isTrue);

      // 模拟点击其他程序导致窗口失焦（inactive）：关闭光标闪烁，避免 Windows 后台 500ms 持续提交重绘帧。
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(tester.widget<TextField>(queryFieldFinder).showCursor, isFalse);

      // 切回前台恢复光标显示。
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.widget<TextField>(queryFieldFinder).showCursor, isTrue);
    });
  });

  group('ReaderDetailTextContent empty description actions', () {
    testWidgets('shows local extract and online match buttons when empty', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(520, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var extractCalled = false;
      var matchCalled = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionStoreProvider.overrideWithValue(
              MemoryAuthSessionStore(),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: kOmniNestLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
            theme: OmniNestTheme.dark(),
            home: Scaffold(
              body: ReaderDetailTextContent(
                item: const ReaderItem(
                  id: 'item-empty',
                  title: '空简介书籍',
                  itemType: 'EPUB',
                  updatedAt: null,
                ),
                progress: null,
                chapters: const [],
                bookshelfBusy: false,
                onToggleBookshelf: () {},
                onReadChapter:
                    (chapterId, {required resume, int? charOffset}) {},
                onEditMetadata: () {},
                onExtractLocalMetadata: () => extractCalled = true,
                onMatchMetadata: () => matchCalled = true,
                onReparse: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('重新提取本地信息'));
      await tester.tap(find.text('在线匹配'));
      expect(extractCalled, isTrue);
      expect(matchCalled, isTrue);
    });
  });

  group('Admin config center reader scrape mappings', () {
    testWidgets('maps all 13 new reader config entries and sensitive flags', (
      tester,
    ) async {
      late AppLocalizations l10n;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final entries = <(String, String, bool)>[
        (
          'reader.local-metadata.extract-intro-chapter',
          'config.reader.localMetadataIntroChapter',
          false,
        ),
        ('reader.scrape.enabled', 'config.integration.reader.enabled', false),
        (
          'reader.scrape.auto-on-import',
          'config.integration.reader.autoOnImport',
          false,
        ),
        (
          'reader.scrape.proxy-url',
          'config.integration.reader.proxyUrl',
          false,
        ),
        (
          'reader.scrape.bangumi.enabled',
          'config.integration.reader.bangumiEnabled',
          false,
        ),
        (
          'reader.scrape.bangumi.url',
          'config.integration.reader.bangumiUrl',
          false,
        ),
        (
          'reader.scrape.google-books.enabled',
          'config.integration.reader.googleBooksEnabled',
          false,
        ),
        (
          'reader.scrape.google-books.url',
          'config.integration.reader.googleBooksUrl',
          false,
        ),
        (
          'reader.scrape.google-books.api-key',
          'config.integration.reader.googleBooksApiKey',
          true,
        ),
        (
          'reader.scrape.open-library.enabled',
          'config.integration.reader.openLibraryEnabled',
          false,
        ),
        (
          'reader.scrape.open-library.url',
          'config.integration.reader.openLibraryUrl',
          false,
        ),
        (
          'reader.scrape.custom.base-url',
          'config.integration.reader.customBaseUrl',
          false,
        ),
        (
          'reader.scrape.custom.api-key',
          'config.integration.reader.customApiKey',
          true,
        ),
      ];

      for (final (key, displayCode, expectedSensitive) in entries) {
        final entry = AdminConfigEntry(
          key: key,
          value: '',
          defaultValue: '',
          category: 'reader',
          surface: 'INTEGRATION',
          valueType: 'STRING',
          displayCode: displayCode,
          description: '',
          sensitive: false,
          sensitiveConfigured: false,
          editable: true,
          modifiedFromDefault: false,
          refreshScope: 'RUNTIME',
          updatedAt: '',
        );
        expect(
          adminConfigTitle(l10n, entry),
          isNot(l10n.adminConfigUnknownItem),
          reason: 'Config key $key should have a localized title',
        );
        expect(
          adminConfigIsSensitive(entry),
          expectedSensitive,
          reason: 'Config key $key sensitive mismatch',
        );
      }

      // 总开关关闭时，嵌套子开关与子项（如 reader.scrape.bangumi.enabled / url）均须同步置灰。
      const scrapeMaster = AdminConfigEntry(
        key: 'reader.scrape.enabled',
        value: 'false',
        defaultValue: 'false',
        category: 'reader',
        surface: 'INTEGRATION',
        valueType: 'BOOLEAN',
        displayCode: 'config.integration.reader.enabled',
        refreshScope: 'RUNTIME',
        updatedAt: '',
      );
      const bangumiEnabled = AdminConfigEntry(
        key: 'reader.scrape.bangumi.enabled',
        value: 'true',
        defaultValue: 'true',
        category: 'reader',
        surface: 'INTEGRATION',
        valueType: 'BOOLEAN',
        displayCode: 'config.integration.reader.bangumiEnabled',
        refreshScope: 'RUNTIME',
        updatedAt: '',
      );
      const bangumiUrl = AdminConfigEntry(
        key: 'reader.scrape.bangumi.url',
        value: 'https://api.bgm.tv',
        defaultValue: 'https://api.bgm.tv',
        category: 'reader',
        surface: 'INTEGRATION',
        valueType: 'STRING',
        displayCode: 'config.integration.reader.bangumiUrl',
        refreshScope: 'RUNTIME',
        updatedAt: '',
      );
      const all = [scrapeMaster, bangumiEnabled, bangumiUrl];
      expect(
        adminConfigIsParentDisabled(scrapeMaster, all, (e) => e.value),
        isFalse,
      );
      expect(
        adminConfigIsParentDisabled(bangumiEnabled, all, (e) => e.value),
        isTrue,
      );
      expect(
        adminConfigIsParentDisabled(bangumiUrl, all, (e) => e.value),
        isTrue,
      );
    });

    testWidgets(
      'MetadataSection renders localized LOCAL_EXTRACTED and UNMATCHED labels',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(960, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = _FakeReaderCenterController(const []);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authSessionStoreProvider.overrideWithValue(
                MemoryAuthSessionStore(),
              ),
              readerCenterControllerProvider.overrideWith(() => controller),
            ],
            child: MaterialApp(
              localizationsDelegates: kOmniNestLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('zh'),
              theme: OmniNestTheme.dark(),
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: MetadataSection(
                    items: [
                      ReaderItem(
                        id: 'b-1',
                        title: '示例图书一',
                        itemType: 'EPUB',
                        metadataStatus: 'LOCAL_EXTRACTED',
                        updatedAt: null,
                      ),
                      ReaderItem(
                        id: 'b-2',
                        title: '示例图书二',
                        itemType: 'PDF',
                        metadataStatus: 'UNMATCHED',
                        updatedAt: null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('本地已提取'), findsOneWidget);
        expect(find.textContaining('未匹配'), findsOneWidget);
        expect(find.textContaining('LOCAL_EXTRACTED'), findsNothing);
        expect(find.textContaining('UNMATCHED'), findsNothing);
      },
    );
  });
}
