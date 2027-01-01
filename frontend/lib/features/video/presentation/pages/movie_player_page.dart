import 'package:omninest/core/theme/motion_token.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:omninest/core/errors/error_message.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/l10n/app_localizations.dart';
import 'package:omninest/app/theme/app_theme.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/feature/video_colors.dart';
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
  final FocusNode _playerFocusNode = FocusNode(debugLabel: 'MoviePlayerFocus');
  bool _showControls = true;
  Timer? _hideTimer;
  Timer? _feedbackTimer;
  Timer? _volumePersistTimer;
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
  double _subtitleOffsetSeconds = 0.0;
  String _subtitleColor = 'white';
  double _subtitleBgOpacity = 0.6;
  bool _autoplayNextEnabled = true;
  int? _activeSubtitleId;
  List<AudioTrack> _availableAudioTracks = const [];
  List<SubtitleTrack> _availableEmbeddedSubtitles = const [];
  String? _activeAudioTrackId;
  SubtitleTrack? _importedSubtitle;
  // Web 端自定义字幕覆盖（media_kit 的 SubtitleTrack 在 MSE 模式下不生效）
  List<SubtitleCue> _subtitleCues = [];
  // 仅在活动字幕变化时触发 overlay 重建，避免每帧刷新导致视频卡顿
  final ValueNotifier<int> _activeCueIndex = ValueNotifier<int>(-1);
  final ValueNotifier<String> _activeSubtitleText = ValueNotifier<String>('');
  StreamSubscription<Duration>? _subtitlePositionSub;
  VoidCallback? _subtitlePolledListener;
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
  bool _switchingEpisode = false;
  // seek 后保留起始位置（可空，确保 0 秒目标不会与「无待处理 seek」混淆）
  int? _seekStart;
  // Web 服务端转码流（ffmpeg -ss <start>）的 PTS 从 0 开始，必须叠加起始偏移还原真实时间轴。
  Duration _streamBaseOffset = Duration.zero;
  // 初始续播 seek 尚未落位前禁止上报 0 秒进度，防止刚开播即把服务端续播点清零。
  bool _initialSeekSettled = false;
  late final void Function(bool) _webFullscreenListener;
  bool _desktopFullscreenToggled = false;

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
  static const _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  /// 手动方向锁：null=跟随系统；true=锁横屏；false=锁竖屏。
  /// 设备物理方向追上手动选择时自动释放（收敛模型），退出页面兜底释放。
  bool? _orientationLock;

  /// 旋转钮仅在原生移动端提供（Web 无方向 API，桌面由窗口管理）。
  late final bool _rotateSupported = !isWebPlatform && isMobilePlatform;

  void _updateState(VoidCallback callback) => setState(callback);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _webFullscreenListener = (_) {
      if (mounted) {
        setState(() {});
      }
    };
    fs.addFullscreenChangeListener(_webFullscreenListener);
    _player = createOmniNestMediaPlayer();
    registerActiveMediaPlayer(_player);
    _controller = VideoController(_player);
    _playbackService = ref.read(moviePlaybackServiceProvider);
    _progressSyncService = ref.read(movieProgressSyncServiceProvider);
    _windowChromeController = ref.read(windowChromeControllerProvider.notifier);
    // 显式设置音量，确保有声音
    unawaited(_player.setVolume(_volume));
    unawaited(_loadPersistedSubtitleScale());
    unawaited(_loadPersistedPlayerPreferences());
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_syncCurrentProgress(allowWhileSeeking: true));
    }
  }

  @override
  void didUpdateWidget(covariant MoviePlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoItemId != widget.videoItemId) {
      // 切集必须递增打开与定位代际并取消旧集全部定时器与流订阅，防止旧集异步回调污染新集状态。
      _openGeneration++;
      _seekGeneration++;
      _onLongPressSpeedEnd();
      _progressSyncService.stop(videoItemId: oldWidget.videoItemId);
      _tracksSub?.cancel();
      _tracksSub = null;
      _bufferingSub?.cancel();
      _bufferingSub = null;
      _playingSub?.cancel();
      _playingSub = null;
      _errorSub?.cancel();
      _errorSub = null;
      _completedSub?.cancel();
      _completedSub = null;
      _bufferPollTimer?.cancel();
      _bufferPollTimer = null;
      _positionPollTimer?.cancel();
      _positionPollTimer = null;
      _importedSubtitle = null;
      unawaited(
        PipService.instance().setVideoPlaybackActive(
          active: false,
          owner: oldWidget.videoItemId,
        ),
      );
      _playbackSessionLease?.dispose();
      _playbackSessionLease = null;
      _pendingRetryResumeSeconds = null;
      _autoRefreshTriedForCurrentUrl = false;
      _loadedUrl = null;
      _seekStart = null;
      _streamBaseOffset = Duration.zero;
      _initialSeekSettled = false;
      _switchingEpisode = false;
      _initialAudioModeResolved = false;
      _finalProgressSynced = false;
      _subtitleGeneration++;
      _subtitlePositionSub?.cancel();
      _subtitlePositionSub = null;
      if (_subtitlePolledListener != null) {
        _polledPosition.removeListener(_subtitlePolledListener!);
        _subtitlePolledListener = null;
      }
      _subtitleCues = const [];
      _activeSubtitleId = null;
      _subtitleOffsetSeconds = 0.0;
      if (!isWebPlatform) {
        unawaited(setOmniNestNativePlayerProperty(_player, 'sub-delay', '0'));
      }
      _activeCueIndex.value = -1;
      _activeSubtitleText.value = '';
      _polledPosition.value = Duration.zero;
      _bufferProgress.value = 0;
      _availableAudioTracks = const [];
      _availableEmbeddedSubtitles = const [];
      _activeAudioTrackId = null;
      _cancelEpisodeAutoplay();
      final cachedPlan = ref.read(
        moviePlaybackPlanProvider(widget.videoItemId),
      );
      if (cachedPlan is AsyncData<PlaybackPlan>) {
        _openIfNeeded(cachedPlan.value);
      }
    }
  }

  @override
  void dispose() {
    _openGeneration++;
    _seekGeneration++;
    _subtitleGeneration++;
    _progressSyncService.stop(videoItemId: widget.videoItemId);
    _playbackSessionLease?.dispose();
    _playbackSessionLease = null;
    _hideTimer?.cancel();
    _feedbackTimer?.cancel();
    _volumePersistTimer?.cancel();
    _flashTimer?.cancel();
    _playerFocusNode.dispose();
    _tracksSub?.cancel();
    _bufferingSub?.cancel();
    _playingSub?.cancel();
    _errorSub?.cancel();
    _bufferPollTimer?.cancel();
    _positionPollTimer?.cancel();
    _subtitlePositionSub?.cancel();
    if (_subtitlePolledListener != null) {
      _polledPosition.removeListener(_subtitlePolledListener!);
      _subtitlePolledListener = null;
    }
    _completedSub?.cancel();
    _autoplayTimer?.cancel();
    if (!_finalProgressSynced) {
      // 在释放 _polledPosition 前同步最终进度，避免读取已销毁的 ValueNotifier。
      unawaited(_syncCurrentProgress(allowWhileSeeking: true));
    }
    _activeCueIndex.dispose();
    _activeSubtitleText.dispose();
    _feedbackNotifier.dispose();
    _bufferProgress.dispose();
    _polledPosition.dispose();
    _volumeListenable.dispose();
    _seekListenable.dispose();
    _brightnessDim.value = 0.0;
    _brightnessDim.dispose();
    unawaited(
      PipService.instance().setVideoPlaybackActive(
        active: false,
        owner: widget.videoItemId,
      ),
    );
    _pipListenerDisposer?.call();
    fs.removeFullscreenChangeListener(_webFullscreenListener);
    if (isWebPlatform && fs.isFullscreen) {
      fs.toggleFullscreen();
    }
    unawaited(stopAndDisposeMediaPlayer(_player));
    _windowChromeLease?.release();
    _releaseOrientationLockOnExit();
    WidgetsBinding.instance.removeObserver(this);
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
    // 并同步失效仪表盘、单集历史与所属剧集历史/起播意图缓存，确保首页/详情页进度立即更新。
    ref.invalidate(movieDashboardProvider);
    ref.invalidate(movieItemHistoryProvider(widget.videoItemId));
    final seriesId =
        ref
            .read(movieDetailProvider(widget.videoItemId))
            .asData
            ?.value
            .seriesId;
    if (seriesId != null && seriesId.isNotEmpty) {
      ref.invalidate(movieSeriesHistoryProvider(seriesId));
      ref.invalidate(seriesPlayIntentProvider(seriesId));
    }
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
    if (isDesktopPlatform &&
        _desktopFullscreenToggled &&
        ref.read(windowChromeControllerProvider).isFullscreen) {
      _desktopFullscreenToggled = false;
      unawaited(_windowChromeController.toggleFullscreen());
    } else if (isWebPlatform && fs.isFullscreen) {
      fs.toggleFullscreen();
    }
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
      focusNode: _playerFocusNode,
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
                      color: _resolvedSubtitleTextColor,
                      fontWeight: FontWeight.normal,
                      backgroundColor: _resolvedSubtitleBgColor,
                    ),
                  );
                  // 固定单层 Video 树结构，切画幅/铺满时不销毁重建 VideoState 避免画面黑闪。
                  return Video(
                    controller: _controller,
                    controls: NoVideoControls,
                    aspectRatio: _isFill ? null : _aspectRatio,
                    fit: _isFill ? BoxFit.cover : BoxFit.contain,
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
                activeSubtitleText: _activeSubtitleText,
                controlsVisible: _showControls && !_isInPipMode,
                isMobile: _useMobilePlayerChrome(context),
                fontScale: _subtitleScale,
                textColor: _resolvedSubtitleTextColor,
                backgroundOpacity: _subtitleBgOpacity,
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
                                      if (v > 0) {
                                        _volumeBeforeMute = v;
                                      }
                                      // 音量滑块本身由 _volumeListenable 重建，无需整页 setState。
                                      _volumeListenable.value = v;
                                      _schedulePersistVolume(
                                        _isMuted ? _volumeBeforeMute : _volume,
                                        _isMuted,
                                      );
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
                                    // 记录当前真实播放位置（含转码流偏移）并强制刷新播放计划，避免重试继续复用已过期的令牌或退回片头。
                                    final currentSec =
                                        _effectivePosition().inSeconds;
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

/// Web fMP4 流 seek 后的探测上限：与旧的固定盲等同值，
/// 只是不再无条件等满。
const Duration _seekSettleTimeout = Duration(milliseconds: 800);

/// 集中处理播放器键盘、手势、面板和剧集导航交互。
extension _MoviePlayerPageInteractions on _MoviePlayerPageState {
  KeyEventResult _handleKey(
    KeyEvent event,
    PlaybackPlan plan, {
    required bool isFullscreen,
    MovieVideoItem? previousEpisode,
    MovieVideoItem? nextEpisode,
  }) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_controlPanelOpen ||
        _screenLocked ||
        _playbackError != null ||
        _isTextInputFocused()) {
      return KeyEventResult.ignored;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final action = resolveMoviePlayerKeyboardAction(
      event.logicalKey,
      shiftPressed: HardwareKeyboard.instance.isShiftPressed,
      isWeb: isWebPlatform,
    );
    if (action == null) {
      return KeyEventResult.ignored;
    }
    if (event is KeyRepeatEvent && !isRepeatableMoviePlayerAction(action)) {
      return KeyEventResult.handled;
    }
    switch (action) {
      case MoviePlayerKeyboardAction.playPause:
        unawaited(_requestPlayPause());
        break;
      case MoviePlayerKeyboardAction.seekBackward5:
        _seekWithFeedback(-5);
        break;
      case MoviePlayerKeyboardAction.seekForward5:
        _seekWithFeedback(5);
        break;
      case MoviePlayerKeyboardAction.seekBackward10:
        _seekWithFeedback(-10);
        break;
      case MoviePlayerKeyboardAction.seekForward10:
        _seekWithFeedback(10);
        break;
      case MoviePlayerKeyboardAction.volumeUp:
        _changeVolume(5);
        break;
      case MoviePlayerKeyboardAction.volumeDown:
        _changeVolume(-5);
        break;
      case MoviePlayerKeyboardAction.toggleMute:
        _toggleMute();
        break;
      case MoviePlayerKeyboardAction.toggleSubtitle:
        _toggleSubtitle(plan);
        break;
      case MoviePlayerKeyboardAction.toggleFullscreen:
        // 键盘只走 F；F11 由 app.dart 全局 handler 处理，避免双重切换。
        _toggleFullscreen();
        break;
      case MoviePlayerKeyboardAction.speedDown:
        _changePlaybackSpeed(-0.25);
        break;
      case MoviePlayerKeyboardAction.speedUp:
        _changePlaybackSpeed(0.25);
        break;
      case MoviePlayerKeyboardAction.cycleAspectRatio:
        _cycleAspectRatio();
        break;
      case MoviePlayerKeyboardAction.subtitleDelayEarlier:
        _setSubtitleOffset(_subtitleOffsetSeconds - 0.5);
        break;
      case MoviePlayerKeyboardAction.subtitleDelayLater:
        _setSubtitleOffset(_subtitleOffsetSeconds + 0.5);
        break;
      case MoviePlayerKeyboardAction.previousEpisode:
        if (previousEpisode != null) {
          unawaited(_playEpisode(previousEpisode));
        }
        break;
      case MoviePlayerKeyboardAction.nextEpisode:
        if (nextEpisode != null) {
          unawaited(_playEpisode(nextEpisode));
        }
        break;
      case MoviePlayerKeyboardAction.escape:
        if (isFullscreen) {
          _toggleFullscreen();
        } else {
          unawaited(_exitPlayer());
        }
        break;
    }
    _showControlsAndRestartTimer();
    return KeyEventResult.handled;
  }

  bool _isTextInputFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    return focusContext?.widget is EditableText ||
        focusContext?.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  Future<void> _requestPlayPause() async {
    final wasPlaying = _player.state.playing;
    // 缓冲中允许用户主动暂停，仅拦截重复点击与尚未起播时的二次缓冲 play。
    if (_playPausePending || (_isBuffering && !wasPlaying)) {
      return;
    }
    if (!_playPauseGate.accept(DateTime.now())) {
      return;
    }
    _playPausePending = true;
    // 样例 `Movies.tsx:144` 的 `doFlash(p ? "pause" : "play")`：切换瞬间
    // 画面正中闪一枚动作图标，和 `.v-flash` 的 .7s 淡出同步。
    _showCenterFlash(
      wasPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
    );
    try {
      if (wasPlaying) {
        await _player.pause();
      } else {
        await _player.play();
      }
      _wasPlayingBeforeBuffering = false;
      _showControlsAndRestartTimer();
    } finally {
      _playPausePending = false;
    }
  }

  void _handleSurfaceTap() {
    if (_controlPanelOpen) {
      return;
    }
    if (_useMobilePlayerChrome(context)) {
      _toggleControlsVisibility();
      return;
    }
    // 桌面与 Web 的既有习惯：点击画面切换播放/暂停（有无控制栏均生效）。
    unawaited(_requestPlayPause());
    _showControlsAndRestartTimer();
  }

  void _handleSurfaceDoubleTap(TapDownDetails details, double width) {
    if (_screenLocked) {
      return;
    }
    if (!_useMobilePlayerChrome(context)) {
      _toggleFullscreen();
      return;
    }
    // 样例 .mxp 三段双击手势区：左侧 35% 快退 10s，中间 30% 播放/暂停，右侧 35% 快进 10s。
    final fraction = width > 0 ? details.localPosition.dx / width : 0.5;
    if (fraction < 0.35) {
      _seekWithFeedback(-10);
    } else if (fraction > 0.65) {
      _seekWithFeedback(10);
    } else {
      unawaited(_requestPlayPause());
    }
  }

  void _seekWithFeedback(int seconds) {
    _seekRelative(seconds);
    final l10n = AppLocalizations.of(context);
    _showActionFeedback(
      icon: seconds < 0 ? Icons.replay_10_rounded : Icons.forward_10_rounded,
      label:
          seconds < 0
              ? l10n.videoSeekBackwardSeconds(seconds.abs())
              : l10n.videoSeekForwardSeconds(seconds),
      placement:
          seconds < 0
              ? MoviePlayerFeedbackPlacement.left
              : MoviePlayerFeedbackPlacement.right,
    );
  }

  /// 等待播放器报出与 seek 前不同的位置；到上限仍没报出就带着当前状态去判定。
  ///
  /// `orElse` 是必需的：`_player.dispose()` 后这条流会关闭，firstWhere 在没有
  /// 匹配元素时默认抛 StateError，而退场路径正会撞上它。
  Future<void> _awaitSeekProgress(Duration positionBeforeSeek) async {
    await _player.stream.position
        .firstWhere(
          (position) => position != positionBeforeSeek,
          orElse: () => positionBeforeSeek,
        )
        .timeout(_seekSettleTimeout, onTimeout: () => _player.state.position);
  }

  void _showActionFeedback({
    required IconData icon,
    required String label,
    required MoviePlayerFeedbackPlacement placement,
    Duration holdFor = const Duration(milliseconds: 650),
  }) {
    _feedbackTimer?.cancel();
    final sequence = (_feedbackNotifier.value?.sequence ?? 0) + 1;
    // 通过独立 ValueNotifier 刷新 OSD，避免亮度/音量/进度滑动 60-120Hz 触发整页重建。
    _feedbackNotifier.value = _PlayerFeedback(
      icon: icon,
      label: label,
      placement: placement,
      sequence: sequence,
    );
    _feedbackTimer = Timer(holdFor, () {
      if (mounted) {
        _feedbackNotifier.value = null;
      }
    });
  }

  /// 顶部中央毛玻璃 OSD（样例 `.v-osd`）：全端音量、亮度、倍速、拖进度、锁屏与音轨/字幕变化反馈。
  void _showTopOsd({
    required IconData icon,
    required String label,
    Duration holdFor = const Duration(milliseconds: 1200),
  }) {
    _showActionFeedback(
      icon: icon,
      label: label,
      placement: MoviePlayerFeedbackPlacement.top,
      holdFor: holdFor,
    );
  }

  Future<void> _loadPersistedSubtitleScale() async {
    try {
      final scale = await ref.read(videoSubtitleScaleProvider.future);
      if (mounted && scale != _subtitleScale) {
        _updateState(() => _subtitleScale = scale);
      }
    } on Object {
      // 测试或本地存储不可用时静默保留默认 1.0 倍率。
    }
  }

  Color get _resolvedSubtitleTextColor =>
      _subtitleColor == 'yellow' ? VideoColors.subtitleYellow : Colors.white;

  Color get _resolvedSubtitleBgColor =>
      _subtitleBgOpacity <= 0.01
          ? Colors.transparent
          : Colors.black.withValues(alpha: _subtitleBgOpacity.clamp(0.0, 0.9));

  Future<void> _loadPersistedPlayerPreferences() async {
    try {
      final prefs = await ref.read(videoPlaybackPreferencesProvider.future);
      if (!mounted) return;
      final restoredVolume = prefs.muted ? 0.0 : prefs.volume;
      _updateState(() {
        _volumeBeforeMute = prefs.volume > 0 ? prefs.volume : 80.0;
        _isMuted = prefs.muted || restoredVolume <= 0;
        _volume = restoredVolume;
        _playbackSpeed = prefs.playbackSpeed;
        _subtitleColor = prefs.subtitleColor;
        _subtitleBgOpacity = prefs.subtitleBgOpacity;
        _autoplayNextEnabled = prefs.autoplayNextEpisode;
      });
      _volumeListenable.value = _volume;
      unawaited(_player.setVolume(_volume));
      if (_playbackSpeed != 1.0) {
        unawaited(_player.setRate(_playbackSpeed));
      }
    } on Object {
      // 测试或本地存储不可用时静默保留默认音量与 1.0x 倍速。
    }
  }

  void _setSubtitleOffset(double seconds) {
    final normalized = (seconds.clamp(-10.0, 10.0) * 10).round() / 10.0;
    _updateState(() => _subtitleOffsetSeconds = normalized);
    if (!isWebPlatform) {
      unawaited(
        setOmniNestNativePlayerProperty(
          _player,
          'sub-delay',
          normalized.toStringAsFixed(1),
        ),
      );
    } else {
      _subtitlePolledListener?.call();
    }
    final formatted =
        normalized.abs() < 0.05
            ? '0.0s'
            : '${normalized > 0 ? '+' : ''}${normalized.toStringAsFixed(1)}s';
    _showTopOsd(
      icon: Icons.subtitles_rounded,
      label: '${AppLocalizations.of(context).videoSubtitleOffset} $formatted',
    );
  }

  void _setSubtitleColor(String color) {
    final normalized = color == 'yellow' ? 'yellow' : 'white';
    _updateState(() => _subtitleColor = normalized);
    unawaited(
      ref
          .read(videoPlaybackPreferencesProvider.notifier)
          .setSubtitleColor(normalized),
    );
  }

  void _setSubtitleBgOpacity(double opacity) {
    final clamped = opacity.clamp(0.0, 0.9).toDouble();
    _updateState(() => _subtitleBgOpacity = clamped);
    unawaited(
      ref
          .read(videoPlaybackPreferencesProvider.notifier)
          .setSubtitleBgOpacity(clamped),
    );
  }

  void _setAutoplayNextEpisode(bool enabled) {
    _updateState(() => _autoplayNextEnabled = enabled);
    if (!enabled) {
      _cancelEpisodeAutoplay();
    }
    unawaited(
      ref
          .read(videoPlaybackPreferencesProvider.notifier)
          .setAutoplayNextEpisode(enabled),
    );
  }

  void _schedulePersistVolume(double volume, bool muted) {
    _volumePersistTimer?.cancel();
    _volumePersistTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      final notifier = ref.read(videoPlaybackPreferencesProvider.notifier);
      unawaited(notifier.setVolume(volume));
      unawaited(notifier.setMuted(muted));
    });
  }

  void _applyPlaybackSpeed(double speed) {
    if ((speed - _playbackSpeed).abs() < 0.001) {
      return;
    }
    _updateState(() => _playbackSpeed = speed);
    unawaited(_player.setRate(speed));
    unawaited(
      ref
          .read(videoPlaybackPreferencesProvider.notifier)
          .setPlaybackSpeed(speed),
    );
    _showTopOsd(
      icon: Icons.speed_rounded,
      label:
          '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2)}x',
    );
  }

  /// 画面上的短时反馈层：中央动作闪现 + 快进/快退文字条。
  /// 构建逻辑放 part 里，避免继续给已登记行数基线的主文件加行。
  List<Widget> _actionOverlays() {
    final flash = _flash;
    return <Widget>[
      ValueListenableBuilder<_PlayerFeedback?>(
        valueListenable: _feedbackNotifier,
        builder: (context, feedback, _) {
          if (feedback == null) {
            return const SizedBox.shrink();
          }
          // 顶部 OSD 在持续拖拽期间保持稳定 Key，复用单层 BackdropFilter 不重建。
          final Key feedbackKey =
              feedback.placement == MoviePlayerFeedbackPlacement.top
                  ? const ValueKey<String>('player-top-osd')
                  : ValueKey<int>(feedback.sequence);
          return MoviePlayerActionFeedback(
            key: feedbackKey,
            icon: feedback.icon,
            label: feedback.label,
            placement: feedback.placement,
          );
        },
      ),
      if (flash != null)
        MoviePlayerCenterFlash(
          key: ValueKey('player-flash-${flash.sequence}'),
          icon: flash.icon,
        ),
    ];
  }

  void _showCenterFlash(IconData icon) {
    _flashTimer?.cancel();
    final sequence = (_flash?.sequence ?? 0) + 1;
    _updateState(() {
      _flash = _FlashCue(icon: icon, sequence: sequence);
    });
    // 与动画同长：动画跑完就把整层摘掉，空闲时不留 Overlay 成本。
    _flashTimer = Timer(MotionToken.playerFlash, () {
      if (mounted) {
        _updateState(() => _flash = null);
      }
    });
  }

  void _changeVolume(double delta) {
    _updateState(() {
      _volume = (_volume + delta).clamp(0.0, 100.0);
      _isMuted = _volume <= 0;
      if (_volume > 0) {
        _volumeBeforeMute = _volume;
      }
    });
    _volumeListenable.value = _volume;
    unawaited(_player.setVolume(_volume));
    _schedulePersistVolume(_isMuted ? _volumeBeforeMute : _volume, _isMuted);
    _showTopOsd(
      icon:
          _isMuted
              ? Icons.volume_off_rounded
              : _volume < 50
              ? Icons.volume_down_rounded
              : Icons.volume_up_rounded,
      label: '${_volume.round()}%',
    );
  }

  void _changePlaybackSpeed(double delta) {
    final speed = ((_playbackSpeed + delta).clamp(0.5, 2.0) * 4).round() / 4;
    _applyPlaybackSpeed(speed);
  }

  void _showAudioPanel(PlaybackPlan plan) {
    if (!mounted) return;
    _onPanelOpening();
    showAudioSheet(
      context: context,
      audioMode: _audioMode,
      audioCodec: plan.audioCodec,
      showStreamModes: isWebPlatform && plan.hasAudioCache,
      audioTracks: _availableAudioTracks,
      activeAudioTrackId: _activeAudioTrackId,
      onSwitch: _switchAudioMode,
      onSelectTrack: _selectAudioTrack,
      onClosed: _onPanelClosed,
    );
  }

  void _showSubtitlePanel(PlaybackPlan plan) {
    if (!mounted) return;
    _onPanelOpening();
    showSubtitleSheet(
      context: context,
      plan: plan,
      activeSubtitleId: _activeSubtitleId,
      embeddedSubtitles: _embeddedSubtitlesFor(plan),
      importedSubtitle: _importedSubtitle,
      onSelect: _selectSubtitle,
      onSelectEmbedded: _selectEmbeddedSubtitle,
      onImport: _importSubtitle,
      onDisable: _disableSubtitle,
      onClosed: _onPanelClosed,
      subtitleScale: _subtitleScale,
      onSubtitleScaleChanged: (scale) {
        _updateState(() => _subtitleScale = scale);
        unawaited(
          ref.read(videoSubtitleScaleProvider.notifier).setScale(scale),
        );
      },
      subtitleOffsetSeconds: _subtitleOffsetSeconds,
      onSubtitleOffsetChanged: _setSubtitleOffset,
      subtitleColor: _subtitleColor,
      onSubtitleColorChanged: _setSubtitleColor,
      subtitleBgOpacity: _subtitleBgOpacity,
      onSubtitleBgOpacityChanged: _setSubtitleBgOpacity,
    );
  }

  void _showSpeedPanel() {
    if (!mounted) return;
    _onPanelOpening();
    showSpeedSheet(
      context: context,
      currentSpeed: _playbackSpeed,
      speedOptions: _MoviePlayerPageState._speedOptions,
      onSelect: _applyPlaybackSpeed,
      onClosed: _onPanelClosed,
    );
  }

  void _showAspectRatioPanel() {
    if (!mounted) return;
    _onPanelOpening();
    showAspectRatioSheet(
      context: context,
      currentRatio: _aspectRatio,
      isFill: _isFill,
      onSelect: (option) {
        _updateState(() {
          _aspectRatio = option.ratio;
          _isFill = option.isFill;
        });
        _showTopOsd(icon: option.icon, label: option.label);
      },
      onClosed: _onPanelClosed,
    );
  }

  void _cyclePlaybackSpeed() {
    const options = _MoviePlayerPageState._speedOptions;
    final currentIdx = options.indexWhere(
      (s) => (s - _playbackSpeed).abs() < 0.01,
    );
    final nextSpeed = options[(currentIdx + 1) % options.length];
    _applyPlaybackSpeed(nextSpeed);
  }

  void _showSettingsPanel(PlaybackPlan plan) {
    _onPanelOpening();
    if (_useMobilePlayerChrome(context)) {
      showMergedMobileSettingsSheet(
        context: context,
        plan: plan,
        playbackSpeed: _playbackSpeed,
        speedOptions: _MoviePlayerPageState._speedOptions,
        currentRatio: _aspectRatio,
        isFill: _isFill,
        currentRatioLabel: _currentRatioLabel,
        audioMode: _audioMode,
        activeSubtitleId: _activeSubtitleId,
        subtitleScale: _subtitleScale,
        subtitleOffsetSeconds: _subtitleOffsetSeconds,
        subtitleColor: _subtitleColor,
        subtitleBgOpacity: _subtitleBgOpacity,
        autoplayNextEpisode: _autoplayNextEnabled,
        isMuted: _isMuted,
        onSelectSpeed: _applyPlaybackSpeed,
        onSelectAspectRatio: (option) {
          _updateState(() {
            _aspectRatio = option.ratio;
            _isFill = option.isFill;
          });
          _showTopOsd(icon: option.icon, label: option.label);
        },
        onAudioTap:
            _hasAudioControls(plan) ? () => _showAudioPanel(plan) : null,
        onSubtitleTap: () => _showSubtitlePanel(plan),
        onSubtitleScaleChanged: (scale) {
          _updateState(() => _subtitleScale = scale);
          unawaited(
            ref.read(videoSubtitleScaleProvider.notifier).setScale(scale),
          );
        },
        onSubtitleOffsetChanged: _setSubtitleOffset,
        onSubtitleColorChanged: _setSubtitleColor,
        onSubtitleBgOpacityChanged: _setSubtitleBgOpacity,
        onAutoplayNextChanged: _setAutoplayNextEpisode,
        onToggleMute: _toggleMute,
        onInfoTap: () => _showInfoPanel(plan),
        onClosed: _onPanelClosed,
      );
      return;
    }
    showSettingsSheet(
      context: context,
      plan: plan,
      playbackSpeed: _playbackSpeed,
      currentRatioLabel: _currentRatioLabel,
      audioMode: _audioMode,
      activeSubtitleId: _activeSubtitleId,
      autoplayNextEpisode: _autoplayNextEnabled,
      onAutoplayNextChanged: _setAutoplayNextEpisode,
      onSpeedTap: _showSpeedPanel,
      onAspectRatioTap: _showAspectRatioPanel,
      onAudioTap: _hasAudioControls(plan) ? () => _showAudioPanel(plan) : null,
      onSubtitleTap: () => _showSubtitlePanel(plan),
      onInfoTap: () => _showInfoPanel(plan),
      onClosed: _onPanelClosed,
    );
  }

  void _showInfoPanel(PlaybackPlan plan) {
    if (!mounted) return;
    _onPanelOpening();
    showPlaybackInfo(
      context: context,
      plan: plan,
      audioMode: _audioMode,
      currentRatioLabel: _currentRatioLabel,
      volume: _volume,
      isMuted: _isMuted,
      onClosed: _onPanelClosed,
    );
  }

  void _onPanelOpening() {
    _hideTimer?.cancel();
    _openPanelCount++;
    if (!_showControls) {
      _updateState(() => _showControls = true);
    }
  }

  void _onPanelClosed() {
    if (_openPanelCount > 0) {
      _openPanelCount--;
    }
    if (!_controlPanelOpen) {
      _showControlsAndRestartTimer();
      if (mounted) {
        // 面板关闭后主动收回播放器焦点，避免空格/方向键继续留在刚刚关闭的按钮上。
        _playerFocusNode.requestFocus();
      }
    }
  }

  ({MovieVideoItem? previous, MovieVideoItem? next}) _watchEpisodeNavigation(
    MovieVideoItem? item,
  ) => _episodeNavigation(item, watch: true);

  /// 求同季相邻剧集。
  ///
  /// [watch] 为 true 时供 build 使用（剧集数据变化会重算）；片尾连播只需要
  /// 事件发生那一刻的快照，用 [watch] 为 false 走 read，避免在监听里 watch 触发重建。
  ({MovieVideoItem? previous, MovieVideoItem? next}) _episodeNavigation(
    MovieVideoItem? item, {
    required bool watch,
  }) {
    final seriesId = item?.seriesId;
    final seasonNumber = item?.seasonNumber;
    if (seriesId == null || seasonNumber == null) {
      return (previous: null, next: null);
    }
    final seasonProvider = movieSeasonDetailProvider(
      SeasonKey(seriesId: seriesId, seasonNumber: seasonNumber),
    );
    final season =
        (watch ? ref.watch(seasonProvider) : ref.read(seasonProvider))
            .asData
            ?.value;
    if (season == null || season.episodes.isEmpty) {
      return (previous: null, next: null);
    }
    final episodes = season.episodes;
    final currentIndex = episodes.indexWhere(
      (episode) => episode.id == widget.videoItemId,
    );
    if (currentIndex < 0) {
      return (previous: null, next: null);
    }
    MovieVideoItem? previous;
    for (var i = currentIndex - 1; i >= 0; i--) {
      if (episodes[i].available) {
        previous = episodes[i];
        break;
      }
    }
    MovieVideoItem? next;
    for (var i = currentIndex + 1; i < episodes.length; i++) {
      if (episodes[i].available) {
        next = episodes[i];
        break;
      }
    }
    return (previous: previous, next: next);
  }

  String? _episodeContext(MovieVideoItem? item) {
    final seasonNumber = item?.seasonNumber;
    final episodeNumber = item?.episodeNumber;
    if (seasonNumber == null || episodeNumber == null) {
      return null;
    }
    return AppLocalizations.of(
      context,
    ).videoSeasonEpisodeLabel(seasonNumber, episodeNumber);
  }

  /// 桌面端顶栏副标题（样例 `Movies.tsx` 播放器顶栏）：剧集显示季/集号，电影显示年份·类型·画质。
  String? _topBarSubtitle(MovieVideoItem? item, {required PlaybackPlan plan}) {
    final episodeLabel = _episodeContext(item);
    final rawEpisodeTitle = item?.cleanEpisodeTitle?.trim();
    // 避免季集号已含「第 N 集」而单集标题同为「第 N 集」时拼出「第 2 季 · 第 4 集 · 第 4 集」。
    final episodeTitle =
        rawEpisodeTitle != null &&
                rawEpisodeTitle.isNotEmpty &&
                (episodeLabel == null ||
                    !episodeLabel
                        .replaceAll(' ', '')
                        .endsWith(rawEpisodeTitle.replaceAll(' ', '')))
            ? rawEpisodeTitle
            : null;
    final parts = <String>[
      if (episodeLabel != null) episodeLabel,
      if (episodeTitle != null) episodeTitle,
      if (episodeLabel == null && item?.releaseDate != null)
        '${item!.releaseDate!.year}',
      if (episodeLabel == null && item != null && item.genres.isNotEmpty)
        item.genres.take(2).join(' / '),
      if ((item?.resolutionHeight ?? 0) >= 2160)
        '4K'
      else if ((item?.resolutionHeight ?? 0) >= 1080)
        '1080p'
      else if ((item?.resolutionHeight ?? 0) > 0)
        '${item!.resolutionHeight}p'
      else if (plan.videoCodec case final codec? when codec.isNotEmpty)
        codec.toUpperCase(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> _playEpisode(MovieVideoItem episode) async {
    if (_switchingEpisode) return;
    _switchingEpisode = true;
    _onLongPressSpeedEnd();
    await _syncAndRefreshHistory();
    if (mounted) {
      // 只换掉播放器这一层：go 会连带换掉整条栈，看完一集后系统返回
      // 落在栈底直接退出应用；pushReplacement 保住进入播放页之前的来路。
      context.pushReplacement('/video/${episode.id}/play');
    }
  }

  void _onMouseActivity() {
    if (_controlPanelOpen) {
      return;
    }
    _showControlsAndRestartTimer();
  }

  void _startHideTimer() {
    // 面板关闭回调在 pop 之后才触发，此时本页可能已销毁：
    // 再建定时器就落在 _hideTimer 字段上，dispose 已跑过，没人再取消它。
    if (!mounted) {
      return;
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(_MoviePlayerPageState._hideDelay, () {
      if (mounted && _player.state.playing && !_controlPanelOpen) {
        _updateState(() => _showControls = false);
      }
    });
  }

  void _showControlsAndRestartTimer() {
    _hideTimer?.cancel();
    if (!_showControls && mounted) {
      _updateState(() => _showControls = true);
    }
    _startHideTimer();
  }

  /// 触屏手势档：单击画面只负责显隐控制栏，播放/暂停交给控制栏中央按钮，
  /// 双击仍是左右半屏 ±10 秒。桌面/Web 保留"点画面切播放"的既有习惯。
  void _toggleControlsVisibility() {
    if (_showControls) {
      _hideTimer?.cancel();
      _updateState(() => _showControls = false);
      return;
    }
    _showControlsAndRestartTimer();
  }
}

class _PlayerFeedback {
  const _PlayerFeedback({
    required this.icon,
    required this.label,
    required this.placement,
    required this.sequence,
  });

  final IconData icon;
  final String label;
  final MoviePlayerFeedbackPlacement placement;
  final int sequence;
}

/// 中央动作闪现的一次性提示；[sequence] 换 Key 才能重播入场动画。
class _FlashCue {
  const _FlashCue({required this.icon, required this.sequence});

  final IconData icon;
  final int sequence;
}

/// 片尾自动连播：本集播完后倒计时切到同季下一集。
///
/// 只在剧集上生效；电影与本季最后一集停在片尾，与手动控制的观感一致。
extension _MoviePlayerPageAutoplay on _MoviePlayerPageState {
  /// 订阅播放器完成事件。播放计划每次打开后重挂一次，取消由 dispose 负责。
  void _attachEpisodeAutoplay() {
    // 换集后本扩展仍是同一个 State 之外的新页面；同一页面重开流时，
    // 用户已经做出的取消决定不应被新的一次 completed 事件抹掉。
    _autoplayDismissed = false;
    _completedSub?.cancel();
    _completedSub = _player.stream.completed.listen((completed) {
      if (!mounted || !completed) {
        return;
      }
      // 电影或季末集播完时立即落盘完成态，避免仅靠 20s 定时上报丢失完播记录。
      unawaited(_syncCurrentProgress(forceCompleted: true));
      _onEpisodeFinished();
    });
  }

  void _onEpisodeFinished() {
    if (!_autoplayNextEnabled ||
        _autoplayDismissed ||
        _autoplayNextEpisode != null) {
      return;
    }
    final item =
        ref.read(movieDetailProvider(widget.videoItemId)).asData?.value;
    final next = _episodeNavigation(item, watch: false).next;
    if (next == null) {
      return;
    }
    _startEpisodeAutoplay(next);
  }

  void _startEpisodeAutoplay(MovieVideoItem next) {
    _autoplayTimer?.cancel();
    _updateState(() {
      _autoplayNextEpisode = next;
      _autoplaySecondsLeft = MoviePlayerAutoplayNotice.countdown.inSeconds;
    });
    _autoplayTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_autoplaySecondsLeft <= 1) {
        timer.cancel();
        _autoplayTimer = null;
        final pending = _autoplayNextEpisode;
        _cancelEpisodeAutoplay();
        if (pending != null) {
          unawaited(_playEpisode(pending));
        }
        return;
      }
      _updateState(() => _autoplaySecondsLeft -= 1);
    });
  }

  /// 用户点“取消”或主动改播放位置：本集不再自动换集。
  ///
  /// 只在确有倒计时待决时记“本集已取消”：开流时的续播 seek 也走这条路径，
  /// 把它算成取消会让这一集永远不再连播。
  void _cancelEpisodeAutoplay() {
    final hadPending = _autoplayTimer != null || _autoplayNextEpisode != null;
    _autoplayTimer?.cancel();
    _autoplayTimer = null;
    if (!hadPending) {
      return;
    }
    _autoplayDismissed = true;
    if (!mounted || _autoplayNextEpisode == null) {
      return;
    }
    _updateState(() {
      _autoplayNextEpisode = null;
      _autoplaySecondsLeft = 0;
    });
  }

  /// “立即播放”：不等倒计时，直接换到已确定的下一集。
  void _playNextEpisodeNow() {
    final next = _autoplayNextEpisode;
    if (next == null) {
      return;
    }
    _autoplayTimer?.cancel();
    _autoplayTimer = null;
    unawaited(_playEpisode(next));
  }
}

/// 播放进度上报：退出前补一次同步，播放期间由同步服务定时上报。
extension _MoviePlayerPageProgress on _MoviePlayerPageState {
  Duration _effectivePosition() {
    return _streamBaseOffset + _player.state.position;
  }

  Future<void> _syncCurrentProgress({
    bool forceCompleted = false,
    bool allowWhileSeeking = false,
  }) async {
    if (_loadedUrl == null) return;
    if (_isSeeking && !allowWhileSeeking && !forceCompleted) return;
    if (!_initialSeekSettled && !forceCompleted) return;
    final rawPos =
        (_isSeeking && allowWhileSeeking)
            ? _polledPosition.value
            : _effectivePosition();
    final playerDur = _player.state.duration.inSeconds;
    // fMP4 流的 duration 不可靠，优先使用播放计划的时长
    final duration =
        _currentDurationSeconds > 0 ? _currentDurationSeconds : playerDur;
    final position =
        forceCompleted && duration > 0 ? duration : rawPos.inSeconds;
    if (position <= 0 && duration <= 0) return;
    try {
      await _playbackService.updateProgress(
        videoItemId: widget.videoItemId,
        positionSeconds: position,
        durationSeconds: duration,
        completed:
            forceCompleted || isMoviePlaybackCompleted(position, duration),
      );
    } catch (_) {
      devLog('播放进度同步失败');
      _notifyProgressSyncDeferred();
    }
  }

  /// 进度未能同步时非阻断提示一次（同一播放会话限流），播放不中断。
  void _notifyProgressSyncDeferred() {
    if (!mounted || _progressSyncWarned) {
      return;
    }
    _progressSyncWarned = true;
    showMovieFeedback(
      context,
      AppLocalizations.of(context).videoProgressSyncDeferred,
      isError: true,
    );
  }

  void _clearProgressSyncWarning() {
    _progressSyncWarned = false;
  }

  void _startProgressSync(PlaybackPlan plan) {
    _progressSyncService.start(
      videoItemId: widget.videoItemId,
      interval: const Duration(seconds: 20),
      readPositionSeconds: () => _effectivePosition().inSeconds,
      readDurationSeconds: () {
        final playerDuration = _player.state.duration.inSeconds;
        // 与 _syncCurrentProgress 保持一致：fMP4 流的 playerDuration 常为已缓冲长度，
        // 优先使用播放计划总时长避免未看完被误判为 100% 完成。
        return plan.durationSeconds > 0 ? plan.durationSeconds : playerDuration;
      },
      computeCompleted:
          (position, duration) => isMoviePlaybackCompleted(position, duration),
      shouldSkip: () => _isSeeking || !_initialSeekSettled,
      onSyncFailed: _notifyProgressSyncDeferred,
      onSyncSucceeded: _clearProgressSyncWarning,
    );
  }

  Duration _clampSeekTarget(Duration target) {
    final asyncValue = _readPlaybackPlan();
    final planSeconds =
        asyncValue is AsyncData<PlaybackPlan>
            ? asyncValue.value.durationSeconds
            : 0;
    final playerDuration = _player.state.duration;
    final total =
        planSeconds > 0
            ? Duration(seconds: planSeconds)
            : (playerDuration > Duration.zero ? playerDuration : Duration.zero);
    if (target < Duration.zero) {
      return Duration.zero;
    }
    if (total > Duration.zero && target > total) {
      return total;
    }
    return target;
  }

  void _seekRelative(int seconds) {
    // 连续点击 ±10s 时优先基于上次目标位置累加，避免 libmpv 异步更新滞后吞掉连点偏移。
    final base = _isSeeking ? _polledPosition.value : _effectivePosition();
    final target = _clampSeekTarget(base + Duration(seconds: seconds));
    _polledPosition.value = target;
    _isSeeking = true;
    _initialSeekSettled = true;
    _seekToPosition(target);
  }

  /// Seek 策略：
  /// - 非 Web 端（Desktop/Android）：libmpv 原生 seek，先钳制到合法区间再调用
  /// - Web 端 fMP4 流：尝试原生 seek，若失败则重新打开流从目标位置开始
  Future<void> _seekToPosition(Duration target) async {
    final clampedTarget = _clampSeekTarget(target);
    // 用户主动改播放位置说明还想留在这集：片尾倒计时不能被自动换集盖掉这个意图。
    _cancelEpisodeAutoplay();
    final generation = ++_seekGeneration;
    if (!mounted || generation != _seekGeneration) return;
    if (!isWebPlatform) {
      await _player.seek(clampedTarget);
      if (!mounted || generation != _seekGeneration) return;
      _updateState(() => _isSeeking = false);
      return;
    }
    final asyncValue = _readPlaybackPlan();
    PlaybackPlan? plan;
    if (asyncValue is AsyncData<PlaybackPlan>) {
      plan = asyncValue.value;
    }
    if (plan?.streamUrl == null || plan!.streamUrl!.isEmpty) {
      await _player.seek(clampedTarget);
      if (!mounted || generation != _seekGeneration) return;
      _updateState(() => _isSeeking = false);
      return;
    }
    // Web 端 fMP4 流模式：尝试原生 seek，失败则重新打开流
    final targetSeconds = clampMovieSeekSeconds(
      clampedTarget,
      plan.durationSeconds,
    );
    // 服务端转码流起点 > 0 时，直接按目标秒数重开流，避免向相对 0 点的 MSE 媒体元素错误 seek。
    if (_streamBaseOffset > Duration.zero &&
        targetSeconds < _streamBaseOffset.inSeconds) {
      _polledPosition.value = Duration(seconds: targetSeconds);
      _updateState(() {
        _seekStart = targetSeconds;
        _loadedUrl = null;
      });
      final currentPlan = _readPlaybackPlan();
      if (currentPlan is AsyncData<PlaybackPlan>) {
        _openIfNeeded(currentPlan.value);
      } else {
        _updateState(() => _isSeeking = false);
      }
      return;
    }
    final relativeTargetSeconds = (targetSeconds - _streamBaseOffset.inSeconds)
        .clamp(0, targetSeconds);
    final positionBeforeSeek = _player.state.position;
    await _player.seek(Duration(seconds: relativeTargetSeconds));
    // 用「首个位置事件」代替固定 800ms 盲等：拖条的迟滞几乎全花在这段死等上，
    // 流恢复推进通常在几十毫秒内；探测上限仍是 800ms，判定口径不变。
    await _awaitSeekProgress(positionBeforeSeek);
    if (!mounted || generation != _seekGeneration) return;
    final effectiveAfter = _effectivePosition();
    final driftMs =
        (effectiveAfter.inMilliseconds - targetSeconds * 1000).abs();
    if (driftMs < 5000) {
      _polledPosition.value = effectiveAfter;
      _updateState(() {
        _isSeeking = false;
      });
      return;
    }
    // 原生 seek 未生效，重新打开流从目标位置开始
    devLog(
      '[_seekToPosition] 原生 seek 未生效，回退到流重开: targetSeconds=$targetSeconds',
    );
    _polledPosition.value = Duration(seconds: targetSeconds);
    _updateState(() {
      _seekStart = targetSeconds;
      _loadedUrl = null;
    });
    final currentPlan = _readPlaybackPlan();
    if (currentPlan is AsyncData<PlaybackPlan>) {
      _openIfNeeded(currentPlan.value);
    } else {
      _updateState(() => _isSeeking = false);
    }
  }
}

/// 播放器音轨与字幕轨道选择逻辑，自 _MoviePlayerPageState 拆分。
extension _MoviePlayerPageTracks on _MoviePlayerPageState {
  void _switchAudioMode(String mode) {
    if (_audioMode == mode) return;
    // 切换音轨前记录当前真实播放秒数（含 0 秒），重开流后原地续播不跳回旧断点。
    final currentSeconds = _effectivePosition().inSeconds;
    _updateState(() => _audioMode = mode);
    _loadedUrl = null;
    final plan = _readPlaybackPlan();
    if (plan is AsyncData<PlaybackPlan>) {
      _openIfNeeded(plan.value, overrideResumeSeconds: currentSeconds);
    }
  }

  bool _hasAudioControls(PlaybackPlan plan) {
    return plan.hasAudioCache || _availableAudioTracks.isNotEmpty;
  }

  void _pauseBackgroundMusic() {
    final musicState = ref.read(musicCenterControllerProvider).asData?.value;
    if (musicState?.isPlaying == true) {
      ref.read(musicCenterControllerProvider.notifier).setPlaying(false);
    }
  }

  /// 将后端内嵌字幕映射到 libmpv 实际枚举出的字幕轨道。
  ///
  /// 后端 `streamIndex` 是容器全局 0-based 流号，而 libmpv 字幕 ID 为字幕内
  /// 1-based 序号；先按排序后的字幕序号对齐，再辅以语言/标题校验避免错轨。
  SubtitleTrack _resolveEmbeddedSubtitleTrack(
    PlaybackSubtitle sub,
    PlaybackPlan? plan,
  ) {
    final embedded =
        (plan?.subtitles.where((item) => item.isEmbedded).toList() ??
              <PlaybackSubtitle>[])
          ..sort((a, b) => (a.streamIndex ?? 0).compareTo(b.streamIndex ?? 0));
    final ordinal = embedded.indexWhere((item) => item.id == sub.id);
    final ordinalId =
        ordinal >= 0 ? '${ordinal + 1}' : '${sub.streamIndex ?? 1}';
    final subLang = sub.language.trim().toLowerCase();
    final subTitle = sub.label.trim().toLowerCase();

    if (_availableEmbeddedSubtitles.isNotEmpty) {
      final byId =
          _availableEmbeddedSubtitles
              .where((track) => track.id == ordinalId)
              .firstOrNull;
      if (byId != null &&
          (subLang.isEmpty ||
              byId.language == null ||
              byId.language!.trim().toLowerCase() == subLang)) {
        return byId;
      }
      final byMeta =
          _availableEmbeddedSubtitles.where((track) {
            final langMatch =
                subLang.isNotEmpty &&
                track.language?.trim().toLowerCase() == subLang;
            final titleMatch =
                subTitle.isNotEmpty &&
                track.title?.trim().toLowerCase() == subTitle;
            return (langMatch && titleMatch) || titleMatch || langMatch;
          }).firstOrNull;
      if (byMeta != null) {
        return byMeta;
      }
      if (ordinal >= 0 && ordinal < _availableEmbeddedSubtitles.length) {
        return _availableEmbeddedSubtitles[ordinal];
      }
    }
    return SubtitleTrack(ordinalId, sub.label, sub.language);
  }

  List<SubtitleTrack> _embeddedSubtitlesFor(PlaybackPlan plan) {
    final persistedIds =
        plan.subtitles
            .where((subtitle) => subtitle.isEmbedded)
            .map((subtitle) => _resolveEmbeddedSubtitleTrack(subtitle, plan).id)
            .toSet();
    return _availableEmbeddedSubtitles
        .where((track) => !persistedIds.contains(track.id))
        .toList(growable: false);
  }

  void _selectAudioTrack(AudioTrack track) {
    _updateState(() => _activeAudioTrackId = track.id);
    _player.setAudioTrack(track);
    _showTopOsd(
      icon: Icons.audiotrack_rounded,
      label: track.title ?? track.language ?? track.id,
    );
  }

  // ── 画面比例 ──

  String get _currentRatioLabel {
    if (_isFill) return AppLocalizations.of(context).videoFillScreen;
    if (_aspectRatio == null) {
      return AppLocalizations.of(context).videoOriginalAspectRatio;
    }
    if ((_aspectRatio! - 16 / 9).abs() < 0.01) return '16:9';
    if ((_aspectRatio! - 21 / 9).abs() < 0.01) return '21:9';
    if ((_aspectRatio! - 4 / 3).abs() < 0.01) return '4:3';
    return AppLocalizations.of(context).videoOriginalAspectRatio;
  }

  /// 剥离播放器底层错误中的 URL 查询串，防止播放令牌泄露至日志或界面。
  static String _redactSignedUrls(String raw) {
    return raw.replaceAllMapped(
      RegExp(r'(https?://[^\s?]+)\?[^\s"\x27)]+'),
      (match) => '${match.group(1)}?<redacted>',
    );
  }

  void _openIfNeeded(PlaybackPlan plan, {int? overrideResumeSeconds}) {
    _currentDurationSeconds = plan.durationSeconds;
    // 只在首次打开流时应用默认音频模式。切换音轨会把 _loadedUrl 置空，
    // 不能再用它判断“首次加载”，否则用户选择会被立即覆盖回 cached。
    if (!_initialAudioModeResolved) {
      _initialAudioModeResolved = true;
      _audioMode = plan.hasAudioCache ? 'cached' : 'original';
    }
    // 先算清续播/拖拽目标秒数再拼播放 URL：Web 端转码流通过 start 参数由服务端定位，
    // 若先拼 URL 再算 resumeSeconds，Web 端转码续播/切音轨/重试全部退回 00:00。
    final retryResume = _pendingRetryResumeSeconds;
    final isMainItem = plan.videoItemId == widget.videoItemId;
    final resumeSeconds =
        overrideResumeSeconds ??
        retryResume ??
        (widget.fromStart && isMainItem
            ? 0
            : resolveMovieResumeSeconds(
              isMainItem: isMainItem,
              positionSeconds: plan.positionSeconds,
              durationSeconds: plan.durationSeconds,
            ));
    final pendingSeek = _seekStart;
    final streamStartApplied =
        isWebPlatform && plan.streamUrl?.isNotEmpty == true;
    final effectiveStartSeconds =
        pendingSeek ?? (streamStartApplied ? resumeSeconds : 0);

    // Web 端有 streamUrl 时使用转码流，否则使用原始 URL
    final playbackUrl = _resolvePlaybackUrl(
      plan,
      startSeconds: effectiveStartSeconds,
    );
    devLog(
      '[_openIfNeeded] mode=${plan.mode}, '
      'hasStreamUrl=${plan.streamUrl?.isNotEmpty == true}, '
      'audioMode=$_audioMode, '
      'startSeconds=$effectiveStartSeconds, '
      'isWeb=$isWebPlatform',
    );
    if (_loadedUrl == playbackUrl || playbackUrl.isEmpty) return;
    _loadedUrl = playbackUrl;
    _pendingRetryResumeSeconds = null;
    _streamBaseOffset =
        streamStartApplied
            ? Duration(seconds: effectiveStartSeconds)
            : Duration.zero;
    _initialSeekSettled =
        (widget.fromStart && isMainItem) ||
        (resumeSeconds <= 0 && pendingSeek == null) ||
        streamStartApplied;
    if (streamStartApplied && (effectiveStartSeconds > 0 || pendingSeek == 0)) {
      _polledPosition.value = Duration(seconds: effectiveStartSeconds);
    }
    final generation = ++_openGeneration;

    // Web 端遇到远程外部视频且浏览器无法硬解时（后端返回 webFallbackReason），
    // 直接释放既有租约并给出清晰指引，不再挂起无用的 Redis 播放会话。
    if (isWebPlatform &&
        plan.webFallbackReason == 'EXTERNAL_TRANSCODE_UNSUPPORTED') {
      _playbackSessionLease?.dispose();
      _playbackSessionLease = null;
      _updateState(() {
        _isBuffering = false;
        _playbackError = AppLocalizations.of(context).videoExternalWebFallback;
        _showControls = true;
      });
      return;
    }

    // 挂载滑动播放会话心跳租约（每 10 分钟续约，URL 全程不变；退出或切集时自动销毁）。
    // 复用同一播放计划重开流（切音轨/Seek 回退）时保留既有租约，避免提前 DELETE 吊销当前活跃会话。
    final sessionId = plan.playbackSessionId;
    if (sessionId != null && sessionId.isNotEmpty) {
      if (_playbackSessionLease?.sessionId != sessionId) {
        _playbackSessionLease?.dispose();
        _playbackSessionLease = ref
            .read(playbackSessionHeartbeatServiceProvider)
            .attach(
              sessionId,
              isActivelyPlaying: () => mounted && _player.state.playing,
            );
      }
    } else {
      _playbackSessionLease?.dispose();
      _playbackSessionLease = null;
    }

    // 取消上一次的 tracks / playing / error 监听
    _tracksSub?.cancel();
    _playingSub?.cancel();
    _errorSub?.cancel();
    if (_playbackError != null) {
      _updateState(() => _playbackError = null);
    }

    _errorSub = _player.stream.error.listen((message) {
      if (!mounted || generation != _openGeneration) return;
      final trimmed = message.trim();
      if (trimmed.isEmpty) return;
      // 脱敏签名查询参数，严禁将带 token/signature 的完整访问 URL 写入日志或暴露到界面。
      final redacted = _redactSignedUrls(trimmed);
      devLog('[_openIfNeeded] 播放器流错误: $redacted');
      // 令牌/预签名地址过期（401/403）或 libmpv 仅上报 Failed to open 时，
      // 自动刷新一次播放计划原地续播。
      final lower = trimmed.toLowerCase();
      final shouldAutoRefresh =
          lower.contains('403') ||
          lower.contains('401') ||
          lower.contains('forbidden') ||
          lower.contains('unauthorized') ||
          lower.contains('failed to open');
      if (shouldAutoRefresh && !_autoRefreshTriedForCurrentUrl) {
        _autoRefreshTriedForCurrentUrl = true;
        final currentSec = _effectivePosition().inSeconds;
        _pendingRetryResumeSeconds = currentSec > 0 ? currentSec : null;
        _loadedUrl = null;
        _invalidatePlaybackPlan();
        return;
      }
      final l10n = AppLocalizations.of(context);
      final userMessage =
          (lower.contains('failed to open') ||
                  lower.contains('http://') ||
                  lower.contains('https://'))
              ? l10n.videoRequestFailed
              : redacted;
      _updateState(() {
        _isBuffering = false;
        _playbackError = userMessage;
        _showControls = true;
      });
    });

    _playingSub = _player.stream.playing.listen((playing) {
      if (!mounted || generation != _openGeneration) return;
      _playbackSessionLease?.notifyPlayingChanged(playing);
      unawaited(
        PipService.instance().setVideoPlaybackActive(
          active: playing,
          owner: widget.videoItemId,
        ),
      );
      if (playing) {
        _pauseBackgroundMusic();
      }
      if (_isPlaying != playing) {
        _updateState(() => _isPlaying = playing);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || generation != _openGeneration) {
        return;
      }
      _pauseBackgroundMusic();
      try {
        devLog('[_openIfNeeded] 正在打开播放器... resumeSeconds=$resumeSeconds');
        // Web 端不向 Media(start:) 传值：media_kit WebPlayer 会拼接 #t= 并把 position 钳位在 >= start，
        // 既破坏转码 fMP4 时间轴，也会让直连流无法回拖到续播点之前。
        await _player.open(
          Media(
            playbackUrl,
            start:
                !isWebPlatform && resumeSeconds > 0
                    ? Duration(seconds: resumeSeconds)
                    : null,
          ),
          play: true,
        );
        if (!mounted || generation != _openGeneration) {
          return;
        }
        devLog('[_openIfNeeded] 播放器已打开');
        if (mounted && plan.hasAudioCache && isWebPlatform) {
          await _showAudioCacheNotice();
        }
      } catch (e) {
        devLog('[_openIfNeeded] 播放器打开失败: $e');
        if (mounted && generation == _openGeneration) {
          _updateState(() {
            _isBuffering = false;
            _playbackError = userFacingErrorText(e);
            _showControls = true;
          });
        }
        return;
      }
      if (!mounted || generation != _openGeneration) {
        return;
      }
      await _player.setVolume(_volume);
      if (!mounted || generation != _openGeneration) {
        return;
      }
      if (_playbackSpeed != 1.0) {
        await _player.setRate(_playbackSpeed);
        if (!mounted || generation != _openGeneration) {
          return;
        }
      }
      if (!isWebPlatform && _subtitleOffsetSeconds.abs() >= 0.05) {
        await setOmniNestNativePlayerProperty(
          _player,
          'sub-delay',
          _subtitleOffsetSeconds.toStringAsFixed(1),
        );
        if (!mounted || generation != _openGeneration) {
          return;
        }
      }

      // 监听缓冲状态
      _bufferingSub?.cancel();
      _bufferingSub = _player.stream.buffering.listen((buffering) {
        if (!mounted || generation != _openGeneration) return;
        if (buffering && !_isBuffering) {
          // 仅在由非缓冲切入缓冲的瞬间记录播放态，避免连续两次 buffering(true) 覆盖为 false。
          _wasPlayingBeforeBuffering = _player.state.playing;
        } else if (!buffering && _wasPlayingBeforeBuffering) {
          // 缓冲结束且之前正在播放：自动恢复播放
          _wasPlayingBeforeBuffering = false;
          _player.play();
        }
        _updateState(() => _isBuffering = buffering);
      });
      // 轮询缓冲进度 — 暂停时浏览器仍从 ffmpeg HTTP 流接收数据，
      // 但 _player.stream.buffer 不会触发事件，改用定时器轮询 _player.state.buffer
      _bufferPollTimer?.cancel();
      _bufferPollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        if (!_player.state.playing &&
            !_isBuffering &&
            _bufferProgress.value >= 0.999) {
          return;
        }
        final buffer = _streamBaseOffset + _player.state.buffer;
        // fMP4 流的 duration 不可靠，优先使用播放计划的时长
        final durationMs =
            plan.durationSeconds > 0
                ? plan.durationSeconds * 1000
                : _player.state.duration.inMilliseconds;
        if (durationMs > 0) {
          final progress = (buffer.inMilliseconds / durationMs).clamp(0.0, 1.0);
          if ((progress - _bufferProgress.value).abs() > 0.001) {
            _bufferProgress.value = progress;
          }
        }
      });
      // 轮询播放位置 — fMP4 流的 timeupdate 事件频率不足（仅在 fragment 边界触发），
      // 定时器保证进度条平滑更新
      _positionPollTimer?.cancel();
      _positionPollTimer = Timer.periodic(const Duration(milliseconds: 250), (
        _,
      ) {
        if (!mounted || _isSeeking || !_player.state.playing) return;
        final pos = _effectivePosition();
        if (!_initialSeekSettled && pos.inSeconds > 0) {
          _initialSeekSettled = true;
        }
        if (pos > Duration.zero && _autoRefreshTriedForCurrentUrl) {
          // 播放已实际推进，说明新一轮计划有效，恢复后续过期自动续刷额度。
          _autoRefreshTriedForCurrentUrl = false;
        }
        if ((pos - _polledPosition.value).inMilliseconds.abs() > 200) {
          _polledPosition.value = pos;
        }
      });

      // 片尾自动连播：每次开流重挂完成事件监听，旧的随本次开流一起作废。
      _attachEpisodeAutoplay();

      // 显式激活音频和字幕轨道
      _activateTracks();

      // 优先 seek 到用户拖拽目标（pendingSeek，含 0 秒），其次恢复上次播放进度。
      // Web 转码流已在 URL 的 start 参数上完成定位，不能再对 MSE 时间轴 seek。
      if (pendingSeek != null) {
        if (!streamStartApplied) {
          await _player.seek(Duration(seconds: pendingSeek));
          if (!mounted || generation != _openGeneration) {
            return;
          }
        }
        _polledPosition.value = Duration(seconds: pendingSeek);
        _initialSeekSettled = true;
        _updateState(() {
          _isSeeking = false;
        });
        _seekStart = null;
      } else if (isWebPlatform && !streamStartApplied && resumeSeconds > 0) {
        // 原生端 Media(start:) 已交由 libmpv 一步定位，无需二次 seek 触发多余远程 Range 丢弃；
        // Web 非转码直连流不识别 Media(start:)，仍需显式 seek 一次。
        await _player.seek(Duration(seconds: resumeSeconds));
        if (!mounted || generation != _openGeneration) {
          return;
        }
        _polledPosition.value = Duration(seconds: resumeSeconds);
        _initialSeekSettled = true;
      }
      // 不在 open() 刚返回时立即上报进度：原生端 libmpv 初始 start seek 异步完成前
      // position 仍为 0，立刻上报会把服务端续播点清零；交由周期同步与退出同步在落位后上报。
      _startProgressSync(plan);
    });
  }

  /// 解析实际播放 URL：Web 端有 streamUrl 时优先使用服务端转码流
  String _resolvePlaybackUrl(PlaybackPlan plan, {int? startSeconds}) {
    return _playbackService.resolvePlaybackUrl(
      plan,
      useWebStream: isWebPlatform,
      audioMode: _audioMode,
      startSeconds: startSeconds ?? _seekStart ?? 0,
    );
  }

  Future<void> _showAudioCacheNotice() async {
    if (!mounted || _audioNoticeChecked) return;
    _audioNoticeChecked = true;
    final noticeShown = await ref.read(
      videoLocalPreferencesControllerProvider.future,
    );
    if (!mounted) return;
    if (noticeShown) return;
    await ref
        .read(videoLocalPreferencesControllerProvider.notifier)
        .markAudioCacheNoticeShown();
    if (!mounted) return;
    showOmniFeedback(
      context,
      AppLocalizations.of(context).videoCompatibleAudioNotice,
      actionLabel: AppLocalizations.of(context).videoGotIt,
      duration: const Duration(seconds: 3),
    );
  }

  /// 显式选择音频和字幕轨道，确保解码器被激活。
  /// 先读取当前状态，再持续监听后续轨道变化。
  void _activateTracks() {
    _tracksSub?.cancel();
    final current = _player.state.tracks;
    _applyTracks(current);
    _tracksSub = _player.stream.tracks.listen(_applyTracks);
  }

  void _applyTracks(Tracks tracks) {
    if (isWebPlatform || !mounted) {
      return;
    }
    final audioTracks = tracks.audio
        .where((track) => track.id != 'auto' && track.id != 'no')
        .toList(growable: false);
    final subtitleTracks = tracks.subtitle
        .where(
          (track) =>
              track.id != 'auto' &&
              track.id != 'no' &&
              !track.uri &&
              !track.data,
        )
        .toList(growable: false);
    final changed =
        !_sameTrackIds(_availableAudioTracks, audioTracks) ||
        !_sameTrackIds(_availableEmbeddedSubtitles, subtitleTracks);
    if (changed) {
      _updateState(() {
        _availableAudioTracks = audioTracks;
        _availableEmbeddedSubtitles = subtitleTracks;
      });
    }
    if (_activeAudioTrackId == null && audioTracks.isNotEmpty) {
      final initialTrack = audioTracks.firstWhere(
        (track) => track.isDefault == true,
        orElse: () => audioTracks.first,
      );
      _activeAudioTrackId = initialTrack.id;
      _player.setAudioTrack(initialTrack);
    }
  }

  bool _sameTrackIds<T>(List<T> current, List<T> next) {
    if (current.length != next.length) {
      return false;
    }
    for (var index = 0; index < current.length; index++) {
      final currentId = switch (current[index]) {
        AudioTrack track => track.id,
        SubtitleTrack track => track.id,
        _ => '',
      };
      final nextId = switch (next[index]) {
        AudioTrack track => track.id,
        SubtitleTrack track => track.id,
        _ => '',
      };
      if (currentId != nextId) {
        return false;
      }
    }
    return true;
  }
}

/// 播放页的字幕选择、导入与外挂 VTT 渲染（与页面 state 共用同一批字段）。
extension _MoviePlayerSubtitles on _MoviePlayerPageState {
  void _selectSubtitle(PlaybackSubtitle sub) {
    final generation = ++_subtitleGeneration;
    _updateState(() => _activeSubtitleId = sub.id.hashCode);
    if (isWebPlatform) {
      // Web 端：media_kit 的 SubtitleTrack 在 MSE 模式下不生效，
      // 改用自定义 WebVTT 覆盖层。
      // 内嵌字幕已在探测时提取为 WebVTT 存储到 MinIO，url 为 presigned URL。
      if (sub.url != null && sub.url!.isNotEmpty) {
        _fetchAndDisplayWebVTT(sub.url!, generation);
      }
    } else if (sub.isEmbedded) {
      // Desktop/Android：将容器全局 streamIndex 映射到 libmpv 字幕轨道后再切换。
      final plan = _readPlaybackPlan().asData?.value;
      unawaited(
        _player.setSubtitleTrack(_resolveEmbeddedSubtitleTrack(sub, plan)),
      );
    } else if (sub.isExternal) {
      // Desktop/Android 外挂字幕：缺少有效地址时不强解。
      final url = sub.url?.trim();
      if (url == null || url.isEmpty) {
        return;
      }
      unawaited(
        _player.setSubtitleTrack(
          SubtitleTrack.uri(url, title: sub.label, language: sub.language),
        ),
      );
    } else {
      unawaited(_player.setSubtitleTrack(SubtitleTrack.auto()));
    }
    _showTopOsd(icon: Icons.subtitles_rounded, label: sub.label);
  }

  void _selectEmbeddedSubtitle(SubtitleTrack track) {
    final generation = ++_subtitleGeneration;
    _updateState(() => _activeSubtitleId = track.id.hashCode);
    if (track.data) {
      if (isWebPlatform) {
        // 仅在 Web 端解析导入字幕，并经异步解析路径避免大字幕文件阻塞 UI 线程。
        unawaited(() async {
          final cues = await parseSubtitleContentAsync(track.id);
          if (!mounted || generation != _subtitleGeneration) return;
          _displaySubtitleCues(cues, generation);
        }());
      } else {
        unawaited(_player.setSubtitleTrack(track));
      }
      _showTopOsd(
        icon: Icons.subtitles_rounded,
        label:
            track.title ??
            track.language ??
            AppLocalizations.of(context).videoSubtitleTrack,
      );
      return;
    }
    if (!isWebPlatform) {
      unawaited(_player.setSubtitleTrack(track));
    }
    _showTopOsd(
      icon: Icons.subtitles_rounded,
      label:
          track.title ??
          track.language ??
          AppLocalizations.of(context).videoSubtitleTrack,
    );
  }

  Future<void> _importSubtitle() async {
    final l10n = AppLocalizations.of(context);
    try {
      final result = await FilePick.pickFiles(
        allowedExtensions: const ['srt', 'ass', 'ssa', 'vtt'],
      );
      if (result.isEmpty || !mounted) {
        return;
      }
      final file = result.first;
      final fileSize = file.lengthSync() ?? await file.length() ?? 0;
      if (!mounted) {
        return;
      }
      if (fileSize > maxLocalSubtitleBytes) {
        showMovieFeedback(
          context,
          l10n.videoSubtitleFileTooLarge,
          isError: true,
        );
        return;
      }
      final bytes = await file.readBytes();
      if (!mounted) {
        return;
      }
      if (bytes.isEmpty) {
        showMovieFeedback(
          context,
          l10n.videoSubtitleImportFailed,
          isError: true,
        );
        return;
      }
      final content = decodeTextFileBytes(bytes);
      // 整集 ASS 可能上万条 cue，放后台 isolate 解析，别让导入卡住播放画面。
      final cues = await parseSubtitleContentAsync(content);
      if (!mounted) {
        return;
      }
      if (cues.isEmpty) {
        showMovieFeedback(context, l10n.videoSubtitleNoCues, isError: true);
        return;
      }
      final track = SubtitleTrack.data(
        content,
        title: file.name,
        language: inferSubtitleLanguage(file.name),
      );
      if (!mounted) {
        return;
      }
      final generation = ++_subtitleGeneration;
      _updateState(() {
        _importedSubtitle = track;
        _activeSubtitleId = track.id.hashCode;
      });
      if (isWebPlatform) {
        _displaySubtitleCues(cues, generation);
      } else {
        await _player.setSubtitleTrack(track);
      }
      if (mounted) {
        showMovieFeedback(context, l10n.videoSubtitleImportSuccess);
      }
    } on Object catch (error) {
      if (mounted) {
        showMovieFeedback(
          context,
          failureToast(l10n, l10n.videoSubtitleImportFailed, error),
          isError: true,
        );
      }
    }
  }

  void _toggleSubtitleDirect(PlaybackPlan plan) {
    if (_activeSubtitleId != null) {
      _disableSubtitle();
      return;
    }
    if (plan.subtitles.isNotEmpty) {
      _selectSubtitle(plan.subtitles.first);
      return;
    }
    if (_availableEmbeddedSubtitles.isNotEmpty) {
      _selectEmbeddedSubtitle(_availableEmbeddedSubtitles.first);
      return;
    }
    if (_importedSubtitle != null) {
      _selectEmbeddedSubtitle(_importedSubtitle!);
      return;
    }
    _showSubtitlePanel(plan);
  }

  void _disableSubtitle() {
    _subtitleGeneration++;
    _updateState(() {
      _activeSubtitleId = null;
      _subtitleCues = [];
    });
    _activeCueIndex.value = -1;
    _activeSubtitleText.value = '';
    _subtitlePositionSub?.cancel();
    _subtitlePositionSub = null;
    if (_subtitlePolledListener != null) {
      _polledPosition.removeListener(_subtitlePolledListener!);
      _subtitlePolledListener = null;
    }
    if (!isWebPlatform) {
      unawaited(_player.setSubtitleTrack(SubtitleTrack.no()));
    }
    _showTopOsd(
      icon: Icons.subtitles_off_rounded,
      label: AppLocalizations.of(context).videoDisableSubtitles,
    );
  }

  /// 获取 WebVTT 字幕并以自定义覆盖层显示（Web 端专用）
  Future<void> _fetchAndDisplayWebVTT(String url, int generation) async {
    try {
      final subtitleContent = await _playbackService.loadSubtitle(url);
      if (!mounted || generation != _subtitleGeneration) return;
      devLog('字幕内容长度: ${subtitleContent.length}');
      final cues = await parseSubtitleContentAsync(subtitleContent);
      devLog('字幕解析完成: ${cues.length} 条字幕');
      if (!mounted || generation != _subtitleGeneration) return;
      _displaySubtitleCues(cues, generation);
    } catch (error) {
      devLog('WebVTT 获取失败: $error');
      if (!mounted || generation != _subtitleGeneration) return;
      _disableSubtitle();
      showMovieFeedback(
        context,
        AppLocalizations.of(context).videoSubtitleDisplayFailed,
        isError: true,
      );
    }
  }

  void _displaySubtitleCues(List<SubtitleCue> cues, int generation) {
    if (!mounted || generation != _subtitleGeneration) return;
    _subtitlePositionSub?.cancel();
    if (_subtitlePolledListener != null) {
      _polledPosition.removeListener(_subtitlePolledListener!);
      _subtitlePolledListener = null;
    }
    _updateState(() => _subtitleCues = cues);
    _activeCueIndex.value = -1;
    _activeSubtitleText.value = '';
    var lastIndex = -1;
    var lastText = '';
    void syncAt(Duration position) {
      if (!mounted || _subtitleCues.isEmpty) return;
      // 对齐 libmpv sub-delay 语义：正延迟表示字幕延后出现，按 (t - delay) 查表；
      // 负时间直接返回无字幕，避免把 00:00 开头的字幕提前拉伸常显。
      final offsetMs = (_subtitleOffsetSeconds * 1000).round();
      final adjustedMs = position.inMilliseconds - offsetMs;
      final newIndex =
          adjustedMs < 0
              ? -1
              : findActiveSubtitleCueIndex(
                _subtitleCues,
                Duration(milliseconds: adjustedMs),
              );
      if (newIndex != lastIndex) {
        lastIndex = newIndex;
        _activeCueIndex.value = newIndex;
      }
      final newText =
          adjustedMs < 0
              ? ''
              : findActiveSubtitleText(
                _subtitleCues,
                Duration(milliseconds: adjustedMs),
              );
      if (newText != lastText) {
        lastText = newText;
        _activeSubtitleText.value = newText;
      }
    }

    // 同步监听 _polledPosition（含转码流偏移，250ms 平滑刷新）与原生 position 事件。
    _subtitlePolledListener = () => syncAt(_polledPosition.value);
    _polledPosition.addListener(_subtitlePolledListener!);
    _subtitlePositionSub = _player.stream.position.listen((_) {
      syncAt(_effectivePosition());
    });
    syncAt(_effectivePosition());
  }

  void _toggleSubtitle(PlaybackPlan plan) {
    if (_activeSubtitleId != null) {
      _disableSubtitle();
    } else if (plan.subtitles.isNotEmpty) {
      _selectSubtitle(plan.subtitles.first);
    } else if (_availableEmbeddedSubtitles.isNotEmpty) {
      _selectEmbeddedSubtitle(_availableEmbeddedSubtitles.first);
    } else if (_importedSubtitle case final imported?) {
      _selectEmbeddedSubtitle(imported);
    }
  }
}

/// 播放页的音量/静音与全屏切换动作（与页面 state 共用同一批字段）。
extension _MoviePlayerChrome on _MoviePlayerPageState {
  void _toggleMute() {
    _updateState(() {
      if (_isMuted) {
        _volume = _volumeBeforeMute > 0 ? _volumeBeforeMute : 80;
        _isMuted = false;
      } else {
        _volumeBeforeMute = _volume;
        _volume = 0;
        _isMuted = true;
      }
    });
    _volumeListenable.value = _volume;
    unawaited(_player.setVolume(_volume));
    _schedulePersistVolume(_isMuted ? _volumeBeforeMute : _volume, _isMuted);
    _showTopOsd(
      icon: _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
      label: '${_volume.round()}%',
    );
  }

  void _toggleFullscreen() {
    if (isDesktopPlatform) {
      // 桌面全屏走手动全屏统一入口；本页租约仅移动端表达沉浸态。
      _desktopFullscreenToggled =
          !ref.read(windowChromeControllerProvider).isFullscreen;
      unawaited(_windowChromeController.toggleFullscreen());
      return;
    }
    fs.toggleFullscreen();
    // 全屏状态变化后需要重建 UI 以更新图标
    if (mounted) _updateState(() {});
  }

  void _cycleAspectRatio() {
    final options = AspectRatioOption.options(context);
    final currentIndex = options.indexWhere((o) {
      if (o.isFill) return _isFill;
      if (_isFill) return false;
      if (o.ratio == null) return _aspectRatio == null;
      return _aspectRatio == o.ratio;
    });
    final nextIndex = (currentIndex + 1) % options.length;
    final next = options[nextIndex];
    _updateState(() {
      _aspectRatio = next.ratio;
      _isFill = next.isFill;
    });
    _showTopOsd(icon: next.icon, label: next.label);
  }
}
