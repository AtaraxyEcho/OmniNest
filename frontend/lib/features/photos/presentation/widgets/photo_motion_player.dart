import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:omninest/core/media/active_media_players.dart';
import 'package:omninest/core/media/media_kit_ready.dart';

/// 动态照片运动视频播放层：静音循环播放提取出的 MP4 派生资产。
///
/// 组件自持 Player 生命周期，退出时释放；加载或播放失败回调 [onError]。
class PhotoMotionPlayer extends StatefulWidget {
  const PhotoMotionPlayer({required this.url, this.onError, super.key});

  final String url;
  final VoidCallback? onError;

  @override
  State<PhotoMotionPlayer> createState() => _PhotoMotionPlayerState();
}

class _PhotoMotionPlayerState extends State<PhotoMotionPlayer> {
  late final Player _player;
  late final VideoController _controller;
  StreamSubscription<String>? _errorSubscription;

  @override
  void initState() {
    super.initState();
    ensureMediaKitReady();
    _player = Player(configuration: const PlayerConfiguration(muted: true));
    registerActiveMediaPlayer(_player);
    _controller = VideoController(_player);
    _errorSubscription = _player.stream.error.listen((_) {
      if (!mounted) return;
      widget.onError?.call();
    });
    unawaited(_player.setPlaylistMode(PlaylistMode.loop));
    unawaited(_player.open(Media(widget.url)));
  }

  @override
  void didUpdateWidget(PhotoMotionPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      unawaited(_player.open(Media(widget.url)));
    }
  }

  @override
  void dispose() {
    _errorSubscription?.cancel();
    unawaited(stopAndDisposeMediaPlayer(_player));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Video(
      controller: _controller,
      fit: BoxFit.contain,
      controls: NoVideoControls,
    );
  }
}
