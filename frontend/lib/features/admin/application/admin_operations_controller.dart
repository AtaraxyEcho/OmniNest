import 'dart:async';
import 'package:dio/dio.dart';
import 'package:omninest/app/session/session_epoch.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/providers.dart';
import 'package:omninest/core/auth/auth_controller.dart';
import 'package:omninest/features/admin/application/admin_console_access_provider.dart';
import 'package:omninest/features/admin/application/admin_console_controller.dart';
import 'package:omninest/features/admin/application/admin_user_controller.dart';
import 'package:omninest/features/admin/data/admin_operations_api.dart';
import 'package:omninest/features/admin/domain/admin_analytics.dart';
import 'package:omninest/features/admin/domain/admin_console_summary.dart';
import 'package:omninest/features/admin/domain/admin_operations.dart';
import 'package:omninest/features/admin/domain/admin_paging.dart';
import 'package:omninest/features/admin/domain/admin_section.dart';
import 'package:omninest/features/portal/application/weather_provider.dart';
import 'package:omninest/features/reader/application/reader_neural_tts_engine.dart';
import 'package:omninest/features/video/application/movie_controller.dart';

final adminSearchProvider = NotifierProvider<AdminSearchNotifier, String>(
  AdminSearchNotifier.new,
);

class AdminSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void updateQuery(String value) => state = value;

  void clear() => state = '';
}

final adminOperationsApiProvider = Provider<AdminOperationsApi>((ref) {
  return AdminOperationsApi(ref.watch(apiClientProvider));
});

/// Admin 分区切换进入即查的失效器。
///
/// 分区数据 provider 为常驻缓存且侧栏切换不失效，切回分区会一直显示旧
/// 数据。tasks/logs/sessions 为 autoDispose family，子树卸载即销毁、重进
/// 天然新查，无需处理。storage 分区复用合并刷新，避免与挂载创建流程
/// 同帧多次 rebuild。
final adminSectionRefreshProvider = Provider<AdminSectionRefresher>((ref) {
  return AdminSectionRefresher(ref);
});

class AdminSectionRefresher {
  AdminSectionRefresher(this._ref);

  final Ref _ref;

  /// 失效切入党区的常驻缓存 provider，下次挂载即重新请求。
  void invalidate(AdminSection section) {
    switch (section) {
      case AdminSection.overview:
        _ref.invalidate(adminConsoleControllerProvider);
      case AdminSection.users:
        _ref.invalidate(adminUserControllerProvider);
      case AdminSection.roles:
        _ref.invalidate(adminRolesProvider);
        _ref.invalidate(sharedSpacePermissionsProvider);
      case AdminSection.mediaLibrary:
        // 库源列表自身是独立 provider，切回媒体库分区时重新拉取。
        _ref.invalidate(videoLibrarySourcesProvider);
      case AdminSection.config:
        _ref.invalidate(adminConfigsProvider);
      case AdminSection.maintenance:
        _ref.invalidate(adminShareLinksProvider);
        _ref.invalidate(adminUnavailableMediaProvider);
      case AdminSection.storage:
        _ref.invalidate(adminStorageProvider);
        _ref
            .read(adminOperationsActionsProvider)
            .scheduleStorageRelatedRefresh();
      case AdminSection.externalStorage:
        _ref.invalidate(adminExternalStorageProvider);
      case AdminSection.logs:
      case AdminSection.tasks:
      case AdminSection.sessions:
        break;
    }
  }
}

/// 提供管理模块的系统摘要只读视图。
///
/// 无管理台入口权限时不请求后端，直接返回空摘要，避免 MEMBER 在 Portal 产生 403。
final adminConsoleSummaryProvider = FutureProvider<AdminConsoleSummary>((ref) {
  ref.watch(sessionEpochProvider);

  if (!ref.watch(canAccessAdminConsoleProvider)) {
    return AdminConsoleSummary.empty();
  }
  return ref.watch(adminOperationsApiProvider).summary();
});

final adminRolesProvider = FutureProvider<AdminRoleManagementView>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).roles();
});

final adminConfigsProvider = FutureProvider<AdminConfigManagementView>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).configs();
});

/// 按配置键加载变更历史，并随弹窗生命周期自动释放。
final adminConfigHistoryProvider = FutureProvider.autoDispose
    .family<List<AdminConfigHistory>, String>((ref, configKey) {
      return ref.watch(adminOperationsApiProvider).configHistory(configKey);
    });

final adminTasksProvider = FutureProvider<AdminTaskManagementView>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).tasks();
});

/// 在当前会话世代内缓存管理分页/子视图，避免切换管理分区时因 `autoDispose`
/// 立即销毁并反复闪现骨架屏；退出或换号切换 `sessionEpochProvider` 时自动释放。
void _keepAliveUntilSessionChanges(Ref ref) {
  final link = ref.keepAlive();
  ref.listen(sessionEpochProvider, (_, _) => link.close());
}

final adminTaskPageProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminTaskRecord>, AdminTaskPageQuery>((ref, query) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .taskPage(
            page: query.page,
            size: query.size,
            status: query.status == 'ALL' ? '' : query.status,
            taskType: query.taskType == 'ALL' ? '' : query.taskType,
            query: query.query,
            sort: query.sort,
            dir: query.dir,
          );
    });

final adminDlqProvider = FutureProvider<List<AdminDlqTask>>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).listDlq();
});

/// 清理预估的目标类型。
enum AdminCleanupPreviewKind { auditLogs, loginAuditLogs, sessions }

/// 清理预估查询键：目标类型 + 保留天数。
typedef AdminCleanupPreviewQuery =
    ({AdminCleanupPreviewKind kind, int retentionDays});

/// 清理预估条数：随清理确认弹窗打开而请求，弹窗关闭（autoDispose）即释放。
/// 预估失败不阻塞清理流程，由弹窗自行展示 '-'。
final adminCleanupPreviewProvider = FutureProvider.autoDispose
    .family<int, AdminCleanupPreviewQuery>((ref, query) {
      final api = ref.watch(adminOperationsApiProvider);
      return switch (query.kind) {
        AdminCleanupPreviewKind.auditLogs => api.previewCleanupAuditLogs(
          query.retentionDays,
        ),
        AdminCleanupPreviewKind.loginAuditLogs => api
            .previewCleanupLoginAuditLogs(query.retentionDays),
        AdminCleanupPreviewKind.sessions => api.previewCleanupSessions(
          query.retentionDays,
        ),
      };
    });

final adminLogsProvider = FutureProvider<AdminLogManagementView>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).logs();
});

final adminLogPageProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminAuditLog>, AdminLogPageQuery>((ref, query) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .logPage(
            page: query.page,
            size: query.size,
            action: query.action == 'ALL' ? '' : query.action,
            query: query.query,
            sort: query.sort,
            dir: query.dir,
          );
    });

/// 审计筛选动作全集：取自库内实际写入值，不在前端维护副本。
final adminAuditActionsProvider = FutureProvider<List<String>>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).auditActions();
});

/// 审计动作下拉选项：全集与当前页兜底合并后在派生层排序一次。
///
/// 供日志中心直接消费，构建期不再克隆整页动作集合并重排。
final adminAuditActionOptionsProvider = Provider.autoDispose
    .family<List<String>, AdminLogPageQuery>((ref, query) {
      final known =
          ref.watch(adminAuditActionsProvider).asData?.value ??
          const <String>[];
      final page = ref.watch(adminLogPageProvider(query)).asData?.value;
      final actions = <String>{
        ...known,
        ...?page?.items.map((item) => item.action),
        if (query.action != 'ALL') query.action,
      };
      return actions.toList()..sort();
    });

/// 任务类型下拉选项：从当前页任务派生，随分页数据变化重算。
final adminTaskTypeOptionsProvider = Provider.autoDispose
    .family<List<String>, AdminTaskPageQuery>((ref, query) {
      final page = ref.watch(adminTaskPageProvider(query)).asData?.value;
      final types = <String>{
        'ALL',
        ...?page?.items.map((item) => item.taskType),
        if (query.taskType != 'ALL') query.taskType,
      };
      return types.toList()..sort();
    });

/// 全站分享链接审计分页。
final adminShareLinksProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminFileShareLink>, AdminPagedQuery>((ref, query) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .shareLinksPage(page: query.page, size: query.size);
    });

/// 共享空间角色能力矩阵；切换角色页时重新拉取。
final sharedSpacePermissionsProvider =
    FutureProvider<List<AdminSharedSpacePermission>>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(adminOperationsApiProvider).sharedSpacePermissions();
    });

/// 本地媒体库不可用条目分页。
final adminUnavailableMediaProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminUnavailableMedia>, AdminPagedQuery>((ref, query) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .unavailableMediaPage(page: query.page, size: query.size);
    });

final adminStorageProvider = FutureProvider<AdminStorageManagementView>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).storage();
});

typedef AdminMountDirectoryKey = ({String mountKey, String? parent});

final adminMountDirectoriesProvider = FutureProvider.autoDispose
    .family<List<AdminStorageDirectory>, AdminMountDirectoryKey>((ref, key) {
      return ref
          .watch(adminOperationsApiProvider)
          .trustedMountDirectories(mountKey: key.mountKey, parent: key.parent);
    });

final adminExternalStorageProvider = FutureProvider<AdminExternalStorageView>((
  ref,
) {
  ref.watch(sessionEpochProvider);
  return ref.watch(adminOperationsApiProvider).externalStorage();
});

final adminConnectorOAuthAppsProvider =
    FutureProvider<List<AdminConnectorOAuthApp>>((ref) {
      ref.watch(sessionEpochProvider);
      return ref.watch(adminOperationsApiProvider).listConnectorOAuthApps();
    });

final adminCurrentSessionIdProvider = FutureProvider<String?>((ref) async {
  ref.watch(sessionEpochProvider);
  final ids = await ref.watch(adminOperationsApiProvider).currentSessionIds();
  return ids.isEmpty ? null : ids.first;
});

final adminSessionsProvider = FutureProvider<AdminSessionManagementView>((ref) {
  ref.watch(sessionEpochProvider);

  return ref.watch(adminOperationsApiProvider).allSessions();
});

final adminSessionPageProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminSessionItem>, AdminSessionPageQuery>((ref, query) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .sessionPage(
            page: query.page,
            size: query.size,
            status: query.status == 'ALL' ? '' : query.status,
            platform: query.platform == 'ALL' ? '' : query.platform,
            query: query.query,
            sort: query.sort,
            dir: query.dir,
          );
    });

final adminLoginAuditProvider = FutureProvider<AdminLoginAuditView>((ref) {
  ref.watch(sessionEpochProvider);
  return ref.watch(adminOperationsApiProvider).loginAuditLogs();
});

final adminLoginAuditPageProvider = FutureProvider.autoDispose
    .family<AdminPage<AdminLoginAuditItem>, AdminLoginAuditPageQuery>((
      ref,
      query,
    ) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .loginAuditPage(
            page: query.page,
            size: query.size,
            result: query.result == 'ALL' ? '' : query.result,
            platform: query.platform == 'ALL' ? '' : query.platform,
            query: query.query,
            sort: query.sort,
            dir: query.dir,
          );
    });

final adminSystemLogPageProvider = FutureProvider.autoDispose
    .family<AdminSystemLogPage, AdminSystemLogPageQuery>((ref, query) {
      ref.watch(sessionEpochProvider);
      _keepAliveUntilSessionChanges(ref);
      return ref
          .watch(adminOperationsApiProvider)
          .systemLogPage(
            page: query.page,
            size: query.size,
            level: query.level == 'ALL' ? '' : query.level,
            source: query.source == 'ALL' ? '' : query.source,
            query: query.query,
          );
    });

final activeAdminAnalyticsDaysProvider = Provider<Set<int>>((ref) {
  ref.watch(sessionEpochProvider);
  return <int>{};
});

final adminAnalyticsProvider = FutureProvider.autoDispose
    .family<AdminAnalytics, int>((ref, days) async {
      final activeDays = ref.read(activeAdminAnalyticsDaysProvider);
      activeDays.add(days);
      ref.onDispose(() => activeDays.remove(days));
      return ref.read(adminOperationsApiProvider).getAnalytics(days: days);
    });

/// 概览页自动刷新档位；默认关闭。
enum AdminOverviewRefreshInterval { off, thirtySeconds, fiveMinutes }

extension AdminOverviewRefreshIntervalDuration on AdminOverviewRefreshInterval {
  /// 定时刷新间隔；关闭档位返回 null 表示不启动轮询。
  Duration? get pollingDuration {
    return switch (this) {
      AdminOverviewRefreshInterval.off => null,
      AdminOverviewRefreshInterval.thirtySeconds => const Duration(seconds: 30),
      AdminOverviewRefreshInterval.fiveMinutes => const Duration(minutes: 5),
    };
  }
}

/// 概览自动刷新档位状态（autoDispose：概览页卸载或切换账号后回归默认关闭，
/// 重新进入不恢复旧档位，避免无预期的后台轮询）。
final adminOverviewRefreshIntervalProvider = NotifierProvider.autoDispose<
  AdminOverviewRefreshIntervalNotifier,
  AdminOverviewRefreshInterval
>(AdminOverviewRefreshIntervalNotifier.new);

class AdminOverviewRefreshIntervalNotifier
    extends Notifier<AdminOverviewRefreshInterval> {
  @override
  AdminOverviewRefreshInterval build() {
    ref.watch(sessionEpochProvider);
    return AdminOverviewRefreshInterval.off;
  }

  void selectInterval(AdminOverviewRefreshInterval value) => state = value;
}

/// 概览页定时刷新轮询器。
///
/// autoDispose：概览页挂载期间保持 watch 即存活，切走分区或切换账号即停。
/// 按所选档位固定间隔失效 summary 与当前所有活跃窗口的 analytics。
final adminOverviewPollerProvider = Provider.autoDispose<void>((ref) {
  ref.watch(sessionEpochProvider);
  final duration =
      ref.watch(adminOverviewRefreshIntervalProvider).pollingDuration;
  if (duration == null) {
    return;
  }
  Timer? timer;
  void tick() {
    ref.invalidate(adminConsoleControllerProvider);
    final activeDays = ref.read(activeAdminAnalyticsDaysProvider);
    final daysToRefresh = activeDays.isEmpty ? const [7] : activeDays.toList();
    for (final days in daysToRefresh) {
      ref.invalidate(adminAnalyticsProvider(days));
    }
    timer = Timer(duration, tick);
  }

  timer = Timer(duration, tick);
  ref.onDispose(() => timer?.cancel());
});

final adminOperationsActionsProvider = Provider<AdminOperationsActions>((ref) {
  return AdminOperationsActions(ref);
});

class AdminOperationsActions {
  AdminOperationsActions(this.ref);

  final Ref ref;

  /// 同一批次内只允许一次存储相关 Provider 重建（Riverpod 3 禁止同帧重复 rebuild）。
  static int _storageRelatedEpoch = 0;

  final Map<String, Future<Object?>> _inFlightActions = {};

  /// 同键写操作去重，防止双击或并发触发重复破坏性管理操作。
  Future<T> _runLocked<T>(String key, Future<T> Function() action) {
    final existing = _inFlightActions[key];
    if (existing != null) {
      return existing.then((value) => value as T);
    }
    late final Future<T> future;
    future =
        (() async {
          try {
            return await action();
          } finally {
            if (identical(_inFlightActions[key], future)) {
              _inFlightActions.remove(key);
            }
          }
        })();
    _inFlightActions[key] = future;
    return future;
  }

  AdminOperationsApi get _api => ref.read(adminOperationsApiProvider);

  Future<void> updateRolePermissions(String roleCode, Set<String> permissions) {
    return _runLocked('updateRolePermissions:$roleCode', () async {
      await _api.updateRolePermissions(roleCode, permissions);
      if (!ref.mounted) return;
      ref.invalidate(adminRolesProvider);
      _refreshSessionIfAffectsCurrentUser(roleCode: roleCode);
    });
  }

  /// 创建自定义角色；成功后失效角色视图并返回新角色详情。
  Future<AdminRoleDetail> createRole(AdminCreateRoleInput input) {
    return _runLocked('createRole:${input.code}', () async {
      final role = await _api.createRole(input);
      if (!ref.mounted) return role;
      ref.invalidate(adminRolesProvider);
      return role;
    });
  }

  /// 删除自定义角色；仍有用户绑定时后端返回业务错误。
  Future<void> deleteRole(String roleCode) {
    return _runLocked('deleteRole:$roleCode', () async {
      await _api.deleteRole(roleCode);
      if (!ref.mounted) return;
      ref.invalidate(adminRolesProvider);
    });
  }

  /// 保存共享空间能力矩阵；整批写完后只失效一次，避免逐角色刷新竞态。
  Future<void> updateSharedSpaceRolePermissions(
    List<AdminSharedSpacePermission> permissions,
  ) {
    return _runLocked('updateSharedSpaceRolePermissions', () async {
      for (final permission in permissions) {
        await _api.updateSharedSpacePermission(permission);
        if (!ref.mounted) return;
      }
      ref.invalidate(sharedSpacePermissionsProvider);
    });
  }

  Future<AdminGeoImportResult> importGeoDataset({
    required String dumpDate,
    String? sourceHash,
  }) {
    return _runLocked('importGeoDataset', () async {
      final result = await _api.importGeoDataset(
        dumpDate: dumpDate,
        sourceHash: sourceHash,
      );
      if (!ref.mounted) return result;
      ref.invalidate(adminTaskPageProvider);
      return result;
    });
  }

  Future<String?> reloadGeoIndex() =>
      _runLocked('reloadGeoIndex', () => _api.reloadGeoIndex());

  Future<({String status, String? jobId})> startMediaScan(String endpoint) =>
      _runLocked(
        'startMediaScan:$endpoint',
        () => _api.startMediaScan(endpoint),
      );

  Future<List<AdminSystemLogItem>> exportSystemLogs({
    required String level,
    required String source,
    required String query,
    CancelToken? cancelToken,
  }) async {
    const pageSize = 100;
    const maxPages = 500;
    final entries = <AdminSystemLogItem>[];
    for (var pageIndex = 0; pageIndex < maxPages; pageIndex++) {
      if (!ref.mounted || (cancelToken?.isCancelled ?? false)) {
        break;
      }
      final page = await _api.systemLogPage(
        page: pageIndex,
        size: pageSize,
        level: level,
        source: source,
        query: query,
        cancelToken: cancelToken,
      );
      if (!ref.mounted || (cancelToken?.isCancelled ?? false)) {
        break;
      }
      entries.addAll(page.items);
      final reachedEnd =
          page.items.isEmpty ||
          page.items.length < pageSize ||
          entries.length >= page.totalElements ||
          (page.totalPages > 0 && pageIndex + 1 >= page.totalPages);
      if (reachedEnd) {
        return entries;
      }
    }
    return entries;
  }

  Future<AdminGeoBackfillResult> backfillGeo({int? batchSize}) {
    return _runLocked('backfillGeo', () async {
      final result = await _api.backfillGeo(batchSize: batchSize);
      if (!ref.mounted) return result;
      ref.invalidate(adminTaskPageProvider);
      return result;
    });
  }

  Future<String> reanalyzeMotionPhotos() {
    return _runLocked('reanalyzeMotionPhotos', () async {
      final taskId = await _api.reanalyzeMotionPhotos();
      if (!ref.mounted) return taskId;
      ref.invalidate(adminTaskPageProvider);
      return taskId;
    });
  }

  /// 角色权限变更影响当前用户所属角色时轮换本地 JWT，使 claims 与服务端一致。
  void _refreshSessionIfAffectsCurrentUser({String? roleCode, String? userId}) {
    final user = ref.read(authSessionProvider).value?.user;
    if (user == null) {
      return;
    }
    final affectsCurrentUser =
        (roleCode != null &&
            (user.roles.contains(roleCode) || user.role == roleCode)) ||
        (userId != null && userId == user.id);
    if (affectsCurrentUser) {
      unawaited(ref.read(authSessionProvider.notifier).refreshSession());
    }
  }

  Future<void> updateConfig(String key, String value, {String? reason}) {
    return _runLocked('updateConfig:$key', () async {
      await _api.updateConfig(key, value, reason);
      if (!ref.mounted) return;
      ref.invalidate(adminConfigsProvider);
      if (key.startsWith('reader.tts.')) {
        ref.invalidate(readerTtsConfigStatusProvider);
      }
      // 天气由后端代理读取配置中心；配置写入后强制重读实时天气。
      ref.invalidate(realtimeWeatherProvider);
    });
  }

  Future<void> retryTask(String taskId) {
    return _runLocked('retryTask:$taskId', () async {
      await _api.retryTask(taskId);
      if (!ref.mounted) return;
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    });
  }

  /// 取消排队或等待重试的任务；仅在执行前有效。
  Future<void> cancelTask(String taskId) {
    return _runLocked('cancelTask:$taskId', () async {
      await _api.cancelTask(taskId);
      if (!ref.mounted) return;
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    });
  }

  /// 丢弃死信任务：任务进入 DISCARDED 终态，不可再重试。
  Future<void> discardDlqTask(String taskId) {
    return _runLocked('discardDlq:$taskId', () async {
      await _api.discardDlqTask(taskId);
      if (!ref.mounted) return;
      ref.invalidate(adminDlqProvider);
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    });
  }

  /// 每批并发数；避免 30~50 条操作串行等待，也不至于瞬时打满后端。
  static const int _batchConcurrency = 4;

  Future<AdminBatchResult> _runBatch(
    Iterable<String> ids,
    Future<void> Function(String id) action,
  ) async {
    final all = ids.toList(growable: false);
    var successCount = 0;
    final failedIds = <String>[];
    for (var offset = 0; offset < all.length; offset += _batchConcurrency) {
      final batch = all.skip(offset).take(_batchConcurrency).toList();
      final results = await Future.wait(
        batch.map((id) async {
          try {
            await action(id);
            return true;
          } on Object {
            return false;
          }
        }),
      );
      for (var index = 0; index < batch.length; index++) {
        if (results[index]) {
          successCount++;
        } else {
          failedIds.add(batch[index]);
        }
      }
    }
    return (successCount: successCount, failedIds: failedIds);
  }

  /// 受限并发批量重试任务，失败项跳过，结束后统一刷新任务列表。
  Future<AdminBatchResult> batchRetryTasks(Iterable<String> taskIds) async {
    final result = await _runBatch(taskIds, _api.retryTask);
    if (result.successCount > 0) {
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    }
    return result;
  }

  /// 受限并发批量取消任务（仅排队/等待重试态生效），失败项跳过，结束后统一刷新。
  Future<AdminBatchResult> batchCancelTasks(Iterable<String> taskIds) async {
    final result = await _runBatch(taskIds, _api.cancelTask);
    if (result.successCount > 0) {
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    }
    return result;
  }

  /// 受限并发批量重试死信任务，失败项跳过，结束后统一刷新死信与任务列表。
  Future<AdminBatchResult> batchRetryDlq(Iterable<String> taskIds) async {
    final result = await _runBatch(taskIds, _api.retryDlq);
    if (result.successCount > 0) {
      ref.invalidate(adminDlqProvider);
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    }
    return result;
  }

  /// 受限并发批量丢弃死信任务（破坏性，终态不可重试），失败项跳过，结束后统一刷新。
  Future<AdminBatchResult> batchDiscardDlq(Iterable<String> taskIds) async {
    final result = await _runBatch(taskIds, _api.discardDlqTask);
    if (result.successCount > 0) {
      ref.invalidate(adminDlqProvider);
      ref.invalidate(adminTasksProvider);
      ref.invalidate(adminTaskPageProvider);
    }
    return result;
  }

  /// 重试死信队列任务
  Future<void> retryDlq(String taskId) async {
    await _api.retryDlq(taskId);
    // 重试后任务离开死信回到执行链：与丢弃一致，同步刷新死信与任务列表。
    ref.invalidate(adminDlqProvider);
    ref.invalidate(adminTasksProvider);
    ref.invalidate(adminTaskPageProvider);
  }

  Future<AdminConfigEntry> rollbackConfig(String historyId) async {
    final entry = await _api.rollbackConfig(historyId);
    ref.invalidate(adminConfigsProvider);
    ref.invalidate(adminConfigHistoryProvider(entry.key));
    if (entry.key.startsWith('reader.tts.')) {
      ref.invalidate(readerTtsConfigStatusProvider);
    }
    ref.invalidate(realtimeWeatherProvider);
    return entry;
  }

  /// 重算所有用户的存储用量
  Future<int> recalculateStorage() async {
    final count = await _api.recalculateStorage();
    scheduleStorageRelatedRefresh();
    return count;
  }

  Future<AdminStorageLocation> createStorageLocation({
    required String name,
    String mountKey = '',
    required String relativeRoot,
    required String scopeType,
    String? scopeId,
    String? providerType,
    String? externalAccountId,
    bool? directAccessible,
    int? presignTtlSeconds,
  }) async {
    final location = await _api.createStorageLocation(
      name: name,
      mountKey: mountKey,
      relativeRoot: relativeRoot,
      scopeType: scopeType,
      scopeId: scopeId,
      providerType: providerType,
      externalAccountId: externalAccountId,
      directAccessible: directAccessible,
      presignTtlSeconds: presignTtlSeconds,
    );
    scheduleStorageRelatedRefresh();
    return location;
  }

  Future<void> updateStorageLocation({
    required AdminStorageLocation location,
    required bool enabled,
    String? name,
    bool? directAccessible,
    int? presignTtlSeconds,
  }) async {
    await _api.updateStorageLocation(
      id: location.id,
      name: name ?? location.name,
      enabled: enabled,
      directAccessible: directAccessible,
      presignTtlSeconds: presignTtlSeconds,
    );
    scheduleStorageRelatedRefresh();
  }

  Future<void> deleteStorageLocation(String id) {
    return _runLocked('deleteStorageLocation:$id', () async {
      await _api.deleteStorageLocation(id);
      if (!ref.mounted) return;
      scheduleStorageRelatedRefresh();
    });
  }

  Future<AdminStorageLocationProbeResult> probeStorageLocation(
    String id,
  ) async {
    final result = await _api.probeStorageLocation(id);
    scheduleStorageRelatedRefresh();
    return result;
  }

  /// 合并失效存储相关 Provider。
  ///
  /// 创建挂载位置可能同时触发：控制器动作、向导回写、库源 Provider 的
  /// ref.listen 级联。Riverpod 3 下同帧多次 invalidate FutureProvider 会抛
  /// "rebuild multiple times in the same frame"。此处用 epoch + microtask
  /// 把整批失效压成一次。
  void scheduleStorageRelatedRefresh() {
    final epoch = ++_storageRelatedEpoch;
    scheduleMicrotask(() {
      if (!ref.mounted || epoch != _storageRelatedEpoch) {
        return;
      }
      ref.invalidate(adminStorageProvider);
      ref.invalidate(videoStorageLocationsProvider);
      ref.invalidate(videoLibrarySourcesProvider);
    });
  }

  Future<void> updateExternalStorageStatus(String id, String status) async {
    await _api.updateExternalStorageStatus(id, status);
    ref.invalidate(adminExternalStorageProvider);
  }

  Future<String> createExternalStorageAccount({
    required String provider,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    final createdId = await _api.createExternalStorageAccount(
      provider: provider,
      displayName: displayName,
      encryptedCredentials: encryptedCredentials,
    );
    ref.invalidate(adminExternalStorageProvider);
    return createdId;
  }

  Future<List<AdminConnectorOAuthApp>> listConnectorOAuthApps() {
    return _api.listConnectorOAuthApps();
  }

  Future<void> saveConnectorOAuthApp({
    required String connectorCode,
    required String clientId,
    String? clientSecret,
    required String redirectUri,
    required bool enabled,
  }) async {
    await _api.saveConnectorOAuthApp(
      connectorCode: connectorCode,
      clientId: clientId,
      clientSecret: clientSecret,
      redirectUri: redirectUri,
      enabled: enabled,
    );
    ref.invalidate(adminConnectorOAuthAppsProvider);
  }

  Future<void> deleteConnectorOAuthApp(String connectorCode) async {
    await _api.deleteConnectorOAuthApp(connectorCode);
    ref.invalidate(adminConnectorOAuthAppsProvider);
  }

  Future<void> revokeSession(String sessionId) {
    return _runLocked('revokeSession:$sessionId', () async {
      await _api.revokeSession(sessionId);
      if (!ref.mounted) return;
      ref.invalidate(adminSessionsProvider);
      ref.invalidate(adminSessionPageProvider);
    });
  }

  /// 受限并发批量强制下线会话，失败项跳过，结束后统一刷新会话列表。
  Future<AdminBatchResult> batchRevokeSessions(Iterable<String> sessionIds) {
    return _runLocked('batchRevokeSessions', () async {
      final result = await _runBatch(sessionIds, _api.revokeSession);
      if (!ref.mounted) return result;
      if (result.successCount > 0) {
        ref.invalidate(adminSessionsProvider);
        ref.invalidate(adminSessionPageProvider);
      }
      return result;
    });
  }

  Future<int> cleanupSessions(int retentionDays) {
    return _runLocked('cleanupSessions', () async {
      final count = await _api.cleanupSessions(retentionDays);
      if (!ref.mounted) return count;
      ref.invalidate(adminSessionsProvider);
      ref.invalidate(adminSessionPageProvider);
      return count;
    });
  }

  Future<int> cleanupAuditLogs(int retentionDays) {
    return _runLocked('cleanupAuditLogs', () async {
      final count = await _api.cleanupAuditLogs(retentionDays);
      if (!ref.mounted) return count;
      ref.invalidate(adminLogsProvider);
      ref.invalidate(adminLogPageProvider);
      return count;
    });
  }

  Future<int> cleanupLoginAuditLogs(int retentionDays) {
    return _runLocked('cleanupLoginAuditLogs', () async {
      final count = await _api.cleanupLoginAuditLogs(retentionDays);
      if (!ref.mounted) return count;
      ref.invalidate(adminLoginAuditProvider);
      ref.invalidate(adminLoginAuditPageProvider);
      return count;
    });
  }
}
