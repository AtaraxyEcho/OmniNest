import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:omninest/features/reader/application/reader_tts_clip_player.dart';
import 'package:web/web.dart' as web;

/// Web 端内存音频片段播放器（HTMLAudioElement + Blob Object URL）。
class WebReaderTtsAudioClipPlayer implements ReaderTtsAudioClipPlayer {
  final web.HTMLAudioElement _audio = web.HTMLAudioElement();
  String? _activeBlobUrl;
  VoidCallback? _activeOnCompleted;
  void Function(Object error)? _activeOnError;
  int _activeEpoch = -1;
  int _playEpoch = 0;
  bool _disposed = false;
  web.EventListener? _endedListener;
  web.EventListener? _errorListener;

  void _ensureListenerBound() {
    if (_endedListener != null) return;
    void finishActive({required bool isError}) {
      if (_disposed || _activeEpoch != _playEpoch) return;
      final expectedUrl = _activeBlobUrl;
      if (expectedUrl == null || _audio.src != expectedUrl) return;
      final onCompleted = _activeOnCompleted;
      final onError = _activeOnError;
      _activeOnCompleted = null;
      _activeOnError = null;
      _activeEpoch = -1;
      _revokeBlob();
      if (isError) {
        // 解码或媒体元素错误不能伪装成正常播完（会导致静默跳句）；交由上层触发系统 TTS 兜底。
        onError?.call(StateError('Web TTS audio element playback error'));
      } else {
        onCompleted?.call();
      }
    }

    _endedListener = ((web.Event _) => finishActive(isError: false)).toJS;
    _errorListener = ((web.Event _) => finishActive(isError: true)).toJS;
    _audio.addEventListener('ended', _endedListener);
    _audio.addEventListener('error', _errorListener);
  }

  @override
  Future<void> playBytes(
    Uint8List bytes, {
    required String contentType,
    required VoidCallback onCompleted,
    void Function(Object error)? onError,
  }) async {
    if (_disposed || bytes.isEmpty) return;
    final epoch = ++_playEpoch;
    _ensureListenerBound();
    await _stopInternal(clearSrc: false);
    if (_disposed || epoch != _playEpoch) return;

    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: contentType),
    );
    final url = web.URL.createObjectURL(blob);
    _activeBlobUrl = url;
    _activeOnCompleted = onCompleted;
    _activeOnError = onError;
    _activeEpoch = epoch;
    _audio.src = url;
    _audio.load();
    try {
      await _audio.play().toDart;
      if (_disposed || epoch != _playEpoch) {
        await _stopInternal();
        return;
      }
    } on Object {
      if (_disposed || epoch != _playEpoch) {
        // 已被外部 stop() 或新片段抢占时，吞掉 AbortError 避免误报错误提示。
        return;
      }
      _activeOnCompleted = null;
      _activeOnError = null;
      _activeEpoch = -1;
      _revokeBlob();
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    _playEpoch++;
    await _stopInternal();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _playEpoch++;
    await _stopInternal();
    if (_endedListener != null) {
      _audio.removeEventListener('ended', _endedListener);
      _endedListener = null;
    }
    if (_errorListener != null) {
      _audio.removeEventListener('error', _errorListener);
      _errorListener = null;
    }
  }

  Future<void> _stopInternal({bool clearSrc = true}) async {
    _activeOnCompleted = null;
    _activeOnError = null;
    _activeEpoch = -1;
    try {
      _audio.pause();
      _audio.currentTime = 0;
      if (clearSrc) {
        _audio.removeAttribute('src');
        _audio.load();
      }
    } on Object {
      // 忽略元素尚未加载时的停止异常。
    }
    _revokeBlob();
  }

  void _revokeBlob() {
    final url = _activeBlobUrl;
    _activeBlobUrl = null;
    if (url != null) {
      web.URL.revokeObjectURL(url);
    }
  }
}

ReaderTtsAudioClipPlayer createPlatformReaderTtsAudioClipPlayer() =>
    WebReaderTtsAudioClipPlayer();
