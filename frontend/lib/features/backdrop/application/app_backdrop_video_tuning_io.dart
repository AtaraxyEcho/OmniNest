import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// 背景视频解复用前向缓冲上限（8 MiB）：循环壁纸无需默认 32 MiB 大缓冲。
const int kBackdropVideoBufferBytes = 8 * 1024 * 1024;

/// 本地循环壁纸保留 2 MiB 回溯缓冲，确保片尾无缝衔帧不触发磁盘回寻与硬解冲洗闪帧。
const int _kBackdropLocalBackBufferBytes = 2 * 1024 * 1024;

/// 返回背景视频渲染器配置（沿用默认 `hwdec=auto`，保证跨显卡与编码兼容性）。
VideoControllerConfiguration backdropVideoControllerConfiguration() =>
    const VideoControllerConfiguration();

/// 在 `media_kit` 原生播放器完成初始化后收口背景视频的 libmpv 缓存参数。
///
/// 必须先等待 `player.handle` 确保 `_create()` 已写完默认属性，再覆写
/// 缓存属性，避免初始化顺序反向覆盖。
Future<void> configureBackdropNativePlayer(
  Player player, {
  required bool isLocalFile,
}) async {
  final platform = player.platform;
  if (platform is! NativePlayer) {
    return;
  }
  await player.handle;
  await platform.setProperty('cache-on-disk', 'no');
  await platform.setProperty(
    'demuxer-max-back-bytes',
    isLocalFile ? '$_kBackdropLocalBackBufferBytes' : '0',
  );
  if (isLocalFile) {
    await platform.setProperty('cache', 'yes');
  }
}
