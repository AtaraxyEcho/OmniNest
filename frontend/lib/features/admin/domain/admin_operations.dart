import 'package:omninest/features/admin/domain/admin_user.dart';

class AdminRoleManagementView {
  const AdminRoleManagementView({
    required this.roles,
    required this.permissions,
  });

  factory AdminRoleManagementView.fromJson(Map<String, dynamic> json) {
    // 内置角色按 超管→管理员→成员→访客 固定次序，自定义角色按编码序殿后。
    final roles =
        _list(json['roles']).map(AdminRoleDetail.fromJson).toList()
          ..sort(_compareAdminRoles);
    return AdminRoleManagementView(
      roles: roles,
      permissions:
          _list(
            json['permissions'],
          ).map(AdminPermissionDetail.fromJson).toList(),
    );
  }

  final List<AdminRoleDetail> roles;
  final List<AdminPermissionDetail> permissions;
}

int _compareAdminRoles(AdminRoleDetail left, AdminRoleDetail right) {
  final leftIndex = AdminRoles.allRoles.indexOf(left.code);
  final rightIndex = AdminRoles.allRoles.indexOf(right.code);
  if (leftIndex != rightIndex) {
    return (leftIndex < 0 ? 99 : leftIndex).compareTo(
      rightIndex < 0 ? 99 : rightIndex,
    );
  }
  return left.code.compareTo(right.code);
}

class AdminRoleDetail {
  const AdminRoleDetail({
    required this.code,
    required this.name,
    required this.description,
    required this.builtIn,
    required this.enabled,
    required this.permissions,
  });

  factory AdminRoleDetail.fromJson(Map<String, dynamic> json) {
    return AdminRoleDetail(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      builtIn: json['builtIn'] == true,
      enabled: json['enabled'] != false,
      permissions: _strings(json['permissions']),
    );
  }

  final String code;
  final String name;
  final String description;
  final bool builtIn;
  final bool enabled;
  final List<String> permissions;
}

/// 新建自定义角色入参。
class AdminCreateRoleInput {
  const AdminCreateRoleInput({
    required this.code,
    required this.name,
    required this.description,
    required this.baseTemplate,
  });

  final String code;
  final String name;
  final String description;

  /// none / member / admin；member 与 admin 克隆对应内置角色权限基线。
  final String baseTemplate;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'code': code,
      'name': name,
      'description': description,
      'baseTemplate': baseTemplate,
    };
  }
}

class AdminPermissionDetail {
  const AdminPermissionDetail({
    required this.code,
    required this.name,
    required this.module,
    required this.description,
    required this.enabled,
  });

  factory AdminPermissionDetail.fromJson(Map<String, dynamic> json) {
    return AdminPermissionDetail(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      module: json['module']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      enabled: json['enabled'] != false,
    );
  }

  final String code;
  final String name;
  final String module;
  final String description;
  final bool enabled;
}

class AdminConfigManagementView {
  const AdminConfigManagementView({required this.items});

  factory AdminConfigManagementView.fromJson(Map<String, dynamic> json) {
    // 按合并后的配置分组顺序排列；同组内严格保留后端 Catalog 定义的逻辑参数顺序。
    final rawItems =
        _list(json['items']).map(AdminConfigEntry.fromJson).toList();
    final indexed = <({int index, AdminConfigEntry entry})>[
      for (var i = 0; i < rawItems.length; i++) (index: i, entry: rawItems[i]),
    ]..sort((left, right) {
      final groupOrder = adminConfigGroupOrder(
        left.entry,
      ).compareTo(adminConfigGroupOrder(right.entry));
      if (groupOrder != 0) {
        return groupOrder;
      }
      return left.index.compareTo(right.index);
    });
    final items = [for (final item in indexed) item.entry];
    return AdminConfigManagementView(items: items);
  }

  final List<AdminConfigEntry> items;
}

int adminConfigGroupOrder(AdminConfigEntry entry) {
  return _adminConfigCategoryOrder(entry.category);
}

int _adminConfigCategoryOrder(String category) {
  return switch (category) {
    'general' => 0,
    'security' => 1,
    'storage' || 'upload' => 2,
    'media' => 3,
    'music' => 4,
    'photo' => 5,
    'reader' => 6,
    'backdrop' => 7,
    'weather' => 8,
    'notification' => 9,
    'auth' => 10,
    _ => 11,
  };
}

class AdminConfigEntry {
  const AdminConfigEntry({
    required this.key,
    required this.value,
    required this.valueType,
    required this.category,
    required this.refreshScope,
    required this.updatedAt,
    this.description = '',
    this.surface = 'GENERAL',
    this.displayCode = '',
    this.editable = true,
    this.sensitive = false,
    this.sensitiveConfigured = false,
    this.allowedValues = const [],
    this.defaultValue = '',
    this.modifiedFromDefault = false,
  });

  factory AdminConfigEntry.fromJson(Map<String, dynamic> json) {
    return AdminConfigEntry(
      key: json['key']?.toString() ?? '',
      value: json['value']?.toString() ?? '',
      valueType: json['valueType']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      refreshScope: json['refreshScope']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      surface: json['surface']?.toString() ?? 'GENERAL',
      displayCode: json['displayCode']?.toString() ?? '',
      editable: json['editable'] != false,
      sensitive: json['sensitive'] == true,
      sensitiveConfigured: json['sensitiveConfigured'] == true,
      allowedValues: _strings(json['allowedValues']),
      defaultValue: json['defaultValue']?.toString() ?? '',
      modifiedFromDefault: json['modifiedFromDefault'] == true,
    );
  }

  final String key;
  final String value;
  final String valueType;
  final String category;
  final String refreshScope;
  final String updatedAt;
  final String description;
  final String surface;
  final String displayCode;
  final bool editable;
  final bool sensitive;
  final bool sensitiveConfigured;
  final List<String> allowedValues;
  final String defaultValue;
  final bool modifiedFromDefault;
}

class AdminConfigHistory {
  const AdminConfigHistory({
    required this.id,
    required this.configKey,
    required this.changedBy,
    required this.createdAt,
    this.oldValue,
    this.newValue,
    this.changeReason,
  });

  factory AdminConfigHistory.fromJson(Map<String, dynamic> json) {
    return AdminConfigHistory(
      id: json['id']?.toString() ?? '',
      configKey: json['configKey']?.toString() ?? '',
      oldValue: json['oldValue']?.toString(),
      newValue: json['newValue']?.toString(),
      changedBy: json['changedBy']?.toString() ?? '',
      changeReason: json['changeReason']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  final String id;
  final String configKey;
  final String? oldValue;
  final String? newValue;
  final String changedBy;
  final String? changeReason;
  final String createdAt;
}

class AdminTaskManagementView {
  const AdminTaskManagementView({required this.items});

  factory AdminTaskManagementView.fromJson(Map<String, dynamic> json) {
    return AdminTaskManagementView(
      items: _list(json['items']).map(AdminTaskRecord.fromJson).toList(),
    );
  }

  final List<AdminTaskRecord> items;
}

class AdminTaskRecord {
  const AdminTaskRecord({
    required this.id,
    required this.taskType,
    this.description = '',
    required this.status,
    required this.progress,
    required this.routingKey,
    required this.errorSummary,
    required this.retryCount,
    required this.createdAt,
    required this.updatedAt,
    this.ownerUserId,
    this.ownerLabel,
  });

  factory AdminTaskRecord.fromJson(Map<String, dynamic> json) {
    return AdminTaskRecord(
      id: json['id']?.toString() ?? '',
      taskType: json['taskType']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      progress: _int(json['progress']),
      routingKey: json['routingKey']?.toString(),
      errorSummary: json['errorSummary']?.toString(),
      retryCount: _int(json['retryCount']),
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
      ownerUserId: json['ownerUserId']?.toString(),
      ownerLabel: json['ownerLabel']?.toString(),
    );
  }

  final String id;
  final String taskType;
  final String description;
  final String status;
  final int progress;
  final String? routingKey;
  final String? errorSummary;
  final int retryCount;
  final String createdAt;
  final String updatedAt;

  /// 任务归属用户。普通用户不再查看任务队列，管理端要靠它把失败任务归到人。
  /// 系统自身发起的任务没有归属，两项为空。
  final String? ownerUserId;
  final String? ownerLabel;

  bool get canRetry =>
      status == 'FAILED' || status == 'CANCELLED' || status == 'DLQ';

  /// 排队与等待重试的任务允许在执行前取消。
  bool get canCancel => status == 'QUEUED' || status == 'RETRY_WAIT';
}

/// 死信队列任务
class AdminDlqTask {
  const AdminDlqTask({
    required this.id,
    required this.taskType,
    required this.status,
    required this.progress,
    required this.updatedAt,
    this.errorSummary,
    this.stackSummary,
  });

  factory AdminDlqTask.fromJson(Map<String, dynamic> json) {
    return AdminDlqTask(
      id: json['id']?.toString() ?? '',
      taskType: json['type']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      progress: _int(json['progress']),
      errorSummary: json['errorSummary']?.toString(),
      stackSummary: json['stackSummary']?.toString(),
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }

  final String id;
  final String taskType;
  final String status;
  final int progress;
  final String? errorSummary;
  final String? stackSummary;
  final String updatedAt;
}

class AdminLogManagementView {
  const AdminLogManagementView({required this.items});

  factory AdminLogManagementView.fromJson(Map<String, dynamic> json) {
    return AdminLogManagementView(
      items: _list(json['items']).map(AdminAuditLog.fromJson).toList(),
    );
  }

  final List<AdminAuditLog> items;
}

/// 当前 API 进程缓存的脱敏运行日志。
class AdminSystemLogItem {
  const AdminSystemLogItem({
    required this.id,
    required this.timestamp,
    required this.level,
    required this.source,
    required this.message,
  });

  factory AdminSystemLogItem.fromJson(Map<String, dynamic> json) {
    return AdminSystemLogItem(
      id: json['id']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? '',
      level: json['level']?.toString() ?? 'INFO',
      source: json['source']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
    );
  }

  final String id;
  final String timestamp;
  final String level;
  final String source;
  final String message;
}

class AdminSystemLogPage {
  const AdminSystemLogPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.levelCounts,
    required this.sources,
  });

  factory AdminSystemLogPage.fromJson(Map<String, dynamic> json) {
    final rawCounts = json['levelCounts'];
    return AdminSystemLogPage(
      items: _list(json['items']).map(AdminSystemLogItem.fromJson).toList(),
      page: _int(json['page']),
      size: _int(json['size']),
      totalElements: _int(json['totalElements']),
      totalPages: _int(json['totalPages']),
      levelCounts:
          rawCounts is Map
              ? rawCounts.map(
                (key, value) => MapEntry(key.toString(), _int(value)),
              )
              : const <String, int>{},
      sources: _strings(json['sources']),
    );
  }

  final List<AdminSystemLogItem> items;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final Map<String, int> levelCounts;
  final List<String> sources;
}

class AdminAuditLog {
  const AdminAuditLog({
    required this.id,
    required this.action,
    this.description = '',
    required this.resourceType,
    required this.ipAddress,
    required this.createdAt,
    this.actorUserId,
    this.actorLabel,
    this.resourceId,
    this.payload = const <String, Object>{},
  });

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) {
    return AdminAuditLog(
      id: json['id']?.toString() ?? '',
      actorUserId: json['actorUserId']?.toString(),
      actorLabel: json['actorLabel']?.toString(),
      action: json['action']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      resourceType: json['resourceType']?.toString() ?? '',
      resourceId: json['resourceId']?.toString(),
      ipAddress: json['ipAddress']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
      payload: _payloadMap(json['payload']),
    );
  }

  final String id;
  final String? actorUserId;

  /// 操作者显示名：优先昵称回退账号名；历史脏数据缺失时为空。
  final String? actorLabel;
  final String action;
  final String description;
  final String? resourceId;
  final String resourceType;
  final String ipAddress;
  final String createdAt;

  /// 扩展负载：变更前后值、原因、requestId 等已在服务端掩码的信息。
  /// 值为 null 的键不收录；旧数据没有 payload 时为空 Map。
  final Map<String, Object> payload;
}

/// 解析审计扩展负载；非对象或缺失时回退空 Map，值为 null 的键丢弃。
Map<String, Object> _payloadMap(Object? value) {
  if (value is! Map) {
    return const <String, Object>{};
  }
  final result = <String, Object>{};
  value.forEach((key, entryValue) {
    if (entryValue != null) {
      result[key.toString()] = entryValue;
    }
  });
  return result;
}

/// 存储、外部存储与会话/登录审计域模型。

class AdminStorageManagementView {
  const AdminStorageManagementView({
    required this.buckets,
    this.locations = const [],
    this.trustedMounts = const [],
  });

  factory AdminStorageManagementView.fromJson(Map<String, dynamic> json) {
    return AdminStorageManagementView(
      buckets: _list(json['buckets']).map(AdminBucketItem.fromJson).toList(),
    );
  }

  final List<AdminBucketItem> buckets;

  /// 本地只读存储位置，来自 `/admin/storage/locations`。
  final List<AdminStorageLocation> locations;

  /// 部署可信挂载，来自 `/admin/storage/mounts`。
  final List<AdminTrustedMount> trustedMounts;
}

class AdminTrustedMount {
  const AdminTrustedMount({
    required this.mountKey,
    required this.displayName,
    required this.available,
  });

  factory AdminTrustedMount.fromJson(Map<String, dynamic> json) {
    return AdminTrustedMount(
      mountKey: json['mountKey']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      available: json['available'] == true,
    );
  }

  final String mountKey;
  final String displayName;
  final bool available;
}

class AdminStorageDirectory {
  const AdminStorageDirectory({
    required this.nodeId,
    required this.name,
    required this.relativePath,
    required this.hasChildren,
  });

  factory AdminStorageDirectory.fromJson(Map<String, dynamic> json) {
    return AdminStorageDirectory(
      nodeId: json['nodeId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      relativePath: json['relativePath']?.toString() ?? '.',
      hasChildren: json['hasChildren'] == true,
    );
  }

  final String nodeId;
  final String name;
  final String relativePath;
  final bool hasChildren;
}

class AdminStorageLocation {
  const AdminStorageLocation({
    required this.id,
    required this.name,
    required this.providerType,
    required this.managementMode,
    required this.mountKey,
    required this.relativeRoot,
    required this.scopeType,
    required this.enabled,
    required this.healthStatus,
    required this.nodeId,
    this.externalAccountId,
    this.directAccessible = false,
    this.presignTtlSeconds = 7200,
  });

  factory AdminStorageLocation.fromJson(Map<String, dynamic> json) {
    final ttl = _int(json['presignTtlSeconds']);
    return AdminStorageLocation(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      providerType: json['providerType']?.toString() ?? '',
      managementMode: json['managementMode']?.toString() ?? '',
      mountKey: json['mountKey']?.toString() ?? '',
      relativeRoot: json['relativeRoot']?.toString() ?? '.',
      scopeType: json['scopeType']?.toString() ?? '',
      enabled: json['enabled'] == true,
      healthStatus: json['healthStatus']?.toString() ?? 'UNAVAILABLE',
      nodeId: json['nodeId']?.toString() ?? '',
      externalAccountId: json['externalAccountId']?.toString(),
      directAccessible: json['directAccessible'] == true,
      presignTtlSeconds: ttl > 0 ? ttl : 7200,
    );
  }

  final String id;
  final String name;
  final String providerType;
  final String managementMode;
  final String mountKey;
  final String relativeRoot;
  final String scopeType;
  final bool enabled;
  final String healthStatus;
  final String nodeId;
  final String? externalAccountId;
  final bool directAccessible;
  final int presignTtlSeconds;

  bool get isS3External => providerType.toUpperCase() == 'S3_EXTERNAL';
  bool get isRcloneExternal => providerType.toUpperCase() == 'RCLONE_EXTERNAL';
  bool get isRemote => isS3External || isRcloneExternal;
}

class AdminStorageLocationProbeResult {
  const AdminStorageLocationProbeResult({
    required this.locationId,
    required this.providerType,
    required this.healthStatus,
    required this.reachable,
    required this.latencyMs,
    required this.message,
  });

  factory AdminStorageLocationProbeResult.fromJson(Map<String, dynamic> json) {
    return AdminStorageLocationProbeResult(
      locationId: json['locationId']?.toString() ?? '',
      providerType: json['providerType']?.toString() ?? '',
      healthStatus: json['healthStatus']?.toString() ?? 'UNAVAILABLE',
      reachable: json['reachable'] == true,
      latencyMs: _int(json['latencyMs']),
      message: json['message']?.toString() ?? '',
    );
  }

  final String locationId;
  final String providerType;
  final String healthStatus;
  final bool reachable;
  final int latencyMs;
  final String message;
}

class AdminBucketItem {
  const AdminBucketItem({
    required this.name,
    required this.purpose,
    required this.status,
  });

  factory AdminBucketItem.fromJson(Map<String, dynamic> json) {
    return AdminBucketItem(
      name: json['name']?.toString() ?? '',
      purpose: json['purpose']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
    );
  }

  final String name;
  final String purpose;
  final String status;
}

class AdminExternalStorageView {
  const AdminExternalStorageView({required this.items});

  factory AdminExternalStorageView.fromJson(Map<String, dynamic> json) {
    return AdminExternalStorageView(
      items:
          _list(json['items']).map(AdminExternalStorageItem.fromJson).toList(),
    );
  }

  final List<AdminExternalStorageItem> items;
}

class AdminExternalStorageItem {
  const AdminExternalStorageItem({
    required this.id,
    required this.ownerUserId,
    required this.provider,
    required this.displayName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory AdminExternalStorageItem.fromJson(Map<String, dynamic> json) {
    return AdminExternalStorageItem(
      id: json['id']?.toString() ?? '',
      ownerUserId: json['ownerUserId']?.toString() ?? '',
      provider: json['provider']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }

  final String id;
  final String ownerUserId;
  final String provider;
  final String displayName;
  final String status;
  final String createdAt;
  final String updatedAt;
}

class AdminConnectorOAuthApp {
  const AdminConnectorOAuthApp({
    required this.id,
    required this.connectorCode,
    required this.clientId,
    required this.redirectUri,
    required this.enabled,
    required this.updatedAt,
  });

  factory AdminConnectorOAuthApp.fromJson(Map<String, dynamic> json) {
    return AdminConnectorOAuthApp(
      id: json['id']?.toString() ?? '',
      connectorCode: json['connectorCode']?.toString() ?? '',
      clientId: json['clientId']?.toString() ?? '',
      redirectUri: json['redirectUri']?.toString() ?? '',
      enabled: json['enabled'] == true,
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }

  final String id;
  final String connectorCode;
  final String clientId;
  final String redirectUri;
  final bool enabled;
  final String updatedAt;
}

// ── 会话管理 ──────────────────────────────────────────────────────────

class AdminSessionManagementView {
  const AdminSessionManagementView({required this.items});

  factory AdminSessionManagementView.fromJson(Map<String, dynamic> json) {
    return AdminSessionManagementView(
      items: _list(json['items']).map(AdminSessionItem.fromJson).toList(),
    );
  }

  final List<AdminSessionItem> items;
}

class AdminSessionItem {
  const AdminSessionItem({
    required this.id,
    required this.userId,
    required this.clientPlatform,
    required this.ipAddress,
    required this.issuedAt,
    required this.expiresAt,
    required this.lastActiveAt,
    this.username,
    this.deviceId,
    this.deviceName,
    this.revokedAt,
    this.revokeReason,
    this.current = false,
  });

  factory AdminSessionItem.fromJson(Map<String, dynamic> json) {
    return AdminSessionItem(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      username: json['username']?.toString(),
      clientPlatform: json['clientPlatform']?.toString() ?? '',
      deviceId: json['deviceId']?.toString(),
      deviceName: json['deviceName']?.toString(),
      ipAddress: json['ipAddress']?.toString() ?? '',
      issuedAt: json['issuedAt']?.toString() ?? '',
      expiresAt: json['expiresAt']?.toString() ?? '',
      lastActiveAt: json['lastActiveAt']?.toString() ?? '',
      revokedAt: json['revokedAt']?.toString(),
      revokeReason: json['revokeReason']?.toString(),
      current: json['current'] == true,
    );
  }

  AdminSessionItem copyWith({bool? current}) {
    return AdminSessionItem(
      id: id,
      userId: userId,
      username: username,
      clientPlatform: clientPlatform,
      deviceId: deviceId,
      deviceName: deviceName,
      ipAddress: ipAddress,
      issuedAt: issuedAt,
      expiresAt: expiresAt,
      lastActiveAt: lastActiveAt,
      revokedAt: revokedAt,
      revokeReason: revokeReason,
      current: current ?? this.current,
    );
  }

  final String id;
  final String userId;
  final String? username;
  final String clientPlatform;
  final String? deviceId;
  final String? deviceName;
  final String ipAddress;
  final String issuedAt;
  final String expiresAt;
  final String lastActiveAt;
  final String? revokedAt;
  final String? revokeReason;
  final bool current;

  bool get isRevoked => revokedAt != null && revokedAt!.isNotEmpty;

  bool get isExpired {
    final expires = DateTime.tryParse(expiresAt);
    return !isRevoked &&
        expires != null &&
        expires.isBefore(DateTime.now().toUtc());
  }

  bool get isInactive => isRevoked || isExpired;

  bool get isActive => !isInactive;
}

// ── 登录日志 ──────────────────────────────────────────────────────────

class AdminLoginAuditView {
  const AdminLoginAuditView({required this.items});

  factory AdminLoginAuditView.fromJson(Map<String, dynamic> json) {
    return AdminLoginAuditView(
      items: _list(json['items']).map(AdminLoginAuditItem.fromJson).toList(),
    );
  }

  final List<AdminLoginAuditItem> items;
}

class AdminLoginAuditItem {
  const AdminLoginAuditItem({
    required this.id,
    required this.username,
    required this.loginResult,
    required this.clientPlatform,
    required this.ipAddress,
    required this.createdAt,
    this.userId,
    this.userAgent,
    this.failureReason,
  });

  factory AdminLoginAuditItem.fromJson(Map<String, dynamic> json) {
    return AdminLoginAuditItem(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString(),
      username: json['username']?.toString() ?? '',
      loginResult: json['loginResult']?.toString() ?? '',
      clientPlatform: json['clientPlatform']?.toString() ?? '',
      ipAddress: json['ipAddress']?.toString() ?? '',
      userAgent: json['userAgent']?.toString(),
      failureReason: json['failureReason']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  final String id;
  final String? userId;
  final String username;
  final String loginResult;
  final String clientPlatform;
  final String ipAddress;
  final String? userAgent;
  final String? failureReason;
  final String createdAt;
}

List<Map<String, dynamic>> _list(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value.whereType<Map<String, dynamic>>().toList();
}

List<String> _strings(Object? value) {
  if (value is! List) {
    return const [];
  }
  return value.map((item) => item.toString()).toList();
}

int _int(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

/// 全站分享链接审计行。
class AdminFileShareLink {
  const AdminFileShareLink({
    required this.id,
    required this.ownerUserId,
    required this.ownerUsername,
    required this.resourceType,
    required this.resourceId,
    required this.resourceName,
    required this.status,
    required this.accessCount,
    this.maxAccessCount,
    this.expiresAt,
    this.disabledAt,
    this.createdAt,
  });

  factory AdminFileShareLink.fromJson(Map<String, dynamic> json) {
    return AdminFileShareLink(
      id: json['id']?.toString() ?? '',
      ownerUserId: json['ownerUserId']?.toString() ?? '',
      ownerUsername: json['ownerUsername']?.toString() ?? '',
      resourceType: json['resourceType']?.toString() ?? '',
      resourceId: json['resourceId']?.toString() ?? '',
      resourceName: json['resourceName']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      accessCount: (json['accessCount'] as num?)?.toInt() ?? 0,
      maxAccessCount: (json['maxAccessCount'] as num?)?.toInt(),
      expiresAt: _adminDate(json['expiresAt']),
      disabledAt: _adminDate(json['disabledAt']),
      createdAt: _adminDate(json['createdAt']),
    );
  }

  final String id;
  final String ownerUserId;
  final String ownerUsername;
  final String resourceType;
  final String resourceId;
  final String resourceName;
  final String status;
  final int accessCount;
  final int? maxAccessCount;
  final DateTime? expiresAt;
  final DateTime? disabledAt;
  final DateTime? createdAt;
}

/// 本地媒体库中已不可用的条目。
class AdminUnavailableMedia {
  const AdminUnavailableMedia({
    required this.videoItemId,
    required this.fileNodeId,
    required this.librarySourceId,
    required this.title,
    required this.availabilityStatus,
    required this.missingConfirmations,
    this.missingSince,
  });

  factory AdminUnavailableMedia.fromJson(Map<String, dynamic> json) {
    return AdminUnavailableMedia(
      videoItemId: json['videoItemId']?.toString() ?? '',
      fileNodeId: json['fileNodeId']?.toString() ?? '',
      librarySourceId: json['librarySourceId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      availabilityStatus: json['availabilityStatus']?.toString() ?? '',
      missingConfirmations:
          (json['missingConfirmations'] as num?)?.toInt() ?? 0,
      missingSince: _adminDate(json['missingSince']),
    );
  }

  final String videoItemId;
  final String fileNodeId;
  final String librarySourceId;
  final String title;
  final String availabilityStatus;
  final int missingConfirmations;
  final DateTime? missingSince;
}

/// GeoNames 数据集导入任务创建结果。
class AdminGeoImportResult {
  const AdminGeoImportResult({
    required this.taskId,
    required this.datasetId,
    required this.datasetVersion,
  });

  factory AdminGeoImportResult.fromJson(Map<String, dynamic> json) {
    return AdminGeoImportResult(
      taskId: json['taskId']?.toString() ?? '',
      datasetId: json['datasetId']?.toString() ?? '',
      datasetVersion: json['datasetVersion']?.toString() ?? '',
    );
  }

  final String taskId;
  final String datasetId;
  final String datasetVersion;
}

/// 存量照片位置回填任务创建结果。
class AdminGeoBackfillResult {
  const AdminGeoBackfillResult({required this.taskId, required this.reused});

  factory AdminGeoBackfillResult.fromJson(Map<String, dynamic> json) {
    return AdminGeoBackfillResult(
      taskId: json['taskId']?.toString() ?? '',
      reused: json['reused'] == true,
    );
  }

  final String taskId;

  /// 已有活跃回填任务时复用原任务。
  final bool reused;
}

/// 共享空间角色能力矩阵行。
class AdminSharedSpacePermission {
  const AdminSharedSpacePermission({
    required this.roleId,
    required this.roleCode,
    required this.canBrowse,
    required this.canUpload,
    required this.canDownload,
    required this.canDeleteOwn,
    required this.canDeleteAny,
    required this.canMoveTo,
    required this.canMoveFrom,
    required this.canCreateFolder,
  });

  factory AdminSharedSpacePermission.fromJson(Map<String, dynamic> json) {
    bool flag(String key) => json[key] == true;
    return AdminSharedSpacePermission(
      roleId: json['roleId']?.toString() ?? '',
      roleCode: json['roleCode']?.toString() ?? '',
      canBrowse: flag('canBrowse'),
      canUpload: flag('canUpload'),
      canDownload: flag('canDownload'),
      canDeleteOwn: flag('canDeleteOwn'),
      canDeleteAny: flag('canDeleteAny'),
      canMoveTo: flag('canMoveTo'),
      canMoveFrom: flag('canMoveFrom'),
      canCreateFolder: flag('canCreateFolder'),
    );
  }

  final String roleId;
  final String roleCode;
  final bool canBrowse;
  final bool canUpload;
  final bool canDownload;
  final bool canDeleteOwn;
  final bool canDeleteAny;
  final bool canMoveTo;
  final bool canMoveFrom;
  final bool canCreateFolder;

  AdminSharedSpacePermission copyWith({
    bool? canBrowse,
    bool? canUpload,
    bool? canDownload,
    bool? canDeleteOwn,
    bool? canDeleteAny,
    bool? canMoveTo,
    bool? canMoveFrom,
    bool? canCreateFolder,
  }) {
    return AdminSharedSpacePermission(
      roleId: roleId,
      roleCode: roleCode,
      canBrowse: canBrowse ?? this.canBrowse,
      canUpload: canUpload ?? this.canUpload,
      canDownload: canDownload ?? this.canDownload,
      canDeleteOwn: canDeleteOwn ?? this.canDeleteOwn,
      canDeleteAny: canDeleteAny ?? this.canDeleteAny,
      canMoveTo: canMoveTo ?? this.canMoveTo,
      canMoveFrom: canMoveFrom ?? this.canMoveFrom,
      canCreateFolder: canCreateFolder ?? this.canCreateFolder,
    );
  }

  Set<String> get enabledCapabilities => {
    if (canBrowse) 'browse',
    if (canUpload) 'upload',
    if (canDownload) 'download',
    if (canDeleteOwn) 'deleteOwn',
    if (canDeleteAny) 'deleteAny',
    if (canMoveTo) 'moveTo',
    if (canMoveFrom) 'moveFrom',
    if (canCreateFolder) 'createFolder',
  };

  bool sameCapabilities(AdminSharedSpacePermission other) {
    return roleId == other.roleId &&
        enabledCapabilities.length == other.enabledCapabilities.length &&
        enabledCapabilities.containsAll(other.enabledCapabilities);
  }
}

DateTime? _adminDate(Object? value) {
  final text = value?.toString();
  if (text == null || text.isEmpty) {
    return null;
  }
  return DateTime.tryParse(text)?.toLocal();
}
