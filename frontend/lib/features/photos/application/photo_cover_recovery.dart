import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/core/log/dev_log.dart';
import 'package:omninest/features/photos/application/photo_controller.dart';

/// 封面加载失败自愈控制器。
///
/// 照片列表中的 coverUrl 是带签名的短期 URL；Web 端无磁盘缓存，
/// 内存缓存被挤出的格子会拿旧 URL 重新请求并 403。这里在缩略图
/// 加载失败时按节流策略触发一次实时合并刷新，让后端现签的 URL
/// 替换列表中的旧对象。连续失败有次数上限，避免后端异常时形成
/// “错误→刷新→再错误”的循环。
class PhotoCoverRecoveryController extends Notifier<int> {
  static const Duration _minInterval = Duration(seconds: 8);
  static const int _maxAttempts = 3;
  static const Duration _attemptWindow = Duration(minutes: 5);

  DateTime? _lastAttemptAt;
  int _attempts = 0;

  @override
  int build() {
    // 换号后必须重开熔断窗口：沿用上一账号的失败计数会让新账号直接放弃自愈。
    ref.watch(sessionEpochProvider);
    _lastAttemptAt = null;
    _attempts = 0;
    return 0;
  }

  /// 缩略图加载失败时上报；按节流窗口决定是否触发恢复刷新。
  void reportFailure() {
    final now = DateTime.now();
    final last = _lastAttemptAt;
    if (last == null || now.difference(last) > _attemptWindow) {
      _attempts = 0;
    }
    if (_attempts >= _maxAttempts) {
      return;
    }
    if (last != null && now.difference(last) < _minInterval) {
      return;
    }
    _lastAttemptAt = now;
    _attempts += 1;
    state = _attempts;
    unawaited(_recover());
  }

  Future<void> _recover() async {
    try {
      final tasks = <Future<void>>[];
      final hasDesktopPaged =
          ref.exists(photoListProvider) || ref.exists(photoFavoritesProvider);
      if (ref.exists(photoCenterControllerProvider) || !hasDesktopPaged) {
        tasks.add(
          ref.read(photoCenterControllerProvider.notifier).refreshForRealtime(),
        );
      }
      if (ref.exists(photoListProvider)) {
        tasks.add(ref.read(photoListProvider.notifier).refreshSilently());
      }
      if (ref.exists(photoFavoritesProvider)) {
        tasks.add(ref.read(photoFavoritesProvider.notifier).refreshSilently());
      }
      if (tasks.isNotEmpty) {
        await Future.wait(tasks);
      }
    } on Exception catch (error) {
      // 恢复刷新失败不重试：到达次数上限前下一次失败上报会再触发。
      devLog('相册封面自愈刷新失败: $error');
    }
  }
}

final photoCoverRecoveryProvider =
    NotifierProvider<PhotoCoverRecoveryController, int>(
      PhotoCoverRecoveryController.new,
    );
