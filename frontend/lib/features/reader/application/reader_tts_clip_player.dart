import 'dart:typed_data';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:omninest/features/reader/application/reader_tts_clip_player_native.dart'
    if (dart.library.js_interop) 'package:omninest/features/reader/application/reader_tts_clip_player_web.dart';

/// 轻量内存音频片段播放器接口（专为神经语音逐句无缝播放设计）。
abstract interface class ReaderTtsAudioClipPlayer {
  /// 播放一段已下载的音频字节（默认 MP3），播完时触发 [onCompleted]，异步解码/播放失败时触发 [onError]。
  Future<void> playBytes(
    Uint8List bytes, {
    required String contentType,
    required VoidCallback onCompleted,
    void Function(Object error)? onError,
  });

  /// 停止当前播放并释放本句音频资源（不得销毁全局共享音频引擎）。
  Future<void> stop();

  /// 销毁播放器实例。
  Future<void> dispose();
}

/// 按运行平台创建轻量 TTS 音频片段播放器（原生 SoLoud / Web HTMLAudioElement）。
ReaderTtsAudioClipPlayer createReaderTtsAudioClipPlayer() =>
    createPlatformReaderTtsAudioClipPlayer();
