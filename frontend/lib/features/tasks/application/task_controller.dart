import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/features/tasks/data/task_api.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

final taskApiProvider = Provider<TaskApi>((ref) {
  return TaskApi(ref.watch(apiClientProvider));
});

final taskListProvider = NotifierProvider<TaskListNotifier, List<TaskRecord>>(
  TaskListNotifier.new,
);

/// 独立读取全局任务条所需摘要，不依赖任务页面分页状态。
/// 无 task:read 时改走 summary 接口，避免 GUEST 打 /tasks 吃 403。
final activeTaskSummaryProvider = FutureProvider<ActiveTaskSummary>((
  ref,
) async {
  ref.watch(sessionEpochProvider);
  // 始终使用后端轻量汇总：拉前 100 条完整任务既浪费带宽，任务超过 100 条时角标也会失真。
  return ref.watch(taskApiProvider).summary();
});

class TaskListNotifier extends Notifier<List<TaskRecord>> {
  @override
  List<TaskRecord> build() {
    ref.watch(sessionEpochProvider);
    _page = 0;
    _hasMore = true;
    _reloadRequested = false;
    _activeOperation = null;
    _inFlightTaskActions.clear();
    return [];
  }

  int _page = 0;
  bool _hasMore = true;
  bool _reloadRequested = false;
  Future<void>? _activeOperation;
  final Set<String> _inFlightTaskActions = <String>{};

  TaskApi get _api => ref.read(taskApiProvider);

  Future<void> load() async {
    if (!ref.mounted) {
      return;
    }
    _reloadRequested = true;
    while (_reloadRequested && ref.mounted) {
      final active = _activeOperation;
      if (active != null) {
        await active;
        if (!ref.mounted) {
          return;
        }
        continue;
      }
      _reloadRequested = false;
      final operation = _loadFirstPage();
      _activeOperation = operation;
      try {
        await operation;
      } finally {
        if (identical(_activeOperation, operation)) {
          _activeOperation = null;
        }
      }
    }
  }

  Future<void> loadMore() async {
    if (!ref.mounted || !_hasMore) {
      return;
    }
    final active = _activeOperation;
    if (active != null) {
      await active;
      return;
    }
    final operation = _loadNextPage();
    _activeOperation = operation;
    try {
      await operation;
    } finally {
      if (identical(_activeOperation, operation)) {
        _activeOperation = null;
      }
    }
  }

  Future<void> _loadFirstPage() async {
    final epoch = ref.read(sessionEpochProvider);
    _page = 0;
    _hasMore = true;
    final items = await _api.list(page: 0);
    if (!ref.mounted || ref.read(sessionEpochProvider) != epoch) {
      return;
    }
    state = items;
    _hasMore = items.length >= 20;
    _page = 1;
  }

  Future<void> _loadNextPage() async {
    final epoch = ref.read(sessionEpochProvider);
    final items = await _api.list(page: _page);
    if (!ref.mounted || ref.read(sessionEpochProvider) != epoch) {
      return;
    }
    // 后台任务随时入队，分页偏移会整体后移；按 id 去重避免同一任务
    // 因翻页位移出现重复卡片。
    final existingIds = state.map((task) => task.id).toSet();
    final appended = <TaskRecord>[
      for (final item in items)
        if (existingIds.add(item.id)) item,
    ];
    if (appended.isNotEmpty) {
      state = [...state, ...appended];
    }
    _hasMore = items.length >= 20;
    _page++;
  }

  Future<void> retry(String taskId) async {
    final lockKey = 'retry:$taskId';
    if (!_inFlightTaskActions.add(lockKey)) {
      return;
    }
    final epoch = ref.read(sessionEpochProvider);
    try {
      await _api.retry(taskId);
      if (!ref.mounted || ref.read(sessionEpochProvider) != epoch) {
        return;
      }
      state = [
        for (final t in state)
          if (t.id == taskId)
            TaskRecord(
              id: t.id,
              taskType: t.taskType,
              status: 'PENDING',
              phase: t.phase,
              progress: t.progress,
              resourceType: t.resourceType,
              resourceId: t.resourceId,
              routingKey: t.routingKey,
              result: t.result,
              errorMessage: t.errorMessage,
              retryCount: t.retryCount + 1,
              maxRetries: t.maxRetries,
              startedAt: t.startedAt,
              completedAt: t.completedAt,
              createdAt: t.createdAt,
            )
          else
            t,
      ];
      ref.invalidate(activeTaskSummaryProvider);
    } finally {
      _inFlightTaskActions.remove(lockKey);
    }
  }

  Future<void> cancelTask(String taskId) async {
    final lockKey = 'cancel:$taskId';
    if (!_inFlightTaskActions.add(lockKey)) {
      return;
    }
    final epoch = ref.read(sessionEpochProvider);
    try {
      await _api.cancelTask(taskId);
      if (!ref.mounted || ref.read(sessionEpochProvider) != epoch) {
        return;
      }
      state = [
        for (final t in state)
          if (t.id == taskId)
            TaskRecord(
              id: t.id,
              taskType: t.taskType,
              status: 'CANCELLED',
              phase: t.phase,
              progress: t.progress,
              resourceType: t.resourceType,
              resourceId: t.resourceId,
              routingKey: t.routingKey,
              result: t.result,
              errorMessage: t.errorMessage,
              retryCount: t.retryCount,
              maxRetries: t.maxRetries,
              startedAt: t.startedAt,
              completedAt: t.completedAt,
              createdAt: t.createdAt,
            )
          else
            t,
      ];
      ref.invalidate(activeTaskSummaryProvider);
    } finally {
      _inFlightTaskActions.remove(lockKey);
    }
  }
}
