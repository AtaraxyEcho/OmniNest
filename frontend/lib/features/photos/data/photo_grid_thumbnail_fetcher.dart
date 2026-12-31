import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/features/photos/data/photo_grid_disk_cache.dart';

/// 照片墙 360px 网格微缩图字节拉取器（扁平磁盘缓存 + Dio 复用连接池）。
///
/// 由 `app/providers.dart` 在构建 `apiClientProvider` 时注入共享 [Dio] 实例，
/// 优先请求稳定的 `/api/v1/photos/{photoId}/grid-thumbnail`（360px JPEG，约 10–18KB），
/// 失败或旧版后端无该端点时自动回退至 `coverUrl`。
/// 仅当服务端明确返回 `immutable` 或长期稳定回退（`max-age=86400`）时写入扁平磁盘缓存，
/// 限流繁忙期返回的短缓存回退（`max-age=60`）仅进内存不落盘，避免 1024px 大图被永久固化。
abstract final class PhotoGridThumbnailFetcher {
  static Dio? _dio;

  static bool get isConfigured => _dio != null;

  static void configure(Dio dio) {
    _dio = dio;
  }

  @visibleForTesting
  static void resetForTest() {
    _dio = null;
  }

  /// 清理全部本地扁平磁盘微缩图缓存（登出或切换账号时调用）。
  static Future<void> clearDiskCache() => PhotoGridDiskCache.instance.clear();

  /// 生成稳定网格微缩图 API 路径。
  static String gridThumbnailApiPath(String photoId) =>
      '/api/v1/photos/$photoId/grid-thumbnail';

  /// 判断响应的 `Cache-Control` 是否允许持久化进扁平磁盘缓存。
  ///
  /// - `DERIVED` 返回 `private, max-age=2592000, immutable` → 允许落盘；
  /// - `STABLE_FALLBACK`（本就 ≤360px 的小图等）返回 `private, max-age=86400` → 允许落盘；
  /// - `RETRY_SOON`（后端限流繁忙临时回退 1024px）返回 `private, max-age=60` → 禁止落盘。
  @visibleForTesting
  static bool isCacheControlDiskCacheable(String? cacheControl) {
    if (cacheControl == null || cacheControl.isEmpty) {
      return false;
    }
    final normalized = cacheControl.toLowerCase();
    if (normalized.contains('no-store') || normalized.contains('no-cache')) {
      return false;
    }
    if (normalized.contains('immutable')) {
      return true;
    }
    final match = RegExp(r'max-age\s*=\s*(\d+)').firstMatch(normalized);
    if (match == null) {
      return false;
    }
    final maxAgeSeconds = int.tryParse(match.group(1) ?? '') ?? 0;
    return maxAgeSeconds >= 3600;
  }

  /// 先读扁平磁盘缓存，未命中再经共享 Dio 下载并按缓存策略异步落盘。
  static Future<Uint8List?> fetchBytes({
    required String diskKey,
    required String? photoId,
    required String? fallbackUrl,
    required CancelToken cancelToken,
  }) async {
    final dio = _dio;
    if (dio == null) {
      return null;
    }
    // 磁盘缓存键携带服务器 baseUrl，切换服务器时自动隔离避免串图。
    final scopedDiskKey = '${dio.options.baseUrl}|$diskKey';
    final cached = await PhotoGridDiskCache.instance.read(scopedDiskKey);
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    if (cancelToken.isCancelled) {
      return null;
    }
    if (photoId != null && photoId.isNotEmpty) {
      final primaryUrl = resolveServerApiUrl(
        dio.options.baseUrl,
        gridThumbnailApiPath(photoId),
      );
      final downloaded = await _download(dio, primaryUrl, cancelToken);
      if (downloaded != null && downloaded.bytes.isNotEmpty) {
        if (downloaded.cacheOnDisk) {
          unawaited(
            PhotoGridDiskCache.instance.write(scopedDiskKey, downloaded.bytes),
          );
        }
        return downloaded.bytes;
      }
      if (cancelToken.isCancelled) {
        return null;
      }
    }
    final fallback = fallbackUrl?.trim();
    if (fallback != null && fallback.isNotEmpty) {
      final resolved =
          fallback.startsWith('/api/v1/')
              ? resolveServerApiUrl(dio.options.baseUrl, fallback)
              : fallback;
      final downloaded = await _download(dio, resolved, cancelToken);
      if (downloaded != null && downloaded.bytes.isNotEmpty) {
        // 兼容旧版后端的 fallbackUrl 仅在明确标记 immutable 时落盘，避免污染 360px 缓存键。
        if (downloaded.immutable) {
          unawaited(
            PhotoGridDiskCache.instance.write(scopedDiskKey, downloaded.bytes),
          );
        }
        return downloaded.bytes;
      }
    }
    return null;
  }

  static Future<({Uint8List bytes, bool cacheOnDisk, bool immutable})?>
  _download(Dio dio, String url, CancelToken cancelToken) async {
    try {
      final response = await dio.get<List<int>>(
        url,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.bytes,
          validateStatus:
              (status) => status != null && status >= 200 && status < 300,
        ),
      );
      final data = response.data;
      if (data == null || data.isEmpty) {
        return null;
      }
      final bytes = data is Uint8List ? data : Uint8List.fromList(data);
      final cacheControl = response.headers.value('cache-control');
      final immutable =
          cacheControl?.toLowerCase().contains('immutable') ?? false;
      return (
        bytes: bytes,
        cacheOnDisk: isCacheControlDiskCacheable(cacheControl),
        immutable: immutable,
      );
    } on DioException {
      return null;
    } on Object {
      return null;
    }
  }
}
