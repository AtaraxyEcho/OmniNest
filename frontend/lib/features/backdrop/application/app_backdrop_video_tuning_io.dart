import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// 背景视频解复用缓冲上限（8 MiB）：本地循环壁纸无需默认的 32 MiB 双向缓冲。
const int kBackdropVideoBufferBytes = 8 * 1024 * 1024;

/// 返回背景视频渲染器配置（沿用默认 `hwdec=auto`，保证跨显卡与编码兼容性）。
VideoControllerConfiguration backdropVideoControllerConfiguration() =>
    const VideoControllerConfiguration();

/// 在 `media_kit` 原生播放器完成初始化后收口背景视频的 libmpv 缓存参数。
///
/// 必须先等待 `player.handle` 确保 `_create()` 已写完默认属性，再覆写
/// `demuxer-max-back-bytes` 与磁盘缓存，避免初始化顺序反向覆盖。
Future<void> configureBackdropNativePlayer(
  Player player, {
  required bool isLocalFile,
}) async {
  final platform = player.platform;
  if (platform is! NativePlayer) {
    return;
  }
  await player.handle;
  await platform.setProperty('demuxer-max-back-bytes', '0');
  await platform.setProperty('cache-on-disk', 'no');
  if (isLocalFile) {
    await platform.setProperty('cache', 'no');
  }
}
