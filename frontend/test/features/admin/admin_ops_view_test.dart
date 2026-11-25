import 'package:flutter_test/flutter_test.dart';
import 'package:omninest/features/admin/domain/admin_ops_view.dart';

/// 运维区页签的唯一契约：视图 ↔ URL 必须双向可逆。
///
/// 旧实现丢过一次用户点击（点系统日志落到登录日志），这里把「写出去的
/// 地址一定能解析回同一个视图」固化成断言，后续加视图先过这条。
void main() {
  Uri uriOf(String location) => Uri.parse(location);

  test('每个视图的规范地址都能解析回自身', () {
    for (final view in AdminOpsView.values) {
      expect(
        AdminOpsView.fromUri(uriOf(view.location)),
        view,
        reason: '${view.name} 的地址 ${view.location} 反解失败',
      );
    }
  });

  test('旧 ?tab= 深链继续落到系统日志与操作审计', () {
    expect(
      AdminOpsView.fromUri(uriOf('/admin/logs?tab=system')),
      AdminOpsView.systemLogs,
    );
    expect(
      AdminOpsView.fromUri(uriOf('/admin/logs?tab=audit')),
      AdminOpsView.operationAudit,
    );
  });

  test('旧路径段 /admin/dlq 与 /admin/login-audit 仍精确命中', () {
    expect(AdminOpsView.fromUri(uriOf('/admin/dlq')), AdminOpsView.deadLetters);
    expect(
      AdminOpsView.fromUri(uriOf('/admin/login-audit')),
      AdminOpsView.signInAudit,
    );
  });

  test('日志区缺省落在操作审计', () {
    expect(
      AdminOpsView.fromUri(uriOf('/admin/logs')),
      AdminOpsView.operationAudit,
    );
    expect(AdminOpsView.fromUri(uriOf('/admin/ops')), AdminOpsView.tasks);
  });

  test('非运维分区返回 null，避免误吞其它分区', () {
    for (final location in [
      '/admin/overview',
      '/admin/users',
      '/admin/roles',
      '/admin/config',
    ]) {
      expect(AdminOpsView.fromUri(uriOf(location)), isNull, reason: location);
    }
  });

  test('任务状态筛选只在任务视图生效', () {
    expect(
      AdminOpsView.taskStatusFromUri(uriOf('/admin/tasks?filter=running')),
      'RUNNING',
    );
    expect(
      AdminOpsView.taskStatusFromUri(uriOf('/admin/tasks?filter=dlq')),
      isNull,
    );
    expect(AdminOpsView.taskStatusFromUri(uriOf('/admin/tasks')), isNull);
    expect(
      AdminOpsView.taskStatusFromUri(uriOf('/admin/logs?filter=failed')),
      isNull,
    );
  });

  test('8 个视图归到 4 段一级分段，二级下标与视图互逆', () {
    const expected = <AdminOpsView, AdminOpsSegment>{
      AdminOpsView.tasks: AdminOpsSegment.tasks,
      AdminOpsView.deadLetters: AdminOpsSegment.tasks,
      AdminOpsView.operationAudit: AdminOpsSegment.logs,
      AdminOpsView.signInAudit: AdminOpsSegment.logs,
      AdminOpsView.shareLinks: AdminOpsSegment.logs,
      AdminOpsView.systemLogs: AdminOpsSegment.logs,
      AdminOpsView.sessions: AdminOpsSegment.sessions,
      AdminOpsView.maintenance: AdminOpsSegment.maintenance,
    };
    for (final entry in expected.entries) {
      expect(entry.key.segment, entry.value, reason: entry.key.name);
    }

    for (final view in [AdminOpsView.tasks, AdminOpsView.deadLetters]) {
      expect(AdminOpsView.tasksViewForTab(view.tabIndex), view);
    }
    for (final view in [
      AdminOpsView.operationAudit,
      AdminOpsView.signInAudit,
      AdminOpsView.shareLinks,
      AdminOpsView.systemLogs,
    ]) {
      expect(AdminOpsView.logsViewForTab(view.tabIndex), view);
    }
  });

  test('每段的默认落点是该段第一个视图', () {
    expect(AdminOpsSegment.tasks.defaultView, AdminOpsView.tasks);
    expect(AdminOpsSegment.logs.defaultView, AdminOpsView.operationAudit);
    expect(AdminOpsSegment.sessions.defaultView, AdminOpsView.sessions);
    expect(AdminOpsSegment.maintenance.defaultView, AdminOpsView.maintenance);
  });

  test('状态筛选深链与任务页缺省地址保持一致', () {
    expect(AdminOpsView.tasksLocation(), '/admin/tasks');
    expect(
      AdminOpsView.tasksLocation(filter: 'running'),
      '/admin/tasks?filter=running',
    );
  });
}
