import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/reader/domain/comic_models.dart';
import 'package:omninest/features/reader/presentation/widgets/book_detail_comic_section.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

List<ComicCatalogNode> _catalogFixture() => [
  const ComicCatalogNode(id: 'root', nodeType: 'ROOT', title: 'Root'),
  const ComicCatalogNode(
    id: 's1',
    nodeType: 'SEASON',
    title: 'Season 1',
    parentId: 'root',
  ),
  for (var i = 0; i < 300; i++)
    ComicCatalogNode(
      id: 'c$i',
      nodeType: 'CHAPTER',
      title: 'Chapter $i',
      parentId: 's1',
      sortOrder: i,
    ),
];

Widget _catalog() => BookDetailComicCatalog(
  manifest: ComicManifest(
    itemId: 'comic-1',
    sources: const [],
    catalog: _catalogFixture(),
    pages: const [],
  ),
  currentPageId: null,
  eyebrow: 'PLATES',
  heading: 'Plates',
);

Widget _wrap(Widget child) {
  return ProviderScope(
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: OmniNestTheme.light(),
      home: Scaffold(
        body: RefreshIndicator(
          strokeWidth: 2.5,
          onRefresh: () async {},
          child: CustomScrollView(
            slivers: [SliverToBoxAdapter(child: child)],
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('语义树启用下目录交互不触发 parentDataDirty 断言', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(_catalog()));
    await tester.pump();

    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -600),
      1000,
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 600),
      1000,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.unfold_less_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.unfold_more_rounded));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 150));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('清单占位切换为详情内容不触发语义断言', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(const Center(child: AppLoading())),
    );
    await tester.pump();
    await tester.pumpWidget(_wrap(_catalog()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
