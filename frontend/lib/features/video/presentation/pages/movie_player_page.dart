import 'package:omninest/core/theme/motion_token.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/low_perf_scope.dart';
import 'package:omninest/core/widgets/mobile_sheet_semantics.dart';
import 'package:omninest/core/widgets/mobile_shell_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/platform/android/pip_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:omninest/core/utils/fullscreen_helper.dart' as fs;
import 'package:omninest/core/media/active_media_players.dart';
import 'package:omninest/core/media/media_kit_player_factory.dart';
import 'package:omninest/core/media/playback_session_heartbeat_service.dart';
import 'package:omninest/core/utils/platform_helper.dart';
import 'package:omninest/core/window/window_chrome_controller.dart';
import 'package:omninest/core/widgets/app_error_view.dart';
import 'package:omninest/core/widgets/app_loading.dart';
import 'package:omninest/features/music/music_portal.dart';
import 'package:omninest/features/video/application/movie_controller.dart';
import 'package:omninest/features/video/application/movie_detail_backend_actions.dart';
import 'package:omninest/features/video/application/movie_playback_service.dart';
import 'package:omninest/features/video/application/movie_progress_sync_service.dart';
import 'package:omninest/features/video/application/video_local_preferences_controller.dart';
import 'package:omninest/features/video/domain/movie_models.dart'
    hide SubtitleTrack;
import 'package:omninest/features/video/presentation/widgets/movie_feedback.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_behavior.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_center_controls.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_controls.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_bottom_bar.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_mobile_settings_sheet.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_sheets.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_status_overlay.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_autoplay_notice.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_stream_notice.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_subtitle_overlay.dart';
import 'package:omninest/features/video/presentation/widgets/movie_player_top_bar.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_file_decoder.dart';
import 'package:omninest/features/video/presentation/widgets/subtitle_parser.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/feedback/omni_feedback.dart';
import 'package:omninest/core/utils/text_file_decoder.dart';
import 'package:omninest/platform/file_pick.dart';

part 'movie_player_page_interactions.dart';
part 'movie_player_page_autoplay.dart';
part 'movie_player_page_progress.dart';
part 'movie_player_page_tracks.dart';
part 'movie_player_page_subtitles.dart';
part 'movie_player_page_chrome.dart';
part 'movie_player_mobile_gestures.dart';

class MoviePlayerPage extends ConsumerStatefulWidget {
  const MoviePlayerPage({
    required this.videoItemId,
    this.fromStart = false,
    super.key,
  });

  final String videoItemId;
  final bool fromStart;

  @override
  ConsumerState<MoviePlayerPage> createState() => _MoviePlayerPageState();
}

class _MoviePlayerPageState extends ConsumerState<MoviePlayerPage>
    with WidgetsBindingObserver {
  late final Player _player;
  late final VideoController _controller;
  String? _loadedUrl;
  late final MoviePlaybackService _playbackService;
  late final MovieProgressSyncService _progressSyncService;
  late final WindowChromeController _windowChromeController;
  WindowChromeLease? _windowChromeLease;
  PlaybackSessionLease? _playbackSessionLease;
  int? _pendingRetryResumeSeconds;
  bool _autoRefreshTriedForCurrentUrl = false;
  bool _promotingFallback = false;
  int _currentDurationSeconds = 0;
  int _openGeneration = 0;
  int _seekGeneration = 0;
  int _subtitleGeneration = 0;

  // 播放器状态
  bool _showControls = true;
  Timer? _hideTimer;
  Timer? _feedbackTimer;
  final MoviePlayerCommandGate _playPauseGate = MoviePlayerCommandGate();
  bool _playPausePending = false;

  /// 使用引用计数替代布尔标记，避免设置弹窗切到子面板（字幕/音轨/信息）时
  /// 旧弹窗退场回调清零状态导致控件在子面板开启期间自动隐藏。
  int _openPanelCount = 0;
  bool get _controlPanelOpen => _openPanelCount > 0;
  final ValueNotifier<_PlayerFeedback?> _feedbackNotifier =
      ValueNotifier<_PlayerFeedback?>(null);
  _FlashCue? _flash;
  Timer? _flashTimer;
  double _playbackSpeed = 1.0;
  double _subtitleScale = 1.0;
  int? _activeSubtitleId;
  List<AudioTrack> _availableAudioTracks = const [];
  List<SubtitleTrack> _availableEmbeddedSubtitles = const [];
  String? _activeAudioTrackId;
  SubtitleTrack? _importedSubtitle;
  // Web 端自定义字幕覆盖（media_kit 的 SubtitleTrack 在 MSE 模式下不生效）
  List<SubtitleCue> _subtitleCues = [];
  // 仅在活动字幕变化时触发 overlay 重建，避免每帧刷新导致视频卡顿
  final ValueNotifier<int> _activeCueIndex = ValueNotifier<int>(-1);
  StreamSubscription<Duration>? _subtitlePositionSub;
  double? _aspectRatio; // null = 原始比例
  bool _isFill = false;
  // 音频模式：'cached' = 使用缓存 AAC，'original' = 使用原始音频（实时转码）
  String _audioMode = 'cached';
  bool _initialAudioModeResolved = false;

  // 拖动状态 — 解决进度条跳回起点
  bool _isSeeking = false;
  bool _progressSyncWarned = false;

  /// 正常退出已同步过最终进度；dispose 不再重复发同一次请求。
  bool _finalProgressSynced = false;
  bool _exiting = false;
  // seek 后保留起始位置，防止 _openIfNeeded 重新从头打开
  int _seekStart = 0;

  // 音量状态
  double _volume = 100;
  bool _isMuted = false;
  double _volumeBeforeMute = 100;
  final ValueNotifier<double> _volumeListenable = ValueNotifier<double>(100);
  final ValueNotifier<double> _seekListenable = ValueNotifier<double>(0);
  // 移动端软件暗膜亮度（0~0.8，退出自动归零）与防误触锁屏/触屏手势态
  final ValueNotifier<double> _brightnessDim = ValueNotifier<double>(0.0);
  bool _screenLocked = false;
  bool _longPressSpeedActive = false;
  double _speedBeforeLongPress = 1.0;
  _MobileGestureMode _gestureMode = _MobileGestureMode.none;
  double _gestureStartValue = 0.0;
  double _gestureStartX = 0.0;
  double _gestureStartY = 0.0;
  Duration? _gestureSeekTarget;

  // 缓冲、播放态与流错误状态
  bool _isBuffering = false;
  bool _isPlaying = false;
  String? _playbackError;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<String>? _errorSub;
  // 缓冲前是否正在播放（用于缓冲结束后自动恢复）
  bool _wasPlayingBeforeBuffering = false;
  // 缓冲进度只影响进度条，使用 ValueNotifier 局部刷新避免每次轮询重建整页。
  final ValueNotifier<double> _bufferProgress = ValueNotifier<double>(0);
  Timer? _bufferPollTimer;
  // 位置轮询 — fMP4 流的 timeupdate 事件频率不足，定时器保证进度条平滑更新
  // 使用 ValueNotifier 避免 setState 重建整棵 widget 树（含 Video 组件）
  final ValueNotifier<Duration> _polledPosition = ValueNotifier<Duration>(
    Duration.zero,
  );
  Timer? _positionPollTimer;

  // 片尾自动连播：本集播完且同季还有下一集时进入倒计时，倒计时结束换集。
  StreamSubscription<bool>? _completedSub;
  Timer? _autoplayTimer;
  MovieVideoItem? _autoplayNextEpisode;
  int _autoplaySecondsLeft = 0;
  bool _autoplayDismissed = false;
  StreamSubscription<Tracks>? _tracksSub;

  // Web 端转码模式提示（可关闭）
  bool _showStreamNotice = true;

  // 音频缓存提示：仅显示一次（跨刷新持久化）
  bool _audioNoticeChecked = false;

  // Android PiP：播放页活跃时退后台进画中画；PiP 态仅保留画面与进度。
  VoidCallback? _pipListenerDisposer;
  bool _isInPipMode = false;

  static const _hideDelay = Duration(milliseconds: 3200);
  static const _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  /// 手动方向锁：null=跟随系统；true=锁横屏；false=锁竖屏。
  /// 设备物理方向追上手动选择时自动释放（收敛模型），退出页面兜底释放。
  bool? _orientationLock;

  /// 旋转钮仅在原生移动端提供（Web 无方向 API，桌面由窗口管理）。
  late final bool _rotateSupported = !isWebPlatform && isMobilePlatform;

  void _updateState(VoidCallback callback) => setState(callback);

  @override
  void initState() {
    super.initState();
    if (!isWebPlatform && isMobilePlatform) {
      WidgetsBinding.instance.addObserver(this);
    }
    _player = createOmniNestMediaPlayer();
    registerActiveMediaPlayer(_player);
    _controller = VideoController(_player);
    _playbackService = ref.read(moviePlaybackServiceProvider);
    _progressSyncService = ref.read(movieProgressSyncServiceProvider);
    _windowChromeController = ref.read(windowChromeControllerProvider.notifier);
    // 显式设置音量，确保有声音
    unawaited(_player.setVolume(_volume));
    unawaited(_loadPersistedSubtitleScale());
    _startHideTimer();
    if (isMobilePlatform) {
      // 租约会同步修改 Provider 状态，延迟到首帧后获取。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _windowChromeLease = _windowChromeController.acquireImmersive(
          owner: 'video.player.${widget.videoItemId}',
        );
      });
    }

    unawaited(PipService.instance().setVideoPlaybackActive(active: true));
    _pipListenerDisposer = PipService.instance().addListener((inPipMode) {
      if (!mounted) return;
      setState(() {
        _isInPipMode = inPipMode;
        // PiP 态固定显示精简界面（画面 + 进度），隐藏交互控制层。
        _showControls = !inPipMode;
      });
    });
    // ref.listen 不会为进入页面时已经处于 AsyncData 的 Provider 补发事件；
    // 二次进入缓存命中时主动开流，避免停在黑屏加载态。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final cachedPlan = ref.read(
        moviePlaybackPlanProvider(widget.videoItemId),
      );
      if (cachedPlan is AsyncData<PlaybackPlan>) {
        _openIfNeeded(cachedPlan.value);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MoviePlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoItemId != widget.videoItemId) {
      _onLongPressSpeedEnd();
      _playbackSessionLease?.dispose();
      _playbackSessionLease = null;
      _pendingRetryResumeSeconds = null;
      _autoRefreshTriedForCurrentUrl = false;
    }
  }

  @override
  void dispose() {
    _openGeneration++;
    _seekGeneration++;
    _subtitleGeneration++;
    _progressSyncService.stop();
    _playbackSessionLease?.dispose();
    _playbackSessionLease = null;
    _hideTimer?.cancel();
    _feedbackTimer?.cancel();
    _flashTimer?.cancel();
    _tracksSub?.cancel();
    _bufferingSub?.cancel();
    _playingSub?.cancel();
    _errorSub?.cancel();
    _bufferPollTimer?.cancel();
    _positionPollTimer?.cancel();
    _subtitlePositionSub?.cancel();
    _completedSub?.cancel();
    _autoplayTimer?.cancel();
    _activeCueIndex.dispose();
    _feedbackNotifier.dispose();
    _bufferProgress.dispose();
    _polledPosition.dispose();
    _volumeListenable.dispose();
    _seekListenable.dispose();
    _brightnessDim.value = 0.0;
    _brightnessDim.dispose();
    if (!_finalProgressSynced) {
      unawaited(_syncCurrentProgress());
    }
    unawaited(PipService.instance().setVideoPlaybackActive(active: false));
    _pipListenerDisposer?.call();
    unawaited(stopAndDisposeMediaPlayer(_player));
    _windowChromeLease?.release();
    _releaseOrientationLockOnExit();
    if (!isWebPlatform && isMobilePlatform) {
      WidgetsBinding.instance.removeObserver(this);
    }
    super.dispose();
  }

  Future<void> _promoteFromWebFallback() async {
    if (_promotingFallback) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _promotingFallback = true);
    try {
      await ref
          .read(movieDetailBackendActionsProvider)
          .promoteExternalVideo(widget.videoItemId);
      if (!mounted) return;
      showOmniFeedback(
        context,
        l10n.videoPromoteQueued,
        severity: OmniFeedbackSeverity.success,
      );
    } on Object catch (error) {
      if (!mounted) return;
      showOmniFeedback(
        context,
        userFacingErrorText(error, l10n: l10n),
        severity: OmniFeedbackSeverity.error,
      );
    } finally {
      if (mounted) {
        setState(() => _promotingFallback = false);
      }
    }
  }

  /// 退出播放页兜底释放方向锁：不释放会把横屏锁泄漏到整个应用。
  void _releaseOrientationLockOnExit() {
    if (_orientationLock == null) {
      return;
    }
    _orientationLock = null;
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]);
  }

  /// 当前生效方向：手动锁优先，否则跟随视口宽高。
  ///
  /// 手动方向锁不通过 `didChangeMetrics` 自动清空（窗口物理尺寸反映的是强制布局方向而非重力传感器），
  /// 保持至用户再次点击旋转按钮或退出播放器释放。
  bool get _effectiveLandscape {
    final size = MediaQuery.sizeOf(context);
    return _orientationLock ?? size.width > size.height;
  }

  void _toggleOrientation() {
    final target = !_effectiveLandscape;
    setState(() => _orientationLock = target);
    SystemChrome.setPreferredOrientations(
      target
          ? const <DeviceOrientation>[
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]
          : const <DeviceOrientation>[
            DeviceOrientation.portraitUp,
            DeviceOrientation.portraitDown,
          ],
    );
  }

  AsyncValue<PlaybackPlan> _readPlaybackPlan() {
    return ref.read(moviePlaybackPlanProvider(widget.videoItemId));
  }

  void _invalidatePlaybackPlan() {
    ref.invalidate(moviePlaybackPlanProvider(widget.videoItemId));
  }

  Future<void> _syncAndRefreshHistory() async {
    await _syncCurrentProgress();
    _finalProgressSynced = true;
    if (!mounted) {
      return;
    }
    // 原地静默刷新：保留当前视图（避免返回继续观看时整页骨架闪动），
    // 并同步失效仪表盘与详情历史缓存，确保首页/详情页进度立即更新。
    ref.invalidate(movieDashboardProvider);
    ref.invalidate(movieItemHistoryProvider(widget.videoItemId));
    try {
      await ref
          .read(movieCenterControllerProvider.notifier)
          .refreshForRealtime();
    } on Exception catch (error) {
      devLog('[_syncAndRefreshHistory] 静默刷新失败: $error');
    }
  }

  Future<void> _exitPlayer() async {
    if (_exiting) return;
    _exiting = true;
    _brightnessDim.value = 0.0;
    await _syncAndRefreshHistory();
    if (!mounted) {
      return;
    }
    // 返回来源页（详情页 / 继续观看等）；深链直入播放器时兜底回影视中心。
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/video');
    }
  }

  @override
  Widget build(BuildContext context) {
    final chromeState = ref.watch(windowChromeControllerProvider);
    final isFullscreen =
        isDesktopPlatform ? chromeState.isFullscreen : fs.isFullscreen;
    final plan = ref.watch(moviePlaybackPlanProvider(widget.videoItemId));
    // 播放计划到达时驱动播放器打开；build 本身只负责布局，
    // 不在 widget 构建期注册帧末回调或改写播放器状态。
    ref.listen(moviePlaybackPlanProvider(widget.videoItemId), (_, next) {
      next.whenData(_openIfNeeded);
    });
    final item =
        ref.watch(movieDetailProvider(widget.videoItemId)).asData?.value;
    final navigation = _watchEpisodeNavigation(item);
    // 视频播放舞台恒为纯黑，浅色主题下若直接透传浅色 MobileEnvPalette 会让进度条与
    // 字幕高亮使用深森林绿（对比度 ~2.1:1）；此处固定为深色极性并保留用户强调色。
    final userAccent = ref.watch(
      desktopAppearanceProvider.select((value) => value.accent),
    );
    final darkEnv = MobileEnvPalette.resolveFor(
      brightness: Brightness.dark,
      accent: userAccent,
      solidSurface: LowPerfScope.isSolidSurface(context),
    );
    // 同步切换完整暗色 ThemeData（brightness/colorScheme/textTheme），避免浅色模式下
    // AppErrorView、自动连播按钮等原生 Material 控件在纯黑背景上渲染深色文字导致隐形。
    final playerTheme = OmniNestTheme.dark().withEnvPalette(darkEnv);
    return PopScope(
      // 拦截系统返回手势/按键：防误触锁屏态阻止退出并提示锁屏 OSD，其余走 _exitPlayer 同步观看进度与刷新仪表盘。
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !mounted) {
          return;
        }
        if (_screenLocked) {
          _showTopOsd(
            icon: Icons.lock_rounded,
            label: AppLocalizations.of(context).videoScreenLocked,
          );
          return;
        }
        unawaited(_exitPlayer());
      },
      child: Theme(
        data: playerTheme,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              Positioned.fill(
                child: plan.when(
                  data: (value) {
                    return _buildPlayer(
                      value,
                      isFullscreen: isFullscreen,
                      title:
                          item?.title ??
                          AppLocalizations.of(context).videoUnknown,
                      subtitle: _topBarSubtitle(item, plan: value),
                      previousEpisode: navigation.previous,
                      nextEpisode: navigation.next,
                      currentItem: item,
                    );
                  },
                  error: (error, stackTrace) {
                    devLog('[_build] 播放计划加载失败: $error');
                    return AppErrorView(
                      message: movieErrorMessage(
                        error,
                        AppLocalizations.of(context),
                      ),
                      onRetry: _invalidatePlaybackPlan,
                    );
                  },
                  loading: () => const AppLoading(),
                ),
              ),
              if (plan is AsyncLoading<PlaybackPlan> ||
                  plan is AsyncError<PlaybackPlan>)
                MoviePlayerFallbackBackButton(
                  tooltip: AppLocalizations.of(context).coreBack,
                  onPressed: () => unawaited(_exitPlayer()),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 移动平台、移动端壳层或非桌面平台窄视口（< 700dp）走触控播放器样式；
  /// Windows/macOS/Linux 桌面窗口无论缩窄到何种尺寸均保持桌面播控壳层（窄宽仅由底栏隐藏音量条）。
  bool _useMobilePlayerChrome(BuildContext context) {
    return isMobilePlatform ||
        MobileShellScope.isHosted(context) ||
        (!isDesktopPlatform && MediaQuery.sizeOf(context).width < 700);
  }

  Widget _buildPlayer(
    PlaybackPlan plan, {
    required bool isFullscreen,
    required String title,
    String? subtitle,
    MovieVideoItem? previousEpisode,
    MovieVideoItem? nextEpisode,
    MovieVideoItem? currentItem,
  }) {
    // 使用 Focus 替代 KeyboardListener：
    // KeyboardListener 会抢占焦点，鼠标移出播放器区域时焦点丢失导致视频暂停。
    // Focus + autofocus 确保键盘事件正常工作，同时不干扰视频播放焦点。
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        return _handleKey(
          event,
          plan,
          isFullscreen: isFullscreen,
          previousEpisode: previousEpisode,
          nextEpisode: nextEpisode,
        );
      },
      child: MouseRegion(
        cursor:
            (!_showControls &&
                    !isMobilePlatform &&
                    _isPlaying &&
                    !_controlPanelOpen &&
                    _playbackError == null)
                ? SystemMouseCursors.none
                : MouseCursor.defer,
        onHover: (_) => _onMouseActivity(),
        child: Stack(
          children: [
            // 视频 — 默认 BoxFit.contain 填满可用空间并保持原始比例
            // 铺满模式用 BoxFit.cover，用户手动选择比例时用 AspectRatio 包裹
            Positioned.fill(
              child: Builder(
                builder: (context) {
                  final subtitleConfig = SubtitleViewConfiguration(
                    style: TextStyle(
                      height: 1.4,
                      fontSize:
                          (isMobilePlatform ? 28.0 : 32.0) * _subtitleScale,
                      letterSpacing: 0.0,
                      wordSpacing: 0.0,
                      color: Colors.white,
                      fontWeight: FontWeight.normal,
                      backgroundColor: Colors.black.withValues(alpha: 0.667),
                    ),
                  );
                  if (_isFill) {
                    return Video(
                      controller: _controller,
                      controls: NoVideoControls,
                      fit: BoxFit.cover,
                      subtitleViewConfiguration: subtitleConfig,
                    );
                  }
                  if (_aspectRatio != null) {
                    return Center(
                      child: AspectRatio(
                        aspectRatio: _aspectRatio!,
                        child: Video(
                          controller: _controller,
                          controls: NoVideoControls,
                          fit: BoxFit.contain,
                          subtitleViewConfiguration: subtitleConfig,
                        ),
                      ),
                    );
                  }
                  return Video(
                    controller: _controller,
                    controls: NoVideoControls,
                    fit: BoxFit.contain,
                    subtitleViewConfiguration: subtitleConfig,
                  );
                },
              ),
            ),
            _buildBrightnessDimOverlay(),
            _buildSurfaceGestureLayer(context, plan),
            // 字幕覆盖层（Web 端自定义渲染）
            if (_subtitleCues.isNotEmpty)
              SubtitleOverlay(
                cues: _subtitleCues,
                activeCueIndex: _activeCueIndex,
                controlsVisible: _showControls && !_isInPipMode,
                isMobile: _useMobilePlayerChrome(context),
                fontScale: _subtitleScale,
              ),
            // Web 端转码模式提示
            if (isWebPlatform && plan.streamUrl != null && _showStreamNotice)
              StreamNotice(
                videoCodec: plan.videoCodec,
                audioCodec: plan.audioCodec,
                container: plan.container,
                onDismiss: () => setState(() => _showStreamNotice = false),
              ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_showControls || _isInPipMode || _screenLocked,
                child: AnimatedOpacity(
                  opacity: (_showControls && !_screenLocked) ? 1 : 0,
                  duration: MotionToken.reduced(context, MotionToken.fast),
                  curve: MotionToken.curve,
                  // 透明度归零会整棵摘掉控制条语义，再显示时整棵加回：
                  // Windows 辅助功能桥会在仍持有旧节点 id 时更新失败。
                  // 交互由外层 IgnorePointer 屏蔽。
                  alwaysIncludeSemantics: true,
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: AnimatedSlide(
                          offset:
                              _showControls
                                  ? Offset.zero
                                  : const Offset(0, -0.14),
                          duration: MotionToken.reduced(
                            context,
                            MotionToken.spring,
                          ),
                          curve: MotionToken.curve,
                          child: MoviePlayerTopBar(
                            title: title,
                            subtitle: subtitle,
                            playbackSpeed: _playbackSpeed,
                            isMuted: _isMuted,
                            onToggleMute: _toggleMute,
                            isMobile: _useMobilePlayerChrome(context),
                            onBack: _exitPlayer,
                            onEpisodesTap:
                                currentItem?.seriesId != null &&
                                        currentItem?.seasonNumber != null
                                    ? () => _showEpisodesPanel(currentItem!)
                                    : null,
                            onInfoTap:
                                _useMobilePlayerChrome(context)
                                    ? () => _showSettingsPanel(plan)
                                    : () => _showInfoPanel(plan),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: ValueListenableBuilder<double>(
                          valueListenable: _seekListenable,
                          builder: (context, seekValue, _) {
                            return ValueListenableBuilder<double>(
                              valueListenable: _volumeListenable,
                              builder: (context, volume, _) {
                                return AnimatedSlide(
                                  offset:
                                      _showControls
                                          ? Offset.zero
                                          : const Offset(0, 0.14),
                                  duration: MotionToken.reduced(
                                    context,
                                    MotionToken.spring,
                                  ),
                                  curve: MotionToken.curve,
                                  child: MoviePlayerBottomBar(
                                    plan: plan,
                                    polledPosition: _polledPosition,
                                    playerDuration: _player.state.duration,
                                    bufferProgress: _bufferProgress,
                                    isSeeking: _isSeeking,
                                    seekValue: seekValue,
                                    onSeekStart: (v) {
                                      setState(() {
                                        _isSeeking = true;
                                      });
                                      _seekListenable.value = v;
                                    },
                                    onSeeking: (v) {
                                      _seekListenable.value = v;
                                    },
                                    onSeekEnd: (v) {
                                      final dur =
                                          plan.durationSeconds > 0
                                              ? Duration(
                                                seconds: plan.durationSeconds,
                                              )
                                              : _player.state.duration;
                                      final target = Duration(
                                        milliseconds:
                                            (v * dur.inMilliseconds).round(),
                                      );
                                      // 复位由 _seekToPosition 内部按 generation 执行；
                                      // 旧 Seek 的 then 不能提前清掉新 Seek 的拖拽态。
                                      unawaited(_seekToPosition(target));
                                    },
                                    onMouseActivity: _onMouseActivity,
                                    volume: volume,
                                    isMuted: _isMuted,
                                    onToggleMute: _toggleMute,
                                    onVolumeChanged: (v) {
                                      _volume = v;
                                      _isMuted = v <= 0;
                                      // 音量滑块本身由 _volumeListenable 重建，无需整页 setState。
                                      _volumeListenable.value = v;
                                    },
                                    setPlayerVolume: _player.setVolume,
                                    playbackSpeed: _playbackSpeed,
                                    activeSubtitleId: _activeSubtitleId,
                                    onAudioTap:
                                        _hasAudioControls(plan)
                                            ? () => _showAudioPanel(plan)
                                            : null,
                                    onSubtitleTap:
                                        _useMobilePlayerChrome(context)
                                            ? () => _toggleSubtitleDirect(plan)
                                            : () => _showSubtitlePanel(plan),
                                    onSpeedTap: _showSpeedPanel,
                                    onSettingsTap:
                                        () => _showSettingsPanel(plan),
                                    onFullscreenTap: _toggleFullscreen,
                                    isFullscreen: isFullscreen,
                                    formatDuration: formatMoviePlayerDuration,
                                    playing: _player.stream.playing,
                                    initialPlaying: _isPlaying,
                                    onPlayPause:
                                        () => unawaited(_requestPlayPause()),
                                    onSeekBackward:
                                        () => _seekWithFeedback(-10),
                                    onSeekForward: () => _seekWithFeedback(10),
                                    isMobile: _useMobilePlayerChrome(context),
                                    onRotateTap:
                                        _rotateSupported
                                            ? _toggleOrientation
                                            : null,
                                    isLandscapeOrientation: _effectiveLandscape,
                                    onSpeedCycle:
                                        _useMobilePlayerChrome(context)
                                            ? _cyclePlaybackSpeed
                                            : null,
                                    onAspectRatioCycle:
                                        _useMobilePlayerChrome(context)
                                            ? _cycleAspectRatio
                                            : null,
                                    currentRatioLabel: _currentRatioLabel,
                                    onPreviousEpisode:
                                        !_useMobilePlayerChrome(context) &&
                                                previousEpisode != null
                                            ? () => unawaited(
                                              _playEpisode(previousEpisode),
                                            )
                                            : null,
                                    onNextEpisode:
                                        !_useMobilePlayerChrome(context) &&
                                                nextEpisode != null
                                            ? () => unawaited(
                                              _playEpisode(nextEpisode),
                                            )
                                            : null,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      if (!_isBuffering)
                        MoviePlayerCenterControls(
                          playing: _player.stream.playing,
                          initialPlaying: _isPlaying,
                          isMobile: _useMobilePlayerChrome(context),
                          onPlayPause: () => unawaited(_requestPlayPause()),
                          onSeekBackward: () => _seekWithFeedback(-10),
                          onSeekForward: () => _seekWithFeedback(10),
                          showEpisodeNav:
                              currentItem?.seriesId != null &&
                              currentItem?.seasonNumber != null,
                          onPreviousEpisode:
                              previousEpisode == null
                                  ? null
                                  : () =>
                                      unawaited(_playEpisode(previousEpisode)),
                          onNextEpisode:
                              nextEpisode == null
                                  ? null
                                  : () => unawaited(_playEpisode(nextEpisode)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            // 缓冲指示器
            if (_isBuffering && _playbackError == null)
              const MoviePlayerBufferingIndicator(),
            // 播放失败错误覆盖层（带重试与返回）
            if (_playbackError != null)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.84),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 44,
                              color: Colors.white70,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _playbackError!,
                              textAlign: TextAlign.center,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15, // ignore: font_size_whitelist
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              alignment: WrapAlignment.center,
                              children: [
                                if (isWebPlatform &&
                                    plan.webFallbackReason ==
                                        'EXTERNAL_TRANSCODE_UNSUPPORTED' &&
                                    plan.canPromoteToManaged)
                                  FilledButton.icon(
                                    onPressed:
                                        _promotingFallback
                                            ? null
                                            : () => unawaited(
                                              _promoteFromWebFallback(),
                                            ),
                                    icon: const Icon(
                                      Icons.cloud_download_outlined,
                                    ),
                                    label: Text(
                                      _promotingFallback
                                          ? '…'
                                          : AppLocalizations.of(
                                            context,
                                          ).videoPromoteToManaged,
                                    ),
                                  ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        MobileEnvPalette.dark.accent,
                                    foregroundColor:
                                        MobileEnvPalette.dark.onAccent,
                                  ),
                                  onPressed: () {
                                    // 记录当前播放位置并强制刷新播放计划，避免重试继续复用已过期的令牌或预签名地址。
                                    final currentSec =
                                        _player.state.position.inSeconds;
                                    setState(() {
                                      _playbackError = null;
                                      _loadedUrl = null;
                                      _autoRefreshTriedForCurrentUrl = false;
                                      _pendingRetryResumeSeconds =
                                          currentSec > 0 ? currentSec : null;
                                    });
                                    _invalidatePlaybackPlan();
                                  },
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: Text(
                                    AppLocalizations.of(context).videoRetry,
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => unawaited(_exitPlayer()),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: Colors.white38,
                                    ),
                                  ),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    ).videoBackToDetail,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_autoplayNextEpisode case final next?)
              MoviePlayerAutoplayNotice(
                episodeTitle: next.cleanEpisodeTitle ?? next.title,
                secondsLeft: _autoplaySecondsLeft,
                onPlayNow: _playNextEpisodeNow,
                onCancel: _cancelEpisodeAutoplay,
              ),
            _buildScreenLockOverlay(context),
            // 短时反馈层（快进/快退条 + 中央动作闪现）见 interactions part。
            ..._actionOverlays(),
          ],
        ),
      ),
    );
  }
}
