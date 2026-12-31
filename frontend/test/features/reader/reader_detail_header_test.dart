// 托管书籍详情页头回归（原型 `.rd-top`：返回 + 滚动后淡入的标题 + 编辑，
// 两枚 48 圆钮、图标走样例同源矢量；「更多」下沉到动作排并收进浮层）。
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/mobile_shell/mobile_shell_form.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/application/reader_book_provider.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_local_progress.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_item_detail_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_metadata_edit_page.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_top_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_book_manage_sheet.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_action_sheet.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 44dp 状态栏：Android 手机实测档，用真实 view padding 注入而非页面内猜测。
const double _statusBarInset = 44;

final _user = UserProfile(
  id: 'u1',
  username: 'tester',
  role: 'ADMIN',
  permissions: const {
    'media:write',
    'media:library:manage',
    'activity:write',
    'media:read',
  },
);

class _FakeAuthSessionNotifier extends AuthSessionNotifier {
  @override
  Future<AuthSessionState> build() async => AuthSessionState(user: _user);
}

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

ReaderItemDetail _bookDetail({String itemType = 'EPUB'}) {
  return ReaderItemDetail(
    item: ReaderItem(
      id: 'book-1',
      title: 'The Art of Stillness',
      itemType: itemType,
      authorName: 'Pico Iyer',
      description: 'A thoughtful meditation on sitting still.',
      progressPercent: 0.64,
      addedToBookshelf: false,
      updatedAt: null,
    ),
  );
}

ParsedBook _manifest() {
  return ParsedBook(
    title: 'The Art of Stillness',
    chapters: [
      for (var index = 0; index < 3; index++)
        ParsedChapter(
          number: index + 1,
          title:
              const [
                'A quiet beginning',
                'The shape of attention',
                'Room to breathe',
              ][index],
          xhtmlContent: '<p>body $index</p>',
          charCount: 120,
          sourceStartOffset: index * 120,
          sourceEndOffset: (index + 1) * 120,
        ),
    ],
  );
}

Future<void> _pumpHostedDetail(
  WidgetTester tester, {
  String itemType = 'EPUB',
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: _statusBarInset, bottom: 34);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);

  final router = GoRouter(
    initialLocation: '/reader/items/book-1',
    routes: [
      GoRoute(
        path: '/reader',
        builder: (context, state) => const Scaffold(body: SizedBox.shrink()),
      ),
      GoRoute(
        path: '/reader/items/:itemId',
        builder:
            (context, state) => MobileHostedRoute(
              child: ReaderItemDetailPage(
                itemId: state.pathParameters['itemId']!,
              ),
            ),
      ),
      GoRoute(
        path: '/reader/items/:itemId/metadata',
        builder: (context, state) => const Scaffold(body: Text('元数据编辑页桩')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionProvider.overrideWith(_FakeAuthSessionNotifier.new),
        readerItemDetailProvider(
          'book-1',
        ).overrideWith((ref) async => _bookDetail(itemType: itemType)),
        parsedBookProvider('book-1').overrideWith((ref) async => _manifest()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        theme: OmniNestTheme.dark(),
      ),
    ),
  );
  await tester.pumpAndSettle();

  // 桩必须落在托管分支上：否则本页用例会在桌面详情视图里空转。
  expect(
    MobileShellScope.isHosted(tester.element(find.byType(BookDetailTopBar))),
    isTrue,
  );
}

void main() {
  setUp(() => ReaderLocalProgress.init(_FakeReaderLocalProgressStore()));

  testWidgets('顶栏左右两枚 48 圆钮，图标走样例同源矢量', (tester) async {
    await _pumpHostedDetail(tester);

    final circles = find.descendant(
      of: find.byType(BookDetailTopBar),
      matching: find.byType(MobileGlassIconButton),
    );
    expect(circles, findsNWidgets(2), reason: '原型顶栏只有返回与编辑两枚圆钮');

    final back = tester.getRect(circles.first);
    final edit = tester.getRect(circles.last);
    expect(back.width, 48);
    expect(back.height, 48);
    // 原型 `.rd-top` 横向内衬 14。
    expect(back.left, 14);
    expect(edit.right, 390 - 14);

    expect(
      find.descendant(of: circles, matching: find.byType(OmniIcon)),
      findsNWidgets(2),
      reason: '返回与编辑用 OmniIcons，不留 Material 图标',
    );
    expect(
      find.descendant(
        of: circles.first,
        matching: find.byIcon(Icons.arrow_back_rounded),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('顶栏让开状态栏，返回钮不被压住', (tester) async {
    await _pumpHostedDetail(tester);

    final back = tester.getRect(
      find
          .descendant(
            of: find.byType(BookDetailTopBar),
            matching: find.byType(MobileGlassIconButton),
          )
          .first,
    );
    expect(
      back.top,
      greaterThanOrEqualTo(_statusBarInset),
      reason: '返回钮顶缘必须在状态栏之下',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('顶栏不再挂更多，编辑直接打开元数据面板', (tester) async {
    await _pumpHostedDetail(tester);

    // 更多下沉到动作排，顶栏只留返回与编辑。
    final topBarMore = find.descendant(
      of: find.byType(BookDetailTopBar),
      matching: find.byTooltip('更多操作'),
    );
    expect(topBarMore, findsNothing);

    await tester.tap(find.byTooltip('编辑元数据'));
    await tester.pumpAndSettle();

    final metadata = tester.widget<ReaderMetadataEditPage>(
      find.byType(ReaderMetadataEditPage),
    );
    expect(metadata.itemId, 'book-1');
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      GoRouter.of(
        tester.element(find.byType(ReaderMetadataEditPage)),
      ).state.uri.path,
      '/reader/items/book-1',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('更多面板收纳阅读动作并可进入管理书籍', (tester) async {
    await _pumpHostedDetail(tester);

    await tester.tap(find.byTooltip('更多操作'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderDetailActionSheet), findsOneWidget);
    // 面板与动作排同屏：书架胶囊也写着「加入书架」，断言必须收在面板子树里。
    final sheet = find.byType(ReaderDetailActionSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('设置阅读状态（在读）')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('加入自定义书单')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('加入书架')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('复制链接')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('管理书籍')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('从书库移除')),
      findsOneWidget,
    );

    await tester.tap(find.text('管理书籍'));
    await tester.pumpAndSettle();

    expect(find.byType(ReaderBookManageSheet), findsOneWidget);
    expect(find.text('重新解析'), findsOneWidget);
    expect(find.text('文件'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('书名按样例衬线 32 常规字重', (tester) async {
    await _pumpHostedDetail(tester);

    // 身份区标题是 `.rd-hero h1`（400 / 32）；顶栏标题是另一份 13px 文案。
    final titles =
        tester
            .widgetList<Text>(find.text('The Art of Stillness'))
            .where((text) => text.style?.fontSize == 32)
            .toList();
    expect(titles, hasLength(1));
    expect(titles.single.style?.fontWeight, FontWeight.w400);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PDF 托管详情同样走顶栏两枚圆钮', (tester) async {
    await _pumpHostedDetail(tester, itemType: 'PDF');

    final circles = find.descendant(
      of: find.byType(BookDetailTopBar),
      matching: find.byType(MobileGlassIconButton),
    );
    expect(circles, findsNWidgets(2));
    expect(
      tester.getRect(circles.first).top,
      greaterThanOrEqualTo(_statusBarInset),
    );
    expect(find.byType(ReaderDetailActionSheet), findsNothing);
    expect(find.text('返回'), findsNothing, reason: '托管态不再用通栏文字返回条');
    expect(tester.takeException(), isNull);
  });
}
