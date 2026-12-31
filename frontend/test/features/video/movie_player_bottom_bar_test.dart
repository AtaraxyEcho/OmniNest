import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_theme_palette.dart';
import 'package:omninest/features/video/domain/movie_models.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_bottom_bar.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_controls.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_icons.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

Finder _findGlyph(MoviePlayerGlyphKind kind) => find.byWidgetPredicate(
  (widget) => widget is MoviePlayerGlyph && widget.kind == kind,
);

void main() {
  testWidgets('compact controls fit a narrow mobile viewport', (tester) async {
    await _pumpBottomBar(
      tester,
      size: const Size(320, 568),
      isMobile: true,
      textScaler: const TextScaler.linear(2),
    );

    expect(find.byKey(const Key('moviePlayerControlsCompact')), findsOneWidget);
    // 原型紧凑底栏 `.mxp-row`：左侧 `current / total`，右侧字幕等工具钮；
    // 播放/上下集在中键组，设置在顶栏（底部不再重复堆砌）。
    expect(_findGlyph(MoviePlayerGlyphKind.subtitlesOff), findsOneWidget);
    expect(_findGlyph(MoviePlayerGlyphKind.settings), findsNothing);
    expect(_findGlyph(MoviePlayerGlyphKind.audioTrack), findsNothing);
    expect(_findGlyph(MoviePlayerGlyphKind.play), findsNothing);
    // 单行组合时间（current / total）。
    expect(find.byKey(const Key('moviePlayerEdgeTimes')), findsOneWidget);
    expect(find.textContaining('00:12'), findsOneWidget);
    expect(find.textContaining('00:120'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('medium controls are selected for a constrained desktop window', (
    tester,
  ) async {
    await _pumpBottomBar(tester, size: const Size(1100, 700), isMobile: false);

    expect(find.byKey(const Key('moviePlayerControlsMedium')), findsOneWidget);
    expect(find.byKey(const Key('moviePlayerControlsExpanded')), findsNothing);
    expect(find.byType(SpeedButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile landscape keeps the same converged chrome at left', (
    tester,
  ) async {
    await _pumpBottomBar(tester, size: const Size(900, 500), isMobile: true);

    // 移动播放器只有一种 chrome：横屏不再切回桌面密度行（那会重新长出
    // 传输行与音量条），仍是时间在左、工具在右的单行底栏。
    expect(find.byKey(const Key('moviePlayerControlsExpanded')), findsNothing);
    expect(find.byKey(const Key('moviePlayerControlsCompact')), findsOneWidget);
    expect(find.byKey(const Key('moviePlayerTransportControls')), findsNothing);
    expect(_findGlyph(MoviePlayerGlyphKind.subtitlesOff), findsOneWidget);
    expect(_findGlyph(MoviePlayerGlyphKind.play), findsNothing);
    expect(_findGlyph(MoviePlayerGlyphKind.volumeHigh), findsNothing);
    expect(find.byKey(const Key('moviePlayerEdgeTimes')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded controls are selected for a wide desktop window', (
    tester,
  ) async {
    await _pumpBottomBar(tester, size: const Size(1500, 800), isMobile: false);

    expect(
      find.byKey(const Key('moviePlayerControlsExpanded')),
      findsOneWidget,
    );
    expect(find.byType(Slider), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('left and right control groups occupy opposite edges', (
    tester,
  ) async {
    await _pumpBottomBar(tester, size: const Size(1500, 800), isMobile: false);

    final viewportRect = tester.getRect(
      find.byKey(const Key('moviePlayerControlViewport')),
    );
    final contentPadding = tester.widget<AnimatedPadding>(
      find.byKey(const Key('moviePlayerBottomBarContent')),
    );
    final transportRect = tester.getRect(
      find.byKey(const Key('moviePlayerTransportControls')),
    );
    final rightControlsRect = tester.getRect(
      find.byKey(const Key('moviePlayerRightControls')),
    );
    final previousCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.skipPrev),
    );
    final playCenter = tester.getCenter(_findGlyph(MoviePlayerGlyphKind.play));
    final nextCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.skipNext),
    );
    final languageCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.audioTrack),
    );
    final subtitleCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.subtitlesOff),
    );
    final speedCenter = tester.getCenter(find.byType(SpeedButton));
    final settingsCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.settings),
    );
    final fullscreenCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.fullscreenEnter),
    );

    expect(
      transportRect.left,
      closeTo(
        viewportRect.left + (contentPadding.padding as EdgeInsets).left,
        0.1,
      ),
    );
    expect(previousCenter.dx, lessThan(playCenter.dx));
    expect(nextCenter.dx, greaterThan(playCenter.dx));
    expect(
      rightControlsRect.right,
      closeTo(
        viewportRect.right - (contentPadding.padding as EdgeInsets).right,
        0.1,
      ),
    );
    expect(languageCenter.dx, lessThan(subtitleCenter.dx));
    expect(subtitleCenter.dx, lessThan(speedCenter.dx));
    expect(speedCenter.dx, lessThan(settingsCenter.dx));
    expect(settingsCenter.dx, lessThan(fullscreenCenter.dx));
  });

  testWidgets('compact time sits left and tools sit right', (tester) async {
    await _pumpBottomBar(tester, size: const Size(320, 568), isMobile: true);

    final viewportRect = tester.getRect(
      find.byKey(const Key('moviePlayerControlViewport')),
    );
    final timeCenter = tester.getCenter(
      find.byKey(const Key('moviePlayerEdgeTimes')),
    );
    final subtitleCenter = tester.getCenter(
      _findGlyph(MoviePlayerGlyphKind.subtitlesOff),
    );

    // 单行工具行：时间贴左缘，字幕等工具贴右缘，无传输行。
    expect(find.byKey(const Key('moviePlayerTransportControls')), findsNothing);
    expect(timeCenter.dx, lessThan(viewportRect.left + viewportRect.width / 2));
    expect(
      subtitleCenter.dx,
      greaterThan(viewportRect.left + viewportRect.width / 2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('fullscreen keeps control bar pinned near the screen edge', (
    tester,
  ) async {
    await _pumpBottomBar(
      tester,
      size: const Size(1920, 1080),
      isMobile: false,
      isFullscreen: false,
    );
    final windowedPadding = tester.widget<AnimatedPadding>(
      find.byKey(const Key('moviePlayerBottomBarContent')),
    );
    final windowedViewport = tester.getSize(
      find.byKey(const Key('moviePlayerControlViewport')),
    );

    await _pumpBottomBar(
      tester,
      size: const Size(1920, 1080),
      isMobile: false,
      isFullscreen: true,
    );
    final fullscreenPadding = tester.widget<AnimatedPadding>(
      find.byKey(const Key('moviePlayerBottomBarContent')),
    );
    final fullscreenViewport = tester.getSize(
      find.byKey(const Key('moviePlayerControlViewport')),
    );
    final fullscreenButtonRect = tester.getRect(
      _findGlyph(MoviePlayerGlyphKind.fullscreenExit),
    );
    final fullscreenTransportRect = tester.getRect(
      find.byKey(const Key('moviePlayerTransportControls')),
    );

    expect(
      (fullscreenPadding.padding as EdgeInsets).bottom,
      // 全屏/无边框态控件应贴底，不再按 4K 高度比例抬升。
      lessThanOrEqualTo((windowedPadding.padding as EdgeInsets).bottom + 4),
    );
    expect(windowedViewport.width, 1920);
    expect(fullscreenViewport.width, 1920);
    expect(1920 - fullscreenButtonRect.right, lessThan(80));
    // 控制条底部应贴近窗口底缘。
    expect(1080 - fullscreenTransportRect.bottom, lessThan(40));
  });

  testWidgets('ultrawide fullscreen controls use the full viewport width', (
    tester,
  ) async {
    await _pumpBottomBar(
      tester,
      size: const Size(3840, 2160),
      isMobile: false,
      isFullscreen: true,
    );

    final viewport = tester.getSize(
      find.byKey(const Key('moviePlayerControlViewport')),
    );
    final fullscreenButtonRect = tester.getRect(
      _findGlyph(MoviePlayerGlyphKind.fullscreenExit),
    );
    expect(viewport.width, 3840);
    expect(3840 - fullscreenButtonRect.right, lessThan(80));
  });

  testWidgets('移动紧凑行控件保留触控尺寸下限（手机 44 / 平板 48）', (tester) async {
    await _pumpBottomBar(tester, size: const Size(390, 844), isMobile: true);

    final phoneButtons = find.byType(MoviePlayerIconButton);
    expect(phoneButtons.evaluate().length, greaterThan(0));
    for (var index = 0; index < phoneButtons.evaluate().length; index++) {
      final size = tester.getSize(phoneButtons.at(index));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }

    await _pumpBottomBar(tester, size: const Size(1024, 768), isMobile: true);
    final tabletButtons = find.byType(MoviePlayerIconButton);
    expect(tabletButtons.evaluate().length, greaterThan(0));
    for (var index = 0; index < tabletButtons.evaluate().length; index++) {
      expect(tester.getSize(tabletButtons.at(index)), const Size(48, 48));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop window resizing crosses responsive control densities', (
    tester,
  ) async {
    await _pumpBottomBar(tester, size: const Size(1500, 800), isMobile: false);
    expect(
      find.byKey(const Key('moviePlayerControlsExpanded')),
      findsOneWidget,
    );

    await _pumpBottomBar(tester, size: const Size(1100, 700), isMobile: false);
    expect(find.byKey(const Key('moviePlayerControlsMedium')), findsOneWidget);

    await _pumpBottomBar(tester, size: const Size(680, 560), isMobile: false);
    expect(find.byKey(const Key('moviePlayerControlsCompact')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面端拖动进度条时时间标签实时跟随 seekValue 更新', (tester) async {
    await _pumpBottomBar(
      tester,
      size: const Size(1500, 800),
      isMobile: false,
      isSeeking: true,
      seekValue: 0.5,
    );

    // 总时长 120s，拖动到 50% 应显示 00:60 / 00:120 而不是旧 polledPosition 00:12 / 00:120。
    expect(find.text('00:60  /  00:120'), findsOneWidget);
    expect(find.text('00:12  /  00:120'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpBottomBar(
  WidgetTester tester, {
  required Size size,
  required bool isMobile,
  bool isFullscreen = false,
  bool isSeeking = false,
  double seekValue = 0,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final position = ValueNotifier<Duration>(const Duration(seconds: 12));
  addTearDown(position.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: OmniNestTheme.from(AppThemePalette.dark),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(size: size, textScaler: textScaler),
            child: child!,
          ),
      home: Scaffold(
        body: Stack(
          children: [
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: MoviePlayerBottomBar(
                plan: const PlaybackPlan(
                  videoItemId: 'video-id',
                  mode: 'DIRECT_PLAY',
                  url: 'https://example.test/video.mp4',
                  positionSeconds: 12,
                  durationSeconds: 120,
                  subtitles: [],
                ),
                polledPosition: position,
                playerDuration: const Duration(seconds: 120),
                bufferProgress: ValueNotifier<double>(0.4),
                isSeeking: isSeeking,
                seekValue: seekValue,
                onSeekStart: (_) {},
                onSeeking: (_) {},
                onSeekEnd: (_) {},
                onMouseActivity: () {},
                volume: 80,
                isMuted: false,
                onToggleMute: () {},
                onVolumeChanged: (_) {},
                setPlayerVolume: (_) {},
                playbackSpeed: 1,
                activeSubtitleId: null,
                onAudioTap: () {},
                onSubtitleTap: () {},
                onSpeedTap: () {},
                onSettingsTap: () {},
                onFullscreenTap: () {},
                isFullscreen: isFullscreen,
                formatDuration: (duration) => '00:${duration.inSeconds}',
                playing: Stream<bool>.value(false),
                onPlayPause: () {},
                isMobile: isMobile,
                onPreviousEpisode: () {},
                onNextEpisode: () {},
              ),
            ),
          ],
        ),
      ),
    ),
  );

  await tester.pump(const Duration(milliseconds: 240));
}
