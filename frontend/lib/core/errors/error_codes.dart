/// 稳定错误码：data 层只抛码，presentation 用 l10n 映射文案。
abstract final class AppErrorCodes {
  static const invalidResponse = 'INVALID_RESPONSE';
  static const emptyResponse = 'EMPTY_RESPONSE';
  static const operationFailed = 'OPERATION_FAILED';
  static const networkTimeout = 'NETWORK_TIMEOUT';
  static const networkError = 'NETWORK_ERROR';
  static const unknown = 'UNKNOWN';
  static const needPassword = 'NEED_PASSWORD';
  static const shareSessionInvalid = 'SHARE_SESSION_INVALID';
  static const unnamedFile = 'UNNAMED_FILE';
  static const unnamedResource = 'UNNAMED_RESOURCE';
  static const uploadUrlMissing = 'UPLOAD_URL_MISSING';
  static const uploadRebindSizeMismatch = 'UPLOAD_REBIND_SIZE_MISMATCH';
  static const versionUploadIncomplete = 'VERSION_UPLOAD_INCOMPLETE';
  static const securityScanFailed = 'SECURITY_SCAN_FAILED';
  static const passwordInvalid = 'PASSWORD_INVALID';
  static const oldPasswordInvalid = 'OLD_PASSWORD_INVALID';
  static const sharePasswordRequired = 'SHARE_PASSWORD_REQUIRED';
  static const forbidden = 'FORBIDDEN';

  /// 服务端乐观锁版本不匹配（reader 批注/笔记更新）。
  static const conflict = 'CONFLICT';

  /// 共享空间成员具备浏览位但缺下载位：播放原件与下载同样被拒。
  static const downloadPermissionRequired = 'DOWNLOAD_PERMISSION_REQUIRED';
  static const other = 'OTHER';

  /// 偏好快照版本冲突：提交时的基线版本已被其他设备改写。
  static const preferenceVersionConflict = 'PREFERENCE_VERSION_CONFLICT';

  /// 元数据刮削提供器在配置中心未开启或缺少必要凭据（API Key / Token）。
  static const mediaProviderConfigInvalid = 'MEDIA_PROVIDER_CONFIG_INVALID';
}
