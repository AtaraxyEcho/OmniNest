import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:omninest/core/errors/app_exception.dart';
import 'package:omninest/core/security/encrypted_file_vault.dart';
import 'package:omninest/core/security/offline_memory_cache.dart';
import 'package:omninest/features/reader/data/cached_book_handle.dart';
import 'package:omninest/features/reader/reader_debug_log.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:omninest/core/config/file_size_thresholds.dart';

/// 阅读器本地文件缓存管理
///
/// 管理已下载书籍文件的缓存，支持 Web/桌面/移动全平台。
/// - Web 平台：内存缓存（无文件系统）
/// - 本地平台：文件系统缓存 + 500MB LRU 淘汰
class LocalBookCache {
  LocalBookCache({
    required this.userId,
    required EncryptedFileVault vault,
    Future<Directory> Function(String userId)? cacheDirectoryResolver,
  }) : _vault = vault,
       _cacheDirectoryResolver = cacheDirectoryResolver;

  final String? userId;
  final EncryptedFileVault _vault;
  final Future<Directory> Function(String userId)? _cacheDirectoryResolver;

  static Future<void>? _legacyCleanup;

  /// 每个缓存目录的残留明文扫描结果；值为 `true` 表示仍有文件删不掉。
  /// 只有干净完成的扫描才会长期记忆，否则下次进入该目录会重扫。
  static final Map<String, Future<bool>> _sessionCleanupByDirectory = {};

  /// 同一本书的下载单飞：阅读页与预加载同时请求时只下载/解密一次。
  final Map<String, Future<File?>> _inFlightDownloads = {};
  static final Random _secureRandom = Random.secure();

  /// 本地平台缓存大小上限（500MB）
  static const _maxCacheBytes = FileSizeThresholds.readerLocalCacheMaxBytes;

  /// Web 与 TXT 整包解析上限。
  static const maxInMemoryParseBytes =
      FileSizeThresholds.readerInMemoryParseMaxBytes;

  /// 原生平台 TXT 会话级解码上限（整本解码一次并缓存，峰值内存约为
  /// 文件体积的 2-3 倍，桌面端可承受；Web 保持整包内存上限不变）。
  static const maxNativeParseBytes =
      FileSizeThresholds.readerNativeParseMaxBytes;

  /// 确保文件已缓存，并返回会话级解析句柄。
  Future<CachedBookHandle> ensureCachedHandle(
    String itemId, {
    Future<Uint8List> Function()? webDownloader,
    Future<void> Function(String destinationPath)? nativeDownloader,
    int? maxInMemoryBytes,
    Duration downloadTimeout = const Duration(seconds: 30),
  }) async {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) {
      return CachedBookHandle.memory(Uint8List(0));
    }
    if (kIsWeb) {
      final bytes = await ensureCachedBytes(
        itemId,
        webDownloader: webDownloader,
        downloadTimeout: downloadTimeout,
      );
      final effectiveLimit = maxInMemoryBytes ?? maxInMemoryParseBytes;
      if (bytes.length > effectiveLimit) {
        final limitMiB = (effectiveLimit / (1024 * 1024)).round();
        throw FormatException('Web 阅读文件超过 $limitMiB MiB 解析上限');
      }
      return CachedBookHandle.memory(bytes);
    }

    final cacheFile = await _ensureNativeCacheFile(
      itemId,
      nativeDownloader: nativeDownloader,
    );
    if (cacheFile == null) {
      return CachedBookHandle.memory(Uint8List(0));
    }
    final sessionFile = File(
      '${cacheFile.path}.plain.session.${_createSessionToken()}',
    );
    return CachedBookHandle.file(
      openFile:
          () => _openSessionFile(
            itemId: itemId,
            cacheFile: cacheFile,
            sessionFile: sessionFile,
            nativeDownloader: nativeDownloader,
          ),
      closeFile: (_) => _deleteSessionFile(sessionFile),
    );
  }

  /// 确保文件已缓存并返回字节
  ///
  /// 优先从缓存读取，不存在则按平台调用对应下载器。
  /// 返回文件字节（可直接用于 EPUB 解析）。
  Future<Uint8List> ensureCachedBytes(
    String itemId, {
    Future<Uint8List> Function()? webDownloader,
    Future<void> Function(String destinationPath)? nativeDownloader,
    Duration downloadTimeout = const Duration(seconds: 30),
  }) async {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) {
      return Uint8List(0);
    }
    // Web 平台：内存缓存
    if (kIsWeb) {
      final cached = OfflineMemoryCache.read(
        userId: currentUserId,
        cacheType: 'reader-book',
        businessId: itemId,
      );
      if (cached != null) {
        if (kDebugMode) {
          readerDebugLog('LocalBookCache: memory cache hit for $itemId');
        }
        return cached;
      }
      if (kDebugMode) {
        readerDebugLog('LocalBookCache: downloading $itemId (web)');
      }
      if (webDownloader == null) {
        return Uint8List(0);
      }
      final bytes = await _downloadWithTimeout(
        webDownloader,
        itemId,
        timeout: downloadTimeout,
      );
      if (bytes.isNotEmpty) {
        OfflineMemoryCache.write(
          userId: currentUserId,
          cacheType: 'reader-book',
          businessId: itemId,
          bytes: bytes,
        );
      }
      return bytes;
    }

    // 本地平台：复用单飞下载队列，避免同一本书并发读取时出现重复下载与覆盖写竞态。
    var file = await _ensureNativeCacheFile(
      itemId,
      nativeDownloader: nativeDownloader,
    );
    if (file == null) {
      return Uint8List(0);
    }
    try {
      final bytes = await _vault.decryptToBytes(
        source: file,
        context: _context(itemId),
        maxBytes: _maxCacheBytes,
      );
      await file.setLastAccessed(DateTime.now());
      return bytes;
    } on FormatException {
      if (await file.exists()) {
        await file.delete();
      }
      if (nativeDownloader == null) {
        return Uint8List(0);
      }
      file = await _ensureNativeCacheFile(
        itemId,
        nativeDownloader: nativeDownloader,
      );
      if (file == null) {
        return Uint8List(0);
      }
      return _vault.decryptToBytes(
        source: file,
        context: _context(itemId),
        maxBytes: _maxCacheBytes,
      );
    }
  }

  Future<File?> _ensureNativeCacheFile(
    String itemId, {
    Future<void> Function(String destinationPath)? nativeDownloader,
  }) {
    final pending = _inFlightDownloads[itemId];
    if (pending != null) {
      return pending;
    }
    late final Future<File?> tracked;
    tracked = _loadNativeCacheFile(
      itemId,
      nativeDownloader: nativeDownloader,
    ).whenComplete(() {
      if (identical(_inFlightDownloads[itemId], tracked)) {
        _inFlightDownloads.remove(itemId);
      }
    });
    _inFlightDownloads[itemId] = tracked;
    return tracked;
  }

  Future<File?> _loadNativeCacheFile(
    String itemId, {
    Future<void> Function(String destinationPath)? nativeDownloader,
  }) async {
    final file = await _fileFor(itemId);
    if (await file.exists()) {
      await file.setLastAccessed(DateTime.now());
      return file;
    }
    if (nativeDownloader == null) return null;
    await _downloadToFile(file, itemId, nativeDownloader);
    await _evictIfNeeded(protectedPath: file.path);
    return file;
  }

  Future<File> _openSessionFile({
    required String itemId,
    required File cacheFile,
    required File sessionFile,
    Future<void> Function(String destinationPath)? nativeDownloader,
  }) async {
    await _deleteSessionFile(sessionFile);
    try {
      await _vault.decryptToFile(
        source: cacheFile,
        destination: sessionFile,
        context: _context(itemId),
      );
    } on FormatException {
      await cacheFile.delete();
      if (nativeDownloader != null) {
        await _downloadToFile(cacheFile, itemId, nativeDownloader);
      } else {
        rethrow;
      }
      await _vault.decryptToFile(
        source: cacheFile,
        destination: sessionFile,
        context: _context(itemId),
      );
      await _evictIfNeeded(protectedPath: cacheFile.path);
    }
    await cacheFile.setLastAccessed(DateTime.now());
    return sessionFile;
  }

  /// 带超时的下载。失败必须抛出：返回空字节会让上层把「取不到」当成
  /// 「该书没有正文」，章节页只剩空白且没有重试入口。
  Future<Uint8List> _downloadWithTimeout(
    Future<Uint8List> Function() downloader,
    String itemId, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final bytes = await downloader().timeout(
        timeout,
        onTimeout: () {
          throw const AppException(
            code: 'READER_BOOK_DOWNLOAD_TIMEOUT',
            message: '书籍内容下载超时',
          );
        },
      );
      if (kDebugMode) {
        readerDebugLog(
          'LocalBookCache: downloaded ${bytes.length} bytes for $itemId',
        );
      }
      return bytes;
    } on AppException {
      rethrow;
    } on FormatException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        readerDebugLog('LocalBookCache: download failed for $itemId: $e');
      }
      throw AppException(
        code: 'READER_BOOK_DOWNLOAD_FAILED',
        message: '书籍内容下载失败',
        details: {'itemId': itemId, 'cause': e.toString()},
      );
    }
  }

  /// 将网络响应直接写入临时文件，完成后再原子替换缓存文件。
  ///
  /// 瞬时网络中断或超时必须保留 `.plain.part` 与 `.resume.json`，让下次重试
  /// 可以走 HTTP Range 断点续传；仅在校验/票据/Range/加密终态错误或空文件时清理。
  Future<void> _downloadToFile(
    File file,
    String itemId,
    Future<void> Function(String destinationPath) downloader,
  ) async {
    final partialFile = File('${file.path}.plain.part');
    final resumeMetadataFile = File('${partialFile.path}.resume.json');
    var encrypting = false;
    try {
      await file.parent.create(recursive: true);
      await downloader(partialFile.path).timeout(const Duration(minutes: 15));
      if (!await partialFile.exists() || await partialFile.length() == 0) {
        throw const AppException(
          code: 'READER_BOOK_DOWNLOAD_FAILED',
          message: '书籍内容下载失败',
        );
      }
      encrypting = true;
      await _vault.encryptFile(
        source: partialFile,
        destination: file,
        context: _context(itemId),
      );
      await partialFile.delete();
      if (await resumeMetadataFile.exists()) {
        await resumeMetadataFile.delete();
      }
    } catch (error) {
      if (kDebugMode) {
        readerDebugLog('LocalBookCache: download failed for $itemId: $error');
      }
      final shouldDiscardPartial =
          encrypting || _isTerminalDownloadError(error);
      if (shouldDiscardPartial) {
        await _deletePartialFileQuietly(partialFile, itemId);
        await _deletePartialFileQuietly(resumeMetadataFile, itemId);
      } else if (await partialFile.exists() &&
          await partialFile.length() == 0) {
        await _deletePartialFileQuietly(partialFile, itemId);
        await _deletePartialFileQuietly(resumeMetadataFile, itemId);
      }
      if (error is AppException) {
        rethrow;
      }
      throw AppException(
        code: 'READER_BOOK_DOWNLOAD_FAILED',
        message: '书籍内容下载失败',
        details: {'itemId': itemId, 'cause': error.toString()},
      );
    }
  }

  /// 判断下载错误是否为不可续传的终态错误（摘要/大小/Range/票据异常）。
  static bool _isTerminalDownloadError(Object error) {
    if (error is! AppException) {
      return false;
    }
    final code = error.code.toUpperCase();
    return code == 'DOWNLOAD_SIZE_EXCEEDED' ||
        code.endsWith('_SIZE_MISMATCH') ||
        code.endsWith('_DIGEST_MISMATCH') ||
        code.endsWith('_TICKET_CHANGED') ||
        code.endsWith('_TICKET_INVALID') ||
        code.endsWith('_RANGE_INVALID') ||
        code.endsWith('_EMPTY_RESPONSE');
  }

  Future<void> _deletePartialFileQuietly(File target, String itemId) async {
    if (!await target.exists()) {
      return;
    }
    try {
      await target.delete();
    } on Exception catch (deleteError) {
      if (kDebugMode) {
        readerDebugLog(
          'LocalBookCache: partial cleanup failed for $itemId: $deleteError',
        );
      }
    }
  }

  /// 检查指定条目是否已缓存
  Future<bool> isCached(String itemId) async {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) return false;
    if (kIsWeb) {
      return OfflineMemoryCache.contains(
        userId: currentUserId,
        cacheType: 'reader-book',
        businessId: itemId,
      );
    }
    final file = await _fileFor(itemId);
    return file.exists();
  }

  /// 删除指定条目的缓存
  Future<void> removeCache(String itemId) async {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) return;
    OfflineMemoryCache.remove(
      userId: currentUserId,
      cacheType: 'reader-book',
      businessId: itemId,
    );
    if (kIsWeb) return;
    final file = await _fileFor(itemId);
    if (await file.exists()) {
      await file.delete();
    }
    await _deletePartialFiles(file);
  }

  /// 清空全部缓存
  Future<void> clearAll() async {
    final currentUserId = userId;
    if (currentUserId != null && currentUserId.isNotEmpty) {
      OfflineMemoryCache.clearUser(currentUserId);
    }
    if (kIsWeb) return;
    if (userId == null || userId!.isEmpty) return;
    final dir = await _getCacheDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// 获取指定条目的缓存文件引用（仅本地平台）
  Future<File> _fileFor(String itemId) async {
    final dir = await _getCacheDir();
    return File(p.join(dir.path, '${_encodePathSegment(itemId)}.onf'));
  }

  /// 获取缓存目录（仅本地平台）
  Future<Directory> _getCacheDir() async {
    final currentUserId = userId;
    if (currentUserId == null || currentUserId.isEmpty) {
      throw const FileSystemException('当前用户未登录');
    }
    final resolver = _cacheDirectoryResolver;
    late final Directory directory;
    if (resolver != null) {
      directory = await resolver(currentUserId);
    } else {
      await (_legacyCleanup ??= _deleteLegacyPlaintextCache());
      final appDir = await getTemporaryDirectory();
      directory = Directory(
        p.join(
          appDir.path,
          'reader_cache_v2',
          _encodePathSegment(currentUserId),
        ),
      );
    }
    await directory.create(recursive: true);
    final cleanupKey = p.normalize(directory.absolute.path);
    final scheduled = _sessionCleanupByDirectory[cleanupKey];
    if (scheduled != null) {
      await scheduled;
      return directory;
    }
    final sweep = _deleteAbandonedSessionFiles(directory);
    _sessionCleanupByDirectory[cleanupKey] = sweep;
    if (await sweep) {
      // 仍有明文因句柄占用删不掉：解除记忆，下次进入缓存目录再扫一遍，
      // 不把它留到进程重启。
      _sessionCleanupByDirectory.remove(cleanupKey);
    }
    return directory;
  }

  /// 扫描并删除无人持有的会话明文文件。
  ///
  /// 返回是否存在删除失败的条目。
  Future<bool> _deleteAbandonedSessionFiles(Directory directory) async {
    var hasLeftover = false;
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (!name.contains('.plain.session')) continue;
      try {
        await entity.delete();
      } on FileSystemException catch (error) {
        hasLeftover = true;
        if (kDebugMode) {
          readerDebugLog(
            'LocalBookCache: abandoned session cleanup failed: $error',
          );
        }
      }
    }
    return hasLeftover;
  }

  Future<void> _deleteSessionFilesForCache(File cacheFile) async {
    final prefix = '${p.basename(cacheFile.path)}.plain.session';
    await for (final entity in cacheFile.parent.list()) {
      if (entity is File && p.basename(entity.path).startsWith(prefix)) {
        await _deleteSessionFile(entity);
      }
    }
  }

  Future<void> _deleteLegacyPlaintextCache() async {
    final documents = await getApplicationDocumentsDirectory();
    final temporary = await getTemporaryDirectory();
    final legacyDirectories = <Directory>[
      Directory(p.join(documents.path, 'reader_cache')),
      Directory(p.join(temporary.path, 'reader_cache')),
    ];
    for (final legacy in legacyDirectories) {
      if (await legacy.exists()) {
        await legacy.delete(recursive: true);
      }
    }
  }

  OfflineFileContext _context(String itemId) {
    return OfflineFileContext(
      userId: userId!,
      cacheType: 'reader-book',
      businessId: itemId,
    );
  }

  String _encodePathSegment(String value) => _encodePathSegmentStatic(value);

  /// 与账号目录同名规则，供静态清理入口复用。
  static String _encodePathSegmentStatic(String value) {
    return base64UrlEncode(utf8.encode(value)).replaceAll('=', '');
  }

  /// 换号/登出时清理指定账号缓存目录下的会话明文临时文件。
  ///
  /// 正常退出会删掉自己生成的那份，但进程被杀、路由被顶掉时文件仍留在磁盘上，
  /// 内容是解密后的正文；只靠"下次进缓存目录再扫"等于把明文留到下次读书。
  static Future<void> purgePlainSessionFiles(String? userId) async {
    final owner = userId?.trim() ?? '';
    if (owner.isEmpty) {
      return;
    }
    try {
      final appDir = await getTemporaryDirectory();
      final directory = Directory(
        p.join(appDir.path, 'reader_cache_v2', _encodePathSegmentStatic(owner)),
      );
      await purgePlainSessionFilesIn(directory);
    } catch (error) {
      if (kDebugMode) {
        readerDebugLog('LocalBookCache: purge plain session skipped: $error');
      }
    }
  }

  /// 删除目录内全部会话明文临时文件，返回删除条数。
  ///
  /// 目录不存在时返回 0；单个文件删不掉（句柄被占用）不影响其余文件。
  static Future<int> purgePlainSessionFilesIn(Directory directory) async {
    if (!await directory.exists()) {
      return 0;
    }
    var removed = 0;
    await for (final entity in directory.list()) {
      if (entity is! File ||
          !p.basename(entity.path).contains('.plain.session')) {
        continue;
      }
      try {
        await entity.delete();
        removed++;
      } on FileSystemException catch (error) {
        if (kDebugMode) {
          readerDebugLog('LocalBookCache: purge plain session failed: $error');
        }
      }
    }
    return removed;
  }

  static String _createSessionToken() {
    final bytes = List<int>.generate(
      18,
      (_) => _secureRandom.nextInt(256),
      growable: false,
    );
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  Future<void> _deletePartialFiles(File cacheFile) async {
    final partialFile = File('${cacheFile.path}.plain.part');
    final metadataFile = File('${partialFile.path}.resume.json');
    if (await partialFile.exists()) {
      await partialFile.delete();
    }
    if (await metadataFile.exists()) {
      await metadataFile.delete();
    }
    await _deleteSessionFilesForCache(cacheFile);
  }

  Future<void> _deleteSessionFile(File sessionFile) async {
    final decryptingFile = File('${sessionFile.path}.decrypting');
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        if (await sessionFile.exists()) {
          await sessionFile.delete();
        }
        if (await decryptingFile.exists()) {
          await decryptingFile.delete();
        }
        return;
      } on FileSystemException {
        if (attempt == 3) {
          // 删除失败说明归档句柄仍占用该明文文件：解除所在目录的一次性清理记忆，
          // 让下次进入缓存目录时重扫残留，而不是等进程重启。
          _sessionCleanupByDirectory.remove(p.dirname(sessionFile.path));
          if (kDebugMode) {
            readerDebugLog(
              'LocalBookCache: session cleanup deferred for ${sessionFile.path}',
            );
          }
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  }

  /// LRU 淘汰：缓存超限时删除最久未访问的文件
  Future<void> _evictIfNeeded({String? protectedPath}) async {
    final dir = await _getCacheDir();
    if (!await dir.exists()) return;

    final filePaths = <String>[];
    var totalSize = 0;
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.onf')) {
        filePaths.add(entity.path);
        totalSize += await entity.length();
      }
    }

    if (totalSize <= _maxCacheBytes) return;

    // 排序与删除移入后台 isolate，避免大量同步 stat/删除阻塞 UI。
    final evictedPaths = await Isolate.run(() {
      final candidates =
          filePaths.map((path) => (path: path, file: File(path))).toList();
      candidates.sort((a, b) {
        final aTime = a.file.lastAccessedSync();
        final bTime = b.file.lastAccessedSync();
        return aTime.compareTo(bTime);
      });
      final toDelete = <String>[];
      var size = totalSize;
      for (final candidate in candidates) {
        // 留 20% 余量
        if (size <= _maxCacheBytes * 0.8) break;
        if (protectedPath != null && p.equals(candidate.path, protectedPath)) {
          continue;
        }
        final fileSize = candidate.file.lengthSync();
        candidate.file.deleteSync();
        size -= fileSize;
        toDelete.add(candidate.path);
      }
      return toDelete;
    });

    for (final path in evictedPaths) {
      if (kDebugMode) {
        readerDebugLog('LocalBookCache: evicted ${p.basename(path)}');
      }
    }
  }
}
