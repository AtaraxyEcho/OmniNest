import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/reader/presentation/widgets/comic_reader_overlays.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  Widget buildApp(Widget child) {
    return ProviderScope(
      child: MaterialApp(
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Stack(children: [child])),
      ),
    );
  }

  testWidgets('漫画顶部栏转发返回与阅读模式切换操作', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var backCount = 0;
    var switchCount = 0;
    var contentsCount = 0;

    await tester.pumpWidget(
      buildApp(
        ComicReaderTopBar(
          catalogTitle: '第一卷',
          isPageMode: true,
          settings: ReaderViewSettings(paletteId: 'dark'),
          onBack: () => backCount++,
          onShowContents: () => contentsCount++,
          onShowSettings: () {},
          onShowShortcuts: () {},
          onSwitchReadingMode: () => switchCount++,
        ),
      ),
    );

    expect(find.text('第一卷'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    // 宽屏是 Book/Swipe/Scroll 胶囊（图标态），紧凑屏退化成单键切换两种模式。
    if (find.byIcon(Icons.view_stream_outlined).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.view_stream_outlined));
    } else {
      await tester.tap(find.byIcon(Icons.swap_vert_rounded));
    }
    await tester.tap(find.byIcon(Icons.toc_rounded));

    expect(backCount, 1);
    expect(switchCount, 1);
    expect(contentsCount, 1);
  });

  testWidgets('漫画页码指示器显示当前页与总页数', (tester) async {
    await tester.pumpWidget(
      buildApp(const ComicPageIndicator(currentPageIndex: 2, totalPages: 7)),
    );

    expect(find.text('3 / 7'), findsOneWidget);
  });

  testWidgets('漫画底栏在窄屏下收起次要操作且不溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildApp(
        ComicReaderBottomBar(
          currentPageIndex: 2,
          totalPages: 12,
          isPageMode: true,
          settings: ReaderViewSettings(paletteId: 'dark'),
          onPrevious: () {},
          onNext: () {},
          onSeek: (_) {},
          onShowContents: () {},
          onSwitchReadingMode: () {},
        ),
      ),
    );

    expect(find.text('3 / 12 · 25%'), findsOneWidget);
    // 原型紧凑底栏 `.cmx-bar` 展示目录钮、进度条与页码百分比，窄屏不溢出。
    expect(find.byIcon(Icons.toc_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('漫画控制层在短横屏和放大字体下不溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(640, 360);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(640, 360),
          textScaler: TextScaler.linear(1.5),
        ),
        child: buildApp(
          Stack(
            children: [
              ComicReaderTopBar(
                catalogTitle: '横屏下很长的漫画卷册标题用于验证布局',
                isPageMode: false,
                settings: ReaderViewSettings(paletteId: 'dark'),
                onBack: () {},
                onShowContents: () {},
                onShowSettings: () {},
                onShowShortcuts: () {},
                onSwitchReadingMode: () {},
              ),
              ComicReaderBottomBar(
                currentPageIndex: 98,
                totalPages: 240,
                isPageMode: false,
                settings: ReaderViewSettings(paletteId: 'dark'),
                onPrevious: () {},
                onNext: () {},
                onSeek: (_) {},
                onShowContents: () {},
                onSwitchReadingMode: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Page 99 / 240'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('不给切换回调时顶栏与底栏都不渲染模式按钮', (tester) async {
    // Web 没有翻页模式：设置面板按 supportsPageMode 隐藏入口，顶栏与底栏必须
    // 传 null 一起收口，否则绕过面板照样能切进一个平台不支持的模式。
    await tester.pumpWidget(
      buildApp(
        ComicReaderTopBar(
          catalogTitle: '第一卷',
          isPageMode: true,
          settings: ReaderViewSettings(paletteId: 'dark'),
          onBack: () {},
          onShowContents: () {},
          onShowSettings: () {},
          onShowShortcuts: () {},
        ),
      ),
    );
    expect(find.byIcon(Icons.swap_horiz_rounded), findsNothing);
    expect(find.byIcon(Icons.auto_stories_outlined), findsNothing);
    expect(find.byIcon(Icons.view_stream_outlined), findsNothing);

    await tester.pumpWidget(
      buildApp(
        ComicReaderBottomBar(
          currentPageIndex: 3,
          totalPages: 12,
          isPageMode: false,
          settings: ReaderViewSettings(paletteId: 'dark'),
          onPrevious: () {},
          onNext: () {},
          onSeek: (_) {},
          onShowContents: () {},
        ),
      ),
    );
    expect(find.byIcon(Icons.swap_horiz_rounded), findsNothing);
    expect(find.byIcon(Icons.auto_stories_outlined), findsNothing);
    expect(find.byIcon(Icons.view_stream_outlined), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '桌面端漫画顶栏在显隐两种状态下均保留顶部窗口双击最大化热区',
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        buildApp(
          ComicReaderTopBar(
            visible: true,
            catalogTitle: '第一卷',
            isPageMode: true,
            readingMode: 'book',
            settings: ReaderViewSettings(paletteId: 'dark'),
            onBack: () {},
            onShowContents: () {},
            onShowSettings: () {},
            onShowShortcuts: () {},
          ),
        ),
      );
      final visibleDrag = tester.widget<DesktopWindowDragRegion>(
        find.byType(DesktopWindowDragRegion),
      );
      expect(visibleDrag.behavior, HitTestBehavior.opaque);

      await tester.pumpWidget(
        buildApp(
          ComicReaderTopBar(
            visible: false,
            catalogTitle: '第一卷',
            isPageMode: true,
            readingMode: 'book',
            settings: ReaderViewSettings(paletteId: 'dark'),
            onBack: () {},
            onShowContents: () {},
            onShowSettings: () {},
            onShowShortcuts: () {},
          ),
        ),
      );
      // 顶栏隐藏时仍保留顶部 46px 窗口拖拽与双击最大化热区，防止穿透触发内容缩放。
      expect(find.byType(DesktopWindowDragRegion), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
}
