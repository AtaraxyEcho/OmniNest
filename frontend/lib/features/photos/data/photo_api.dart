import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/envelope_guard.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/core/network/capability_gate_interceptor.dart';
import 'package:omninest/features/photos/data/photo_batch_archive_downloader.dart';
import 'package:omninest/features/photos/data/photo_file_downloader.dart';
import 'package:omninest/features/photos/data/photo_url_resolver.dart';
import 'package:omninest/features/photos/domain/photo.dart';
import 'package:omninest/features/photos/domain/photo_album.dart';
import 'package:omninest/features/photos/domain/photo_batch_task.dart';
import 'package:omninest/features/photos/domain/photo_batch_download_ticket.dart';
import 'package:omninest/features/photos/domain/photo_edit_version.dart';
import 'package:omninest/features/photos/domain/photo_group.dart';
import 'package:omninest/features/photos/domain/photo_relation.dart';
import 'package:omninest/features/photos/domain/photo_share_link.dart';
import 'package:omninest/features/photos/domain/photo_timeline.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

/// 照片 API 客户端
class PhotoApi {
  const PhotoApi(this.apiClient);

  final ApiClient apiClient;

  /// 获取仪表盘数据
  Future<PhotoDashboard> dashboard() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/dashboard',
    );
    return PhotoDashboard.fromJson(parseData(response.data));
  }

  /// 分页获取照片列表。
  Future<PhotoPage> listPhotos({
    String? query,
    int page = 0,
    int size = 50,
    String sort = 'createdAt,desc',
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/page',
      queryParameters: {
        'page': page,
        'size': size,
        'sort': sort,
        if (query != null && query.isNotEmpty) 'query': query,
      },
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 获取单张照片详情
  Future<PhotoItem> getPhoto(String photoId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}',
    );
    return PhotoItem.fromJson(parseData(response.data));
  }

  /// 将照片移入回收站（软删除，保留 30 天，可恢复）。
  Future<void> movePhotoToTrash(String photoId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '移入回收站失败');
  }

  /// 批量将照片移入回收站。
  Future<void> movePhotosToTrash(List<String> photoIds) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/batch',
      data: {'photoIds': photoIds},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '批量移入回收站失败');
  }

  /// 分页查询回收站照片。
  Future<PhotoPage> listTrash({int page = 0, int size = 50}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/trash/page',
      queryParameters: {'page': page, 'size': size},
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 从回收站恢复照片。
  Future<void> restorePhoto(String photoId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/restore',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '恢复照片失败');
  }

  /// 为有 GPS 坐标但缺少地名的照片补充逆地理编码。
  Future<void> backfillGeocode(String photoId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/geocode',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '补充地名失败');
  }

  /// 提交外部编辑器产出的整图字节，保存为新编辑版本。
  Future<PhotoEditVersion> applyEditedImage(
    String photoId,
    Uint8List bytes,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/edited-image',
      data: bytes,
      options: Options(headers: {'Content-Type': 'image/jpeg'}),
    );
    return PhotoEditVersion.fromJson(parseData(response.data));
  }

  /// 按标签分页查询照片：滚动加载消费，totalElements 为标签关联总数。
  Future<PhotoPage> listByTagPage(
    String tag, {
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/by-tag/page',
      queryParameters: {'tag': tag, 'page': page, 'size': size},
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 永久删除回收站中的照片。
  Future<TaskSubmission> purgePhoto(
    String photoId, {
    bool cascade = false,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/purge',
      queryParameters: {'cascade': cascade},
    );
    return TaskSubmission.fromJson(parseData(response.data));
  }

  /// 清空回收站。
  Future<TaskSubmission> purgeTrash() async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/trash/purge',
    );
    return TaskSubmission.fromJson(parseData(response.data));
  }

  /// 分页获取收藏照片列表。
  Future<PhotoPage> listFavorites({
    String? query,
    int page = 0,
    int size = 50,
    String sort = 'createdAt,desc',
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/favorites/page',
      queryParameters: {
        'page': page,
        'size': size,
        'sort': sort,
        if (query != null && query.isNotEmpty) 'query': query,
      },
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 收藏照片（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<void> addFavorite(String photoId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/favorite',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '收藏失败');
  }

  /// 分页获取可加入相册的候选照片，排除已在该相册内的照片。
  Future<PhotoPage> listAlbumCandidates({
    required String albumId,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/candidates/page',
      queryParameters: {'page': page, 'size': size},
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 分页获取指定年月的照片列表，时间口径与时间线一致。
  Future<PhotoPage> listByPeriod({
    required int year,
    required int month,
    int page = 0,
    int size = 50,
    String sort = 'dateTaken,desc',
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/period/page',
      queryParameters: {
        'year': year,
        'month': month,
        'page': page,
        'size': size,
        'sort': sort,
      },
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 取消收藏（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> removeFavorite(String photoId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/favorite',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '取消收藏失败');
  }

  /// 分页获取相册列表：滚动加载消费，按更新时间倒序。
  Future<PhotoAlbumPage> listAlbumsPage({int page = 0, int size = 50}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/albums/page',
      queryParameters: {'page': page, 'size': size},
    );
    return PhotoAlbumPage.fromJson(parseData(response.data));
  }

  /// 创建相册
  Future<PhotoAlbum> createAlbum({
    required String name,
    String? description,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/albums',
      data: {
        'name': name,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
    return PhotoAlbum.fromJson(parseData(response.data));
  }

  /// 获取相册详情（元信息 + 首页照片）
  Future<PhotoAlbumDetail> getAlbumDetail(String albumId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}',
    );
    return PhotoAlbumDetail.fromJson(parseData(response.data));
  }

  /// 分页获取相册内照片。
  Future<PhotoPage> listAlbumPhotos({
    required String albumId,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/photos/page',
      queryParameters: {'page': page, 'size': size},
    );
    return PhotoPage.fromJson(parseData(response.data));
  }

  /// 更新相册
  Future<PhotoAlbum> updateAlbum({
    required String albumId,
    String? name,
    String? description,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}',
      data: {
        if (name != null) 'name': name,
        if (description != null) 'description': description,
      },
    );
    return PhotoAlbum.fromJson(parseData(response.data));
  }

  /// 删除相册
  Future<void> deleteAlbum(String albumId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '删除相册失败');
  }

  /// 添加照片到相册
  Future<void> addPhotosToAlbum({
    required String albumId,
    required List<String> photoIds,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/items',
      data: {'photoIds': photoIds},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '添加照片到相册失败');
  }

  /// 调整相册内照片排序。
  Future<void> reorderAlbumItems({
    required String albumId,
    required List<String> photoIds,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/items/order',
      data: {'photoIds': photoIds},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '保存相册排序失败');
  }

  /// 重置相册内照片自定义排序，恢复默认顺序。
  Future<void> resetAlbumItemsOrder({required String albumId}) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/items/order',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '重置相册排序失败');
  }

  /// 获取当前用户的全部上下文展示排序（按日分组 / 收藏）。
  Future<Map<String, List<String>>> listDisplayOrders() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/orders',
    );
    final envelope = parseEnvelope(response.data);
    final data = envelope['data'];
    final result = <String, List<String>>{};
    if (data is Map) {
      for (final entry in data.entries) {
        final key = entry.key?.toString();
        final value = entry.value;
        if (key != null && key.isNotEmpty && value is List) {
          result[key] = value
              .map((item) => item?.toString() ?? '')
              .where((item) => item.isNotEmpty)
              .toList(growable: false);
        }
      }
    } else if (data is List) {
      for (final item in data.whereType<Map>()) {
        final key = item['contextKey']?.toString();
        final ids = item['orderedPhotoIds'] ?? item['photoIds'];
        if (key != null && key.isNotEmpty && ids is List) {
          result[key] = ids
              .map((entry) => entry?.toString() ?? '')
              .where((entry) => entry.isNotEmpty)
              .toList(growable: false);
        }
      }
    }
    return result;
  }

  /// 保存指定上下文（如 `library:YYYY-MM-DD` / `favorites`）的展示排序。
  Future<void> saveDisplayOrder(
    String contextKey,
    List<String> photoIds,
  ) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/photos/orders/${Uri.encodeComponent(contextKey)}',
      data: {'photoIds': photoIds},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '保存照片排序失败');
  }

  /// 重置指定上下文的自定义展示排序。
  Future<void> deleteDisplayOrder(String contextKey) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/orders/${Uri.encodeComponent(contextKey)}',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '重置照片排序失败');
  }

  /// 从相册移除照片
  Future<void> removePhotoFromAlbum({
    required String albumId,
    required String photoId,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/items/${Uri.encodeComponent(photoId)}',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '从相册移除照片失败');
  }

  /// 触发照片扫描任务
  Future<PhotoScanJob> triggerScan() async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/scan',
    );
    return PhotoScanJob.fromJson(parseData(response.data));
  }

  /// 查询扫描任务状态
  Future<PhotoScanJob> getScanStatus(String jobId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/scan/${Uri.encodeComponent(jobId)}/status',
    );
    return PhotoScanJob.fromJson(parseData(response.data));
  }

  /// 重建所有缩略图
  /// 创建缩略图重建任务，返回任务 ID。
  Future<String> regenerateThumbnails() async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/thumbnails/regenerate',
    );
    final data = parseData(response.data);
    return data['taskId']?.toString() ?? '';
  }

  /// 分页获取时间线月份数据。
  Future<PhotoTimelinePage> getTimeline({int page = 0, int size = 50}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/timeline/page',
      queryParameters: {'page': page, 'size': size},
    );
    return PhotoTimelinePage.fromJson(parseData(response.data));
  }

  /// 按维度分页查询照片分组。
  /// 获取关系图谱节点与边。
  Future<PhotoRelationGraph> getRelationGraph() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/relations',
    );
    return PhotoRelationGraph.fromJson(parseData(response.data));
  }

  /// 添加标签
  Future<void> addTag(String photoId, String tag) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/tags',
      data: {'tag': tag},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '添加标签失败');
  }

  /// 移除标签
  Future<void> removeTag(String photoId, String tag) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/tags/${Uri.encodeComponent(tag)}',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '移除标签失败');
  }

  /// 查询所有标签
  Future<List<String>> listTags() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/tags',
    );
    final envelope = parseEnvelope(response.data);
    final data = envelope['data'];
    if (data is! List) return [];
    return data.map((e) => e.toString()).toList();
  }

  /// 创建批量任务
  Future<PhotoBatchTask> createBatchTask({
    required String taskType,
    required List<String> photoIds,
    Map<String, dynamic>? params,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/batch',
      data: {
        'taskType': taskType,
        'photoIds': photoIds,
        if (params != null) 'params': params,
      },
    );
    return PhotoBatchTask.fromJson(parseData(response.data));
  }

  /// 查询批量任务状态
  Future<PhotoBatchTask> getBatchTask(String taskId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/batch/${Uri.encodeComponent(taskId)}',
    );
    return PhotoBatchTask.fromJson(parseData(response.data));
  }

  /// 获取照片批量 ZIP 的完整下载票据。
  Future<PhotoBatchDownloadTicket> getBatchDownloadTicket(String taskId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/batch/${Uri.encodeComponent(taskId)}/download-ticket',
    );
    final ticket = PhotoBatchDownloadTicket.fromJson(parseData(response.data));
    if (ticket.url.isEmpty ||
        ticket.fileName.isEmpty ||
        ticket.sizeBytes <= 0 ||
        ticket.expiresAt.isBefore(DateTime.now().toUtc())) {
      throw const AppException(
        code: 'PHOTO_BATCH_ARCHIVE_TICKET_INVALID',
        message: '照片批量 ZIP 下载票据无效或已过期',
      );
    }
    return ticket;
  }

  /// 在原生平台续传照片批量 ZIP 并原子保存。
  Future<void> downloadBatchArchive(
    PhotoBatchDownloadTicket ticket,
    String destinationPath,
  ) {
    return downloadPhotoBatchArchive(
      dio: apiClient.dio,
      ticket: ticket,
      destinationPath: destinationPath,
    );
  }

  /// 在原生平台续传单张照片原片并原子保存。
  Future<void> downloadPhotoFile({
    required String url,
    required int sizeBytes,
    required String destinationPath,
  }) {
    return downloadPhotoFileToPath(
      dio: apiClient.dio,
      url: url,
      sizeBytes: sizeBytes,
      destinationPath: destinationPath,
    );
  }

  /// 获取 RAW 格式照片的预览图地址。
  ///
  /// 后端返回的是 `ApiResponse<Map<String, String>>` 信封，不能按二进制读取；
  /// 这里解析出签名地址，由图片组件或下载器加载。返回 null 表示该照片没有 RAW 预览。
  Future<String?> rawPreviewUrl(String photoId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/raw-preview',
    );
    final data = parseData(response.data);
    final url = data['url'];
    return url is String && url.isNotEmpty ? url : null;
  }

  /// 应用编辑操作
  Future<PhotoEditVersion> applyEdit(
    String photoId,
    String editType,
    Map<String, dynamic> editParams,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/edit',
      data: {'editType': editType, 'editParams': editParams},
    );
    return PhotoEditVersion.fromJson(parseData(response.data));
  }

  /// 获取编辑版本列表
  Future<List<PhotoEditVersion>> listVersions(String photoId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/versions',
    );
    return parseList(response.data).map(PhotoEditVersion.fromJson).toList();
  }

  /// 回滚到指定版本
  Future<void> revertToVersion(String photoId, String versionId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/versions/${Uri.encodeComponent(versionId)}/revert',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '回滚照片版本失败');
  }

  /// 恢复未经编辑的原始照片。
  Future<void> revertToOriginal(String photoId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/versions/revert-original',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '恢复原图失败');
  }

  /// 创建相册分享链接
  Future<PhotoShareLink> createAlbumShare(
    String albumId, {
    String? password,
    DateTime? expiresAt,
    int? maxAccessCount,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/share',
      data: {
        if (password != null && password.isNotEmpty) 'password': password,
        if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
        if (maxAccessCount != null) 'maxAccessCount': maxAccessCount,
      },
    );
    return PhotoShareLink.fromJson(parseData(response.data));
  }

  /// 列出相册分享链接
  Future<List<PhotoShareLink>> listAlbumShares(String albumId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/share',
    );
    return parseList(response.data).map(PhotoShareLink.fromJson).toList();
  }

  /// 撤销分享链接。后端业务失败（如链接不存在）返回 4xx 错误包络，
  /// 必须解析并抛出；否则 Dio 在 status<500 下不抛错，失败会被静默当作成功。
  Future<void> revokeAlbumShare(String shareId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/share/${Uri.encodeComponent(shareId)}',
    );
    parseEnvelope(response.data);
  }

  /// 清空指定照片的全部有效分享链接，返回撤销条数。
  Future<int> revokeAllPhotoShares(String photoId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/share',
    );
    return revokedShareCount(response.data);
  }

  /// 清空指定相册的全部有效分享链接，返回撤销条数。
  Future<int> revokeAllAlbumShares(String albumId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/photos/albums/${Uri.encodeComponent(albumId)}/share',
    );
    return revokedShareCount(response.data);
  }

  /// 创建单张照片分享链接
  Future<PhotoShareLink> createPhotoShare(
    String photoId, {
    String? password,
    DateTime? expiresAt,
    int? maxAccessCount,
    bool includeLocation = true,
    bool originalQuality = true,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/share',
      data: {
        if (password != null && password.isNotEmpty) 'password': password,
        if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
        if (maxAccessCount != null) 'maxAccessCount': maxAccessCount,
        'includeLocation': includeLocation,
        'originalQuality': originalQuality,
      },
    );
    return PhotoShareLink.fromJson(parseData(response.data));
  }

  /// 原地更新照片分享链接的可变属性；令牌不变，已发出的地址继续可用。
  ///
  /// 除密码外按"整体替换可变属性"解释请求体，因此可变量必须全部显式提交：
  /// `expiresAt` 传 null 表示永久有效。口令只存哈希、调用方无法回读，
  /// 所以 `password` 传 null 表示保持原密码不变，传空串才是显式清除。
  Future<PhotoShareLink> updatePhotoShare(
    String shareId, {
    String? password,
    DateTime? expiresAt,
    int? maxAccessCount,
    required bool includeLocation,
    required bool originalQuality,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/photos/share/${Uri.encodeComponent(shareId)}',
      data: {
        'password': password,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
        'maxAccessCount': maxAccessCount,
        'includeLocation': includeLocation,
        'originalQuality': originalQuality,
      },
    );
    return PhotoShareLink.fromJson(parseData(response.data));
  }

  /// 列出单张照片分享链接
  Future<List<PhotoShareLink>> listPhotoShares(String photoId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/${Uri.encodeComponent(photoId)}/share',
    );
    return parseList(response.data).map(PhotoShareLink.fromJson).toList();
  }

  /// 发起共享单张照片会话（公开接口）。
  Future<String> authorizeSharedPhoto(String token, {String? password}) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/public/photos/item/${Uri.encodeComponent(token)}/authorize',
      data: {if (password != null && password.isNotEmpty) 'password': password},
    );
    return parseData(response.data)['sessionToken']?.toString() ??
        (throw StateError('分享会话响应无效'));
  }

  /// 访问共享单张照片（公开接口）。
  Future<PhotoItem> accessSharedPhoto(
    String token, {
    required String sessionToken,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/public/photos/item/${Uri.encodeComponent(token)}',
      options: Options(headers: {'X-OmniNest-Share-Session': sessionToken}),
    );
    return PhotoItem.fromJson(parseData(response.data));
  }

  /// 校验共享相册密码并获取短期会话令牌。
  Future<String> authorizeSharedAlbum(String token, {String? password}) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/public/photos/share/${Uri.encodeComponent(token)}/authorize',
      data: {if (password != null && password.isNotEmpty) 'password': password},
    );
    return parseData(response.data)['sessionToken']?.toString() ??
        (throw StateError('分享会话响应无效'));
  }

  /// 访问共享相册（公开接口）
  Future<PhotoSharedAlbum> accessSharedAlbum(
    String token, {
    required String sessionToken,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/public/photos/share/${Uri.encodeComponent(token)}',
      queryParameters: {'page': page, 'size': size},
      options: Options(headers: {'X-OmniNest-Share-Session': sessionToken}),
    );
    return PhotoSharedAlbum.fromJson(parseData(response.data));
  }

  // -- 关系图谱 --

  /// 提交照片库存量 AI 重分析任务
  Future<String> reanalyzeLibrary() async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/photos/ai/reanalyze',
    );
    return parseData(response.data)['taskId']?.toString() ?? '';
  }

  // -- 解析辅助函数 --

  Map<String, dynamic> parseData(Map<String, dynamic>? body) {
    final data = parseEnvelope(body)['data'];
    if (data is! Map<String, dynamic>) {
      throw const AppException(
        code: 'INVALID_RESPONSE',
        message: '照片中心返回格式不正确',
      );
    }
    return resolvePhotoPayloadUrls(apiClient.dio.options.baseUrl, data);
  }

  /// 撤销分享返回的是 `ApiResponse<Integer>` 标量条数，不能走只接受对象的 parseData。
  int revokedShareCount(Map<String, dynamic>? body) {
    final data = parseEnvelope(body)['data'];
    return data is num ? data.toInt() : 0;
  }

  List<Map<String, dynamic>> parseList(Map<String, dynamic>? body) {
    final data = parseEnvelope(body)['data'];
    if (data is! List) {
      throw const AppException(
        code: 'INVALID_RESPONSE',
        message: '照片中心列表返回格式不正确',
      );
    }
    final baseUrl = apiClient.dio.options.baseUrl;
    return data
        .whereType<Map<String, dynamic>>()
        .map((entry) => resolvePhotoPayloadUrls(baseUrl, entry))
        .toList();
  }

  Map<String, dynamic> parseEnvelope(Map<String, dynamic>? body) {
    final data = body ?? const <String, dynamic>{};
    final code = data['code'];
    if (code is num && code.toInt() >= 400) {
      final errorName = data['errorName']?.toString();
      throw AppException(
        code: errorName ?? code.toInt().toString(),
        message: data['message']?.toString() ?? '照片中心请求失败',
        details: {
          if (errorName != null) 'errorName': errorName,
          'code': code.toInt().toString(),
        },
      );
    }
    return data;
  }
}

extension PhotoApiLocations on PhotoApi {
  Future<PhotoGroupPage> getGroups(
    String by, {
    int page = 0,
    int size = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/groups/page',
      queryParameters: {
        'by': by,
        'page': page,
        'size': size,
        if (startDate != null)
          'startDate': startDate.toIso8601String().split('T').first,
        if (endDate != null)
          'endDate': endDate.toIso8601String().split('T').first,
      },
    );
    return PhotoGroupPage.fromJson(parseData(response.data));
  }

  Future<PhotoPage> listByLocationPage(
    String location, {
    int page = 0,
    int size = 50,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/photos/locations/page',
      queryParameters: {
        'location': location,
        'page': page,
        'size': size,
        if (startDate != null)
          'startDate': startDate.toIso8601String().split('T').first,
        if (endDate != null)
          'endDate': endDate.toIso8601String().split('T').first,
      },
    );
    return PhotoPage.fromJson(parseData(response.data));
  }
}
