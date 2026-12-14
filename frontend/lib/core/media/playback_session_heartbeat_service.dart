import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/core/network/api_client.dart';

/// 滑动播放会话心跳续约与销毁服务（供影视播放器与外部文件直览复用）。
///
/// 播放 URL 保持不变，后台每 10 分钟通过有效 JWT 向服务端续约一次；
/// 暂停超过 15 分钟停止续约以自动收敛资源；退出或切集时异步销毁会话。
class PlaybackSessionHeartbeatService {
  PlaybackSessionHeartbeatService(this._apiClient);

  static const Duration heartbeatInterval = Duration(minutes: 10);
  static const Duration pausedGraceDuration = Duration(minutes: 15);

  final ApiClient _apiClient;

  /// 为指定播放会话挂载心跳租约；调用方必须在退出或切集时调用 [PlaybackSessionLease.dispose]。
  PlaybackSessionLease attach(
    String sessionId, {
    required bool Function() isActivelyPlaying,
  }) {
    return PlaybackSessionLease._(
      sessionId: sessionId,
      apiClient: _apiClient,
      isActivelyPlaying: isActivelyPlaying,
    );
  }
}

/// 单个播放会话的客户端生命周期租约。
class PlaybackSessionLease {
  PlaybackSessionLease._({
    required this.sessionId,
    required ApiClient apiClient,
    required bool Function() isActivelyPlaying,
  }) : _apiClient = apiClient,
       _isActivelyPlaying = isActivelyPlaying {
    _timer = Timer.periodic(
      PlaybackSessionHeartbeatService.heartbeatInterval,
      (_) => unawaited(_sendHeartbeatIfNeeded()),
    );
  }

  final String sessionId;
  final ApiClient _apiClient;
  final bool Function() _isActivelyPlaying;
  Timer? _timer;
  DateTime? _pausedSince;
  bool _disposed = false;

  /// 在播放/暂停状态切换时立即记录暂停起始时间，保证 15 分钟宽限窗口精确收敛。
  void notifyPlayingChanged(bool isPlaying) {
    if (_disposed) {
      return;
    }
    if (isPlaying) {
      _pausedSince = null;
    } else {
      _pausedSince ??= DateTime.now();
    }
  }

  Future<void> _sendHeartbeatIfNeeded() async {
    if (_disposed) {
      return;
    }
    final playing = _isActivelyPlaying();
    final now = DateTime.now();
    if (playing) {
      _pausedSince = null;
    } else {
      _pausedSince ??= now;
      if (now.difference(_pausedSince!) >
          PlaybackSessionHeartbeatService.pausedGraceDuration) {
        return;
      }
    }
    try {
      await _apiClient.dio.post<void>(
        '/playback-sessions/${Uri.encodeComponent(sessionId)}/heartbeat',
      );
    } on Object catch (error) {
      devLog('[PlaybackSessionLease] 心跳续约失败: sessionId=$sessionId, $error');
    }
  }

  /// 停止心跳并异步请求服务端销毁播放会话。
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    unawaited(_revokeBestEffort());
  }

  Future<void> _revokeBestEffort() async {
    try {
      await _apiClient.dio.delete<void>(
        '/playback-sessions/${Uri.encodeComponent(sessionId)}',
      );
    } on Object catch (error) {
      devLog('[PlaybackSessionLease] 销毁会话失败: sessionId=$sessionId, $error');
    }
  }
}

/// 滑动播放会话心跳服务 Provider（位于 core 层，不反向依赖业务 feature）。
final playbackSessionHeartbeatServiceProvider =
    Provider<PlaybackSessionHeartbeatService>((ref) {
      return PlaybackSessionHeartbeatService(ref.watch(apiClientProvider));
    });
