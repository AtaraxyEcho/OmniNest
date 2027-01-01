import 'package:flutter/foundation.dart';

/// 会话内复用 presigned download URL 与有界文本预览的进程级数据层缓存。
///
/// 放在 data 层供 [FileApi] 预热与应用层 Provider 共享，避免 data 层反向依赖 application 层。
final Map<String, String?> _downloadUrlCache = {};
final Map<String, DateTime> _downloadUrlCacheAt = {};

/// 下载地址签名失败登记（负缓存时间戳），30 秒内抑制重试。
final Map<String, DateTime> _downloadUrlFailedAt = {};

final Map<String, String> _textPreviewCache = {};
final Map<String, DateTime> _textPreviewCacheAt = {};

/// 缓存世代号：登出或换号清空缓存时递增，丢弃清空前发起、清空后才回包的在途写入。
int _cacheGeneration = 0;

/// 当前下载地址缓存世代号，供异步预热在发起前捕获。
int currentFileDownloadCacheGeneration() => _cacheGeneration;

/// 进程级缓存上限：长会话翻阅数十万文件时，无上限 Map 会把每个
/// 文件 ID 与其签名 URL 一直留在内存里，直到进程退出。
const int _downloadUrlCacheLimit = 256;
const int _textPreviewCacheLimit = 64;
const int _downloadUrlFailureLimit = 128;

const Duration _downloadUrlTtl = Duration(minutes: 10);
const Duration _textPreviewTtl = Duration(minutes: 5);
const Duration _downloadUrlFailureTtl = Duration(seconds: 30);

/// 写入并淘汰最旧条目（Dart Map 保持插入顺序，首个键即最久未使用）。
void _putCapped<T>(
  Map<String, T> values,
  Map<String, DateTime> timestamps,
  String key,
  T value,
  DateTime at,
  int limit,
) {
  values.remove(key);
  timestamps.remove(key);
  values[key] = value;
  timestamps[key] = at;
  while (values.length > limit) {
    final oldest = values.keys.first;
    values.remove(oldest);
    timestamps.remove(oldest);
  }
}

/// 会话级 URL 缓存写入口（批量预热或单条签发回填）；同时清除该 ID 的失败登记。
///
/// 传入 [expectedGeneration] 时若期间发生登出/换号清空，跳过写入避免跨账号串味。
void prewarmDownloadUrl(
  String fileId,
  String? url,
  DateTime at, {
  int? expectedGeneration,
}) {
  if (expectedGeneration != null && expectedGeneration != _cacheGeneration) {
    return;
  }
  _putCapped<String?>(
    _downloadUrlCache,
    _downloadUrlCacheAt,
    fileId,
    url,
    at,
    _downloadUrlCacheLimit,
  );
  _downloadUrlFailedAt.remove(fileId);
}

/// 记录下载地址签名失败，短时间内抑制重复签名请求。
void rememberDownloadUrlFailure(
  String fileId,
  DateTime at, {
  int? expectedGeneration,
}) {
  if (expectedGeneration != null && expectedGeneration != _cacheGeneration) {
    return;
  }
  _downloadUrlFailedAt.remove(fileId);
  _downloadUrlFailedAt[fileId] = at;
  while (_downloadUrlFailedAt.length > _downloadUrlFailureLimit) {
    _downloadUrlFailedAt.remove(_downloadUrlFailedAt.keys.first);
  }
}

/// 判断该文件是否处于下载地址签名失败负缓存窗口内。
bool isDownloadUrlNegativelyCached(String fileId) {
  final failedAt = _downloadUrlFailedAt[fileId];
  return failedAt != null &&
      DateTime.now().difference(failedAt) < _downloadUrlFailureTtl;
}

/// 读取未过期的下载地址缓存并刷新 LRU 顺序。
String? readCachedDownloadUrl(String fileId) {
  final at = _downloadUrlCacheAt[fileId];
  if (!_downloadUrlCache.containsKey(fileId) || at == null) {
    return null;
  }
  if (DateTime.now().isAfter(at.add(_downloadUrlTtl))) {
    _downloadUrlCache.remove(fileId);
    _downloadUrlCacheAt.remove(fileId);
    return null;
  }
  final value = _downloadUrlCache.remove(fileId);
  _downloadUrlCache[fileId] = value;
  final stamp = _downloadUrlCacheAt.remove(fileId);
  if (stamp != null) {
    _downloadUrlCacheAt[fileId] = stamp;
  }
  return value;
}

/// 读取未过期的文本预览缓存并刷新 LRU 顺序。
String? readCachedTextPreview(String fileId) {
  final at = _textPreviewCacheAt[fileId];
  final value = _textPreviewCache[fileId];
  if (value == null || at == null) {
    return null;
  }
  if (DateTime.now().isAfter(at.add(_textPreviewTtl))) {
    _textPreviewCache.remove(fileId);
    _textPreviewCacheAt.remove(fileId);
    return null;
  }
  _textPreviewCache.remove(fileId);
  _textPreviewCache[fileId] = value;
  final stamp = _textPreviewCacheAt.remove(fileId);
  if (stamp != null) {
    _textPreviewCacheAt[fileId] = stamp;
  }
  return value;
}

/// 写入有界文本预览缓存。
void putCachedTextPreview(
  String fileId,
  String preview,
  DateTime at, {
  int? expectedGeneration,
}) {
  if (expectedGeneration != null && expectedGeneration != _cacheGeneration) {
    return;
  }
  _putCapped<String>(
    _textPreviewCache,
    _textPreviewCacheAt,
    fileId,
    preview,
    at,
    _textPreviewCacheLimit,
  );
}

/// 清空下载地址、失败登记与文本预览的进程级缓存。
///
/// 这些缓存都以文件 ID 为键、不含账号归属：登出或换号后必须显式清空，
/// 否则上一个账号的签名下载地址与纯文本预览仍会命中同一个 ID。
void clearFileDownloadUrlCaches() {
  _cacheGeneration++;
  _downloadUrlCache.clear();
  _downloadUrlCacheAt.clear();
  _downloadUrlFailedAt.clear();
  _textPreviewCache.clear();
  _textPreviewCacheAt.clear();
}

/// 测试用：某个文件 ID 是否仍持有未过期的下载地址缓存。
@visibleForTesting
bool debugHasCachedDownloadUrl(String fileId) =>
    readCachedDownloadUrl(fileId) != null;
