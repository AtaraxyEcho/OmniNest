import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_image.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_pagination_engine.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_panel_coordinator.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_desktop_top_bar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

/// 1x1 PNG data URI，用于验证封面/插图渲染框几何不拉伸到满栏宽。
const String _onePixelPng =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
    'AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

Widget _wrapL10n(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('封面/正文图片外框紧贴真实图片尺寸而不拉伸为满栏灰黑阴影框，同时保持槽位高度不变', (tester) async {
    const columnWidth = 760.0;
    final expectedSlotHeight = ReaderPaginationEngine.imageSlotHeight(
      columnWidth,
    );

    await tester.pumpWidget(
      _wrapL10n(
        SizedBox(
          width: columnWidth,
          child: SingleChildScrollView(
            child: ReaderContentImage(
              block: ImageBlock(src: _onePixelPng),
              settings: ReaderViewSettings(themeIndex: 1),
              retryCount: 0,
              onRetry: () {},
              clampSlotToConstraints: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final frameFinder = find.byKey(const ValueKey('readerContentImageFrame'));
    expect(frameFinder, findsOneWidget);
    final frameSize = tester.getSize(frameFinder);
    // 1x1 居中图不应被撑成满栏宽（760px）的灰黑阴影底框。
    expect(frameSize.width, lessThan(columnWidth));

    // 外层总高度（槽位 + 上下 24px padding）必须与分页高度表严格一致。
    final imageBlockSize = tester.getSize(find.byType(ReaderContentImage));
    expect(imageBlockSize.height, closeTo(expectedSlotHeight + 48.0, 0.5));
  });

  testWidgets('滚动模式封面短章（maxScrollExtent == 0）向下滚轮可推进下一章且允许越界拖动', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    var forwardCount = 0;
    var overscrollForward = false;

    await tester.pumpWidget(
      _wrapL10n(
        SizedBox(
          width: 900,
          height: 800,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is OverscrollNotification &&
                  notification.overscroll > 0) {
                overscrollForward = true;
              }
              return false;
            },
            child: ReaderViewContent(
              htmlContent: '<p>封面页</p>',
              settings: ReaderViewSettings(readingMode: 'scroll'),
              scrollController: controller,
              onForwardChapterRequest: () => forwardCount++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.hasClients, isTrue);
    expect(controller.position.maxScrollExtent, 0.0);

    // 1. 桌面端鼠标向下滚轮一次标准档位（120px）即推进下一章。
    final center = tester.getCenter(find.byType(ReaderViewContent));
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 120)),
    );
    await tester.pump();
    expect(forwardCount, 1);

    // 2. 触控/拖拽向上拉（向下滚动）在短章下也能触发正向 OverscrollNotification。
    await tester.drag(find.byType(ListView), const Offset(0, -180));
    await tester.pump();
    expect(overscrollForward, isTrue);
  });

  testWidgets('桌面顶栏勾选书签后切换面板、朗读或阅读模式，书签按钮状态实例稳定不闪烁重挂载', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    ReaderPanelType? activePanel;
    var showTts = true;
    var settings = ReaderViewSettings(readingMode: 'scroll');

    late StateSetter rebuildHost;

    await tester.pumpWidget(
      _wrapL10n(
        StatefulBuilder(
          builder: (context, setState) {
            rebuildHost = setState;
            return ReaderDesktopTopBar(
              settings: settings,
              bookTitle: '你失信了',
              chapterTitle: '第 1 章',
              onBack: () {},
              onSearch: () {},
              onShowContents: () {},
              onAddBookmark: () {},
              onToggleTts: showTts ? () {} : null,
              onShowAnnotations: () {},
              onShowSettings: () {},
              onSettingsChanged: (_) {},
              isBookmarked: true,
              pageModeEnabled: true,
              activePanel: activePanel,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bookmarkFinder = find.byKey(
      const ValueKey('readerTopBarBookmarkButton'),
    );
    expect(bookmarkFinder, findsOneWidget);
    final initialState = tester.state(bookmarkFinder);

    // 依次切换目录/批注/设置抽屉、隐藏朗读按钮、切换图书模式，书签按钮元素实例必须始终复用。
    for (final nextPanel in [
      ReaderPanelType.contents,
      ReaderPanelType.annotations,
      ReaderPanelType.settings,
      null,
    ]) {
      rebuildHost(() => activePanel = nextPanel);
      await tester.pump();
      expect(tester.state(bookmarkFinder), same(initialState));
    }

    rebuildHost(() {
      showTts = false;
      settings = settings.copyWith(readingMode: 'page', pageTurnMode: 'cover');
    });
    await tester.pump();
    expect(tester.state(bookmarkFinder), same(initialState));
  });

  testWidgets('双页精装书签缎带在已加书签状态下挂载与重建保持稳定可见不重播滑落', (tester) async {
    await tester.pumpWidget(
      _wrapL10n(
        SizedBox(
          width: 900,
          height: 600,
          child: ReaderPageSpread(
            left: const SizedBox.expand(),
            right: const SizedBox.expand(),
            surfaceColor: const Color(0xFFFAF6EE),
            bookmarked: true,
          ),
        ),
      ),
    );
    await tester.pump();

    final ribbonSlot = find.byKey(
      const ValueKey('readerSpreadBookmarkRibbonSlot'),
    );
    expect(ribbonSlot, findsOneWidget);
    final slide = tester.widget<AnimatedSlide>(
      find.descendant(of: ribbonSlot, matching: find.byType(AnimatedSlide)),
    );
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: ribbonSlot, matching: find.byType(AnimatedOpacity)),
    );
    expect(slide.offset, Offset.zero);
    expect(opacity.opacity, 1.0);
  });
}
