import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RendererBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_html_parser.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_page_view.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

class _RecordingCallbacks implements PageTurnCallbacks {
  final List<int> pageChanges = [];
  int previousChapter = 0;
  int nextChapter = 0;
  int toggleControls = 0;

  @override
  void onPageChanged(int pageIndex) => pageChanges.add(pageIndex);

  @override
  void onPreviousChapter() => previousChapter++;

  @override
  void onNextChapter() => nextChapter++;

  @override
  void onToggleControls() => toggleControls++;
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: kOmniNestLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  const sampleHtml =
      '<p>第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。'
      '那时的意见，是想从古代和现代都采取题材，来做短篇小说，'
      '《不周山》便是取了“女娲炼石补天”的神话，动手试作的第一篇。</p>'
      '<p>我决计不再写这样的小说，当编印《呐喊》时，便将它附在卷末，'
      '算是一个开始，也就是一个收场。</p>';

  group('3D 图书仿真模式鼠标悬停光标与外缘卷页隔离', () {
    testWidgets('图书仿真模式下正文悬停保持默认指针（非 I-beam 选中态），外缘可翻页侧呈 grab，批注呈 click', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1400, 840);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final blocks = parseBlocks(sampleHtml);
      final settings = ReaderViewSettings(
        readingMode: 'page',
        pageTurnMode: 'cover',
        paletteId: 'eyeCare',
        inlineAnnotationMode: 'off',
      );
      final annotation = ReaderAnnotation(
        id: 'ann-book-cursor',
        readerItemId: 'book-1',
        startOffset: 0,
        endOffset: 24,
        color: '#E69A8D',
        style: 'highlight',
        note: '点击可查看轻浮卡',
        createdAt: DateTime(2026, 12, 28),
      );
      final callbacks = _RecordingCallbacks();
      final selectionActive = ValueNotifier<bool>(false);
      addTearDown(selectionActive.dispose);

      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 1200,
            height: 760,
            child: ReaderPageView(
              spread: true,
              turnMode: PageTurnMode.cover,
              surfaceColor: settings.surfaceColor,
              selectionActiveListenable: selectionActive,
              state: PagedState(
                chapterId: 'ch-1',
                pageIndex: 0,
                pageCount: 6,
                hasMore: false,
                hasPreviousChapter: false,
                hasNextChapter: true,
              ),
              callbacks: callbacks,
              pageBuilder: (index) {
                if (index < 0 || index >= 6) return null;
                return ReaderViewContent(
                  htmlContent: sampleHtml,
                  visibleBlocks: blocks,
                  rawBlocks: blocks,
                  settings: settings,
                  itemId: 'book-1',
                  chapterId: 'ch-1',
                  annotations: index == 0 ? [annotation] : const [],
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  pageInsets: const EdgeInsets.symmetric(
                    horizontal: 44,
                    vertical: 40,
                  ),
                  pageContentWidth: 512,
                  pageContentHeight: 680,
                  defaultMouseCursor: SystemMouseCursors.basic,
                  onEditAnnotation: (_) {},
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 1,
      );
      await mouse.addPointer(location: const Offset(10, 10));
      addTearDown(mouse.removePointer);

      // 1. 首页无上一章：左侧外缘不得显示 grab，保持基础箭头。
      expect(find.byKey(const Key('readerBookLeftCurlEdge')), findsNothing);
      expect(find.byKey(const Key('readerBookRightCurlEdge')), findsOneWidget);
      await mouse.moveTo(const Offset(18, 380));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );

      // 2. 右侧外缘抓页条：悬停呈 grab，提示可抓取卷页。
      await mouse.moveTo(const Offset(1180, 380));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.grab,
      );

      // 3. 右页普通正文区：保持 basic（彻底根治“悬停在哪都是 I-beam 选中态”）。
      await mouse.moveTo(const Offset(760, 120));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );

      // 4. 左页带标注正文区：悬停在首行高亮文字上切换为 click 手型。
      await mouse.moveTo(const Offset(140, 56));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
      );

      // 5. 移开标注后立即恢复 basic。
      await mouse.moveTo(const Offset(760, 120));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
    });

    testWidgets('图书仿真模式下从右侧外缘抓页条左拖或快速连点不会误触文本选区', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1400, 840);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final blocks = parseBlocks(sampleHtml);
      final settings = ReaderViewSettings(
        readingMode: 'page',
        pageTurnMode: 'cover',
        paletteId: 'eyeCare',
      );
      final callbacks = _RecordingCallbacks();
      final selectionActive = ValueNotifier<bool>(false);
      addTearDown(selectionActive.dispose);
      var selectionActivatedCount = 0;

      await tester.pumpWidget(
        _wrapApp(
          SizedBox(
            width: 1200,
            height: 760,
            child: ReaderPageView(
              spread: true,
              turnMode: PageTurnMode.cover,
              surfaceColor: settings.surfaceColor,
              selectionActiveListenable: selectionActive,
              state: PagedState(
                chapterId: 'ch-1',
                pageIndex: 2,
                pageCount: 6,
                hasMore: false,
                hasPreviousChapter: false,
                hasNextChapter: true,
              ),
              callbacks: callbacks,
              pageBuilder: (index) {
                if (index < 0 || index >= 6) return null;
                return ReaderViewContent(
                  htmlContent: sampleHtml,
                  visibleBlocks: blocks,
                  rawBlocks: blocks,
                  settings: settings,
                  itemId: 'book-1',
                  chapterId: 'ch-1',
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  pageInsets: const EdgeInsets.symmetric(
                    horizontal: 44,
                    vertical: 40,
                  ),
                  pageContentWidth: 512,
                  pageContentHeight: 680,
                  defaultMouseCursor: SystemMouseCursors.basic,
                  onSelectionActive: (active) {
                    selectionActive.value = active;
                    if (active) selectionActivatedCount++;
                  },
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 非首页时左右两侧抓页条均应就绪。
      expect(find.byKey(const Key('readerBookLeftCurlEdge')), findsOneWidget);
      expect(find.byKey(const Key('readerBookRightCurlEdge')), findsOneWidget);

      // 鼠标在右侧抓页条快速双击：外缘不透明隔离 SelectionArea，绝不误选单词。
      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 2,
      );
      await mouse.addPointer(location: const Offset(1170, 120));
      addTearDown(mouse.removePointer);

      await mouse.down(const Offset(1170, 120));
      await tester.pump(const Duration(milliseconds: 20));
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 40));
      await mouse.down(const Offset(1170, 120));
      await tester.pump(const Duration(milliseconds: 20));
      await mouse.up();
      await tester.pumpAndSettle();

      expect(selectionActivatedCount, 0);
      expect(selectionActive.value, isFalse);

      // 鼠标从右侧外缘抓页条向左拖过翻页阈值：应干净推进翻页且绝不激活文本选区。
      await mouse.down(const Offset(1175, 420));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.moveTo(const Offset(900, 420));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.moveTo(const Offset(680, 420));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await tester.pumpAndSettle();

      expect(selectionActivatedCount, 0);
      expect(selectionActive.value, isFalse);
      expect(callbacks.pageChanges, isNotEmpty);
    });
  });

  group('双栏多 SelectionArea 归属协同与卸载复位', () {
    testWidgets('右页建立新选区时静默清空左页旧选区，且保持全局 selectionActive 为 true', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1200, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final blocks = parseBlocks(sampleHtml);
      final settings = ReaderViewSettings(
        readingMode: 'page',
        pageTurnMode: 'slide',
        paletteId: 'eyeCare',
      );
      final owners = <Object>{};
      final activeOwner = ValueNotifier<Object?>(null);
      final selectionActive = ValueNotifier<bool>(false);
      addTearDown(activeOwner.dispose);
      addTearDown(selectionActive.dispose);

      void onOwnerChanged(Object owner, bool active) {
        if (active) {
          owners.add(owner);
          activeOwner.value = owner;
        } else {
          owners.remove(owner);
          if (identical(activeOwner.value, owner)) {
            activeOwner.value = owners.isEmpty ? null : owners.last;
          }
        }
        selectionActive.value = owners.isNotEmpty;
      }

      Widget buildHost({required bool mountRight}) {
        return _wrapApp(
          Row(
            children: [
              Expanded(
                child: ReaderViewContent(
                  htmlContent: sampleHtml,
                  visibleBlocks: blocks,
                  rawBlocks: blocks,
                  settings: settings,
                  itemId: 'book-1',
                  chapterId: 'ch-1',
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  pageInsets: const EdgeInsets.all(24),
                  pageContentWidth: 552,
                  pageContentHeight: 672,
                  activeSelectionOwnerListenable: activeOwner,
                  onSelectionOwnerChanged: onOwnerChanged,
                ),
              ),
              if (mountRight)
                Expanded(
                  child: ReaderViewContent(
                    htmlContent: sampleHtml,
                    visibleBlocks: blocks,
                    rawBlocks: blocks,
                    settings: settings,
                    itemId: 'book-1',
                    chapterId: 'ch-1',
                    scrollPhysics: const NeverScrollableScrollPhysics(),
                    pageInsets: const EdgeInsets.all(24),
                    pageContentWidth: 552,
                    pageContentHeight: 672,
                    activeSelectionOwnerListenable: activeOwner,
                    onSelectionOwnerChanged: onOwnerChanged,
                  ),
                ),
            ],
          ),
        );
      }

      await tester.pumpWidget(buildHost(mountRight: true));
      await tester.pumpAndSettle();

      // 在左页划选一段文字。
      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        pointer: 3,
      );
      await mouse.addPointer(location: const Offset(60, 46));
      addTearDown(mouse.removePointer);

      await mouse.down(const Offset(60, 46));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.moveTo(const Offset(260, 46));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await tester.pumpAndSettle();

      expect(selectionActive.value, isTrue);
      final leftOwner = activeOwner.value;
      expect(leftOwner, isNotNull);

      // 紧接着在右页划选文字：左页应自动退选且全局 selectionActive 仍为 true。
      await mouse.moveTo(const Offset(660, 46));
      await mouse.down(const Offset(660, 46));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.moveTo(const Offset(860, 46));
      await tester.pump(const Duration(milliseconds: 16));
      await mouse.up();
      await tester.pumpAndSettle();

      expect(selectionActive.value, isTrue);
      expect(activeOwner.value, isNotNull);
      expect(identical(activeOwner.value, leftOwner), isFalse);
      expect(owners.length, 1);

      // 卸载当前持有选区的右页（模拟切模式/切章/缩窗）：dispose 必须自动归零 selectionActive。
      await tester.pumpWidget(buildHost(mountRight: false));
      await tester.pumpAndSettle();

      expect(selectionActive.value, isFalse);
      expect(owners, isEmpty);
    });
  });
}
