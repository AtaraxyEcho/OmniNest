import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_sheets.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

void main() {
  for (final scenario in const [
    (name: '窄屏', size: Size(320, 568)),
    (name: '短横屏', size: Size(640, 360)),
    (name: '宽横屏', size: Size(740, 360)),
  ]) {
    testWidgets('${scenario.name}和大字体下字幕列表保持可滚动且不溢出', (tester) async {
      await tester.binding.setSurfaceSize(scenario.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final subtitles = List<PlaybackSubtitle>.generate(
        30,
        (index) => PlaybackSubtitle(
          id: 'subtitle-$index',
          language: 'zh-Hans-very-long-language-name-$index',
          label: '很长的字幕轨道名称用于验证窄屏和大字体布局 $index',
          kind: index.isEven ? 'EXTERNAL' : 'SUBTITLE',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: OmniNestTheme.from(AppThemePalette.dark),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed:
                          () => showSubtitleSheet(
                            context: context,
                            plan: PlaybackPlan(
                              videoItemId: 'video-1',
                              mode: 'DIRECT_PLAY',
                              url: 'https://example.test/video.mp4',
                              positionSeconds: 0,
                              durationSeconds: 600,
                              subtitles: subtitles,
                            ),
                            activeSubtitleId: null,
                            embeddedSubtitles: const [],
                            importedSubtitle: null,
                            onSelect: (_) {},
                            onSelectEmbedded: (_) {},
                            onImport: () async {},
                            onDisable: () {},
                            onClosed: () {},
                          ),
                      child: const Text('open'),
                    ),
                  ),
                ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byType(ListView), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (var index = 0; index < 6; index++) {
        await tester.drag(find.byType(ListView), const Offset(0, -800));
        await tester.pump();
      }
      expect(find.textContaining('29'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('字幕面板支持偏移步进、归零、颜色与背景切换且设置面板支持自动连播开关', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    double offset = 0.0;
    String color = 'white';
    double bgOpacity = 0.6;
    bool autoplay = true;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        theme: OmniNestTheme.from(AppThemePalette.dark),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder:
              (context) => Scaffold(
                body: Row(
                  children: [
                    FilledButton(
                      onPressed:
                          () => showSubtitleSheet(
                            context: context,
                            plan: const PlaybackPlan(
                              videoItemId: 'video-1',
                              mode: 'DIRECT_PLAY',
                              url: 'https://example.test/video.mp4',
                              positionSeconds: 0,
                              durationSeconds: 600,
                              subtitles: [],
                            ),
                            activeSubtitleId: null,
                            embeddedSubtitles: const [],
                            importedSubtitle: null,
                            onSelect: (_) {},
                            onSelectEmbedded: (_) {},
                            onImport: () async {},
                            onDisable: () {},
                            onClosed: () {},
                            subtitleScale: 1.0,
                            onSubtitleScaleChanged: (_) {},
                            subtitleOffsetSeconds: offset,
                            onSubtitleOffsetChanged: (v) => offset = v,
                            subtitleColor: color,
                            onSubtitleColorChanged: (v) => color = v,
                            subtitleBgOpacity: bgOpacity,
                            onSubtitleBgOpacityChanged: (v) => bgOpacity = v,
                          ),
                      child: const Text('subtitles'),
                    ),
                    FilledButton(
                      onPressed:
                          () => showSettingsSheet(
                            context: context,
                            plan: const PlaybackPlan(
                              videoItemId: 'video-1',
                              mode: 'DIRECT_PLAY',
                              url: 'https://example.test/video.mp4',
                              positionSeconds: 0,
                              durationSeconds: 600,
                              subtitles: [],
                            ),
                            playbackSpeed: 1.0,
                            currentRatioLabel: '原始比例',
                            audioMode: 'cached',
                            activeSubtitleId: null,
                            autoplayNextEpisode: autoplay,
                            onAutoplayNextChanged: (v) => autoplay = v,
                            onSpeedTap: () {},
                            onAspectRatioTap: () {},
                            onAudioTap: null,
                            onSubtitleTap: () {},
                            onInfoTap: () {},
                            onClosed: () {},
                          ),
                      child: const Text('settings'),
                    ),
                  ],
                ),
              ),
        ),
      ),
    );

    await tester.tap(find.text('subtitles'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('+0.5s'));
    await tester.pump();
    expect(offset, 0.5);

    // 此时当前偏移显示与步进钮同为 "+0.5s"，点击右侧步进钮 (.last) 递增至 +1.0s。
    await tester.tap(find.text('+0.5s').last);
    await tester.pump();
    expect(offset, 1.0);

    await tester.tap(find.text('+1.0s'));
    await tester.pump();
    expect(offset, 0.0);

    await tester.tap(find.text('暖黄'));
    await tester.pump();
    expect(color, 'yellow');

    await tester.tap(find.text('深底'));
    await tester.pump();
    expect(bgOpacity, 0.9);

    Navigator.of(tester.element(find.text('暖黄'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('自动连播下一集'));
    await tester.pump();
    expect(autoplay, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('英文大字号下字幕外观面板不发生水平溢出', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: OmniNestTheme.from(AppThemePalette.dark),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
        home: Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed:
                        () => showSubtitleSheet(
                          context: context,
                          plan: const PlaybackPlan(
                            videoItemId: 'video-1',
                            mode: 'DIRECT_PLAY',
                            url: 'https://example.test/video.mp4',
                            positionSeconds: 0,
                            durationSeconds: 600,
                            subtitles: [],
                          ),
                          activeSubtitleId: null,
                          embeddedSubtitles: const [],
                          importedSubtitle: null,
                          onSelect: (_) {},
                          onSelectEmbedded: (_) {},
                          onImport: () async {},
                          onDisable: () {},
                          onClosed: () {},
                          subtitleScale: 1.0,
                          onSubtitleScaleChanged: (_) {},
                          subtitleOffsetSeconds: 0.5,
                          onSubtitleOffsetChanged: (_) {},
                          subtitleColor: 'white',
                          onSubtitleColorChanged: (_) {},
                          subtitleBgOpacity: 0.6,
                          onSubtitleBgOpacityChanged: (_) {},
                        ),
                    child: const Text('open'),
                  ),
                ),
              ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Subtitle background'), findsOneWidget);
    expect(find.text('Subtitle timing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
