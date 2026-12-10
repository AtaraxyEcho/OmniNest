import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_glass_tokens.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/application/music_spectrum_frame.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_mobile_mini_player_slot.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 壳层迷你播放插槽的浮起卡片规范测试：
/// 左右 10 留边 + 圆角 18 + 高 58（样例配方，不再与底栏同宽贴边）；
/// 下滑收起后同曲保持隐藏、切歌自动回归。
void main() {
  late ProviderContainer container;

  Widget host() {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: ThemeData.dark(),
        localizationsDelegates: kOmniNestLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: const Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MusicMobileMiniPlayerSlot(onOpenPlayer: _openPlayerStub),
          ),
        ),
      ),
    );
  }

  setUp(() {
    container = ProviderContainer(
      overrides: [
        musicCenterControllerProvider.overrideWith(
          () => _MutableFakeCenterController(_centerOf(_trackA)),
        ),
        musicPlaybackSessionProvider.overrideWith(
          () => _FakeSessionController(),
        ),
      ],
    );
    addTearDown(() => container.dispose());
  });

  testWidgets('渲染为液态玻璃全圆角胶囊：左右留边、圆角 999、按视口钳制高 52-58（liquid.css v5 配方）', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(MusicMobileMiniPlayerSlot), findsOneWidget);

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Padding &&
            widget.padding == const EdgeInsets.fromLTRB(16, 0, 16, 8),
      ),
      findsOneWidget,
      reason: '浮起卡片与底栏之间留出 8dp 间隙并保持 16dp 左右留边',
    );

    final clip = tester.widget<ClipRRect>(find.byType(ClipRRect).first);
    expect(clip.borderRadius, BorderRadius.circular(999));

    expect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 52,
      ),
      findsOneWidget,
    );

    // 玻璃模糊保留（BackdropFilter 在圆角裁剪内）。
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下滑收起后同曲保持隐藏，切歌自动回归', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Track A'), findsOneWidget);

    await tester.fling(find.text('Track A'), const Offset(0, 160), 800);
    await tester.pumpAndSettle();
    expect(find.text('Track A'), findsNothing, reason: '下滑收起');

    final controller =
        container.read(musicCenterControllerProvider.notifier)
            as _MutableFakeCenterController;

    // 同一曲（状态刷新）保持隐藏。
    controller.emit(_centerOf(_trackA));
    await tester.pump();
    expect(find.text('Track A'), findsNothing);

    // 切歌后回归。
    controller.emit(_centerOf(_trackB));
    await tester.pump();
    expect(find.text('Track B'), findsOneWidget);
  });

  testWidgets('平板迷你播放器采用固定停靠高度与宽屏封面尺寸', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1280);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget tabletHost() {
      return UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomRight,
              child: MusicMobileMiniPlayerSlot(
                onOpenPlayer: _openPlayerStub,
                maxWidth: 460,
                outerPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(tabletHost());
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 60,
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<ClipRRect>(find.byType(ClipRRect).first).borderRadius,
      BorderRadius.circular(999),
    );
    expect(tester.getSize(find.byType(MusicDeckArtwork)).width, 48);
    expect(tester.widget<Text>(find.text('Track A')).style?.fontSize, 14);

    tester.view.physicalSize = const Size(1200, 900);
    await tester.pumpWidget(tabletHost());
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 64,
      ),
      findsOneWidget,
    );
    expect(tester.getSize(find.byType(MusicDeckArtwork)).width, 52);
    expect(tester.takeException(), isNull);
  });

  testWidgets('上滑迷你播放条触发打开全屏播控', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var opened = 0;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData.dark(),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: MusicMobileMiniPlayerSlot(onOpenPlayer: () => opened++),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    await tester.fling(find.text('Track A'), const Offset(0, -160), 800);
    // 播放态均衡器（mini-wave）持续跳动，推入定量帧即可收口抛投惯性。
    await tester.pump(const Duration(milliseconds: 400));
    expect(opened, 1, reason: '上滑速度低于 -240 应触发打开全屏播控');
    expect(tester.takeException(), isNull);
  });

  testWidgets('深色与浅色主题均采用 liquid.css 通透液态玻璃且无实心阴影污染模糊', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget themedHost(MobileEnvPalette palette) {
      return UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            brightness: palette.brightness,
          ).withEnvPalette(palette),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: MusicMobileMiniPlayerSlot(onOpenPlayer: _openPlayerStub),
            ),
          ),
        ),
      );
    }

    // 暗色模式：30% 本体 + 单层 BackdropFilter + v5 4 层内倒角 + 暗态字影。
    await tester.pumpWidget(themedHost(MobileEnvPalette.dark));
    await tester.pump(const Duration(seconds: 1));
    final darkFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (darkFill.decoration as BoxDecoration).color,
      MobileGlassTokens.dark.miniBody,
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MobileGlassInnerShadowPainter,
      ),
      findsAtLeastNWidgets(1),
    );
    final darkTitle = tester.widget<Text>(find.text('Track A'));
    expect(darkTitle.style?.color, MobileGlassTokens.dark.inkActive);
    expect(darkTitle.style?.shadows, isNotEmpty);
    final polluted = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .where(
          (w) =>
              w.decoration is BoxDecoration &&
              ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ?? false),
        );
    expect(polluted, isEmpty, reason: '外侧投影由挖空画笔绘制，不得污染 BackdropFilter');

    // 浅色模式：零雾白本体 + 单层 BackdropFilter + 轻白字影保可读。
    await tester.pumpWidget(themedHost(MobileEnvPalette.light));
    await tester.pump(const Duration(seconds: 1));
    final lightFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (lightFill.decoration as BoxDecoration).color,
      MobileGlassTokens.light.miniBody,
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    final lightTitle = tester.widget<Text>(find.text('Track A'));
    expect(lightTitle.style?.color, MobileGlassTokens.light.inkActive);
    expect(lightTitle.style?.shadows, MobileGlassTokens.light.textShadows);
  });

  testWidgets('水平慢速多帧拖拽跟手位移与对侧涌入回弹顺滑，不因复合阻尼卡死', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));
    // 测试假体未初始化 late 队列持久化字段，置空队列让 nextTrack 走无副作用早退，
    // 专注验证横滑跟手位移与对侧涌入动效。
    final controller =
        container.read(musicCenterControllerProvider.notifier)
            as _MutableFakeCenterController;
    controller.emit(
      _centerOf(_trackA).copyWith(playbackItems: const [], playbackIndex: -1),
    );
    await tester.pump();

    double trackTitleDx() => tester.getTopLeft(find.text('Track A')).dx;
    final restDx = trackTitleDx();

    // 慢速 12 帧左滑 96dp（扣除 18dp touchSlop 后约 72dp 有效行程，单次阻尼产生 ~50dp 位移，
    // 而非旧复合阻尼卡死在 ~20dp），验证轻松跨过 46dp 切歌阈值并触发对侧涌入。
    final gestureLeft = await tester.startGesture(
      tester.getCenter(find.text('Track A')),
    );
    for (var i = 0; i < 12; i++) {
      await gestureLeft.moveBy(const Offset(-8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final draggedShift = restDx - trackTitleDx();
    expect(
      draggedShift,
      greaterThan(45),
      reason: '12 帧累计左滑 96dp 应跟手移动约 50dp，避免逐帧复合阻尼卡滞',
    );

    // 松手触发切歌后进入对侧（右侧 +46dp）涌入并平滑归位到 restDx。
    await gestureLeft.up();
    await tester.pump();
    expect(
      trackTitleDx(),
      greaterThan(restDx + 20),
      reason: '左滑提交切下一曲后内容应从右侧对侧涌入',
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(trackTitleDx(), closeTo(restDx, 1.0));
    expect(tester.takeException(), isNull);
  });
}

void _openPlayerStub() {}

MusicCenterState _centerOf(MusicTrack track) {
  final item = MusicPlayableItem.local(track);
  return MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: [track],
    albums: const [],
    artists: const [],
    playlists: const [],
    currentItem: item,
    isPlaying: true,
    playbackItems: [item],
    playbackIndex: 0,
  );
}

const MusicTrack _trackA = MusicTrack(
  id: 'track-a',
  fileNodeId: 'file-a',
  title: 'Track A',
  artistName: 'Artist A',
  albumTitle: 'Album A',
  format: 'FLAC',
  favorite: false,
);

const MusicTrack _trackB = MusicTrack(
  id: 'track-b',
  fileNodeId: 'file-b',
  title: 'Track B',
  artistName: 'Artist B',
  albumTitle: 'Album B',
  format: 'FLAC',
  favorite: false,
);

class _MutableFakeCenterController extends MusicCenterController {
  _MutableFakeCenterController(this.initialState);

  final MusicCenterState initialState;

  @override
  Future<MusicCenterState> build() async => initialState;

  void emit(MusicCenterState next) {
    state = AsyncData(next);
  }
}

class _FakeSessionController extends MusicPlaybackSessionController {
  @override
  MusicPlaybackSession build() {
    return MusicPlaybackSession(player: _IdlePlayback(), lastError: null);
  }

  @override
  Future<void> syncFromCenterState() async {
    // 测试假体：不触碰真实同步链路（其 late 字段依赖完整 build 生命周期）。
  }
}

class _IdlePlayback implements MusicAudioPlayback {
  @override
  MusicAudioPlayerState get state => const MusicAudioPlayerState(
    playing: true,
    position: Duration(seconds: 12),
    duration: Duration(minutes: 3),
  );

  @override
  ValueListenable<MusicSpectrumFrame> get spectrum => const _SilentSpectrum();

  @override
  late final MusicAudioPlayerStreams stream = MusicAudioPlayerStreams(
    position: const Stream<Duration>.empty(),
    duration: const Stream<Duration>.empty(),
    volume: const Stream<double>.empty(),
    completed: const Stream<bool>.empty(),
    log: const Stream<MusicAudioLog>.empty(),
  );

  @override
  Future<void> openUrl(String url, {required bool play}) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  void setVolume(double volume) {}
  @override
  void setRelativePlaySpeed(double speed) {}

  @override
  void setSpectrumTrack(MusicTrack? track) {}

  @override
  MusicSpectrumFrame? readSpectrumFrame({required MusicTrack track}) => null;

  @override
  Future<void> dispose() async {}
}

class _SilentSpectrum implements ValueListenable<MusicSpectrumFrame> {
  const _SilentSpectrum();

  @override
  MusicSpectrumFrame get value => MusicSpectrumFrame.silent();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
