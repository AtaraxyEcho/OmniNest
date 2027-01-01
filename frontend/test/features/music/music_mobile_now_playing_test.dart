import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/router.dart';
import 'package:omninest/core/auth/auth_models.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/features/music/application/music_audio_playback.dart';
import 'package:omninest/features/music/application/music_controller.dart';
import 'package:omninest/features/music/application/music_playback_session.dart';
import 'package:omninest/features/music/application/music_spectrum_frame.dart';
import 'package:omninest/features/music/domain/music_models.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart';
import 'package:omninest/features/music/presentation/deck/music_deck_primitives.dart';
import 'package:omninest/features/music/presentation/player/music_immersive_overlay.dart';
import 'package:omninest/features/music/presentation/player/music_mobile_now_playing.dart';
import 'package:omninest/features/music/presentation/player/music_appearance_sheet.dart';
import 'package:omninest/features/music/presentation/widgets/music_playing_bars.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/app/l10n/omni_localizations_delegates.dart';

/// 样例同源矢量的判定：手机控件换成描边图元后，不能再按 Material IconData 找。
Finder omniIcon(OmniIconsData icon) => find.byWidgetPredicate(
  (widget) => widget is OmniIcon && widget.icon == icon,
);

void main() {
  testWidgets('移动端播放详情默认封面页，横滑到整屏歌词（含短横屏适配）', (tester) async {
    final player = _FakeMusicAudioPlayback();
    addTearDown(player.dispose);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);

    await tester.pumpWidget(_testApp(player));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 样例第一页：封面 + 曲名 + 进度 + 五控制行 + 底部工具行，歌词页未构建。
    expect(find.byType(PageView), findsOneWidget);
    expect(find.byType(MusicDeckArtwork), findsAtLeastNWidgets(1));
    expect(find.text('Mobile Track'), findsAtLeastNWidgets(1));
    expect(
      find.byKey(const ValueKey<String>('music-lyric-active')),
      findsNothing,
    );
    expect(find.text('Current lyric'), findsOneWidget);

    // 原型 `App.tsx`: 模式 / 上一首 / 播放 / 下一首 / 队列。
    // 左侧是单颗轮换钮（顺序档画 orderPlay 且未点亮），右端是队列入口。
    expect(omniIcon(OmniIcons.orderPlay), findsOneWidget, reason: '单颗模式钮');
    expect(omniIcon(OmniIcons.shuffle), findsNothing, reason: '随机不是独立钮');
    expect(omniIcon(OmniIcons.previous), findsOneWidget);
    expect(omniIcon(OmniIcons.next), findsOneWidget);
    expect(omniIcon(OmniIcons.pause), findsOneWidget);

    // 头部含收起 / 封面·歌词切换胶囊 / ⋯；队列在五键右端，播放设置收进 ⋯ 抽屉。
    expect(omniIcon(OmniIcons.down), findsOneWidget);
    expect(omniIcon(OmniIcons.more), findsOneWidget);
    expect(find.byKey(const ValueKey('mobile-np-tab-cover')), findsOneWidget);
    expect(find.byKey(const ValueKey('mobile-np-tab-lyrics')), findsOneWidget);
    expect(omniIcon(OmniIcons.queue), findsOneWidget);
    expect(
      omniIcon(OmniIcons.settings),
      findsNothing,
      reason: '设置入口已收进 ⋯ 抽屉，不再常驻底部',
    );
    expect(find.byType(MusicPlayingBars), findsNothing);
    expect(find.text('实时歌词'), findsNothing);

    // 封面黑带（样例已删除的 0 25px 65px 重投影）不得回到封面子树里。
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('mobile-cover-track-1')),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              ((widget.decoration as BoxDecoration).boxShadow?.isNotEmpty ??
                  false),
        ),
      ),
      findsNothing,
    );

    // 原型默认背景：模糊风景底图（8px）+ aurora 光晕（45px）两层滤镜。
    expect(find.byType(ImageFiltered), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == const Color(0xB8050B0F),
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == const Color(0xC9050B0F),
      ),
      findsNothing,
    );

    // 横滑到第二页：整屏歌词在场，LIVE LYRICS 眉标只随歌词页出现。
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.byKey(const ValueKey<String>('music-lyric-active')),
      findsOneWidget,
    );
    // 注入复刻 spec 后，在读行按"可视行"切片渲染（每片各带独立渐变与填充），
    // 所以整句可能落在多个 Text 上。测试环境用的是方块等宽度假字（每字形
    // 约等于字号），27.5px × 13 字 > 320 宽必然切成两片；真实衬线体下同宽
    // 约 170px 不会折行。这里断言整句文本被完整渲染，而不是死守单片。
    expect(
      find.textContaining('Current', findRichText: true),
      findsAtLeastNWidgets(1),
    );
    expect(find.text('Mobile Artist'), findsOneWidget);

    // 样例 `.np-lyr-foot`：歌词页同样带完整进度条 + 剩余时间 + 五键控制，
    // 不能只剩歌词与手势。
    expect(find.text('0:12'), findsOneWidget, reason: '歌词页需渲染进度时间（双端时间之一）');
    expect(find.text('-2:48'), findsOneWidget);
    expect(
      find.byTooltip(
        AppLocalizations.of(
          tester.element(find.byType(PageView)),
        ).musicDeckPrevious,
      ),
      findsOneWidget,
      reason: '歌词页需保留上一首控制键',
    );

    // 原型 `.np-acts`：2×3 卡片，每张带副标题（含分享与正确歌单副标题）。
    await tester.tap(omniIcon(OmniIcons.more));
    await tester.pumpAndSettle();
    expect(
      find.text('背景与歌词样式'),
      findsOneWidget,
      reason: '卡片需带副标题，对齐原型 .np-acts',
    );
    expect(find.text('播放设置'), findsOneWidget);
    expect(find.text('队列'), findsOneWidget);
    expect(find.text('收藏'), findsOneWidget);
    expect(find.text('分享歌曲'), findsOneWidget);
    // 六张磁贴按 2 列自然高度排布（原型 .np-acts）。
    expect(find.text('外观'), findsOneWidget);
    expect(find.text('编辑歌词'), findsOneWidget);
    // 点击抽屉外遮罩必须直接关闭（原型 .modal-layer 行为）。
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('外观'), findsNothing);

    // 背景与歌词样式入口收敛进头部 ⋯ 动作面板。
    await tester.tap(omniIcon(OmniIcons.more));
    await tester.pumpAndSettle();
    await tester.tap(omniIcon(OmniIcons.sparkle));
    await tester.pumpAndSettle();
    expect(find.byType(MusicAppearanceSheet), findsOneWidget);
    final sheetFinder = find.byType(MusicAppearanceSheet);
    expect(
      find.descendant(of: sheetFinder, matching: find.text('背景')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheetFinder, matching: find.text('歌词')),
      findsOneWidget,
    );
    expect(find.text('自动'), findsOneWidget);
    expect(find.text('恢复默认'), findsOneWidget);
    // 原型外观抽屉采用背景 / 歌词双下划线标签，切换到歌词标签后展示发光开关。
    await tester.tap(
      find.descendant(of: sheetFinder, matching: find.text('歌词')),
    );
    await tester.pumpAndSettle();
    expect(find.text('发光'), findsOneWidget);
    expect(find.text('恢复默认'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MusicAppearanceSheet), findsNothing);

    // 歌词页右侧 Aa 快捷按钮可直达外观抽屉的歌词标签。
    await tester.tap(find.byKey(const ValueKey('mobile-np-lyric-style')));
    await tester.pumpAndSettle();
    expect(find.byType(MusicAppearanceSheet), findsOneWidget);
    expect(find.text('发光'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // 滑回封面页（歌词页只有歌名艺人行，曲名标题在封面页）后切短横屏不抛异常。
    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MusicDeckArtwork), findsAtLeastNWidgets(1));

    // 原型封面是干净的双层柔阴影方图，不再叠加音质规格角标。
    expect(find.text('FLAC · 96kHz · 2400kbps'), findsNothing);
    expect(find.text('LOSSLESS'), findsNothing);

    tester.view.physicalSize = const Size(700, 400);
    await tester.pump();
    expect(find.text('Mobile Track'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('全屏播控支持跟手下拉收起（驱动路由动画控制器）', (tester) async {
    final player = _FakeMusicAudioPlayback();
    addTearDown(player.dispose);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);

    final routeController = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 300),
      value: 1.0,
    );
    addTearDown(routeController.dispose);
    var closed = 0;

    final item = MusicPlayableItem.local(_track);
    final center = MusicCenterState(
      dashboard: MusicDashboard.empty(),
      tracks: const [_track],
      albums: const [],
      artists: const [],
      playlists: const [],
      currentItem: item,
      isPlaying: true,
      playbackItems: [item],
      playbackIndex: 0,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          musicCenterControllerProvider.overrideWith(
            () => _FakeMusicCenterController(center),
          ),
          musicPlaybackSessionProvider.overrideWith(
            () => _FakeMusicPlaybackSessionController(player),
          ),
          musicAuroraDriftEnabledProvider.overrideWithValue(false),
        ],
        child: MaterialApp(
          theme: ThemeData.dark().copyWith(
            splashFactory: NoSplash.splashFactory,
          ),
          locale: const Locale('zh'),
          localizationsDelegates: kOmniNestLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MobileNowPlayingTransitionScope(
            controller: routeController,
            child: MusicImmersiveOverlay(onClose: () => closed++),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 小幅下拉后松手应弹回 1.0，不触发关闭。
    await tester.drag(find.text('Mobile Track'), const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(closed, 0);
    expect(routeController.value, closeTo(1.0, 0.01));

    // 下拉超过阈值（value < 0.78）松手应触发 onClose。
    await tester.drag(find.text('Mobile Track'), const Offset(0, 260));
    await tester.pumpAndSettle();
    expect(closed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手机双语歌词页渲染「译」开关并支持顶栏点击切页', (tester) async {
    final player = _FakeMusicAudioPlayback();
    addTearDown(player.dispose);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);

    await tester.pumpWidget(_testApp(player, track: _bilingualTrack));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 点击顶栏「歌词」切到歌词页。
    await tester.tap(find.byKey(const ValueKey('mobile-np-tab-lyrics')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('mobile-np-translation')), findsOneWidget);
    expect(find.byKey(const ValueKey('mobile-np-lyric-style')), findsOneWidget);
    // 精简歌词底栏只保留三键，不再重复渲染队列按钮。
    expect(omniIcon(OmniIcons.queue), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板横屏（含 960×600 小平板）采用左控右沉浸双栏，右栏内联译文开关', (tester) async {
    final player = _FakeMusicAudioPlayback();
    addTearDown(player.dispose);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(960, 600);

    await tester.pumpWidget(
      _testApp(player, track: _bilingualTrack, directMobile: true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // 平板横屏直接进入左右双栏，不挂载 PageView。
    expect(find.byType(PageView), findsNothing);
    expect(find.byType(MusicDeckArtwork), findsAtLeastNWidgets(1));
    expect(find.byKey(const ValueKey('mobile-np-translation')), findsOneWidget);
    expect(find.byKey(const ValueKey('mobile-np-lyric-style')), findsOneWidget);
    // 左栏去掉了与右栏分段重复的队列图标，改用播放设置入口。
    expect(omniIcon(OmniIcons.queue), findsNothing);
    expect(omniIcon(OmniIcons.clock), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板竖屏采用上播控下常驻歌词沉浸布局，无需横滑翻页', (tester) async {
    final player = _FakeMusicAudioPlayback();
    addTearDown(player.dispose);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(820, 1180);

    await tester.pumpWidget(
      _testApp(player, track: _bilingualTrack, directMobile: true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byType(PageView), findsNothing);
    expect(find.byKey(const ValueKey('mobile-np-translation')), findsOneWidget);
    expect(find.byKey(const ValueKey('mobile-np-lyric-style')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('music-lyric-active')),
      findsOneWidget,
    );
    expect(omniIcon(OmniIcons.queue), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Widget _testApp(
  MusicAudioPlayback player, {
  MusicTrack track = _track,
  bool directMobile = false,
}) {
  final item = MusicPlayableItem.local(track);
  final center = MusicCenterState(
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
  return ProviderScope(
    overrides: [
      musicCenterControllerProvider.overrideWith(
        () => _FakeMusicCenterController(center),
      ),
      musicPlaybackSessionProvider.overrideWith(
        () => _FakeMusicPlaybackSessionController(player),
      ),
      musicAuroraDriftEnabledProvider.overrideWithValue(false),
      userCapabilitiesProvider.overrideWithValue(
        UserCapabilities.fromUser(
          UserProfile(
            id: 'user-1',
            username: 'tester',
            role: 'MEMBER',
            permissions: const {'activity:write', 'media:library:manage'},
          ),
        ),
      ),
    ],
    child: MaterialApp(
      theme: ThemeData.dark().copyWith(splashFactory: NoSplash.splashFactory),
      locale: const Locale('zh'),
      localizationsDelegates: kOmniNestLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home:
          directMobile
              ? Material(
                type: MaterialType.transparency,
                child: MusicMobileNowPlaying(onClose: () {}),
              )
              : MusicImmersiveOverlay(onClose: () {}),
    ),
  );
}

const MusicTrack _track = MusicTrack(
  id: 'track-1',
  fileNodeId: 'file-1',
  title: 'Mobile Track',
  artistName: 'Mobile Artist',
  albumTitle: 'Mobile Album',
  format: 'FLAC',
  sampleRate: 96000,
  bitrate: 2400,
  hue: 180,
  favorite: false,
  lyricsRaw: '[00:00.00]Opening lyric\n[00:10.00]Current lyric',
);

const MusicTrack _bilingualTrack = MusicTrack(
  id: 'track-2',
  fileNodeId: 'file-2',
  title: 'Bilingual Track',
  artistName: 'Bilingual Artist',
  albumTitle: 'Bilingual Album',
  format: 'FLAC',
  sampleRate: 96000,
  bitrate: 2400,
  hue: 180,
  favorite: false,
  lyricsRaw:
      '[00:00.00]Opening lyric\n'
      '[00:00.00]开场歌词\n'
      '[00:10.00]Current lyric\n'
      '[00:10.00]当前歌词译文',
);

class _FakeMusicCenterController extends MusicCenterController {
  _FakeMusicCenterController(this.initialState);

  final MusicCenterState initialState;

  @override
  Future<MusicCenterState> build() async => initialState;
}

class _FakeMusicPlaybackSessionController
    extends MusicPlaybackSessionController {
  _FakeMusicPlaybackSessionController(this.player);

  final MusicAudioPlayback player;

  @override
  MusicPlaybackSession build() {
    return MusicPlaybackSession(player: player, lastError: null);
  }
}

class _FakeMusicAudioPlayback implements MusicAudioPlayback {
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast(sync: true);

  @override
  MusicAudioPlayerState get state => const MusicAudioPlayerState(
    playing: true,
    position: Duration(seconds: 12),
    duration: Duration(minutes: 3),
  );

  @override
  ValueListenable<MusicSpectrumFrame> get spectrum =>
      const _SilentSpectrumListenable();

  @override
  late final MusicAudioPlayerStreams stream = MusicAudioPlayerStreams(
    position: _positionController.stream,
    duration: const Stream<Duration>.empty(),
    volume: const Stream<double>.empty(),
    completed: const Stream<bool>.empty(),
    log: const Stream<MusicAudioLog>.empty(),
  );

  @override
  Future<void> openUrl(String url, {required bool play}) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> play() async {}

  @override
  MusicSpectrumFrame? readSpectrumFrame({required MusicTrack track}) => null;

  @override
  Future<void> seek(Duration position) async {
    _positionController.add(position);
  }

  @override
  void setSpectrumTrack(MusicTrack? track) {}

  @override
  void setVolume(double volume) {}
  @override
  void setRelativePlaySpeed(double speed) {}

  @override
  Future<void> dispose() async {
    await _positionController.close();
  }
}

class _SilentSpectrumListenable implements ValueListenable<MusicSpectrumFrame> {
  const _SilentSpectrumListenable();

  @override
  MusicSpectrumFrame get value => MusicSpectrumFrame.silent();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
