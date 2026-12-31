import 'dart:async';

import 'package:flutter/services.dart';
import 'package:omninest/platform/platform_capabilities.dart';

/// 视频画中画（PiP）服务：仅 Android 实现有效，其它平台为空操作。
///
/// 播放页在进入/离开时标记 [setVideoPlaybackActive]；用户退后台时由
/// 原生侧决定是否进入 PiP，PiP 状态经 [pipModeChanged] 回调给 UI 精简。
class PipService {
  PipService._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'pipChanged') {
        _pipMode = call.arguments == true;
        for (final listener in List<_PipListener>.of(_listeners)) {
          listener(_pipMode);
        }
      }
      return null;
    });
  }

  static const MethodChannel _channel = MethodChannel('omninest/pip');

  static PipService? _instance;

  final List<_PipListener> _listeners = <_PipListener>[];
  final Set<String> _activeOwners = <String>{};
  bool _pipMode = false;

  /// 当前是否处于 PiP 模式。
  bool get isInPipMode => _pipMode;

  static PipService instance() {
    return _instance ??= PipService._();
  }

  /// 标记视频播放页活跃：退后台时允许进入 PiP。
  ///
  /// 按 [owner] 引用计数管理活跃态，避免切集时旧页 dispose 关闭新页刚启用的 PiP。
  /// Android 12+ 由原生 `setAutoEnterEnabled` 自动进入；更早版本在
  /// `onUserLeaveHint` 手动进入。调用后同步一次 [isInPipMode]。
  Future<void> setVideoPlaybackActive({
    required bool active,
    String owner = 'default',
  }) async {
    if (active) {
      _activeOwners.add(owner);
    } else {
      _activeOwners.remove(owner);
    }
    final effectiveActive = _activeOwners.isNotEmpty;
    if (!PlatformCapabilities.current().supportsPictureInPicture) {
      return;
    }
    try {
      await _channel.invokeMethod<bool>('setVideoPlaybackActive', {
        'active': effectiveActive,
      });
      await refreshPipMode();
    } on PlatformException {
      // 原生侧不可用时忽略（低版本系统/平台差异）。
    }
  }

  /// 向原生查询当前是否处于 PiP，并在变化时通知监听者。
  Future<void> refreshPipMode() async {
    if (!PlatformCapabilities.current().supportsPictureInPicture) {
      return;
    }
    try {
      final inPip = await _channel.invokeMethod<bool>('isInPipMode') ?? false;
      if (inPip != _pipMode) {
        _pipMode = inPip;
        for (final listener in List<_PipListener>.of(_listeners)) {
          listener(_pipMode);
        }
      }
    } on PlatformException {
      // 查询失败保持已有状态。
    }
  }

  /// 订阅 PiP 模式变化，返回取消函数。
  VoidCallback addListener(void Function(bool inPipMode) listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }
}

typedef _PipListener = void Function(bool inPipMode);
