// 托管影视胶囊行与状态筛选面板回归：排序/收藏胶囊按样例 `.chip`（r11、
// 短标签档 10px、半透明 tint 底、gap 7、行高 38），酸绿选中态，状态筛选落
// `.glass-sheet` 实底面板并以行族呈现选项。
//
// 桩不外包页边距：样例 20px 页边距由所在分区页的 sliver 承担，
// 见 movie_hosted_section_inset_test.dart。
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/features/video/application/movie_center_state.dart';
import 'package:omninest/features/video/presentation/widgets/redesign/movie_redesign_mobile_chips.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

Future<void> _pump(
  WidgetTester tester, {
  MovieSortBy sortBy = MovieSortBy.dateAdded,
  MovieLibraryFilter filter = MovieLibraryFilter.all,
  ValueChanged<MovieSortBy>? onSortBy,
  ValueChanged<MovieLibraryFilter>? onFilter,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: OmniNestTheme.from(AppThemePalette.dark),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      home: MobileShellScope(
        hosted: true,
        child: Scaffold(
          backgroundColor: MobileEnvPalette.dark.stage,
          body: Center(
            child: MovieRedesignMobileChips(
              sortBy: sortBy,
              onSortBy: onSortBy ?? (_) {},
              favoritesOnly: false,
              onFavoritesOnly: (_) {},
              filter: filter,
              onFilter: onFilter ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 单个胶囊的按压层：按标签定位，避免用遍历顺序猜是哪一颗。
Finder _chipInkWell(String label) {
  final finder = find.ancestor(
    of: find.text(label),
    matching: find.byType(InkWell),
  );
  expect(finder.evaluate(), hasLength(1), reason: '$label 只应有一个按压层');
  return finder;
}

Material _chipMaterial(WidgetTester tester, String label) {
  final candidates =
      find
          .ancestor(of: find.text(label), matching: find.byType(Material))
          .evaluate()
          .map((element) => element.widget as Material)
          .where((material) => material.shape is RoundedRectangleBorder)
          .toList();
  expect(candidates, hasLength(1), reason: '$label 只应有一个胶囊容器');
  return candidates.single;
}

Material _segmentMaterial(WidgetTester tester, String label) {
  final candidates =
      find
          .ancestor(of: find.text(label), matching: find.byType(Material))
          .evaluate()
          .map((element) => element.widget as Material)
          .where((material) => material.borderRadius != null)
          .toList();
  expect(candidates, hasLength(1), reason: '$label 只应有一个分段容器');
  return candidates.single;
}

void main() {
  testWidgets('排序分段选中用暗玻璃档，收藏胶囊用玻璃底与发丝线', (tester) async {
    await _pump(tester);

    final selected = _segmentMaterial(tester, '最新');
    final plain = _segmentMaterial(tester, '评分');
    expect(selected.color, MobileSurfaceTokens.segSelectedDarkGlass);
    expect(plain.color, Colors.transparent);
    expect(selected.borderRadius, BorderRadius.circular(10));
    expect(plain.borderRadius, BorderRadius.circular(10));

    final fav = _chipMaterial(tester, '我的收藏');
    final favShape = fav.shape as RoundedRectangleBorder;
    expect(fav.color, MobileEnvPalette.dark.surfaceTint);
    expect(favShape.side.color, MobileEnvPalette.dark.line09);
    expect(favShape.borderRadius, const BorderRadius.all(Radius.circular(11)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('分段与收藏胶囊字号、间距和高度符合移动端基线', (tester) async {
    await _pump(tester);

    expect(tester.widget<Text>(find.text('评分')).style?.fontSize, 11);
    expect(tester.widget<Text>(find.text('我的收藏')).style?.fontSize, 11);

    final first = tester.getRect(_chipInkWell('最新'));
    final second = tester.getRect(_chipInkWell('评分'));
    expect(second.left - first.right, 2);
    expect(first.height, 32);
    expect(second.height, 32);
    expect(tester.getRect(_chipInkWell('我的收藏')).height, 38);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点排序胶囊回写排序枚举', (tester) async {
    MovieSortBy? sorted;
    await _pump(tester, onSortBy: (value) => sorted = value);

    await tester.tap(find.text('评分'));
    await tester.pump();

    expect(sorted, MovieSortBy.rating);
  });

  testWidgets('状态筛选面板走玻璃底与行族，选项回写筛选枚举', (tester) async {
    MovieLibraryFilter? picked;
    await _pump(tester, onFilter: (value) => picked = value);

    await tester.tap(find.byTooltip('状态筛选'));
    await tester.pumpAndSettle();

    expect(find.text('状态筛选'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing, reason: '不再是工位 ListTile 列表');
    expect(find.byType(MobilePressable), findsNWidgets(4));
    expect(find.widgetWithText(MobilePressable, '有问题'), findsOneWidget);

    await tester.tap(find.widgetWithText(MobilePressable, '有问题'));
    await tester.pumpAndSettle();

    expect(picked, MovieLibraryFilter.failed);
    expect(tester.takeException(), isNull);
  });
}
