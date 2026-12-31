import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:omninest/app/desktop/desktop_router_scope.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/pages/desktop_files_page.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_dialogs.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_repository.dart';
import 'package:omninest/features/files/presentation/pages/file_preview_page.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

import '../../app/desktop/desktop_test_harness.dart';

/// 桌面文件弹窗审计：重命名、永久删除、分享与预览均走 DesktopFilesPage，
/// 断言新版 DesktopDialog 的尺寸、Esc/遮罩关闭与控制器生命周期。
class _MockFileRepository extends Mock implements FileRepository {
  @override
  Future<FileMediaInfo> mediaInfo(String fileId) async => const FileMediaInfo();
}

const _seedFile = FileNode(
  id: 'file-1',
  parentId: null,
  name: 'notes.txt',
  isFolder: false,
  nodeType: 'FILE',
  normalizedPath: '/notes.txt',
  sizeBytes: 1024,
  mimeType: 'text/plain',
  updatedAt: null,
);

void main() {
  late ProviderContainer container;
  late _MockFileRepository repository;

  void stubRepository() {
    when(
      () => repository.renameFile(
        fileId: any(named: 'fileId'),
        name: any(named: 'name'),
      ),
    ).thenAnswer((_) async => _seedFile);
    when(() => repository.deleteFile(any())).thenAnswer((_) async {});
    when(() => repository.purgeFile(any())).thenAnswer(
      (_) async => const TaskSubmission(taskId: 'purge-1', status: 'QUEUED'),
    );
    when(
      () => repository.listFavoriteFiles(),
    ).thenAnswer((_) async => const <FileNode>[]);
    when(
      () => repository.addFavorite(any()),
    ).thenAnswer((_) async => _seedFile);
    when(() => repository.removeFavorite(any())).thenAnswer((_) async {});
    when(
      () => repository.loadTextPreview(any()),
    ).thenAnswer((_) async => 'preview content');
  }

  Future<void> pumpDesktop(
    WidgetTester tester, {
    FileManagerSection section = FileManagerSection.allFiles,
    FileBrowserViewMode viewMode = FileBrowserViewMode.list,
    Size surface = const Size(1440, 900),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = surface;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    repository = _MockFileRepository();
    stubRepository();
    final state = FileBrowserState(
      section: section,
      viewMode: viewMode,
      files: const <FileNode>[_seedFile],
      recycleBin:
          section == FileManagerSection.recycleBin
              ? const <FileNode>[_seedFile]
              : const <FileNode>[],
      fileTotalElements: 1,
      fileTotalPages: 1,
    );
    container = ProviderContainer(
      overrides: [
        ...desktopSeedOverrides(),
        fileRepositoryProvider.overrideWithValue(repository),
        realtimeCoordinatorProvider.overrideWith((ref) => null),
        userCapabilitiesProvider.overrideWithValue(
          const UserCapabilities(
            canBrowseContent: true,
            canContributeContent: true,
            canManageOwnActivity: true,
            canManagePreferences: true,
            canManageAccount: true,
            canUseBackdropLibrary: true,
            canUploadBackdrop: true,
            canViewOwnTasks: true,
            canAdminTasks: false,
            canManageMediaLibrary: false,
            canManagePhotos: false,
            canAdminUsers: false,
            canReadSystemConfig: false,
            canManageSystemConfig: false,
            canAccessAdminConsole: false,
            canSharedBrowse: true,
            canSharedUpload: true,
            canReadWeather: false,
            canReportLocation: false,
            canManageTwoFactor: false,
            canReadActivity: true,
          ),
        ),
        fileBrowserControllerProvider.overrideWith(
          () => _SeededController(state),
        ),
      ],
    );
    addTearDown(container.dispose);

    late final GoRouter router;
    router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder:
              (context, state) => DesktopRouterScope(
                router: router,
                child: const DesktopShellScope(
                  hosted: false,
                  child: DesktopFilesPage(),
                ),
              ),
        ),
        GoRoute(
          path: '/files/preview/:id',
          builder: (context, state) => const FilePreviewPage(file: _seedFile),
        ),
      ],
    );
    addTearDown(router.dispose);
    final theme = DesktopTheme.resolve(isDark: true);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: theme,
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          builder:
              (context, child) => ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: Scaffold(body: child),
              ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump(const Duration(milliseconds: 320));
    expect(tester.takeException(), isNull, reason: '桌面文件页基线渲染无异常');
    expect(find.text('notes.txt'), findsOneWidget);
  }

  void expectDialogBounded(WidgetTester tester, {double maxWidth = 480}) {
    final dialog = find.byType(DesktopDialog);
    expect(dialog, findsOneWidget);
    final widget = tester.widget<DesktopDialog>(dialog);
    expect(widget.width, lessThanOrEqualTo(maxWidth));
    final size = tester.getSize(
      find.descendant(of: dialog, matching: find.byType(Material)).first,
    );
    expect(size.width, lessThanOrEqualTo(maxWidth));
    expect(size.width, lessThan(1000));
    expect(size.height, lessThan(860));
  }

  Future<void> invokeRowMenu(
    WidgetTester tester,
    String label, {
    String rowName = 'notes.txt',
  }) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    try {
      final rowTarget = find.text(rowName);
      await gesture.moveTo(tester.getCenter(rowTarget));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      final menuBtn = find.byTooltip('Open file menu');
      if (menuBtn.evaluate().isNotEmpty) {
        await tester.tap(menuBtn.first);
      } else {
        await tester.tapAt(
          tester.getCenter(rowTarget),
          buttons: kSecondaryButton,
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
    } finally {
      await gesture.removePointer();
    }
    final menu = container.read(desktopShellProvider).menu;
    expect(menu, isNotNull);
    final item = menu!.items.firstWhere((item) => item.label == label);
    expect(item.onPressed, isNotNull);
    item.onPressed!.call();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
  }

  testWidgets('重命名：460 有界弹窗，提交与 Esc 关闭后退场无异常', (tester) async {
    // 列表态重命名已升级为就地行内编辑，网格态保留 460 有界弹窗。
    await pumpDesktop(tester, viewMode: FileBrowserViewMode.grid);

    await invokeRowMenu(tester, 'Rename');
    expectDialogBounded(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(DesktopDialog),
        matching: find.byType(TextField),
      ),
      'renamed.txt',
    );
    await tester.tap(find.widgetWithText(DesktopButton, 'Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopDialog), findsNothing);
    verify(
      () => repository.renameFile(fileId: 'file-1', name: 'renamed.txt'),
    ).called(1);

    await invokeRowMenu(tester, 'Rename', rowName: 'renamed.txt');
    expectDialogBounded(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopDialog), findsNothing);
  });

  testWidgets('点击遮罩可关闭桌面弹窗', (tester) async {
    await pumpDesktop(tester, viewMode: FileBrowserViewMode.grid);
    await invokeRowMenu(tester, 'Rename');
    expect(find.byType(DesktopDialog), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopDialog), findsNothing);
  });

  testWidgets('回收站永久删除：确认弹窗有界且确认后干净关闭', (tester) async {
    await pumpDesktop(tester, section: FileManagerSection.recycleBin);
    await invokeRowMenu(tester, 'Delete forever');
    expectDialogBounded(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(DesktopDialog),
        matching: find.widgetWithText(DesktopButton, 'Delete forever'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopDialog), findsNothing);
    verify(() => repository.purgeFile('file-1')).called(1);
  });

  testWidgets('分享面板有界且 Esc 关闭无异常', (tester) async {
    await pumpDesktop(tester);
    await invokeRowMenu(tester, 'Share');
    expectDialogBounded(tester, maxWidth: 620);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopDialog), findsNothing);
  });

  testWidgets('预览走桌面详情路由且返回后 Files 仍在场', (tester) async {
    await pumpDesktop(tester);
    await invokeRowMenu(tester, 'Open');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(FilePreviewPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(FilePreviewPage))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(DesktopFilesPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Quick look in side panel 写入桌面详情坞而非旧 Inspector dock', (
    tester,
  ) async {
    await pumpDesktop(tester);
    await invokeRowMenu(tester, 'Quick look in side panel');
    final detail = container.read(desktopShellProvider).detail;
    expect(detail?.title, 'notes.txt');
    expect(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_InspectorDock',
      ),
      findsNothing,
    );
  });

  testWidgets('收藏乐观更新：服务器确认前状态即时翻转', (tester) async {
    await pumpDesktop(tester);
    final gate = Completer<void>();
    when(() => repository.addFavorite(any())).thenAnswer((_) async {
      await gate.future;
      return _seedFile;
    });

    await invokeRowMenu(tester, 'Favorite');
    expect(
      container.read(fileBrowserControllerProvider).asData?.value.favoriteIdSet,
      contains('file-1'),
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('收藏切换不触发 busy 门控闪烁', (tester) async {
    await pumpDesktop(tester);
    final busySpikes = <bool>[];
    container.listen(
      fileBrowserControllerProvider.select(
        (async) => async.asData?.value.isBusy,
      ),
      (_, next) {
        if (next == true) busySpikes.add(true);
      },
    );

    await invokeRowMenu(tester, 'Favorite');
    await tester.pumpAndSettle();
    verify(() => repository.addFavorite('file-1')).called(1);
    expect(busySpikes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('英文桌面壳层个人/共享入口无溢出', (tester) async {
    await pumpDesktop(tester);
    expect(find.byTooltip('Personal Space'), findsOneWidget);
    expect(find.byTooltip('Shared Space'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('新建文件夹为就地草稿行，Esc 取消无异常', (tester) async {
    await pumpDesktop(tester);
    await tester.tap(find.text('New Folder'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.byType(DesktopDialog), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _SeededController extends FileBrowserController {
  _SeededController(this.initialState);

  final FileBrowserState initialState;

  @override
  Future<FileBrowserState> build() async => initialState;

  @override
  Future<void> loadSection(
    FileManagerSection section, {
    bool background = false,
  }) async {}

  @override
  Future<void> refreshForRealtime() async {}
}
