import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart'
    show PointerScrollEvent, PointerSignalEvent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omninest/app/desktop/desktop_icons.dart';
import 'package:omninest/app/desktop/desktop_keyboard_scope.dart';
import 'package:omninest/app/desktop/desktop_np_style.dart';
import 'package:omninest/app/desktop/desktop_player_bar.dart'
    show formatDesktopClock;
import 'package:omninest/app/desktop/desktop_routes.dart';
import 'package:omninest/app/desktop/desktop_shell_state.dart';
import 'package:omninest/app/desktop/desktop_toast.dart';
import 'package:omninest/app/desktop/pages/desktop_music_metadata_drawer.dart';
import 'package:omninest/app/desktop/pages/desktop_now_playing_lyrics.dart';
import 'package:omninest/app/desktop/pages/desktop_now_playing_spectrum.dart';
import 'package:omninest/app/desktop/widgets/desktop_controls.dart';
import 'package:omninest/app/desktop/widgets/desktop_cover.dart';
import 'package:omninest/app/desktop/widgets/desktop_glass.dart';
import 'package:omninest/app/desktop/widgets/desktop_music_quality_badge.dart';
import 'package:omninest/app/desktop/widgets/desktop_np_style_panel.dart';
import 'package:omninest/app/desktop/widgets/desktop_track_hue.dart';
import 'package:omninest/app/desktop/widgets/desktop_visualizer.dart';
import 'package:omninest/app/desktop/widgets/desktop_window_controls.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/utils/fullscreen_helper.dart' as fs;
import 'package:omninest/core/widgets/desktop_shell_scope.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/desktop/desktop_motion.dart';
import 'package:omninest/app/theme/desktop/desktop_palette.dart';
import 'package:omninest/app/theme/desktop/desktop_skin.dart';
import 'package:omninest/app/theme/desktop/desktop_theme.dart';
import 'package:omninest/app/theme/desktop/desktop_type.dart';
import 'package:omninest/core/auth/user_capabilities.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/core/theme/motion_token.dart';
import 'package:omninest/core/utils/file_size_formatter.dart';
import 'package:omninest/core/utils/route_exit.dart';
import 'package:omninest/features/backdrop/backdrop_ui.dart';
import 'package:omninest/features/music/domain/music_playable_item.dart'
    show LocalMusicRef;
import 'package:omninest/features/music/music_portal.dart';

part 'desktop_now_playing_deck.dart';
part 'desktop_now_playing_panels.dart';
part 'desktop_now_playing_transport.dart';

/// 桌面「正在播放」覆盖层（样例 `Music.tsx` 的 NowPlaying）。
class DesktopNowPlayingPage extends ConsumerStatefulWidget {
  const DesktopNowPlayingPage({super.key});

  @override
  ConsumerState<DesktopNowPlayingPage> createState() =>
      _DesktopNowPlayingPageState();
}

class _DesktopNowPlayingPageState extends ConsumerState<DesktopNowPlayingPage>
    with SingleTickerProviderStateMixin {
  static const String _bilingualPrefKey = 'omninest.desktop.npShowTranslation';
  static const Duration _seekStep = Duration(seconds: 5);
  static const double _volumeStep = 5;

  /// 真实 33⅓ RPM（60 / 33.333 ≈ 1.8s 一圈，对齐 desktop.css:387）。
  static const Duration _vinylRpmDuration = Duration(milliseconds: 1800);

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: _vinylRpmDuration,
  );
  int _tab = 0;
  bool _dragging = false;
  double? _dragValue;
  bool _styleOpen = false;
  bool _showTranslation = true;
  bool _webFullscreen = false;
  bool _lastFullscreen = false;
  bool _topBarHovered = false;
  bool _fullscreenChromeVisible = true;
  Timer? _fullscreenIdleTimer;
  double _lastAudibleVolume = 100;
  bool Function(KeyEvent)? _keyHandler;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    unawaited(ref.read(desktopNpStyleProvider.notifier).load());
    unawaited(_loadBilingualPref());
    if (kIsWeb) {
      _webFullscreen = fs.isFullscreen;
      fs.addFullscreenChangeListener(_handleWebFullscreenChange);
    }
  }

  void _handleWebFullscreenChange(bool active) {
    if (mounted) {
      setState(() => _webFullscreen = active);
    } else {
      _webFullscreen = active;
    }
  }

  void _toggleFullscreen() {
    if (kIsWeb) {
      fs.toggleFullscreen();
      return;
    }
    unawaited(
      ref.read(windowChromeControllerProvider.notifier).toggleFullscreen(),
    );
  }

  void _syncFullscreenIdle(bool isFullscreen) {
    if (isFullscreen == _lastFullscreen) return;
    _lastFullscreen = isFullscreen;
    _fullscreenIdleTimer?.cancel();
    _fullscreenIdleTimer = null;
    if (isFullscreen) {
      _fullscreenChromeVisible = true;
      _armFullscreenIdleTimer();
    } else {
      _fullscreenChromeVisible = true;
    }
  }

  void _armFullscreenIdleTimer() {
    _fullscreenIdleTimer?.cancel();
    if (!_lastFullscreen || _topBarHovered || _styleOpen) return;
    _fullscreenIdleTimer = Timer(DesktopMotion.slideshowIdle, () {
      if (!mounted || !_lastFullscreen || _topBarHovered || _styleOpen) return;
      if (_fullscreenChromeVisible) {
        setState(() => _fullscreenChromeVisible = false);
      }
    });
  }

  void _revealFullscreenChrome() {
    if (!_lastFullscreen) return;
    if (!_fullscreenChromeVisible) {
      setState(() => _fullscreenChromeVisible = true);
    }
    _armFullscreenIdleTimer();
  }

  void _setTopBarHovered(bool hovered) {
    if (_topBarHovered == hovered) return;
    setState(() => _topBarHovered = hovered);
    if (hovered) {
      _fullscreenIdleTimer?.cancel();
      if (!_fullscreenChromeVisible) {
        setState(() => _fullscreenChromeVisible = true);
      }
    } else {
      _armFullscreenIdleTimer();
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (!mounted || !isDesktopImmersiveKeyboardReady(context)) return false;
    return _keyHandler?.call(event) ?? false;
  }

  Future<void> _loadBilingualPref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_bilingualPrefKey);
      if (saved != null && mounted) {
        setState(() => _showTranslation = saved);
      }
    } on Object {
      // 忽略偏好读取异常，默认开启双语。
    }
  }

  Future<void> _toggleTranslation() async {
    final next = !_showTranslation;
    setState(() => _showTranslation = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_bilingualPrefKey, next);
    } on Object {
      // 忽略偏好写入异常。
    }
  }

  Future<void> _toggleFavorite({
    required MusicPlayableItem? item,
    required MusicTrack track,
    required bool canManageOwnActivity,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (!canManageOwnActivity) {
      showDesktopToast(
        context,
        l10n.desktopMusicNoFavoritePermission,
        kind: DesktopToastKind.warn,
        icon: DesktopIcons.info,
      );
      return;
    }
    if (item?.ref is! LocalMusicRef) {
      showDesktopToast(
        context,
        l10n.desktopMusicLocalFavoriteOnly,
        kind: DesktopToastKind.info,
        icon: DesktopIcons.info,
      );
      return;
    }
    final wasFavorite = track.favorite;
    try {
      await ref
          .read(musicCenterControllerProvider.notifier)
          .toggleFavorite(track);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        wasFavorite ? l10n.favoriteRemoved : l10n.favoriteAdded,
        kind: DesktopToastKind.success,
        icon: wasFavorite ? DesktopIcons.heart : DesktopIcons.heartFilled,
      );
    } on Object catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showDesktopToast(
        context,
        failureToast(l10n, l10n.musicFavoriteToggleFailed, error),
        kind: DesktopToastKind.error,
        icon: DesktopIcons.info,
      );
    }
  }

  @override
  void dispose() {
    _fullscreenIdleTimer?.cancel();
    if (kIsWeb) {
      fs.removeFullscreenChangeListener(_handleWebFullscreenChange);
    }
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final outerTheme = Theme.of(context);
    final accent = ref.watch(
      desktopAppearanceProvider.select((appearance) => appearance.accent),
    );
    final solidSurface = LowPerfScope.isSolidSurface(context);
    final nativeFullscreen = ref.watch(
      windowChromeControllerProvider.select((state) => state.isFullscreen),
    );
    final isFullscreen = kIsWeb ? _webFullscreen : nativeFullscreen;
    _syncFullscreenIdle(isFullscreen);
    final canManageOwnActivity = ref.watch(
      userCapabilitiesProvider.select((caps) => caps.canManageOwnActivity),
    );
    final darkSkin = DesktopSkin.resolve(isDark: true, accent: accent);

    // 细粒度 .select 订阅，并将时间轴监听下沉到局部 Consumer，消除 60Hz 全页重建。
    final item = ref.watch(
      musicCenterControllerProvider.select(
        (async) => async.asData?.value.currentItem,
      ),
    );
    final playing = ref.watch(
      musicCenterControllerProvider.select(
        (async) => async.asData?.value.isPlaying ?? false,
      ),
    );
    final playMode = ref.watch(
      musicCenterControllerProvider.select(
        (async) => async.asData?.value.playMode ?? MusicPlayMode.sequential,
      ),
    );
    final queue = ref.watch(
      musicCenterControllerProvider.select(
        (async) =>
            async.asData?.value.playbackItems ?? const <MusicPlayableItem>[],
      ),
    );
    final actions = ref.watch(musicPortalActionsProvider);
    final track = item?.track;
    final engine = track == null ? null : ref.watch(musicAudioPlaybackProvider);
    final initialVolume = engine?.state.volume ?? _lastAudibleVolume;
    if (initialVolume > 0) {
      _lastAudibleVolume = initialVolume;
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final npStyle = ref.watch(desktopNpStyleProvider);
    final hueColor = desktopTrackHue(track?.hue, darkSkin.accent);

    final shouldSpin = playing && track != null && !reduceMotion;
    if (shouldSpin != _spin.isAnimating) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        shouldSpin ? _spin.repeat() : _spin.stop();
      });
    }

    final cover = track?.coverUrl;
    final duration = Duration(seconds: track?.durationSeconds ?? 0);
    final queueIndex =
        queue.isEmpty
            ? 0
            : queue.indexWhere(
                  (entry) => entry.playableKey == item?.playableKey,
                ) +
                1;

    void setEngineVolume(double next) {
      if (engine == null) return;
      final clamped = next.clamp(0.0, 100.0).toDouble();
      if (clamped > 0) {
        _lastAudibleVolume = clamped;
      }
      engine.setVolume(clamped);
    }

    void toggleMute() {
      if (engine == null) return;
      final current = engine.state.volume;
      if (current > 0) {
        _lastAudibleVolume = current;
        engine.setVolume(0);
      } else {
        final restore = _lastAudibleVolume > 0 ? _lastAudibleVolume : 100.0;
        engine.setVolume(restore);
      }
    }

    void seekBy(Duration delta) {
      if (track == null || duration <= Duration.zero) return;
      final timeline = ref.read(musicPortalPlaybackTimelineProvider);
      final baseMs =
          _dragging && _dragValue != null
              ? _dragValue!.round()
              : timeline.position.inMilliseconds;
      final targetMs = (baseMs + delta.inMilliseconds).clamp(
        0,
        duration.inMilliseconds,
      );
      unawaited(timeline.seek(Duration(milliseconds: targetMs)));
    }

    // 字面量里混 DesktopSkin 时 kernel 会把元素推成
    // ThemeExtension<ThemeExtension<dynamic>>（analyze 不报），显式构造列表。
    final mergedExtensions = outerTheme.extensions.values
      .where((ext) => ext is! DesktopSkin)
      .toList(growable: true)..add(darkSkin);
    _keyHandler = (event) {
      final isDown = event is KeyDownEvent;
      final isRepeat = event is KeyRepeatEvent;
      if (!isDown && !isRepeat) return false;
      final key = event.logicalKey;
      if (isDown && key == LogicalKeyboardKey.escape) {
        if (_styleOpen) {
          setState(() => _styleOpen = false);
          _armFullscreenIdleTimer();
        } else if (isFullscreen) {
          // 逐层退出：全屏态先退出全屏回到播放详情页，再次按 Esc 才收起详情页回曲库。
          _toggleFullscreen();
        } else {
          _close();
        }
        return true;
      }
      if (isDown && key == LogicalKeyboardKey.space && track != null) {
        unawaited(actions.togglePlayback());
        return true;
      }
      if (key == LogicalKeyboardKey.arrowLeft && track != null) {
        seekBy(-_seekStep);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowRight && track != null) {
        seekBy(_seekStep);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowUp && engine != null) {
        setEngineVolume(engine.state.volume + _volumeStep);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowDown && engine != null) {
        setEngineVolume(engine.state.volume - _volumeStep);
        return true;
      }
      if (isDown && key == LogicalKeyboardKey.keyM && engine != null) {
        toggleMute();
        return true;
      }
      return false;
    };

    final topBarVisible =
        !isFullscreen ||
        _fullscreenChromeVisible ||
        _topBarHovered ||
        _styleOpen;

    return Theme(
      data: outerTheme.copyWith(
        brightness: Brightness.dark,
        tooltipTheme: DesktopTheme.tooltipTheme(
          darkSkin,
          solidSurface: solidSurface,
        ),
        extensions: mergedExtensions,
      ),
      child: DesktopSurfaceContext(
        // 正在播放舞台恒为深色背景，隔离亮壁纸反转，避免分段控件出现亮底深字。
        onCardSurface: true,
        child: Focus(
          autofocus: true,
          child: MouseRegion(
            onHover: isFullscreen ? (_) => _revealFullscreenChrome() : null,
            child: ColoredBox(
              color: const Color(0xFF07090B),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _NpBackdrop(
                    style: npStyle,
                    cover: cover,
                    playing: playing && track != null,
                    hueColor: hueColor,
                    seed: track?.id ?? '',
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _NowPlayingTopBar(
                        eyebrow: l10n.musicNowPlayingEyebrow,
                        accent: darkSkin.accent,
                        styleOpen: _styleOpen,
                        showStyleToggle: track != null,
                        isFullscreen: isFullscreen,
                        visible: topBarVisible,
                        closeTooltip: l10n.photosClose,
                        appearanceTooltip: l10n.desktopNpAppearance,
                        fullscreenTooltip:
                            isFullscreen
                                ? l10n.fullscreenExitShortcut
                                : l10n.fullscreenEnterShortcut,
                        onClose: _close,
                        onToggleStyle: () {
                          setState(() => _styleOpen = !_styleOpen);
                          if (!_styleOpen) {
                            _armFullscreenIdleTimer();
                          }
                        },
                        onToggleFullscreen: _toggleFullscreen,
                        onHoverChanged: _setTopBarHovered,
                      ),
                      if (track == null)
                        Expanded(
                          child: _NowPlayingEmptyState(
                            title: l10n.desktopNothingPlaying,
                            browseLabel: l10n.desktopMusicBrowseMusic,
                            onBrowse: _browseMusic,
                          ),
                        )
                      else
                        Expanded(
                          child: Padding(
                            // 对齐原型 desktop.css:376：宽屏左右边距 clamp(30, 5vw, 90)。
                            padding: EdgeInsets.fromLTRB(
                              (MediaQuery.sizeOf(context).width * 0.05).clamp(
                                30.0,
                                90.0,
                              ),
                              8,
                              (MediaQuery.sizeOf(context).width * 0.05).clamp(
                                30.0,
                                90.0,
                              ),
                              22,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (MediaQuery.sizeOf(context).width >
                                          1000) ...[
                                        Expanded(
                                          flex: 105,
                                          child: _Deck(
                                            spin: _spin,
                                            cover: cover,
                                            playing: playing,
                                            hueColor: hueColor,
                                            index: queueIndex,
                                            total: queue.length,
                                          ),
                                        ),
                                        SizedBox(
                                          width: (MediaQuery.sizeOf(
                                                    context,
                                                  ).width *
                                                  0.04)
                                              .clamp(24.0, 72.0),
                                        ),
                                      ],
                                      Expanded(
                                        flex: 100,
                                        child: Consumer(
                                          builder: (context, panelRef, _) {
                                            final timeline = panelRef.watch(
                                              musicPortalPlaybackTimelineProvider,
                                            );
                                            final viewportWidth =
                                                MediaQuery.sizeOf(
                                                  context,
                                                ).width;
                                            final hasTranslation = track
                                                .lyricLines
                                                .any(
                                                  (line) => line.hasTranslation,
                                                );
                                            return _SidePanel(
                                              track: track,
                                              title: track.title,
                                              artist: track.artistName,
                                              album: track.albumTitle,
                                              compactArtUrl:
                                                  viewportWidth <= 1000
                                                      ? (cover ?? '')
                                                      : null,
                                              compactArtSize:
                                                  viewportWidth >= 760
                                                      ? 84.0
                                                      : 58.0,
                                              duration: duration,
                                              format: track.format,
                                              bitrate: track.bitrate,
                                              sampleRate: track.sampleRate,
                                              fileSize: track.fileSize,
                                              favorite: track.favorite,
                                              hasTranslation: hasTranslation,
                                              position: timeline.position,
                                              positionStream:
                                                  timeline.positionStream,
                                              playbackSpeed:
                                                  engine?.state.speed ?? 1.0,
                                              playing: playing,
                                              hueColor: hueColor,
                                              tab: _tab,
                                              onTab:
                                                  (value) => setState(
                                                    () => _tab = value,
                                                  ),
                                              showTranslation: _showTranslation,
                                              onToggleFavorite: () {
                                                _toggleFavorite(
                                                  item: item,
                                                  track: track,
                                                  canManageOwnActivity:
                                                      canManageOwnActivity,
                                                );
                                              },
                                              onToggleTranslation:
                                                  () => unawaited(
                                                    _toggleTranslation(),
                                                  ),
                                              onSeek:
                                                  (value) => unawaited(
                                                    timeline.seek(value),
                                                  ),
                                              queue: queue,
                                              currentKey: item?.playableKey,
                                              onPickQueue:
                                                  (index) => unawaited(
                                                    actions.playQueueAt(index),
                                                  ),
                                              onBrowseMusic: _browseMusic,
                                              onEdit:
                                                  () => unawaited(
                                                    _editMetadata(track),
                                                  ),
                                              onMatchOnline:
                                                  item?.ref is LocalMusicRef
                                                      ? () => unawaited(
                                                        _matchOnline(track),
                                                      )
                                                      : null,
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Consumer(
                                  builder: (context, transportRef, _) {
                                    final timeline = transportRef.watch(
                                      musicPortalPlaybackTimelineProvider,
                                    );
                                    return _Transport(
                                      trackId: track.id,
                                      playing: playing,
                                      hueColor: hueColor,
                                      playMode: playMode,
                                      position: timeline.position,
                                      positionStream: timeline.positionStream,
                                      duration: duration,
                                      dragging: _dragging,
                                      dragValue: _dragValue,
                                      volumeStream:
                                          engine?.stream.volume ??
                                          const Stream<double>.empty(),
                                      initialVolume: initialVolume,
                                      onSeek:
                                          (value) =>
                                              unawaited(timeline.seek(value)),
                                      onDragStart:
                                          () =>
                                              setState(() => _dragging = true),
                                      onDragUpdate:
                                          (value) => setState(
                                            () => _dragValue = value,
                                          ),
                                      onDragEnd: () {
                                        setState(() {
                                          _dragging = false;
                                          _dragValue = null;
                                        });
                                      },
                                      onCyclePlayMode:
                                          () =>
                                              ref
                                                  .read(
                                                    musicCenterControllerProvider
                                                        .notifier,
                                                  )
                                                  .cyclePlayMode(),
                                      onPrevious:
                                          () => unawaited(
                                            actions.previousTrack(),
                                          ),
                                      onToggle:
                                          () => unawaited(
                                            actions.togglePlayback(),
                                          ),
                                      onNext:
                                          () => unawaited(actions.nextTrack()),
                                      onToggleMute: toggleMute,
                                      onVolumeChanged: setEngineVolume,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_styleOpen && track != null) ...[
                    // 点击抽屉外透明区域即收起。
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () => setState(() => _styleOpen = false),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    // 全高右侧抽屉（top/right/bottom: 0，400ms 右侧滑入）。
                    Positioned(
                      top: 0,
                      right: 0,
                      bottom: 0,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: 1),
                        duration: MotionToken.reduced(
                          context,
                          const Duration(milliseconds: 400),
                        ),
                        curve: DesktopMotion.ease,
                        builder: (context, t, child) {
                          return Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            alwaysIncludeSemantics: true,
                            child: Transform.translate(
                              offset: Offset(24 * (1 - t), 0),
                              child: child,
                            ),
                          );
                        },
                        child: DesktopNpStylePanel(
                          hueColor: hueColor,
                          onClose: () {
                            setState(() => _styleOpen = false);
                            _armFullscreenIdleTimer();
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _close() {
    if (!mounted) return;
    exitDetailRoute(context, fallbackRoute: DesktopRoutes.music);
  }

  void _browseMusic() {
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(DesktopRoutes.music);
      return;
    }
    exitDetailRoute(context, fallbackRoute: DesktopRoutes.music);
  }

  Future<void> _editMetadata(MusicTrack currentTrack) async {
    final track = _resolveLocalTrack(currentTrack);
    await showDesktopMusicMetadataDrawer(context: context, track: track);
  }

  Future<void> _matchOnline(MusicTrack currentTrack) async {
    final track = _resolveLocalTrack(currentTrack);
    await showMusicMetadataMatchModal(context: context, track: track);
  }

  MusicTrack _resolveLocalTrack(MusicTrack currentTrack) {
    final state = ref.read(musicCenterControllerProvider).asData?.value;
    final trackId = currentTrack.id;
    return state?.tracks.where((item) => item.id == trackId).firstOrNull ??
        state?.playbackItems
            .where((item) => item.track.id == trackId)
            .map((item) => item.track)
            .firstOrNull ??
        state?.selectedPlaylistTracks
            .where((item) => item.id == trackId)
            .firstOrNull ??
        state?.selectedAlbumTracks
            .where((item) => item.id == trackId)
            .firstOrNull ??
        state?.selectedArtistTracks
            .where((item) => item.id == trackId)
            .firstOrNull ??
        (state?.currentItem?.track.id == trackId
            ? state?.currentItem?.track
            : null) ??
        currentTrack;
  }
}

/// 顶栏全宽贴顶 56px 布局：
/// - 非全屏：左收起 `⌄` · 中「正在播放」· 右 `[外观] [全屏] | 窗口三键`；
/// - 全屏沉浸：隐藏左收起 `⌄` 与窗口三键，顶栏静置自动淡出，移鼠后仅保留
///   `[外观] [退出全屏]`，保持单一逐层退出心智。
class _NowPlayingTopBar extends StatelessWidget {
  const _NowPlayingTopBar({
    required this.eyebrow,
    required this.accent,
    required this.styleOpen,
    required this.showStyleToggle,
    required this.isFullscreen,
    required this.visible,
    required this.closeTooltip,
    required this.appearanceTooltip,
    required this.fullscreenTooltip,
    required this.onClose,
    required this.onToggleStyle,
    required this.onToggleFullscreen,
    required this.onHoverChanged,
  });

  final String eyebrow;
  final Color accent;
  final bool styleOpen;
  final bool showStyleToggle;
  final bool isFullscreen;
  final bool visible;
  final String closeTooltip;
  final String appearanceTooltip;
  final String fullscreenTooltip;
  final VoidCallback onClose;
  final VoidCallback onToggleStyle;
  final VoidCallback onToggleFullscreen;
  final ValueChanged<bool> onHoverChanged;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => onHoverChanged(true),
      onExit: (_) => onHoverChanged(false),
      child: SizedBox(
        height: 56,
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedSlide(
            offset: visible ? Offset.zero : const Offset(0, -0.65),
            duration: DesktopMotion.of(context, DesktopMotion.fast),
            curve: DesktopMotion.ease,
            child: AnimatedOpacity(
              opacity: visible ? 1.0 : 0.0,
              duration: DesktopMotion.of(context, DesktopMotion.fast),
              curve: DesktopMotion.ease,
              // 全屏淡出时保留语义子树，避免 Windows 辅助功能桥反复重建 AXTree。
              alwaysIncludeSemantics: true,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DesktopWindowDragRegion(child: SizedBox.expand()),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(width: 24),
                      if (!isFullscreen)
                        DesktopIconButton(
                          key: const ValueKey('desktop-np-close'),
                          icon: DesktopIcons.chevDown,
                          size: 38,
                          iconSize: 20,
                          color: Colors.white.withValues(alpha: 0.88),
                          tooltip: closeTooltip,
                          onPressed: onClose,
                        )
                      else
                        const SizedBox(width: 38),
                      const SizedBox(width: 12),
                      Expanded(
                        child: IgnorePointer(
                          child: Center(
                            child: Text(
                              eyebrow,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: DesktopType.eyebrow(
                                Colors.white.withValues(alpha: 0.62),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (showStyleToggle) ...[
                        DesktopIconButton(
                          key: const ValueKey('desktop-np-appearance'),
                          icon: DesktopIcons.palette,
                          size: 34,
                          iconSize: 18,
                          active: styleOpen,
                          color:
                              styleOpen
                                  ? accent
                                  : Colors.white.withValues(alpha: 0.88),
                          tooltip: appearanceTooltip,
                          onPressed: onToggleStyle,
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (isFullscreen)
                        _FullscreenExitChip(
                          key: const ValueKey('desktop-np-fullscreen'),
                          accent: accent,
                          tooltip: fullscreenTooltip,
                          onTap: onToggleFullscreen,
                        )
                      else
                        DesktopIconButton(
                          key: const ValueKey('desktop-np-fullscreen'),
                          icon: DesktopIcons.fullscreen,
                          size: 34,
                          iconSize: 19,
                          color: Colors.white.withValues(alpha: 0.88),
                          tooltip: fullscreenTooltip,
                          onPressed: onToggleFullscreen,
                        ),
                      if (!isFullscreen) ...[
                        const SizedBox(width: 10),
                        Container(
                          width: 1,
                          height: 16,
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                        const SizedBox(width: 10),
                        const DesktopImmersiveWindowControls(),
                      ] else
                        const SizedBox(width: 20),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 全屏沉浸态右上角退出全屏胶囊：强调色描边确保大屏沉浸中一眼可寻。
class _FullscreenExitChip extends StatelessWidget {
  const _FullscreenExitChip({
    required this.accent,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  final Color accent;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: DesktopHover(
          cursor: SystemMouseCursors.click,
          builder:
              (context, hovered) => GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: DesktopMotion.of(context, DesktopMotion.fast),
                  curve: DesktopMotion.ease,
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(
                      alpha: hovered ? 0.20 : 0.12,
                    ),
                    borderRadius: BorderRadius.circular(
                      DesktopMetrics.radiusSmall,
                    ),
                    border: Border.all(
                      color: accent.withValues(alpha: hovered ? 0.80 : 0.58),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        DesktopIcons.fullscreenExit,
                        size: 18,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}

/// 无曲目空态：独立渲染，不覆盖唱机与底栏。
class _NowPlayingEmptyState extends StatelessWidget {
  const _NowPlayingEmptyState({
    required this.title,
    required this.browseLabel,
    required this.onBrowse,
  });

  final String title;
  final String browseLabel;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              DesktopIcons.music,
              size: 42,
              color: Colors.white.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: DesktopType.displaySm(
                Colors.white.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 18),
            DesktopButton(
              key: const ValueKey('desktop-np-empty-browse'),
              label: browseLabel,
              icon: DesktopIcons.music,
              variant: DesktopButtonVariant.glass,
              foregroundOverride: Colors.white,
              onPressed: onBrowse,
            ),
          ],
        ),
      ),
    );
  }
}

/// Now Playing 背景平滑阻尼动画状态（复刻样例 `Wallpaper.tsx`）：
/// - `phase`：播放 `1.0×` ↔ 暂停 `0.15×` 指数平滑阻尼（`dt * 2.0`）；
/// - `wallClock`：恒速时钟，供 `cover` 30s 推镜与 `np-orb` 恒速流动；
/// - `level`：节拍包络 `0.5 + 0.5*sin(7.3t)*sin(2.9t+1)`（`dt * 6.0` 阻尼）；
/// - `energy`：频谱展开系数 `0.10 ↔ 1.0`（`dt * 4.0` 阻尼）；
/// - `hueDeg`：切歌色相最短弧丝滑插值（`dt * 1.5`）。
class _NpAnimState extends ChangeNotifier {
  _NpAnimState({required Color initialHue, required bool playing})
    : _speed = playing ? 1.0 : 0.15,
      energy = playing ? 1.0 : 0.10 {
    final hsl = HSLColor.fromColor(initialHue);
    hueDeg = hsl.hue;
    sat = hsl.saturation.clamp(0.45, 0.80);
    lit = hsl.lightness.clamp(0.38, 0.58);
  }

  double phase = 0.0;
  double wallClock = 0.0;
  double level = 0.0;
  double energy;
  double hueDeg = 200.0;
  double sat = 0.60;
  double lit = 0.48;
  double _speed;

  Color get hueColor => HSLColor.fromAHSL(1.0, hueDeg, sat, lit).toColor();

  void step({
    required double dt,
    required bool playing,
    required Color targetColor,
  }) {
    final clampedDt = dt.clamp(0.0, 0.05);
    if (clampedDt <= 0) return;

    final hsl = HSLColor.fromColor(targetColor);
    final targetHue = hsl.hue;
    final targetSat = hsl.saturation.clamp(0.45, 0.80);
    final targetLit = hsl.lightness.clamp(0.38, 0.58);

    // 切歌色相最短弧平滑插值（dt * 1.5）。
    final hueAlpha = math.min(1.0, clampedDt * 1.5);
    final dh = ((targetHue - hueDeg + 540.0) % 360.0) - 180.0;
    hueDeg = (hueDeg + dh * hueAlpha + 360.0) % 360.0;
    sat += (targetSat - sat) * hueAlpha;
    lit += (targetLit - lit) * hueAlpha;

    // 播放 1.0× ↔ 暂停 0.15× 指数平滑阻尼（dt * 2.0）。
    final targetSpeed = playing ? 1.0 : 0.15;
    _speed += (targetSpeed - _speed) * math.min(1.0, clampedDt * 2.0);
    phase = (phase + clampedDt * _speed) % 3600.0;

    // 恒速时钟，驱动 cover 30s 推镜与 np-orb。
    wallClock = (wallClock + clampedDt) % 3600.0;

    // 节拍包络（dt * 6.0 阻尼）。
    final targetLevel =
        playing
            ? (0.5 + 0.5 * math.sin(phase * 7.3) * math.sin(phase * 2.9 + 1.0))
            : 0.0;
    level += (targetLevel - level) * math.min(1.0, clampedDt * 6.0);

    // 频谱展开系数 0.10 ↔ 1.0（dt * 4.0 阻尼）。
    final targetEnergy = playing ? 1.0 : 0.10;
    energy += (targetEnergy - energy) * math.min(1.0, clampedDt * 4.0);

    notifyListeners();
  }

  /// 减弱动效静态帧同步：直接对齐目标色相与状态，不推进时间。
  void syncStatic({required bool playing, required Color targetColor}) {
    final hsl = HSLColor.fromColor(targetColor);
    final nextHue = hsl.hue;
    final nextSat = hsl.saturation.clamp(0.45, 0.80);
    final nextLit = hsl.lightness.clamp(0.38, 0.58);
    final nextEnergy = playing ? 1.0 : 0.10;
    if (nextHue != hueDeg ||
        nextSat != sat ||
        nextLit != lit ||
        nextEnergy != energy) {
      hueDeg = nextHue;
      sat = nextSat;
      lit = nextLit;
      energy = nextEnergy;
      level = 0.0;
      notifyListeners();
    }
  }
}

/// Now Playing 背景（样例 `.np-bg` 的六档）：
/// 完整复刻 `Wallpaper.tsx` 平滑阻尼状态机与 6 种动态预设：
/// `aurora` / `spectrum`（新版 5 层频谱脉动，无 np-orb）/
/// `library`（隔离全局 dim/blur 并支持内置 live 极光）/
/// `cover`（blur 20 + 30s 轻缓推镜）/ `gradient` / `plain`（1s 切歌缓动径向微光）。
class _NpBackdrop extends ConsumerStatefulWidget {
  const _NpBackdrop({
    required this.style,
    required this.cover,
    required this.playing,
    required this.hueColor,
    this.seed = '',
  });

  final DesktopNpStyle style;
  final String? cover;
  final bool playing;
  final Color hueColor;
  final String seed;

  @override
  ConsumerState<_NpBackdrop> createState() => _NpBackdropState();
}

class _NpBackdropState extends ConsumerState<_NpBackdrop>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final _NpAnimState _anim;
  Duration? _lastElapsed;

  bool get _isLibraryLive =>
      widget.style.background == DesktopNpBackground.library &&
      (widget.style.wallId == 'b-aurora' || widget.style.wallId == 'live');

  bool get _needsTicker =>
      widget.style.background != DesktopNpBackground.gradient &&
      widget.style.background != DesktopNpBackground.spectrum &&
      (widget.style.background != DesktopNpBackground.library ||
          _isLibraryLive);

  @override
  void initState() {
    super.initState();
    _anim = _NpAnimState(initialHue: widget.hueColor, playing: widget.playing);
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(_NpBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _anim.syncStatic(playing: widget.playing, targetColor: widget.hueColor);
    }
  }

  void _onTick(Duration elapsed) {
    final previous = _lastElapsed;
    _lastElapsed = elapsed;
    if (previous == null) return;
    final dt = (elapsed - previous).inMicroseconds / 1000000.0;
    if (dt <= 0 || dt > 0.25) return;
    _anim.step(dt: dt, playing: widget.playing, targetColor: widget.hueColor);
  }

  void _syncTicker() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldRun = _needsTicker && !reduceMotion;
    if (shouldRun && !_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _anim.dispose();
    super.dispose();
  }

  Widget _buildLiveAurora() {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _NpLiveWallpaperPainter(anim: _anim),
        child: const SizedBox.expand(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final hue = widget.hueColor;
    // 对齐 polish.css:652 `.np.bg-spectrum .np-orb { display: none; }`。
    final showOrbs =
        style.background != DesktopNpBackground.gradient &&
        style.background != DesktopNpBackground.library &&
        style.background != DesktopNpBackground.spectrum;

    Widget base = switch (style.background) {
      DesktopNpBackground.cover =>
        widget.cover == null
            ? const ColoredBox(color: Color(0xFF07090B))
            : ClipRect(
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  // 恒速 wallClock 驱动 30s 轻缓推镜（scale: 1.04..1.08, ±1%）。
                  final theta = (_anim.wallClock / 30.0) * 2 * math.pi;
                  final wave = 0.5 + 0.5 * math.sin(theta);
                  final driftScale = 1.04 + 0.04 * wave;
                  final fx = math.sin(theta * 0.7) * 0.01;
                  final fy = math.cos(theta * 0.5) * 0.01;
                  return FractionalTranslation(
                    translation: Offset(fx, fy),
                    child: Transform.scale(scale: driftScale, child: child),
                  );
                },
                child: RepaintBoundary(
                  child: ImageFiltered(
                    imageFilter: desktopGlassFilter(
                      blur: 20 + style.blur,
                      saturation: 1.5,
                      brightness: 0.55,
                    ),
                    child: DesktopCover(
                      url: widget.cover,
                      kind: DesktopCoverKind.music,
                      fit: BoxFit.cover,
                      cacheWidth: 256,
                      fallback: const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
      DesktopNpBackground.aurora => _buildLiveAurora(),
      DesktopNpBackground.spectrum => NpSpectrumBackdrop(
        hueColor: hue,
        playing: widget.playing,
        seed: widget.seed,
      ),
      DesktopNpBackground.gradient => _angleGradient(context, style, hue),
      DesktopNpBackground.plain => AnimatedContainer(
        duration: MotionToken.reduced(context, DesktopMotion.colorFade),
        curve: DesktopMotion.ease,
        decoration: BoxDecoration(
          color: const Color(0xFF07090B),
          gradient: RadialGradient(
            center: const Alignment(-0.4, -0.6),
            radius: 1.15,
            colors: [
              Color.lerp(const Color(0xFF0B0E11), hue, 0.28)!,
              const Color(0xFF07090B),
            ],
            stops: const [0.0, 0.70],
          ),
        ),
      ),
      DesktopNpBackground.library => _wallpaper(context, ref, style.wallId),
    };

    // cover 模式已把 style.blur 合并进 AnimatedBuilder 静态 child + RepaintBoundary，
    // 避免 60fps 推镜动画每帧整屏重算高斯模糊。
    if (style.blur > 0 && style.background != DesktopNpBackground.cover) {
      base = RepaintBoundary(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: style.blur, sigmaY: style.blur),
          child: base,
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        base,
        // 遮罩层叠顺序：base → style.mask → np-orb → np-veil。
        if (style.mask > 0)
          IgnorePointer(
            child: ColoredBox(
              color: const Color(
                0xFF040608,
              ).withValues(alpha: (style.mask / 100.0).clamp(0.0, 1.0)),
            ),
          ),
        if (showOrbs)
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _NpOrbsPainter(anim: _anim),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        // `np-veil`：Alignment(0, -0.2) 径向暗角 + 底部 55% → 100% 线性暗幕。
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.2),
                radius: 0.95,
                colors: [
                  Colors.transparent,
                  const Color(0xFF040608).withValues(alpha: 0.70),
                ],
                stops: const [0.0, 1.0],
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  const Color(0x8C040608),
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _angleGradient(BuildContext context, DesktopNpStyle style, Color hue) {
    // CSS linear-gradient(angle deg): 0deg 向上、90deg 向右、180deg 向下。
    final rad = style.gradAngle * math.pi / 180.0;
    final dx = math.sin(rad);
    final dy = -math.cos(rad);
    return AnimatedContainer(
      duration: MotionToken.reduced(context, DesktopMotion.colorFade),
      curve: DesktopMotion.ease,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-dx, -dy),
          end: Alignment(dx, dy),
          colors: <Color>[
            style.effectiveGradStart(hue),
            style.effectiveGradEnd(hue),
          ],
        ),
      ),
    );
  }

  Widget _wallpaper(BuildContext context, WidgetRef ref, String wallId) {
    // 内置 live 极光壁纸直接接入播放状态与曲目色相。
    if (wallId == 'b-aurora' || wallId == 'live') {
      return _buildLiveAurora();
    }
    final state = ref.watch(appBackdropControllerProvider).asData?.value;
    if (state == null) {
      return const ColoredBox(color: Color(0xFF07090B));
    }
    // 严格按播放页自身的 `style.wallId` 查找，绝不改动全局壁纸选择。
    final asset =
        state.backdrops.where((item) => item.id == wallId).firstOrNull ??
        state.selectedBackdrop ??
        state.backdrops.firstOrNull;
    if (asset == null) {
      return const ColoredBox(color: Color(0xFF07090B));
    }
    final motionAllowed =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    // 隔离全局壁纸 dim/blur 泄漏：播放页由自身 style.mask / style.blur 接管。
    final isolatedSettings = state.settings.copyWith(
      dimAmount: 0.0,
      blurAmount: 0.0,
    );
    return AppBackdropSurface(
      asset: asset,
      settings: isolatedSettings,
      policy: AppBackdropPolicy(
        scene: AppBackdropScene.work,
        visible: true,
        playbackMode: AppBackdropPlaybackMode.continuous,
        readabilityMode: AppBackdropReadabilityMode.content,
        motionAllowed: motionAllowed,
      ),
      environmentBlurSigma: 0,
      active: motionAllowed,
    );
  }
}

/// 动态极光壁纸绘制器（复刻样例 `Wallpaper.tsx` `Aurora`）：
/// 5 球同色系 `(hueDeg + (i - 2) * 22°)` 大半径全屏流动轨道 + 柔焦效果，受 `level` 驱动呼吸。
class _NpLiveWallpaperPainter extends CustomPainter {
  _NpLiveWallpaperPainter({required this.anim}) : super(repaint: anim);

  final _NpAnimState anim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF06080A));

    final t = anim.phase;
    final level = anim.level;
    final h0 = anim.hueDeg;
    final sat = anim.sat;
    final lit = anim.lit;

    // 5 球同色系大半径全屏流动极光 + 柔焦效果（受 level 驱动呼吸）。
    const auroraOpacity = 0.55;
    for (var i = 0; i < 5; i++) {
      final k = i * 1.7 + 0.6;
      final cx = size.width * (0.5 + 0.42 * math.sin(t * (0.5 + i * 0.13) + k));
      final cy =
          size.height * (0.5 + 0.38 * math.cos(t * (0.4 + i * 0.11) + k * 1.3));
      final r =
          size.height * (0.75 + 0.25 * math.sin(t * 0.7 + i) + level * 0.12);
      final orbHue = (h0 + (i - 2) * 22.0 + 360.0) % 360.0;
      final orbColor = HSLColor.fromAHSL(1.0, orbHue, sat, lit).toColor();
      final center = Offset(cx, cy);
      final orbRect = Rect.fromCircle(center: center, radius: r);
      // RadialGradient 本身平滑衰减至透明，用多段柔焦 stops 替代每帧 5× 全屏
      // MaskFilter.blur(28)，保持极光柔光观感同时显著降低 2K/4K 屏 GPU 填充压力。
      final paint =
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = RadialGradient(
              colors: [
                orbColor.withValues(alpha: auroraOpacity * 0.92),
                orbColor.withValues(alpha: auroraOpacity * 0.50),
                orbColor.withValues(alpha: auroraOpacity * 0.14),
                Colors.transparent,
              ],
              stops: const [0.0, 0.36, 0.70, 1.0],
            ).createShader(orbRect);
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(_NpLiveWallpaperPainter oldDelegate) =>
      oldDelegate.anim != anim;
}

/// 2 枚 `BlendMode.screen` 恒速慢漂移柔光球 `np-orb`（用于非 `gradient`/`library`/`spectrum` 模式）：
/// `o1` 位于左上画外 `(-0.08w, -0.10h)`、`o2` 位于右下画外 `(1.06w, 1.08h)`，
/// 双球均取平滑 `hueDeg` 并在 `wallClock` 上恒速流动。
class _NpOrbsPainter extends CustomPainter {
  _NpOrbsPainter({required this.anim}) : super(repaint: anim);

  final _NpAnimState anim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final t = anim.wallClock;
    final vmax = math.max(size.width, size.height);
    final hueColor = anim.hueColor;

    // o1：左上画外 (-0.08w, -0.10h)，26s 周期轻缓漂移。
    final t1 = (t / 26.0) * 2 * math.pi;
    final c1 = Offset(
      size.width * -0.08 + math.sin(t1) * size.width * 0.05,
      size.height * -0.10 + math.cos(t1 * 0.85) * size.height * 0.05,
    );
    final r1 = vmax * 0.44;
    canvas.drawCircle(
      c1,
      r1,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          colors: [
            hueColor.withValues(alpha: 0.42),
            hueColor.withValues(alpha: 0.14),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c1, radius: r1)),
    );

    // o2：右下画外 (1.06w, 1.08h)，32s 周期反向漂移。
    final t2 = ((t + 9.0) / 32.0) * 2 * math.pi;
    final c2 = Offset(
      size.width * 1.06 + math.cos(t2) * size.width * 0.05,
      size.height * 1.08 + math.sin(t2 * 0.9) * size.height * 0.05,
    );
    final r2 = vmax * 0.44;
    canvas.drawCircle(
      c2,
      r2,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          colors: [
            hueColor.withValues(alpha: 0.28),
            hueColor.withValues(alpha: 0.09),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c2, radius: r2)),
    );
  }

  @override
  bool shouldRepaint(_NpOrbsPainter oldDelegate) => oldDelegate.anim != anim;
}
