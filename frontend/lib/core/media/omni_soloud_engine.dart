import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_soloud/flutter_soloud.dart';

Future<void>? _soLoudInitInflight;

/// 全局共享 [SoLoud.instance] 单飞初始化入口。
///
/// 音乐播放器与阅读器神经语音片段播放器共用同一个原生 SoLoud 引擎；
/// 统一经本入口初始化可避免竞争调用 `init()` 抛出 `SoLoudAlreadyInitializedException`，
/// 并确保桌面端与移动端始终按一致的音频缓冲参数启动。
Future<void> ensureOmniSoLoudInitialized([SoLoud? instance]) async {
  final soLoud = instance ?? SoLoud.instance;
  if (soLoud.isInitialized) {
    return;
  }
  final pending = _soLoudInitInflight;
  if (pending != null) {
    await pending;
    return;
  }
  final isDesktop =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);
  final future = () async {
    try {
      if (soLoud.isInitialized) {
        return;
      }
      if (isDesktop) {
        await soLoud.init(bufferSize: 1024, lowLatency: false);
      } else {
        await soLoud.init(bufferSize: 512, lowLatency: true);
      }
    } finally {
      _soLoudInitInflight = null;
    }
  }();
  _soLoudInitInflight = future;
  await future;
}
