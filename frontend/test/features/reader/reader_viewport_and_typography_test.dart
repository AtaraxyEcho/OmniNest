import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_content_loader.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_reading_palette.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_view_settings.dart';
import 'package:omninest/features/reader/presentation/widgets/reader_viewport_metrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReaderViewportMetrics 响应式版心与栏数布局', () {
    test('默认采用黄金宽单栏，大屏大字号下版心随字号自适应放宽且不退化为窄条', () {
      final fhd28 = ReaderViewportMetrics.resolve(
        viewportSize: const Size(1920, 1080),
        settings: ReaderViewSettings(
          readingMode: 'page',
          pageTurnMode: 'slide',
          fontSize: 28,
          lineHeight: 2.2,
          marginPreset: 'standard',
          columnMode: 'single',
        ),
        textScale: 1.0,
      );
      expect(fhd28.isSpread, isFalse);
      expect(fhd28.usesBookSpreadShell, isFalse);
      // 28px 下 38em ≈ 1080px，占据 1920px 宽屏的 56% 以上，告别旧版 680px 细条。
      expect(fhd28.pageWidth, greaterThanOrEqualTo(1000.0));
      expect(fhd28.pageWidth, lessThanOrEqualTo(1080.0));
      // 上下边距收敛，纵向正文占比超过 85%。
      expect(fhd28.pageHeight / 1080.0, greaterThan(0.85));
    });

    test('窄窗/分屏自由缩放时连续收缩护边，优先保证正文宽度占比', () {
      final split700 = ReaderViewportMetrics.resolve(
        viewportSize: const Size(700, 900),
        settings: ReaderViewSettings(
          readingMode: 'page',
          pageTurnMode: 'slide',
          fontSize: 18,
          marginPreset: 'standard',
        ),
        textScale: 1.0,
      );
      expect(split700.isSpread, isFalse);
      expect(split700.pageWidth, greaterThanOrEqualTo(600.0));
      expect(split700.pageWidth, lessThan(700.0));
    });

    test('双栏模式在宽屏启用平面双栏，窗口缩窄或字号极大时自动回落宽单栏', () {
      final wideDouble = ReaderViewportMetrics.resolve(
        viewportSize: const Size(1600, 1000),
        settings: ReaderViewSettings(
          readingMode: 'page',
          pageTurnMode: 'slide',
          fontSize: 20,
          columnMode: 'double',
        ),
        textScale: 1.0,
      );
      expect(wideDouble.isSpread, isTrue);
      expect(wideDouble.usesBookSpreadShell, isFalse);
      expect(wideDouble.flatSpreadGutter, greaterThan(0));
      expect(wideDouble.pageWidth, greaterThanOrEqualTo(500.0));

      // 窗口缩窄至 900px 时自动回落单栏。
      final narrowFallback = ReaderViewportMetrics.resolve(
        viewportSize: const Size(900, 900),
        settings: ReaderViewSettings(
          readingMode: 'page',
          pageTurnMode: 'slide',
          fontSize: 20,
          columnMode: 'double',
        ),
        textScale: 1.0,
      );
      expect(narrowFallback.isSpread, isFalse);
      expect(narrowFallback.flatSpreadGutter, 0.0);

      // 1080px 窗口 + 32px 极大字号下单半栏不足 18em，自动回落单栏防断行过碎。
      final hugeFontFallback = ReaderViewportMetrics.resolve(
        viewportSize: const Size(1080, 900),
        settings: ReaderViewSettings(
          readingMode: 'page',
          pageTurnMode: 'slide',
          fontSize: 32,
          columnMode: 'double',
        ),
        textScale: 1.0,
      );
      expect(hugeFontFallback.isSpread, isFalse);
    });

    test('双栏严禁向手机端（竖屏/横屏/小折叠外屏）和手机 Web 开放，仅向平板与桌面开放', () {
      // 手机竖屏与横屏：即使桌面同步来 columnMode=double，也绝不启用双栏或暴露选项。
      for (final phoneSize in const [
        Size(390, 844),
        Size(844, 390),
        Size(1100, 540),
        Size(650, 1080),
      ]) {
        expect(
          ReaderViewportMetrics.allowsDoubleColumnOption(
            viewportSize: phoneSize,
            mobileDevice: true,
            supportsPageMode: true,
          ),
          isFalse,
          reason: '手机端 $phoneSize 不得开放双栏选项',
        );
        final metrics = ReaderViewportMetrics.resolve(
          viewportSize: phoneSize,
          settings: ReaderViewSettings(
            readingMode: 'page',
            pageTurnMode: 'slide',
            columnMode: 'double',
          ),
          textScale: 1.0,
          mobileDevice: true,
        );
        expect(metrics.isSpread, isFalse, reason: '手机端 $phoneSize 不得进入双栏渲染');
      }

      // 手机 Web（supportsPageMode == false）恒不开放。
      expect(
        ReaderViewportMetrics.allowsDoubleColumnOption(
          viewportSize: const Size(1280, 800),
          mobileDevice: true,
          supportsPageMode: false,
        ),
        isFalse,
      );

      // 大屏平板（短边 >= 700）与桌面端开放。
      expect(
        ReaderViewportMetrics.allowsDoubleColumnOption(
          viewportSize: const Size(1280, 800),
          mobileDevice: true,
          supportsPageMode: true,
        ),
        isTrue,
      );
      expect(
        ReaderViewportMetrics.allowsDoubleColumnOption(
          viewportSize: const Size(1440, 900),
          mobileDevice: false,
          supportsPageMode: true,
        ),
        isTrue,
      );
    });
  });

  group('三端设置面板可见性契约', () {
    testWidgets('手机端隐藏双栏选项，但正常显示跟随原书排版开关', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReaderViewSettingsPanel(
                settings: ReaderViewSettings(
                  readingMode: 'page',
                  pageTurnMode: 'slide',
                  columnMode: 'double',
                ),
                onSettingsChanged: (_) {},
                mobile: true,
                pageModeEnabled: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('双栏'), findsNothing);
      expect(find.text('分栏'), findsNothing);
      expect(find.text('跟随原书排版'), findsWidgets);
    });

    testWidgets('桌面端宽屏在滑动翻页下显示单栏/双栏切换，矮分屏(<600)隐藏双栏', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Widget buildPanel() => MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ReaderPanelSurfaceScope(
            darkGlass: false,
            desktopPanel: true,
            palette: ReaderReadingPalette.light,
            child: ReaderViewSettingsPanel(
              settings: ReaderViewSettings(
                readingMode: 'page',
                pageTurnMode: 'slide',
                paletteId: 'light',
              ),
              onSettingsChanged: (_) {},
              pageModeEnabled: true,
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildPanel());
      await tester.pumpAndSettle();

      expect(find.text('分栏'), findsOneWidget);
      expect(find.text('单栏'), findsOneWidget);
      expect(find.text('双栏'), findsOneWidget);

      // 矮分屏（短边 < 600）下隐藏双栏选项。
      tester.view.physicalSize = const Size(1200, 540);
      await tester.pumpWidget(buildPanel());
      await tester.pumpAndSettle();

      expect(find.text('分栏'), findsNothing);
      expect(find.text('双栏'), findsNothing);
    });
  });

  group('ReaderViewSettings 迁移与滑块缓存热路径', () {
    test('v8 存档平滑迁移到 v9，补齐段间距 0.5em、宽单栏与两端对齐默认值', () {
      final restored = ReaderViewSettings.fromJson(const {
        'version': 8,
        'fontSize': 20.0,
        'lineHeight': 1.8,
        'paletteId': 'eyeCare',
      });
      expect(restored.paragraphSpacing, closeTo(0.5, 0.001));
      expect(restored.columnMode, 'single');
      expect(restored.justify, isTrue);
      expect(restored.toJson()['version'], 9);
    });

    test('rekeyWithoutRemeasure 同步迁移缓存键并避免滑块拖动白屏', () async {
      final loader = ReaderContentLoader(
        allChapters: [ReaderChapter(id: 'c1', chapterNumber: 1, title: '第一章')],
      );
      final initial = ReaderViewSettings(
        readingMode: 'page',
        fontSize: 18,
        lineHeight: 1.8,
        paragraphSpacing: 0.5,
      );
      final loaded = await loader.loadChapter(
        chapterId: 'c1',
        content: const ReaderChapterContent(
          title: '第一章',
          content: '<p>第一段测试正文。</p><p>第二段测试正文。</p>',
        ),
        pageWidth: 720,
        pageHeight: 900,
        settings: initial,
        prepareScrollLayout: false,
      );
      expect(loader.get('c1', initial), same(loaded));

      final dragged = initial.copyWith(
        fontSize: 24,
        lineHeight: 2.0,
        paragraphSpacing: 0.8,
      );
      loader.rekeyWithoutRemeasure('c1', dragged);

      expect(loader.get('c1', dragged), same(loaded));
      expect(loader.get('c1', initial), isNull);
    });
  });
}
