import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/core/auth/auth_session_store_base.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_controller.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/pages/reader_bookshelf_page.dart';
import 'package:omninest/features/reader/presentation/pages/reader_center_page.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_library_cards.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_scaffold.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_search_field.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_space_content.dart';

ReaderItem _item(String id, {bool added = false}) => ReaderItem(
  id: id,
  title: id,
  itemType: 'EPUB',
  addedToBookshelf: added,
  updatedAt: null,
);

class _CenterController extends ReaderCenterController {
  int resetCalls = 0;

  @override
  Future<ReaderCenterState> build() async => ReaderCenterState(
    dashboard: ReaderDashboard.empty(),
    items: [_item('library-book')],
    searchQuery: '',
  );

  @override
  Future<void> refresh() async {}

  void applyFilter() {
    final current = state.asData!.value;
    state = AsyncData(
      current.copyWith(
        searchQuery: 'filtered',
        librarySegment: ReaderLibrarySegment.comics,
      ),
    );
  }

  @override
  void resetLibraryFilters() {
    resetCalls += 1;
    final current = state.asData!.value;
    state = AsyncData(
      current.copyWith(
        searchQuery: '',
        librarySegment: ReaderLibrarySegment.all,
      ),
    );
  }
}

class _ShelfController extends ReaderBookshelfController {
  @override
  Future<ReaderBookshelfState> build() async =>
      const ReaderBookshelfState(items: <ReaderItem>[], totalElements: 0);
}

void main() {
  testWidgets('托管阅读可在在读、书库、书架之间显式切换', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/reader?view=library',
      routes: [
        GoRoute(
          path: '/reader',
          builder:
              (context, state) =>
                  MobileShellScope(hosted: true, child: ReaderCenterPage()),
        ),
        GoRoute(
          path: '/reader/bookshelf',
          builder:
              (context, state) => const MobileShellScope(
                hosted: true,
                child: ReaderBookshelfPage(),
              ),
        ),
      ],
    );
    addTearDown(router.dispose);

    final center = _CenterController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionStoreProvider.overrideWithValue(MemoryAuthSessionStore()),
          readerCenterControllerProvider.overrideWith(() => center),
          readerBookshelfControllerProvider.overrideWith(_ShelfController.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: OmniNestTheme.dark(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReaderLibraryGridCard), findsOneWidget);
    expect(find.byType(ReaderSearchField), findsOneWidget);
    expect(find.byTooltip('加入书架'), findsOneWidget);

    Finder tabLabel(String label) => find.descendant(
      of: find.byType(MobileSegmentedControl<ReaderHostedView>),
      matching: find.text(label),
    );

    center.applyFilter();
    await tester.pump();
    await tester.tap(tabLabel('在读'));
    await tester.pumpAndSettle();
    expect(center.resetCalls, 1);
    expect(find.byType(ReaderSpaceContent), findsOneWidget);
    expect(find.byType(ReaderSearchField), findsNothing);
    // 阅读首页按原型不挂顶部分段条，经页内「书架」入口进入书架页。
    expect(find.byType(MobileSegmentedControl<ReaderHostedView>), findsNothing);

    await tester.ensureVisible(find.text('书架').first);
    await tester.tap(find.text('书架').first);
    await tester.pumpAndSettle();

    expect(find.byType(ReaderBookshelfPage), findsOneWidget);
    expect(find.byType(ReaderSearchField), findsOneWidget);
    expect(tester.getTopLeft(find.byType(TextField)).dx, 20);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.fillColor, MobileEnvPalette.dark.surfaceTint);
    expect(
      (field.decoration!.border as OutlineInputBorder).borderRadius,
      BorderRadius.circular(16),
    );
    expect(tester.takeException(), isNull);
  });
}
