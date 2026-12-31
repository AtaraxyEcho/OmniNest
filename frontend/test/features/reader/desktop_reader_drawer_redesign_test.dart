import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/reader/domain/reader_highlight_palette.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/desktop_reader_popover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_adaptive_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_dialog.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_annotations.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_block_item.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_control_layout.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_inline_highlight_layer.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';

void main() {
  Widget wrapDesktop({
    required Widget child,
    Locale locale = const Locale('zh'),
  }) {
    return MaterialApp(
      locale: locale,
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );
  }

  group('DesktopReaderPopoverHost 主题适配与解耦动效', () {
    testWidgets('三档纸面主题（浅色/护眼/深色）分别注入对应面板色板', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final palette in ReaderReadingPalette.values) {
        ReaderPanelColors? resolved;
        await tester.pumpWidget(
          wrapDesktop(
            child: DesktopReaderPopoverHost(
              isOpen: true,
              width: 376,
              eyebrow: '阅读设置',
              palette: palette,
              showScrim: false,
              onDismissOutside: () {},
              child: Builder(
                builder: (context) {
                  resolved = ReaderPanelColors.resolve(context, palette);
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final expected = DesktopReaderSurfaceColors.fromPalette(palette);
        expect(resolved, isNotNull);
        expect(resolved!.isDesktopPanel, isTrue);
        expect(resolved!.panelSurface, expected.panelSurface);
        expect(resolved!.onSurface, expected.onSurface);
        expect(resolved!.isDark, expected.isDark);
      }
    });

    testWidgets('阅读设置无暗纱遮罩，目录与批注使用主题浅遮罩且退出后干净卸载', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dismissed = 0;
      await tester.pumpWidget(
        wrapDesktop(
          child: DesktopReaderPopoverHost(
            isOpen: true,
            width: 376,
            eyebrow: '目录',
            palette: ReaderReadingPalette.eyeCare,
            showScrim: true,
            onDismissOutside: () => dismissed++,
            child: const Text('panel-body'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('目录'), findsOneWidget);
      expect(find.text('panel-body'), findsOneWidget);

      // 点击正文区域触发外部关闭，且不阻塞顶栏 64px 区域。
      await tester.tapAt(const Offset(120, 300));
      await tester.pump();
      expect(dismissed, 1);

      // 关闭后播放完退场动画并卸载内容。
      await tester.pumpWidget(
        wrapDesktop(
          child: DesktopReaderPopoverHost(
            isOpen: false,
            width: 376,
            eyebrow: '目录',
            palette: ReaderReadingPalette.eyeCare,
            showScrim: true,
            onDismissOutside: () => dismissed++,
            child: null,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('panel-body'), findsNothing);
    });
  });

  group('桌面批注 / 设置 / 目录抽屉重做契约', () {
    testWidgets('批注空态不重复显示两次暂无批注且弃用默认 SegmentedButton', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settings = ReaderViewSettings(paletteId: 'eyeCare');
      await tester.pumpWidget(
        wrapDesktop(
          child: DesktopReaderPopoverHost(
            isOpen: true,
            width: 376,
            eyebrow: '批注',
            palette: settings.palette,
            onDismissOutside: () {},
            child: ReaderAnnotationPanel(
              annotations: const [],
              allAnnotations: const [],
              chapters: const [],
              settings: settings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('暂无批注'), findsOneWidget);
      expect(find.text('选中正文即可划线或添加想法'), findsOneWidget);
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('桌面阅读设置采用三组语义分区卡片与定制胶囊开关，支持主题切换与排版复位', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var settings = ReaderViewSettings(
        paletteId: 'eyeCare',
        fontSize: 21,
        fontFamily: 'book',
      );
      await tester.pumpWidget(
        wrapDesktop(
          child: StatefulBuilder(
            builder:
                (context, setState) => DesktopReaderPopoverHost(
                  isOpen: true,
                  width: 376,
                  eyebrow: '阅读设置',
                  palette: settings.palette,
                  showScrim: false,
                  onDismissOutside: () {},
                  child: ReaderViewSettingsPanel(
                    settings: settings,
                    onSettingsChanged:
                        (next) => setState(() => settings = next),
                    onToggleFullscreen: () {},
                  ),
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('外观与光感'), findsOneWidget);
      expect(find.text('版式与字体'), findsOneWidget);
      expect(find.text('阅读体验'), findsOneWidget);
      expect(find.text('恢复默认'), findsOneWidget);
      expect(find.text('F11'), findsOneWidget);
      expect(find.text('两端对齐'), findsNothing);
      expect(find.byType(Switch), findsNothing);

      // 历史存档若曾保存 justify: false，反序列化时自动收敛为默认两端对齐。
      final migrated = ReaderViewSettings.fromJson({
        'schemaVersion': 9,
        'justify': false,
      });
      expect(migrated.justify, isTrue);
      expect(migrated.paragraphAlign(null), TextAlign.justify);

      await tester.tap(find.text('浅色'));
      await tester.pumpAndSettle();
      expect(settings.paletteId, ReaderReadingPalette.light.id);

      await tester.tap(find.text('恢复默认'));
      await tester.pumpAndSettle();
      expect(settings.fontFamily, 'serif');
      expect(settings.fontSize, 18.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('桌面目录抽屉摘要区与顶部分隔线留有充足呼吸间距并渲染嵌套子章节', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settings = ReaderViewSettings(paletteId: 'eyeCare');
      const chapters = [
        ReaderChapter(id: 'c1', chapterNumber: 1, title: '第 1 章'),
        ReaderChapter(id: 'c2', chapterNumber: 2, title: '第 2 章'),
        ReaderChapter(id: 'c3', chapterNumber: 3, title: '封面'),
        ReaderChapter(id: 'c4', chapterNumber: 4, title: '阿Q正传', level: 1),
        ReaderChapter(id: 'c5', chapterNumber: 5, title: '伤逝——涓生的手记', level: 1),
      ];

      String? selectedId;
      await tester.pumpWidget(
        wrapDesktop(
          child: DesktopReaderPopoverHost(
            isOpen: true,
            width: 360,
            eyebrow: '目录',
            palette: settings.palette,
            onDismissOutside: () {},
            child: ChapterPanel(
              chapters: chapters,
              currentChapterId: 'c3',
              settings: settings,
              onChapterTap: (id) => selectedId = id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final titleBottom = tester.getBottomLeft(find.text('目录')).dy;
      final summaryTop = tester.getTopLeft(find.text('共 5 章')).dy;
      expect(summaryTop - titleBottom, greaterThanOrEqualTo(20));

      expect(find.text('第 3/5 章'), findsOneWidget);
      expect(find.text('正在阅读'), findsOneWidget);
      expect(find.text('阿Q正传'), findsOneWidget);

      await tester.tap(find.text('阿Q正传'));
      await tester.pump();
      expect(selectedId, 'c4');
      expect(tester.takeException(), isNull);
    });
  });

  group('三端抽屉视觉统一（平板共享桌面悬浮卡 + 手机底抽屉对齐主题色板）', () {
    testWidgets('平板复用 DesktopReaderPopoverHost，展示书名眉标并隐藏桌面专属光感控件', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var settings = ReaderViewSettings(
        readingMode: 'page',
        pageTurnMode: 'slide',
        paletteId: 'eyeCare',
      );
      await tester.pumpWidget(
        wrapDesktop(
          child: StatefulBuilder(
            builder:
                (context, setState) => DesktopReaderPopoverHost(
                  isOpen: true,
                  width: 376,
                  eyebrow: '阅读设置',
                  subtitle: '故事新编',
                  palette: settings.palette,
                  showScrim: false,
                  includeSafeArea: true,
                  maxViewportWidthRatio: 0.44,
                  onDismissOutside: () {},
                  child: ReaderViewSettingsPanel(
                    settings: settings,
                    onSettingsChanged:
                        (next) => setState(() => settings = next),
                    pageModeEnabled: true,
                    mobile: true,
                  ),
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 头部保留书名眉标与面板标题。
      expect(find.text('故事新编'), findsOneWidget);
      expect(find.text('阅读设置'), findsOneWidget);

      // 移动端与平板开放护眼亮度/暖色/夜间自动切换，同时隐藏桌面专属 F11 全屏键。
      expect(find.text('亮度'), findsOneWidget);
      expect(find.text('护眼暖色'), findsOneWidget);
      expect(find.text('自动夜间 (20:00–06:00)'), findsOneWidget);
      expect(find.text('F11'), findsNothing);

      // 平板宽屏保留单/双栏切换与跟随原书排版。
      expect(find.text('分栏'), findsOneWidget);
      expect(find.text('单栏'), findsOneWidget);
      expect(find.text('双栏'), findsOneWidget);
      expect(find.text('跟随原书排版'), findsOneWidget);

      await tester.tap(find.text('双栏'));
      await tester.pumpAndSettle();
      expect(settings.columnMode, 'double');
      expect(tester.takeException(), isNull);
    });

    testWidgets('手机底抽屉对齐 DesktopReaderSurfaceColors 主题表面且设置态无暗纱遮罩', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final layout = ReaderControlLayout.resolve(
        viewport: const Size(390, 844),
        fontSize: 18,
      );

      for (final palette in ReaderReadingPalette.values) {
        ReaderPanelColors? resolved;
        var dismissed = 0;
        await tester.pumpWidget(
          wrapDesktop(
            child: ReaderAdaptivePanelOverlay(
              title: '阅读设置',
              eyebrow: '故事新编',
              settings: ReaderViewSettings(
                readingMode: 'page',
                pageTurnMode: 'slide',
                paletteId: palette.id,
              ),
              layout: layout,
              shrinkWrapHeight: true,
              showScrim: false,
              onClose: () => dismissed++,
              child: Builder(
                builder: (context) {
                  resolved = ReaderPanelColors.resolve(context, palette);
                  return ReaderViewSettingsPanel(
                    settings: ReaderViewSettings(
                      readingMode: 'page',
                      pageTurnMode: 'slide',
                      paletteId: palette.id,
                    ),
                    onSettingsChanged: (_) {},
                    pageModeEnabled: true,
                    mobile: true,
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final expected = DesktopReaderSurfaceColors.fromPalette(palette);
        expect(resolved, isNotNull);
        expect(resolved!.isDesktopPanel, isFalse);
        expect(resolved!.panelSurface, expected.panelSurface);
        expect(resolved!.cardSurface, expected.cardSurface);
        expect(resolved!.accent, expected.accent);
        expect(find.text('双栏'), findsNothing);
        expect(find.text('跟随原书排版'), findsWidgets);

        // 无暗纱遮罩但点击抽屉上方正文区依然关闭。
        await tester.tapAt(const Offset(195, 40));
        await tester.pumpAndSettle();
        expect(dismissed, 1);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('出版旁注（Marginalia）批注面板与同主题纸面编辑弹窗', () {
    testWidgets('批注面板支持四色墨点筛选、全书章节标签、衬线摘录与无衬线想法', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settings = ReaderViewSettings(paletteId: 'eyeCare');
      final annotations = [
        ReaderAnnotation(
          id: 'a1',
          readerItemId: 'book-1',
          chapterId: 'ch-1',
          startOffset: 10,
          endOffset: 30,
          color: ReaderHighlightPalette.colors[0],
          highlightText: '粉红的天空中，曲曲折折的漂着许多条石绿色的浮云。',
          note: '开篇色彩极富油画张力。',
          createdAt: DateTime(2026, 12, 28),
        ),
        ReaderAnnotation(
          id: 'a2',
          readerItemId: 'book-1',
          chapterId: 'ch-2',
          startOffset: 42,
          endOffset: 66,
          color: ReaderHighlightPalette.colors[1],
          highlightText: '聪明的牲口确乎知道人意，刚刚凑近门便站住了。',
          note: null,
          createdAt: DateTime(2026, 12, 27),
        ),
      ];
      const chapters = [
        ReaderChapter(id: 'ch-1', chapterNumber: 1, title: '补天'),
        ReaderChapter(id: 'ch-2', chapterNumber: 2, title: '奔月'),
      ];

      ReaderAnnotation? selected;
      await tester.pumpWidget(
        wrapDesktop(
          child: DesktopReaderPopoverHost(
            isOpen: true,
            width: 376,
            eyebrow: '批注',
            palette: settings.palette,
            onDismissOutside: () {},
            child: ReaderAnnotationPanel(
              annotations: [annotations.first],
              allAnnotations: annotations,
              chapters: chapters,
              settings: settings,
              onSelect: (a) => selected = a,
              onEdit: (_) {},
              onDelete: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 本章仅展示第 1 条。
      expect(find.text('开篇色彩极富油画张力。'), findsOneWidget);
      expect(find.textContaining('聪明的牲口'), findsNothing);

      // 切换「全书」展示两章批注与章节名。
      await tester.tap(find.text('全书'));
      await tester.pumpAndSettle();
      expect(find.textContaining('聪明的牲口'), findsOneWidget);
      expect(find.textContaining('奔月'), findsOneWidget);

      // 按青绿色墨点筛选，仅保留第 2 条。
      await tester.tap(find.bySemanticsLabel(ReaderHighlightPalette.colors[1]));
      await tester.pumpAndSettle();
      expect(find.text('开篇色彩极富油画张力。'), findsNothing);
      expect(find.textContaining('聪明的牲口'), findsOneWidget);

      // 点击条目触发定位跳转。
      await tester.tap(find.textContaining('聪明的牲口'));
      await tester.pump();
      expect(selected?.id, 'a2');
      expect(tester.takeException(), isNull);
    });

    testWidgets('批注编辑对话框对齐当前纸面色板，支持切色并回传草稿', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ReaderAnnotationDraft? draft;
      await tester.pumpWidget(
        wrapDesktop(
          child: Builder(
            builder:
                (context) => FilledButton(
                  onPressed: () async {
                    draft = await showReaderAnnotationEditor(
                      context: context,
                      title: '编辑批注',
                      palette: ReaderReadingPalette.eyeCare,
                      quote: '然而这诧异使伊喜欢。',
                      initialNote: '初版感想',
                      initialColor: ReaderHighlightPalette.colors[0],
                    );
                  },
                  child: const Text('open-editor'),
                ),
          ),
        ),
      );

      await tester.tap(find.text('open-editor'));
      await tester.pumpAndSettle();

      expect(find.text('编辑批注'), findsOneWidget);
      expect(find.textContaining('然而这诧异使伊喜欢'), findsOneWidget);

      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(
        dialog.backgroundColor,
        DesktopReaderSurfaceColors.eyeCare.panelSurface,
      );

      // 切换为淡紫色并修改批注正文后保存。
      await tester.tap(find.bySemanticsLabel(ReaderHighlightPalette.colors[3]));
      await tester.enterText(find.byType(TextField), '更新后的旁注想法');
      await tester.tap(find.byType(FilledButton).last);
      await tester.pumpAndSettle();

      expect(draft, isNotNull);
      expect(draft!.note, '更新后的旁注想法');
      expect(draft!.color, ReaderHighlightPalette.colors[3]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('统一行盒高亮与正文句末批注微标（默认关闭，开启后展示并可点击展开）', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const text = '第一篇《补天》——原先题作《不周山》——还是一九二二年的冬天写成的。';
      final rawBlocks = <ContentBlock>[
        ParagraphBlock(
          lines: const [
            LineData(
              spans: [ReaderInlineSpan(text: text, startOffset: 0)],
              isNewParagraph: true,
            ),
          ],
        ),
      ];
      final noteAnnotation = ReaderAnnotation(
        id: 'note-1',
        readerItemId: 'book-1',
        chapterId: 'ch-1',
        startOffset: 0,
        endOffset: text.length,
        color: ReaderHighlightPalette.colors[2],
        highlightText: text,
        note: '此处破折号与书名号混排应保持高亮完全齐平。',
        createdAt: DateTime(2026, 12, 28),
      );
      final projected = ReaderContentAnnotationProjector.apply(rawBlocks, [
        noteAnnotation,
      ]);

      // 默认关闭 showInlineAnnotations：渲染统一行盒高亮层，不显示句末微标。
      await tester.pumpWidget(
        wrapDesktop(
          child: SizedBox(
            width: 640,
            child: ReaderContentBlockItem(
              block: projected.single,
              settings: ReaderViewSettings(paletteId: 'eyeCare'),
              itemId: 'book-1',
              chapterId: 'ch-1',
              annotations: [noteAnnotation],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReaderInlineHighlightLayer), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);

      // 开启 showInlineAnnotations：无压字气泡，直接点击正文标注可原地触发回调。
      ReaderAnnotation? tapped;
      await tester.pumpWidget(
        wrapDesktop(
          child: SizedBox(
            width: 640,
            child: ReaderContentBlockItem(
              block: projected.single,
              settings: ReaderViewSettings(
                paletteId: 'eyeCare',
                showInlineAnnotations: true,
              ),
              itemId: 'book-1',
              chapterId: 'ch-1',
              annotations: [noteAnnotation],
              onTapInlineAnnotation: (a, _) => tapped = a,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);
      final textTopLeft = tester.getTopLeft(find.byType(RichText));
      await tester.tapAt(textTopLeft + const Offset(48, 16));
      await tester.pump();
      expect(tapped?.id, 'note-1');

      // 批注面板三态切换（关闭 / 页边旁批 / 段间夹批）与旧回调兼容。
      var selectedMode = ReaderViewSettings.inlineAnnotationOff;
      await tester.pumpWidget(
        wrapDesktop(
          child: StatefulBuilder(
            builder:
                (context, setState) => DesktopReaderPopoverHost(
                  isOpen: true,
                  width: 376,
                  eyebrow: '批注',
                  palette: ReaderReadingPalette.eyeCare,
                  onDismissOutside: () {},
                  child: ReaderAnnotationPanel(
                    annotations: [noteAnnotation],
                    allAnnotations: [noteAnnotation],
                    chapters: const [],
                    settings: ReaderViewSettings(
                      paletteId: 'eyeCare',
                      inlineAnnotationMode: selectedMode,
                    ),
                    onChangeInlineAnnotationMode:
                        (mode) => setState(() => selectedMode = mode),
                  ),
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('正文旁批'), findsOneWidget);
      expect(find.text('关闭'), findsOneWidget);
      expect(find.text('页边旁批'), findsOneWidget);
      expect(find.text('段间夹批'), findsOneWidget);

      await tester.tap(find.text('页边旁批'));
      await tester.pumpAndSettle();
      expect(selectedMode, ReaderViewSettings.inlineAnnotationMargin);

      await tester.tap(find.text('段间夹批'));
      await tester.pumpAndSettle();
      expect(selectedMode, ReaderViewSettings.inlineAnnotationInterlinear);

      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      expect(selectedMode, ReaderViewSettings.inlineAnnotationOff);
      expect(tester.takeException(), isNull);
    });

    testWidgets('批注抽屉滑移分段胶囊支持平滑滑移、中途连点转向与页签/色点丝滑切换', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ann1 = ReaderAnnotation(
        id: 'slide-1',
        readerItemId: 'book-1',
        chapterId: 'c1',
        startOffset: 0,
        endOffset: 10,
        color: ReaderHighlightPalette.colors[0],
        highlightText: '这一本很小的集子，从开手写起到编成。',
        note: '第一条笔记',
        createdAt: DateTime(2026, 12, 28),
      );
      final ann2 = ReaderAnnotation(
        id: 'slide-2',
        readerItemId: 'book-1',
        chapterId: 'c2',
        startOffset: 0,
        endOffset: 10,
        color: ReaderHighlightPalette.colors[2],
        highlightText: '女娲忽然醒来了。',
        note: '第二条跨章笔记',
        createdAt: DateTime(2026, 12, 28),
      );

      var selectedMode = ReaderViewSettings.inlineAnnotationOff;
      var bookmarked = false;
      await tester.pumpWidget(
        wrapDesktop(
          child: StatefulBuilder(
            builder:
                (context, setState) => DesktopReaderPopoverHost(
                  isOpen: true,
                  width: 376,
                  eyebrow: '批注',
                  palette: ReaderReadingPalette.eyeCare,
                  onDismissOutside: () {},
                  child: ReaderAnnotationPanel(
                    annotations: [ann1],
                    allAnnotations: [ann1, ann2],
                    chapters: const [
                      ReaderChapter(id: 'c1', chapterNumber: 1, title: '序言'),
                      ReaderChapter(id: 'c2', chapterNumber: 2, title: '补天'),
                    ],
                    settings: ReaderViewSettings(
                      paletteId: 'eyeCare',
                      inlineAnnotationMode: selectedMode,
                    ),
                    isBookmarked: bookmarked,
                    onAddBookmark:
                        () => setState(() => bookmarked = !bookmarked),
                    onChangeInlineAnnotationMode:
                        (mode) => setState(() => selectedMode = mode),
                  ),
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final trackFinder = find.byKey(
        const ValueKey('reader_inline_annotation_mode_track'),
      );
      expect(trackFinder, findsOneWidget);
      final dynamic trackRender = tester.renderObject(trackFinder);
      final Rect offRect = trackRender.currentThumbRect as Rect;

      // 从「关闭」切向「段间夹批」：中途帧滑块应处于起点与终点之间，呈现真实连续滑移。
      await tester.tap(find.text('段间夹批'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final Rect midRect = trackRender.currentThumbRect as Rect;
      expect(midRect.left, greaterThan(offRect.left));

      // 半途连续改点「页边旁批」：平滑转向且最终精准停靠中段。
      await tester.tap(find.text('页边旁批'));
      await tester.pumpAndSettle();
      final Rect marginRect = trackRender.currentThumbRect as Rect;
      expect(marginRect.left, greaterThan(offRect.left));
      expect(selectedMode, ReaderViewSettings.inlineAnnotationMargin);

      // 再次切到「段间夹批」落稳，确认右端滑块严格在「页边旁批」右侧。
      await tester.tap(find.text('段间夹批'));
      await tester.pumpAndSettle();
      final Rect interlinearRect = trackRender.currentThumbRect as Rect;
      expect(interlinearRect.left, greaterThan(marginRect.left));

      // 验证「本章 / 全书」滑移胶囊与颜色墨点筛选切换平滑无异常。
      await tester.tap(find.text('全书'));
      await tester.pumpAndSettle();
      expect(find.text('第二条跨章笔记'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(ReaderHighlightPalette.colors[2]));
      await tester.pumpAndSettle();
      expect(find.text('第一条笔记'), findsNothing);
      expect(find.text('第二条跨章笔记'), findsOneWidget);

      // 切换至「书签」页签并点按添加书签按钮，验证平滑淡入淡出无溢出。
      await tester.tap(find.text('书签'));
      await tester.pumpAndSettle();
      expect(find.text('添加书签'), findsOneWidget);

      await tester.tap(find.text('添加书签'));
      await tester.pumpAndSettle();
      expect(bookmarked, isTrue);
      expect(find.text('取消书签'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('手机端批注面板隐藏页边旁批仅保留关闭/段间夹批，窄窗桌面展示自动回落说明', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 820);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var mode = ReaderViewSettings.inlineAnnotationMargin;
      await tester.pumpWidget(
        wrapDesktop(
          child: StatefulBuilder(
            builder:
                (context, setState) => ReaderAnnotationPanel(
                  annotations: const [],
                  allAnnotations: const [],
                  chapters: const [],
                  settings: ReaderViewSettings(
                    paletteId: 'eyeCare',
                    inlineAnnotationMode: mode,
                  ),
                  allowMarginMode: false,
                  onChangeInlineAnnotationMode:
                      (next) => setState(() => mode = next),
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('关闭'), findsOneWidget);
      expect(find.text('段间夹批'), findsOneWidget);
      expect(find.text('页边旁批'), findsNothing);

      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      expect(mode, ReaderViewSettings.inlineAnnotationOff);

      // 桌面窄窗/双栏：保留三态并在选中页边旁批时给出轻量自动回落说明。
      await tester.pumpWidget(
        wrapDesktop(
          child: ReaderAnnotationPanel(
            annotations: const [],
            allAnnotations: const [],
            chapters: const [],
            settings: ReaderViewSettings(
              paletteId: 'eyeCare',
              inlineAnnotationMode: ReaderViewSettings.inlineAnnotationMargin,
            ),
            allowMarginMode: true,
            marginFallsBackToInterlinear: true,
            onChangeInlineAnnotationMode: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('页边旁批'), findsOneWidget);
      expect(find.textContaining('已自动以段间夹批呈现'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
