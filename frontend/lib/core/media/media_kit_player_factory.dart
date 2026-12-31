import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:omninest/core/media/media_kit_mpv_config_stub.dart'
    if (dart.library.io) 'package:omninest/core/media/media_kit_mpv_config_native.dart';
export 'package:omninest/core/media/media_kit_mpv_config_stub.dart'
    if (dart.library.io) 'package:omninest/core/media/media_kit_mpv_config_native.dart'
    show setOmniNestNativePlayerProperty;
import 'package:omninest/core/media/media_kit_ready.dart';
import 'package:omninest/core/utils/platform_helper.dart';

/// 面向全平台与远程云端流媒体优化的 `media_kit` 播放器工厂。
///
/// 桌面端配置 128 MiB / 60s 预读与 32 MiB 回退缓存，移动端配置 48 MiB / 30s 预读与
/// 16 MiB 回退缓存，同时开启 `hwdec=auto-safe` 硬解与 5xx 断流自动重连（刻意排除
/// 401/403，以便令牌过期时立即暴露并触发上层刷新播放计划）；Web 端保持轻量构造。
Player createOmniNestMediaPlayer() {
  ensureMediaKitReady();
  if (kIsWeb) {
    return Player();
  }
  final isMobile = isMobilePlatform;
  final bufferBytes = isMobile ? 48 * 1024 * 1024 : 128 * 1024 * 1024;
  final player = Player(
    configuration: PlayerConfiguration(bufferSize: bufferBytes),
  );
  configureOmniNestNativePlayer(player, isMobile: isMobile);
  return player;
}
