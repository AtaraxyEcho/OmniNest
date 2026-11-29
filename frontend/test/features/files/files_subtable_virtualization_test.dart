import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/realtime_providers.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/presentation/pages/file_browser_page.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 托管子页虚拟化：共享列表与 FeaturePage 行列表都按可见窗口构建，
/// 模块头固定在正文之外，滚动时保持在场。
void main() {
  testWidgets('共享给我长列表按可见窗口构建并回收首行', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        fileBrowserControllerProvider.overrideWith(
          () => _SeededController(_stateWithSharedRows(120)),
        ),
        realtimeCoordinatorProvider.overrideWith((ref) => null),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder:
              (context, state) => const MobileShellScope(
                hosted: true,
                child: Scaffold(body: FileBrowserPage()),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: OmniNestTheme.light(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('shared-0.txt'), findsOneWidget);
    expect(_builtRows('shared-'), lessThan(40));
    final position =
        Scrollable.of(tester.element(find.text('shared-0.txt'))).position;
    for (
      var attempt = 0;
      attempt < 10 && position.pixels < position.maxScrollExtent;
      attempt++
    ) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }

    expect(find.text('shared-119.txt'), findsOneWidget);
    expect(find.text('shared-0.txt'), findsNothing);
    expect(find.byType(MobileModuleHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('最近使用 FeaturePage 长列表按可见窗口构建', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        fileBrowserControllerProvider.overrideWith(
          () => _SeededController(_stateWithRecentRows(120)),
        ),
        realtimeCoordinatorProvider.overrideWith((ref) => null),
      ],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/files',
      routes: [
        GoRoute(
          path: '/files',
          builder:
              (context, state) => const MobileShellScope(
                hosted: true,
                child: Scaffold(body: FileBrowserPage()),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: OmniNestTheme.light(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('recent-0.txt'), findsOneWidget);
    expect(_builtRows('recent-'), lessThan(40));
    final position =
        Scrollable.of(tester.element(find.text('recent-0.txt'))).position;
    for (
      var attempt = 0;
      attempt < 10 && position.pixels < position.maxScrollExtent;
      attempt++
    ) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }

    expect(find.text('recent-99.txt'), findsOneWidget);
    expect(find.text('recent-0.txt'), findsNothing);
    expect(find.byType(MobileModuleHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

int _builtRows(String prefix) {
  return find
      .byWidgetPredicate(
        (widget) => widget is Text && (widget.data ?? '').startsWith(prefix),
      )
      .evaluate()
      .length;
}

FileBrowserState _stateWithSharedRows(int count) {
  return FileBrowserState(
    section: FileManagerSection.sharedWithMe,
    mobileSubpage: true,
    files: const <FileNode>[],
    recycleBin: const <FileNode>[],
    sharedWithMe: [
      for (var index = 0; index < count; index++)
        SharedFileItem(
          shareId: 'share-$index',
          ownerUserId: 'owner-$index',
          sharedAt: null,
          expiresAt: null,
          file: FileNode(
            id: 'file-shared-$index',
            parentId: null,
            name: 'shared-$index.txt',
            isFolder: false,
            nodeType: 'FILE',
            normalizedPath: '/shared-$index.txt',
            sizeBytes: 1024,
            updatedAt: null,
          ),
        ),
    ],
  );
}

FileBrowserState _stateWithRecentRows(int count) {
  return FileBrowserState(
    section: FileManagerSection.recent,
    mobileSubpage: true,
    files: const <FileNode>[],
    recycleBin: const <FileNode>[],
    recentFiles: [
      for (var index = 0; index < count; index++)
        FileNode(
          id: 'recent-$index',
          parentId: null,
          name: 'recent-$index.txt',
          isFolder: false,
          nodeType: 'FILE',
          normalizedPath: '/recent-$index.txt',
          sizeBytes: 1024,
          updatedAt: null,
        ),
    ],
  );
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
