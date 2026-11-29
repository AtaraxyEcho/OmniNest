import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/domain/reader_item.dart';
import 'package:omninest/features/reader/presentation/pages/reader_bookshelf_page.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_empty_state.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_shelf_row.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

const int _shelfCount = 200;

class _FakeBookshelfController extends ReaderBookshelfController {
  _FakeBookshelfController({
    this.loadedCount = _shelfCount,
    int? totalElements,
    this.hasMore = false,
    this.nextItem,
    this.failLoadMore = false,
  }) : totalElements = totalElements ?? loadedCount;

  final int loadedCount;
  final int totalElements;
  final bool hasMore;
  final ReaderItem? nextItem;
  final bool failLoadMore;
  int loadMoreCalls = 0;

  @override
  Future<ReaderBookshelfState> build() async {
    return ReaderBookshelfState(
      items: [
        for (var i = 0; i < loadedCount; i++)
          ReaderItem(
            id: 'item-$i',
            title: 'Book $i',
            itemType: 'EPUB',
            addedToBookshelf: true,
            updatedAt: null,
          ),
      ],
      page: 0,
      totalElements: totalElements,
      hasMore: hasMore,
    );
  }

  @override
  Future<void> loadMore() async {
    loadMoreCalls += 1;
    final current = state.asData?.value;
    if (current == null) return;
    if (failLoadMore) {
      state = AsyncData(
        current.copyWith(loadingMore: false, errorMessage: 'page failed'),
      );
      return;
    }
    if (nextItem == null) return;
    state = AsyncData(
      current.copyWith(
        items: <ReaderItem>[...current.items, nextItem!],
        page: current.page + 1,
        hasMore: false,
        loadingMore: false,
      ),
    );
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('书架搜索过滤加载窗口但保留服务端总数', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(
            () => _FakeBookshelfController(loadedCount: 3, totalElements: 200),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Book 2');
    await tester.pumpAndSettle();
    expect(find.text('200'), findsOneWidget);
    expect(
      tester.widgetList<ReaderShelfRow>(find.byType(ReaderShelfRow)),
      hasLength(1),
    );
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('筛选首页无匹配时自动续页直到找到结果', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = _FakeBookshelfController(
      loadedCount: 1,
      totalElements: 2,
      hasMore: true,
      nextItem: const ReaderItem(
        id: 'item-match',
        title: 'Match',
        itemType: 'EPUB',
        addedToBookshelf: true,
        updatedAt: null,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(() => controller),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Match');
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ReaderShelfRow, 'Match'), findsOneWidget);
    expect(controller.loadMoreCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('筛选续页失败后停止自动重试并保留明确重试入口', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = _FakeBookshelfController(
      loadedCount: 1,
      totalElements: 2,
      hasMore: true,
      failLoadMore: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(() => controller),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Missing');
    await tester.pumpAndSettle();

    expect(controller.loadMoreCalls, 1);
    expect(find.text('page failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(AppLoading), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(controller.loadMoreCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('书架列表只构建视口内的行', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(
            _FakeBookshelfController.new,
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final built =
        tester.widgetList<ReaderShelfRow>(find.byType(ReaderShelfRow)).length;
    expect(built, greaterThan(0));
    expect(
      built,
      lessThan(_shelfCount),
      reason: '外层若仍是页级 SingleChildScrollView，builder 惰性会失效',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('书架为空时展示空态且不报错', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(
            () => _FakeBookshelfController(loadedCount: 0),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReaderShelfRow), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('书架空态卡片收束宽度并贴顶水平居中', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(
            () => _FakeBookshelfController(loadedCount: 0),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cardFinder = find.byKey(ReaderEmptyState.cardKey);
    expect(cardFinder, findsOneWidget);
    final cardSize = tester.getSize(cardFinder);
    final cardRect = tester.getRect(cardFinder);
    final emptyRect = tester.getRect(find.byType(ReaderEmptyState));

    expect(
      cardSize.width,
      lessThanOrEqualTo(ReaderEmptyState.maxWidth),
      reason: '空态卡片不得随整页/SliverFillRemaining 被撑成通栏',
    );
    expect(
      cardSize.width,
      lessThan(emptyRect.width * 0.5),
      reason: '空态视觉范围应收束，而不是覆盖大半内容区',
    );
    final cardCenterX = cardRect.center.dx;
    final emptyCenterX = emptyRect.center.dx;
    expect(
      (cardCenterX - emptyCenterX).abs(),
      lessThan(8),
      reason: '空态卡片应在内容区内水平居中',
    );
    expect(
      cardRect.top - emptyRect.top,
      lessThan(48),
      reason: '空态应像书库一样贴内容区顶部，而不是在剩余高度中垂直居中',
    );
    expect(
      (cardRect.center.dy - emptyRect.center.dy).abs(),
      greaterThan(emptyRect.height * 0.15),
      reason: '空态卡片不应落在剩余高度的垂直中线附近',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('书架计数取服务端总数，不随已加载窗口变化', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 768);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerBookshelfControllerProvider.overrideWith(
            () => _FakeBookshelfController(loadedCount: 3, totalElements: 200),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: OmniNestTheme.dark(),
          home: const ReaderBookshelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 首页只落 3 条时，头部仍须显示书架真实数量。
    expect(find.text('200'), findsOneWidget);
    expect(
      tester.widgetList<ReaderShelfRow>(find.byType(ReaderShelfRow)).length,
      equals(3),
    );
    expect(tester.takeException(), isNull);
  });
}
