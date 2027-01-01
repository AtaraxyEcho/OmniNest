import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/app/session/session_epoch.dart';
import 'package:omninest/features/files/application/file_browser_controller.dart';
import 'package:omninest/features/files/data/file_download_url_cache.dart';
import 'package:omninest/features/files/data/file_providers.dart';
import 'package:omninest/features/files/domain/file_node.dart';

export 'package:omninest/features/files/data/file_download_url_cache.dart'
    show
        clearFileDownloadUrlCaches,
        currentFileDownloadCacheGeneration,
        debugHasCachedDownloadUrl,
        prewarmDownloadUrl;

/// 缓存 presigned download URL，按文件 ID 在会话内复用。
/// 文件夹或获取失败时返回 null。
final fileDownloadUrlProvider = FutureProvider.autoDispose
    .family<String?, String>((ref, fileId) async {
      // 换号必须让签名地址重新求值：进程级缓存由会话协调器清空，
      // 但未销毁的 Provider 实例不会主动重跑。
      ref.watch(sessionEpochProvider);
      final cached = readCachedDownloadUrl(fileId);
      if (cached != null) {
        return cached;
      }
      // 负缓存：签名失败（如共享空间非属主封面）30 秒内不再重试，
      // 避免列表页反复发出注定失败的签名请求。
      if (isDownloadUrlNegativelyCached(fileId)) {
        return null;
      }
      final repository = ref.read(fileRepositoryProvider);
      final generation = currentFileDownloadCacheGeneration();
      try {
        final url = await repository.downloadUrl(fileId);
        prewarmDownloadUrl(
          fileId,
          url,
          DateTime.now(),
          expectedGeneration: generation,
        );
        return url;
      } catch (_) {
        rememberDownloadUrlFailure(
          fileId,
          DateTime.now(),
          expectedGeneration: generation,
        );
        return null;
      }
    });

/// 预览页专用的下载地址：共享端点同时覆盖所有者、共享空间成员和定向分享接收者。
final filePreviewDownloadUrlProvider = FutureProvider.autoDispose
    .family<String?, FileNode>((ref, file) async {
      ref.watch(sessionEpochProvider);
      try {
        return await ref.read(fileApiProvider).downloadSharedUrl(file.id);
      } catch (_) {
        return null;
      }
    });

/// 预览页专用文本内容：使用与共享下载相同的授权端点签名。
final filePreviewTextProvider = FutureProvider.autoDispose
    .family<String, FileNode>((ref, file) {
      ref.watch(sessionEpochProvider);
      return ref.read(fileApiProvider).loadSharedTextPreview(file.id);
    });

/// 按文件 ID 加载有界文本预览。
final fileTextPreviewProvider = FutureProvider.autoDispose
    .family<String, String>((ref, fileId) async {
      ref.watch(sessionEpochProvider);
      final cached = readCachedTextPreview(fileId);
      if (cached != null) {
        return cached;
      }
      final generation = currentFileDownloadCacheGeneration();
      final preview = await ref
          .read(fileRepositoryProvider)
          .loadTextPreview(fileId);
      putCachedTextPreview(
        fileId,
        preview,
        DateTime.now(),
        expectedGeneration: generation,
      );
      return preview;
    });
