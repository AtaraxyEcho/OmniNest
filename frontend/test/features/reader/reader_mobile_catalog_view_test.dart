import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/reader/application/reader_bookshelf_view_controller.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_detail_header.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_tiles.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_mobile_catalog_view.dart';

ReaderItem _sampleItem(
  String id,
  String title, {
  String author = 'Author',
  String itemType = 'EPUB',
  double progress = 0,
  bool onShelf = false,
}) {
  return ReaderItem(
    id: id,
    title: title,
    authorName: author,
    itemType: itemType,
    progressPercent: progress,
    addedToBookshelf: onShelf,
    updatedAt: DateTime(2025, 1, 1),
  );
}

void main() {
  testWidgets('移动端书架页按原型展示单层顶栏、3列网格、状态计数与多选批量栏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final items = [
      _sampleItem(
        '1',
        '链锯人',
        author: '藤本树',
        itemType: 'COMIC',
        progress: 0.14,
        onShelf: true,
      ),
      _sampleItem('2', '战争与和平', author: '托尔斯泰', progress: 0.95, onShelf: true),
      _sampleItem('3', '西游记', author: '吴承恩', progress: 0, onShelf: true),
    ];

    var currentView = const ReaderBookshelfViewState(
      layout: ReaderShelfLayout.grid,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          theme: OmniNestTheme.from(AppThemePalette.dark),
          home: MobileShellScope(
            hosted: true,
            child: StatefulBuilder(
              builder:
                  (context, setState) => ReaderMobileCatalogView(
                    isShelfPage: true,
                    title: '书架',
                    allItems: items,
                    filteredItems: items,
                    view: currentView,
                    headerAction: MobileGlassIconButton(
                      tooltip: '浏览书库',
                      vector: OmniIcons.plus,
                      onPressed: () {},
                    ),
                    onBack: () {},
                    onRefresh: () async {},
                    onSearch: (_) {},
                    onStatus: (_) {},
                    onType: (_) {},
                    onGenre: (_) {},
                    onSort: (_) {},
                    onSelectLayout:
                        (next) => setState(
                          () =>
                              currentView = currentView.copyWith(layout: next),
                        ),
                    onClearFilters: () {},
                    onOpenItem: (_) {},
                    onToggleBookshelf: (_) async {},
                    onMarkReadSingle: (_) async {},
                    onMarkUnreadSingle: (_) async {},
                    onMarkSelectedRead: (_) async {},
                    onBulkShelfAction: (_) async {},
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 单层顶栏 + 3 列网格卡片 + 顶部三段控件
    expect(find.byType(ReaderDetailHeader), findsOneWidget);
    expect(find.byType(ReaderMobileCoverTile), findsNWidgets(3));
    final firstRect = tester.getRect(find.byType(ReaderMobileCoverTile).at(0));
    final thirdRect = tester.getRect(find.byType(ReaderMobileCoverTile).at(2));
    expect(firstRect.top, closeTo(thirdRect.top, 0.5));

    // 点击选择进入多选态，弹出两行批量工具栏
    final l10n = AppLocalizations.of(
      tester.element(find.byType(ReaderMobileCatalogView)),
    );
    await tester.tap(find.text(l10n.searchFooterSelect));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderMobileBulkBar), findsOneWidget);

    // 退出多选后切换到列表视图
    await tester.tap(find.text(l10n.readerDone));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderMobileBulkBar), findsNothing);

    await tester.tap(find.byTooltip(l10n.filesViewList));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderMobileListRow), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
