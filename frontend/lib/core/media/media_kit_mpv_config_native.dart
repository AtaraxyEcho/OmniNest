import 'dart:async';

import 'package:media_kit/media_kit.dart';
import 'package:omninest/core/log/dev_log.dart';

/// 为原生平台（Desktop / Android）的 libmpv 实例下发预读缓冲、硬解与 5xx 断流续连参数。
void configureOmniNestNativePlayer(Player player, {required bool isMobile}) {
  final platform = player.platform;
  if (platform is! NativePlayer) {
    return;
  }
  final maxBytes = isMobile ? '48MiB' : '128MiB';
  final backBytes = isMobile ? '16MiB' : '32MiB';
  final cacheSecs = isMobile ? '30' : '60';
  final properties = <String, String>{
    'cache': 'yes',
    'cache-secs': cacheSecs,
    'demuxer-max-bytes': maxBytes,
    'demuxer-max-back-bytes': backBytes,
    // Android 端由 AndroidVideoController 自动区分真机（auto-safe）与模拟器（no），
    // 此处仅在桌面端显式开启 hwdec=auto-safe，避免覆盖模拟器软解保护。
    if (!isMobile) 'hwdec': 'auto-safe',
    // 仅对网络波动与上游 5xx 自动续连，绝不对 401/403 死循环重试。
    'stream-lavf-o':
        'reconnect=1,reconnect_streamed=1,reconnect_delay_max=5,'
        'reconnect_on_network_error=1,reconnect_on_http_error=5xx',
  };
  for (final entry in properties.entries) {
    unawaited(
      platform.setProperty(entry.key, entry.value).catchError((Object error) {
        devLog('[MediaKitPlayerFactory] 设置 ${entry.key} 失败: $error');
      }),
    );
  }
}

/// 为原生平台（Desktop / Android）的 libmpv 实例动态设置单个属性（如 `sub-delay`）。
Future<void> setOmniNestNativePlayerProperty(
  Player player,
  String name,
  String value,
) async {
  final platform = player.platform;
  if (platform is! NativePlayer) {
    return;
  }
  try {
    await platform.setProperty(name, value);
  } on Object catch (error) {
    devLog('[MediaKitPlayerFactory] 动态设置 $name 失败: $error');
  }
}
