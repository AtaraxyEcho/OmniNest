import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/envelope_guard.dart';
import 'package:omninest/core/errors/error_codes.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/core/network/api_url_resolver.dart';
import 'package:omninest/core/network/capability_gate_interceptor.dart';
import 'package:omninest/core/utils/text_file_decoder.dart';
import 'package:omninest/features/files/data/file_api_response_parser.dart';
import 'package:omninest/features/files/domain/file_duplicate_models.dart';
import 'package:omninest/features/files/domain/file_manager_models.dart';
import 'package:omninest/features/files/application/file_download_url_provider.dart';
import 'package:omninest/features/files/domain/file_node.dart';
import 'package:omninest/features/files/domain/file_preview_target.dart';
import 'package:omninest/features/files/domain/file_upload_complete_result.dart';
import 'package:omninest/features/files/domain/file_upload_session.dart';
import 'package:omninest/features/files/domain/file_media_import_task.dart';
import 'package:omninest/features/files/domain/public_share.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

class _CachedShareSession {
  const _CachedShareSession(this.token, this.expiresAt);

  final String token;
  final DateTime? expiresAt;

  bool get isUsable =>
      expiresAt == null ||
      DateTime.now().isBefore(expiresAt!.subtract(const Duration(seconds: 30)));
}

abstract class FileApiBase {
  FileApiBase(this.apiClient, {Dio? uploadDio})
    : _uploadDio =
          uploadDio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(minutes: 5),
              receiveTimeout: const Duration(seconds: 30),
            ),
          );

  static const String _binaryContentType = 'application/octet-stream';
  static const int _textPreviewMaxBytes =
      FileSizeThresholds.textPreviewMaxBytes;
  static const Duration _externalStorageTimeout = Duration(seconds: 15);
  static const FileApiResponseParser _responseParser = FileApiResponseParser();

  final ApiClient apiClient;
  final Dio _uploadDio;

  /// 将后端下发的相对内容访问地址按当前 API baseUrl 解析（兼容子路径部署）。
  String resolveRelativeContentUrl(String rawUrl) {
    return resolveServerApiUrl(apiClient.dio.options.baseUrl, rawUrl);
  }

  final Map<String, _CachedShareSession> _shareSessionTokens =
      <String, _CachedShareSession>{};

  void close() => _uploadDio.close(force: true);

  FileNodePage parseFilePageResponse(Map<String, dynamic>? body) {
    return _responseParser.parseFilePageResponse(body);
  }

  FileNode parseFileNodeResponse(Map<String, dynamic>? body) {
    return _responseParser.parseFileNodeResponse(body);
  }

  List<FileNode> parseBatchFileNodeResponse(Map<String, dynamic>? body) {
    return _responseParser.parseBatchFileNodeResponse(body);
  }

  List<FileBatchItemResult> parseBatchItemResults(Map<String, dynamic>? body) {
    return _responseParser.parseBatchItemResults(body);
  }

  FileUploadSession parseUploadSessionResponse(Map<String, dynamic>? body) {
    return _responseParser.parseUploadSessionResponse(body);
  }

  FileUploadPartsInfo parseUploadPartsResponse(Map<String, dynamic>? body) {
    return _responseParser.parseUploadPartsResponse(body);
  }

  FileStorageStats parseStorageStatsResponse(Map<String, dynamic>? body) {
    return _responseParser.parseStorageStatsResponse(body);
  }

  FileDuplicateSummary parseDuplicateSummaryResponse(
    Map<String, dynamic>? body,
  ) {
    return _responseParser.parseDuplicateSummaryResponse(body);
  }

  FileDuplicateGroupPage parseDuplicateGroupPageResponse(
    Map<String, dynamic>? body,
  ) {
    return _responseParser.parseDuplicateGroupPageResponse(body);
  }

  List<FileDuplicateTrashItemResult> parseDuplicateTrashResponse(
    Map<String, dynamic>? body,
  ) {
    return _responseParser.parseDuplicateTrashResponse(body);
  }

  FileUploadPolicy parseUploadPolicyResponse(Map<String, dynamic>? body) {
    return _responseParser.parseUploadPolicyResponse(body);
  }

  List<FileShareLink> parseShareLinkPageResponse(Map<String, dynamic>? body) {
    return _responseParser.parseShareLinkPageResponse(body);
  }

  FileShareLink parseShareLinkResponse(Map<String, dynamic>? body) {
    return _responseParser.parseShareLinkResponse(body);
  }

  List<SharedFileItem> parseSharedItemPageResponse(Map<String, dynamic>? body) {
    return _responseParser.parseSharedItemPageResponse(body);
  }

  List<FileUploadQueueItem> parseUploadQueuePageResponse(
    Map<String, dynamic>? body,
  ) {
    return _responseParser.parseUploadQueuePageResponse(body);
  }

  List<ExternalStorageAccount> parseExternalStoragePageResponse(
    Map<String, dynamic>? body,
  ) {
    return _responseParser.parseExternalStoragePageResponse(body);
  }

  ExternalStorageAccount parseExternalStorageResponse(
    Map<String, dynamic>? body,
  ) {
    return _responseParser.parseExternalStorageResponse(body);
  }

  void parseEmptyResponse(Map<String, dynamic>? body) {
    _responseParser.parseEmptyResponse(body);
  }

  Map<String, dynamic> parseData(Map<String, dynamic>? body) {
    return _responseParser.parseData(body);
  }

  Map<String, dynamic> parseEnvelope(Map<String, dynamic>? body) {
    return _responseParser.parseEnvelope(body);
  }
}

class FileApi extends FileApiBase
    with FileApiBrowse, FileApiShares, FileApiUpload, FileApiExternal {
  FileApi(super.apiClient, {super.uploadDio});
}

mixin FileApiBrowse on FileApiBase {
  Future<FileDuplicateSummary> scanDuplicates() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/duplicates/summary',
    );
    return parseDuplicateSummaryResponse(response.data);
  }

  Future<FileDuplicateGroupPage> listDuplicateGroups({
    int page = 0,
    int size = 20,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/duplicates/groups',
      queryParameters: {'page': page, 'size': size},
    );
    return parseDuplicateGroupPageResponse(response.data);
  }

  Future<List<FileDuplicateTrashItemResult>> trashDuplicateFiles(
    List<String> fileIds,
  ) async {
    if (fileIds.isEmpty) {
      return const <FileDuplicateTrashItemResult>[];
    }
    const batchSize = 200;
    final results = <FileDuplicateTrashItemResult>[];
    for (var start = 0; start < fileIds.length; start += batchSize) {
      final end =
          start + batchSize < fileIds.length
              ? start + batchSize
              : fileIds.length;
      final batch = fileIds.sublist(start, end);
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/files/duplicates/trash',
        data: {'fileIds': batch},
      );
      results.addAll(parseDuplicateTrashResponse(response.data));
    }
    return List<FileDuplicateTrashItemResult>.unmodifiable(results);
  }

  Future<List<FileMediaImportTask>> requestMediaImports({
    required List<String> fileNodeIds,
    required String mediaType,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/media-imports',
      data: {'fileNodeIds': fileNodeIds, 'mediaType': mediaType},
    );
    final data = parseEnvelope(response.data)['data'];
    if (data is! List) {
      throw const AppException(
        code: AppErrorCodes.invalidResponse,
        message: AppErrorCodes.invalidResponse,
      );
    }
    return data
        .whereType<Map<String, dynamic>>()
        .map(FileMediaImportTask.fromJson)
        .toList(growable: false);
  }

  /// 按 ID 获取单个文件节点，供搜索结果等精确跳转使用。
  Future<FileNode> getFileNode(String fileId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/$fileId',
    );
    return parseFileNodeResponse(response.data);
  }

  Future<List<FileNode>> listFiles({
    String? parentId,
    String? category,
    bool onlyFolders = false,
  }) async {
    // 非分页遗留入口（全局搜索兜底等）按后端分页上限取近似全量首页。
    final page = await listFilesPage(
      parentId: parentId,
      category: category,
      onlyFolders: onlyFolders,
      size: 200,
    );
    prewarmCoverUrls(page.items);
    return page.items;
  }

  /// 封面预热：本页含媒体封面的节点一次批量签齐下载地址，回填会话级
  /// 缓存，列表首屏零逐条签名请求。失败静默（逐条 provider 兜底）。
  void prewarmCoverUrls(List<FileNode> nodes) {
    final coverIds = <String>{
      for (final node in nodes)
        if (!node.isFolder &&
            node.coverFileId != null &&
            node.coverFileId!.isNotEmpty)
          node.coverFileId!,
    };
    if (coverIds.isEmpty) {
      return;
    }
    unawaited(
      _prewarmCoverRequest(
        coverIds.toList(growable: false),
      ).catchError((Object _) {}),
    );
  }

  Future<void> _prewarmCoverRequest(List<String> fileIds) async {
    final cacheGeneration = currentFileDownloadCacheGeneration();
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/download-urls',
      data: {'fileIds': fileIds},
    );
    // 后端契约是 ApiResponse<List<FileDownloadUrlDto>>，data 直接是数组；
    // 同时兼容 items 包装，避免任何一侧结构调整后预热静默失效。
    final rawData = parseEnvelope(response.data)['data'];
    final items = switch (rawData) {
      final List<dynamic> list => list,
      final Map<String, dynamic> map when map['items'] is List =>
        map['items'] as List<dynamic>,
      _ => null,
    };
    if (items == null) {
      return;
    }
    final now = DateTime.now();
    for (final item in items) {
      if (item is! Map<String, dynamic>) {
        continue;
      }
      final fileId = item['fileId']?.toString();
      final url = item['downloadUrl']?.toString();
      if (fileId != null &&
          fileId.isNotEmpty &&
          url != null &&
          url.isNotEmpty) {
        prewarmDownloadUrl(
          fileId,
          apiClient.resolveUrl(url),
          now,
          expectedGeneration: cacheGeneration,
        );
      }
    }
  }

  Future<FileNodePage> listFilesPage({
    String? parentId,
    String? category,
    bool onlyFolders = false,
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files',
      queryParameters: {
        if (parentId != null) 'parentId': parentId,
        if (category != null && category.isNotEmpty && category != 'all')
          'category': category,
        if (onlyFolders) 'onlyFolders': true,
        'page': page,
        'size': size,
      },
    );
    return parseFilePageResponse(response.data);
  }

  Future<List<FileNode>> listRecycleBin({String spaceType = 'PERSONAL'}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/recycle-bin',
      queryParameters: {'spaceType': spaceType},
    );
    return parseFilePageResponse(response.data).items;
  }

  /// 分页获取回收站：分区页码控件消费。
  Future<FileNodePage> listRecycleBinPage({
    String spaceType = 'PERSONAL',
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/recycle-bin',
      queryParameters: {'spaceType': spaceType, 'page': page, 'size': size},
    );
    return parseFilePageResponse(response.data);
  }

  Future<List<FileNode>> listRecentFiles() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/recent',
    );
    final items = parseFilePageResponse(response.data).items;
    prewarmCoverUrls(items);
    return items;
  }

  /// 分页获取最近文件：分区页码控件消费。
  Future<FileNodePage> listRecentFilesPage({
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/recent',
      queryParameters: {'page': page, 'size': size},
    );
    final result = parseFilePageResponse(response.data);
    prewarmCoverUrls(result.items);
    return result;
  }

  Future<List<FileNode>> listFavoriteFiles() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/favorites',
    );
    final items = parseFilePageResponse(response.data).items;
    prewarmCoverUrls(items);
    return items;
  }

  /// 分页获取收藏文件：分区页码控件消费。
  Future<FileNodePage> listFavoriteFilesPage({
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/favorites',
      queryParameters: {'page': page, 'size': size},
    );
    final result = parseFilePageResponse(response.data);
    prewarmCoverUrls(result.items);
    return result;
  }

  Future<FileNode> createFolder({
    String? parentId,
    required String name,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/folders',
      data: {'parentId': parentId, 'name': name},
    );
    return parseFileNodeResponse(response.data);
  }

  Future<FileNode> renameFile({
    required String fileId,
    required String name,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/files/$fileId/rename',
      data: {'name': name},
    );
    return parseFileNodeResponse(response.data);
  }

  Future<FileNode> moveFile({
    required String fileId,
    required String parentId,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/files/$fileId/move',
      data: {'parentId': parentId.isEmpty ? null : parentId},
    );
    return parseFileNodeResponse(response.data);
  }

  /// 复制文件节点到目标目录（null 表示根目录），可选目标空间。
  Future<FileNode> copyFile({
    required String fileId,
    String? targetParentId,
    String? spaceType,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/$fileId/copy',
      data: {
        'targetParentId': targetParentId,
        if (spaceType != null) 'spaceType': spaceType,
      },
    );
    return parseFileNodeResponse(response.data);
  }

  /// 查询文件版本历史。
  Future<List<FileVersion>> listFileVersions(String fileId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/$fileId/versions',
    );
    final envelope = FileApiBase._responseParser.parseEnvelope(response.data);
    final data = envelope['data'];
    if (data is! List) {
      return const [];
    }
    return data
        .whereType<Map<String, dynamic>>()
        .map(FileVersion.fromJson)
        .toList();
  }

  /// 将当前内容保存为历史版本，并切换到已上传对象。
  Future<FileNode> saveFileVersion({
    required String fileId,
    required String objectId,
    required int sizeBytes,
    String? remark,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/$fileId/versions',
      data: {
        'objectId': objectId,
        'sizeBytes': sizeBytes,
        if (remark != null && remark.isNotEmpty) 'remark': remark,
      },
    );
    return parseFileNodeResponse(response.data);
  }

  /// 恢复指定历史版本为当前内容。
  Future<FileNode> restoreFileVersion({
    required String fileId,
    required String versionId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/$fileId/versions/$versionId/restore',
    );
    return parseFileNodeResponse(response.data);
  }

  Future<String> downloadUrl(String fileId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/$fileId/download-url',
    );
    final data = parseData(response.data);
    return apiClient.resolveUrl(data['downloadUrl'] as String);
  }

  /// 共享空间/定向分享文件的下载地址；所有者调用也会回退到普通下载地址。
  Future<String> downloadSharedUrl(String fileId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/$fileId/download-url/shared',
    );
    final data = parseData(response.data);
    return apiClient.resolveUrl(data['downloadUrl'] as String);
  }

  /// 通过签名地址读取有界文本预览。
  Future<String> loadTextPreview(String fileId) async {
    final url = await downloadUrl(fileId);
    return _readTextPreview(url);
  }

  Future<String> loadSharedTextPreview(String fileId) async {
    final url = await downloadSharedUrl(fileId);
    return _readTextPreview(url);
  }

  Future<String> _readTextPreview(String url) async {
    final resolvedUrl = apiClient.resolveUrl(url);
    final response = await _uploadDio.get<ResponseBody>(
      resolvedUrl,
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Range': 'bytes=0-${FileApiBase._textPreviewMaxBytes - 1}'},
        validateStatus:
            (status) => status == 200 || status == 206 || status == 416,
      ),
    );
    if (response.statusCode == 416) {
      final contentRange =
          (response.headers.value('content-range') ?? '').trim();
      if (contentRange.endsWith('/0')) {
        return '';
      }
      throw DioException.badResponse(
        statusCode: 416,
        requestOptions: response.requestOptions,
        response: response,
      );
    }
    final body = response.data;
    if (body == null) {
      return '';
    }
    final bytes = BytesBuilder(copy: false);
    var remaining = FileApiBase._textPreviewMaxBytes;
    await for (final chunk in body.stream) {
      if (remaining <= 0) {
        break;
      }
      if (chunk.length <= remaining) {
        bytes.add(chunk);
        remaining -= chunk.length;
      } else {
        bytes.add(chunk.sublist(0, remaining));
        remaining = 0;
      }
    }
    return decodeTextFileBytes(bytes.takeBytes());
  }

  Future<void> deleteFile(String fileId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/files/$fileId',
    );
    parseEmptyResponse(response.data);
  }

  Future<FileNode> restoreFile(String fileId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/$fileId/restore',
    );
    return parseFileNodeResponse(response.data);
  }

  Future<FileNode> reprocessFile(String fileId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/$fileId/reprocess',
    );
    return parseFileNodeResponse(response.data);
  }

  Future<TaskSubmission> purgeFile(
    String fileId, {
    bool cascade = false,
    int? expectedVersion,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/files/$fileId/purge',
      queryParameters: {
        'cascade': cascade,
        if (expectedVersion != null) 'expectedVersion': expectedVersion,
      },
    );
    return TaskSubmission.fromJson(parseData(response.data));
  }

  /// 收藏文件（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<FileNode> addFavorite(String fileId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/$fileId/favorite',
    );
    return parseFileNodeResponse(response.data);
  }

  /// 取消收藏文件（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> removeFavorite(String fileId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/files/$fileId/favorite',
    );
    parseEmptyResponse(response.data);
  }

  Future<List<FileBatchItemResult>> batchDeleteFiles(
    List<String> fileIds,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/batch/delete',
      data: {'fileIds': fileIds},
    );
    return parseBatchItemResults(response.data);
  }

  Future<List<FileBatchItemResult>> batchRestoreFiles(
    List<String> fileIds,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/batch/restore',
      data: {'fileIds': fileIds},
    );
    return parseBatchItemResults(response.data);
  }

  Future<TaskSubmission> batchPurgeFiles(
    List<String> fileIds, {
    bool cascade = false,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/files/batch/purge',
      data: {'fileIds': fileIds},
      queryParameters: {'cascade': cascade},
    );
    return TaskSubmission.fromJson(parseData(response.data));
  }

  /// 批量下载文件为 ZIP（Web 内存字节回退路径）。
  Future<Response<List<int>>> batchDownload(List<String> fileIds) async {
    return apiClient.dio.post<List<int>>(
      '/files/batch/download',
      data: {'fileIds': fileIds},
      options: Options(
        responseType: ResponseType.bytes,
        // bytes 响应没有信封：非 2xx 时错误 JSON 会被当成 zip 字节返回。
        validateStatus:
            (status) => status != null && status >= 200 && status < 300,
      ),
    );
  }

  /// 批量下载文件为 ZIP 并流式写入本地文件，避免大归档整包缓存在 UI isolate 内存中引发 OOM。
  Future<void> batchDownloadToFile(
    List<String> fileIds,
    String savePath,
  ) async {
    await apiClient.dio.download(
      '/files/batch/download',
      savePath,
      data: {'fileIds': fileIds},
      options: Options(
        method: 'POST',
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(minutes: 10),
        validateStatus:
            (status) => status != null && status >= 200 && status < 300,
      ),
      deleteOnError: true,
    );
  }

  Future<List<FileBatchItemResult>> batchMoveFiles(
    List<String> fileIds,
    String parentId,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/batch/move',
      data: {
        'fileIds': fileIds,
        'parentId': parentId.isEmpty ? null : parentId,
      },
    );
    return parseBatchItemResults(response.data);
  }

  /// 批量收藏（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<List<FileNode>> batchAddFavorites(List<String> fileIds) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/batch/favorite',
      data: {'fileIds': fileIds},
    );
    return parseBatchFileNodeResponse(response.data);
  }

  /// 批量取消收藏（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> batchRemoveFavorites(List<String> fileIds) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/files/batch/favorite',
      data: {'fileIds': fileIds},
    );
    parseEmptyResponse(response.data);
  }
}

mixin FileApiShares on FileApiBase {
  Future<List<FileShareRecipient>> searchShareRecipients(String query) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/users/directory',
      queryParameters: {'query': query, 'page': 0, 'size': 10},
    );
    final items = parseData(response.data)['items'];
    if (items is! List) return const <FileShareRecipient>[];
    return items
        .whereType<Map>()
        .map(
          (item) =>
              FileShareRecipient.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((item) => item.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<List<SharedFileItem>> listSharedWithMe() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/shared-with-me',
    );
    return parseSharedItemPageResponse(response.data);
  }

  /// 分页获取共享给我列表：子表页码控件消费。
  Future<FilesSubPage<SharedFileItem>> listSharedWithMePage({
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/shared-with-me',
      queryParameters: {'page': page, 'size': size},
    );
    return FilesSubPage.fromJson(
      parseData(response.data),
      FileApiBase._responseParser.decodeSharedItem,
    );
  }

  /// 分页浏览定向分享给当前用户的文件夹子树。
  ///
  /// 接收人拿不到分享明文 token，只能按分享标识走鉴权链；服务端以"接收人 ↔ 分享链接"
  /// 关系授权，并把可见范围钉在分享根目录子树内。
  Future<FilesSubPage<ShareChild>> listSharedFolderChildren({
    required String shareId,
    String? parentId,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/shared-with-me/${Uri.encodeComponent(shareId)}/children',
      queryParameters: {
        if (parentId != null && parentId.isNotEmpty) 'parentId': parentId,
        'page': page,
        'size': size,
      },
    );
    return FilesSubPage.fromJson(parseData(response.data), (json) {
      final child = ShareChild.fromJson(json);
      final rawUrl = child.downloadUrl;
      if (rawUrl == null || rawUrl.isEmpty) {
        return child;
      }
      return ShareChild(
        id: child.id,
        name: child.name,
        nodeType: child.nodeType,
        sizeBytes: child.sizeBytes,
        parentId: child.parentId,
        mimeType: child.mimeType,
        downloadUrl: resolveRelativeContentUrl(rawUrl),
      );
    });
  }

  /// 转存定向给当前用户的分享；只传分享标识与可选目标目录，不涉及公开令牌。
  Future<ShareTransferResult> transferShare({
    required String shareId,
    String? targetParentId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/shares/${Uri.encodeComponent(shareId)}/transfer',
      data: {
        if (targetParentId != null && targetParentId.isNotEmpty)
          'targetParentId': targetParentId,
      },
    );
    final result = ShareTransferResult.fromJson(parseData(response.data));
    if (result.targetNodeId.isEmpty) {
      throw const AppException(
        code: AppErrorCodes.invalidResponse,
        message: AppErrorCodes.invalidResponse,
      );
    }
    return result;
  }

  Future<List<FileShareLink>> listMyShares() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/shares',
    );
    return parseShareLinkPageResponse(response.data);
  }

  /// 分页获取我的分享链接：子表页码控件消费。
  Future<FilesSubPage<FileShareLink>> listMySharesPage({
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/shares',
      queryParameters: {'page': page, 'size': size},
    );
    return FilesSubPage.fromJson(
      parseData(response.data),
      FileApiBase._responseParser.decodeShareLink,
    );
  }

  Future<FileShareLink> createShareLink({
    required String resourceId,
    String resourceType = 'FILE',
    String? password,
    bool generatePassword = false,
    DateTime? expiresAt,
    int? maxAccessCount,
    bool allowDownloads = true,
    bool originalQuality = true,
    bool includeLocation = true,
    List<String> recipientUserIds = const <String>[],
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/files/shares',
      data: {
        'resourceId': resourceId,
        'resourceType': resourceType,
        if (password != null && password.isNotEmpty) 'password': password,
        'generatePassword': generatePassword,
        if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
        if (maxAccessCount != null) 'maxAccessCount': maxAccessCount,
        'allowDownloads': allowDownloads,
        'originalQuality': originalQuality,
        'includeLocation': includeLocation,
        if (recipientUserIds.isNotEmpty) 'recipientUserIds': recipientUserIds,
      },
    );
    return parseShareLinkResponse(response.data);
  }

  /// 修改分享链接设置：令牌与资源不变，已发出的地址继续可用。
  ///
  /// 与创建不同，这里的空值有语义：[password] 传空串表示清除密码，[expiresAt]
  /// 传空串表示改为长期有效，[maxAccessCount] 传 0 表示不限次数；传 null 表示保持原值。
  Future<FileShareLink> updateShareLink({
    required String shareId,
    String? password,
    String? expiresAt,
    int? maxAccessCount,
    bool? allowDownloads,
    bool? originalQuality,
    bool? includeLocation,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/files/shares/${Uri.encodeComponent(shareId)}',
      data: {
        if (password != null) 'password': password,
        if (expiresAt != null) 'expiresAt': expiresAt,
        if (maxAccessCount != null) 'maxAccessCount': maxAccessCount,
        if (allowDownloads != null) 'allowDownloads': allowDownloads,
        if (originalQuality != null) 'originalQuality': originalQuality,
        if (includeLocation != null) 'includeLocation': includeLocation,
      },
    );
    return parseShareLinkResponse(response.data);
  }

  Future<void> revokeShare(String shareId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/files/shares/${Uri.encodeComponent(shareId)}',
    );
    parseEmptyResponse(response.data);
  }

  /// 探测文件媒体元数据（视频时长/分辨率，图片尺寸）。
  Future<FileMediaInfo> mediaInfo(String fileId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/${Uri.encodeComponent(fileId)}/media-info',
    );
    final data = parseData(response.data);
    int? asIntOrNull(Object? value) =>
        value == null ? null : FileApiBase._responseParser.asInt(value);
    return FileMediaInfo(
      durationSeconds: FileApiBase._responseParser.asDouble(
        data['durationSeconds'],
      ),
      width: asIntOrNull(data['width']),
      height: asIntOrNull(data['height']),
    );
  }

  Future<FileSharePreview> previewShare(
    String token, {
    String? password,
    String? sessionToken,
  }) async {
    final explicitSession = sessionToken;
    var issued =
        explicitSession ??
        _cachedShareSession(token) ??
        await _ensureShareSession(token, password);
    try {
      return _parseSharePreview(await _loadSharePreview(token, issued));
    } on Object catch (error) {
      if (explicitSession != null || !_isShareSessionInvalid(error)) {
        rethrow;
      }
      _shareSessionTokens.remove(token);
      issued = await _ensureShareSession(token, password);
      return _parseSharePreview(await _loadSharePreview(token, issued));
    }
  }

  Future<Map<String, dynamic>> _loadSharePreview(
    String token,
    String session,
  ) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/s/${Uri.encodeComponent(token)}/preview',
      options: Options(headers: {'X-OmniNest-Share-Session': session}),
    );
    return parseData(response.data);
  }

  FileSharePreview _parseSharePreview(Map<String, dynamic> data) {
    return FileSharePreview(
      shareId: data['shareId']?.toString() ?? '',
      fileName: data['fileName']?.toString() ?? AppErrorCodes.unnamedFile,
      mimeType: data['mimeType']?.toString(),
      sizeBytes: FileApiBase._responseParser.asInt(data['sizeBytes']),
      resourceType: data['resourceType']?.toString() ?? 'FILE',
      hasPassword: data['hasPassword'] == true,
      allowDownloads: data['allowDownloads'] != false,
      originalQuality: data['originalQuality'] != false,
      includeLocation: data['includeLocation'] != false,
    );
  }

  Future<void> acceptShare(
    String token, {
    String? password,
    String? targetParentId,
    String? sessionToken,
  }) async {
    final explicitSession = sessionToken;
    var issued =
        explicitSession ??
        _cachedShareSession(token) ??
        await _ensureShareSession(token, password);
    try {
      await _acceptShareOnce(token, issued, targetParentId);
    } on Object catch (error) {
      if (explicitSession != null || !_isShareSessionInvalid(error)) {
        rethrow;
      }
      _shareSessionTokens.remove(token);
      issued = await _ensureShareSession(token, password);
      await _acceptShareOnce(token, issued, targetParentId);
    }
  }

  Future<void> _acceptShareOnce(
    String token,
    String session,
    String? targetParentId,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/s/${Uri.encodeComponent(token)}/accept',
      data: {
        if (targetParentId != null && targetParentId.isNotEmpty)
          'targetParentId': targetParentId,
      },
      options: Options(headers: {'X-OmniNest-Share-Session': session}),
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '保存分享文件失败');
  }

  String? _cachedShareSession(String token) {
    final cached = _shareSessionTokens[token];
    if (cached == null) {
      return null;
    }
    if (!cached.isUsable) {
      _shareSessionTokens.remove(token);
      return null;
    }
    return cached.token;
  }

  bool _isShareSessionInvalid(Object error) {
    String? code;
    if (error is AppException) {
      code = error.details['errorName']?.toString() ?? error.code;
    } else if (error is DioException) {
      final body = error.response?.data;
      if (body is Map) {
        code = body['errorName']?.toString() ?? body['code']?.toString();
      }
      code ??= error.response?.statusCode?.toString();
    }
    return code == AppErrorCodes.shareSessionInvalid ||
        code == 'UNAUTHORIZED' ||
        code == '401';
  }

  Future<String> _ensureShareSession(String token, String? password) async {
    // 已有会话在有效期内直接复用，避免带密码重复 authorize 造成访问次数重复扣减。
    final existing = _cachedShareSession(token);
    if (existing != null) {
      return existing;
    }
    final authorization = await apiClient.dio.post<Map<String, dynamic>>(
      '/s/${Uri.encodeComponent(token)}/authorize',
      data: {if (password != null && password.isNotEmpty) 'password': password},
    );
    final data = parseData(authorization.data);
    final issued = data['sessionToken']?.toString();
    if (issued == null || issued.isEmpty) {
      throw StateError(AppErrorCodes.shareSessionInvalid);
    }
    _shareSessionTokens[token] = _CachedShareSession(
      issued,
      DateTime.tryParse(data['expiresAt']?.toString() ?? '')?.toLocal(),
    );
    return issued;
  }
}

mixin FileApiUpload on FileApiBase {
  Future<FileStorageStats> storageStats() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/files/storage-stats',
    );
    return parseStorageStatsResponse(response.data);
  }

  Future<FileUploadPolicy> uploadPolicy() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/uploads/policy',
    );
    return parseUploadPolicyResponse(response.data);
  }

  Future<List<FileUploadQueueItem>> listUploadQueue() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/uploads/sessions',
    );
    return parseUploadQueuePageResponse(response.data);
  }

  /// 分页获取上传会话队列：子表页码控件消费。
  Future<FilesSubPage<FileUploadQueueItem>> listUploadQueuePage({
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/uploads/sessions',
      queryParameters: {'page': page, 'size': size},
    );
    return FilesSubPage.fromJson(
      parseData(response.data),
      FileApiBase._responseParser.decodeUploadQueueItem,
    );
  }

  Future<FileUploadSession> createUploadSession({
    String? parentId,
    required String fileName,
    required int sizeBytes,
    String? mimeType,
    String? sha256,
    int? partSizeBytes,
    String? spaceType,
    String? asVersionOfFileId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/uploads/sessions',
      data: {
        'parentId': parentId,
        'fileName': fileName,
        'sizeBytes': sizeBytes,
        if (mimeType != null && mimeType.isNotEmpty) 'mimeType': mimeType,
        if (sha256 != null && sha256.isNotEmpty) 'sha256': sha256,
        if (partSizeBytes != null) 'partSizeBytes': partSizeBytes,
        if (spaceType != null) 'spaceType': spaceType,
        if (asVersionOfFileId != null && asVersionOfFileId.isNotEmpty)
          'asVersionOfFileId': asVersionOfFileId,
      },
    );
    return parseUploadSessionResponse(response.data);
  }

  Future<void> completeUploadPart({
    required String uploadId,
    required int partNumber,
    required String eTag,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/uploads/$uploadId/parts/$partNumber/complete',
      data: {'partNumber': partNumber, 'eTag': eTag},
    );
    parseEnvelope(response.data);
  }

  /// 顺延上传会话有效期；过期前恢复上传必须先调用。
  Future<FileUploadSession> extendUploadSession(String uploadId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/uploads/$uploadId/extend',
    );
    return parseUploadSessionResponse(response.data);
  }

  Future<FileUploadPartsInfo> listUploadParts(String uploadId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/uploads/$uploadId/parts',
    );
    return parseUploadPartsResponse(response.data);
  }

  /// 按需获取单个分片的预签名上传地址。
  ///
  /// 创建会话只返回前若干个分片的地址，其余分片在上传前逐个拉取，
  /// 避免一次请求在事务内生成上千个签名。
  Future<String> getUploadPartUrl({
    required String uploadId,
    required int partNumber,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/uploads/$uploadId/parts/$partNumber/url',
    );
    final data = parseData(response.data);
    final uploadUrl = data['uploadUrl']?.toString();
    if (uploadUrl == null || uploadUrl.isEmpty) {
      throw const AppException(
        code: AppErrorCodes.uploadUrlMissing,
        message: AppErrorCodes.uploadUrlMissing,
      );
    }
    return uploadUrl;
  }

  Future<String> putUploadUrl({
    required String uploadUrl,
    required Stream<List<int>> data,
    required int contentLength,
    FileUploadCancellationToken? cancellationToken,
    FileUploadProgressCallback? onProgress,
  }) async {
    final dioCancelToken = CancelToken();
    void forwardCancel() => dioCancelToken.cancel('file-upload-cancelled');
    cancellationToken?.addListener(forwardCancel);
    final resolvedUploadUrl = resolveRelativeContentUrl(uploadUrl);
    try {
      final response = await _uploadDio.put<dynamic>(
        resolvedUploadUrl,
        data: data,
        cancelToken: dioCancelToken,
        onSendProgress: onProgress,
        options: Options(
          contentType: FileApiBase._binaryContentType,
          headers: {Headers.contentLengthHeader: contentLength},
          responseType: ResponseType.plain,
          validateStatus:
              (status) => status != null && status >= 200 && status < 300,
        ),
      );
      return (response.headers.value('etag') ??
              response.headers.value('ETag') ??
              '')
          .replaceAll('"', '');
    } finally {
      cancellationToken?.removeListener(forwardCancel);
    }
  }

  Future<FileUploadCompleteResult> completeUploadSession({
    required String sessionId,
    String? sha256,
    String? asVersionOfFileId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/uploads/$sessionId/complete',
      data: {
        if (sha256 != null && sha256.isNotEmpty) 'sha256': sha256,
        if (asVersionOfFileId != null && asVersionOfFileId.isNotEmpty)
          'asVersionOfFileId': asVersionOfFileId,
      },
    );
    return FileUploadCompleteResult.fromJson(parseData(response.data));
  }

  Future<void> cancelUploadSession(String uploadId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/uploads/$uploadId',
    );
    parseEmptyResponse(response.data);
  }
}

mixin FileApiExternal on FileApiBase {
  Future<List<ExternalStorageAccount>> listExternalStorages() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-storages',
    );
    return parseExternalStoragePageResponse(response.data);
  }

  /// 列出可用连接器目录。
  Future<List<ExternalStorageConnector>> listExternalConnectors() async {
    // 后端返回 ApiResponse<List<...>> 对象信封，按 List 声明响应类型会让 Dio
    // 在 cast 时抛错，调用方的 catch 把它降级成空列表。
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-connectors',
    );
    final items = parseEnvelope(response.data)['data'];
    if (items is! List) {
      return const [];
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map(
          (json) => ExternalStorageConnector(
            code: json['code']?.toString() ?? '',
            displayName: json['displayName']?.toString() ?? '',
            authMode: json['authMode']?.toString() ?? '',
            availability: json['availability']?.toString() ?? '',
            oauthConfigured: json['oauthConfigured'] != false,
          ),
        )
        .where((item) => item.code.isNotEmpty)
        .toList();
  }

  Future<ExternalStorageAccount> createExternalStorage({
    required String provider,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/external-storages',
      data: {
        'provider': provider,
        'displayName': displayName,
        'encryptedCredentials': encryptedCredentials,
      },
    );
    return parseExternalStorageResponse(response.data);
  }

  Future<ExternalStorageAccount> updateExternalStorage({
    required String accountId,
    required String displayName,
    required String encryptedCredentials,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}',
      data: {
        'displayName': displayName,
        'encryptedCredentials': encryptedCredentials,
      },
    );
    return parseExternalStorageResponse(response.data);
  }

  Future<void> disableExternalStorage(String accountId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}',
    );
    parseEmptyResponse(response.data);
  }

  Future<void> deleteExternalStorage(String accountId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/permanent',
    );
    parseEmptyResponse(response.data);
  }

  Future<List<ExternalFileItem>> browseExternalStorage(
    String accountId,
    String path,
  ) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/browse',
      queryParameters: {'path': path},
      options: Options(receiveTimeout: FileApiBase._externalStorageTimeout),
    );
    final data = parseData(response.data);
    final items = data['items'];
    if (items is! List) {
      return const [];
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map(FileApiBase._responseParser.parseExternalFileItem)
        .toList();
  }

  /// 分页浏览外部存储目录：返回页内容与分页元数据，子表页码控件消费。
  Future<({List<ExternalFileItem> items, FilesSubPageMeta meta})>
  browseExternalStoragePage(
    String accountId,
    String path, {
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/browse',
      queryParameters: {'path': path, 'page': page, 'size': size},
      options: Options(receiveTimeout: FileApiBase._externalStorageTimeout),
    );
    final data = parseData(response.data);
    final rawItems = data['items'];
    final items =
        rawItems is List
            ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(FileApiBase._responseParser.decodeExternalFile)
                .toList(growable: false)
            : const <ExternalFileItem>[];
    return (
      items: items,
      meta: FilesSubPageMeta(
        page: (data['page'] as num?)?.toInt() ?? page,
        size: (data['size'] as num?)?.toInt() ?? size,
        totalElements: (data['totalElements'] as num?)?.toInt() ?? items.length,
        totalPages: (data['totalPages'] as num?)?.toInt() ?? 1,
      ),
    );
  }

  Future<ImportTask> createImportTask(
    String accountId, {
    required String sourcePath,
    required String sourceKind,
    String? targetParentId,
    String? spaceType,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/import',
      data: {
        'sourcePath': sourcePath,
        'sourceKind': sourceKind,
        if (targetParentId != null) 'targetParentId': targetParentId,
        if (spaceType != null) 'spaceType': spaceType,
      },
    );
    return FileApiBase._responseParser.parseImportTask(
      parseData(response.data),
    );
  }

  /// 申请外部存储文件直览/直下票据（零入库污染、零主存储复制）。
  Future<ExternalContentTicket> createExternalContentTicket(
    String accountId, {
    required String path,
    String disposition = 'inline',
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/content-ticket',
      data: {'path': path, 'disposition': disposition},
      options: Options(receiveTimeout: FileApiBase._externalStorageTimeout),
    );
    final data = parseData(response.data);
    final rawContentUrl = data['contentUrl']?.toString() ?? '';
    final rawDownloadUrl = data['downloadUrl']?.toString() ?? rawContentUrl;
    return ExternalContentTicket(
      playbackSessionId: data['playbackSessionId']?.toString(),
      contentUrl: resolveRelativeContentUrl(rawContentUrl),
      downloadUrl: resolveRelativeContentUrl(rawDownloadUrl),
      fileName: data['fileName']?.toString() ?? '',
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      mimeType: data['mimeType']?.toString() ?? 'application/octet-stream',
      expiresAt:
          DateTime.tryParse(data['expiresAt']?.toString() ?? '')?.toLocal(),
      storageSourceKind:
          data['storageSourceKind']?.toString() ?? 'RCLONE_EXTERNAL',
    );
  }

  /// 读取外部纯文本文件预览（流式读取并按 1 MiB 硬截断，防止上游忽略 Range 返回大文件引发 OOM）。
  Future<String> loadExternalTextPreview(
    String contentUrl, {
    int? sizeBytes,
  }) async {
    if (sizeBytes == 0) {
      return '';
    }
    final resolvedUrl = resolveRelativeContentUrl(contentUrl);
    final useRange =
        sizeBytes == null || sizeBytes > FileApiBase._textPreviewMaxBytes;
    final response = await _uploadDio.get<ResponseBody>(
      resolvedUrl,
      options: Options(
        responseType: ResponseType.stream,
        headers:
            useRange
                ? {'Range': 'bytes=0-${FileApiBase._textPreviewMaxBytes - 1}'}
                : null,
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    final status = response.statusCode ?? 500;
    if (status == 416) {
      final contentRange = response.headers.value('content-range') ?? '';
      if (contentRange.endsWith('/0')) {
        return '';
      }
    }
    if (status != 200 && status != 206) {
      throw AppException(
        code: AppErrorCodes.operationFailed,
        message: 'HTTP $status',
      );
    }
    final body = response.data;
    if (body == null) {
      return '';
    }
    final bytes = BytesBuilder(copy: false);
    var remaining = FileApiBase._textPreviewMaxBytes;
    await for (final chunk in body.stream) {
      if (remaining <= 0) {
        break;
      }
      if (chunk.length <= remaining) {
        bytes.add(chunk);
        remaining -= chunk.length;
      } else {
        bytes.add(chunk.sublist(0, remaining));
        remaining = 0;
      }
    }
    return decodeTextFileBytes(bytes.takeBytes());
  }

  Future<List<ImportTask>> listImportTasks() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-storages/import-tasks',
    );
    return FileApiBase._responseParser
        .parsePageItems(response.data)
        .map(FileApiBase._responseParser.parseImportTask)
        .toList();
  }

  /// 分页获取外部存储导入任务：子表页码控件消费。
  Future<FilesSubPage<ImportTask>> listImportTasksPage({
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-storages/import-tasks',
      queryParameters: {'page': page, 'size': size},
    );
    return FilesSubPage.fromJson(
      parseData(response.data),
      FileApiBase._responseParser.decodeImportTask,
    );
  }

  Future<void> cancelImportTask(String taskId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/external-storages/import-tasks/${Uri.encodeComponent(taskId)}',
    );
    parseEmptyResponse(response.data);
  }

  /// 获取外部存储空间用量
  Future<ExternalSpaceUsage> getExternalStorageSpace(String accountId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/space',
      options: Options(receiveTimeout: FileApiBase._externalStorageTimeout),
    );
    return ExternalSpaceUsage.fromJson(parseData(response.data));
  }

  /// 测试外部存储连通性
  Future<void> testExternalStorageConnection(String accountId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/external-storages/${Uri.encodeComponent(accountId)}/test',
      options: Options(receiveTimeout: FileApiBase._externalStorageTimeout),
    );
    final data = parseData(response.data);
    if (data['success'] != true) {
      throw AppException(
        code: AppErrorCodes.operationFailed,
        message: data['message']?.toString() ?? AppErrorCodes.operationFailed,
      );
    }
  }

  /// 开始 OAuth 授权，返回授权 URL。
  Future<String> startExternalOAuth({
    required String connectorCode,
    required String accountId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/external-connectors/${Uri.encodeComponent(connectorCode)}/oauth/start',
      queryParameters: {'accountId': accountId},
    );
    final data = parseData(response.data);
    // 优先使用后端下发的一次性浏览器交接启动 URL：它让实际承接授权的浏览器（原生外部浏览器或
    // 子路径 Web 新标签页）先命中后端种下 HttpOnly 绑定 Cookie，再 302 跳转至三方授权页。
    final launchUrl = data['launchUrl']?.toString() ?? '';
    if (launchUrl.isNotEmpty) {
      return apiClient.resolveUrl(launchUrl);
    }
    final url = data['authorizationUrl']?.toString() ?? '';
    if (url.isEmpty) {
      throw const AppException(
        code: AppErrorCodes.operationFailed,
        message: AppErrorCodes.operationFailed,
      );
    }
    return url;
  }

  // 共享空间相关方法
  // ============================================================

  /// 浏览共享空间目录
  Future<List<FileNode>> listSharedSpaceFiles({
    String? parentId,
    bool onlyFolders = false,
    bool uploadedByMe = false,
    String? sort,
  }) async {
    // 非分页遗留入口按后端分页上限取近似全量首页。
    final page = await listSharedSpaceFilesPage(
      parentId: parentId,
      onlyFolders: onlyFolders,
      uploadedByMe: uploadedByMe,
      sort: sort,
      size: 200,
    );
    return page.items;
  }

  Future<FileNodePage> listSharedSpaceFilesPage({
    String? parentId,
    bool onlyFolders = false,
    bool uploadedByMe = false,
    String? sort,
    int page = 0,
    int size = 10,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/shared-space/files',
      queryParameters: {
        if (parentId != null) 'parentId': parentId,
        if (onlyFolders) 'onlyFolders': true,
        if (uploadedByMe) 'uploadedByMe': true,
        if (sort != null && sort.isNotEmpty) 'sort': sort,
        'page': page,
        'size': size,
      },
    );
    return parseFilePageResponse(response.data);
  }

  /// 在共享空间创建文件夹
  Future<FileNode> createSharedFolder({
    String? parentId,
    required String name,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/shared-space/folders',
      data: {'parentId': parentId, 'name': name},
    );
    return parseFileNodeResponse(response.data);
  }

  /// 重命名共享空间文件或文件夹
  Future<FileNode> renameSharedFile({
    required String fileId,
    required String name,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/shared-space/files/${Uri.encodeComponent(fileId)}/rename',
      data: {'name': name},
    );
    return parseFileNodeResponse(response.data);
  }

  /// 在共享空间内移动文件或文件夹。
  Future<FileNode> moveSharedFile({
    required String fileId,
    required String parentId,
  }) async {
    final response = await apiClient.dio.patch<Map<String, dynamic>>(
      '/shared-space/files/${Uri.encodeComponent(fileId)}/move',
      data: {'parentId': parentId.isEmpty ? null : parentId},
    );
    return parseFileNodeResponse(response.data);
  }

  /// 移动文件到共享空间
  Future<void> moveToSharedSpace(String fileId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/shared-space/move-to-shared',
      data: {'fileNodeId': fileId},
    );
    parseEmptyResponse(response.data);
  }

  /// 从共享空间移回个人空间
  Future<void> moveToPersonalSpace(String fileId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/shared-space/move-to-personal',
      data: {'fileNodeId': fileId},
    );
    parseEmptyResponse(response.data);
  }

  /// 删除共享空间文件
  Future<void> deleteSharedFile(String fileId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/shared-space/files/${Uri.encodeComponent(fileId)}',
    );
    parseEmptyResponse(response.data);
  }

  /// 获取共享空间使用情况
  Future<SharedSpaceUsage> getSharedSpaceUsage() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/shared-space/usage',
    );
    final data = parseData(response.data);
    final rawTypes = data['typeDistribution'];
    final typeDistribution =
        rawTypes is List
            ? rawTypes
                .whereType<Map<String, dynamic>>()
                .map(
                  (item) => FileTypeStats(
                    category:
                        item['category']?.toString() ?? AppErrorCodes.other,
                    count: FileApiBase._responseParser.asInt(item['count']),
                    sizeBytes: FileApiBase._responseParser.asInt(
                      item['sizeBytes'],
                    ),
                  ),
                )
                .toList()
            : <FileTypeStats>[];
    typeDistribution.sort(
      (left, right) => right.sizeBytes.compareTo(left.sizeBytes),
    );
    return SharedSpaceUsage(
      usedBytes: FileApiBase._responseParser.asInt(data['usedBytes']),
      maxBytes: FileApiBase._responseParser.asInt(data['maxBytes']),
      fileCount: FileApiBase._responseParser.asInt(data['fileCount']),
      typeDistribution: List<FileTypeStats>.unmodifiable(typeDistribution),
    );
  }
}
