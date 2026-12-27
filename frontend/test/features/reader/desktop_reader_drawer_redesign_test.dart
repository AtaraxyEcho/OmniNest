import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/desktop_reader_popover.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_annotation_panel.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_chapter_panel.dart';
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
      expect(find.byType(Switch), findsNothing);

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
}
