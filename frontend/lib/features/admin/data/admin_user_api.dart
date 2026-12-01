import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/features/admin/data/admin_api_response.dart';
import 'package:omninest/features/admin/domain/admin_user.dart';

class AdminUserApi {
  const AdminUserApi(this.apiClient);

  final ApiClient apiClient;

  Future<({List<AdminUser> items, int total})> listUsers({
    int page = 0,
    int size = 50,
    String query = '',
    String role = 'ALL',
    String status = 'ALL',
    String sort = 'username',
    String dir = 'asc',
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/admin/users',
      queryParameters: {
        'page': page,
        'size': size,
        if (query.trim().isNotEmpty) 'query': query.trim(),
        if (role.isNotEmpty && role != 'ALL') 'role': role,
        if (status.isNotEmpty && status != 'ALL') 'status': status,
        'sort': sort,
        'dir': dir,
      },
    );
    return parseUserPageResponse(response.data);
  }

  Future<AdminUser> createUser(AdminCreateUserInput input) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/admin/users',
      data: input.toJson(),
    );
    return parseUserResponse(response.data);
  }

  Future<AdminUser> updateUserStatus(String userId, String status) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/admin/users/$userId/status',
      data: {'status': status},
    );
    return parseUserResponse(response.data);
  }

  Future<AdminUser> updateUserProfile({
    required String userId,
    required String displayName,
    required String? email,
    bool? requirePasswordChange,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/admin/users/$userId/profile',
      data: {
        'displayName': displayName,
        'email': email ?? '',
        if (requirePasswordChange != null)
          'requirePasswordChange': requirePasswordChange,
      },
    );
    return parseUserResponse(response.data);
  }

  Future<AdminUser> updateUserRoles(String userId, Set<String> roles) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/admin/users/$userId/roles',
      data: {'roles': roles.toList()},
    );
    return parseUserResponse(response.data);
  }

  Future<AdminUser> updateUserQuota(String userId, int quotaBytes) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/admin/users/$userId/quota',
      data: {'quotaBytes': quotaBytes},
    );
    return parseUserResponse(response.data);
  }

  Future<int> batchUpdateQuota(List<String> userIds, int quotaBytes) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/admin/users/quota/batch',
      data: {'userIds': userIds, 'quotaBytes': quotaBytes},
    );
    final envelope = parseEnvelope(response.data);
    final data = envelope['data'];
    if (data is int) return data;
    if (data is num) return data.toInt();
    return int.tryParse(data?.toString() ?? '') ?? 0;
  }

  /// 批量更新用户状态（启用/禁用）：逐项执行，失败项及原因逐项返回。
  Future<
    ({
      int successCount,
      List<String> failedIds,
      Map<String, String> failureReasons,
    })
  >
  batchUpdateUserStatus(List<String> userIds, String status) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/admin/users/status/batch',
      data: {'userIds': userIds, 'status': status},
    );
    final data = parseData(response.data);
    final successCount = (data['successCount'] as num?)?.toInt() ?? 0;
    final failedIds =
        (data['failedIds'] as List? ?? [])
            .map((item) => item.toString())
            .toList();
    final failureReasons = <String, String>{};
    final rawReasons = data['failureReasons'];
    if (rawReasons is Map) {
      rawReasons.forEach((key, value) {
        if (key != null && value != null) {
          failureReasons[key.toString()] = value.toString();
        }
      });
    }
    return (
      successCount: successCount,
      failedIds: failedIds,
      failureReasons: failureReasons,
    );
  }

  /// 删除空账户用户；后端对自我删除、SUPER_ADMIN 与仍有内容归属的账户
  /// 返回业务错误，由调用方原样展示。
  Future<void> deleteUser(String userId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/admin/users/$userId',
    );
    parseEnvelope(response.data);
  }

  /// 重置用户两步验证：清除动态口令秘钥与备份码。用于认证器丢失或凭据加密密钥轮换后的恢复。
  Future<void> resetTwoFactor(String userId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/admin/users/$userId/2fa',
    );
    parseEnvelope(response.data);
  }

  /// 管理员重置目标用户密码；后端撤销目标用户会话并拒绝自重置。
  Future<void> resetUserPassword({
    required String userId,
    required String newPassword,
    required bool requirePasswordChange,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/admin/users/$userId/password',
      data: {
        'newPassword': newPassword,
        'requirePasswordChange': requirePasswordChange,
      },
    );
    parseEnvelope(response.data);
  }

  ({List<AdminUser> items, int total}) parseUserPageResponse(
    Map<String, dynamic>? body,
  ) {
    final data = parseData(body);
    final items = data['items'];
    if (items is! List) {
      throw const AppException(code: 'INVALID_RESPONSE', message: '用户列表格式不正确');
    }
    final users =
        items.whereType<Map<String, dynamic>>().map(_parseUser).toList();
    final total = (data['totalElements'] as num?)?.toInt() ?? users.length;
    return (items: users, total: total);
  }

  AdminUser parseUserResponse(Map<String, dynamic>? body) {
    return _parseUser(parseData(body));
  }

  AdminUser _parseUser(Map<String, dynamic> json) {
    final rawAvatar = json['avatarUrl']?.toString();
    final resolvedAvatar = apiClient.resolveNullableUrl(rawAvatar);
    if (resolvedAvatar == rawAvatar) {
      return AdminUser.fromJson(json);
    }
    return AdminUser.fromJson({...json, 'avatarUrl': resolvedAvatar});
  }

  Map<String, dynamic> parseData(Map<String, dynamic>? body) {
    return parseAdminData(
      body,
      defaultErrorCode: 'ADMIN_USER_ERROR',
      defaultMessage: '用户操作失败',
      invalidDataMessage: '用户响应格式不正确',
    );
  }

  Map<String, dynamic> parseEnvelope(Map<String, dynamic>? body) {
    return parseAdminEnvelope(
      body,
      defaultErrorCode: 'ADMIN_USER_ERROR',
      defaultMessage: '用户操作失败',
    );
  }
}
