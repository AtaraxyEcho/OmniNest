import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/features/reader/application/reader_cache_providers.dart';
import 'package:omninest/features/reader/application/reader_chapter_load_coordinator.dart';
import 'package:omninest/features/reader/application/reader_controller.dart';
import 'package:omninest/features/reader/application/reader_parsed_book_cache.dart';
import 'package:omninest/features/reader/data/cached_book_handle.dart';
import 'package:omninest/features/reader/data/epub_parser_service.dart';
import 'package:omninest/features/reader/data/local_book_cache.dart';
import 'package:omninest/features/reader/data/reader_api.dart';
import 'package:omninest/features/reader/data/reader_content_preprocessor.dart';
import 'package:omninest/features/reader/data/reader_image_cache.dart';
import 'package:omninest/features/reader/data/reader_local_storage.dart';
import 'package:omninest/features/reader/data/txt_parser_service.dart';
import 'package:omninest/features/reader/domain/chapter_title_normalizer.dart';
import 'package:omninest/features/reader/domain/reader_models.dart';
import 'package:omninest/features/reader/domain/reader_status_constants.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';

/// 阅读页面持有的源文件句柄。
///
/// Web 使用受限内存字节，原生平台按需解密到会话临时文件。
final cachedBookHandleProvider = FutureProvider.autoDispose
    .family<CachedBookHandle, String>((ref, itemId) async {
      final api = ref.watch(readerApiProvider);
      final cache = ref.watch(localBookCacheProvider);
      final handle = await cache.ensureCachedHandle(
        itemId,
        webDownloader: () => api.downloadFileBytes(itemId),
        nativeDownloader: (path) => api.downloadFileToPath(itemId, path),
      );
      ref.onDispose(() {
        unawaited(handle.close());
      });
      return handle;
    });

/// PDF 阅读页持有的源文件句柄。
///
/// 与通用句柄的差别只在 Web 侧的体积档位：PDF 上限 128MiB 且失败要报专用错误码。
/// 由本页保持订阅，autoDispose 才会在页面仍映射会话文件时把它删掉。
final pdfBookHandleProvider = FutureProvider.autoDispose
    .family<CachedBookHandle, String>((ref, itemId) async {
      final api = ref.watch(readerApiProvider);
      final cache = ref.watch(localBookCacheProvider);
      final handle = await cache.ensureCachedHandle(
        itemId,
        webDownloader: () => api.downloadFileBytes(itemId, itemType: 'PDF'),
        nativeDownloader: (path) => api.downloadFileToPath(itemId, path),
        maxInMemoryBytes: FileSizeThresholds.webPdfMaxBytes,
        downloadTimeout: const Duration(minutes: 3),
      );
      ref.onDispose(() {
        unawaited(handle.close());
      });
      return handle;
    });

/// 阅读条目解析进度：按内容类型轮询文本或漫画清单中的后台任务。
///
/// 使用 Stream 以固定间隔多次发出进度，书架卡片不依赖全局导入监控器
/// 的 invalidate 也能前进；终态、失败或达到最大轮询次数后结束，
/// 卡片不可见时由 autoDispose 取消订阅停止轮询。
final textParseProgressProvider = StreamProvider.autoDispose.family<
  ({int progress, bool finished, String? errorMessage}),
  String
>((ref, itemId) async* {
  final api = ref.watch(readerApiProvider);
  final detail = await ref.watch(readerItemDetailProvider(itemId).future);
  final isComic = detail.item.isComic;
  const pollInterval = Duration(seconds: 3);
  const maximumPolls = 100;
  for (var attempt = 0; attempt < maximumPolls; attempt++) {
    if (!ref.mounted) {
      return;
    }
    ({int progress, bool finished, String? errorMessage}) result;
    try {
      result = await _queryParseProgress(api, itemId, isComic);
    } on Object catch (error) {
      if (kDebugMode) {
        readerDebugLog('Reader parse progress poll failed for $itemId: $error');
      }
      result = (progress: 0, finished: false, errorMessage: null);
    }
    yield result;
    if (result.finished) {
      return;
    }
    await Future<void>.delayed(pollInterval);
  }
});

Future<({int progress, bool finished, String? errorMessage})>
_queryParseProgress(ReaderApi api, String itemId, bool isComic) async {
  if (isComic) {
    final manifest = await api.getComicManifest(itemId);
    final failedSource =
        manifest.sources
            .where((source) => source.status == ReaderSourceStatus.failed)
            .firstOrNull;
    final finished =
        manifest.importStatus != ReaderImportStatus.pending &&
        manifest.importStatus != ReaderImportStatus.parsing;
    return (
      progress: manifest.parseTask?.progress ?? 0,
      finished: finished,
      errorMessage:
          manifest.parseTask?.errorMessage ?? failedSource?.errorMessage,
    );
  }
  final manifest = await api.getTextManifest(itemId);
  final parseTask = manifest.parseTask;
  // 排队中的条目同样未完成：只看 parsing 会让轮询在第一帧就退出。
  final finished =
      manifest.importStatus != ReaderImportStatus.pending &&
      manifest.importStatus != ReaderImportStatus.parsing;
  return (
    progress: parseTask?.progress ?? 0,
    finished: finished,
    errorMessage: manifest.errorMessage,
  );
}

/// 书架解析任务监控器。请求严格串行，页面退出后停止客户端监控但不取消后端任务。
final readerImportMonitorProvider = Provider.autoDispose<void>((ref) {
  final monitor = _ReaderImportMonitor(ref);
  ref.listen<AsyncValue<ReaderCenterState>>(
    readerCenterControllerProvider,
    (_, next) => monitor.sync(next.asData?.value),
    fireImmediately: true,
  );
  ref.onDispose(monitor.dispose);
});

class _ReaderImportMonitor {
  _ReaderImportMonitor(this._ref);

  static const _maximumDuration = Duration(minutes: 30);
  static const _maximumConsecutiveFailures = 8;
  final Ref _ref;
  Set<String> _importingIds = const {};
  int _generation = 0;
  bool _running = false;

  void sync(ReaderCenterState? state) {
    final nextIds =
        state?.items
            .where((item) => item.isParsing)
            .map((item) => item.id)
            .toSet();
    _importingIds = nextIds ?? const {};
    if (_importingIds.isEmpty) {
      _generation++;
      _running = false;
      return;
    }
    if (_running) {
      return;
    }
    _running = true;
    final generation = ++_generation;
    unawaited(_run(generation));
  }

  Future<void> _run(int generation) async {
    var consecutiveFailures = 0;
    final startedAt = DateTime.now();
    try {
      while (_ref.mounted && generation == _generation) {
        if (DateTime.now().difference(startedAt) >= _maximumDuration) {
          readerDebugLog('Reader import monitor reached its total timeout');
          return;
        }
        final seconds = switch (consecutiveFailures) {
          0 => 3,
          1 => 3,
          2 => 6,
          _ => 12,
        };
        await Future<void>.delayed(Duration(seconds: seconds));
        if (!_ref.mounted || generation != _generation) {
          return;
        }
        try {
          await _ref
              .read(readerCenterControllerProvider.notifier)
              .refreshForRealtime();
          if (!_ref.mounted || generation != _generation) {
            return;
          }
          consecutiveFailures = 0;
          for (final itemId in _importingIds) {
            _ref.invalidate(textParseProgressProvider(itemId));
          }
        } on Object catch (error) {
          consecutiveFailures++;
          readerDebugLog(
            'Reader import status refresh failed '
            '($consecutiveFailures/$_maximumConsecutiveFailures): $error',
          );
          if (_isTaskNotFound(error) ||
              consecutiveFailures >= _maximumConsecutiveFailures) {
            return;
          }
        }
      }
    } finally {
      if (generation == _generation) {
        _running = false;
      }
    }
  }

  bool _isTaskNotFound(Object error) {
    if (error is! AppException) {
      return false;
    }
    final code = error.code.toUpperCase();
    return code == 'NOT_FOUND' || code == 'TASK_NOT_FOUND' || code == '404';
  }

  void dispose() {
    _generation++;
    _running = false;
  }
}

/// EPUB 解析服务实例，随阅读页面释放解压后的归档。
final epubParserServiceProvider = Provider.autoDispose
    .family<EpubParserService, String>((ref, itemId) {
      final service = EpubParserService();
      ref.onDispose(service.releaseArchive);
      return service;
    });

/// TXT 解析服务实例。
///
/// 只在服务端派生正文不可用时用到，其整本解码缓存会长期占住一本书的文本，
/// 因此改为 autoDispose：随阅读页所在的 autoDispose 作用域释放（D-39）。
final txtParserServiceProvider = Provider.autoDispose<TxtParserService>((ref) {
  return TxtParserService();
});

/// 解析后的书籍元数据 provider
///
/// 缓存策略（三层）：
/// 1. 内存 LRU（最快，会话级）
/// 2. SQLite 持久化（跨会话，秒开已读过的书）
/// 3. 文件缓存 + 网络下载（仅首次）
final parsedBookProvider = FutureProvider.autoDispose.family<
  ParsedBook,
  String
>((ref, itemId) async {
  final keepAliveLink = ref.keepAlive();
  try {
    final memoryCache = ref.watch(readerParsedBookCacheProvider);
    final detail = await ref.watch(readerItemDetailProvider(itemId).future);
    final itemType = detail.item.itemType;

    if (detail.item.contentKind == 'COMIC' ||
        itemType == 'CBZ' ||
        itemType == 'CB7' ||
        itemType == 'ZIP') {
      final book = const ParsedBook(chapters: []);
      memoryCache.write(itemId, book);
      if (kDebugMode) {
        readerDebugLog(
          'parsedBookProvider: comic item uses backend manifest for $itemId',
        );
      }
      return book;
    }

    // ── Layer 1: 内存 LRU 命中 ──
    final memoryBook = memoryCache.read(itemId);
    if (memoryBook != null && memoryBook.chapters.isNotEmpty) {
      if (kDebugMode) {
        readerDebugLog('parsedBookProvider: memory cache hit for $itemId');
      }
      return memoryBook;
    }
    if (memoryBook != null) {
      memoryCache.remove(itemId);
    }

    // ── Layer 2: SQLite 持久化缓存命中 ──
    final localStorage = ref.read(readerLocalStorageProvider);
    var cachedMeta = await localStorage.loadBookMeta(itemId);
    // 章节偏移与目录只在服务端重解析时变化，manifestVersion 是这件事的唯一信号；
    // 版本不符则元数据与章节切片缓存一并失效，避免继续命中错位内容。
    // 用 updatedAt 会让改标题/封面等元数据操作误清整本书的章节缓存。
    final cacheVersion = 'v${detail.item.manifestVersion}';
    if (cachedMeta != null &&
        (cachedMeta['cacheVersion']?.toString() ?? '') != cacheVersion) {
      if (kDebugMode) {
        readerDebugLog(
          'parsedBookProvider: cache version mismatch for $itemId, purging',
        );
      }
      await localStorage.deleteBookMeta(itemId);
      await localStorage.deleteChaptersForItem(itemId);
      // 进程内 LRU 与 SQLite 同源，不清会让本会话继续读到旧版本的章节正文
      _chapterContentMemoryCache.removeWhere(
        (key, _) => key.startsWith('$itemId|'),
      );
      _stylesheetPoolMemo.remove(itemId);
      cachedMeta = null;
    }
    if (cachedMeta != null &&
        (itemType == 'EPUB' ||
            itemType == 'TXT' ||
            itemType == 'MD' ||
            itemType == 'MOBI' ||
            itemType == 'AZW3')) {
      if (kDebugMode) {
        readerDebugLog('parsedBookProvider: SQLite cache hit for $itemId');
      }
      final book = _deserializeBookMeta(cachedMeta);
      if (book != null && canReuseParsedBookMetadata(itemType, book)) {
        memoryCache.write(itemId, book);
        return book;
      }
      await localStorage.deleteBookMeta(itemId);
    } else if (cachedMeta != null) {
      await localStorage.deleteBookMeta(itemId);
    }

    // ── Layer 3: 服务端持久化清单 ──
    if (kDebugMode) {
      readerDebugLog(
        'parsedBookProvider: cache miss, loading from network for $itemId',
      );
    }

    final api = ref.read(readerApiProvider);
    if (kDebugMode) {
      readerDebugLog(
        'parsedBookProvider: itemType=$itemType, title=${detail.item.title}',
      );
    }

    final book = await _awaitServerTextManifest(api, itemId);

    // 写入 SQLite 持久化缓存
    await _saveBookMetaToSqlite(
      localStorage,
      itemId,
      book,
      itemType: itemType,
      cacheVersion: cacheVersion,
    );

    // 写入内存 LRU
    memoryCache.write(itemId, book);
    return book;
  } catch (_) {
    // 仅在解析失败时释放保活以便下次重试；解析成功则随 readerItemDetailProvider 会话周期缓存，
    // 避免退出书本详情再次进入时闪烁章节骨架。
    keepAliveLink.close();
    rethrow;
  }
});

/// 导入完成后立即在后台准备文本书籍，解析过程不会因离开导入页面而中断。
void startBackgroundBookPreparation(WidgetRef ref, ReaderItem item) {
  if (item.isComic) {
    return;
  }
  unawaited(
    ref.read(parsedBookProvider(item.id).future).onError((error, stackTrace) {
      if (kDebugMode) {
        readerDebugLog('后台书籍解析失败: itemId=${item.id}, error=$error');
      }
      return const ParsedBook(chapters: []);
    }),
  );
}

/// 判断持久化的书籍元数据是否足以重新按需加载章节正文。
bool canReuseParsedBookMetadata(String itemType, ParsedBook book) {
  if (book.chapters.isEmpty) return false;
  if (itemType == 'EPUB') {
    return book.chapters.every(
      (chapter) => chapter.contentPath?.trim().isNotEmpty == true,
    );
  }
  if (itemType == 'TXT') {
    return book.chapters.every(
      (chapter) =>
          chapter.sourceStartOffset != null && chapter.sourceEndOffset != null,
    );
  }
  if (itemType == 'MD' || itemType == 'MOBI' || itemType == 'AZW3') {
    return book.chapters.every(
      (chapter) => chapter.chapterKey?.trim().isNotEmpty == true,
    );
  }
  return false;
}

Future<ParsedBook> _awaitServerTextManifest(
  ReaderApi api,
  String itemId,
) async {
  const maxAttempts = 40;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    final manifest = await api.getTextManifest(itemId);
    if (manifest.importStatus == ReaderImportStatus.ready &&
        manifest.book.chapters.isNotEmpty) {
      return manifest.book;
    }
    if (manifest.importStatus == ReaderImportStatus.failed) {
      throw AppException(
        code: manifest.errorCode ?? 'READER_PARSE_FAILED',
        message: manifest.errorMessage ?? '书籍解析失败',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw const AppException(
    code: 'READER_PARSE_PENDING',
    message: '书籍仍在后台解析，请稍后重试',
  );
}

/// 将路由、目录或历史进度中的章节标识解析为书籍章节索引。
///
/// 先按清单身份键匹配，再按 EPUB 归档路径匹配（带 `#` 锚的旧式标识取路径段）。
/// 不按标题匹配：标题是会被解析规则改写的显示文本，同名的卷/章也不止一处。
/// 未知章节标识返回 null（显式失败），由调用方决定忽略请求或提示错误；
/// 禁止静默回退到第一章伪造目标位置。
int? resolveParsedChapterIndex(ParsedBook book, String chapterId) {
  if (book.chapters.isEmpty) return null;

  final keyIndex = book.chapters.indexWhere(
    (chapter) => parsedChapterId(chapter) == chapterId,
  );
  if (keyIndex >= 0) return keyIndex;

  final contentPath = chapterId.split('#').first;
  final pathIndex = book.chapters.indexWhere(
    (chapter) => chapter.contentPath == contentPath,
  );
  return pathIndex >= 0 ? pathIndex : null;
}

/// 返回客户端阅读器使用的规范章节标识。
///
/// 规范化到清单身份键：路由或本地进度里的旧式片段（带 `#` 锚、EPUB 归档路径）
/// 先解析回所属章节，再统一换成该章的键，避免同一章的两种写法各自落库。
String canonicalReaderChapterId(ParsedBook book, String chapterId) {
  final index = resolveParsedChapterIndex(book, chapterId);
  return index == null ? chapterId : parsedChapterId(book.chapters[index]);
}

/// 将 TXT 等内联章节正文转换为阅读器内容。
ReaderChapterContent? inlineReaderChapterContent(ParsedChapter chapter) {
  final content = chapter.xhtmlContent.trim();
  if (content.isEmpty) return null;
  return ReaderChapterContent(
    title: chapter.title,
    content: content,
    wordCount: chapter.charCount > 0 ? chapter.charCount : content.length,
  );
}

/// 返回章节正文的本地缓存键。
///
/// EPUB 使用归档路径，TXT 使用服务端持久化的字符偏移区间。
String? readerChapterCacheKey(ParsedChapter chapter) {
  final contentPath = chapter.contentPath?.trim();
  if (contentPath != null && contentPath.isNotEmpty) {
    return contentPath;
  }
  final start = chapter.sourceStartOffset;
  final end = chapter.sourceEndOffset;
  if (start != null && end != null && start >= 0 && end >= start) {
    // 正文起点参与键值：同一区间在剥掉标题行前后是不同的正文内容
    return 'txt/$start-$end@${chapter.bodyStartOffset}.xhtml';
  }
  final chapterKey = chapter.chapterKey?.trim();
  if (chapterKey != null && chapterKey.isNotEmpty) {
    return 'derived/$chapterKey.xhtml';
  }
  return null;
}

/// 进程内章节正文 LRU：避免每次 build/预取都打 SQLite。
/// key = itemId|cacheKey，value = 预处理后的 ReaderChapterContent。
final _chapterContentMemoryCache = <String, ReaderChapterContent>{};
const _chapterContentMemoryCacheLimit = 12;

/// 在途加载去重：同一章并发请求共用一次 Future，避免重复解压/预处理。
final _chapterContentInflight = <String, Future<ReaderChapterContent?>>{};

/// 换号/登出时清空进程内章节与样式表缓存；这些键不含用户 ID。
void clearReaderBookMemoryCaches() {
  _readerBookMemoryGeneration++;
  _chapterContentMemoryCache.clear();
  _chapterContentInflight.clear();
  _stylesheetPoolMemo.clear();
}

int _readerBookMemoryGeneration = 0;

void _rememberChapterContent(String key, ReaderChapterContent content) {
  _chapterContentMemoryCache.remove(key);
  _chapterContentMemoryCache[key] = content;
  while (_chapterContentMemoryCache.length > _chapterContentMemoryCacheLimit) {
    _chapterContentMemoryCache.remove(_chapterContentMemoryCache.keys.first);
  }
}

/// 获取指定章节内容（内存 LRU + 在途去重 + SQLite 缓存 + 预处理）
Future<ReaderChapterContent?> getChapterContent(
  WidgetRef ref,
  String itemId,
  ParsedBook book,
  String chapterId,
) async {
  if (book.chapters.isEmpty) return null;

  // 查找匹配的章节
  final matchedIndex = resolveParsedChapterIndex(book, chapterId);
  if (matchedIndex == null) return null;
  final matched = book.chapters[matchedIndex];

  final inlineContent = inlineReaderChapterContent(matched);
  if (inlineContent != null) return inlineContent;

  final cacheKey = readerChapterCacheKey(matched);
  if (cacheKey == null) return null;
  final memoryKey = '$itemId|$cacheKey';
  final memoryHit = _chapterContentMemoryCache[memoryKey];
  if (memoryHit != null) {
    return memoryHit;
  }
  final inflight = _chapterContentInflight[memoryKey];
  if (inflight != null) {
    return inflight;
  }
  final generation = _readerBookMemoryGeneration;
  final future = _loadChapterContentFromStorage(
    ref,
    itemId: itemId,
    matched: matched,
    chapterIndex: matchedIndex,
    cacheKey: cacheKey,
    memoryKey: memoryKey,
    generation: generation,
  );
  _chapterContentInflight[memoryKey] = future;
  try {
    final content = await future;
    return generation == _readerBookMemoryGeneration ? content : null;
  } finally {
    _chapterContentInflight.remove(memoryKey);
  }
}

Future<ReaderChapterContent?> _loadChapterContentFromStorage(
  WidgetRef ref, {
  required String itemId,
  required ParsedChapter matched,
  required int chapterIndex,
  required String cacheKey,
  required String memoryKey,
  required int generation,
}) async {
  // ── Layer 1: SQLite 章节缓存命中 ──
  final localStorage = ref.read(readerLocalStorageProvider);
  final cached = await localStorage.loadChapterContent(
    itemId: itemId,
    contentPath: cacheKey,
  );
  final cachedHtml = cached?.html;
  if (cached != null && cachedHtml != null && cachedHtml.isNotEmpty) {
    // 注意：cachedHtml 是预处理后的 HTML（含占位符/标签），
    // matched.charCount 是解析出的纯文本字数，两者单位不同。
    // 不能用 charCount 严格校验 HTML 长度，否则会把正常章节
    // （剥离脚本/样式/空白后变短）误判为损坏并反复清空。
    // 仅在内容为空或相对解析规模极端短时视为损坏。
    final expectedChars = matched.charCount;
    final isCorrupted =
        cachedHtml.trim().isEmpty ||
        (expectedChars > 2000 && cachedHtml.length < 200);
    if (isCorrupted) {
      if (kDebugMode) {
        readerDebugLog(
          'BookProvider: cache invalid — "${matched.title}" '
          'cached=${cachedHtml.length} chars, expected=$expectedChars. Purging chapter.',
        );
      }
      await localStorage.deleteChapter(itemId, cacheKey);
    } else {
      if (kDebugMode) {
        readerDebugLog(
          'BookProvider: SQLite chapter cache hit — '
          '"${matched.title}" (${cachedHtml.length} chars)',
        );
      }
      // 不再转为 data URI — 保持 __IMG_xxx__ 占位符，渲染时直接从 SQLite 加载
      final content = ReaderChapterContent(
        title: matched.title,
        content: cachedHtml,
        wordCount: expectedChars > 0 ? expectedChars : cachedHtml.length,
        stylesheetCss: await _chapterStylesheetCss(
          localStorage,
          itemId,
          cached.refs,
        ),
      );
      if (generation != _readerBookMemoryGeneration) {
        return null;
      }
      _rememberChapterContent(memoryKey, content);
      return content;
    }
  }

  // ── Layer 2: 从 EPUB 提取 + 预处理（图片存磁盘，HTML 用占位符） ──
  if (kDebugMode) {
    readerDebugLog(
      'BookProvider: loading chapter — '
      '"${matched.title}", contentPath=$cacheKey',
    );
  }

  // 归档-backed 章节（EPUB）必须在一次租约内完成"解析＋图片预处理"：预处理逐张
  // 图片 await 落盘，期间归档不能被邻章预取关掉文件流或换路径（D-29）。
  // 释放放在 finally：提前返回或预处理抛异常都会漏掉释放，Windows 上连带
  // 会话明文文件删不掉（D-30）。
  final contentPath = matched.contentPath?.trim() ?? '';
  final useArchive = contentPath.isNotEmpty;
  final epubService =
      useArchive ? ref.read(epubParserServiceProvider(itemId)) : null;
  final lease = epubService == null ? null : await epubService.acquireLease();
  try {
    if (!ref.context.mounted) return null;
    final chapter = await loadChapterContent(
      ref,
      itemId,
      matched,
      chapterIndex: chapterIndex,
    );
    if (chapter == null || !ref.context.mounted) return null;
    final xhtml = chapter.xhtml;

    final String storageHtml;
    final int droppedImageCount;
    if (!useArchive) {
      final preprocessed = await ReaderContentPreprocessor.preprocessForStorage(
        itemId: itemId,
        xhtml: xhtml,
      );
      storageHtml = preprocessed.html;
      droppedImageCount = preprocessed.droppedImageCount;
    } else {
      // 优先使用 EpubParserService 已解压的 Archive（避免重复解压）；
      // Web 没有共享归档时退回整包字节解析。
      final sharedArchive = epubService!.cachedArchive;
      if (!ref.context.mounted) return null;
      final source = await ref.read(cachedBookHandleProvider(itemId).future);
      if (!ref.context.mounted) return null;
      final preprocessed = await ReaderContentPreprocessor.preprocessForStorage(
        itemId: itemId,
        xhtml: xhtml,
        archive: sharedArchive,
        archiveBytes: sharedArchive == null ? source.memoryBytes : null,
        contentPath: contentPath,
        // 归档字节必须经解析服务读取，图片才会计入它的解压与保留量闸门。
        readEntryBytes:
            sharedArchive == null ? null : epubService.readArchiveEntryBytes,
      );
      storageHtml = preprocessed.html;
      droppedImageCount = preprocessed.droppedImageCount;
    }

    // 样式表池落库只有这一条通路：元数据是在"没有归档可开"的服务端清单路径上
    // 写下的（见 parsedBookProvider 的 Layer 3），拿得到 CSS 的只有持租约的本章。
    // 本章的次序引用随章节行落库，正文里不再有那份 `<style>` 载体。
    final pool = await _ensureStylesheetPool(
      localStorage,
      itemId,
      chapter.stylesheetPool,
    );
    final stylesheetCss = buildChapterStylesheetCss(
      pool,
      chapter.stylesheetRefs,
    );

    // SQLite 只存"体积小"的占位符 HTML。图片提取失败时正文可能仍带着
    // base64 内嵌图（单章可达数 MB），落库会长期占住缓存且不自愈；
    // 这种情况只保留本次会话的内存结果，下次打开重新提取。
    final expectedStoredChars = expectedStoredChapterChars(
      contentChars: matched.charCount,
    );
    final tooLargeToStore = storageHtml.length > expectedStoredChars;
    if (tooLargeToStore) {
      if (kDebugMode) {
        readerDebugLog(
          'BookProvider: 章节正文体积异常，跳过持久化 — '
          '"${matched.title}" chars=${matched.charCount} '
          'html=${storageHtml.length} limit=$expectedStoredChars',
        );
      }
    } else {
      if (kDebugMode) {
        readerDebugLog(
          'BookProvider: saving chapter cache — '
          '"${matched.title}" ${storageHtml.length} chars, '
          'contentPath=$cacheKey',
        );
      }
      await localStorage.saveChapterContent(
        itemId: itemId,
        contentPath: cacheKey,
        title: matched.title,
        chapterNumber: matched.number,
        charCount: matched.charCount,
        processedHtml: storageHtml,
        stylesheetRefs: chapter.stylesheetRefs,
      );
    }

    if (kDebugMode) {
      readerDebugLog(
        'BookProvider: ready — storage=${storageHtml.length} chars',
      );
    }

    final ready = ReaderChapterContent(
      title: matched.title,
      content: storageHtml,
      wordCount: matched.charCount > 0 ? matched.charCount : storageHtml.length,
      droppedImageCount: droppedImageCount,
      stylesheetCss: stylesheetCss,
    );
    if (generation != _readerBookMemoryGeneration) {
      return null;
    }
    _rememberChapterContent(memoryKey, ready);
    return ready;
  } finally {
    lease?.release();
  }
}

/// 清除指定书籍的解析缓存（内存 + SQLite + 图片磁盘缓存）。
///
/// 参数取 `Ref` 而不是 `WidgetRef`：作废必须跟着"重新解析"这条业务流程走，而流程
/// 归 application 层。以前它挂在页面按钮上（详情页那条入口根本没调用），两个入口
/// 各自决定要不要清，迟早有一个忘 —— 缓存留着旧结构，读者看到的还是重解析前的内容。
Future<void> invalidateBookCache(Ref ref, String itemId) async {
  final parsedBookCache = ref.read(readerParsedBookCacheProvider);
  final localStorage = ref.read(readerLocalStorageProvider);
  final localBookCache = ref.read(localBookCacheProvider);
  final parserService = ref.read(epubParserServiceProvider(itemId));

  _chapterContentMemoryCache.removeWhere(
    (key, _) => key.startsWith('$itemId|'),
  );
  _stylesheetPoolMemo.remove(itemId);
  parsedBookCache.remove(itemId);
  parserService.releaseArchive();
  ref.invalidate(cachedBookHandleProvider(itemId));
  ref.invalidate(parsedBookProvider(itemId));
  await localStorage.deleteBookMeta(itemId);
  await localStorage.deleteChaptersForItem(itemId);
  await localBookCache.removeCache(itemId);
  await ReaderImageCache.deleteForItem(itemId);
}

// ── SQLite 辅助方法 ──

/// 将 ParsedBook 元数据写入 SQLite（不含 archiveBytes）
Future<void> _saveBookMetaToSqlite(
  ReaderLocalStorage localStorage,
  String itemId,
  ParsedBook book, {
  String itemType = 'EPUB',
  String cacheVersion = '',
}) async {
  try {
    final chaptersJson = jsonEncode(
      book.chapters
          .map(
            (c) => {
              'number': c.number,
              'title': c.title,
              'chapterKey': c.chapterKey,
              'charCount': c.charCount,
              'contentPath': c.contentPath,
              'level': c.level,
              'sourceStartOffset': c.sourceStartOffset,
              'sourceEndOffset': c.sourceEndOffset,
              'bodyStartOffset': c.bodyStartOffset,
            },
          )
          .toList(),
    );
    await localStorage.saveBookMeta(
      itemId: itemId,
      title: book.title,
      author: book.author,
      description: book.description,
      publisher: book.publisher,
      language: book.language,
      chaptersJson: chaptersJson,
      totalChars: book.chapters.fold<int>(0, (s, c) => s + c.charCount),
      itemType: itemType,
      cacheVersion: cacheVersion,
    );
    if (kDebugMode) {
      readerDebugLog('BookProvider: saved book meta to SQLite for $itemId');
    }
  } on Exception catch (e) {
    if (kDebugMode) {
      readerDebugLog('BookProvider: save book meta failed: $e');
    }
  }
}

/// 从 SQLite 反序列化 ParsedBook（不含 archiveBytes）
ParsedBook? _deserializeBookMeta(Map<String, dynamic> meta) {
  try {
    final chaptersJson = meta['chaptersJson'] as String? ?? '[]';
    final chaptersList = jsonDecode(chaptersJson) as List<dynamic>;
    final chapters =
        chaptersList
            .map(
              (c) => ParsedChapter(
                number: (c as Map<String, dynamic>)['number'] as int? ?? 0,
                title: c['title'] as String? ?? '',
                chapterKey: c['chapterKey'] as String?,
                xhtmlContent: '',
                charCount: c['charCount'] as int? ?? 0,
                contentPath: c['contentPath'] as String?,
                level: c['level'] as int? ?? 0,
                sourceStartOffset: c['sourceStartOffset'] as int?,
                sourceEndOffset: c['sourceEndOffset'] as int?,
                bodyStartOffset: c['bodyStartOffset'] as int? ?? 0,
              ),
            )
            .toList();
    return ParsedBook(
      chapters: chapters,
      title: meta['title'] as String?,
      author: meta['author'] as String?,
      description: meta['description'] as String?,
      publisher: meta['publisher'] as String?,
      language: meta['language'] as String?,
    );
  } on Exception catch (e) {
    if (kDebugMode) {
      readerDebugLog('BookProvider: deserialize book meta failed: $e');
    }
    return null;
  }
}

/// 一章正文允许落库的字符上限。
///
/// 正文异常的真实来源是图片提取失败后残留的 base64 内嵌图，单章可达数 MB；
/// 样式表已经不进正文（书级池 + 章节次序引用），所以这里不再有样式表的放行额度。
int expectedStoredChapterChars({required int contentChars}) {
  return contentChars * 6 + 64 * 1024;
}

/// 进程内样式表池：itemId → (归档内路径 → CSS 文本)。
///
/// 一本书一份，避免每章读取都打一次 SQLite 并把整池解密一遍。作废与章节正文
/// 缓存在同一处发生（清单版本不符、重新解析）。整池可以上百 KB，所以与章节 LRU
/// 一样要有上限：一次会话里翻过很多本书时不能把它们全留在内存里。
final _stylesheetPoolMemo = <String, Map<String, String>>{};
const _stylesheetPoolMemoLimit = 4;

void _rememberStylesheetPool(String itemId, Map<String, String> pool) {
  _stylesheetPoolMemo.remove(itemId);
  _stylesheetPoolMemo[itemId] = pool;
  while (_stylesheetPoolMemo.length > _stylesheetPoolMemoLimit) {
    _stylesheetPoolMemo.remove(_stylesheetPoolMemo.keys.first);
  }
}

/// 取这本书的样式表池；库里没有而本章带回了样式表时，就地补写一次。
///
/// 返回本章该用的池：写成功就是刚拿到的那份，写不成（元数据行还没落地）也用
/// 它渲染本章，只是不记进 memo —— 下一章重试，别让一本书静默失去原版排版。
Future<Map<String, String>> _ensureStylesheetPool(
  ReaderLocalStorage localStorage,
  String itemId,
  Map<String, String> fromArchive,
) async {
  if (fromArchive.isEmpty) return const {};
  final memo = _stylesheetPoolMemo[itemId];
  if (memo != null && memo.isNotEmpty) return memo;
  final stored = await localStorage.loadStylesheetPool(itemId);
  if (stored.isNotEmpty) {
    _rememberStylesheetPool(itemId, stored);
    return stored;
  }
  final written = await localStorage.saveStylesheetPool(
    itemId: itemId,
    pool: fromArchive,
  );
  if (written) {
    _rememberStylesheetPool(itemId, fromArchive);
  } else {
    readerDebugLog('BookProvider: 样式表池未能落库（元数据行缺失）itemId=$itemId');
  }
  return fromArchive;
}

/// 按本章次序引用拼出解析侧要的样式表全文（缓存命中通路）。
Future<String> _chapterStylesheetCss(
  ReaderLocalStorage localStorage,
  String itemId,
  List<String> refs,
) async {
  if (refs.isEmpty) return '';
  final memo = _stylesheetPoolMemo[itemId];
  if (memo != null) return buildChapterStylesheetCss(memo, refs);
  final stored = await localStorage.loadStylesheetPool(itemId);
  _rememberStylesheetPool(itemId, stored);
  return buildChapterStylesheetCss(stored, refs);
}

/// 内联正文（TXT 与服务端下发的章节）没有外部样式表：引用与池都为空。
EpubChapterPayload _inlineChapterPayload(String xhtml) => (
  xhtml: xhtml,
  stylesheetRefs: const <String>[],
  stylesheetPool: const <String, String>{},
);

/// 按需加载单个章节的 XHTML 内容。
///
/// TXT 优先取服务端解析时派生的单章 UTF-8 正文；派生缺失、请求失败或返回长度与
/// 本地清单不符时回退本地整本解码链。EPUB 由客户端解压，原生平台从会话明文文件
/// 按需读取，Web 使用有界内存字节。
///
/// 返回值带本章的样式表次序与书级池：只有解压 EPUB 的那两条分支拿得到，其余分支
/// 走 [_inlineChapterPayload]。
Future<EpubChapterPayload?> loadChapterContent(
  WidgetRef ref,
  String itemId,
  ParsedChapter chapter, {
  required int chapterIndex,
}) async {
  // 章节索引必须由调用方按 parsedBook 顺序给出：传错就会拿到别章正文，
  // 而长度校验用的是同一份清单，无法自证。
  assert(
    chapterIndex == chapter.number - 1,
    'chapterIndex=$chapterIndex 与 chapter.number=${chapter.number} 不一致',
  );
  if (chapter.xhtmlContent.isNotEmpty) {
    return _inlineChapterPayload(chapter.xhtmlContent);
  }
  final detail = await ref.read(readerItemDetailProvider(itemId).future);
  if (!ref.context.mounted) {
    // 章节加载途中退出阅读器：ref 随元素释放，继续读会抛
    // "Cannot use "ref" after the widget was disposed"。
    return null;
  }
  if (detail.item.itemType == 'TXT') {
    final start = chapter.sourceStartOffset;
    final end = chapter.sourceEndOffset;
    if (start == null || end == null || end < start) return null;
    final parser = ref.read(txtParserServiceProvider);
    final serverText = await _readTxtChapterFromServer(
      ref,
      itemId,
      chapterIndex,
      chapter,
    );
    if (!ref.context.mounted) {
      return null;
    }
    if (serverText != null) {
      // 整章只有标题行时服务端正文为空：用章名补一段，避免出现空白页
      return _inlineChapterPayload(
        parser.textToXhtml(serverText.isEmpty ? chapter.title : serverText),
      );
    }
    // 服务端取不到正文时的本地兜底：整本下载＋本地解码，只在离线或旧数据未重解析时走到。
    final Uint8List bytes;
    try {
      final source = await ref.read(cachedBookHandleProvider(itemId).future);
      // Web 受整包内存上限约束；原生放宽到会话级解码上限，超限给出
      // 明确错误而非静默失败。整本解码缓存由阅读页保活（见 buildReaderView）。
      bytes = await source.readBytes(
        maxBytes:
            source.isMemory
                ? LocalBookCache.maxInMemoryParseBytes
                : LocalBookCache.maxNativeParseBytes,
      );
    } on FormatException catch (error) {
      // 超过整本解析上限与联网无关，标成"需要联网"会把用户引向错误动作
      throw TxtChapterTextException('本地整本超过解析上限（chapter=$chapterIndex）：$error');
    } on Exception catch (error) {
      throw TxtChapterTextException(
        '本地整本文件不可用（chapter=$chapterIndex）：$error',
        reason: ReaderChapterFailure.needsNetwork,
      );
    }
    final text = await parser.ensureDecodedText(itemId: itemId, bytes: bytes);
    if (!ref.context.mounted) {
      return null;
    }
    final rawSlice = parser.rawChapterSlice(text, start, end);
    // 前后端各自解码同一份字节流，编码判定或坏序列策略一有分歧，服务端偏移就会
    // 整体错位，切出来的其实是别章正文。此时宁可显式失败，也不静默渲染错章内容。
    // 归一位次只数有标题的章：前置书名导言占掉清单首位时，清单顺位比后端建清单用的
    // 标题位次大 1，两端对同一首行归一出不同结果就把整本书判成偏移漂移。
    final bookChapters =
        ref.read(parsedBookProvider(itemId)).asData?.value.chapters;
    final titledOrdinal = titledChapterOrdinal(
      bookChapters?.map((parsed) => parsed.title).toList() ?? const <String>[],
      chapterIndex,
    );
    if (!TxtParserService.sliceStartsWithTitle(
      rawSlice,
      chapter.title,
      chapterOrdinal: titledOrdinal,
    )) {
      readerDebugLog(
        'TxtOffsetDrift: itemId=$itemId chapterNumber=${chapter.number} '
        'offsets=$start-$end sliceChars=${rawSlice.length} '
        'titleChars=${chapter.title.length}',
      );
      throw TxtChapterTextException(
        '章节偏移与正文不匹配（chapter=$chapterIndex, span=$start-$end）',
        reason: ReaderChapterFailure.needsReparse,
      );
    }
    final body = txtChapterBody(rawSlice, chapter.bodyStartOffset);
    // 整章只有标题行时剥完标题会剩空串：保留完整切片，与服务端返回保持一致
    return _inlineChapterPayload(
      parser.textToXhtml(body.isEmpty ? rawSlice : body),
    );
  }
  if (detail.item.itemType == 'MD' ||
      detail.item.itemType == 'MOBI' ||
      detail.item.itemType == 'AZW3') {
    final result = await ref
        .read(readerApiProvider)
        .getChapterText(itemId, chapterIndex);
    if (!ref.context.mounted) {
      return null;
    }
    return _inlineChapterPayload(
      result.text.isEmpty
          ? '<p>${const HtmlEscape().convert(chapter.title)}</p>'
          : result.text,
    );
  }
  if (detail.item.itemType != 'EPUB') {
    return _inlineChapterPayload(chapter.xhtmlContent);
  }

  final contentPath = chapter.contentPath;
  if (contentPath == null) return null;

  if (!ref.context.mounted) return null;
  final source = await ref.read(cachedBookHandleProvider(itemId).future);
  if (!ref.context.mounted) return null;
  final epubService = ref.read(epubParserServiceProvider(itemId));

  // 编码不支持是可诊断的读者动作（重导或转 UTF-8），必须翻成带原因的章节失败；
  // 其它异常仍按原样上抛，交给通用加载失败文案。
  Future<EpubChapterPayload?> readWithEncodingFailure(
    Future<EpubChapterPayload?> Function() read,
  ) async {
    try {
      return await read();
    } on EpubUnsupportedEncodingException catch (error) {
      throw TxtChapterTextException(
        'EPUB 条目声明了无法解码的字符集（$error, chapter=$chapterIndex）',
        reason: ReaderChapterFailure.unsupportedEncoding,
      );
    }
  }

  final bytes = source.memoryBytes;
  if (bytes != null) {
    if (bytes.isEmpty) return null;
    return readWithEncodingFailure(
      () => epubService.parseChapter(bytes, contentPath),
    );
  }
  final path = await source.openFilePath();
  if (path == null) return null;
  return readWithEncodingFailure(
    () => epubService.parseChapterFile(path, contentPath),
  );
}

/// 读取服务端已解码的 TXT 单章正文；不可用或疑似陈旧时返回 null，交由本地链兜底。
Future<String?> _readTxtChapterFromServer(
  WidgetRef ref,
  String itemId,
  int chapterIndex,
  ParsedChapter chapter,
) async {
  final spanChars =
      (chapter.sourceEndOffset ?? 0) - (chapter.sourceStartOffset ?? 0);
  try {
    final result = await ref
        .read(readerApiProvider)
        .getChapterText(itemId, chapterIndex);
    // 起点不一致说明服务端清单与本地清单不是同一版本；正文为空但起点相同是合法状态
    if (result.bodyStartOffset != chapter.bodyStartOffset) {
      readerDebugLog(
        'TxtServerText SKIP: itemId=$itemId chapterIndex=$chapterIndex '
        'serverBodyStart=${result.bodyStartOffset} manifestBodyStart=${chapter.bodyStartOffset}',
      );
      return null;
    }
    final expectedChars = txtChapterBodyChars(
      spanChars,
      result.bodyStartOffset,
    );
    if (!txtChapterTextMatchesManifestRange(
      result.text,
      result.charCount,
      expectedChars,
    )) {
      readerDebugLog(
        'TxtServerText SKIP: itemId=$itemId chapterIndex=$chapterIndex '
        'chars=${result.charCount} expected=$expectedChars',
      );
      return null;
    }
    return result.text;
  } on Exception catch (error) {
    readerDebugLog(
      'TxtServerText FALLBACK: itemId=$itemId chapterIndex=$chapterIndex error=$error',
    );
    return null;
  }
}

/// 章节正文长度：整章区间去掉标题行及其终止符。
///
/// 起点为 0（本章首行不是标题行）时整段都是正文；起点到达区间末尾时正文为空
/// （整章只有标题行），与服务端 `substring(bodyStart)` 的口径一致。
int txtChapterBodyChars(int spanChars, int bodyStartOffset) {
  if (bodyStartOffset <= 0) return spanChars;
  return (spanChars - bodyStartOffset).clamp(0, spanChars);
}

/// 判断服务端返回的 TXT 单章正文与期望长度是否一致。
///
/// 长度必须等于清单区间去掉标题行后的长度；不一致说明返回内容与本地清单不同源，
/// 交由本地链兜底而不是直接渲染。正文为空是合法状态（整章只有标题行）。
bool txtChapterTextMatchesManifestRange(
  String text,
  int charCount,
  int expectedChars,
) {
  return charCount == expectedChars && text.length == charCount;
}

/// 从整章切片（含标题行）取出正文，起点由清单的 bodyStartOffset 给出（D-12）。
String txtChapterBody(String rawSlice, int bodyStartOffset) {
  if (bodyStartOffset <= 0) return rawSlice;
  return rawSlice.substring(bodyStartOffset.clamp(0, rawSlice.length));
}
