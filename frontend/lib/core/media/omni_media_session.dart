import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/media/media_test_env_io.dart'
    if (dart.library.js_interop) 'package:omninest/core/media/media_test_env_stub.dart';

/// 共享系统媒体会话的所有者：进程内同一时刻只能由一个音频域持有锁屏卡片与焦点。
enum OmniAudioSessionOwner { none, music, readerTts }

/// 只读值流包装：在不直接暴露第三方 `rxdart` 类型的前提下向适配层与测试提供 `.value` 与 `.listen()`。
class OmniMediaValueStream<T> {
  const OmniMediaValueStream({
    required T Function() readValue,
    required Stream<T> stream,
  }) : _readValue = readValue,
       _stream = stream;

  final T Function() _readValue;
  final Stream<T> _stream;

  T get value => _readValue();

  StreamSubscription<T> listen(
    void Function(T event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
}

/// 跨模块统一的系统媒体控制回调集合。
class OmniMediaSessionCallbacks {
  const OmniMediaSessionCallbacks({
    required this.onPlay,
    required this.onPause,
    required this.onNext,
    required this.onPrevious,
    this.onStop,
    this.onPlayPauseToggle,
    this.onSeek,
    this.onAudioDuck,
    this.onFocusYielded,
  });

  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function()? onStop;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrevious;

  /// 硬件/系统播放暂停切换键触发；未提供时回退调用 [onPlay]。
  final Future<void> Function()? onPlayPauseToggle;

  final Future<void> Function(Duration position)? onSeek;

  /// 音频焦点 duck（压低音量）/恢复。true=压低，false=恢复。
  final Future<void> Function(bool ducked)? onAudioDuck;

  /// 当另一音频域抢占系统焦点时触发，用于平滑暂停自身；缺省时自动调用 [onPause]。
  final Future<void> Function()? onFocusYielded;
}

/// 是否在本平台启用 `audio_service` 系统媒体会话（仅 Android / iOS 非测试进程）。
///
/// `flutter_tester` 下 `defaultTargetPlatform` 默认伪装为 Android，但测试进程缺少
/// 原生通道插件；直接跳过可避免 `audio_service` 内部泄漏迟到的异步异常。
bool get omniMediaSessionSupported =>
    !omniRunningInFlutterTest &&
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// 桌面/Web 端系统媒体键与进程内跨音频域互斥路由器。
///
/// 移动端（Android/iOS）由 [OmniMediaSessionCoordinator] 协调系统音频焦点与锁屏；
/// 桌面与 Web 端通过本桥接表在音乐与阅读器听书之间同步切换硬件媒体键归属并互斥暂停旧域。
abstract final class OmniMediaKeyBridge {
  static final Map<OmniAudioSessionOwner, OmniMediaSessionCallbacks>
  _registered = <OmniAudioSessionOwner, OmniMediaSessionCallbacks>{};
  static OmniAudioSessionOwner _activeOwner = OmniAudioSessionOwner.none;

  /// 当前接收桌面媒体键的目标域（无活跃者时按注册顺序回退音乐）。
  static OmniAudioSessionOwner get activeOwner => _resolveEffectiveOwner();

  /// 注册指定音频域的桌面媒体键回调；[makeActive] 为 true 时立即切为当前目标。
  static void register(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks, {
    bool makeActive = false,
  }) {
    if (owner == OmniAudioSessionOwner.none) {
      return;
    }
    _registered[owner] = callbacks;
    if (makeActive || _activeOwner == OmniAudioSessionOwner.none) {
      _activeOwner = owner;
    }
  }

  /// 激活指定音频域为当前桌面媒体键归属，并在切换域时平滑暂停上一个活跃域（实现桌面/Web 端互斥播放）。
  static Future<void> activateOwner(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks, {
    bool yieldPrevious = true,
  }) async {
    if (owner == OmniAudioSessionOwner.none) {
      return;
    }
    _registered[owner] = callbacks;
    final previousOwner = _activeOwner;
    _activeOwner = owner;
    if (yieldPrevious &&
        previousOwner != OmniAudioSessionOwner.none &&
        previousOwner != owner) {
      final previous = _registered[previousOwner];
      if (previous != null) {
        try {
          await (previous.onFocusYielded ?? previous.onPause)();
        } on Object catch (error) {
          if (kDebugMode) {
            devLog('[OmniMediaKeyBridge] 切换活跃域时暂停旧域($previousOwner)失败: $error');
          }
        }
      }
    }
  }

  /// 切换当前活跃的桌面媒体键目标域。
  static void setActiveOwner(OmniAudioSessionOwner owner) {
    if (owner == OmniAudioSessionOwner.none) {
      _activeOwner =
          _registered.containsKey(OmniAudioSessionOwner.music)
              ? OmniAudioSessionOwner.music
              : (_registered.isNotEmpty
                  ? _registered.keys.first
                  : OmniAudioSessionOwner.none);
      return;
    }
    if (_registered.containsKey(owner)) {
      _activeOwner = owner;
    }
  }

  /// 解绑指定音频域回调；仅当引用完全一致时移除，避免旧会话卸载误删新会话。
  static void unregister(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks,
  ) {
    if (!identical(_registered[owner], callbacks)) {
      return;
    }
    _registered.remove(owner);
    if (_activeOwner == owner) {
      setActiveOwner(OmniAudioSessionOwner.none);
    }
  }

  /// 播放/暂停硬件媒体键：交由当前活跃域按自身状态切换。
  static Future<void> dispatchPlayPauseToggle() async {
    final callbacks = _activeCallbacks();
    if (callbacks == null) {
      return;
    }
    final toggle = callbacks.onPlayPauseToggle;
    if (toggle != null) {
      await toggle();
      return;
    }
    await callbacks.onPlay();
  }

  /// 定向派发硬件媒体键命令。
  static Future<void> dispatch({
    required bool play,
    bool pause = false,
    bool next = false,
    bool previous = false,
    bool stop = false,
  }) async {
    final callbacks = _activeCallbacks();
    if (callbacks == null) {
      return;
    }
    if (stop) {
      await (callbacks.onStop ?? callbacks.onPause)();
    } else if (pause) {
      await callbacks.onPause();
    } else if (next) {
      await callbacks.onNext();
    } else if (previous) {
      await callbacks.onPrevious();
    } else if (play) {
      await callbacks.onPlay();
    }
  }

  /// 应用退出或会话重置前暂停所有已注册音频域，确保音乐与听书朗读都不会残留在后台。
  static Future<void> pauseAll() async {
    final snapshot = List<OmniMediaSessionCallbacks>.of(_registered.values);
    for (final callbacks in snapshot) {
      try {
        await callbacks.onPause();
      } on Object catch (error) {
        if (kDebugMode) {
          devLog('[OmniMediaKeyBridge] 暂停音频域失败: $error');
        }
      }
    }
  }

  static OmniAudioSessionOwner _resolveEffectiveOwner() {
    if (_activeOwner != OmniAudioSessionOwner.none &&
        _registered.containsKey(_activeOwner)) {
      return _activeOwner;
    }
    if (_registered.containsKey(OmniAudioSessionOwner.music)) {
      return OmniAudioSessionOwner.music;
    }
    if (_registered.isNotEmpty) {
      return _registered.keys.first;
    }
    return OmniAudioSessionOwner.none;
  }

  static OmniMediaSessionCallbacks? _activeCallbacks() {
    final owner = _resolveEffectiveOwner();
    if (owner == OmniAudioSessionOwner.none) {
      return null;
    }
    return _registered[owner];
  }

  /// 登出/换号或测试重置时清空全部进程级媒体键注册。
  static void clearAll() {
    _registered.clear();
    _activeOwner = OmniAudioSessionOwner.none;
  }

  /// 仅测试用：重置进程级媒体键注册表，隔离用例间状态。
  @visibleForTesting
  static void resetForTesting() => clearAll();
}

/// 跨模块共享的系统媒体会话协调器（进程内唯一的 `AudioService` 处理器）。
///
/// `audio_service` 规定同一进程只能调用一次 `AudioService.init()`；本协调器负责
/// 懒初始化全局单例，统一承接系统锁屏/通知栏/蓝牙耳机控制、音频焦点打断与拔耳机
/// 自动暂停事件，并在音乐播放（[OmniAudioSessionOwner.music]）与阅读器听书
/// （[OmniAudioSessionOwner.readerTts]）之间平滑交接控制权与音频会话配置。
class OmniMediaSessionCoordinator extends BaseAudioHandler with SeekHandler {
  OmniMediaSessionCoordinator({
    AudioSession? audioSession,
    bool enablePlatformAudioSession = false,
  }) : _audioSession = audioSession,
       _enablePlatformAudioSession = enablePlatformAudioSession;

  static OmniMediaSessionCoordinator? _shared;
  static Future<OmniMediaSessionCoordinator?>? _initFuture;

  /// 已初始化的全局共享协调器（尚未初始化或在不支持平台时返回 null）。
  static OmniMediaSessionCoordinator? get maybeShared => _shared;

  /// 确保进程内全局共享的 `AudioService` 协调器已初始化（严格幂等、防并发重入）。
  static Future<OmniMediaSessionCoordinator?> ensureInitialized() {
    if (!omniMediaSessionSupported) {
      return Future<OmniMediaSessionCoordinator?>.value(null);
    }
    final existing = _shared;
    if (existing != null) {
      return Future<OmniMediaSessionCoordinator?>.value(existing);
    }
    return _initFuture ??= _initializeShared();
  }

  /// 登出或切换账号时清空全局系统媒体会话、撤下锁屏卡片并解绑旧账号回调。
  static Future<void> releaseAllForSessionReset() async {
    OmniMediaKeyBridge.clearAll();
    final shared = _shared;
    if (shared == null) {
      return;
    }
    await shared.resetForSessionChange();
  }

  static Future<OmniMediaSessionCoordinator?> _initializeShared() async {
    try {
      final session = await AudioSession.instance;
      final coordinator = OmniMediaSessionCoordinator(
        audioSession: session,
        enablePlatformAudioSession: true,
      );
      await coordinator._bindAudioSessionStreams(session);
      await AudioService.init(
        builder: () => coordinator,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.omninest.app.audio.playback',
          androidNotificationChannelName: '媒体播放与听书',
          androidNotificationChannelDescription: '音乐后台播放、听书朗读与系统媒体控制',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
      _shared = coordinator;
      return coordinator;
    } on Object {
      _initFuture = null;
      rethrow;
    }
  }

  final AudioSession? _audioSession;
  final bool _enablePlatformAudioSession;
  final Map<OmniAudioSessionOwner, OmniMediaSessionCallbacks> _registered =
      <OmniAudioSessionOwner, OmniMediaSessionCallbacks>{};

  OmniAudioSessionOwner _activeOwner = OmniAudioSessionOwner.none;
  OmniAudioSessionOwner? _configuredAudioOwner;
  OmniAudioSessionOwner? _resumeOwnerAfterInterruption;
  bool _platformFocusActive = false;

  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _becomingNoisySub;

  /// 当前持有锁屏卡片与音频焦点的业务域。
  OmniAudioSessionOwner get activeOwner => _activeOwner;

  /// 指定域是否为当前活跃持有者。
  bool isOwnerActive(OmniAudioSessionOwner owner) => _activeOwner == owner;

  /// 当前平台音频焦点是否处于已激活状态（用于外部焦点打断后的重申请判定）。
  bool get platformFocusActive => _platformFocusActive;

  /// 是否需要向原生平台重新申请音频焦点（仅开启原生音频会话且当前未持有焦点时为 true）。
  bool get needsPlatformFocus =>
      _enablePlatformAudioSession && !_platformFocusActive;

  /// 注册或热更新指定域的命令回调，但不抢占正在运行的其它域焦点。
  void registerOwner(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks,
  ) {
    if (owner == OmniAudioSessionOwner.none) {
      return;
    }
    _registered[owner] = callbacks;
  }

  /// 在无平台通道的独立测试协调器上同步声明初始持有者，避免引入额外微任务切换。
  void claimOwnerSynchronously(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks,
  ) {
    if (owner == OmniAudioSessionOwner.none) {
      return;
    }
    _registered[owner] = callbacks;
    if (_activeOwner == OmniAudioSessionOwner.none &&
        !_enablePlatformAudioSession) {
      _activeOwner = owner;
    }
  }

  /// 注销指定域回调；若它正是当前活跃域则一并安全释放通知栏与焦点。
  Future<void> unregisterOwner(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks, {
    bool clearNotification = true,
  }) async {
    if (!identical(_registered[owner], callbacks)) {
      return;
    }
    _registered.remove(owner);
    if (_activeOwner == owner) {
      await deactivateOwner(owner, clearNotification: clearNotification);
    }
  }

  /// 激活指定音频域为当前唯一持有者，自动平滑暂停上一个持有者并按需申请系统音频焦点。
  ///
  /// [requestFocus] 仅在真实开始发声（playing=true）时置 true；暂停或首屏加载元数据
  /// 时传 false，避免未播放即触发 `AUDIOFOCUS_GAIN` 误打断外部音乐/播客应用。
  Future<void> activateOwner(
    OmniAudioSessionOwner owner,
    OmniMediaSessionCallbacks callbacks, {
    bool requestFocus = true,
  }) async {
    if (owner == OmniAudioSessionOwner.none) {
      return;
    }
    _registered[owner] = callbacks;
    final previousOwner = _activeOwner;
    if (previousOwner != owner) {
      // 先切换活跃归属，再通知旧持有者暂停：防止旧持有者在 onPause 回调里
      // 推送的 paused 状态反过来覆盖新持有者的锁屏通知卡片。
      _activeOwner = owner;
      if (_resumeOwnerAfterInterruption == previousOwner) {
        _resumeOwnerAfterInterruption = null;
      }
      OmniMediaKeyBridge.setActiveOwner(owner);
      final previousCallbacks = _registered[previousOwner];
      if (previousOwner != OmniAudioSessionOwner.none &&
          previousCallbacks != null) {
        try {
          await (previousCallbacks.onFocusYielded ??
              previousCallbacks.onPause)();
        } on Object catch (error) {
          if (kDebugMode) {
            devLog('[OmniMediaSession] 让出旧音频域($previousOwner)焦点失败: $error');
          }
        }
      }
    }
    if (requestFocus) {
      await ensurePlatformFocus(owner);
    }
  }

  /// 确保当前活跃域已持有平台音频焦点（处理外部 App 抢占焦点后的同域恢复播放）。
  Future<void> ensurePlatformFocus(OmniAudioSessionOwner owner) async {
    if (_activeOwner != owner) {
      return;
    }
    await _configurePlatformAudioSession(owner);
  }

  /// 释放指定音频域的控制权；若当前活跃域已切换为其它域，此调用为无害空操作。
  Future<void> deactivateOwner(
    OmniAudioSessionOwner owner, {
    bool clearNotification = true,
  }) async {
    if (_activeOwner != owner) {
      return;
    }
    _activeOwner = OmniAudioSessionOwner.none;
    _platformFocusActive = false;
    if (_resumeOwnerAfterInterruption == owner) {
      _resumeOwnerAfterInterruption = null;
    }
    OmniMediaKeyBridge.setActiveOwner(OmniAudioSessionOwner.none);
    if (clearNotification) {
      playbackState.add(
        PlaybackState(
          controls: const <MediaControl>[],
          processingState: AudioProcessingState.idle,
          playing: false,
        ),
      );
      mediaItem.add(null);
    }
    if (_enablePlatformAudioSession) {
      final session = _audioSession;
      if (session != null) {
        try {
          await session.setActive(false);
        } on Object catch (error) {
          if (kDebugMode) {
            devLog('[OmniMediaSession] 释放音频焦点失败: $error');
          }
        }
      }
    }
  }

  /// 登出/换号时清理所有已注册回调与通知栏卡片，杜绝旧账号锁屏信息与失效 Ref 残留。
  Future<void> resetForSessionChange() async {
    final currentOwner = _activeOwner;
    _registered.clear();
    _resumeOwnerAfterInterruption = null;
    _platformFocusActive = false;
    if (currentOwner != OmniAudioSessionOwner.none) {
      await deactivateOwner(currentOwner, clearNotification: true);
    } else {
      playbackState.add(
        PlaybackState(
          controls: const <MediaControl>[],
          processingState: AudioProcessingState.idle,
          playing: false,
        ),
      );
      mediaItem.add(null);
    }
  }

  /// 仅当 [owner] 仍是当前活跃持有者时更新系统媒体元数据，防止后台旧域串改卡片。
  void updateMediaItemForOwner(OmniAudioSessionOwner owner, MediaItem? item) {
    if (_activeOwner != owner) {
      return;
    }
    mediaItem.add(item);
  }

  /// 仅当 [owner] 仍是当前活跃持有者时更新播放状态与锁屏按钮集合。
  void updatePlaybackStateForOwner(
    OmniAudioSessionOwner owner,
    PlaybackState state,
  ) {
    if (_activeOwner != owner) {
      return;
    }
    playbackState.add(state);
  }

  /// 处理系统音频焦点打断事件（来电、语音助手、导航播报等）。
  Future<void> handleAudioInterruption(AudioInterruptionEvent event) async {
    final owner = _activeOwner;
    final callbacks = _registered[owner];
    if (owner == OmniAudioSessionOwner.none || callbacks == null) {
      return;
    }
    if (event.begin) {
      switch (event.type) {
        case AudioInterruptionType.pause:
          _platformFocusActive = false;
          if (playbackState.value.playing) {
            _resumeOwnerAfterInterruption = owner;
          }
          await callbacks.onPause();
        case AudioInterruptionType.unknown:
          // Android 永久 AUDIOFOCUS_LOSS 或未知打断：只暂停不自动恢复，避免与新播媒体抢声音。
          _platformFocusActive = false;
          _resumeOwnerAfterInterruption = null;
          await callbacks.onPause();
        case AudioInterruptionType.duck:
          await callbacks.onAudioDuck?.call(true);
      }
      return;
    }
    if (event.type == AudioInterruptionType.duck) {
      await callbacks.onAudioDuck?.call(false);
      return;
    }
    // 仅在系统明确通知临时 pause 打断结束且允许恢复时续播（过滤 iOS shouldResume=false 产生的 unknown）。
    final resumeOwner = _resumeOwnerAfterInterruption;
    _resumeOwnerAfterInterruption = null;
    if (event.type == AudioInterruptionType.pause &&
        resumeOwner != null &&
        resumeOwner == _activeOwner) {
      await callbacks.onPlay();
    }
  }

  /// 处理音频输出设备断开（拔出耳机 / 蓝牙断开）：立即暂停当前活跃音频域。
  Future<void> handleBecomingNoisy() async {
    _resumeOwnerAfterInterruption = null;
    _platformFocusActive = false;
    final callbacks = _activeCallbacks();
    if (callbacks == null) {
      return;
    }
    await callbacks.onPause();
  }

  Future<void> _bindAudioSessionStreams(AudioSession session) async {
    await _interruptionSub?.cancel();
    await _becomingNoisySub?.cancel();
    _interruptionSub = session.interruptionEventStream.listen((event) {
      unawaited(handleAudioInterruption(event));
    });
    _becomingNoisySub = session.becomingNoisyEventStream.listen((_) {
      unawaited(handleBecomingNoisy());
    });
  }

  Future<void> _configurePlatformAudioSession(
    OmniAudioSessionOwner owner,
  ) async {
    if (!_enablePlatformAudioSession) {
      return;
    }
    final session = _audioSession;
    if (session == null) {
      return;
    }
    try {
      if (_configuredAudioOwner != owner) {
        final config =
            owner == OmniAudioSessionOwner.readerTts
                ? const AudioSessionConfiguration.speech()
                : const AudioSessionConfiguration.music();
        await session.configure(config);
        _configuredAudioOwner = owner;
      }
      if (!_platformFocusActive) {
        await session.setActive(true);
        _platformFocusActive = true;
      }
      // Android TextToSpeech 由系统引擎进程发声而非宿主 UID：Android 8+ 需触发一次
      // 静默 AudioTrack 才能让系统将蓝牙/线控 MEDIA_BUTTON 路由至 OmniNest。
      if (owner == OmniAudioSessionOwner.readerTts &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android) {
        await AudioService.androidForceEnableMediaButtons();
      }
    } on Object catch (error) {
      if (kDebugMode) {
        devLog('[OmniMediaSession] 配置系统音频会话($owner)失败: $error');
      }
    }
  }

  OmniMediaSessionCallbacks? _activeCallbacks({bool fallbackToMusic = false}) {
    if (_activeOwner != OmniAudioSessionOwner.none) {
      return _registered[_activeOwner];
    }
    if (fallbackToMusic) {
      return _registered[OmniAudioSessionOwner.music];
    }
    return null;
  }

  @override
  Future<void> play() async {
    final callbacks = _activeCallbacks(fallbackToMusic: true);
    if (callbacks == null) {
      return;
    }
    await callbacks.onPlay();
  }

  @override
  Future<void> pause() async {
    _resumeOwnerAfterInterruption = null;
    final callbacks = _activeCallbacks();
    if (callbacks == null) {
      return;
    }
    await callbacks.onPause();
  }

  @override
  Future<void> stop() async {
    _resumeOwnerAfterInterruption = null;
    final owner = _activeOwner;
    final callbacks = _activeCallbacks();
    if (callbacks != null) {
      await (callbacks.onStop ?? callbacks.onPause)();
    }
    if (owner != OmniAudioSessionOwner.none) {
      await deactivateOwner(owner);
    }
  }

  @override
  Future<void> skipToNext() async {
    final callbacks = _activeCallbacks();
    if (callbacks == null) {
      return;
    }
    await callbacks.onNext();
  }

  @override
  Future<void> skipToPrevious() async {
    final callbacks = _activeCallbacks();
    if (callbacks == null) {
      return;
    }
    await callbacks.onPrevious();
  }

  @override
  Future<void> seek(Duration position) async {
    final callbacks = _activeCallbacks();
    final onSeek = callbacks?.onSeek;
    if (onSeek == null) {
      return;
    }
    await onSeek(position);
  }

  /// 释放内部流订阅（仅测试或手工创建的独立协调器需要）。
  Future<void> disposeSubscriptions() async {
    await _interruptionSub?.cancel();
    await _becomingNoisySub?.cancel();
    _interruptionSub = null;
    _becomingNoisySub = null;
  }
}
