import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/features/music/application/music_cover_artwork.dart';
import 'package:omninest/features/music/application/music_test_env_io.dart'
    if (dart.library.js_interop) 'package:omninest/features/music/application/music_test_env_stub.dart';
import 'package:omninest/features/music/domain/music_models.dart';

/// 播放系统命令回调：由音乐播放会话层注入，转接 MusicCenter 命令。
class MusicMediaCommandCallbacks {
  const MusicMediaCommandCallbacks({
    required this.onPlay,
    required this.onPause,
    required this.onNext,
    required this.onPrevious,
    required this.onPlayPauseToggle,
    required this.onSeek,
    this.onAudioDuck,
  });

  final Future<void> Function() onPlay;
  final Future<void> Function() onPause;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrevious;

  /// 播放/暂停媒体键触发的状态切换，实现方按当前播放状态选择播放或暂停。
  final Future<void> Function() onPlayPauseToggle;

  final Future<void> Function(Duration position) onSeek;

  /// 音频焦点 duck（压低音量）/结束 duck（恢复）。true=压低，false=恢复。
  final Future<void> Function(bool ducked)? onAudioDuck;
}

/// 音乐系统媒体会话处理：Android/iOS 通知栏媒体卡片与系统媒体键的统一出口。
///
/// playbackState/position 由 soloud 事件经播放会话层驱动；metadata 来自当前曲。
class MusicMediaSessionHandler extends BaseAudioHandler with SeekHandler {
  MusicMediaSessionHandler({
    required MusicMediaCommandCallbacks callbacks,
    Future<Uri?> Function(String url)? artResolver,
  }) : _callbacks = callbacks,
       _artResolver = artResolver ?? resolveMusicCoverFileUri;

  MusicMediaCommandCallbacks _callbacks;
  final Future<Uri?> Function(String url) _artResolver;

  /// 封面地址 → 已落盘的文件地址；解析完成前为 null，避免把系统取不到的地址下发。
  final Map<String, Uri?> _artFileUris = <String, Uri?>{};

  /// 正在解析的封面地址，防止进度流按秒重入时并发重复下载。
  final Set<String> _artInFlight = <String>{};

  MusicTrack? _lastTrack;
  Duration _lastDuration = Duration.zero;
  String? _lastEmittedTrackId;
  Uri? _lastEmittedArtUri;

  /// 封面解析结果按曲目累积，超出上限按插入序淘汰。
  static const int _artUriLimit = 64;

  /// 切换账号后热更新命令回调，避免系统锁屏/耳机按键调用已销毁的旧会话 ref。
  void updateCallbacks(MusicMediaCommandCallbacks callbacks) {
    _callbacks = callbacks;
  }

  /// 系统媒体卡片元数据（标题/艺人/专辑/封面/时长）。
  Future<void> updateNowPlaying({
    required MusicTrack? track,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) async {
    if (track != null) {
      final resolvedArt = _artUri(track.listCoverUrl);
      if (_lastEmittedTrackId != track.id ||
          _lastEmittedArtUri != resolvedArt) {
        _emitMediaItem(track, duration, artUri: resolvedArt);
      } else {
        _lastTrack = track;
        _lastDuration = duration;
      }
    }
    playbackState.add(
      playbackState.value.copyWith(
        processingState:
            track == null
                ? AudioProcessingState.idle
                : AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
        bufferedPosition: duration,
        speed: 1.0,
        systemActions: const <MediaAction>{MediaAction.seek},
      ),
    );
  }

  void _emitMediaItem(
    MusicTrack track,
    Duration fallbackDuration, {
    Uri? artUri,
  }) {
    _lastTrack = track;
    _lastDuration = fallbackDuration;
    final resolvedArt = artUri ?? _artUri(track.listCoverUrl);
    _lastEmittedTrackId = track.id;
    _lastEmittedArtUri = resolvedArt;
    final itemId =
        track.id.startsWith('online:') || track.id.startsWith('local:')
            ? track.id
            : 'local:${track.id}';
    mediaItem.add(
      MediaItem(
        id: itemId,
        album: track.albumTitle,
        title: track.title,
        artist: track.artistName,
        duration:
            track.durationSeconds != null
                ? Duration(seconds: track.durationSeconds!)
                : (fallbackDuration > Duration.zero ? fallbackDuration : null),
        artUri: resolvedArt,
      ),
    );
  }

  Uri? _artUri(String? coverUrl) {
    final url = coverUrl?.trim();
    if (url == null || url.isEmpty) {
      return null;
    }
    final resolved = _artFileUris[url];
    if (resolved != null) {
      return resolved;
    }
    if (!_artInFlight.contains(url)) {
      _artInFlight.add(url);
      unawaited(_resolveArt(url));
    }
    return null;
  }

  Future<void> _resolveArt(String url) async {
    try {
      final uri = await _artResolver(url);
      if (uri == null) {
        return;
      }
      if (_artFileUris.length >= _artUriLimit) {
        _artFileUris.remove(_artFileUris.keys.first);
      }
      _artFileUris[url] = uri;
      final track = _lastTrack;
      // 解析完成时可能已经切歌：只在仍是同一封面来源时补投，避免旧封面覆盖新曲目。
      if (track != null && track.listCoverUrl?.trim() == url) {
        _emitMediaItem(track, _lastDuration);
      }
    } on Object catch (error) {
      // 封面取不到不得影响播放控制与元数据，也不得把异常抛回进度流。
      devLog('音乐系统媒体封面解析失败: ${error.runtimeType}');
    } finally {
      _artInFlight.remove(url);
    }
  }

  @override
  Future<void> play() async {
    await _callbacks.onPlay();
  }

  @override
  Future<void> pause() async {
    await _callbacks.onPause();
  }

  @override
  Future<void> skipToNext() async {
    await _callbacks.onNext();
  }

  @override
  Future<void> skipToPrevious() async {
    await _callbacks.onPrevious();
  }

  @override
  Future<void> seek(Duration position) async {
    await _callbacks.onSeek(position);
  }
}

/// 全局会话实例，由初始化流程创建，播放会话层与系统命令共享。
MusicMediaSessionHandler? _activeHandler;

StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
StreamSubscription<void>? _becomingNoisySub;
bool _resumeAfterInterruption = false;

/// 是否在本平台启用 audio_service 媒体会话（仅 Android/iOS）。
///
/// flutter_tester 下 defaultTargetPlatform 伪装为 Android，但测试环境没有
/// 平台通道插件：audio_service 初始化必然失败，并在 cache_manager 内部
/// 泄漏迟到的未处理异步错误，把随机测试判失败，因此测试环境直接视为不支持。
bool get musicMediaSessionSupported =>
    !musicRunningInFlutterTest &&
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<void> _bindAudioFocus(
  AudioSession session,
  MusicMediaCommandCallbacks callbacks,
) async {
  await session.setActive(true);
  await _interruptionSub?.cancel();
  await _becomingNoisySub?.cancel();
  _interruptionSub = session.interruptionEventStream.listen((event) async {
    if (event.begin) {
      switch (event.type) {
        case AudioInterruptionType.pause:
        case AudioInterruptionType.unknown:
          _resumeAfterInterruption = true;
          await callbacks.onPause();
        case AudioInterruptionType.duck:
          await callbacks.onAudioDuck?.call(true);
      }
      return;
    }
    if (event.type == AudioInterruptionType.duck) {
      await callbacks.onAudioDuck?.call(false);
    }
    if (_resumeAfterInterruption) {
      _resumeAfterInterruption = false;
      await callbacks.onPlay();
    }
  });
  _becomingNoisySub = session.becomingNoisyEventStream.listen((_) {
    _resumeAfterInterruption = false;
    unawaited(callbacks.onPause());
  });
}

/// 初始化系统媒体会话：音频焦点（audio_session）+ 通知栏媒体卡片（audio_service）。
///
/// 幂等：重复调用返回既有实例。
Future<MusicMediaSessionHandler?> ensureMusicMediaSession(
  MusicMediaCommandCallbacks callbacks,
) async {
  if (!musicMediaSessionSupported) {
    return null;
  }
  final existing = _activeHandler;
  if (existing != null) {
    existing.updateCallbacks(callbacks);
    final session = await AudioSession.instance;
    await _bindAudioFocus(session, callbacks);
    return existing;
  }
  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  await _bindAudioFocus(session, callbacks);
  final handler = MusicMediaSessionHandler(callbacks: callbacks);
  await AudioService.init(
    builder: () => handler,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.omninest.app.audio.playback',
      androidNotificationChannelName: '音乐播放',
      androidNotificationChannelDescription: '音乐后台播放与媒体控制',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  _activeHandler = handler;
  return handler;
}

/// 桌面媒体键桥：桌面热键服务（系统级媒体键）转接音乐命令。
abstract final class MusicMediaKeyBridge {
  static MusicMediaCommandCallbacks? _callbacks;

  /// 由音乐播放会话层注册命令回调。
  static void register(MusicMediaCommandCallbacks callbacks) {
    _callbacks = callbacks;
  }

  /// 会话销毁时解绑；只在仍持有同一份命令对象时清空，避免误删新会话。
  static void unregister(MusicMediaCommandCallbacks callbacks) {
    if (identical(_callbacks, callbacks)) {
      _callbacks = null;
    }
  }

  /// 播放/暂停媒体键：按当前播放状态切换，不做固定的单向下发。
  static Future<void> dispatchPlayPauseToggle() async {
    final callbacks = _callbacks;
    if (callbacks == null) {
      return;
    }
    await callbacks.onPlayPauseToggle();
  }

  static Future<void> dispatch({
    required bool play,
    bool pause = false,
    bool next = false,
    bool previous = false,
  }) async {
    final callbacks = _callbacks;
    if (callbacks == null) {
      return;
    }
    if (pause) {
      await callbacks.onPause();
    } else if (next) {
      await callbacks.onNext();
    } else if (previous) {
      await callbacks.onPrevious();
    } else if (play) {
      await callbacks.onPlay();
    }
  }
}
