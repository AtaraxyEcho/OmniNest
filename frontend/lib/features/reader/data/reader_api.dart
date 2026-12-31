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
        'page': page,
        'size': size,
      },
    );
    return ReaderItemPage.fromJson(parseData(response.data));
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
