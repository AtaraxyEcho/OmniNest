import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/features/files/media_import_ui.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';
import 'package:omninest/features/photos/domain/photo_repository.dart';
import 'package:omninest/features/photos/presentation/pages/photos_page.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_empty_state.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_library_import_action.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

class _StubPhotoRepository implements PhotoRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _FakePhotoCenterController extends PhotoCenterController {
  @override
  Future<PhotoCenterState> build() async => PhotoCenterState.empty();

  @override
  Future<void> refresh() async {}

  @override
  Future<void> loadTimeline({bool force = false}) async {}
}

Future<ProviderContainer> _pumpHostedPhotos(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    initialLocation: '/photos',
    routes: [
      GoRoute(
        path: '/photos',
        builder:
            (context, state) =>
                const MobileShellScope(hosted: true, child: PhotosPage()),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
        photoCenterControllerProvider.overrideWith(
          () => _FakePhotoCenterController(),
        ),
        photoRepositoryProvider.overrideWithValue(_StubPhotoRepository()),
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
  return ProviderScope.containerOf(tester.element(find.byType(PhotosPage)));
}

void main() {
  testWidgets('托管照片页在普通浏览时显示导入入口', (tester) async {
    await _pumpHostedPhotos(tester);

    expect(find.byType(MediaImportButton), findsOneWidget);
  });

  testWidgets('托管照片页在多选时隐藏导入入口', (tester) async {
    final container = await _pumpHostedPhotos(tester);
    container
        .read(photoCenterControllerProvider.notifier)
        .toggleSelectionMode();
    await tester.pumpAndSettle();

    expect(find.byType(MediaImportButton), findsNothing);
  });

  testWidgets('空书库空态提供导入书籍主按钮', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: OmniNestTheme.dark(),
          home: const Scaffold(
            body: ReaderEmptyState(
              title: '这里还没有内容',
              subtitle: '支持 EPUB、TXT、CBZ、ZIP、PDF',
              icon: Icons.library_books_outlined,
              action: ReaderLibraryImportAction(
                style: ImportButtonStyle.filledButton,
                label: '导入书籍',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('导入书籍'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(MediaImportButton), findsOneWidget);
  });
}
