import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/block_clipper.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_html_parser.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_interaction_gate.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_pagination_engine.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_selection_color_toolbar.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_content.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

Widget _wrapApp(Widget child, {Size size = const Size(1440, 900)}) {
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('ReaderAnnotationStyle 协议解析', () {
    test('支持 highlight / underline / wavy，异常值回落 highlight', () {
      expect(
        ReaderAnnotationStyle.fromWire('highlight'),
        ReaderAnnotationStyle.highlight,
      );
      expect(
        ReaderAnnotationStyle.fromWire('UNDERLINE'),
        ReaderAnnotationStyle.underline,
      );
      expect(
        ReaderAnnotationStyle.fromWire(' wavy '),
        ReaderAnnotationStyle.wavy,
      );
      expect(
        ReaderAnnotationStyle.fromWire('unknown'),
        ReaderAnnotationStyle.highlight,
      );
      expect(
        ReaderAnnotationStyle.fromWire(null),
        ReaderAnnotationStyle.highlight,
      );

      final parsed = ReaderAnnotation.fromJson({
        'id': 'a-1',
        'readerItemId': 'item-1',
        'startOffset': 0,
        'endOffset': 10,
        'color': '#84B4D8',
        'style': 'wavy',
        'note': '旁批内容',
      });
      expect(parsed.annotationStyle, ReaderAnnotationStyle.wavy);
      expect(parsed.hasNote, isTrue);
    });
  });

  group('ReaderInlineHighlightLayer 与指针认领防穿透', () {
    testWidgets('点击正文已有标注认领指针，不触发外层翻页 Listener', (tester) async {
      final registry = ReaderPointerClaimRegistry();
      var outerTapTurns = 0;
      ReaderAnnotation? tappedAnnotation;
      final annotation = ReaderAnnotation(
        id: 'ann-1',
        readerItemId: 'book-1',
        startOffset: 0,
        endOffset: 24,
        color: '#E69A8D',
        style: 'wavy',
        note: '这一句的讽刺笔法非常犀利。',
        createdAt: DateTime(2026, 12, 28),
      );
      const sampleText =
          '第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。那时的意见，是想从古代和现代都采取题材，来做短篇小说。';

      await tester.pumpWidget(
        _wrapApp(
          ReaderPointerClaimScope(
            registry: registry,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerUp: (event) {
                if (!registry.consumeTapClaim(event.pointer)) {
                  outerTapTurns++;
                }
              },
              child: Center(
                child: SizedBox(
                  width: 420,
                  child: ReaderInlineHighlightLayer(
                    fontSize: 18,
                    isDark: false,
                    showNoteCues: true,
                    highlightRanges: [
                      ReaderHighlightSpanRange(
                        start: 0,
                        end: 24,
                        color: const Color(0xFFE69A8D),
                        style: ReaderAnnotationStyle.wavy,
                        annotation: annotation,
                      ),
                    ],
                    onTapInlineAnnotation: (a, _) => tappedAnnotation = a,
                    child: const Text.rich(
                      TextSpan(
                        text: sampleText,
                        style: TextStyle(fontSize: 18, height: 1.8),
                      ),
                      strutStyle: StrutStyle(
                        fontSize: 18,
                        height: 1.8,
                        leadingDistribution: TextLeadingDistribution.even,
                        forceStrutHeight: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textTopLeft = tester.getTopLeft(find.byType(RichText));
      await tester.tapAt(textTopLeft + const Offset(40, 14));
      await tester.pumpAndSettle();

      expect(tappedAnnotation?.id, 'ann-1');
      expect(outerTapTurns, 0, reason: '命中正文标注时必须认领点击指针，阻止外层翻页热区触发');
    });

    testWidgets('宽屏单栏开启正文旁批时右侧留白渲染 Tufte 旁批，点击旁批弹出轻浮卡且不翻页', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final registry = ReaderPointerClaimRegistry();
      var outerTapTurns = 0;
      String? updatedStyle;
      final annotation = ReaderAnnotation(
        id: 'ann-tufte',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: 0,
        endOffset: 24,
        highlightText: '第一篇《补天》——原先题作《不周山》——还是一九二二年',
        note: '古籍旁批测试：右页边零外框静谧展示。',
        color: '#84B4D8',
        style: 'underline',
        createdAt: DateTime(2026, 12, 28),
      );
      final settings = ReaderViewSettings(
        paletteId: ReaderReadingPalette.eyeCare.id,
        readingMode: 'page',
        showInlineAnnotations: true,
      );

      await tester.pumpWidget(
        _wrapApp(
          ReaderPointerClaimScope(
            registry: registry,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerUp: (event) {
                if (!registry.consumeTapClaim(event.pointer)) {
                  outerTapTurns++;
                }
              },
              child: ReaderViewContent(
                htmlContent:
                    '<p>第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。那时的意见，是想从古代和现代都采取题材，来做短篇小说。</p>',
                settings: settings,
                chapterId: 'ch-1',
                annotations: [annotation],
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 28,
                ),
                pageContentWidth: 680,
                onUpdateAnnotationStyle: (_, style) => updatedStyle = style,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 宽屏单栏（1440px，正文 680px，右留白 380px >= 220px）应渲染 Tufte 旁批文字
      final sidenoteFinder = find.text('古籍旁批测试：右页边零外框静谧展示。');
      expect(sidenoteFinder, findsOneWidget);

      // 点击旁批应原地弹出轻浮批注卡且不穿透触发外层翻页
      await tester.tap(sidenoteFinder);
      await tester.pumpAndSettle();

      expect(outerTapTurns, 0);
      expect(find.byType(ReaderInlineAnnotationPopover), findsOneWidget);

      // 在轻浮卡内点击「波浪线」按钮应触发样式切换回调
      await tester.tap(find.byTooltip('波浪线'));
      await tester.pumpAndSettle();
      expect(updatedStyle, 'wavy');
    });

    testWidgets('窄屏选择页边旁批时不渲染右侧轨道而自动无损回落为段间夹批，关闭态两者均不显示', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final annotation = ReaderAnnotation(
        id: 'ann-narrow',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: 0,
        endOffset: 16,
        highlightText: '第一篇《补天》——原先题作《不周山》',
        note: '窄屏自动回落段间夹批展示',
        color: '#E69A8D',
        style: 'highlight',
        createdAt: DateTime(2026, 12, 28),
      );

      await tester.pumpWidget(
        _wrapApp(
          ReaderViewContent(
            htmlContent: '<p>第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。</p>',
            settings: ReaderViewSettings(
              paletteId: ReaderReadingPalette.eyeCare.id,
              readingMode: 'page',
              showInlineAnnotations: true,
            ),
            chapterId: 'ch-1',
            annotations: [annotation],
            scrollPhysics: const NeverScrollableScrollPhysics(),
            pageInsets: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ),
            pageContentWidth: 360,
          ),
          size: const Size(400, 820),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReaderTufteSidenoteRail), findsNothing);
      expect(find.byType(ReaderInterlinearNoteBlock), findsOneWidget);
      expect(find.textContaining('① 窄屏自动回落段间夹批展示'), findsOneWidget);

      // 关闭态两者均不渲染。
      await tester.pumpWidget(
        _wrapApp(
          ReaderViewContent(
            htmlContent: '<p>第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。</p>',
            settings: ReaderViewSettings(
              paletteId: ReaderReadingPalette.eyeCare.id,
              readingMode: 'page',
              inlineAnnotationMode: ReaderViewSettings.inlineAnnotationOff,
            ),
            chapterId: 'ch-1',
            annotations: [annotation],
            scrollPhysics: const NeverScrollableScrollPhysics(),
            pageInsets: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 20,
            ),
            pageContentWidth: 360,
          ),
          size: const Size(400, 820),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReaderTufteSidenoteRail), findsNothing);
      expect(find.byType(ReaderInterlinearNoteBlock), findsNothing);
    });

    testWidgets('SelectionArea 合成图层内同时绘制高亮、直线与波浪线不抛 Canvas 已释放异常', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ann1 = ReaderAnnotation(
        id: 'c-1',
        readerItemId: 'book-1',
        startOffset: 0,
        endOffset: 10,
        color: '#E69A8D',
        style: 'highlight',
        createdAt: DateTime(2026, 12, 28),
      );
      final ann2 = ReaderAnnotation(
        id: 'c-2',
        readerItemId: 'book-1',
        startOffset: 12,
        endOffset: 24,
        color: '#84B4D8',
        style: 'underline',
        note: '直线笔记',
        createdAt: DateTime(2026, 12, 28),
      );
      final ann3 = ReaderAnnotation(
        id: 'c-3',
        readerItemId: 'book-1',
        startOffset: 26,
        endOffset: 42,
        color: '#8CC5B2',
        style: 'wavy',
        note: '波浪笔记',
        createdAt: DateTime(2026, 12, 28),
      );

      await tester.pumpWidget(
        _wrapApp(
          SelectionArea(
            child: Center(
              child: SizedBox(
                width: 600,
                child: ReaderInlineHighlightLayer(
                  fontSize: 19,
                  isDark: false,
                  showNoteCues: true,
                  highlightRanges: [
                    ReaderHighlightSpanRange(
                      start: 0,
                      end: 10,
                      color: const Color(0xFFE69A8D),
                      style: ReaderAnnotationStyle.highlight,
                      annotation: ann1,
                    ),
                    ReaderHighlightSpanRange(
                      start: 12,
                      end: 24,
                      color: const Color(0xFF84B4D8),
                      style: ReaderAnnotationStyle.underline,
                      annotation: ann2,
                    ),
                    ReaderHighlightSpanRange(
                      start: 26,
                      end: 42,
                      color: const Color(0xFF8CC5B2),
                      style: ReaderAnnotationStyle.wavy,
                      annotation: ann3,
                    ),
                  ],
                  child: const Text.rich(
                    TextSpan(
                      text:
                          '第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。那时的意见，是想从古代和现代都采取题材。',
                      style: TextStyle(fontSize: 19, height: 2.0),
                    ),
                    strutStyle: StrutStyle(
                      fontSize: 19,
                      height: 2.0,
                      leadingDistribution: TextLeadingDistribution.even,
                      forceStrutHeight: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 在 SelectionArea 内部（RenderParagraph.needsCompositing == true）触发真实选区重绘，
      // 验证 super.paint 前后分别取用 context.canvas 绝不出现 native peer collected 崩溃，
      // 且传入 selectionColor 时由本层接管为统一 strut 齐平选区（原生紧贴选区被置透明）。
      final topLeft = tester.getTopLeft(find.byType(RichText));
      final gesture = await tester.startGesture(topLeft + const Offset(20, 16));
      await gesture.moveTo(topLeft + const Offset(160, 16));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('统一 strut 选区绘制接管原生紧贴选区，中英/破折号/书名号混排拖拽选字无异常且原生选色透明', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const html = '<p>但刚写了《奔月》和《铸剑》——发表的那时题为《眉间尺》——，我便奔向广州，这事就又完全搁起了。</p>';
      final blocks = parseBlocks(html);

      await tester.pumpWidget(
        _wrapApp(
          ReaderViewContent(
            htmlContent: html,
            visibleBlocks: blocks,
            rawBlocks: blocks,
            settings: ReaderViewSettings(
              paletteId: ReaderReadingPalette.eyeCare.id,
              readingMode: 'page',
            ),
            chapterId: 'ch-1',
            scrollPhysics: const NeverScrollableScrollPhysics(),
            pageInsets: const EdgeInsets.symmetric(
              horizontal: 32,
              vertical: 28,
            ),
            pageContentWidth: 680,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 验证内部 RichText 的原生 selectionColor 已被置透明，由 ReaderInlineHighlightLayer 统一绘制齐平 strut 选区。
      final richText = tester.widget<RichText>(find.byType(RichText).first);
      expect(richText.selectionColor, Colors.transparent);

      final topLeft = tester.getTopLeft(find.byType(RichText).first);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: topLeft + const Offset(20, 14));
      addTearDown(mouse.removePointer);
      await mouse.down(topLeft + const Offset(20, 14));
      await mouse.moveTo(topLeft + const Offset(340, 14));
      await mouse.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('ReaderSelectionColorToolbar 三样式选择', () {
    testWidgets('同时展示 5 色与 3 样式按钮并回传所选样式', (tester) async {
      ReaderAnnotationStyle? pickedStyle;
      await tester.pumpWidget(
        _wrapApp(
          ReaderSelectionColorToolbar(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(300, 200),
            ),
            selectedColor: '#F2D36B',
            selectedStyle: ReaderAnnotationStyle.highlight,
            onSelectColor: (_) {},
            onSelectStyle: (style) => pickedStyle = style,
            addAnnotationLabel: '批注',
            copyLabel: '复制',
            selectAllLabel: '全选',
            onCopy: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('高亮'), findsOneWidget);
      expect(find.byTooltip('直线'), findsOneWidget);
      expect(find.byTooltip('波浪线'), findsOneWidget);

      await tester.tap(find.byTooltip('直线'));
      await tester.pumpAndSettle();
      expect(pickedStyle, ReaderAnnotationStyle.underline);
    });
  });

  group('渐进式 Tufte 旁批轨道与古籍段间夹批双模式', () {
    test('ReaderViewSettings 三态序列化与旧版布尔配置兼容', () {
      final legacyTrue = ReaderViewSettings.fromJson({
        'showInlineAnnotations': true,
      });
      expect(
        legacyTrue.inlineAnnotationMode,
        ReaderViewSettings.inlineAnnotationMargin,
      );
      expect(legacyTrue.showInlineAnnotations, isTrue);
      expect(legacyTrue.isMarginAnnotationMode, isTrue);
      expect(legacyTrue.isInterlinearAnnotationMode, isFalse);

      final interlinear = ReaderViewSettings(
        inlineAnnotationMode: ReaderViewSettings.inlineAnnotationInterlinear,
      );
      final restored = ReaderViewSettings.fromJson(interlinear.toJson());
      expect(
        restored.inlineAnnotationMode,
        ReaderViewSettings.inlineAnnotationInterlinear,
      );
      expect(restored.isInterlinearAnnotationMode, isTrue);
      expect(restored.showInlineAnnotations, isTrue);

      final fallback = ReaderViewSettings.fromJson({
        'inlineAnnotationMode': 'invalid_value',
      });
      expect(
        fallback.inlineAnnotationMode,
        ReaderViewSettings.inlineAnnotationOff,
      );
    });

    testWidgets('同页 6 条同色批注自动收敛单行无重叠，悬停同步聚光且支持溢出胶囊直达面板', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const html = '''
<p>第一段：女娲忽然醒来了，伊似乎是从梦中惊醒的，然而已经记不清做了什么梦。</p>
<p>第二段：粉红的天空中，曲曲折折的漂着许多条石绿色的浮云，星便在云缝里闪烁。</p>
<p>第三段：伊在地上抓起一把泥土，揉来揉去，便捏出一个和自己差不多的小东西来。</p>
<p>第四段：然而这诧异使伊喜欢，以未曾有的勇往和愉快继续着伊的事业，呼吸吹嘘着。</p>
<p>第五段：伊一面抚弄他们，一面还是做，被做的都在伊的身边打圈，渐渐的走得远了。</p>
<p>第六段：这时我们的批评家成仿吾先生正在创造社门口的灵魂的冒险的旗子底下抡板斧。</p>
''';
      final blocks = parseBlocks(html);
      final paragraphs = [
        '第一段：女娲忽然醒来了，伊似乎是从梦中惊醒的，然而已经记不清做了什么梦。',
        '第二段：粉红的天空中，曲曲折折的漂着许多条石绿色的浮云，星便在云缝里闪烁。',
        '第三段：伊在地上抓起一把泥土，揉来揉去，便捏出一个和自己差不多的小东西来。',
        '第四段：然而这诧异使伊喜欢，以未曾有的勇往和愉快继续着伊的事业，呼吸吹嘘着。',
        '第五段：伊一面抚弄他们，一面还是做，被做的都在伊的身边打圈，渐渐的走得远了。',
        '第六段：这时我们的批评家成仿吾先生正在创造社门口的灵魂的冒险的旗子底下抡板斧。',
      ];
      var cursor = 0;
      final annotations = <ReaderAnnotation>[];
      for (var i = 0; i < paragraphs.length; i++) {
        final len = paragraphs[i].length;
        annotations.add(
          ReaderAnnotation(
            id: 'dense-$i',
            readerItemId: 'book-1',
            chapterId: 'ch-1',
            startOffset: cursor + 4,
            endOffset: cursor + 22,
            highlightText: paragraphs[i].substring(4, 22),
            note: '同色密排批注第 ${i + 1} 条：验证单行微注防碰撞与双向聚光。',
            color: '#F2D36B',
            style: i.isEven ? 'highlight' : 'underline',
            createdAt: DateTime(2026, 12, 28),
          ),
        );
        cursor += len;
      }

      await tester.pumpWidget(
        _wrapApp(
          ReaderViewContent(
            htmlContent: html,
            visibleBlocks: blocks,
            rawBlocks: blocks,
            settings: ReaderViewSettings(
              paletteId: ReaderReadingPalette.eyeCare.id,
              readingMode: 'page',
              inlineAnnotationMode: ReaderViewSettings.inlineAnnotationMargin,
            ),
            chapterId: 'ch-1',
            annotations: annotations,
            scrollPhysics: const NeverScrollableScrollPhysics(),
            pageInsets: const EdgeInsets.symmetric(
              horizontal: 32,
              vertical: 28,
            ),
            pageContentWidth: 680,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 验证全部 6 条同色旁批均已渲染且纵向严格递增无重叠，且自动收敛为 maxLines == 1。
      final rects = <Rect>[];
      for (var i = 0; i < 6; i++) {
        final finder = find.text('同色密排批注第 ${i + 1} 条：验证单行微注防碰撞与双向聚光。');
        expect(finder, findsOneWidget);
        final textWidget = tester.widget<Text>(finder);
        expect(textWidget.maxLines, 1);
        rects.add(tester.getRect(finder));
      }
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].top,
          greaterThanOrEqualTo(rects[i - 1].bottom),
          reason: '第 ${i + 1} 条旁批不得与第 $i 条重叠',
        );
      }

      // 鼠标悬停第 2 条旁批，触发零卡片原地纸面展开（maxLines 1 → 8，无浮层卡片重复节点，邻居仍零重叠），移开后丝滑合拢。
      final secondFinder = find.text('同色密排批注第 2 条：验证单行微注防碰撞与双向聚光。');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(rects[1].center);
      await tester.pumpAndSettle();
      expect(secondFinder, findsOneWidget);
      expect(tester.widget<Text>(secondFinder).maxLines, 8);
      final expandedRect2 = tester.getRect(secondFinder);
      final shiftedRect3 = tester.getRect(
        find.text('同色密排批注第 3 条：验证单行微注防碰撞与双向聚光。'),
      );
      expect(expandedRect2.height, greaterThan(rects[1].height));
      expect(
        shiftedRect3.top,
        greaterThanOrEqualTo(expandedRect2.bottom),
        reason: '原地展开后下方邻居必须沿轨道让位，零重叠',
      );
      await mouse.moveTo(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(secondFinder).maxLines, 1);
      expect(tester.takeException(), isNull);

      // 极端高度受限时展示「+N 条本页旁批」胶囊，点击直达批注面板且不穿透翻页。
      // 6 条紧凑单行微注总高约 174px，将视口压至 140px 触发真实底界超限。
      await tester.binding.setSurfaceSize(const Size(1440, 140));
      final registry = ReaderPointerClaimRegistry();
      var outerTurns = 0;
      var openedPanelCount = 0;
      await tester.pumpWidget(
        _wrapApp(
          ReaderPointerClaimScope(
            registry: registry,
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerUp: (e) {
                if (!registry.consumeTapClaim(e.pointer)) outerTurns++;
              },
              child: ReaderViewContent(
                htmlContent: html,
                visibleBlocks: blocks,
                rawBlocks: blocks,
                settings: ReaderViewSettings(
                  paletteId: ReaderReadingPalette.eyeCare.id,
                  readingMode: 'page',
                  inlineAnnotationMode:
                      ReaderViewSettings.inlineAnnotationMargin,
                ),
                chapterId: 'ch-1',
                annotations: annotations,
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 12,
                ),
                pageContentWidth: 680,
                onOpenAnnotationPanel: () => openedPanelCount++,
              ),
            ),
          ),
          size: const Size(1440, 140),
        ),
      );
      await tester.pumpAndSettle();

      final pillFinder = find.textContaining('条本页旁批');
      expect(pillFinder, findsOneWidget);
      await tester.tap(pillFinder);
      await tester.pumpAndSettle();
      expect(openedPanelCount, 1);
      expect(outerTurns, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('段间夹批模式在宽屏与手机窄屏均紧贴段落下方对称呈现，点击弹卡不翻页且不显示右侧轨道', (tester) async {
      const html = '<p>第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。</p>';
      final blocks = parseBlocks(html);
      final annotation = ReaderAnnotation(
        id: 'inter-1',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: 0,
        endOffset: 24,
        highlightText: '第一篇《补天》——原先题作《不周山》——还是一九',
        note: '古籍段间夹批测试：居中对称、全端统一体验。',
        color: '#8CC5B2',
        style: 'wavy',
        createdAt: DateTime(2026, 12, 28),
      );

      for (final viewport in const [Size(1440, 900), Size(400, 820)]) {
        await tester.binding.setSurfaceSize(viewport);
        final registry = ReaderPointerClaimRegistry();
        var outerTurns = 0;

        await tester.pumpWidget(
          _wrapApp(
            ReaderPointerClaimScope(
              registry: registry,
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerUp: (e) {
                  if (!registry.consumeTapClaim(e.pointer)) outerTurns++;
                },
                child: ReaderViewContent(
                  htmlContent: html,
                  visibleBlocks: blocks,
                  rawBlocks: blocks,
                  settings: ReaderViewSettings(
                    paletteId: ReaderReadingPalette.eyeCare.id,
                    readingMode: 'page',
                    inlineAnnotationMode:
                        ReaderViewSettings.inlineAnnotationInterlinear,
                  ),
                  chapterId: 'ch-1',
                  annotations: [annotation],
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  pageInsets: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  pageContentWidth: viewport.width > 800 ? 680 : 352,
                ),
              ),
            ),
            size: viewport,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ReaderTufteSidenoteRail), findsNothing);
        expect(find.byType(ReaderInterlinearNoteBlock), findsOneWidget);
        final noteFinder = find.textContaining('古籍段间夹批测试：居中对称、全端统一体验。');
        expect(noteFinder, findsOneWidget);

        await tester.tap(noteFinder);
        await tester.pumpAndSettle();
        expect(outerTurns, 0);
        expect(find.byType(ReaderInlineAnnotationPopover), findsOneWidget);

        // 关闭轻浮卡，避免跨视口循环残留 Overlay 干扰下一轮断言。
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(ReaderInlineAnnotationPopover), findsNothing);
        expect(tester.takeException(), isNull);
      }

      addTearDown(() => tester.binding.setSurfaceSize(null));
    });

    testWidgets('实时切换 关闭 -> 页边旁批 -> 段间夹批 -> 关闭 在翻页与滚动模式均平滑过渡零异常', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const html =
          '<p>第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。</p>'
          '<p>第二段继续叙述创作缘起与回忆，验证段间夹批展开与收拢时的平滑排版让位。</p>';
      final blocks = parseBlocks(html);
      final annotation = ReaderAnnotation(
        id: 'live-switch-1',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: 0,
        endOffset: 24,
        highlightText: '第一篇《补天》——原先题作《不周山》——还是一九',
        note: '实时三态过渡测试批注内容',
        color: '#84B4D8',
        style: 'highlight',
        createdAt: DateTime(2026, 12, 28),
      );

      for (final isPageMode in [true, false]) {
        var mode = ReaderViewSettings.inlineAnnotationOff;
        late StateSetter setHostState;

        await tester.pumpWidget(
          _wrapApp(
            StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return ReaderViewContent(
                  htmlContent: html,
                  visibleBlocks: isPageMode ? blocks : null,
                  rawBlocks: blocks,
                  blockExtents:
                      isPageMode ? null : List.filled(blocks.length, 160.0),
                  settings: ReaderViewSettings(
                    paletteId: ReaderReadingPalette.eyeCare.id,
                    readingMode: isPageMode ? 'page' : 'scroll',
                    inlineAnnotationMode: mode,
                  ),
                  chapterId: 'ch-1',
                  annotations: [annotation],
                  scrollPhysics:
                      isPageMode
                          ? const NeverScrollableScrollPhysics()
                          : const ClampingScrollPhysics(),
                  pageInsets:
                      isPageMode
                          ? const EdgeInsets.symmetric(
                            horizontal: 32,
                            vertical: 28,
                          )
                          : null,
                  pageContentWidth: isPageMode ? 680 : null,
                  scrollColumnMaxWidth: isPageMode ? null : 744,
                  scrollHorizontalPadding: isPageMode ? null : 32,
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ReaderTufteSidenoteRail), findsNothing);
        expect(find.byType(ReaderInterlinearNoteBlock), findsNothing);

        // 切入页边旁批：平滑淡入挂载右侧轨道。
        setHostState(() => mode = ReaderViewSettings.inlineAnnotationMargin);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        expect(find.byType(ReaderTufteSidenoteRail), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.text('实时三态过渡测试批注内容'), findsOneWidget);

        // 切入段间夹批：旁批优雅淡出卸载，同时段间夹批顺滑展开。
        setHostState(
          () => mode = ReaderViewSettings.inlineAnnotationInterlinear,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();
        expect(find.byType(ReaderTufteSidenoteRail), findsNothing);
        expect(find.byType(ReaderInterlinearNoteBlock), findsOneWidget);
        expect(find.textContaining('实时三态过渡测试批注内容'), findsOneWidget);

        // 切回关闭：段间夹批平滑收拢卸载，滚动模式恢复固定行高零溢出。
        setHostState(() => mode = ReaderViewSettings.inlineAnnotationOff);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();
        expect(find.byType(ReaderTufteSidenoteRail), findsNothing);
        expect(find.byType(ReaderInterlinearNoteBlock), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('段间夹批计入分页高度预算：页底跨页长段内的高亮夹批在本页完整可见且不被挤出视口，次页不重复也不丢字', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(960, 520));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const intro =
          '这一本很小的集子，从开手写起到编成，经过的日子却可以算得很长久了：足足有十三年。'
          '第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。';
      const targetHighlight =
          '这时我们的批评家成仿吾先生正在创造社门口的“灵魂的冒险”的旗子底下抢板斧。'
          '他以“庸俗”的罪名，几斧砍杀了《呐喊》，只推《不周山》为佳作。';
      const tailRest =
          '坦白的说罢，这就是使我不但不能心服，而且还轻视了这位勇士的原因。'
          '我是不薄“庸俗”，也自甘“庸俗”的；对于历史小说，则以为博考文献，言必有据者，'
          '纵使有人识为“教授小说”，其实是很难组织之作，至于只取一点因由，随意点染，'
          '铺成一篇，倒无需怎样的手腕；况且“如鱼饮水，冷暖自知”，用庸俗的话来说，'
          '就是“自家有病自家知”罢。';
      const html = '<p>$intro</p><p>$targetHighlight$tailRest</p>';
      final rawBlocks = parseBlocks(html);

      // 精确定位 targetHighlight 在解析后 span 坐标系中的起止偏移。
      int? hlStart;
      int? hlEnd;
      for (final block in rawBlocks) {
        if (block is ParagraphBlock) {
          for (final line in block.lines) {
            for (final span in line.spans) {
              final idx = span.text.indexOf(targetHighlight);
              if (idx >= 0) {
                hlStart = span.startOffset + idx;
                hlEnd = hlStart + targetHighlight.length;
              }
            }
          }
        }
      }
      expect(hlStart, isNotNull);
      expect(hlEnd, isNotNull);

      final annotation = ReaderAnnotation(
        id: 'interlinear-budget-1',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: hlStart!,
        endOffset: hlEnd!,
        highlightText: targetHighlight,
        note: '这条段间夹批必须与高亮同页完整露出，绝不能被挤到页底视口之外。',
        color: '#F2D36B',
        style: 'highlight',
        createdAt: DateTime(2026, 12, 28),
      );

      final settings = ReaderViewSettings(
        paletteId: ReaderReadingPalette.eyeCare.id,
        readingMode: 'page',
        fontSize: 18,
        lineHeight: 1.8,
        inlineAnnotationMode: ReaderViewSettings.inlineAnnotationInterlinear,
      );
      const pageWidth = 600.0;
      const pageHeight = 310.0;

      final layoutOff = ReaderPaginationEngine.preparePageLayout(
        rawBlocks,
        pageWidth,
        pageHeight,
        settings.copyWith(
          inlineAnnotationMode: ReaderViewSettings.inlineAnnotationOff,
        ),
        annotations: [annotation],
      );
      final sliceOff0 = layoutOff.computeNextPage(null)!;

      final layoutInter = ReaderPaginationEngine.preparePageLayout(
        rawBlocks,
        pageWidth,
        pageHeight,
        settings,
        annotations: [annotation],
      );
      final slice0 = layoutInter.computeNextPage(null)!;
      final slice1 = layoutInter.computeNextPage(slice0)!;

      // 启用段间夹批后，第 1 页为主动腾出夹批高度必须比关闭模式更早切页（绝不把夹批挤出页底）。
      expect(
        slice0.endCharOffset,
        lessThan(sliceOff0.endCharOffset),
        reason: '分页引擎应为段间夹批预留垂直空间，将超出页高的尾行顺延至下一页',
      );
      expect(slice1.startCharOffset, slice0.endCharOffset);

      // 渲染第 1 页到定高 pageHeight 盒中：夹批完整落在可视区域内，bottom 不超视口底边。
      final page0Blocks = BlockClipper.clipBlocksByPageRange(rawBlocks, slice0);
      final pageBoxKey = GlobalKey();
      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: SizedBox(
              key: pageBoxKey,
              width: pageWidth + 40,
              height: pageHeight,
              child: ReaderViewContent(
                htmlContent: html,
                visibleBlocks: page0Blocks,
                rawBlocks: rawBlocks,
                settings: settings,
                chapterId: 'ch-1',
                annotations: [annotation],
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: const EdgeInsets.symmetric(horizontal: 20),
                pageContentWidth: pageWidth,
                pageContentHeight: pageHeight,
              ),
            ),
          ),
          size: const Size(960, 520),
        ),
      );
      await tester.pumpAndSettle();

      final noteFinder = find.byType(ReaderInterlinearNoteBlock);
      expect(noteFinder, findsOneWidget);
      final pageRect = tester.getRect(find.byKey(pageBoxKey));
      final noteRect = tester.getRect(noteFinder);
      expect(
        noteRect.bottom,
        lessThanOrEqualTo(pageRect.bottom + 1.0),
        reason: '段间夹批必须 100% 完整落在本页可视高度内，绝不被底部裁切',
      );

      // 渲染第 2 页：高亮已在第 1 页结束，第 2 页只承接余下正文且绝不重复显示夹批。
      final page1Blocks = BlockClipper.clipBlocksByPageRange(rawBlocks, slice1);
      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: SizedBox(
              width: pageWidth + 40,
              height: pageHeight,
              child: ReaderViewContent(
                htmlContent: html,
                visibleBlocks: page1Blocks,
                rawBlocks: rawBlocks,
                settings: settings,
                chapterId: 'ch-1',
                annotations: [annotation],
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: const EdgeInsets.symmetric(horizontal: 20),
                pageContentWidth: pageWidth,
                pageContentHeight: pageHeight,
              ),
            ),
          ),
          size: const Size(960, 520),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReaderInterlinearNoteBlock), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('跨页高亮的段间夹批只在高亮终结页展示一次，不在起始页重复挂载', (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 520));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final longParagraph =
          List.generate(
            18,
            (i) => '第${i + 1}句用于验证跨页长高亮切分时，段间夹批仅在高亮真正结束的那一页呈现。',
          ).join();
      final html = '<p>$longParagraph</p>';
      final rawBlocks = parseBlocks(html);

      final span = (rawBlocks.single as ParagraphBlock).lines.first.spans.first;
      final annotation = ReaderAnnotation(
        id: 'cross-page-interlinear',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: span.startOffset,
        endOffset: span.startOffset + span.text.length,
        highlightText: span.text,
        note: '跨页长高亮的段间夹批应只出现在终结页。',
        color: '#84B4D8',
        style: 'underline',
        createdAt: DateTime(2026, 12, 28),
      );

      final settings = ReaderViewSettings(
        paletteId: ReaderReadingPalette.eyeCare.id,
        readingMode: 'page',
        fontSize: 18,
        lineHeight: 1.8,
        inlineAnnotationMode: ReaderViewSettings.inlineAnnotationInterlinear,
      );
      const pageWidth = 540.0;
      const pageHeight = 200.0;

      final layout = ReaderPaginationEngine.preparePageLayout(
        rawBlocks,
        pageWidth,
        pageHeight,
        settings,
        annotations: [annotation],
      );
      final pages = <PageSlice>[];
      PageSlice? cur = layout.computeNextPage(null);
      while (cur != null) {
        pages.add(cur);
        cur = layout.computeNextPage(cur);
      }
      expect(pages.length, greaterThanOrEqualTo(2));

      // 第一页高亮尚未终结：不显示段间夹批。
      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: SizedBox(
              width: pageWidth + 40,
              height: pageHeight,
              child: ReaderViewContent(
                htmlContent: html,
                visibleBlocks: BlockClipper.clipBlocksByPageRange(
                  rawBlocks,
                  pages.first,
                ),
                rawBlocks: rawBlocks,
                settings: settings,
                chapterId: 'ch-1',
                annotations: [annotation],
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: const EdgeInsets.symmetric(horizontal: 20),
                pageContentWidth: pageWidth,
                pageContentHeight: pageHeight,
              ),
            ),
          ),
          size: const Size(960, 520),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReaderInterlinearNoteBlock), findsNothing);

      // 终结页包含高亮末尾：段间夹批出现一次且完整落于页高之内。
      final lastPageKey = GlobalKey();
      await tester.pumpWidget(
        _wrapApp(
          Center(
            child: SizedBox(
              key: lastPageKey,
              width: pageWidth + 40,
              height: pageHeight,
              child: ReaderViewContent(
                htmlContent: html,
                visibleBlocks: BlockClipper.clipBlocksByPageRange(
                  rawBlocks,
                  pages.last,
                ),
                rawBlocks: rawBlocks,
                settings: settings,
                chapterId: 'ch-1',
                annotations: [annotation],
                scrollPhysics: const NeverScrollableScrollPhysics(),
                pageInsets: const EdgeInsets.symmetric(horizontal: 20),
                pageContentWidth: pageWidth,
                pageContentHeight: pageHeight,
              ),
            ),
          ),
          size: const Size(960, 520),
        ),
      );
      await tester.pumpAndSettle();

      final noteFinder = find.byType(ReaderInterlinearNoteBlock);
      expect(noteFinder, findsOneWidget);
      expect(
        tester.getRect(noteFinder).bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(lastPageKey)).bottom + 1.0),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('同段多条段间夹批展示古籍圈码 ① ② 与简短原句引词，零悬停即可消歧', (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 520));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const html = '<p>第一篇《补天》原先题作《不周山》，油滑是创作的大敌，我对于自己很不满。</p>';
      final rawBlocks = parseBlocks(html);
      final span = (rawBlocks.single as ParagraphBlock).lines.first.spans.first;
      const q1 = '第一篇《补天》原先题作《不周山》';
      const q2 = '油滑是创作的大敌';
      final idx1 = span.text.indexOf(q1);
      final idx2 = span.text.indexOf(q2);

      final anns = [
        ReaderAnnotation(
          id: 'multi-1',
          readerItemId: 'book-1',
          chapterId: 'ch-1',
          startOffset: span.startOffset + idx1,
          endOffset: span.startOffset + idx1 + q1.length,
          highlightText: q1,
          note: '原题取自共工怒触不周山典故。',
          color: '#E69A8D',
          style: 'highlight',
          createdAt: DateTime(2026, 12, 28),
        ),
        ReaderAnnotation(
          id: 'multi-2',
          readerItemId: 'book-1',
          chapterId: 'ch-1',
          startOffset: span.startOffset + idx2,
          endOffset: span.startOffset + idx2 + q2.length,
          highlightText: q2,
          note: '自省之语，全篇最犀利处。',
          color: '#84B4D8',
          style: 'underline',
          createdAt: DateTime(2026, 12, 28),
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          ReaderViewContent(
            htmlContent: html,
            visibleBlocks: rawBlocks,
            rawBlocks: rawBlocks,
            settings: ReaderViewSettings(
              paletteId: ReaderReadingPalette.eyeCare.id,
              readingMode: 'page',
              inlineAnnotationMode:
                  ReaderViewSettings.inlineAnnotationInterlinear,
            ),
            chapterId: 'ch-1',
            annotations: anns,
            scrollPhysics: const NeverScrollableScrollPhysics(),
            pageInsets: const EdgeInsets.all(24),
            pageContentWidth: 640,
            pageContentHeight: 420,
          ),
          size: const Size(960, 520),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReaderInterlinearNoteBlock), findsOneWidget);
      expect(find.textContaining('① 「第一篇《补天》原…」'), findsOneWidget);
      expect(find.textContaining('② 「油滑是创作的大敌」'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
