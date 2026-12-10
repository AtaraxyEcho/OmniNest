import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_repository.dart';
import 'package:omninest/features/files/presentation/pages/file_browser_page.dart';
import 'package:omninest/features/files/presentation/widgets/file_env_glyph.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 文件模块移动首页（方案一：位置/分区卡）行为测试。
void main() {
  late ProviderContainer container;
  late _SharedSpaceRepository repository;

  Widget host() {
    final router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder: (context, state) => const FileBrowserPage(),
        ),
        GoRoute(
          path: '/portal',
          builder:
              (context, state) =>
                  const SizedBox(key: Key('portal-destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        theme: OmniNestTheme.light(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        builder:
            (context, child) => MobileShellScope(hosted: true, child: child!),
      ),
    );
  }

  Future<void> pumpHost(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 860);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));
  }

  setUp(() {
    repository = _SharedSpaceRepository();
    container = ProviderContainer(
      overrides: [
        fileRepositoryProvider.overrideWithValue(repository),
        fileBrowserControllerProvider.overrideWith(
          () => _FakeFileBrowserController(_stateWithFiles()),
        ),
      ],
    );
    addTearDown(() => container.dispose());
  });

  testWidgets('首页：存储条 + 分类格 + 空间页签 + 内联根列表', (tester) async {
    await pumpHost(tester);

    // 原型 Files 首页结构：存储条、三分类格、我的文件/共享页签、内联列表。
    expect(find.text('存储用量'), findsOneWidget);
    expect(find.text('最近使用'), findsOneWidget);
    expect(find.text('我的收藏'), findsOneWidget);
    expect(find.text('共享给我'), findsOneWidget);
    expect(find.text('我的文件'), findsOneWidget);
    expect(find.text('共享空间'), findsOneWidget);

    // 内联根列表直接呈现当前空间根条目；首页态无 FAB。
    expect(find.text('Documents'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    // 「更多分区」经工具栏溢出钮打开，小屏大字号不溢出（滚动兜底）。
    await tester.tap(find.byTooltip('更多分区'));
    await tester.pumpAndSettle();
    expect(find.byType(SingleChildScrollView), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('行内更多打开统一动作抽屉且含详情入口', (tester) async {
    await pumpHost(tester);

    // 列表态行内 more（原 Inspector 入口）现走统一 ActionSheet。
    await tester.tap(find.byTooltip('更多操作').first);
    await tester.pumpAndSettle();

    // 抽屉以文件名为标题，并把详情作为最后一项保留。
    expect(find.text('Documents'), findsWidgets);
    expect(find.text('文件属性详情'), findsOneWidget);
    expect(find.text('重命名'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('共享空间显示最近更新与我上传的快捷筛选', (tester) async {
    await pumpHost(tester);
    expect(find.text('最近更新'), findsNothing);
    expect(find.text('我上传的'), findsNothing);

    await tester.tap(find.text('共享空间'));
    await tester.pumpAndSettle();
    expect(find.text('最近更新'), findsOneWidget);
    expect(find.text('我上传的'), findsOneWidget);

    await tester.tap(find.text('最近更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我上传的'));
    await tester.pumpAndSettle();

    final controller =
        container.read(fileBrowserControllerProvider.notifier)
            as _FakeFileBrowserController;
    expect(repository.requests, ['recent', 'uploaded']);
    expect(controller.currentState?.sharedUploadedByMe, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分区列表懒建：整页累积的条目不一次性全部构建', (tester) async {
    // 分页续载是追加语义。ListView(children:) 会即时构建已加载的每一行，
    // 300 条就是 300 个行 Widget；懒建后视口 + 缓存梯度只构建其中一小部分。
    container = ProviderContainer(
      overrides: [
        fileBrowserControllerProvider.overrideWith(
          () => _FakeFileBrowserController(_stateWithManyFiles(300)),
        ),
      ],
    );
    addTearDown(() => container.dispose());
    await pumpHost(tester);

    final built = tester.widgetList(find.byType(FileEnvRow)).length;
    expect(built, greaterThan(0), reason: '列表确实渲染了行');
    expect(built, lessThan(300), reason: '行必须由 builder 懒建');
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页工作区工具三行入口进入列表态', (tester) async {
    await pumpHost(tester);

    // 原型 `.tool-shortcuts`：外部存储 / 导入任务 / 上传队列。
    expect(find.text('工作区工具'), findsOneWidget);
    expect(find.text('外部存储'), findsOneWidget);
    expect(find.text('导入任务'), findsOneWidget);
    expect(find.text('上传队列'), findsOneWidget);
    // 分区数据未加载时副题回退到分区说明文案，不编造计数。
    expect(find.text('管理 OneDrive、WebDAV 等第三方存储挂载。'), findsOneWidget);

    await tester.tap(find.text('上传队列'));
    await tester.pumpAndSettle();
    expect(find.text('存储用量'), findsNothing, reason: '已离开首页态');
    expect(tester.takeException(), isNull);
  });

  testWidgets('托管平板宽度仍走触屏布局：不出现桌面侧栏', (tester) async {
    // 托管态与 Photos/Music/Reader 同规则：宽度只决定触屏内容的网格
    // 密度，桌面侧栏路径仅非托管窗口使用。
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.text('存储用量'), findsOneWidget, reason: '移动首页可见');
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_FileSidebar',
      ),
      findsNothing,
      reason: '托管平板不复用桌面侧栏',
    );
    // 托管平板内容按壳层 chrome 同宽（720）封顶居中：左缘 = (1280-720)/2 + 16。
    final labelRect = tester.getRect(find.text('存储用量'));
    expect(labelRect.left, closeTo(82, 2));
  });

  testWidgets('点分类卡进入列表态，返回行与系统返回都回首页', (tester) async {
    await pumpHost(tester);

    await tester.tap(find.text('最近使用'));
    await tester.pumpAndSettle();

    // 列表态：返回行出现，首页卸载。
    expect(find.byTooltip('返回'), findsOneWidget);
    expect(find.text('存储用量'), findsNothing, reason: '列表态不再显示首页');

    // 返回行回首页。
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('存储用量'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);

    // 再次进入列表态，系统返回手势也回首页而非直接跳门户。
    await tester.tap(find.text('我的收藏'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('存储用量'), findsOneWidget);
    expect(find.byKey(const Key('portal-destination')), findsNothing);

    // 首页态返回：历史栈已清空，直接离站回门户（不出现返回键失灵）。
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('portal-destination')), findsOneWidget);
  });
}

FileBrowserState _stateWithManyFiles(int count) {
  return FileBrowserState(
    files: List<FileNode>.generate(
      count,
      (index) => FileNode(
        id: 'folder-$index',
        parentId: null,
        name: 'Folder $index',
        isFolder: true,
        nodeType: 'FOLDER',
        normalizedPath: '/Folder $index',
        sizeBytes: 0,
        updatedAt: null,
      ),
    ),
    recycleBin: const <FileNode>[],
  );
}

FileBrowserState _stateWithFiles() {
  return const FileBrowserState(
    files: <FileNode>[
      FileNode(
        id: 'folder-1',
        parentId: null,
        name: 'Documents',
        isFolder: true,
        nodeType: 'FOLDER',
        normalizedPath: '/Documents',
        sizeBytes: 0,
        updatedAt: null,
      ),
    ],
    recycleBin: <FileNode>[],
  );
}

class _SharedSpaceRepository implements FileRepository {
  final requests = <String>[];

  @override
  Future<FileNodePage> listSharedSpaceFilesPage({
    String? parentId,
    bool onlyFolders = false,
    bool uploadedByMe = false,
    String? sort,
    int page = 0,
    int size = 10,
  }) async {
    requests.add(uploadedByMe ? 'uploaded' : 'recent');
    return FileNodePage(
      items: const [],
      page: page,
      size: size,
      totalElements: 0,
      totalPages: 0,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFileBrowserController extends FileBrowserController {
  _FakeFileBrowserController(this.initialState);

  final FileBrowserState initialState;
  final sharedActions = <String>[];

  FileBrowserState? get currentState => state.asData?.value;

  @override
  Future<FileBrowserState> build() async => initialState;

  @override
  Future<void> switchSpace(String newSpaceType) async {
    final current = state.asData?.value ?? initialState;
    state = AsyncData(current.copyWith(spaceType: newSpaceType));
  }

  Future<void> showSharedRecent() async {
    sharedActions.add('recent');
    final current = state.asData?.value ?? initialState;
    state = AsyncData(
      current.copyWith(spaceType: 'SHARED', sharedSort: 'updatedAt,desc'),
    );
  }

  Future<void> showSharedUploadedByMe() async {
    sharedActions.add('uploaded');
    final current = state.asData?.value ?? initialState;
    state = AsyncData(
      current.copyWith(spaceType: 'SHARED', sharedUploadedByMe: true),
    );
  }

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {
    // 测试假体：仅记录分区切换，不发网络请求。
    state = AsyncData(state.asData?.value ?? initialState);
  }
}
