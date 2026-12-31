import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/media/omni_media_session.dart';
import 'package:omninest/features/music/application/music_cover_artwork.dart';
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

  OmniMediaSessionCallbacks toOmniCallbacks({
    Future<void> Function()? onFocusYielded,
  }) => OmniMediaSessionCallbacks(
    onPlay: onPlay,
    onPause: onPause,
    onNext: onNext,
    onPrevious: onPrevious,
    onPlayPauseToggle: onPlayPauseToggle,
    onSeek: onSeek,
    onAudioDuck: onAudioDuck,
    onFocusYielded: onFocusYielded ?? onPause,
  );
}

/// 音乐系统媒体会话适配层：委托共享 [OmniMediaSessionCoordinator] 推送锁屏元数据与控制。
///
/// 进程内仅允许调用一次 `AudioService.init()`；共享协调器确保音乐与阅读器听书
/// 共用同一系统媒体会话，并在互相启动时平滑交接焦点而互不覆写卡片。
class MusicMediaSessionHandler {
  MusicMediaSessionHandler({
    required MusicMediaCommandCallbacks callbacks,
    Future<Uri?> Function(String url)? artResolver,
    OmniMediaSessionCoordinator? coordinator,
  }) : _callbacks = callbacks,
       _artResolver = artResolver ?? resolveMusicCoverFileUri,
       _coordinator = coordinator ?? OmniMediaSessionCoordinator(),
       _ownsPrivateCoordinator = coordinator == null {
    _omniCallbacks = _buildOmniCallbacks(callbacks);
    if (_ownsPrivateCoordinator) {
      _coordinator.claimOwnerSynchronously(
        OmniAudioSessionOwner.music,
        _omniCallbacks,
      );
    } else {
      _coordinator.registerOwner(OmniAudioSessionOwner.music, _omniCallbacks);
    }
  }

  MusicMediaCommandCallbacks _callbacks;
  late OmniMediaSessionCallbacks _omniCallbacks;
  final Future<Uri?> Function(String url) _artResolver;
  final OmniMediaSessionCoordinator _coordinator;
  final bool _ownsPrivateCoordinator;

  /// 封面地址 → 已落盘的文件地址；解析完成前为 null，避免把系统取不到的地址下发。
  final Map<String, Uri?> _artFileUris = <String, Uri?>{};

  /// 正在解析的封面地址，防止进度流按秒重入时并发重复下载。
  final Set<String> _artInFlight = <String>{};

  MusicTrack? _lastTrack;
  Duration _lastDuration = Duration.zero;
  String? _lastEmittedTrackId;
  Uri? _lastEmittedArtUri;
  int _updateSeq = 0;

  /// 封面解析结果按曲目累积，超出上限按插入序淘汰。
  static const int _artUriLimit = 64;

  /// 共享协调器对外暴露的媒体项只读值流（供测试与外部监听）。
  OmniMediaValueStream<MediaItem?> get mediaItem =>
      OmniMediaValueStream<MediaItem?>(
        readValue: () => _coordinator.mediaItem.value,
        stream: _coordinator.mediaItem,
      );

  /// 共享协调器对外暴露的播放状态只读值流（供测试与外部监听）。
  OmniMediaValueStream<PlaybackState> get playbackState =>
      OmniMediaValueStream<PlaybackState>(
        readValue: () => _coordinator.playbackState.value,
        stream: _coordinator.playbackState,
      );

  OmniMediaSessionCallbacks _buildOmniCallbacks(
    MusicMediaCommandCallbacks callbacks,
  ) {
    return callbacks.toOmniCallbacks(
      onFocusYielded: () async {
        // 让出焦点给听书后必须失效上次推送记录，确保后续切回同一首歌时强制重投锁屏元数据。
        _invalidateEmittedMetadata();
        await callbacks.onPause();
      },
    );
  }

  void _invalidateEmittedMetadata() {
    _lastEmittedTrackId = null;
    _lastEmittedArtUri = null;
  }

  /// 切换账号后热更新命令回调，避免系统锁屏/耳机按键调用已销毁的旧会话 ref。
  void updateCallbacks(MusicMediaCommandCallbacks callbacks) {
    _callbacks = callbacks;
    _omniCallbacks = _buildOmniCallbacks(callbacks);
    _coordinator.registerOwner(OmniAudioSessionOwner.music, _omniCallbacks);
  }

  /// 播放会话销毁或登出时解绑本会话回调并清理缓存；仅当仍是当前绑定回调时生效。
  Future<void> release(MusicMediaCommandCallbacks callbacks) async {
    if (!identical(_callbacks, callbacks)) {
      return;
    }
    _artFileUris.clear();
    _artInFlight.clear();
    _lastTrack = null;
    _lastDuration = Duration.zero;
    _invalidateEmittedMetadata();
    await _coordinator.unregisterOwner(
      OmniAudioSessionOwner.music,
      _omniCallbacks,
      clearNotification: true,
    );
  }

  /// 登出/换号时清空本地封面地址缓存与曲目快照，避免跨账号串味。
  void clearAccountCache() {
    _artFileUris.clear();
    _artInFlight.clear();
    _lastTrack = null;
    _lastDuration = Duration.zero;
    _invalidateEmittedMetadata();
  }

  /// 系统媒体卡片元数据（标题/艺人/专辑/封面/时长）。
  Future<void> updateNowPlaying({
    required MusicTrack? track,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) async {
    final seq = ++_updateSeq;
    final wasActive = _coordinator.isOwnerActive(OmniAudioSessionOwner.music);

    if (playing) {
      if (!wasActive) {
        await _coordinator.activateOwner(
          OmniAudioSessionOwner.music,
          _omniCallbacks,
          requestFocus: true,
        );
      } else if (_coordinator.needsPlatformFocus) {
        // 外部 App 抢占焦点后同域重播，必须重新向系统申请音频焦点。
        await _coordinator.ensurePlatformFocus(OmniAudioSessionOwner.music);
      }
    } else if (_coordinator.activeOwner == OmniAudioSessionOwner.readerTts) {
      // 听书朗读正在占用系统媒体会话时，音乐侧暂停/空闲心跳不得覆盖听书通知卡片。
      return;
    } else if ((track != null || _ownsPrivateCoordinator) &&
        _coordinator.activeOwner == OmniAudioSessionOwner.none) {
      // 暂停/初始加载展示卡片时不主动申请 OS 音频焦点，避免打开 App 误暂停其它应用音乐。
      await _coordinator.activateOwner(
        OmniAudioSessionOwner.music,
        _omniCallbacks,
        requestFocus: false,
      );
    }

    if (seq != _updateSeq ||
        !_coordinator.isOwnerActive(OmniAudioSessionOwner.music)) {
      return;
    }

    if (!wasActive) {
      _invalidateEmittedMetadata();
    }

    if (track != null) {
      final resolvedArt = _artUri(track.listCoverUrl);
      final expectedId = _mediaItemIdFor(track);
      final currentCardId = _coordinator.mediaItem.value?.id;
      if (_lastEmittedTrackId != track.id ||
          _lastEmittedArtUri != resolvedArt ||
          currentCardId != expectedId) {
        _emitMediaItem(track, duration, artUri: resolvedArt);
      } else {
        _lastTrack = track;
        _lastDuration = duration;
      }
    }
    // 构造全新的 PlaybackState，避免 copyWith 残留上一域（阅读器 TTS）的 queueIndex/speed。
    _coordinator.updatePlaybackStateForOwner(
      OmniAudioSessionOwner.music,
      PlaybackState(
        controls:
            track == null
                ? const <MediaControl>[]
                : <MediaControl>[
                  MediaControl.skipToPrevious,
                  playing ? MediaControl.pause : MediaControl.play,
                  MediaControl.skipToNext,
                ],
        androidCompactActionIndices:
            track == null ? null : const <int>[0, 1, 2],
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

  static String _mediaItemIdFor(MusicTrack track) =>
      track.id.startsWith('online:') || track.id.startsWith('local:')
          ? track.id
          : 'local:${track.id}';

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
    _coordinator.updateMediaItemForOwner(
      OmniAudioSessionOwner.music,
      MediaItem(
        id: _mediaItemIdFor(track),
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
      // 解析完成时可能已经切歌：只在仍是同一封面来源且音乐仍持有会话时补投。
      if (track != null &&
          track.listCoverUrl?.trim() == url &&
          _coordinator.isOwnerActive(OmniAudioSessionOwner.music)) {
        _emitMediaItem(track, _lastDuration);
      }
    } on Object catch (error) {
      // 封面取不到不得影响播放控制与元数据，也不得把异常抛回进度流。
      devLog('音乐系统媒体封面解析失败: ${error.runtimeType}');
    } finally {
      _artInFlight.remove(url);
    }
  }

  Future<void> play() async {
    await _callbacks.onPlay();
  }

  Future<void> pause() async {
    await _callbacks.onPause();
  }

  Future<void> skipToNext() async {
    await _callbacks.onNext();
  }

  Future<void> skipToPrevious() async {
    await _callbacks.onPrevious();
  }

  Future<void> seek(Duration position) async {
    await _callbacks.onSeek(position);
  }
}

/// 全局音乐会话适配实例，与共享 [OmniMediaSessionCoordinator] 绑定。
MusicMediaSessionHandler? _activeHandler;

/// 登出/换号时清空全局音乐媒体会话缓存。
void resetMusicMediaSessionForAccountChange() {
  _activeHandler?.clearAccountCache();
}

/// 是否在本平台启用 audio_service 媒体会话（仅 Android/iOS 非测试环境）。
bool get musicMediaSessionSupported => omniMediaSessionSupported;

/// 初始化系统媒体会话：委托进程唯一的 [OmniMediaSessionCoordinator]。
///
/// 幂等：重复调用返回既有实例并热更新音乐回调，不会抢占正在运行的阅读器听书会话。
Future<MusicMediaSessionHandler?> ensureMusicMediaSession(
  MusicMediaCommandCallbacks callbacks,
) async {
  if (!musicMediaSessionSupported) {
    return null;
  }
  final coordinator = await OmniMediaSessionCoordinator.ensureInitialized();
  if (coordinator == null) {
    return null;
  }
  final existing = _activeHandler;
  if (existing != null) {
    existing.updateCallbacks(callbacks);
    return existing;
  }
  final handler = MusicMediaSessionHandler(
    callbacks: callbacks,
    coordinator: coordinator,
  );
  _activeHandler = handler;
  return handler;
}

/// 桌面媒体键桥（音乐侧兼容入口）：内部统一委托 [OmniMediaKeyBridge]。
abstract final class MusicMediaKeyBridge {
  static final Expando<OmniMediaSessionCallbacks> _mappedCallbacks =
      Expando<OmniMediaSessionCallbacks>('musicMediaKeyCallbacks');

  /// 由音乐播放会话层注册命令回调。
  static void register(MusicMediaCommandCallbacks callbacks) {
    final mapped = _mappedCallbacks[callbacks] ?? callbacks.toOmniCallbacks();
    _mappedCallbacks[callbacks] = mapped;
    OmniMediaKeyBridge.register(OmniAudioSessionOwner.music, mapped);
  }

  /// 音乐开始真实播放时同步将桌面/Web 活跃音频域切回音乐并暂停正在朗读的听书。
  static void notifyPlaying(MusicMediaCommandCallbacks callbacks) {
    final mapped = _mappedCallbacks[callbacks] ?? callbacks.toOmniCallbacks();
    _mappedCallbacks[callbacks] = mapped;
    unawaited(
      OmniMediaKeyBridge.activateOwner(OmniAudioSessionOwner.music, mapped),
    );
  }

  /// 会话销毁时解绑；只在仍持有同一份命令对象时清空，避免误删新会话。
  static void unregister(MusicMediaCommandCallbacks callbacks) {
    final mapped = _mappedCallbacks[callbacks];
    if (mapped == null) {
      return;
    }
    OmniMediaKeyBridge.unregister(OmniAudioSessionOwner.music, mapped);
  }

  /// 播放/暂停媒体键：交由当前活跃音频域按状态切换。
  static Future<void> dispatchPlayPauseToggle() =>
      OmniMediaKeyBridge.dispatchPlayPauseToggle();

  static Future<void> dispatch({
    required bool play,
    bool pause = false,
    bool next = false,
    bool previous = false,
  }) => OmniMediaKeyBridge.dispatch(
    play: play,
    pause: pause,
    next: next,
    previous: previous,
  );
}
