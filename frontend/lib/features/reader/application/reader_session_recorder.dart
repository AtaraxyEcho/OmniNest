import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:omninest/features/reader/data/reader_sync_queue.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 阅读会话记录工具。
///
/// 记录阅读时长，先写入统一同步队列，再由后台刷新同步后端。
/// 从 reader_view_page.dart 提取。
class ReaderSessionRecorder {
  ReaderSessionRecorder._();

  /// 记录阅读会话。
  ///
  /// 会话只进入 ReaderSyncQueue，避免 SharedPreferences 与同步队列双写。
  /// [activeReading] 为前台活跃阅读时长（剔除切后台挂机），由调用方
  /// 通过生命周期边界累积；[sessionStart] 仅作为会话起点与幂等键素材。
  static void recordSession({
    required String itemId,
    required DateTime sessionStart,
    required Duration activeReading,
  }) {
    final now = DateTime.now();
    // 后端 /reader/items/{id}/sessions 校验 durationSeconds @Max(86400)。
    final duration = activeReading.inSeconds.clamp(0, 86400);
    if (duration < 10) return;

    final clientSessionId =
        '$itemId-${sessionStart.toUtc().microsecondsSinceEpoch}-${now.toUtc().microsecondsSinceEpoch}';
    unawaited(
      _enqueueSession(
        clientSessionId: clientSessionId,
        itemId: itemId,
        startedAt: sessionStart.toUtc().toIso8601String(),
        endedAt: now.toUtc().toIso8601String(),
        durationSeconds: duration,
      ),
    );
  }

  /// 记录一个**心跳分片**：每 15s 结算一次已读时长（对齐原型
  /// `Reader.tsx:182` 的 `addReadingMinutes(0.25)`）。
  ///
  /// 与服务端 `repeatMode` 之外的幂等键同源：[segmentIndex] 让同一段阅读的
  /// 多次心跳拥有不同的 clientSessionId，同时天然满足重放去重（同一分片重试
  /// 只会命中已有记录而被忽略）。
  static void recordHeartbeat({
    required String itemId,
    required DateTime sessionStart,
    required int segmentIndex,
    required Duration segmentReading,
  }) {
    final seconds = segmentReading.inSeconds.clamp(0, 86400);
    if (seconds <= 0) return;
    final endedAt = DateTime.now();
    final startedAt = endedAt.subtract(Duration(seconds: seconds));
    unawaited(
      _enqueueSession(
        clientSessionId:
            '$itemId-${sessionStart.toUtc().microsecondsSinceEpoch}-hb$segmentIndex',
        itemId: itemId,
        startedAt: startedAt.toUtc().toIso8601String(),
        endedAt: endedAt.toUtc().toIso8601String(),
        durationSeconds: seconds,
      ),
    );
  }

  static Future<void> _enqueueSession({
    required String clientSessionId,
    required String itemId,
    required String startedAt,
    required String endedAt,
    required int durationSeconds,
  }) async {
    try {
      await ReaderSyncQueue.enqueueSessionCreate(
        clientSessionId: clientSessionId,
        itemId: itemId,
        startedAt: startedAt,
        endedAt: endedAt,
        durationSeconds: durationSeconds,
      );
    } catch (e) {
      // 队列未初始化等Error同样不能击穿退出路径：会话记录失败仅记录
      // 调试日志，等待下一次会话补录。
      if (kDebugMode) {
        readerDebugLog('ReaderSessionRecorder: session enqueue failed: $e');
      }
    }
  }
}

/// 阅读会话心跳控制器：将 15s 活跃阅读时长定时切片上报收敛在 application 层，
/// 避免在 Widget State 内直接维护周期性同步定时器。
class ReaderHeartbeatController {
  ReaderHeartbeatController({
    required this.itemId,
    required this.sessionStart,
    required this.readActiveDuration,
    required this.isReadingActive,
    this.interval = defaultInterval,
  });

  static const Duration defaultInterval = Duration(seconds: 15);

  final String itemId;
  final DateTime sessionStart;
  final Duration Function() readActiveDuration;
  final bool Function() isReadingActive;
  final Duration interval;

  Timer? _timer;
  int _reportedSeconds = 0;
  int _segmentIndex = 0;
  bool _disposed = false;

  /// 启动或重启周期心跳；重复调用会先取消旧定时器。
  void start() {
    if (_disposed) {
      return;
    }
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => flush());
  }

  /// 结算自上次上报以来新增的前台活跃秒数。
  void flush() {
    if (_disposed || !isReadingActive()) {
      return;
    }
    final elapsed = readActiveDuration().inSeconds;
    final delta = elapsed - _reportedSeconds;
    if (delta < 1) {
      return;
    }
    _reportedSeconds = elapsed;
    ReaderSessionRecorder.recordHeartbeat(
      itemId: itemId,
      sessionStart: sessionStart,
      segmentIndex: _segmentIndex++,
      segmentReading: Duration(seconds: delta),
    );
  }

  /// 冲刷尾段并释放定时器。
  void dispose() {
    flush();
    _disposed = true;
    _timer?.cancel();
    _timer = null;
  }
}
