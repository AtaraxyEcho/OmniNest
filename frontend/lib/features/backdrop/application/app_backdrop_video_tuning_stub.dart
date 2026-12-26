import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// 背景视频解复用缓冲上限（Web 端仅占位，实际由 HTML video 自行管理）。
const int kBackdropVideoBufferBytes = 8 * 1024 * 1024;

/// Web 端返回默认视频控制器配置。
VideoControllerConfiguration backdropVideoControllerConfiguration() =>
    const VideoControllerConfiguration();

/// Web 端无 libmpv 原生属性可配置。
Future<void> configureBackdropNativePlayer(
  Player player, {
  required bool isLocalFile,
}) async {}
