import 'admin_section.dart';

/// 运维区顶部的一级分段（4 段）。
///
/// 7 个视图是 URL 的精度，4 段是眼睛看到的层级：死信归在「任务」下、
/// 系统日志归在「日志」下，由各页自己的二级分段切换。一级只保留
/// 「换数据集」的四件大事，避免 7 段在 1180px 内容槽里横向溢出。
enum AdminOpsSegment {
  tasks,
  logs,
  sessions,
  maintenance;

  /// 点这一段的默认落点（深链地址）。
  AdminOpsView get defaultView => switch (this) {
    AdminOpsSegment.tasks => AdminOpsView.tasks,
    AdminOpsSegment.logs => AdminOpsView.operationAudit,
    AdminOpsSegment.sessions => AdminOpsView.sessions,
    AdminOpsSegment.maintenance => AdminOpsView.maintenance,
  };
}

/// 运维区 7 个视图与 URL 的唯一映射。
///
/// 旧实现把页签存在 `_DesktopOperationsHubState._tab` 里，URL 只记录粗粒度
/// 分区：点击「系统日志」先本地切页签、再回写 `/admin/logs`，随后
/// `didUpdateWidget` 又从 URL 反推页签，于是被重置成「登录日志」。
/// 这里把「视图 → 路径 + 查询参数」与反向解析收敛成两个纯函数，页签状态
/// 只由 URL 决定，点击、深链与浏览器前进后退走同一条解析路径。
enum AdminOpsView {
  tasks(section: AdminSection.tasks),
  deadLetters(section: AdminSection.tasks),
  operationAudit(section: AdminSection.logs),
  signInAudit(section: AdminSection.logs),
  shareLinks(section: AdminSection.logs),
  systemLogs(section: AdminSection.logs),
  sessions(section: AdminSection.sessions),
  maintenance(section: AdminSection.maintenance);

  const AdminOpsView({required this.section});

  /// 视图所属的粗粒度分区，决定侧栏激活态与权限码。
  final AdminSection section;

  /// 视图落在哪一段一级分段下。
  AdminOpsSegment get segment => switch (this) {
    AdminOpsView.tasks || AdminOpsView.deadLetters => AdminOpsSegment.tasks,
    AdminOpsView.operationAudit ||
    AdminOpsView.signInAudit ||
    AdminOpsView.shareLinks ||
    AdminOpsView.systemLogs => AdminOpsSegment.logs,
    AdminOpsView.sessions => AdminOpsSegment.sessions,
    AdminOpsView.maintenance => AdminOpsSegment.maintenance,
  };

  /// 任务页二级分段（0=任务列表，1=死信队列）对应的视图。
  static AdminOpsView tasksViewForTab(int index) =>
      index == 1 ? AdminOpsView.deadLetters : AdminOpsView.tasks;

  /// 日志页二级分段（操作审计 / 登录记录 / 分享链接 / 系统日志）。
  static AdminOpsView logsViewForTab(int index) => switch (index) {
    0 => AdminOpsView.operationAudit,
    1 => AdminOpsView.signInAudit,
    2 => AdminOpsView.shareLinks,
    _ => AdminOpsView.systemLogs,
  };

  /// 视图在所属页面的二级分段下标；给页面传 `initialTab` 用。
  int get tabIndex => switch (this) {
    AdminOpsView.tasks => 0,
    AdminOpsView.deadLetters => 1,
    AdminOpsView.operationAudit => 0,
    AdminOpsView.signInAudit => 1,
    AdminOpsView.shareLinks => 2,
    AdminOpsView.systemLogs => 3,
    AdminOpsView.sessions => 0,
    AdminOpsView.maintenance => 0,
  };

  /// 规范深链。旧段（`/admin/dlq`、`/admin/login-audit`）只解析不生成，
  /// 保证地址栏在点击后朝向唯一写法收敛。
  String get location => switch (this) {
    AdminOpsView.tasks => '/admin/tasks',
    AdminOpsView.deadLetters => '/admin/tasks?filter=dlq',
    AdminOpsView.operationAudit => '/admin/logs?view=audit',
    AdminOpsView.signInAudit => '/admin/logs?view=signin',
    AdminOpsView.shareLinks => '/admin/logs?view=shares',
    AdminOpsView.systemLogs => '/admin/logs?view=system',
    AdminOpsView.sessions => '/admin/sessions',
    AdminOpsView.maintenance => '/admin/maintenance',
  };

  /// 解析 URL；不是运维区的地址返回 null，由调用方决定回落。
  static AdminOpsView? fromUri(Uri uri) {
    final segment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
    // 旧书签没有查询参数，只能靠路径段区分具体视图。
    if (segment == 'dlq') {
      return AdminOpsView.deadLetters;
    }
    if (segment == 'login-audit') {
      return AdminOpsView.signInAudit;
    }
    final query = uri.queryParameters;
    // 旧链接用 `?tab=system|audit` 表达页签，继续兼容但不写回。
    final legacyTab = switch (query['tab']) {
      'system' => 'system',
      'audit' => 'audit',
      _ => null,
    };
    final viewKey = query['view'] ?? legacyTab;
    return switch (AdminSection.fromPathSegment(segment)) {
      AdminSection.tasks =>
        query['filter'] == 'dlq'
            ? AdminOpsView.deadLetters
            : AdminOpsView.tasks,
      AdminSection.logs => switch (viewKey) {
        'signin' => AdminOpsView.signInAudit,
        'shares' => AdminOpsView.shareLinks,
        'system' => AdminOpsView.systemLogs,
        _ => AdminOpsView.operationAudit,
      },
      AdminSection.sessions => AdminOpsView.sessions,
      AdminSection.maintenance => AdminOpsView.maintenance,
      _ => null,
    };
  }

  /// 任务页 `?filter=` 的状态码；`all`/`dlq`/缺省都表示不按状态过滤。
  static String? taskStatusFromUri(Uri uri) {
    if (fromUri(uri) != AdminOpsView.tasks) {
      return null;
    }
    final filter = uri.queryParameters['filter'];
    if (filter == null || filter.isEmpty || filter == 'all') {
      return null;
    }
    return filter.toUpperCase();
  }

  /// 任务页带状态筛选的深链；维护页「进行中任务」等入口复用。
  static String tasksLocation({String filter = 'all'}) {
    return filter == 'all'
        ? AdminOpsView.tasks.location
        : '/admin/tasks?filter=$filter';
  }
}
