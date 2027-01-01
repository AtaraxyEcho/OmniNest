import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show VoidCallback, kDebugMode;
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:omninest/core/media/omni_soloud_engine.dart';
import 'package:omninest/features/reader/application/reader_tts_clip_player.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 原生端（Windows / Android / iOS / macOS / Linux）内存音频片段播放器。
///
/// 复用全局 [SoLoud.instance] 并通过 `loadMem` 直接从内存解码播放 MP3，
/// 零临时文件、零 GPU 纹理分配、句间切换延迟 <5ms；销毁时仅卸载自身 [AudioSource]，
/// 绝不调用 `SoLoud.deinit()` 影响音乐模块共享引擎。
class NativeReaderTtsAudioClipPlayer implements ReaderTtsAudioClipPlayer {
  NativeReaderTtsAudioClipPlayer([SoLoud? soLoud])
    : _soLoud = soLoud ?? SoLoud.instance;

  final SoLoud _soLoud;
  AudioSource? _activeSource;
  SoundHandle? _activeHandle;
  StreamSubscription<StreamSoundEvent>? _eventSub;
  Timer? _completionFallbackTimer;
  int _playEpoch = 0;
  int _clipSequence = 0;
  bool _disposed = false;

  Future<void> _ensureInitialized() => ensureOmniSoLoudInitialized(_soLoud);

  @override
  Future<void> playBytes(
    Uint8List bytes, {
    required String contentType,
    required VoidCallback onCompleted,
    void Function(Object error)? onError,
  }) async {
    if (_disposed || bytes.isEmpty) return;
    final epoch = ++_playEpoch;
    await _stopActiveInternal();
    if (_disposed || epoch != _playEpoch) return;

    await _ensureInitialized();
    if (_disposed || epoch != _playEpoch) return;

    final ext = _extensionFor(contentType);
    final source = await _soLoud.loadMem(
      'reader_tts_${++_clipSequence}.$ext',
      bytes,
      mode: LoadMode.memory,
    );
    if (_disposed || epoch != _playEpoch) {
      unawaited(_safeDisposeSource(source));
      return;
    }

    late final SoundHandle handle;
    try {
      handle = _soLoud.play(source, volume: 1.0, paused: false);
      _soLoud.setProtectVoice(handle, true);
    } on Object {
      unawaited(_safeDisposeSource(source));
      rethrow;
    }
    _activeSource = source;
    _activeHandle = handle;

    var completed = false;
    void notifyCompleteOnce() {
      if (completed || _disposed || epoch != _playEpoch) return;
      completed = true;
      _completionFallbackTimer?.cancel();
      _completionFallbackTimer = null;
      final sub = _eventSub;
      _eventSub = null;
      if (sub != null) unawaited(sub.cancel());
      final finishedSource = _activeSource;
      _activeSource = null;
      _activeHandle = null;
      if (finishedSource != null) {
        unawaited(_safeDisposeSource(finishedSource));
      }
      onCompleted();
    }

    _eventSub = source.soundEvents.listen((event) {
      if (event.event == SoundEventType.handleIsNoMoreValid &&
          event.handle == handle) {
        notifyCompleteOnce();
      }
    });

    // 兜底轮询：少数解码流在句柄自然释放时事件可能滞后，每 80ms 校验句柄有效性确保不卡句。
    _completionFallbackTimer = Timer.periodic(
      const Duration(milliseconds: 80),
      (timer) {
        if (completed || _disposed || epoch != _playEpoch) {
          timer.cancel();
          return;
        }
        if (!_soLoud.isInitialized) {
          timer.cancel();
          return;
        }
        if (!_soLoud.getIsValidVoiceHandle(handle)) {
          timer.cancel();
          notifyCompleteOnce();
        }
      },
    );
  }

  @override
  Future<void> stop() async {
    _playEpoch++;
    await _stopActiveInternal();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _playEpoch++;
    await _stopActiveInternal();
  }

  Future<void> _stopActiveInternal() async {
    _completionFallbackTimer?.cancel();
    _completionFallbackTimer = null;
    final sub = _eventSub;
    _eventSub = null;
    if (sub != null) {
      await sub.cancel();
    }
    final handle = _activeHandle;
    _activeHandle = null;
    if (handle != null && _soLoud.isInitialized) {
      try {
        await _soLoud.stop(handle);
      } on Object catch (error) {
        if (kDebugMode) {
          readerDebugLog('TTS SoLoud stop ignored: $error');
        }
      }
    }
    final source = _activeSource;
    _activeSource = null;
    if (source != null) {
      await _safeDisposeSource(source);
    }
  }

  Future<void> _safeDisposeSource(AudioSource source) async {
    if (!_soLoud.isInitialized) return;
    try {
      await _soLoud.disposeSource(source);
    } on Object catch (error) {
      if (kDebugMode) {
        readerDebugLog('TTS SoLoud disposeSource ignored: $error');
      }
    }
  }

  static String _extensionFor(String contentType) {
    final lower = contentType.toLowerCase();
    if (lower.contains('wav')) return 'wav';
    if (lower.contains('ogg') || lower.contains('opus')) return 'ogg';
    if (lower.contains('flac')) return 'flac';
    return 'mp3';
  }
}

ReaderTtsAudioClipPlayer createPlatformReaderTtsAudioClipPlayer() =>
    NativeReaderTtsAudioClipPlayer();
