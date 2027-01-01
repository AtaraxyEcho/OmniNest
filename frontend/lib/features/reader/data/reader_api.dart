import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/errors/envelope_guard.dart';
import 'package:omninest/core/network/api_client.dart';
import 'package:omninest/core/network/capability_gate_interceptor.dart';
import 'package:omninest/features/reader/data/reader_file_downloader.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/domain/reader_tts_config.dart';
import 'package:omninest/features/tasks/domain/task_record.dart';

/// 文本书籍解析任务状态，对应后端 TextManifestDto.parseTask。
class TextParseTask {
  const TextParseTask({
    required this.id,
    required this.status,
    required this.progress,
    this.errorMessage,
    this.updatedAt,
  });

  factory TextParseTask.fromJson(Map<String, dynamic> json) {
    return TextParseTask(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      progress: ((json['progress'] as num?)?.toInt() ?? 0).clamp(0, 100),
      errorMessage: json['errorMessage']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  final String id;
  final String status;
  final int progress;
  final String? errorMessage;
  final String? updatedAt;

  bool get isParsing =>
      status == 'QUEUED' || status == 'RUNNING' || status == 'RETRY_WAIT';
}

/// 阅读器模块 API 客户端
class ReaderApi with _ReaderEnvelopeParsing {
  const ReaderApi(this.apiClient);

  static const _coverMaxBytes = FileSizeThresholds.readerCoverMaxBytes;
  static const _webBookMaxBytes = FileSizeThresholds.webBookMaxBytes;
  static const _webPdfMaxBytes = FileSizeThresholds.webPdfMaxBytes;

  final ApiClient apiClient;

  // ─── Dashboard ───────────────────────────────────────────────

  /// 获取阅读器仪表盘数据
  Future<ReaderDashboard> dashboard() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/dashboard',
    );
    return ReaderDashboard.fromJson(parseData(response.data));
  }

  // ─── Items ───────────────────────────────────────────────────

  /// 获取阅读条目列表
  ///
  /// [itemType] 可选过滤类型（EPUB、TXT、CBZ、ZIP）
  /// [query] 可选搜索关键词
  Future<List<ReaderItem>> items({String? itemType, String? query}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items',
      queryParameters: {
        if (itemType != null) 'itemType': itemType,
        if (query != null) 'query': query,
      },
    );
    return _parseList(response.data, ReaderItem.fromJson, '阅读条目列表格式不正确');
  }

  /// 分页获取阅读条目列表：书架/书库/管理页滚动加载消费。
  ///
  /// [readerType] 为 `BOOK`/`COMICS`：展示分段在服务端过滤，避免滚动分页漏项。
  /// [contentKind] 继续用于需要按实际解析能力过滤的调用方。
  /// [bookshelfOnly] 为 true 时服务端先按书架过滤再切片，总数即已加架条目数。
  Future<ReaderItemPage> itemsPage({
    String? itemType,
    String? contentKind,
    String? readerType,
    String? query,
    bool bookshelfOnly = false,
    String? readingStatus,
    String? collectionId,
    String? genre,
    String? seriesName,
    String? spaceType,
    String? sortBy,
    String? sortDir,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/page',
      queryParameters: {
        if (itemType != null) 'itemType': itemType,
        if (contentKind != null) 'contentKind': contentKind,
        if (readerType != null) 'readerType': readerType,
        if (query != null) 'query': query,
        if (bookshelfOnly) 'bookshelfOnly': true,
        if (readingStatus != null && readingStatus.isNotEmpty)
          'readingStatus': readingStatus,
        if (collectionId != null && collectionId.isNotEmpty)
          'collectionId': collectionId,
        if (genre != null && genre.isNotEmpty) 'genre': genre,
        if (seriesName != null && seriesName.isNotEmpty)
          'seriesName': seriesName,
        if (spaceType != null && spaceType.isNotEmpty) 'spaceType': spaceType,
        if (sortBy != null && sortBy.isNotEmpty) 'sortBy': sortBy,
        if (sortDir != null && sortDir.isNotEmpty) 'sortDir': sortDir,
        'page': page,
        'size': size,
      },
    );
    return ReaderItemPage.fromJson(parseData(response.data));
  }

  // ─── 显式阅读状态 / 分面 / 书单 / 批量操作 ───────────────────

  /// 显式设置当前用户的单书阅读状态（UNREAD / READING / COMPLETED）。
  Future<ReaderProgress?> updateReadingStatus(
    String itemId, {
    required String readingStatus,
    bool resetProgress = false,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/items/$itemId/status',
      data: <String, dynamic>{
        'readingStatus': readingStatus,
        'resetProgress': resetProgress,
      },
    );
    final data = parseEnvelope(response.data)['data'];
    if (data is! Map) {
      return null;
    }
    return ReaderProgress.fromJson(Map<String, dynamic>.from(data));
  }

  /// 获取书库/书架分面计数（各阅读状态数量 + Top 24 高频标签）。
  Future<ReaderFacets> getFacets({
    String? readerType,
    bool bookshelfOnly = false,
    String? collectionId,
    String? spaceType,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/facets',
      queryParameters: {
        if (readerType != null && readerType.isNotEmpty)
          'readerType': readerType,
        if (bookshelfOnly) 'bookshelfOnly': true,
        if (collectionId != null && collectionId.isNotEmpty)
          'collectionId': collectionId,
        if (spaceType != null && spaceType.isNotEmpty) 'spaceType': spaceType,
      },
    );
    return ReaderFacets.fromJson(parseData(response.data));
  }

  /// 列出当前用户的全部自定义书单。
  Future<List<ReaderCollection>> listCollections() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/collections',
    );
    return _parseList(response.data, ReaderCollection.fromJson, '书单列表格式不正确');
  }

  /// 创建自定义书单。
  Future<ReaderCollection> createCollection({
    required String name,
    String? description,
    String? icon,
    String? accentColor,
    bool pinned = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/collections',
      data: <String, dynamic>{
        'name': name,
        if (description != null) 'description': description,
        if (icon != null) 'icon': icon,
        if (accentColor != null) 'accentColor': accentColor,
        'pinned': pinned,
      },
    );
    return ReaderCollection.fromJson(parseData(response.data));
  }

  /// 更新自定义书单。
  Future<ReaderCollection> updateCollection(
    String collectionId, {
    String? name,
    String? description,
    String? icon,
    String? accentColor,
    int? sortOrder,
    bool? pinned,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/collections/$collectionId',
      data: <String, dynamic>{
        if (name != null) 'name': name,
        if (description != null) 'description': description,
        if (icon != null) 'icon': icon,
        if (accentColor != null) 'accentColor': accentColor,
        if (sortOrder != null) 'sortOrder': sortOrder,
        if (pinned != null) 'pinned': pinned,
      },
    );
    return ReaderCollection.fromJson(parseData(response.data));
  }

  /// 删除自定义书单（仅删映射，不删原书）。
  Future<void> deleteCollection(String collectionId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/collections/$collectionId',
    );
    parseEnvelope(response.data);
  }

  /// 批量将书目加入自定义书单。
  Future<int> addItemsToCollection(
    String collectionId,
    List<String> itemIds,
  ) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/collections/$collectionId/items',
      data: <String, dynamic>{'itemIds': itemIds},
    );
    final raw = parseEnvelope(response.data)['data'];
    return (raw as num?)?.toInt() ?? 0;
  }

  /// 批量将书目移出自定义书单。
  Future<void> removeItemsFromCollection(
    String collectionId,
    List<String> itemIds,
  ) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/collections/$collectionId/items',
      data: <String, dynamic>{'itemIds': itemIds},
    );
    parseEnvelope(response.data);
  }

  /// 重排自定义书单内条目顺序。
  Future<void> reorderCollectionItems(
    String collectionId,
    List<String> orderedItemIds,
  ) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/collections/$collectionId/items/reorder',
      data: <String, dynamic>{'orderedItemIds': orderedItemIds},
    );
    parseEnvelope(response.data);
  }

  /// 执行阅读库统一批量操作。
  Future<ReaderBatchResult> batchExecute({
    required ReaderBatchAction action,
    required List<String> itemIds,
    String? readingStatus,
    bool? resetProgress,
    String? collectionId,
    bool? deleteSourceFiles,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/batch',
      data: <String, dynamic>{
        'action': action.apiValue,
        'itemIds': itemIds,
        if (readingStatus != null) 'readingStatus': readingStatus,
        if (resetProgress != null) 'resetProgress': resetProgress,
        if (collectionId != null) 'collectionId': collectionId,
        if (deleteSourceFiles != null) 'deleteSourceFiles': deleteSourceFiles,
      },
    );
    return ReaderBatchResult.fromJson(parseData(response.data));
  }

  // ─── Phase B: 单书活动 / 阅读目标 / 年度热力图 / 系列详情 ───

  /// 获取单本书的专属阅读活动报告（累计时长、会话数、日分布与最近 20 条会话）。
  Future<ReaderItemActivity> getItemActivity(
    String itemId, {
    int days = 30,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/activity',
      queryParameters: {'days': days},
    );
    return ReaderItemActivity.fromJson(parseData(response.data));
  }

  /// 获取当前用户的阅读目标与实时达成数据。
  Future<ReaderReadingGoal> getReadingGoals() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/stats/goals',
    );
    return ReaderReadingGoal.fromJson(parseData(response.data));
  }

  /// 更新当前用户的阅读目标（每日分钟 / 每周分钟 / 年度完本数）。
  Future<ReaderReadingGoal> updateReadingGoals({
    required int dailyMinutesTarget,
    required int weeklyMinutesTarget,
    required int yearlyBooksTarget,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/stats/goals',
      data: <String, dynamic>{
        'dailyMinutesTarget': dailyMinutesTarget,
        'weeklyMinutesTarget': weeklyMinutesTarget,
        'yearlyBooksTarget': yearlyBooksTarget,
      },
    );
    return ReaderReadingGoal.fromJson(parseData(response.data));
  }

  /// 获取指定自然年的 365 天阅读热力图。
  Future<ReaderHeatmap> getReadingHeatmap({int? year}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/stats/heatmap',
      queryParameters: {if (year != null) 'year': year},
    );
    return ReaderHeatmap.fromJson(parseData(response.data));
  }

  /// 分页获取书库系列列表。
  Future<ReaderSeriesPage> listSeries({
    String? query,
    int page = 0,
    int size = 50,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/series',
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        'page': page,
        'size': size,
      },
    );
    return ReaderSeriesPage.fromJson(parseData(response.data));
  }

  /// 获取指定系列的完整详情与有序分卷列表。
  Future<ReaderSeriesDetail> getSeriesDetail({
    String? seriesKey,
    String? name,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/series/detail',
      queryParameters: {
        if (seriesKey != null && seriesKey.isNotEmpty) 'seriesKey': seriesKey,
        if (name != null && name.isNotEmpty) 'name': name,
      },
    );
    return ReaderSeriesDetail.fromJson(parseData(response.data));
  }

  /// 获取阅读条目详情（含进度）
  Future<ReaderItemDetail> detail(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId',
    );
    return ReaderItemDetail.fromJson(parseData(response.data));
  }

  /// 获取服务端持久化的 EPUB/TXT 章节清单。
  Future<
    ({
      ParsedBook book,
      String importStatus,
      String? errorCode,
      String? errorMessage,
      TextParseTask? parseTask,
    })
  >
  getTextManifest(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/text/manifest',
    );
    final data = parseData(response.data);
    final chaptersData = data['chapters'];
    final chapters = <ParsedChapter>[];
    if (chaptersData is List) {
      for (final value in chaptersData) {
        if (value is! Map) continue;
        final chapter = Map<String, dynamic>.from(value);
        final index = (chapter['index'] as num?)?.toInt() ?? chapters.length;
        chapters.add(
          ParsedChapter(
            number: index + 1,
            title: chapter['title']?.toString() ?? '第 ${index + 1} 章',
            xhtmlContent: '',
            charCount: (chapter['charCount'] as num?)?.toInt() ?? 0,
            contentPath: chapter['contentPath']?.toString(),
            chapterKey: chapter['chapterKey']?.toString(),
            level: (chapter['level'] as num?)?.toInt() ?? 0,
            sourceStartOffset: (chapter['sourceStartOffset'] as num?)?.toInt(),
            sourceEndOffset: (chapter['sourceEndOffset'] as num?)?.toInt(),
            bodyStartOffset: (chapter['bodyStartOffset'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }
    final parseTaskData = data['parseTask'];
    return (
      book: ParsedBook(
        title: data['title']?.toString(),
        author: data['author']?.toString(),
        description: data['description']?.toString(),
        publisher: data['publisher']?.toString(),
        language: data['language']?.toString(),
        chapters: chapters,
      ),
      importStatus: data['importStatus']?.toString() ?? 'PARSING',
      errorCode: data['errorCode']?.toString(),
      errorMessage: data['errorMessage']?.toString(),
      parseTask:
          parseTaskData is Map
              ? TextParseTask.fromJson(Map<String, dynamic>.from(parseTaskData))
              : null,
    );
  }

  /// 获取 TXT 单章的服务端解码正文（UTF-8）。
  ///
  /// 服务端在解析任务里把每章派生成独立文件；未派生（旧数据尚未重解析、空正文、
  /// 超过单章返回上限，或节点已被清理）时返回业务码 6003，调用方据此回退本地解析链。
  /// 返回的 `text` 已去掉标题行，`bodyStartOffset` 为标题行在整章区间中的长度，
  /// 客户端用它还原完整偏移域。
  Future<({String text, int charCount, int bodyStartOffset})> getChapterText(
    String itemId,
    int chapterIndex,
  ) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/text/chapters/$chapterIndex',
    );
    final data = parseData(response.data);
    final text = data['text'];
    if (text is! String) {
      throw const AppException(
        code: 'INVALID_RESPONSE',
        message: '章节正文响应格式不正确',
      );
    }
    return (
      text: text,
      charCount: (data['charCount'] as num?)?.toInt() ?? 0,
      bodyStartOffset: (data['bodyStartOffset'] as num?)?.toInt() ?? 0,
    );
  }

  /// 删除阅读条目
  Future<TaskSubmission> deleteItem(
    String itemId, {
    bool cascade = false,
  }) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/items/$itemId',
      queryParameters: {'cascade': cascade},
    );
    return TaskSubmission.fromJson(parseData(response.data));
  }

  /// 取消仍在排队或解析中的阅读导入任务。
  Future<void> cancelImport(String itemId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/import/cancel',
    );
    parseEnvelope(response.data);
  }

  // ─── File Download ───────────────────────────────────────────

  /// 获取原始文件临时下载票据。
  Future<ReaderFileTicket> getFileTicket(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/file-ticket',
    );
    final data = Map<String, dynamic>.from(parseData(response.data));
    final rawUrl = data['downloadUrl']?.toString();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      data['downloadUrl'] = apiClient.resolveUrl(rawUrl);
    }
    return ReaderFileTicket.fromJson(data);
  }

  /// Web 兼容路径：从签名地址读取原始文件字节。
  ///
  /// PDF 上限 128MiB；EPUB/TXT 维持 32MiB。
  Future<Uint8List> downloadFileBytes(String itemId, {String? itemType}) async {
    final ticket = await getFileTicket(itemId);
    if (ticket.downloadUrl.isEmpty || ticket.sizeBytes <= 0) {
      throw const AppException(
        code: 'READER_FILE_TICKET_INVALID',
        message: '阅读文件下载票据无效',
      );
    }
    final isPdf = itemType?.toUpperCase() == 'PDF';
    final maxBytes = isPdf ? _webPdfMaxBytes : _webBookMaxBytes;
    if (ticket.sizeBytes > maxBytes) {
      throw AppException(
        code: isPdf ? 'READER_WEB_PDF_TOO_LARGE' : 'READER_WEB_FILE_TOO_LARGE',
        message: isPdf ? 'errorWebPdfTooLarge' : 'errorWebBookTooLarge',
      );
    }
    final response = await apiClient.dio.get<List<int>>(
      ticket.downloadUrl,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(minutes: 5),
        extra: const {ApiClient.skipAuthorizationKey: true},
        validateStatus:
            (status) => status != null && status >= 200 && status < 300,
      ),
    );
    final bytes = _asUint8List(response.data);
    if (bytes.length != ticket.sizeBytes) {
      throw AppException(
        code: 'READER_FILE_SIZE_MISMATCH',
        message: '阅读文件大小校验失败',
        details: {
          'expectedBytes': ticket.sizeBytes,
          'actualBytes': bytes.length,
        },
      );
    }
    final expectedDigest = ticket.sha256?.trim().toLowerCase();
    if (expectedDigest != null && expectedDigest.isNotEmpty) {
      // 这里是 Web 专用路径：单 isolate 上整包一次 sha256 会把主线程占住数秒，
      // 分块并在块间让出事件循环，帧调度才有机会执行。
      final actual = await _sha256HexChunked(bytes);
      if (actual != expectedDigest) {
        throw const AppException(
          code: 'READER_FILE_DIGEST_MISMATCH',
          message: '阅读文件完整性校验失败',
        );
      }
    }
    return bytes;
  }

  static const _digestChunkBytes = 1 << 20;

  /// 分块计算 SHA-256；每块之间让出一次事件循环。
  Future<String> _sha256HexChunked(Uint8List data) async {
    late Digest completed;
    final output = ChunkedConversionSink<Digest>.withCallback(
      (digests) => completed = digests.single,
    );
    final input = sha256.startChunkedConversion(output);
    for (var offset = 0; offset < data.length; offset += _digestChunkBytes) {
      final end = offset + _digestChunkBytes;
      final stop = end > data.length ? data.length : end;
      input.add(data.sublist(offset, stop));
      if (stop < data.length) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    input.close();
    return completed.toString();
  }

  /// 原生平台路径：从签名地址直接写入临时文件。
  Future<void> downloadFileToPath(String itemId, String destinationPath) async {
    final ticket = await getFileTicket(itemId);
    await downloadReaderFileToPath(
      dio: apiClient.dio,
      ticket: ticket,
      destinationPath: destinationPath,
    );
  }

  /// 获取漫画页面图片字节。
  Future<Uint8List> getPageImage(String pageId) async {
    final response = await apiClient.dio.get<List<int>>(
      '/reader/pages/$pageId/image',
      options: Options(
        responseType: ResponseType.bytes,
        // bytes 响应没有信封：必须只接受 2xx，否则 4xx 错误 JSON 会被当成图片。
        validateStatus:
            (status) => status != null && status >= 200 && status < 300,
      ),
    );
    final bytes = _asUint8List(response.data);
    if (bytes.isEmpty) {
      throw const AppException(
        message: '漫画图片为空',
        code: 'READER_COMIC_IMAGE_EMPTY',
      );
    }
    return bytes;
  }

  /// 获取有界封面图片字节。
  Future<Uint8List?> getCoverImage(String itemId) async {
    final response = await apiClient.dio.get<ResponseBody>(
      '/reader/items/$itemId/cover',
      options: Options(
        responseType: ResponseType.stream,
        headers: {'Range': 'bytes=0-${_coverMaxBytes - 1}'},
        validateStatus: (status) => status == 200 || status == 206,
      ),
    );
    final body = response.data;
    if (body == null) {
      return null;
    }

    final bytes = BytesBuilder(copy: false);
    var remaining = _coverMaxBytes;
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
    final result = bytes.takeBytes();
    return result.isEmpty ? null : result;
  }

  // ─── Progress ────────────────────────────────────────────────

  /// 更新阅读进度（自动写回）：无能力时静默 no-op，不发网络。
  ///
  /// [clientUpdatedAt] 是这条进度的本地记录时刻，不是发送时刻：离线补传必须带
  /// 原记录时刻，服务端据此拒绝迟到的旧上报覆盖其他设备刚写入的位置。
  Future<void> updateProgress({
    required String itemId,
    int charOffset = 0,
    required double progressPercent,
    String readingMode = 'scroll',
    String? chapterId,
    String? pageId,
    int? pageIndex,
    String? pageFingerprint,
    String? sourceId,
    int? sourcePageIndex,
    String? catalogKey,
    int? manifestVersion,
    double? intraPageOffset,
    DateTime? clientUpdatedAt,
  }) async {
    if (!apiClient.hasPermission(activityWritePermission)) {
      return;
    }
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/items/$itemId/progress',
      data: {
        'charOffset': charOffset,
        'progressPercent': progressPercent.clamp(0.0, 1.0),
        'readingMode': readingMode,
        if (chapterId != null) 'chapterId': chapterId,
        if (pageId != null) 'pageId': pageId,
        if (pageIndex != null) 'pageIndex': pageIndex,
        if (pageFingerprint != null) 'pageFingerprint': pageFingerprint,
        if (sourceId != null) 'sourceId': sourceId,
        if (sourcePageIndex != null) 'sourcePageIndex': sourcePageIndex,
        if (catalogKey != null) 'catalogKey': catalogKey,
        if (manifestVersion != null) 'manifestVersion': manifestVersion,
        if (intraPageOffset != null) 'intraPageOffset': intraPageOffset,
        if (clientUpdatedAt != null)
          'clientUpdatedAt': clientUpdatedAt.toUtc().toIso8601String(),
      },
    );
    parseEnvelope(response.data);
  }

  // ─── Bookmarks ───────────────────────────────────────────────

  /// 获取条目的书签列表
  Future<List<ReaderBookmark>> bookmarks(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/bookmarks',
    );
    return _parseList(response.data, ReaderBookmark.fromJson, '书签列表格式不正确');
  }

  /// 创建书签（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<ReaderBookmark> createBookmark({
    required String itemId,
    required int charOffset,
    required double progressPercent,
    String? chapterId,
    String? note,
    String? clientOperationId,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/bookmarks',
      data: {
        if (chapterId != null) 'chapterId': chapterId,
        'charOffset': charOffset,
        'progressPercent': progressPercent.clamp(0.0, 1.0),
        if (note != null) 'note': note,
        if (clientOperationId != null) 'clientOperationId': clientOperationId,
      },
    );
    return ReaderBookmark.fromJson(parseData(response.data));
  }

  /// 删除书签（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> deleteBookmark(String bookmarkId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/bookmarks/$bookmarkId',
    );
    // 必须校验信封：Dio 的 validateStatus 放行 4xx，不看信封就等于把服务端拒绝
    // 当成同步成功，队列会清掉墓碑行、本地删除变成死灰复燃。
    parseEnvelope(response.data);
  }

  // ─── Annotations ─────────────────────────────────────────────

  /// 获取条目的标注列表
  Future<List<ReaderAnnotation>> annotations(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/annotations',
    );
    return _parseList(response.data, ReaderAnnotation.fromJson, '标注列表格式不正确');
  }

  /// 创建标注（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<ReaderAnnotation> createAnnotation({
    required String itemId,
    String? chapterId,
    required int startOffset,
    required int endOffset,
    String? highlightText,
    String? note,
    String? color,
    String? style,
    String? clientOperationId,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/annotations',
      data: {
        if (chapterId != null) 'chapterId': chapterId,
        'startOffset': startOffset,
        'endOffset': endOffset,
        if (highlightText != null) 'highlightText': highlightText,
        if (note != null) 'note': note,
        if (color != null) 'color': color,
        if (style != null) 'style': style,
        if (clientOperationId != null) 'clientOperationId': clientOperationId,
      },
    );
    return ReaderAnnotation.fromJson(parseData(response.data));
  }

  /// 更新标注（用户主动写）：无能力时抛 FORBIDDEN。
  Future<ReaderAnnotation> updateAnnotation(
    String annotationId, {
    String? note,
    String? color,
    String? style,
    int? expectedVersion,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/annotations/$annotationId',
      data: {
        if (note != null) 'note': note,
        if (color != null) 'color': color,
        if (style != null) 'style': style,
        if (expectedVersion != null) 'expectedVersion': expectedVersion,
      },
    );
    return ReaderAnnotation.fromJson(parseData(response.data));
  }

  /// 删除标注（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> deleteAnnotation(String annotationId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/annotations/$annotationId',
    );
    parseEnvelope(response.data);
  }

  // ─── Notes ───────────────────────────────────────────────────

  /// 获取条目的笔记列表
  Future<List<ReaderNote>> notes(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/notes',
    );
    return _parseList(response.data, ReaderNote.fromJson, '笔记列表格式不正确');
  }

  /// 创建笔记（用户主动写）：无能力时抛 FORBIDDEN，禁止假成功。
  Future<ReaderNote> createNote({
    required String itemId,
    int? charOffset,
    String? title,
    required String content,
    String? clientOperationId,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/notes',
      data: {
        if (charOffset != null) 'charOffset': charOffset,
        if (title != null) 'title': title,
        'content': content,
        if (clientOperationId != null) 'clientOperationId': clientOperationId,
      },
    );
    return ReaderNote.fromJson(parseData(response.data));
  }

  /// 更新笔记（用户主动写）：无能力时抛 FORBIDDEN。
  Future<ReaderNote> updateNote(
    String noteId, {
    String? title,
    required String content,
    int? expectedVersion,
  }) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/notes/$noteId',
      data: {
        if (title != null) 'title': title,
        'content': content,
        if (expectedVersion != null) 'expectedVersion': expectedVersion,
      },
    );
    return ReaderNote.fromJson(parseData(response.data));
  }

  /// 删除笔记（用户主动写）：无能力时抛 FORBIDDEN。
  Future<void> deleteNote(String noteId) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/notes/$noteId',
    );
    parseEnvelope(response.data);
  }

  // ─── Bookshelf ───────────────────────────────────────────────

  /// 幂等设定条目的书架状态（用户主动写）：无能力时抛 FORBIDDEN。
  ///
  /// 与书签/批注/笔记的删除同口径：Dio 放行 4xx，不读信封就等于把服务端的 403/404/409
  /// 当成写入成功，控制器随后按服务端事实刷新，按钮翻过去又翻回来且没有任何提示。
  /// 目标状态显式传入，弱网重传不会把"加入书架"翻成"移出书架"。
  Future<void> setBookshelf(String itemId, {required bool onBookshelf}) async {
    apiClient.requirePermission(activityWritePermission);
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/bookshelf',
      queryParameters: {'bookshelf': onBookshelf},
    );
    parseEnvelope(response.data);
  }

  // ─── Sessions ────────────────────────────────────────────────

  /// 记录阅读会话（自动写回）：无能力时静默 no-op，不发网络。
  Future<void> recordSession({
    required String clientSessionId,
    required String itemId,
    required String startedAt,
    required String endedAt,
    required int durationSeconds,
  }) async {
    if (!apiClient.hasPermission(activityWritePermission)) {
      return;
    }
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/sessions',
      data: {
        'clientSessionId': clientSessionId,
        'startedAt': startedAt,
        'endedAt': endedAt,
        'durationSeconds': durationSeconds,
      },
    );
    parseEnvelope(response.data);
  }

  // ─── Comics ──────────────────────────────────────────────────

  /// 重试失败的漫画来源（异步，任务入队后立即返回）。
  Future<bool> retryComicSource(String itemId, String sourceId) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/reader/items/$itemId/comic/sources/$sourceId/retry',
      );
      ensureEnvelopeSuccess(response.data, fallbackMessage: '重试漫画来源失败');
      return true;
    } on Exception {
      return false;
    }
  }

  /// 删除漫画来源及其页面。
  Future<void> deleteComicSource(String itemId, String sourceId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/items/$itemId/comic/sources/$sourceId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '删除漫画来源失败');
  }

  /// 获取漫画清单（来源 + 目录 + 页面）。
  ///
  /// 从后端读取已持久化的清单。漫画上传后由后端异步解析，
  /// 前端阅读链路不主动同步生成清单。
  Future<ComicManifest> getComicManifest(String itemId) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/comic/manifest',
    );
    final data = parseData(response.data);
    if (data.isEmpty) {
      throw const AppException(
        message: '漫画清单为空',
        code: 'READER_COMIC_MANIFEST_EMPTY',
      );
    }
    return _comicManifestFromData(itemId, data);
  }

  ComicManifest _comicManifestFromData(
    String itemId,
    Map<String, dynamic> data,
  ) {
    return ComicManifest.fromJson({
      'itemId': data['itemId'] ?? itemId,
      'sources': data['sources'] ?? [],
      'catalog': data['catalog'] ?? [],
      'pages': data['pages'] ?? [],
      'manifestVersion': data['manifestVersion'] ?? 0,
      'importStatus': data['importStatus'] ?? 'READY',
      'readingDirection': data['readingDirection'],
      'parseTask': data['parseTask'],
    });
  }

  /// 重新解析阅读条目。
  ///
  /// 文本条目由前端清理本地解析缓存；漫画条目由后端异步重建清单。
  Future<ReaderItem> reparseItem(String itemId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/reparse',
    );
    return ReaderItem.fromJson(parseData(response.data));
  }

  // ─── Stats ───────────────────────────────────────────────────

  /// 获取阅读统计
  Future<ReaderReadingStats> getStats() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/stats',
    );
    return ReaderReadingStats.fromJson(parseData(response.data));
  }

  /// 阅读统计概览（统计页）：每日分钟数、完成/在读计数与在读列表。
  Future<ReaderStatsOverview> getStatsOverview({int days = 14}) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/stats/overview',
      queryParameters: {'days': days},
    );
    return ReaderStatsOverview.fromJson(parseData(response.data));
  }

  /// 更新条目元数据（用户级，仅限自己的条目）
  Future<void> updateItemMetadata({
    required String itemId,
    required Map<String, dynamic> fields,
  }) async {
    final response = await apiClient.dio.put<Map<String, dynamic>>(
      '/reader/items/$itemId/metadata',
      data: fields,
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '更新条目元数据失败');
  }

  /// 重新提取单本图书的本地内嵌与旁挂元数据（只补空位，不覆盖手工编辑）。
  Future<ReaderItem> extractLocalMetadata(String itemId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/metadata/extract-local',
    );
    return ReaderItem.fromJson(parseData(response.data));
  }

  /// 恢复单本图书的本地原始元数据快照。
  Future<ReaderItem> restoreOriginalMetadata(String itemId) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/metadata/restore',
    );
    return ReaderItem.fromJson(parseData(response.data));
  }

  /// 异步批量补全存量图书缺失的本地内嵌元数据。
  Future<ReaderScrapeBatchResult> backfillLocalMetadata({
    bool includeShared = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/metadata/backfill-local',
      data: {'force': false, 'includeShared': includeShared},
    );
    return ReaderScrapeBatchResult.fromJson(parseData(response.data));
  }

  /// 查询单本图书的多源在线刮削候选。
  Future<List<ReaderScrapeCandidate>> searchScrapeCandidates(
    String itemId, {
    String? query,
    String? isbn,
    String? provider,
  }) async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/items/$itemId/scrape/candidates',
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
        if (isbn != null && isbn.trim().isNotEmpty) 'isbn': isbn.trim(),
        if (provider != null && provider.trim().isNotEmpty)
          'provider': provider.trim(),
      },
    );
    return _parseList(
      response.data,
      ReaderScrapeCandidate.fromJson,
      '刮削候选列表格式不正确',
    );
  }

  /// 经服务端出站代理拉取刮削候选远程封面预览字节（复用服务端代理与防盗链头）。
  Future<Uint8List?> fetchScrapeCoverPreview(String coverUrl) async {
    final trimmed = coverUrl.trim();
    if (trimmed.isEmpty) return null;
    final response = await apiClient.dio.get<List<int>>(
      '/reader/scrape/cover-preview',
      queryParameters: {'url': trimmed},
      options: Options(
        responseType: ResponseType.bytes,
        validateStatus: (status) => status == 200 || status == 404,
      ),
    );
    if (response.statusCode != 200) {
      return null;
    }
    final bytes = _asUint8List(response.data);
    return bytes.isEmpty ? null : bytes;
  }

  /// 按勾选字段将选定刮削候选应用到图书条目。
  Future<ReaderItem> applyScrapeCandidate({
    required String itemId,
    required ReaderScrapeCandidate candidate,
    bool applyTitle = false,
    bool applyAuthor = false,
    bool applyDescription = true,
    bool applyPublisher = true,
    bool applyLanguage = true,
    bool applyReleaseDate = true,
    bool applyRating = true,
    bool applyGenres = true,
    bool applyIsbn = true,
    bool applySeries = true,
    bool applyCover = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/scrape/apply',
      data: {
        'provider': candidate.provider,
        'externalId': candidate.externalId,
        'title': candidate.title,
        if (candidate.authorName != null) 'authorName': candidate.authorName,
        if (candidate.description != null) 'description': candidate.description,
        if (candidate.publisher != null) 'publisher': candidate.publisher,
        if (candidate.language != null) 'language': candidate.language,
        if (candidate.releaseDate != null) 'releaseDate': candidate.releaseDate,
        if (candidate.rating != null) 'rating': candidate.rating,
        if (candidate.genres.isNotEmpty) 'genres': candidate.genres,
        if (candidate.isbn != null) 'isbn': candidate.isbn,
        if (candidate.seriesName != null) 'seriesName': candidate.seriesName,
        if (candidate.volumeNumber != null)
          'volumeNumber': candidate.volumeNumber,
        if (candidate.coverUrl != null) 'coverUrl': candidate.coverUrl,
        'applyTitle': applyTitle,
        'applyAuthor': applyAuthor,
        'applyDescription': applyDescription,
        'applyPublisher': applyPublisher,
        'applyLanguage': applyLanguage,
        'applyReleaseDate': applyReleaseDate,
        'applyRating': applyRating,
        'applyGenres': applyGenres,
        'applyIsbn': applyIsbn,
        'applySeries': applySeries,
        'applyCover': applyCover,
      },
    );
    return ReaderItem.fromJson(parseData(response.data));
  }

  /// 提交批量在线刮削异步任务。
  Future<ReaderScrapeBatchResult> submitBatchScrape({
    bool force = false,
    bool includeShared = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/scrape/batch',
      data: {'force': force, 'includeShared': includeShared},
    );
    return ReaderScrapeBatchResult.fromJson(parseData(response.data));
  }

  /// 导入文件到阅读器
  Future<ReaderItem> importFile({
    required String fileNodeId,
    bool force = false,
    String? contentKindOverride,
  }) async {
    final data = <String, dynamic>{'fileNodeId': fileNodeId, 'force': force};
    if (contentKindOverride != null && contentKindOverride.isNotEmpty) {
      data['contentKindOverride'] = contentKindOverride;
    }
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/import',
      data: data,
    );
    return ReaderItem.fromJson(parseData(response.data));
  }

  /// 获取导入候选文件列表（个人空间 + 共享空间），超出服务端上限时截断。
  Future<ReaderImportCandidates> importCandidates() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/import/candidates',
    );
    return ReaderImportCandidates.fromJson(parseData(response.data));
  }

  /// 从文件节点设置封面
  Future<void> setCoverFromFile({
    required String itemId,
    required String fileNodeId,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/cover/file',
      data: {'fileNodeId': fileNodeId},
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '设置封面失败');
  }

  /// 上传封面图片
  Future<void> uploadCover({
    required String itemId,
    required List<int> imageBytes,
    required String fileName,
  }) async {
    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(imageBytes, filename: fileName),
    });
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/items/$itemId/cover',
      data: formData,
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '上传封面失败');
  }

  /// 查询当前用户的 OPDS 状态与独立应用令牌列表。
  Future<ReaderOpdsOverview> getOpdsOverview() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/opds-tokens',
    );
    return ReaderOpdsOverview.fromJson(parseData(response.data));
  }

  /// 生成新的 OPDS 应用令牌（明文仅返回一次）。
  Future<ReaderCreatedOpdsToken> createOpdsToken({
    required String label,
    int? expiresInDays,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/opds-tokens',
      data: {
        'label': label.trim(),
        if (expiresInDays != null) 'expiresInDays': expiresInDays,
      },
    );
    return ReaderCreatedOpdsToken.fromJson(parseData(response.data));
  }

  /// 吊销指定的 OPDS 应用令牌。
  Future<void> revokeOpdsToken(String tokenId) async {
    final response = await apiClient.dio.delete<Map<String, dynamic>>(
      '/reader/opds-tokens/$tokenId',
    );
    ensureEnvelopeSuccess(response.data, fallbackMessage: '吊销 OPDS 令牌失败');
  }

  /// 扫描跨格式/语义疑似重复书组。
  Future<List<ReaderDuplicateGroup>> scanDuplicates() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/admin/duplicates',
    );
    return _parseList(
      response.data,
      ReaderDuplicateGroup.fromJson,
      '重复书扫描响应格式不正确',
    );
  }

  /// 合并重复书并可选迁移批注/书签/书单。
  Future<ReaderDuplicateMergeResult> mergeDuplicates({
    required String keepItemId,
    required List<String> removeItemIds,
    bool migrateAnnotationsAndBookmarks = true,
    bool deleteSourceFiles = false,
  }) async {
    final response = await apiClient.dio.post<Map<String, dynamic>>(
      '/reader/admin/duplicates/merge',
      data: {
        'keepItemId': keepItemId,
        'removeItemIds': removeItemIds,
        'migrateAnnotationsAndBookmarks': migrateAnnotationsAndBookmarks,
        'deleteSourceFiles': deleteSourceFiles,
      },
    );
    return ReaderDuplicateMergeResult.fromJson(parseData(response.data));
  }

  // ─── Neural TTS Proxy ────────────────────────────────────────

  /// 查询服务端神经语音（OpenAI 兼容 TTS）启用状态与默认音色（不含敏感凭据）。
  Future<ReaderTtsConfigStatus> ttsConfig() async {
    final response = await apiClient.dio.get<Map<String, dynamic>>(
      '/reader/tts/config',
    );
    return ReaderTtsConfigStatus.fromJson(parseData(response.data));
  }

  /// 通过服务端安全代理合成单句神经语音音频（MP3）。
  Future<ReaderTtsAudioClip> synthesizeTts({
    required String text,
    double speed = 1.0,
    String? provider,
    String? voice,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await apiClient.dio.post<List<int>>(
        '/reader/tts/synthesize',
        data: <String, Object?>{
          'text': text,
          'speed': speed.clamp(0.5, 2.0),
          if (provider != null && provider.trim().isNotEmpty)
            'provider': provider.trim(),
          if (voice != null && voice.trim().isNotEmpty) 'voice': voice.trim(),
        },
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 10),
          // 覆盖 ApiClient 全局 <500 放行策略，防止 4xx JSON 错误体被当作合法音频缓存播放。
          validateStatus:
              (status) => status != null && status >= 200 && status < 300,
        ),
      );
      final bytes = _asUint8List(response.data);
      final contentType =
          response.headers.value('content-type')?.split(';').first.trim() ??
          'audio/mpeg';
      _ensureAudioResponse(contentType, bytes);
      return ReaderTtsAudioClip(bytes: bytes, contentType: contentType);
    } on DioException catch (error) {
      _rethrowDecodedBytesError(error);
    }
  }

  /// 管理员配置中心试听测试神经语音连通性与音色（支持本地侧车 / Azure / OpenAI 兼容草稿即时验证）。
  Future<ReaderTtsAudioClip> testTts({
    String? provider,
    String? text,
    String? baseUrl,
    String? azureRegion,
    String? apiKey,
    String? model,
    String? voice,
    double? speed,
  }) async {
    try {
      final response = await apiClient.dio.post<List<int>>(
        '/reader/tts/test',
        data: <String, Object?>{
          if (provider != null && provider.trim().isNotEmpty)
            'provider': provider.trim(),
          if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
          if (baseUrl != null && baseUrl.trim().isNotEmpty)
            'baseUrl': baseUrl.trim(),
          if (azureRegion != null && azureRegion.trim().isNotEmpty)
            'azureRegion': azureRegion.trim(),
          if (apiKey != null && apiKey.trim().isNotEmpty)
            'apiKey': apiKey.trim(),
          if (model != null && model.trim().isNotEmpty) 'model': model.trim(),
          if (voice != null && voice.trim().isNotEmpty) 'voice': voice.trim(),
          if (speed != null) 'speed': speed.clamp(0.5, 2.0),
        },
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 10),
          // 覆盖 ApiClient 全局 <500 放行策略，防止 4xx JSON 错误体被当作合法音频缓存播放。
          validateStatus:
              (status) => status != null && status >= 200 && status < 300,
        ),
      );
      final bytes = _asUint8List(response.data);
      final contentType =
          response.headers.value('content-type')?.split(';').first.trim() ??
          'audio/mpeg';
      _ensureAudioResponse(contentType, bytes);
      return ReaderTtsAudioClip(bytes: bytes, contentType: contentType);
    } on DioException catch (error) {
      _rethrowDecodedBytesError(error);
    }
  }

  void _ensureAudioResponse(String contentType, Uint8List bytes) {
    final normalized = contentType.toLowerCase();
    if (normalized.startsWith('audio/') ||
        normalized == 'application/octet-stream') {
      return;
    }
    if (bytes.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final message = map['message']?.toString().trim();
          final errorCode = map['errorCode']?.toString().trim();
          if (message != null && message.isNotEmpty) {
            throw AppException(
              code:
                  (errorCode != null && errorCode.isNotEmpty)
                      ? errorCode
                      : 'TTS_REQUEST_FAILED',
              message: message,
            );
          }
        }
      } on AppException {
        rethrow;
      } on Object {
        // 非 JSON 响应体继续抛出通用 TTS 格式异常。
      }
    }
    throw AppException(
      code: 'TTS_INVALID_CONTENT_TYPE',
      message: 'TTS response is not audio ($contentType)',
    );
  }

  /// `ResponseType.bytes` 下 4xx/5xx 的后端 JSON 错误体以字节数组形式留在 `error.response.data`，
  /// 主动解包成标准 [AppException]，确保界面展示后端精准诊断文案而非笼统网络错误。
  Never _rethrowDecodedBytesError(DioException error) {
    final raw = error.response?.data;
    if (raw is List<int> && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(raw, allowMalformed: true));
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final message = map['message']?.toString().trim();
          final errorCode = map['errorCode']?.toString().trim();
          if (message != null && message.isNotEmpty) {
            throw AppException(
              code:
                  (errorCode != null && errorCode.isNotEmpty)
                      ? errorCode
                      : 'TTS_REQUEST_FAILED',
              message: message,
            );
          }
        }
      } on AppException {
        rethrow;
      } on Object {
        // 非 JSON 响应体继续交由原始 DioException 向上传播。
      }
    }
    throw error;
  }

  /// 读取管理端多源 TTS 运行时配置（无管理员权限时安全返回 `canManage = false`）。
  Future<ReaderTtsAdminConfig> getTtsAdminConfig() async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/admin/configs/detail',
      );
      final data = parseData(response.data);
      final rawItems = data['items'];
      if (rawItems is! List) {
        return const ReaderTtsAdminConfig(canManage: true);
      }
      final entries = <String, Map<String, dynamic>>{};
      for (final raw in rawItems.whereType<Map>()) {
        final map = Map<String, dynamic>.from(raw);
        final key = map['key']?.toString();
        if (key != null && key.startsWith('reader.tts.')) {
          entries[key] = map;
        }
      }
      String val(String key, String fallback) {
        final v = entries[key]?['value']?.toString().trim();
        return (v == null || v.isEmpty) ? fallback : v;
      }

      bool isSensitiveReady(String key) {
        final entry = entries[key];
        return entry?['sensitiveConfigured'] == true ||
            ((entry?['value']?.toString().trim() ?? '').isNotEmpty);
      }

      bool boolVal(String key, bool fallback) {
        final v = entries[key]?['value']?.toString().trim().toLowerCase();
        if (v == null || v.isEmpty) return fallback;
        return v == 'true';
      }

      final rawProvider =
          entries['reader.tts.provider']?['value']
              ?.toString()
              .trim()
              .toLowerCase() ??
          '';
      final openAiBaseUrl =
          entries['reader.tts.openai.base-url']?['value']?.toString().trim() ??
          '';
      final openAiEnabled = boolVal('reader.tts.openai.enabled', false);
      var defaultProvider = rawProvider.isEmpty ? 'system' : rawProvider;
      if (rawProvider.isEmpty && openAiEnabled && openAiBaseUrl.isNotEmpty) {
        defaultProvider = 'openai';
      }
      final sidecarEnabled = boolVal(
        'reader.tts.sidecar.enabled',
        defaultProvider == 'sidecar',
      );
      final azureEnabled = boolVal(
        'reader.tts.azure.enabled',
        defaultProvider == 'azure',
      );

      return ReaderTtsAdminConfig(
        canManage: true,
        defaultProvider: defaultProvider,
        sidecarEnabled: sidecarEnabled,
        sidecarVoice: val('reader.tts.sidecar.voice', 'matcha_zh_en'),
        azureEnabled: azureEnabled,
        azureRegion: val('reader.tts.azure.region', 'eastasia'),
        azureApiKeyConfigured: isSensitiveReady('reader.tts.azure.api-key'),
        azureVoice: val('reader.tts.azure.voice', 'zh-CN-XiaoxiaoNeural'),
        openAiEnabled: openAiEnabled,
        openAiBaseUrl: openAiBaseUrl,
        openAiApiKeyConfigured: isSensitiveReady('reader.tts.openai.api-key'),
        openAiModel: val('reader.tts.openai.model', 'tts-1'),
        openAiVoice: val('reader.tts.openai.voice', 'zh-CN-XiaoxiaoNeural'),
      );
    } on AppException catch (error) {
      final code = error.code.toUpperCase();
      if (code.contains('FORBIDDEN') ||
          code.contains('UNAUTHORIZED') ||
          code == '401' ||
          code == '403') {
        return const ReaderTtsAdminConfig(canManage: false);
      }
      rethrow;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        return const ReaderTtsAdminConfig(canManage: false);
      }
      rethrow;
    }
  }

  /// 保存多渠道 TTS 运行时配置（各渠道独立开关、互不互斥；仅暂停正在轮换密钥的对应渠道）。
  Future<void> saveTtsAdminConfig({
    required String defaultProvider,
    required bool sidecarEnabled,
    required String sidecarVoice,
    required bool azureEnabled,
    required String azureRegion,
    required String azureVoice,
    String? azureApiKey,
    bool clearAzureApiKey = false,
    required bool openAiEnabled,
    required String openAiBaseUrl,
    required String openAiModel,
    required String openAiVoice,
    String? openAiApiKey,
    bool clearOpenAiApiKey = false,
  }) async {
    Future<void> putKey(String key, String value) async {
      final response = await apiClient.dio.put<Map<String, dynamic>>(
        '/admin/configs/detail/${Uri.encodeComponent(key)}',
        data: <String, Object?>{
          'value': value,
          'reason': 'reader neural tts settings',
        },
      );
      parseData(response.data);
    }

    final normalizedDefault = switch (defaultProvider.trim().toLowerCase()) {
      'sidecar' => 'sidecar',
      'azure' => 'azure',
      'openai' => 'openai',
      _ => 'system',
    };
    final trimmedAzureKey = azureApiKey?.trim() ?? '';
    final trimmedOpenAiKey = openAiApiKey?.trim() ?? '';
    final rotatingAzure = clearAzureApiKey || trimmedAzureKey.isNotEmpty;
    final rotatingOpenAi = clearOpenAiApiKey || trimmedOpenAiKey.isNotEmpty;

    // 密钥轮换前仅临时暂停目标渠道，不影响其他并行开放的渠道。
    if (rotatingAzure) {
      await putKey('reader.tts.azure.enabled', 'false');
    }
    if (rotatingOpenAi) {
      await putKey('reader.tts.openai.enabled', 'false');
    }

    // 1. 本地 AI 侧车渠道
    await putKey('reader.tts.sidecar.voice', sidecarVoice.trim());
    await putKey(
      'reader.tts.sidecar.enabled',
      sidecarEnabled ? 'true' : 'false',
    );

    // 2. 微软 Azure Speech 渠道
    if (clearAzureApiKey) {
      await putKey('reader.tts.azure.api-key', '');
    } else if (trimmedAzureKey.isNotEmpty) {
      await putKey('reader.tts.azure.api-key', trimmedAzureKey);
    }
    await putKey('reader.tts.azure.region', azureRegion.trim().toLowerCase());
    await putKey('reader.tts.azure.voice', azureVoice.trim());
    await putKey('reader.tts.azure.enabled', azureEnabled ? 'true' : 'false');

    // 3. OpenAI 兼容渠道
    if (clearOpenAiApiKey) {
      await putKey('reader.tts.openai.api-key', '');
    } else if (trimmedOpenAiKey.isNotEmpty) {
      await putKey('reader.tts.openai.api-key', trimmedOpenAiKey);
    }
    await putKey('reader.tts.openai.base-url', openAiBaseUrl.trim());
    await putKey('reader.tts.openai.model', openAiModel.trim());
    await putKey('reader.tts.openai.voice', openAiVoice.trim());
    await putKey('reader.tts.openai.enabled', openAiEnabled ? 'true' : 'false');

    // 4. 新用户默认推荐渠道
    await putKey('reader.tts.provider', normalizedDefault);
  }

  Uint8List _asUint8List(List<int>? bytes) {
    if (bytes == null || bytes.isEmpty) {
      return Uint8List(0);
    }
    return bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  }
}

/// 阅读器响应信封解析。
///
/// 从 [ReaderApi] 拆出：所有接口的返回值都要过同一道信封校验，校验规则与具体
/// 资源无关。放在同一个库里用 mixin 注入，调用点（`parseData`/`parseList`）
/// 保持原样，既不改外部签名，也不让主类继续膨胀。
mixin _ReaderEnvelopeParsing {
  /// 从响应信封中提取 data 对象
  Map<String, dynamic> parseData(Map<String, dynamic>? body) {
    final envelope = parseEnvelope(body);
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw const AppException(code: 'INVALID_RESPONSE', message: '阅读器响应格式不正确');
    }
    return data;
  }

  /// 从响应信封中提取 data 数组
  List<Map<String, dynamic>> parseList(Map<String, dynamic>? body) {
    final envelope = parseEnvelope(body);
    final data = envelope['data'];
    if (data is! List) {
      throw const AppException(
        code: 'INVALID_RESPONSE',
        message: '阅读器列表响应格式不正确',
      );
    }
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// 解析响应信封，校验 code 字段
  ///
  /// `errorName` 是后端 `ErrorCode` 枚举名（稳定符号），放进 details 供调用方分辨
  /// "资源已不存在"这类可以幂等吞掉的业务错误；`code` 保持数字串不变，避免改动既有
  /// 按 code 分支的调用点。
  Map<String, dynamic> parseEnvelope(Map<String, dynamic>? body) {
    if (body == null) {
      throw const AppException(code: 'EMPTY_RESPONSE', message: '服务端没有返回阅读器结果');
    }
    final code = body['code'];
    if (code != 200) {
      final errorName = body['errorName']?.toString();
      throw AppException(
        code: errorName ?? code?.toString() ?? 'READER_ERROR',
        message: body['message']?.toString() ?? '阅读器操作失败',
        details: {
          if (errorName != null) 'errorName': errorName,
          if (code != null) 'code': code.toString(),
        },
      );
    }
    return body;
  }

  /// 将信封 data 数组映射为强类型列表
  List<T> _parseList<T>(
    Map<String, dynamic>? body,
    T Function(Map<String, dynamic>) mapper,
    String errorMessage,
  ) {
    final data = parseEnvelope(body)['data'];
    if (data is! List) {
      throw AppException(code: 'INVALID_RESPONSE', message: errorMessage);
    }
    return data
        .whereType<Map>()
        .map((item) => mapper(Map<String, dynamic>.from(item)))
        .toList();
  }
}
