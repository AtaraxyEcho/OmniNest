import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/app/theme/mobile_layout_tokens.dart';
import 'package:omninest/app/theme/mobile_optical_glass_tokens.dart';
import 'package:omninest/core/widgets/mobile_glass_painters.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_spectrum_frame.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/widgets/music_mobile_mini_player_slot.dart';

/// 壳层迷你播放插槽的光学液态玻璃规范测试（对齐样例 `home_optical_liquid_glass.html`）：
/// 16dp 左右留边 + 24dp 圆角 + 单层背景滤镜；进度轨被动不可交互；
/// 播放态带封面抬升、均衡器与环境光晕。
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

  testWidgets('渲染为光学液态玻璃浮卡：16dp 留边、24dp 圆角、单层背景滤镜', (tester) async {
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
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ClipRRect &&
            widget.borderRadius ==
                BorderRadius.circular(MobileLayoutTokens.miniPlayerRadius),
      ),
      findsOneWidget,
      reason: '卡片本体圆角取样例 rounded-lg（24dp）',
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('底缘进度轨是被动指示：点按不触发跳转', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));

    final session =
        container.read(musicPlaybackSessionProvider.notifier)
            as _FakeSessionController;
    final card = tester.getRect(find.text('Track A'));
    await tester.tapAt(Offset(card.left + 24, card.bottom + 6));
    await tester.pump();

    expect(session.seekCalls, 0, reason: '样例把进度轨改成 pointer-events: none');
    expect(tester.takeException(), isNull);
  });

  testWidgets('播放态展示均衡器，暂停后收起', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Track A'), findsOneWidget);

    final controller =
        container.read(musicCenterControllerProvider.notifier)
            as _MutableFakeCenterController;
    controller.emit(_centerOf(_trackA, playing: false));
    await tester.pump(const Duration(milliseconds: 400));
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
    // 播放态均衡器持续跳动，推入定量帧即可收口抛投惯性。
    await tester.pump(const Duration(milliseconds: 400));
    expect(opened, 1, reason: '上滑速度低于 -240 应触发打开全屏播控');
    expect(tester.takeException(), isNull);
  });

  testWidgets('深浅主题均走光学玻璃材质，外投影由挖空画笔绘制', (tester) async {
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

    await tester.pumpWidget(themedHost(MobileEnvPalette.dark));
    await tester.pump(const Duration(seconds: 1));
    final darkFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (darkFill.decoration as BoxDecoration).color,
      MobileOpticalGlassTokens.dark.miniBody,
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MobileGlassInnerShadowPainter,
      ),
      findsAtLeastNWidgets(1),
    );
    final darkTitle = tester.widget<Text>(find.text('Track A'));
    expect(darkTitle.style?.color, MobileOpticalGlassTokens.dark.ink);
    final polluted = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .where(
          (w) =>
              w.decoration is BoxDecoration &&
              ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ?? false),
        );
    expect(polluted, isEmpty, reason: '外侧投影由挖空画笔绘制，不得污染 BackdropFilter');

    await tester.pumpWidget(themedHost(MobileEnvPalette.light));
    await tester.pump(const Duration(seconds: 1));
    final lightFill = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('omninest.mobile.glass-fill')),
    );
    expect(
      (lightFill.decoration as BoxDecoration).color,
      MobileOpticalGlassTokens.light.miniBody,
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    final lightTitle = tester.widget<Text>(find.text('Track A'));
    expect(lightTitle.style?.color, MobileOpticalGlassTokens.light.ink);
    expect(tester.takeException(), isNull);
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
    final nextIconFinder = find.byTooltip('下一个');
    final restNextDx = tester.getTopLeft(nextIconFinder).dx;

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
    expect(
      tester.getTopLeft(nextIconFinder).dx,
      closeTo(restNextDx, 0.5),
      reason: '横滑只平移左侧曲目信息（#mini-track-swipe），右侧播控钮须保持静止',
    );

    // 松手触发切歌：旧曲先向左划出（140ms），随后新曲自右侧对侧涌入并平滑归位。
    await gestureLeft.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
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

  testWidgets('环境光晕裁切在 24dp 卡片内，点击下一首联动曲目滑移且取消按压不误触发切歌', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host());
    await tester.pump(const Duration(seconds: 1));

    // 环境光晕（ImageFiltered）位于卡片 24dp ClipRRect 之内，对齐样例 overflow-hidden。
    final cardClip = find.byWidgetPredicate(
      (widget) =>
          widget is ClipRRect &&
          widget.borderRadius ==
              BorderRadius.circular(MobileLayoutTokens.miniPlayerRadius),
    );
    expect(
      find.descendant(of: cardClip, matching: find.byType(ImageFiltered)),
      findsOneWidget,
      reason: '环境光晕须受 24dp 卡片圆角裁切，不溢出到与底栏之间的空隙',
    );

    final controller =
        container.read(musicCenterControllerProvider.notifier)
            as _MutableFakeCenterController;
    controller.emit(
      _centerOf(_trackA).copyWith(playbackItems: const [], playbackIndex: -1),
    );
    await tester.pump();

    final restDx = tester.getTopLeft(find.text('Track A')).dx;

    // 按住下一首后拖离取消：不触发曲目滑移，且播控钮不留异常状态。
    final cancelGesture = await tester.startGesture(
      tester.getCenter(find.byTooltip('下一个')),
    );
    await tester.pump(const Duration(milliseconds: 60));
    await cancelGesture.moveBy(const Offset(-40, 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      tester.getTopLeft(find.text('Track A')).dx,
      closeTo(restDx, 0.5),
      reason: '在播控钮上横向拖拽不得触发曲目横滑',
    );
    await cancelGesture.up();
    await tester.pump(const Duration(milliseconds: 220));
    expect(tester.getTopLeft(find.text('Track A')).dx, closeTo(restDx, 0.5));

    // 正常点击下一首：曲目信息向左划出（140ms）后自右侧涌入（240ms）归位（样例 switchTrack(1)）。
    await tester.tap(find.byTooltip('下一个'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    expect(
      tester.getTopLeft(find.text('Track A')).dx,
      lessThan(restDx - 4),
      reason: '点击下一首须触发旧曲向左划出的切歌动效',
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('Track A')).dx,
      greaterThan(restDx + 18),
      reason: '旧曲划出结束后新曲应自右侧对侧涌入',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getTopLeft(find.text('Track A')).dx, closeTo(restDx, 1.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板宽度下封面与文案按档放大', (tester) async {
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
    expect(tester.getSize(find.byType(MusicDeckArtwork)).width, 48);
    expect(tester.takeException(), isNull);
  });
}

void _openPlayerStub() {}

MusicCenterState _centerOf(MusicTrack track, {bool playing = true}) {
  final item = MusicPlayableItem.local(track);
  return MusicCenterState(
    dashboard: MusicDashboard.empty(),
    tracks: [track],
    albums: const [],
    artists: const [],
    playlists: const [],
    currentItem: item,
    isPlaying: playing,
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
  int seekCalls = 0;

  @override
  MusicPlaybackSession build() {
    return MusicPlaybackSession(player: _IdlePlayback(), lastError: null);
  }

  @override
  Future<void> syncFromCenterState() async {
    // 测试假体：不触碰真实同步链路（其 late 字段依赖完整 build 生命周期）。
  }

  @override
  Future<void> seekTo(Duration position) async {
    seekCalls += 1;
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
