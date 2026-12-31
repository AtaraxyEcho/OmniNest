import 'dart:async';

import 'package:omninest/core/errors/envelope_guard.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

class TaskApi {
  TaskApi(this._client);

  final ApiClient _client;

  Future<List<TaskRecord>> list({int page = 0, int size = 20}) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/tasks',
      queryParameters: {'page': page, 'size': size},
    );
    final data = response.data;
    ensureEnvelopeSuccess(data, fallbackMessage: '任务列表加载失败');
    final items = data!['data'] as Map<String, dynamic>?;
    if (items == null) return [];
    final list = items['items'] as List<dynamic>? ?? [];
    return list
        .map((e) => TaskRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// 查询当前用户拥有的指定任务。
  Future<TaskRecord> get(String taskId) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/tasks/$taskId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '任务详情加载失败');
    final data = response.data!['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const FormatException('任务详情响应格式不正确');
    }
    return TaskRecord.fromJson(data);
  }

  /// 轮询任务直到进入终态，供需要完成后清理本地缓存的流程使用。
  ///
  /// 传入 [checkCancelled] / [cancelSignal] 时，取消信号会立刻中断轮询休眠，
  /// 避免用户取消或登出后后台长轮询泄漏。
  Future<TaskRecord> waitForTerminal(
    String taskId, {
    Duration timeout = const Duration(minutes: 30),
    Duration interval = const Duration(seconds: 1),
    void Function()? checkCancelled,
    Future<void>? cancelSignal,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      checkCancelled?.call();
      final task = await get(taskId);
      checkCancelled?.call();
      if (task.isTerminal) {
        return task;
      }
      if (cancelSignal != null) {
        await Future.any<void>([Future<void>.delayed(interval), cancelSignal]);
      } else {
        await Future<void>.delayed(interval);
      }
      checkCancelled?.call();
    }
    throw TimeoutException('等待任务完成超时');
  }

  /// 本人任务轻量摘要（无 task:read 也可调用）。
  Future<ActiveTaskSummary> summary() async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/tasks/summary',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '任务摘要加载失败');
    final data = response.data!['data'] as Map<String, dynamic>?;
    if (data == null) {
      return const ActiveTaskSummary(activeCount: 0, failedCount: 0);
    }
    final priority = data['priorityTask'];
    return ActiveTaskSummary(
      activeCount: (data['activeCount'] as num?)?.toInt() ?? 0,
      failedCount: (data['failedCount'] as num?)?.toInt() ?? 0,
      priorityTask:
          priority is Map<String, dynamic>
              ? TaskRecord.fromJson(priority)
              : null,
    );
  }

  Future<void> retry(String taskId) async {
    // 本人任务重试；死信队列重试走管理端 /admin/tasks。
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/tasks/$taskId/retry',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '重试任务失败');
  }

  Future<void> cancelTask(String taskId) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/tasks/$taskId/cancel',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '取消任务失败');
  }
}
